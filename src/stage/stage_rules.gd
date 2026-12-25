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
## the Built for you pieces out again (relay).
static func after_setting(doc: Dictionary, path: String) -> void:
	snap_sizes(doc, path.begins_with("environment.stage."))
	if not Setting.has_stage(doc["environment"]):
		return
	if path in ["environment.mode", "environment.deck_set"] or path.begins_with("environment.stage.") \
			or path.begins_with("environment.riser."):
		relay(doc)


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
## "decks" the riser's alone. The old pieces' ids go to the new ones in
## order, so a piece that only moved is moved, not rebuilt; any more get new
## ids. The new pieces take the old ones' place in the item order.
static func relay(doc: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	var kinds := ["riser"] if env["stage"]["build"] == "decks" else ["stage", "riser"]
	var specs: Array[Dictionary] = []
	if kinds.has("stage"):
		specs.append_array(StageLayout.stage_specs(env))
	specs.append_array(StageLayout.riser_specs(env))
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
	for i in specs.size():
		var spec := specs[i]
		var t := PartRegistry.get_type(spec["type"])
		fresh.append({
			"id": old_ids[i] if i < old_ids.size() else KitDoc.new_id(),
			"type": spec["type"],
			"params": ParamDef.sanitize(t.params, spec["params"], doc["free_mode"]),
			"placement": spec["placement"],
			"locked": false,
			"built": spec["built"],
		})
	doc["items"] = kept.slice(0, at) + fresh + kept.slice(at)
