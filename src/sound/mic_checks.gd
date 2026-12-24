class_name MicChecks
## Mics and their holders where the sticks come down or a cymbal swings. A
## drum's stick zone is a cylinder standing on each head that is played by
## hand; a cymbal's swing is a disc round it, in the cymbal's own frame.
## Consoles, stage boxes and DI boxes are not checked.

const STICK_FRACTION := 0.8  # of the head's radius
const STICK_HEIGHT := 0.15
const SWING_MARGIN := 0.03  # beyond the cymbal's radius
const SWING_HALF := 0.08  # above and below the cymbal


## A mic, or something that holds one.
static func is_mic_piece(t: PartType) -> bool:
	return t is Microphone or t is MicStand or t is RimClip


static func has_mic_piece(doc: Dictionary) -> bool:
	for it in doc["items"]:
		if is_mic_piece(PartRegistry.get_type(it["type"])):
			return true
	return false


## One "stick_zone" or "cymbal_swing" warning for each drum or cymbal and each
## mic in its way. A mic and what holds it are one: the ids are the drum or
## cymbal, then all of them, whichever is in the way.
static func check(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not has_mic_piece(doc):
		return out
	var placed := MicCables.placed_ids(doc, world)
	var pieces: Array[Dictionary] = []
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if not is_mic_piece(t) or not placed.has(it["id"]):
			continue
		var bounds := ModelShapes.bounds_of(t, it["params"])
		if not bounds.is_empty():
			var xform: Transform3D = world["xforms"][it["id"]]
			pieces.append({"item": it, "type": t, "xform": xform,
				"center": xform * (bounds["center"] as Vector3), "radius": bounds["radius"]})
	if pieces.is_empty():
		return out
	var groups := _groups(doc)
	for p in pieces:
		p["group"] = groups.get(p["item"]["id"], p["item"]["id"])
	var strikes := {}
	var hits: Array = []  # [zone, group id]
	var found := {}  # [piece id, group id]: a piece has a zone for each head or cymbal
	for zone in _zones(doc, world, placed, strikes):
		var center: Vector3 = zone["center"]
		var radius: float = zone["radius"]
		for p in pieces:
			# Most pieces are nowhere near: their spheres don't touch the zone's.
			var reach: float = radius + float(p["radius"])
			if center.distance_squared_to(p["center"]) > reach * reach:
				continue
			var key := [zone["item"]["id"], p["group"]]
			if not found.has(key) and _in_zone(p, zone):
				found[key] = true
				hits.append([zone, p["group"]])
	if hits.is_empty():
		return out
	# Pickups are only worked out for the mics that are in the way.
	var in_way := {}
	for hit in hits:
		in_way[hit[1]] = true
	var pickups := InputList.pickups(doc, world, in_way.keys(), placed, strikes)
	var display: String = doc.get("units", "in")
	for hit in hits:
		var zone: Dictionary = hit[0]
		var group: String = hit[1]
		var ids := PackedStringArray([zone["item"]["id"]])
		for p in pieces:
			if p["group"] == group:
				ids.append(p["item"]["id"])
		var label: String = pickups[group]["label"]
		var subject := "%s mic" % label
		if label == "nothing":
			subject = PartRegistry.get_type(KitDoc.find_item(doc, group)["type"]).name
		var message := "%s is where the sticks come down." % subject
		if zone["kind"] == "cymbal_swing":
			message = "%s can swing into the %s." % [
				(zone["type"] as PartType).parts_label(zone["item"]["params"], display), subject]
		out.append({"kind": zone["kind"], "ids": ids, "message": message})
	return out


## holder id -> the id of the mic it holds, through any chain of holders.
static func _groups(doc: Dictionary) -> Dictionary:
	var by_id := {}
	for it in doc["items"]:
		by_id[it["id"]] = it
	var out := {}
	for it in doc["items"]:
		if not Microphone.is_mic(it["type"]):
			continue
		var at: Dictionary = it
		while at["placement"]["kind"] == "mount":
			var parent: Dictionary = by_id.get(at["placement"]["parent"], {})
			if parent.is_empty() or out.has(parent["id"]):
				break
			var t := PartRegistry.get_type(parent["type"])
			if not (t is MicStand or t is RimClip):
				break
			out[parent["id"]] = it["id"]
			at = parent
	return out


## The stick zones of the drums and the swings of the cymbals:
## {"kind", "item", "type", "shape" (a world cylinder), "center", "radius"
## (the sphere round it)}. Each drum's and cymbal's strike points are left in
## `strikes` by id.
static func _zones(doc: Dictionary, world: Dictionary, placed: Dictionary, strikes: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if not placed.has(it["id"]) or (t.category != "drums" and t.category != "cymbals"):
			continue
		var drum := t.category == "drums"
		var xform: Transform3D = world["xforms"][it["id"]]
		strikes[it["id"]] = t.strike_points(it["params"])
		for sp in strikes[it["id"]]:
			if sp["limb"] != "hand" or float(sp.get("radius", 0.0)) <= 0.0:
				continue
			var normal: Vector3 = (xform.basis * (sp.get("normal", Vector3.UP) as Vector3)).normalized()
			var center: Vector3 = xform * (sp["pos"] as Vector3)
			var radius := float(sp["radius"]) + SWING_MARGIN
			var half := SWING_HALF
			if drum:
				radius = float(sp["radius"]) * STICK_FRACTION
				half = STICK_HEIGHT * 0.5
				center += normal * half
			out.append({"kind": "stick_zone" if drum else "cymbal_swing", "item": it, "type": t,
				"shape": ModelShapes.cylinder(center, normal, radius, half),
				"center": center, "radius": sqrt(radius * radius + half * half)})
	return out


static func _in_zone(p: Dictionary, zone: Dictionary) -> bool:
	var cyl: Dictionary = zone["shape"]
	if not _reaches(p["center"], p["radius"], cyl):
		return false
	if not p.has("shapes"):
		p["shapes"] = Overlap.shapes_of(p["item"], p["type"], p["xform"])
	for shape in p["shapes"]:
		if _reaches(shape["bc"], shape["br"], cyl) and Overlap.shapes_overlap(shape, cyl):
			return true
	return false


## False when the sphere is beside the cylinder or past one of its ends: a
## much cheaper way to rule most things out than the exact test.
static func _reaches(center: Vector3, radius: float, cyl: Dictionary) -> bool:
	var d: Vector3 = center - (cyl["center"] as Vector3)
	var axis: Vector3 = cyl["axis"]
	var along := d.dot(axis)
	return absf(along) <= float(cyl["half_height"]) + radius and (d - axis * along).length() <= float(cyl["radius"]) + radius
