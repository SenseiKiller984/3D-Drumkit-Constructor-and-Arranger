class_name StageRules
## The rules for each stage setting's own stage settings
## (environment.stage, and room.saved.<setting>.stage while another setting
## is in use), and for the Built for you pieces laid out from them and from
## the riser's settings (StageLayout). The rig's own rules are StageRig's.

## The "built" marks a Built for you piece carries on its item.
const BUILT := ["stage", "riser", "canopy"]
## The stage's structure: what the two ways of building it swap. A deck
## built for the riser isn't: the riser follows its own settings either way.
const STRUCTURE := ["stage_deck", "stage_stairs", "loading_ramp", "loading_dock", "pa_wing"]
## The refusals (refusal).
const MOVE_ONE := "Choose Deck by deck on the Kit tab to move a single deck."
const RISER_OWN := "The riser is built from its settings on the Kit tab."
const CANOPY_OWN := "The roof canopy sizes itself round the stage in Built for you. Choose Deck by deck on the Kit tab to size it by hand."
const OVERLAP := "Decks can't overlap."
## Metres two tops' footprints may overlap each way and still not count.
const OVERLAP_SLACK := 0.01
## The pieces with a top to stand on at their own height: none of them may go
## through another at one level (OVERLAP).
const STANDING := ["stage_deck", "pa_wing", "loading_dock"]
## The pieces a stage is climbed by: stairs and ramps stand on the ground at
## a top's edge, and can't go through another piece of the structure
## (STEPS_OVERLAP).
const STEPS := ["stage_stairs", "loading_ramp"]
const STEPS_OVERLAP := "Stairs and ramps can't overlap other stage pieces."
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
## (relay; the canopy switch also puts the canopy up Deck by deck). Last the
## surface follows (sync), so what reads it next (a trap's height) sees the
## new stage.
static func after_setting(doc: Dictionary, path: String, before: Variant = null) -> void:
	var env: Dictionary = doc["environment"]
	if path == "environment.stage.build" and Setting.has_stage(env) and before != env["stage"]["build"]:
		switch_build(doc)
	snap_sizes(doc, path.begins_with("environment.stage."))
	if Setting.has_stage(doc["environment"]) and (path in ["environment.mode", "environment.deck_set"]
			or path.begins_with("environment.stage.") or path.begins_with("environment.riser.")):
		relay(doc, path == "environment.stage.canopy")
	sync(doc)


## The stage's and the riser's width and depth to the nearest whole steps of
## the deck set's grid, within their limits (8-64 ft and 8-48 ft are inside
## the 2-20 m and 2-15 m limits). With `in_hall`, on the indoor stage with the
## walls on, the stage also stays inside the hall: no wider than the room, and
## short of the audience floor in front of it, leaving room for what stands
## round its decks (the stairs, the ramp, the PA wings, the dock, the truss),
## as far out as it does now. Without it the hall grows round the stage
## instead (RoomRules.enforce).
static func snap_sizes(doc: Dictionary, in_hall: bool = false) -> void:
	var env: Dictionary = doc["environment"]
	var deck_set: String = env["deck_set"]
	var room: Dictionary = env["room"]
	var hall: bool = in_hall and env["mode"] == "stage" and RoomGeometry.enabled(env)
	var room_sides := {"width": float(room["width"]), "depth": float(room["length"]) - RoomRules.AUDIENCE_FLOOR}
	if hall:
		var beyond := _beyond_the_decks(env)
		room_sides["width"] -= beyond[0]
		room_sides["depth"] -= beyond[1]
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


## How much wider (as the hall centred on x 0 has it: twice its furthest
## side) and deeper the whole outline of `env`'s surface is than its "the
## stage" decks, [across, deep], in the doc's own numbers; zero with no decks.
static func _beyond_the_decks(env: Dictionary) -> Array[float]:
	var side := [0.0, 0.0]  # [the decks', everything's]
	var lo := [INF, INF]
	var hi := [-INF, -INF]
	var any := false
	for top: Dictionary in env["surface"]:
		var k := 0 if top["name"] == "the stage" else 1
		any = any or k == 0
		for i in range(k, 2):
			side[i] = maxf(side[i], maxf(-float(top["x0"]), float(top["x1"])))
			lo[i] = minf(lo[i], float(top["z0"]))
			hi[i] = maxf(hi[i], float(top["z1"]))
	if not any:
		return [0.0, 0.0]
	return [maxf(2.0 * (side[1] - side[0]), 0.0), maxf((hi[1] - lo[1]) - (hi[0] - lo[0]), 0.0)]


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
## "auto" the stage's, the riser's and the roof canopy's ("built" "stage",
## "riser" and "canopy"), with "decks" the riser's alone. The riser stands
## on the highest top under its centre of the stage pieces it doesn't build
## (StageSurface.under): the stage just laid out, or the decks laid by hand.
## The canopy goes up outdoors with its switch on (StageLayout.canopy), over
## the stage just laid out, with its scrims when it is new, none on a wall
## the stairs or the ramp come through (StageLayout.open_walls); a wall they
## come to come through has its scrim taken down, and none is hung back when
## they go. Deck by deck it keeps its size and its scrims, and goes up only
## with `place` (the switch just turned on) when there is none. With its
## switch on and none built for it, the first roof canopy there (a file's)
## is the kit's, bare as it was, and none goes up beside it. With its
## switch off, or not outdoors, there is none.
## The old pieces' ids go to new ones of their own kind and type, in order,
## so a piece that only moved is moved, not rebuilt, and is never rebuilt as
## another (a ramp as a wing, a riser deck as a stage deck); any more get
## new ids, and what was on an old piece left over goes with it. The new
## pieces take the old ones' place in the item order.
static func relay(doc: Dictionary, place := false) -> void:
	var env: Dictionary = doc["environment"]
	var kinds := _relaid(env)
	var canopy := Setting.is_outdoor(env) and bool(env["stage"]["canopy"])
	var cleared := kinds.duplicate()
	if not canopy and not cleared.has("canopy"):
		cleared.append("canopy")
	if canopy and _built(doc, "canopy").is_empty():
		for it: Dictionary in doc["items"]:
			if it["type"] == "roof_canopy" and it["placement"]["kind"] == "floor":
				it["built"] = "canopy"
				break
	var old := {}
	var kept: Array = []
	var at := -1
	var was := {}
	for it: Dictionary in doc["items"]:
		var kind: String = it.get("built", "")
		if kind == "canopy" and was.is_empty():
			was = it
		if cleared.has(kind):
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
	var gone := {}
	if canopy and (kinds.has("canopy") or (place and was.is_empty())):
		var reused: bool = not old.get(_key("canopy", "roof_canopy"), []).is_empty()
		_add_built(doc, fresh, [StageLayout.canopy(StageSurface.tops({"environment": env, "items": kept + fresh}))], old)
		var laid: Dictionary = fresh[-1]
		var open := StageLayout.open_walls(laid, kept + fresh)
		if not reused:
			_add_built(doc, fresh, StageLayout.canopy_scrims(laid["id"], open), {})
		else:
			var had := StageLayout.open_walls(was, doc["items"])
			for it: Dictionary in kept:
				var p: Dictionary = it["placement"]
				if it["type"] == "scrim_wall" and p["kind"] == "mount" and p["parent"] == laid["id"] \
						and open.has(p["socket"]) and not had.has(p["socket"]):
					gone[it["id"]] = true
	var items: Array = kept.slice(0, at) + fresh + kept.slice(at)
	for ids: Array in old.values():
		for id: String in ids:
			for d in KitDoc.descendants_of(doc, id):
				gone[d] = true
	doc["items"] = items if gone.is_empty() else items.filter(func(it: Dictionary) -> bool: return not gone.has(it["id"]))


## The kinds of built piece relay lays out in `env`: the stage's, the
## riser's and the canopy's in Built for you, the riser's alone Deck by deck.
static func _relaid(env: Dictionary) -> Array[String]:
	var kinds: Array[String] = ["riser"]
	if env["stage"]["build"] != "decks":
		kinds.push_front("stage")
		kinds.append("canopy")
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
## - a second roof canopy (StageRig.second_canopy), first, so a copy of the
##   kit's canopy is refused as one: ONE_CANOPY. A canopy from the catalog
##   with none there has become the kit's (sync);
## - a piece Built for you lays out (the stage's and the canopy's in Built
##   for you, the riser's either way) moved, removed, edited or copied, so
##   that it is no longer as its settings lay it out (relay): MOVE_ONE,
##   CANOPY_OWN or RISER_OWN. The canopy taken away has turned its switch
##   off (sync), so its settings lay none out;
## - two of the decks, PA wings and loading dock (STANDING) newly through
##   each other at one level, their footprints overlapping by more than
##   OVERLAP_SLACK each way and their tops less than a deck's frame
##   (StageDecks.THICKNESS) apart: OVERLAP;
## - stairs or a ramp newly through another piece of the structure, or one
##   newly through them (steps_through): STEPS_OVERLAP;
## - a roof canopy new indoors, or a truss piece, tower or hoist newly at
##   fault: through the ceiling, the roof or the stage, a tower on the
##   stage, a hoist with nothing to hang from (StageRig.refusal).
## An edit that left every stage piece as it was (sync kept the surface)
## needs no look.
static func refusal(before: Dictionary, after: Dictionary) -> String:
	var ea: Dictionary = after["environment"]
	if ea.has("surface") and is_same(ea["surface"], before["environment"].get("surface")):
		return ""
	var second := StageRig.second_canopy(before, after)
	if second != "":
		return second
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
					return {"stage": MOVE_ONE, "canopy": CANOPY_OWN}.get(kind, RISER_OWN)
	var overlap := _top_overlap(before, after)
	if overlap == "":
		overlap = _steps_overlap(before, after)
	return overlap if overlap != "" else StageRig.refusal(before, after)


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


## STEPS_OVERLAP when, of the structure's pieces (STRUCTURE) on the floor of
## `after`, one new or changed since `before` and another, one of them
## stairs or a ramp (STEPS), are through each other (steps_through), and
## the two weren't so in `before`; else "".
static func _steps_overlap(before: Dictionary, after: Dictionary) -> String:
	var was := {}
	for it: Dictionary in before["items"]:
		if STRUCTURE.has(it["type"]) and it["placement"]["kind"] == "floor":
			was[it["id"]] = it
	var pieces: Array = []
	var moved: Array[int] = []
	var steps := false
	for it: Dictionary in after["items"]:
		if not STRUCTURE.has(it["type"]) or it["placement"]["kind"] != "floor":
			continue
		steps = steps or STEPS.has(it["type"])
		if was.get(it["id"], {}) != it:
			moved.append(pieces.size())
		pieces.append(it)
	if not steps:
		return ""
	for i in moved:
		var a: Dictionary = pieces[i]
		for j in pieces.size():
			var b: Dictionary = pieces[j]
			if j == i or not (STEPS.has(a["type"]) or STEPS.has(b["type"])) or not steps_through(a, b):
				continue
			var wa: Dictionary = was.get(a["id"], {})
			var wb: Dictionary = was.get(b["id"], {})
			if wa.is_empty() or wb.is_empty() or not steps_through(wa, wb):
				return STEPS_OVERLAP
	return ""


## Whether `a` and `b`, pieces of the structure (STRUCTURE) on the floor, go
## through each other by their real shapes (Overlap.shapes_of), standing on
## the ground as KitWorld places them: two shapes sunk into each other by
## more than OVERLAP_SLACK, so stairs that meet a deck's edge don't count.
static func steps_through(a: Dictionary, b: Dictionary) -> bool:
	var ta := PartRegistry.get_type(a["type"])
	var tb := PartRegistry.get_type(b["type"])
	if ta == null or tb == null:
		return false
	var xa := _on_ground(a)
	var xb := _on_ground(b)
	var ba := ModelShapes.bounds_of(ta, a["params"])
	var bb := ModelShapes.bounds_of(tb, b["params"])
	if ba.is_empty() or bb.is_empty() or (xa * (ba["center"] as Vector3)).distance_to(xb * (bb["center"] as Vector3)) \
			> float(ba["radius"]) + float(bb["radius"]):
		return false
	var m := OVERLAP_SLACK * 0.5
	for sa: Dictionary in Overlap.shapes_of(a, ta, xa):
		for sb: Dictionary in Overlap.shapes_of(b, tb, xb):
			if (sa["bc"] as Vector3).distance_to(sb["bc"]) <= float(sa["br"]) + float(sb["br"]) \
					and Overlap.gjk(Overlap.shrunk(sa, m), Overlap.shrunk(sb, m)):
				return true
	return false


## Where piece `it`, standing on the ground (PartType.on_ground), is in the
## world: at its floor placement, at y 0 (KitWorld).
static func _on_ground(it: Dictionary) -> Transform3D:
	var p: Dictionary = it["placement"]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(p["rot_y"]))), Vector3(float(p["x"]), 0.0, float(p["z"])))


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


## Works out what follows from the stage pieces: each deck stands at the
## nearest quarter turn, however it was turned (a field, a turn, a file), as
## its footprint and top are; each deck's legs reach the highest other top
## under its centre lower than its own by at least a deck's frame
## (StageDecks.THICKNESS), or the ground; then
## environment.surface is the setting's tops (StageSurface.tops); last the
## rig follows (StageRig.sync: towers' sleeves, hoists' chains, scrims).
## When `before` (the kit this one was made from) has the same stage pieces,
## the same setting, the same riser and the same hall height, its surface is
## the surface: a drum drag does no stage work. When it has other stage
## pieces, a canopy from the catalog is the kit's and a canopy taken away
## turns its switch off (_canopy_switch), and with the same built ones the
## built ones are laid out again first (_follow).
static func sync(doc: Dictionary, before: Dictionary = {}) -> void:
	var env: Dictionary = doc["environment"]
	if not before.is_empty():
		if _same_stage(doc, before):
			env["surface"] = before["environment"]["surface"]
			return
		_canopy_switch(doc, before)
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
	StageRig.sync(doc)


## Outdoors, when an edit (`doc`, made from `before`) left no canopy built
## for the canopy switch: a roof canopy new in it (from the catalog) is the
## kit's canopy in the same edit, built "canopy" with its switch on, as
## bare as it came; Built for you lays it round the stage (relay), Deck by
## deck it stays where it was put. With none new (the user took the
## canopy away) the switch goes off, so it never reads on with no canopy,
## and nothing lays one out again.
static func _canopy_switch(doc: Dictionary, before: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	if not Setting.is_outdoor(env) or not _built(doc, "canopy").is_empty():
		return
	var had := {}
	for it: Dictionary in before["items"]:
		had[it["id"]] = true
	for it: Dictionary in doc["items"]:
		if it["type"] == "roof_canopy" and it["placement"]["kind"] == "floor" and not had.has(it["id"]):
			it["built"] = "canopy"
			env["stage"]["canopy"] = true
			if _relaid(env).has("canopy"):
				relay(doc)
			return
	env["stage"]["canopy"] = false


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
