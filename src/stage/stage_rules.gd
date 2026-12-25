class_name StageRules
## The rules for each stage setting's own stage settings
## (environment.stage, and room.saved.<setting>.stage while another setting
## is in use), and for the Built for you pieces laid out from them and from
## the riser's settings (StageLayout).

## The "built" marks a Built for you piece carries on its item.
const BUILT := ["stage", "riser", "canopy"]
## The stage's structure: what the two ways of building it swap. A deck
## built for the riser isn't: the riser follows its own settings either way.
const STRUCTURE := ["stage_deck", "stage_stairs", "loading_ramp", "loading_dock", "pa_wing"]
## The refusals (refusal).
const MOVE_ONE := "Choose Deck by deck on the Kit tab to move a single deck."
const RISER_OWN := "The riser is built from its settings on the Kit tab."
const OVERLAP := "Decks can't overlap."
const CEILING := "The truss would go through the ceiling."
const THROUGH_STAGE := "The truss would go through the stage."
const TOWER_ON_GROUND := "A truss tower stands on the ground, not on the stage."
const NO_ANCHOR := "Outdoors a chain hoist hangs from the roof canopy's grid."
## The rig: truss pieces, towers and hoists, which sync keeps in step with
## each other (_sync_rig) and refusal checks (_rig_fault).
const RIG := ["box_truss", "truss_corner", "truss_tower", "chain_hoist"]
## Metres two tops' footprints may overlap each way and still not count.
const OVERLAP_SLACK := 0.01
## The pieces with a top to stand on at their own height: none of them may go
## through another at one level (OVERLAP).
const STANDING := ["stage_deck", "pa_wing", "loading_dock"]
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


## Brings the stage in line after the setting at `path` changed from
## `before`: on a stage a new way of building swaps the structure
## (switch_build); the stage's and the riser's width and depth snap to the
## deck grid (a stage slider with the walls on stays inside the hall, as the
## hall's limit has it); then, on a stage, a change to the setting, the deck
## set, the stage or the riser lays the Built for you pieces out again
## (relay). Last the surface follows (sync), so what reads it next (a trap's
## height) sees the new stage.
static func after_setting(doc: Dictionary, path: String, before: Variant = null) -> void:
	var env: Dictionary = doc["environment"]
	if path == "environment.stage.build" and Setting.has_stage(env) and before != env["stage"]["build"]:
		switch_build(doc)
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


## Switches the stage's structure (STRUCTURE) to the way of building it now
## has (environment.stage.build), each way keeping its own layout:
## - to "decks", the first time (nothing put aside), the stage Built for you
##   laid out becomes the user's own, as it is; after that the layout put
##   aside (stage.kept) comes back in its place;
## - to "auto", the structure is put aside in stage.kept, for relay to lay
##   the stage out from the sliders.
## The riser's decks stay the riser's either way.
static func switch_build(doc: Dictionary) -> void:
	var stage: Dictionary = doc["environment"]["stage"]
	var items: Array = []
	if stage["build"] == "auto":
		var aside: Array = []
		for it: Dictionary in doc["items"]:
			(aside if is_structure(it) else items).append(it)
		doc["items"] = items
		stage["kept"] = aside
		return
	var kept: Array = stage["kept"]
	var at := -1
	for it: Dictionary in doc["items"]:
		if it.get("built", "") != "stage":
			items.append(it)
		elif kept.is_empty():
			it.erase("built")
			items.append(it)
		elif at < 0:
			at = items.size()
	if at < 0:
		at = items.size()
	doc["items"] = items.slice(0, at) + kept + items.slice(at)
	stage["kept"] = []


## Whether item `it` is part of the stage's structure (STRUCTURE).
static func is_structure(it: Dictionary) -> bool:
	return STRUCTURE.has(it["type"]) and it.get("built", "") != "riser"


## Deck by deck: the stage's structure laid out again from the sliders
## (StageLayout.stage_specs), the user's own to build on, in place of the
## custom layout; then the riser is laid out on it (relay). The old pieces'
## ids go to new ones of their type in order, as relay hands them on.
## Nothing happens in Built for you, or with no stage.
static func start_again(doc: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	if not Setting.has_stage(env) or env["stage"]["build"] != "decks":
		return
	var old := {}
	var kept: Array = []
	var at := -1
	for it: Dictionary in doc["items"]:
		if is_structure(it):
			if at < 0:
				at = kept.size()
			(old.get_or_add(_key("", it["type"]), []) as Array).append(it["id"])
		else:
			kept.append(it)
	if at < 0:
		at = kept.size()
	var specs: Array[Dictionary] = []
	for spec in StageLayout.stage_specs(env):
		if STRUCTURE.has(spec["type"]):
			specs.append(spec.merged({"built": ""}, true))
	var fresh: Array = []
	_add_built(doc, fresh, specs, old)
	doc["items"] = kept.slice(0, at) + fresh + kept.slice(at)
	relay(doc)


## Lays the Built for you pieces out again from the settings: with build
## "auto" the stage's and the riser's ("built" "stage" and "riser"), with
## "decks" the riser's alone. The riser stands on the highest top under its
## centre of the stage pieces it doesn't build (StageSurface.under): the
## stage just laid out, or the decks laid by hand. The old pieces' ids go to
## new ones of their own kind and type, in order, so a piece that only moved
## is moved, not rebuilt, and is never rebuilt as another (a ramp as a wing,
## a riser deck as a stage deck); any more get new ids. The new pieces take
## the old ones' place in the item order.
static func relay(doc: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	var kinds := _relaid(env)
	var old := {}
	var kept: Array = []
	var at := -1
	for it: Dictionary in doc["items"]:
		var kind: String = it.get("built", "")
		if kinds.has(kind):
			if at < 0:
				at = kept.size()
			(old.get_or_add(_key(kind, it["type"]), []) as Array).append(it["id"])
		else:
			kept.append(it)
	if at < 0:
		at = kept.size()
	var fresh: Array = []
	if kinds.has("stage"):
		_add_built(doc, fresh, StageLayout.stage_specs(env), old)
	var riser: Dictionary = env["riser"]
	if Setting.has_stage(env) and riser["enabled"]:
		var below := StageSurface.tops({"environment": env, "items": kept + fresh})
		var base := StageSurface.under(below, float(riser["x"]), float(riser["z"]))
		_add_built(doc, fresh, StageLayout.riser_specs(env, base), old)
	doc["items"] = kept.slice(0, at) + fresh + kept.slice(at)


## The kinds of built piece relay lays out in `env`: the stage's and the
## riser's in Built for you, the riser's alone Deck by deck.
static func _relaid(env: Dictionary) -> Array[String]:
	var kinds: Array[String] = ["riser"]
	if env["stage"]["build"] != "decks":
		kinds.push_front("stage")
	return kinds


## Where relay keeps the old ids of built pieces of `kind` and `type_id`.
static func _key(kind: String, type_id: String) -> String:
	return kind + "/" + type_id


## `specs` as pieces at the end of `fresh`, each taking the next id of `old`
## (_key -> ids) for its kind and type while there are any. A spec with a
## "built" mark ("" for none) gives it to its piece.
static func _add_built(doc: Dictionary, fresh: Array, specs: Array[Dictionary], old: Dictionary) -> void:
	for spec in specs:
		var t := PartRegistry.get_type(spec["type"])
		var ids: Array = old.get(_key(spec["built"], spec["type"]), [])
		var it := {
			"id": ids.pop_front() if not ids.is_empty() else KitDoc.new_id(),
			"type": spec["type"],
			"params": ParamDef.sanitize(t.params, spec["params"], doc["free_mode"]),
			"placement": spec["placement"],
			"locked": false,
		}
		if spec["built"] != "":
			it["built"] = spec["built"]
		fresh.append(it)


## Why `after`, an edit of the kit `before`, can't be made, or "" when it can:
## - a piece Built for you lays out (the stage's in Built for you, the
##   riser's either way) moved, removed, edited or copied, so that it is no
##   longer as its settings lay it out (relay): MOVE_ONE, or RISER_OWN;
## - two of the decks, PA wings and loading dock (STANDING) newly through
##   each other at one level, their footprints overlapping by more than
##   OVERLAP_SLACK each way and their tops less than a deck's frame
##   (StageDecks.THICKNESS) apart: OVERLAP;
## - a truss piece, tower or hoist newly at fault (_rig_fault): through the
##   ceiling or the stage, a tower on the stage, a hoist with nothing to
##   hang from.
## An edit that left every stage piece as it was (sync kept the surface)
## needs no look.
static func refusal(before: Dictionary, after: Dictionary) -> String:
	var ea: Dictionary = after["environment"]
	if ea.has("surface") and is_same(ea["surface"], before["environment"].get("surface")):
		return ""
	if Setting.has_stage(ea):
		var kinds := _relaid(ea)
		var touched := false
		for kind in kinds:
			touched = touched or _built(after, kind) != _built(before, kind)
		if touched:
			# As its settings lay it out: what relay makes of it.
			var laid := {"environment": ea.duplicate(), "items": (after["items"] as Array).duplicate(true), "free_mode": after["free_mode"]}
			relay(laid)
			sync(laid)
			for kind in kinds:
				if _built(after, kind) != _built(laid, kind):
					return MOVE_ONE if kind == "stage" else RISER_OWN
	var overlap := _top_overlap(before, after)
	return overlap if overlap != "" else _rig_refusal(before, after)


## The pieces of `doc` built for you as `kind`, in item order.
static func _built(doc: Dictionary, kind: String) -> Array:
	return doc["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == kind)


## OVERLAP when a deck, wing or dock (STANDING) of `after` that is new or
## changed since `before` is through another at its level (through), and the
## two weren't so in `before`; else "".
static func _top_overlap(before: Dictionary, after: Dictionary) -> String:
	var was := {}
	for it: Dictionary in before["items"]:
		if STANDING.has(it["type"]) and it["placement"]["kind"] == "floor":
			was[it["id"]] = it
	var decks: Array = []
	var moved: Array[int] = []
	for it: Dictionary in after["items"]:
		if not STANDING.has(it["type"]) or it["placement"]["kind"] != "floor":
			continue
		if was.get(it["id"], {}) != it:
			moved.append(decks.size())
		decks.append(it)
	for i in moved:
		for j in decks.size():
			if j != i and through(decks[i], decks[j]):
				var a: Dictionary = was.get(decks[i]["id"], {})
				var b: Dictionary = was.get(decks[j]["id"], {})
				if a.is_empty() or b.is_empty() or not through(a, b):
					return OVERLAP
	return ""


## Whether `a` and `b`, each a deck, a PA wing or the loading dock
## (STANDING), are through each other at one level: at one level (at_level),
## their tops (StageSurface.SOURCES) overlapping by more than OVERLAP_SLACK
## each way.
static func through(a: Dictionary, b: Dictionary) -> bool:
	if not at_level(a, b):
		return false
	var ra: Rect2 = (StageSurface.SOURCES[a["type"]]["rect"] as Callable).call(a)
	var rb: Rect2 = (StageSurface.SOURCES[b["type"]]["rect"] as Callable).call(b)
	return minf(ra.end.x, rb.end.x) - maxf(ra.position.x, rb.position.x) > OVERLAP_SLACK \
		and minf(ra.end.y, rb.end.y) - maxf(ra.position.y, rb.position.y) > OVERLAP_SLACK


## Whether `a` and `b` (STANDING) are at one level: their tops less than a
## deck's frame (StageDecks.THICKNESS) apart.
static func at_level(a: Dictionary, b: Dictionary) -> bool:
	return absf(float(a["params"]["height"]) - float(b["params"]["height"])) < StageDecks.THICKNESS - StageSurface.EDGE


## The first fault (_rig_fault) of a truss piece, tower or hoist of
## `after` that it didn't have in `before` (a piece new, moved, or with a
## deck raised under it); "" when there is none. One that was already at
## fault so (a file made elsewhere) doesn't stop an edit.
static func _rig_refusal(before: Dictionary, after: Dictionary) -> String:
	var faults := {}
	for it: Dictionary in after["items"]:
		if RIG.has(it["type"]):
			var fault := _rig_fault(after, it)
			if fault != "":
				faults[it["id"]] = fault
	if faults.is_empty():
		return ""
	var was := {}
	for it: Dictionary in before["items"]:
		if faults.has(it["id"]):
			was[it["id"]] = _rig_fault(before, it)
	for it: Dictionary in after["items"]:
		if faults.has(it["id"]) and was.get(it["id"], "") != faults[it["id"]]:
			return faults[it["id"]]
	return ""


## What is wrong with `it`, a truss piece, tower or hoist of `doc`, or "":
## - a truss piece whose top is over the hall's ceiling indoors (the
##   setting's room height, walls on or off): CEILING; a box truss carrying
##   a hoist counts the hoist's body (ChainHoist.BODY) in its top, so the
##   hoist's chain is never less than nothing;
## - one whose trim is under a standing top of the surface its footprint
##   reaches over (TrussCommon.reaches_over, by more than a micrometre):
##   THROUGH_STAGE;
## - a tower taller than the hall indoors (its room height, walls on or
##   off): CEILING;
## - a tower whose base plate reaches over a standing top: TOWER_ON_GROUND;
## - outdoors, a hoist with nothing to hang from (hoist_anchor): NO_ANCHOR.
static func _rig_fault(doc: Dictionary, it: Dictionary) -> String:
	var env: Dictionary = doc["environment"]
	var p: Dictionary = it["params"]
	if it["type"] == "chain_hoist":
		return NO_ANCHOR if Setting.is_outdoor(env) and is_nan(_hoist_top(doc, it)) else ""
	if it["placement"]["kind"] != "floor":
		return ""
	var low := 0.0
	var pts: PackedVector2Array
	if it["type"] == "truss_tower":
		if not Setting.is_outdoor(env) and float(p["height"]) > float(env["room"]["height"]) + StageSurface.EDGE:
			return CEILING
		pts = TrussTower.plate_corners(it)
	else:
		low = float(p["trim"])
		if not Setting.is_outdoor(env):
			var top := low + TrussCommon.SIZE + (ChainHoist.BODY.y if _carries_hoist(doc, it["id"]) else 0.0)
			if top > float(env["room"]["height"]) + StageSurface.EDGE:
				return CEILING
		pts = TrussCommon.corners(it, TrussCommon.size_of(it))
	for top: Dictionary in env.get("surface", []):
		if top["stand"] and float(top["y"]) > low + StageSurface.EDGE:
			var r := Rect2(top["x0"], top["z0"], float(top["x1"]) - float(top["x0"]), float(top["z1"]) - float(top["z0"]))
			if TrussCommon.reaches_over(pts, r, StageSurface.EDGE):
				return TOWER_ON_GROUND if it["type"] == "truss_tower" else THROUGH_STAGE
	return ""


## Whether a chain hoist of `doc` stands on the truss `truss_id`.
static func _carries_hoist(doc: Dictionary, truss_id: String) -> bool:
	for it: Dictionary in doc["items"]:
		if it["type"] == "chain_hoist" and it["placement"]["kind"] == "mount" and it["placement"]["parent"] == truss_id:
			return true
	return false


## The height chain hoists in `env` hang from at `spot` (a point on the
## truss they stand on): indoors the hall's ceiling, the setting's own room
## height whether the walls show or not; outdoors nothing yet (NAN).
static func hoist_anchor(env: Dictionary, _spot: Vector3) -> float:
	return NAN if Setting.is_outdoor(env) else float(env["room"]["height"])


## The height chain hoist `it` of `doc` hangs from (hoist_anchor), at its
## spot on its box truss worked out from the truss's placement
## (TrussCommon.pick_spot); NAN when it hangs from nothing, or stands on no
## truss on the floor.
static func _hoist_top(doc: Dictionary, it: Dictionary) -> float:
	var spot: Variant = _hoist_spot(doc, it)
	return NAN if spot == null else hoist_anchor(doc["environment"], spot)


## Where chain hoist `it` of `doc` stands on its truss, or null.
static func _hoist_spot(doc: Dictionary, it: Dictionary) -> Variant:
	var p: Dictionary = it["placement"]
	if p["kind"] != "mount":
		return null
	var truss := KitDoc.find_item(doc, p["parent"])
	if truss.is_empty() or truss["type"] != "box_truss" or truss["placement"]["kind"] != "floor":
		return null
	return TrussCommon.pick_spot(truss, p["socket"], float(p["along"]))


## Keeps the rig in step: each tower's sleeve at the trim of the first truss
## piece with an end face against its sleeve block (TrussTower.sleeve_faces),
## else 0 (the block parks); each hoist's chain from its body's top
## (ChainHoist.BODY, on its truss: _hoist_spot) up to what it hangs from
## (hoist_anchor), else 0. Rounded to a micrometre, as a deck's base.
static func _sync_rig(doc: Dictionary) -> void:
	var trusses: Array[Dictionary] = []
	var towers: Array[Dictionary] = []
	var hoists: Array[Dictionary] = []
	for it: Dictionary in doc["items"]:
		if TrussCommon.PIECES.has(it["type"]) and it["placement"]["kind"] == "floor":
			trusses.append(it)
		elif it["type"] == "truss_tower" and it["placement"]["kind"] == "floor":
			towers.append(it)
		elif it["type"] == "chain_hoist":
			hoists.append(it)
	var free: bool = doc.get("free_mode", false)
	if not towers.is_empty():
		var sleeve_def := PartRegistry.get_type("truss_tower").param("sleeve")
		var ends := trusses.map(func(t: Dictionary) -> Array: return TrussCommon.faces(t))
		for tower in towers:
			var sleeve := 0.0
			var faces := TrussTower.sleeve_faces(tower)
			for i in trusses.size():
				if TrussCommon.meets(ends[i], faces):
					sleeve = float(trusses[i]["params"]["trim"])
					break
			tower["params"]["sleeve"] = sleeve_def.clamp_value(sleeve, free)
	if not hoists.is_empty():
		var chain_def := PartRegistry.get_type("chain_hoist").param("chain")
		for hoist in hoists:
			var chain := 0.0
			var spot: Variant = _hoist_spot(doc, hoist)
			if spot != null:
				var top := hoist_anchor(doc["environment"], spot)
				if not is_nan(top):
					chain = roundf((top - (spot as Vector3).y - ChainHoist.BODY.y) * 1e6) / 1e6
			hoist["params"]["chain"] = chain_def.clamp_value(chain, free)


## Works out what follows from the stage pieces: each deck stands at the
## nearest quarter turn, however it was turned (a field, a turn, a file), as
## its footprint and top are; each deck's legs reach the highest other top
## under its centre lower than its own by at least a deck's frame
## (StageDecks.THICKNESS), or the ground; then
## environment.surface is the setting's tops (StageSurface.tops); last the
## rig follows (_sync_rig: towers' sleeves, hoists' chains). When `before`
## (the kit this one was made from) has the same stage pieces, the same
## setting, the same riser and the same hall height, its surface is the
## surface: a drum drag does no stage work. When it has other stage pieces
## but the same built ones, the built ones are laid out again first
## (_follow).
static func sync(doc: Dictionary, before: Dictionary = {}) -> void:
	var env: Dictionary = doc["environment"]
	if not before.is_empty():
		if _same_stage(doc, before):
			env["surface"] = before["environment"]["surface"]
			return
		_follow(doc, before)
	var decks := {}
	for it: Dictionary in doc["items"]:
		if it["type"] == "stage_deck":
			var p: Dictionary = it["placement"]
			if p["kind"] == "floor":
				p["rot_y"] = roundf(float(p["rot_y"]) / 90.0) * 90.0
			decks[it["id"]] = it
	var tops := StageSurface.tops(doc)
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
	_sync_rig(doc)


## With the riser on, when an edit (`doc`, made from `before`) changed stage
## pieces but none of those Built for you lays out (relay): lays them out
## again, so the riser stands on what is under its centre now, and a deck
## raised, moved or removed there carries it up or down in the same edit. An
## edit of a built piece itself is left as it is, for refusal to refuse.
static func _follow(doc: Dictionary, before: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	if not Setting.has_stage(env) or not env["riser"]["enabled"]:
		return
	for kind in _relaid(env):
		if _built(doc, kind) != _built(before, kind):
			return
	relay(doc)


## Whether `a` and `b` have the same stage pieces in the same order (each
## the same item: id, type, params, placement, build mark), the same
## setting, the same riser and the same hall height (hoists hang from its
## ceiling), and `b` a surface.
static func _same_stage(a: Dictionary, b: Dictionary) -> bool:
	var ea: Dictionary = a["environment"]
	var eb: Dictionary = b["environment"]
	if not eb.has("surface") or ea["mode"] != eb["mode"] or ea["riser"] != eb["riser"] \
			or ea["room"]["height"] != eb["room"]["height"]:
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
