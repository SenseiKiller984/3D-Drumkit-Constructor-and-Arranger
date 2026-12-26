class_name KitWarnings
## Every planning warning for a kit: reach, overlaps, values beyond real
## hardware (free mode), cables too short for their run, pieces that don't
## fit in the room, mics plugged in where there is no room for them, mics
## where the sticks come down or a cymbal swings, and on a stage pieces on
## two levels or half off it and truss through the ceiling (StageChecks).
## Warnings never block anything; they are shown in the status bar, the
## properties panel and as a tint on the pieces.


static func compute(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(Reach.check(doc, world))
	out.append_array(Overlap.check(doc, world))
	out.append_array(ranges(doc))
	out.append_array(cables(doc, world))
	out.append_array(RoomFit.warnings(doc, world))
	out.append_array(StageChecks.check(doc, world))
	out.append_array(Patch.warnings(doc))
	out.append_array(MicChecks.check(doc, world))
	return out


## One warning per number parameter outside its real-world range.
static func ranges(doc: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null:
			continue
		for d in t.params:
			if d.kind == "number" and it["params"].has(d.key) and not d.in_range(it["params"][d.key]):
				out.append({
					"kind": "range",
					"ids": PackedStringArray([it["id"]]),
					"message": "%s: %s is beyond what real hardware offers." % [t.name, d.label],
				})
	return out


## Cables whose set length is shorter than the run between their pieces.
static func cables(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var display: String = doc.get("units", "in")
	for link in Cables.links(doc, world["xforms"]):
		if link["owner"] == "" or float(link["length"]) >= float(link["required"]) - 1e-6:
			continue
		var owner := KitDoc.find_item(doc, link["owner"])
		var cable_name := PartRegistry.get_type(owner["type"]).name.trim_suffix(" pedal").trim_suffix(" top")
		out.append({
			"kind": "cable",
			"ids": PackedStringArray([link["from"], link["to"]]),
			"message": "%s cable is too short (needs %s, has %s)." % [
				cable_name, Units.format_length(link["required"], display), Units.format_length(link["length"], display),
			],
		})
	return out


## The warnings that name `id`.
static func for_item(warnings: Array, id: String) -> Array:
	return warnings.filter(func(w: Dictionary) -> bool: return (w["ids"] as PackedStringArray).has(id))


## Every id named by any warning.
static func ids_of(warnings: Array) -> PackedStringArray:
	var seen := {}
	for w in warnings:
		for id in w["ids"]:
			seen[id] = true
	return PackedStringArray(seen.keys())
