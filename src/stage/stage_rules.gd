class_name StageRules
## The rules for each stage setting's own stage settings
## (environment.stage, and room.saved.<setting>.stage while another setting
## is in use), and for the Built for you pieces laid out from them and from
## the riser's settings (StageLayout).

## The "built" marks a Built for you piece carries on its item.
const BUILT := ["stage", "riser", "canopy"]
## A first visit's stage, [width, depth] in metres: 8 × 6 m, or 24 × 20 ft.
const FIRST_SIZE := {"metric": [8.0, 6.0], "imperial": [7.3152, 6.096]}


## The stage a setting ("stage" or "outdoor") starts with on a first visit,
## with decks of `deck_set` ("metric" or "imperial"). Anything else is
## indoors. Outdoors the decks have phenolic tops and no skirt.
static func defaults(mode: String, deck_set: String) -> Dictionary:
	var outdoor := mode == "outdoor"
	var size: Array = FIRST_SIZE.get(deck_set, FIRST_SIZE["imperial"])
	return {
		"width": size[0], "depth": size[1], "height": 0.6, "build": "auto", "top": "phenolic" if outdoor else "black",
		"stairs": true, "ramp": false, "wings": false, "canopy": false, "skirt": not outdoor, "kept": [],
	}


## `raw` (a file's stage dict) made safe: each setting within its limits, and
## the setting's defaults for anything missing or bad. "kept" is left empty:
## KitFile cleans its pieces as it cleans the kit's.
static func clean(raw: Variant, mode: String, deck_set: String) -> Dictionary:
	var out := defaults(mode, deck_set)
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k: String in out:
		var v: Variant = KitStore.coerce_setting("environment.stage." + k, raw.get(k))
		if v != null:
			out[k] = v
	return out


## Brings the stage in line after the setting at `path` changed: the stage's
## and the riser's width and depth snap to the deck grid (a stage slider with
## the walls on stays inside the hall, as the hall's limit has it), then, on
## a stage, a change to the setting, the deck set, the stage or the riser lays
## the Built for you pieces out again (relay). Last the surface follows
## (sync), so what reads it next (a trap's height) sees the new stage.
static func after_setting(doc: Dictionary, path: String) -> void:
	snap_sizes(doc, path.begins_with("environment.stage."))
	if Setting.has_stage(doc["environment"]) and (path in ["environment.mode", "environment.deck_set"]
			or path.begins_with("environment.stage.") or path.begins_with("environment.riser.")):
		relay(doc)
	sync(doc)


## The stage's and the riser's width and depth to the nearest whole steps of
## the deck set's grid, within their limits (8-64 ft and 8-48 ft are inside
## the 2-20 m and 2-15 m limits). With `in_hall`, on the indoor stage with the
## walls on, the stage also stays inside the hall: no wider than the room, and
## short of the audience floor in front of it. Without it the hall grows round
## the stage instead (RoomRules.enforce).
static func snap_sizes(doc: Dictionary, in_hall: bool = false) -> void:
	var env: Dictionary = doc["environment"]
	var deck_set: String = env["deck_set"]
	var room: Dictionary = env["room"]
	var hall: bool = in_hall and env["mode"] == "stage" and RoomGeometry.enabled(env)
	var room_sides := {"width": float(room["width"]), "depth": float(room["length"]) - RoomRules.AUDIENCE_FLOOR}
	for what in ["stage", "riser"]:
		var d: Dictionary = env[what]
		for side: String in ["width", "depth"]:
			var rule: Dictionary = KitStore._SETTINGS["environment.%s.%s" % [what, side]]
			var lo: float = rule["min"]
			var hi: float = rule["max"]
			if hall and what == "stage":
				hi = maxf(lo, minf(hi, room_sides[side]))
			var v := StageDecks.snap(float(d[side]), deck_set, lo, hi)
			# Only what moved: a size on the grid keeps its exact value.
			if absf(v - float(d[side])) > 1e-9:
				d[side] = v


## Lays the Built for you pieces out again from the settings: with build
## "auto" the stage's and the riser's ("built" "stage" and "riser"), with
## "decks" the riser's alone. The riser stands on the highest top under its
## centre of the stage pieces it doesn't build (StageSurface.under): the
## stage just laid out, or the decks laid by hand. The old pieces' ids go to
## the new ones in order, so a piece that only moved is moved, not rebuilt;
## any more get new ids. The new pieces take the old ones' place in the item
## order.
static func relay(doc: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	var kinds := ["riser"] if env["stage"]["build"] == "decks" else ["stage", "riser"]
	var old_ids: Array[String] = []
	var kept: Array = []
	var at := -1
	for it: Dictionary in doc["items"]:
		if kinds.has(it.get("built", "")):
			if at < 0:
				at = kept.size()
			old_ids.append(it["id"])
		else:
			kept.append(it)
	if at < 0:
		at = kept.size()
	var fresh: Array = []
	if kinds.has("stage"):
		_add_built(doc, fresh, StageLayout.stage_specs(env), old_ids)
	var riser: Dictionary = env["riser"]
	if Setting.has_stage(env) and riser["enabled"]:
		var below := StageSurface.tops({"environment": env, "items": kept + fresh})
		var base := StageSurface.under(below, float(riser["x"]), float(riser["z"]))
		_add_built(doc, fresh, StageLayout.riser_specs(env, base), old_ids)
	doc["items"] = kept.slice(0, at) + fresh + kept.slice(at)


## `specs` as built pieces at the end of `fresh`, taking the next of
## `old_ids` while there are any.
static func _add_built(doc: Dictionary, fresh: Array, specs: Array[Dictionary], old_ids: Array[String]) -> void:
	for spec in specs:
		var i := fresh.size()
		var t := PartRegistry.get_type(spec["type"])
		fresh.append({
			"id": old_ids[i] if i < old_ids.size() else KitDoc.new_id(),
			"type": spec["type"],
			"params": ParamDef.sanitize(t.params, spec["params"], doc["free_mode"]),
			"placement": spec["placement"],
			"locked": false,
			"built": spec["built"],
		})


## Works out what follows from the stage pieces: each deck's legs reach the
## highest other top under its centre lower than its own by at least a
## deck's frame (StageDecks.THICKNESS), or the ground; then
## environment.surface is the setting's tops (StageSurface.tops). When
## `before` (the kit this one was made from) has the same stage pieces, the
## same setting and the same riser, its surface is the surface: a drum drag
## does no stage work.
static func sync(doc: Dictionary, before: Dictionary = {}) -> void:
	var env: Dictionary = doc["environment"]
	if not before.is_empty() and _same_stage(doc, before):
		env["surface"] = before["environment"]["surface"]
		return
	var tops := StageSurface.tops(doc)
	var decks := {}
	for it: Dictionary in doc["items"]:
		if it["type"] == "stage_deck":
			decks[it["id"]] = it
	if not decks.is_empty():
		var base_def := PartRegistry.get_type("stage_deck").param("base")
		# A deck no higher than the lowest top over it stands on the ground.
		var lowest := INF
		for top in tops:
			if top["stand"]:
				lowest = minf(lowest, float(top["y"]))
		for top in tops:
			var deck: Dictionary = decks.get(top["id"], {})
			if deck.is_empty():
				continue
			var y := float(top["y"])
			var under := 0.0
			if y - StageDecks.THICKNESS + StageSurface.EDGE >= lowest:
				var cx := (float(top["x0"]) + float(top["x1"])) * 0.5
				var cz := (float(top["z0"]) + float(top["z1"])) * 0.5
				# Rounded to a micrometre, so float noise never reaches the leg rules.
				under = roundf(StageSurface.under(tops, cx, cz, y) * 1e6) / 1e6
			var base: float = base_def.clamp_value(under, doc["free_mode"])
			deck["params"]["base"] = base
			top["base"] = base
	env["surface"] = tops


## Whether `a` and `b` have the same stage pieces in the same order (each
## the same item: id, type, params, placement, build mark), the same setting
## and the same riser, and `b` a surface.
static func _same_stage(a: Dictionary, b: Dictionary) -> bool:
	var ea: Dictionary = a["environment"]
	var eb: Dictionary = b["environment"]
	if not eb.has("surface") or ea["mode"] != eb["mode"] or ea["riser"] != eb["riser"]:
		return false
	var ia: Array = a["items"]
	var ib: Array = b["items"]
	if ia.size() == ib.size():
		# Most edits change a piece or two in place: only those need a look.
		for i in ia.size():
			if ia[i] != ib[i] and (Setting.is_stage_type(ia[i]["type"]) or Setting.is_stage_type(ib[i]["type"])):
				return false
		return true
	var j := 0
	for it: Dictionary in ia:
		if not Setting.is_stage_type(it["type"]):
			continue
		while j < ib.size() and not Setting.is_stage_type(ib[j]["type"]):
			j += 1
		if j >= ib.size() or it != ib[j]:
			return false
		j += 1
	while j < ib.size():
		if Setting.is_stage_type(ib[j]["type"]):
			return false
		j += 1
	return true
