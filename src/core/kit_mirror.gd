class_name KitMirror
## Mirrors a kit across the throne's centre line (left-handed ↔ right-handed).


## `doc` mirrored: each of the kit's pieces and the riser's x across the
## first throne's centre line (x 0 with none on the floor). The setting's
## pieces stay exactly where they are (Setting.setting_pieces): the room's,
## the stage's (its decks, stairs, ramps, dock, PA wings, truss, towers,
## hoists, canopy and scrims) and whatever is mounted on one of them. A deck
## built for the riser is the stage's too: the riser lays its decks out
## again at its new x (StageRules.relay), and what stands on them follows
## the surface under it (KitWorld).
static func mirrored(doc: Dictionary) -> Dictionary:
	var d: Dictionary = doc.duplicate(true)
	var c := 0.0
	var throne := KitDoc.first_throne(doc)
	if not throne.is_empty() and throne["placement"]["kind"] == "floor":
		c = float(throne["placement"]["x"])
	var stays := Setting.setting_pieces(doc)
	for it in d["items"]:
		if stays.has(it["id"]):
			continue
		var p: Dictionary = it["placement"]
		var t := PartRegistry.get_type(it["type"])
		if p["kind"] == "floor":
			p["x"] = 2.0 * c - float(p["x"])
			p["rot_y"] = -float(p["rot_y"])
		else:
			p["spin"] = -float(p["spin"])
			var parent := KitDoc.find_item(doc, p["parent"])
			var ptype := PartRegistry.get_type(parent.get("type", ""))
			if ptype != null:
				var s := ptype.socket(parent["params"], p["socket"])
				if s != null and s.mirror_id != "":
					p["socket"] = s.mirror_id
				if s != null and s.kind == Socket.HOOP:
					p["along"] = fposmod(1.0 - float(p["along"]), 1.0)  # round the other way
		if t != null:
			it["params"] = mirror_params(t.params, it["params"])
	var riser: Dictionary = d["environment"]["riser"]
	riser["x"] = 2.0 * c - float(riser["x"])
	return d


static func mirror_params(defs: Array, params: Dictionary) -> Dictionary:
	var out := params.duplicate()
	for d in defs:
		if not out.has(d.key):
			continue
		if d.mirror == "negate":
			out[d.key] = -float(out[d.key])
		elif d.mirror == "swap_enum" and d.options.size() == 2:
			var a: String = d.options[0][0]
			var b: String = d.options[1][0]
			out[d.key] = b if out[d.key] == a else a if out[d.key] == b else out[d.key]
		elif d.mirror.begins_with("pair:"):
			var other: String = d.mirror.substr(5)
			if d.key < other and out.has(other):
				var tmp: Variant = out[d.key]
				out[d.key] = out[other]
				out[other] = tmp
	return out
