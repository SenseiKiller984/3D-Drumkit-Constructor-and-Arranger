class_name RoomModel
## The room as the formulas see it, from the kit doc and its world
## (KitWorld.compute): each surface's area and absorption in the six bands
## (AcousticMaterials.BANDS, m²), summed into the three pairs of facing
## surfaces, the listeners and the kit's sound sources.
##
## Absorption starts as each surface's material over its whole area. Floor
## patches (the stage top, the riser top, rugs), panels and traps then
## replace the area they cover, and the audience adds to the floor's pair
## (and is kept on its own, as "audience", for the floor's hardness).

## The facing surfaces of the x, y and z pairs.
const PAIRS := [["left", "right"], ["floor", "ceiling"], ["front", "back"]]
## The walls a trap in each corner stands against.
const CORNER_WALLS := {
	"back_left": ["back", "left"], "back_right": ["back", "right"],
	"front_left": ["front", "left"], "front_right": ["front", "right"],
}
## What the stage top and the riser top are made of.
const STAGE_TOP := "wood_floor"
const RISER_TOP := "carpet"
const RUG := "carpet"
## Standing people per m² of the floor in front of the stage.
const AUDIENCE := {"empty": 0.0, "half": 1.0, "full": 2.0}
## Where the audience listens: x 0, at a standing listener's ear height. The
## front row stands this far in front of the stage, the back row this far
## from the front wall, metres.
const STANDING_EARS := 1.6
const FRONT_ROW := 1.0
const BACK_ROW := 0.5
## Seat height (m) of a drummer with no throne in the kit.
const SEAT := 0.56
const POINTS_CACHE_MAX := 2048

## Each piece's strike points by item id: {"type", "params", "points"}.
static var _points_cache := {}


static func build(doc: Dictionary, world: Dictionary) -> Dictionary:
	var env: Dictionary = doc["environment"]
	var room: Dictionary = env["room"]
	# Sizes from the doc's own numbers: a Vector3 holds them less exactly.
	var w := float(room["width"])
	var h := float(room["height"])
	var l := float(room["length"])
	var areas := {"floor": w * l, "ceiling": w * l, "front": w * h, "back": w * h, "left": l * h, "right": l * h}
	var surfaces := {}
	# What is left of each surface's own material once pieces cover it.
	var bare := {}
	for surface in RoomGeometry.SURFACES:
		var id: String = room["materials"][surface]
		var alpha := AcousticMaterials.alpha(id)
		var area: float = areas[surface]
		var absorption := PackedFloat64Array()
		for a in alpha:
			absorption.append(a * area)
		surfaces[surface] = {"area": area, "mid": AcousticMaterials.mid(id), "absorption": absorption}
		bare[surface] = {"alpha": alpha, "left": area}
	_floor_patches(doc, world, surfaces["floor"], bare["floor"])
	_room_pieces(doc, surfaces, bare)
	var pairs := []
	for pair in PAIRS:
		var a: Dictionary = surfaces[pair[0]]
		var b: Dictionary = surfaces[pair[1]]
		var absorption := PackedFloat64Array()
		for band in AcousticMaterials.BANDS.size():
			absorption.append(a["absorption"][band] + b["absorption"][band])
		pairs.append({"area": float(a["area"]) + float(b["area"]), "absorption": absorption})
	var audience := _audience(env, w, l)
	var y: PackedFloat64Array = pairs[1]["absorption"]
	for band in y.size():
		y[band] += audience[band]
	pairs[1]["absorption"] = y
	var points := sources(doc, world)
	return {
		"volume": w * h * l,
		"area": 2.0 * (w * h + w * l + h * l),
		"size": RoomGeometry.size(env),
		"surfaces": surfaces,
		"pairs": pairs,
		"audience": audience,
		"listeners": _listeners(doc, world),
		"sources": points,
		"origin": _origin(doc, world, points),
		"has_kit": not points.is_empty(),
	}


## The audience's absorption in each band (m²): in a hall, AUDIENCE people
## per m² of the floor in front of the stage; none in a practice room.
static func _audience(env: Dictionary, w: float, l: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(AcousticMaterials.BANDS.size())
	if env["mode"] == "stage":
		var floor_area := w * (l - float(env["stage"]["depth"]))
		var people := float(AUDIENCE.get(env["room"].get("audience", "empty"), 0.0)) * maxf(floor_area, 0.0)
		for band in out.size():
			out[band] = people * AcousticMaterials.PERSON[band]
	return out


## The drummer's left and right ears in world space: on the first throne, or
## with no throne, on a SEAT-high seat at the drummer's spot.
static func ears(doc: Dictionary, world: Dictionary) -> PackedVector3Array:
	var body := BodyDims.for_kit(doc, world)
	if body.is_empty():
		var env: Dictionary = doc["environment"]
		var spot := RoomGeometry.DRUMMER_SPOT
		var at := Vector3(spot.x, KitWorld.surface_height(env, spot.x, spot.y), spot.y)
		body = BodyDims.compute(float(doc.get("drummer", {}).get("height_cm", 175.0)), SEAT)
		return PackedVector3Array([body["ear_l"] + at, body["ear_r"] + at])
	return PackedVector3Array([body["ear_l"], body["ear_r"]])


## Replaces `area` of `under` (a patch or a surface's bare material, which
## keeps what is left of it in "left") with `alpha`, never more than is left.
## Returns the area taken.
static func _take(surface: Dictionary, under: Dictionary, area: float, alpha: PackedFloat64Array) -> float:
	var taken := clampf(area, 0.0, under["left"])
	under["left"] = float(under["left"]) - taken
	var absorption: PackedFloat64Array = surface["absorption"]
	var was: PackedFloat64Array = under["alpha"]
	for band in absorption.size():
		absorption[band] += taken * (alpha[band] - was[band])
	surface["absorption"] = absorption
	return taken


## The stage top, the riser top and each rug, each over the patch under its
## centre.
static func _floor_patches(doc: Dictionary, world: Dictionary, floor_surface: Dictionary, bare: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	# What a patch can stand on: the floor, then the stage and the riser
	# tops, each with its height and its rectangle across the floor.
	var tops := [bare]
	if env["mode"] == "stage":
		var stage: Dictionary = env["stage"]
		var w := float(stage["width"])
		var d := float(stage["depth"])
		tops.append(_patch(floor_surface, tops[0], w * d, STAGE_TOP, float(stage["height"]), Rect2(-w * 0.5, -d * 0.5, w, d)))
	var riser: Dictionary = env["riser"]
	if riser["enabled"]:
		var w := float(riser["width"])
		var d := float(riser["depth"])
		var x := float(riser["x"])
		var z := float(riser["z"])
		var base := KitWorld.riser_base(env)
		tops.append(_patch(floor_surface, _under(tops, base, x, z), w * d, RISER_TOP, base + float(riser["height"]), Rect2(x - w * 0.5, z - d * 0.5, w, d)))
	var xforms: Dictionary = world["xforms"]
	for it in doc["items"]:
		if it["type"] != "drum_rug" or not xforms.has(it["id"]):
			continue
		var at: Vector3 = (xforms[it["id"]] as Transform3D).origin
		var area := float(it["params"]["width"]) / 100.0 * float(it["params"]["depth"]) / 100.0
		_patch(floor_surface, _under(tops, KitWorld.surface_height(env, at.x, at.z), at.x, at.z), area, RUG, 0.0, Rect2())


static func _patch(floor_surface: Dictionary, under: Dictionary, area: float, material: String, top: float, rect: Rect2) -> Dictionary:
	var alpha := AcousticMaterials.alpha(material)
	var taken := _take(floor_surface, under, area, alpha)
	return {"alpha": alpha, "left": taken, "top": top, "rect": rect}


## The highest-listed top at height `h` whose rectangle holds (x, z), else
## the floor.
static func _under(tops: Array, h: float, x: float, z: float) -> Dictionary:
	for i in range(tops.size() - 1, 0, -1):
		var top: Dictionary = tops[i]
		if absf(float(top["top"]) - h) < 1e-6 and (top["rect"] as Rect2).grow(1e-6).has_point(Vector2(x, z)):
			return top
	return tops[0]


## Panels cover their area of their surface; a trap covers LEG × its height
## of both its walls and adds its front face, half to each wall.
static func _room_pieces(doc: Dictionary, surfaces: Dictionary, bare: Dictionary) -> void:
	var none := PackedFloat64Array()
	none.resize(AcousticMaterials.BANDS.size())
	for it in doc["items"]:
		var p: Dictionary = it["placement"]
		if p["kind"] == "surface" and surfaces.has(p["surface"]):
			var size := AcousticPanel.panel_size(it["params"])
			var thick := str(it["params"].get("thickness", "10"))
			var alpha := PackedFloat64Array(AcousticMaterials.PANEL.get(thick, AcousticMaterials.PANEL["10"]))
			_take(surfaces[p["surface"]], bare[p["surface"]], size.x * size.y, alpha)
		elif p["kind"] == "corner" and CORNER_WALLS.has(p["corner"]):
			var h := BassTrap.height_m(it["params"])
			var across := PI * 0.5 if it["params"].get("front", "triangle") == "rounded" else sqrt(2.0)
			var face := BassTrap.LEG * across * h
			for wall in CORNER_WALLS[p["corner"]]:
				var surface: Dictionary = surfaces[wall]
				_take(surface, bare[wall], BassTrap.LEG * h, none)
				var absorption: PackedFloat64Array = surface["absorption"]
				for band in absorption.size():
					absorption[band] += face * 0.5 * AcousticMaterials.TRAP[band]
				surface["absorption"] = absorption


## [{"name", "pos"}]: the drummer's ears in a practice room, three audience
## spots on a stage.
static func _listeners(doc: Dictionary, world: Dictionary) -> Array:
	var env: Dictionary = doc["environment"]
	if env["mode"] != "stage":
		var at := ears(doc, world)
		return [{"name": "Left ear", "pos": at[0]}, {"name": "Right ear", "pos": at[1]}]
	var front := -float(env["stage"]["depth"]) * 0.5 - FRONT_ROW
	var back := RoomGeometry.bounds(env).position.z + BACK_ROW
	return [
		{"name": "Front row", "pos": Vector3(0.0, STANDING_EARS, front)},
		{"name": "Middle", "pos": Vector3(0.0, STANDING_EARS, (front + back) * 0.5)},
		{"name": "Back row", "pos": Vector3(0.0, STANDING_EARS, back)},
	]


## Every strike point of the kit in world space: where its sound comes from,
## indoors and out (OutdoorSound).
static func sources(doc: Dictionary, world: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	var xforms: Dictionary = world["xforms"]
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null or not xforms.has(it["id"]):
			continue
		var xf: Transform3D = xforms[it["id"]]
		out.append_array(xf * _strike_points(t, it))
	return out


## The item's strike points in its own space, kept by its id while its type
## and params stay the same: the room is worked out again on every edit.
static func _strike_points(t: PartType, it: Dictionary) -> PackedVector3Array:
	var kept: Dictionary = _points_cache.get(it["id"], {})
	if not kept.is_empty() and kept["type"] == t.id and kept["params"] == it["params"]:
		return kept["points"]
	var points := PackedVector3Array()
	for sp in t.strike_points(it["params"]):
		points.append(sp["pos"])
	if _points_cache.size() >= POINTS_CACHE_MAX:
		_points_cache.clear()
	_points_cache[it["id"]] = {"type": t.id, "params": it["params"].duplicate(true), "points": points}
	return points


## Where the sound is measured from: the snare's first strike point, else the
## middle of all of them.
static func _origin(doc: Dictionary, world: Dictionary, sources: PackedVector3Array) -> Vector3:
	var xforms: Dictionary = world["xforms"]
	var snare := PartRegistry.get_type("snare_drum")
	for it in doc["items"]:
		if snare != null and it["type"] == snare.id and xforms.has(it["id"]):
			var points := snare.strike_points(it["params"])
			if not points.is_empty():
				return (xforms[it["id"]] as Transform3D) * (points[0]["pos"] as Vector3)
	if sources.is_empty():
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for p in sources:
		sum += p
	return sum / sources.size()
