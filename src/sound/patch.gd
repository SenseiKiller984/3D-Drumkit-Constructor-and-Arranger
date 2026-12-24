class_name Patch
## What plugs into what: mics and DI boxes into the inputs of stage boxes and
## consoles (their "plug" and "input" settings), and stage boxes into a console
## (their "console" setting).

## The ref settings that are sound cables. `Cables` leaves them out.
const PLUG_KEYS := ["plug", "console"]
const _BOX := "stage_box"
const _DESK := "mixing_console"


## Every piece with a "plug" setting, in kit order: {"id", "to", "input",
## "width"}. "to" is "" unless the plug names a stage box or console in the kit;
## "width" is how many inputs it takes, from "input" on.
static func sources(doc: Dictionary) -> Array[Dictionary]:
	var targets := {}
	for it in doc["items"]:
		if it["type"] == _BOX or it["type"] == _DESK:
			targets[it["id"]] = true
	var out: Array[Dictionary] = []
	for it in doc["items"]:
		var p: Dictionary = it["params"]
		if not p.has("plug"):
			continue
		var to: String = p["plug"]
		out.append({"id": it["id"], "to": to if targets.has(to) else "", "input": int(p["input"]), "width": width(it)})
	return out


## A stage box's inputs or a console's channels, else 0.
static func size_of(doc: Dictionary, id: String) -> int:
	var it := KitDoc.find_item(doc, id)
	match it.get("type", ""):
		_BOX:
			return StageBox.inputs(it["params"])
		_DESK:
			return MixingConsole.channels(it["params"])
	return 0


## The inputs a console takes: those plugged into it and those plugged into
## the stage boxes that run to it.
static func console_inputs(doc: Dictionary, console_id: String) -> int:
	var feeds := _feeds(doc, console_id)
	var n := 0
	for src in sources(doc):
		if feeds.has(src["to"]):
			n += int(src["width"])
	return n


## The first input of `target_id` with `count` free ones from it on, or 0.
static func free_input(doc: Dictionary, target_id: String, count: int = 1) -> int:
	var used := {}
	for src in sources(doc):
		if src["to"] == target_id:
			for i in int(src["width"]):
				used[int(src["input"]) + i] = true
	var run := 0
	for n in range(1, size_of(doc, target_id) + 1):
		run = 0 if used.has(n) else run + 1
		if run == count:
			return n - count + 1
	return 0


## The plug settings for new piece `id`: the free input of the nearest stage
## box that has one, else of the nearest console that has one; {"plug": ""}
## when there is nowhere to plug in.
static func auto_plug(doc: Dictionary, world: Dictionary, id: String) -> Dictionary:
	var count := width(KitDoc.find_item(doc, id))
	var from := _point(doc, world, id)
	for kind in [_BOX, _DESK]:
		var best := {}
		var best_d := INF
		for it in doc["items"]:
			if it["type"] != kind:
				continue
			var d := from.distance_squared_to(_point(doc, world, it["id"]))
			if d >= best_d:
				continue
			var n := free_input(doc, it["id"], count)
			if n > 0:
				best = {"plug": it["id"], "input": n}
				best_d = d
		if not best.is_empty():
			return best
	return {"plug": ""}


## Moves a copied piece, `item` in `doc` still holding its original's plug
## settings, to the first free input of the same target, or unplugs it when
## that has none. An unplugged one stays unplugged.
static func replug_copy(doc: Dictionary, item: Dictionary) -> void:
	var p: Dictionary = item["params"]
	if not p.has("plug") or p["plug"] == "":
		return
	var n := free_input(doc, p["plug"], width(item))
	if n > 0:
		p["input"] = float(n)
	else:
		p["plug"] = ""


## "Stage box", "Console"..., numbered in kit order ("Console 2") when there is
## more than one of its kind.
static func target_label(doc: Dictionary, id: String) -> String:
	var type: String = KitDoc.find_item(doc, id).get("type", "")
	var same: Array = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type).map(
		func(it: Dictionary) -> String: return it["id"])
	var name := "Console" if type == _DESK else "Stage box"
	return name if same.size() == 1 else "%s %d" % [name, same.find(id) + 1]


## Consoles with more inputs than channels, inputs with two cables in them and
## input numbers past the end of what they are on.
static func warnings(doc: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all := sources(doc)
	for it in doc["items"]:
		if it["type"] != _DESK:
			continue
		var feeds := _feeds(doc, it["id"])
		var ids := PackedStringArray()
		var n := 0
		for src in all:
			if feeds.has(src["to"]):
				ids.append(src["id"])
				n += int(src["width"])
		var channels := MixingConsole.channels(it["params"])
		if n > channels:
			ids.append(it["id"])
			out.append(_warning("channels", ids, "%d inputs, but the console has %d channels." % [n, channels]))
	var cables := {}  # [target, input] -> the ids plugged in there
	for src in all:
		if src["to"] == "":
			continue
		for i in int(src["width"]):
			(cables.get_or_add([src["to"], int(src["input"]) + i], []) as Array).append(src["id"])
	for key in cables:
		var there: Array = cables[key]
		if there.size() > 1:
			var where := "stage box" if KitDoc.find_item(doc, key[0])["type"] == _BOX else "console"
			out.append(_warning("busy_input", PackedStringArray(there + [key[0]]),
				"Two cables in input %d of the %s." % [key[1], where]))
	for src in all:
		if src["to"] == "":
			continue
		var size := size_of(doc, src["to"])
		if int(src["input"]) + int(src["width"]) - 1 <= size:
			continue
		var what := "%d-input stage box" if KitDoc.find_item(doc, src["to"])["type"] == _BOX else "%d-channel console"
		out.append(_warning("missing_input", PackedStringArray([src["id"], src["to"]]),
			"Input %d isn't on the %s." % [maxi(int(src["input"]), size + 1), what % size]))
	return out


static func _warning(kind: String, ids: PackedStringArray, message: String) -> Dictionary:
	return {"kind": kind, "ids": ids, "message": message}


## The ids whose inputs end up on console `id`: itself and its stage boxes.
static func _feeds(doc: Dictionary, id: String) -> Dictionary:
	var out := {id: true}
	for it in doc["items"]:
		if it["type"] == _BOX and it["params"]["console"] == id:
			out[it["id"]] = true
	return out


## How many inputs piece `item` takes, from its "input" on: 2 for a stereo DI
## box, which has two cables in and two out, else 1.
static func width(item: Dictionary) -> int:
	return DiBox.width(item["params"]) if item.get("type", "") == "di_box" else 1


## Where piece `id`'s cable leaves it, or its origin.
static func _point(doc: Dictionary, world: Dictionary, id: String) -> Vector3:
	var it := KitDoc.find_item(doc, id)
	var t := PartRegistry.get_type(it["type"])
	var anchor: Variant = t.cable_anchor(it["params"]) if t != null else null
	var xform: Transform3D = world["xforms"][id]
	return xform * (anchor as Vector3) if anchor != null else xform.origin
