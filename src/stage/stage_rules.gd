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
## The refusals (refusal). MOVE_ONE is for a deck built for you, BUILT_OWN
## for the other pieces of the structure Built for you lays out: the
## stairs, the ramp, the PA wings and the dock.
const MOVE_ONE := "Choose Deck by deck on the Kit tab to move a single deck."
const BUILT_OWN := "This piece is built for you from the stage settings on the Kit tab. To change it by hand, choose Deck by deck."
const RISER_OWN := "The riser is built from its settings on the Kit tab."
const CANOPY_OWN := "The roof canopy sizes itself round the stage in Built for you. Choose Deck by deck on the Kit tab to size it by hand."
const OVERLAP := "Decks can't overlap."
## Metres two tops' footprints may overlap each way and still not count.
const OVERLAP_SLACK := 0.01
## The pieces with a top to stand on at their own height: none of them may go
## through another at one level (OVERLAP).
const STANDING := ["stage_deck", "pa_wing", "loading_dock"]
## The pieces a stage is climbed by: stairs and ramps stand on the ground at
## a top's edge (their local +Z end), and can't go through another piece of
## the structure (STEPS_OVERLAP, steps_clash).
const STEPS := ["stage_stairs", "loading_ramp"]
## Metres round Built for you's stairs within which a kit piece standing on
## the floor can reach into them (_clear_stairs): a boom arm and what is on
## it, a mic on its stand.
const KIT_REACH := 2.5
const STEPS_OVERLAP := "Stairs and ramps can't overlap other stage pieces."
## The notice when the hall's walls stop a stage width or depth slider
## (stopped_by_walls).
const HALL_STOPS := "The stage stops at the hall's walls. Widen the hall on the Room tab."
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
## hall's limit has it; a new deck set rounds them up to its grid, inside
## the hall too, so the kit stays on them); Built for you keeps the riser
## on the stage (keep_riser_on); then, on a stage, a change to
## the setting, the deck set, the stage or the riser lays the Built for you
## pieces out again (relay; the canopy switch also puts the canopy up Deck
## by deck). Last the surface follows (sync), so what reads it next (a
## trap's height) sees the new stage.
static func after_setting(doc: Dictionary, path: String, before: Variant = null) -> void:
	var env: Dictionary = doc["environment"]
	if path == "environment.stage.build" and Setting.has_stage(env) and before != env["stage"]["build"]:
		switch_build(doc)
	var new_set: bool = path == "environment.deck_set" and before != env["deck_set"]
	snap_sizes(doc, path.begins_with("environment.stage.") or new_set, new_set)
	keep_riser_on(doc)
	if Setting.has_stage(doc["environment"]) and (path in ["environment.mode", "environment.deck_set"]
			or path.begins_with("environment.stage.") or path.begins_with("environment.riser.")):
		relay(doc, path == "environment.stage.canopy")
	sync(doc)


## Until the kit first has a stage (no stage piece in it, nor kept in its
## stage settings or for a setting it isn't in: had_stage), its deck set
## follows its units: imperial for inches, metric for cm. Returns whether
## that changed it; the caller lays the stage out for the new set
## (after_setting). After that, units only change how sizes are shown.
static func follow_units(doc: Dictionary) -> bool:
	var env: Dictionary = doc["environment"]
	var deck_set := "metric" if doc["units"] == "cm" else "imperial"
	if env["deck_set"] == deck_set or had_stage(doc):
		return false
	env["deck_set"] = deck_set
	return true


## Whether `doc` has, or has had, a stage: a stage piece (Setting.
## is_stage_type) in its items, in the layout put aside (stage.kept), or
## kept for a setting it isn't in (room.saved: its pieces and its stage's
## layout put aside).
static func had_stage(doc: Dictionary) -> bool:
	var env: Dictionary = doc["environment"]
	var lists: Array = [doc["items"], env["stage"].get("kept", [])]
	for saved: Dictionary in (env["room"].get("saved", {}) as Dictionary).values():
		lists.append(saved.get("pieces", []))
		lists.append((saved.get("stage", {}) as Dictionary).get("kept", []))
	for items: Array in lists:
		for it: Dictionary in items:
			if Setting.is_stage_type(it["type"]):
				return true
	return false


## The stage's and the riser's width and depth to the nearest whole steps of
## the deck set's grid, or with `up` the next whole steps up (StageDecks.
## snap_up: a new deck set, so the kit stays on them), within their limits
## (8-64 ft and 8-48 ft are inside the 2-20 m and 2-15 m limits). With
## `in_hall`, on the indoor stage with the walls on, the stage also stays
## inside the hall: no wider than the room, and short of the audience floor
## in front of it, leaving room for what stands round its decks (the
## stairs, the ramp, the PA wings, the dock, the truss), as far out as it
## does now. Without it the hall grows round the stage instead
## (RoomRules.enforce).
static func snap_sizes(doc: Dictionary, in_hall: bool = false, up: bool = false) -> void:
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
			var v := StageDecks.snap_up(float(d[side]), deck_set, lo, hi) if up else StageDecks.snap(float(d[side]), deck_set, lo, hi)
			# Only what moved: a size on the grid keeps its exact value.
			if absf(v - float(d[side])) > 1e-9:
				d[side] = v


## In Built for you on a stage, with the riser on: its left/right and
## front/back (environment.riser.x, z) kept where its whole rectangle stands
## on the stage's decks, the width × depth rectangle StageLayout lays them
## out in round the origin. A riser wider or deeper than the stage stands
## in its middle that way (and warns: StageChecks.levels).
static func keep_riser_on(doc: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	var riser: Dictionary = env["riser"]
	if not Setting.has_stage(env) or env["stage"]["build"] == "decks" or not riser["enabled"]:
		return
	for c in [["x", "width"], ["z", "depth"]]:
		var room := maxf(0.0, (float(env["stage"][c[1]]) - float(riser[c[1]])) * 0.5)
		var v := clampf(float(riser[c[0]]), -room, room)
		# Only what moved: a spot on the stage keeps its exact value.
		if absf(v - float(riser[c[0]])) > 1e-9:
			riser[c[0]] = v


## Whether the hall's walls stopped the stage's `side` ("width" or "depth")
## of `doc` short of `asked` (metres, within the setting's limits): it is
## less than `asked` snapped to the grid with no hall (snap_sizes' fit).
static func stopped_by_walls(doc: Dictionary, side: String, asked: float) -> bool:
	var env: Dictionary = doc["environment"]
	if env["mode"] != "stage" or not RoomGeometry.enabled(env):
		return false
	var rule: Dictionary = KitStore._SETTINGS["environment.stage." + side]
	return float(env["stage"][side]) < StageDecks.snap(asked, env["deck_set"], rule["min"], rule["max"]) - 1e-9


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
## "riser" and "canopy"), with "decks" the riser's alone. The stairs go to
## the first of their spots clear of the kit (_clear_stairs). The riser stands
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
		_clear_stairs(env, kept, fresh)
	var riser: Dictionary = env["riser"]
	if Setting.has_stage(env) and riser["enabled"]:
		var base := _ground_under(kept + fresh, float(riser["x"]), float(riser["z"]))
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


## Built for you's stairs among `fresh`, the stage just laid out round
## `kept`, the rest of the kit, moved to the first of their spots
## (StageLayout.stairs_spots) clear of the kit's pieces (Overlap.
## steps_clear: those that aren't the stage's), as they stand on that
## stage. With none clear they stay at the first, and the overlap warning
## says so. Only a kit piece on the floor within KIT_REACH of the first
## spot can be in its way: with none, the kit isn't worked out.
static func _clear_stairs(env: Dictionary, kept: Array, fresh: Array) -> void:
	var stairs: Dictionary = {}
	for it: Dictionary in fresh:
		if it["type"] == "stage_stairs":
			stairs = it
	if stairs.is_empty():
		return
	var first: Rect2 = StageSurface.SOURCES["stage_stairs"]["rect"].call(stairs).grow(KIT_REACH)
	var near := false
	for it: Dictionary in kept:
		var p: Dictionary = it["placement"]
		var t := PartRegistry.get_type(it["type"])
		if p["kind"] == "floor" and t != null and t.category != "stage" and first.has_point(Vector2(float(p["x"]), float(p["z"]))):
			near = true
			break
	if not near:
		return
	var items: Array = kept + fresh
	var laid := {"environment": env.duplicate(), "items": items}
	laid["environment"]["surface"] = StageSurface.tops({"environment": env, "items": items})
	var world := KitWorld.compute(laid)
	var at: Dictionary = stairs["placement"]
	for spot: Dictionary in StageLayout.stairs_spots(env):
		stairs["placement"] = spot
		if Overlap.steps_clear(laid, world, stairs):
			return
	stairs["placement"] = at


## The height the riser stands on at (x, z) among `items` (on a stage): the
## highest top there that pieces stand on (STANDING, StageSurface's standing
## tops: of a deck, a PA wing or the dock), or the ground, 0, as
## StageSurface.under finds it in their tops. Only a deck whose centre is
## within the longest side of a deck of (x, z), on each axis, can be under
## it.
static func _ground_under(items: Array, x: float, z: float) -> float:
	var reach := _deck_reach()
	var e := StageSurface.EDGE
	var best := 0.0
	for it: Dictionary in items:
		var type: String = it["type"]
		if not STANDING.has(type):
			continue
		var p: Dictionary = it["placement"]
		if p["kind"] != "floor":
			continue
		if type == "stage_deck" and (absf(float(p["x"]) - x) > reach or absf(float(p["z"]) - z) > reach):
			continue
		var r := StageSurface.rect_of(it)
		if x >= r.position.x - e and x <= r.end.x + e and z >= r.position.y - e and z <= r.end.y + e:
			best = maxf(best, StageSurface.top_of(it))
	return best


## The longest side of any deck (StageDecks.SIZES), and a hair: no deck's
## top reaches further from its centre along X or Z.
static func _deck_reach() -> float:
	if _reach < 0.0:
		for d: Dictionary in StageDecks.SIZES.values():
			_reach = maxf(_reach, maxf((d["size"] as Vector2).x, (d["size"] as Vector2).y))
		_reach += 1e-3
	return _reach


static var _reach := -1.0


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
##   that it is no longer as its settings lay it out (relay): MOVE_ONE for
##   the stage's decks, BUILT_OWN for its other pieces alone (_stage_own),
##   CANOPY_OWN or RISER_OWN. The canopy taken away has turned its switch
##   off (sync), so its settings lay none out;
## - two of the decks, PA wings and loading dock (STANDING) newly through
##   each other at one level, their footprints overlapping by more than
##   OVERLAP_SLACK each way and their tops less than a deck's frame
##   (StageDecks.THICKNESS) apart: OVERLAP;
## - stairs or a ramp newly over a deck's, a PA wing's or the dock's top, or
##   through other stairs or a ramp, or one of those newly over or through
##   them (steps_clash): STEPS_OVERLAP;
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
					return {"stage": _stage_own(before, after), "canopy": CANOPY_OWN}.get(kind, RISER_OWN)
	var pieces := _structure(before, after)
	var overlap := _top_overlap(pieces)
	if overlap == "":
		overlap = _steps_overlap(pieces)
	return overlap if overlap != "" else StageRig.refusal(before, after)


## Why an edit (`after`, of `before`) of the stage's pieces built for you is
## refused: MOVE_ONE when a deck is among those it added, changed or took
## away, else BUILT_OWN (the stairs, the ramp, a PA wing or the dock).
static func _stage_own(before: Dictionary, after: Dictionary) -> String:
	var was := {}
	for it: Dictionary in _built(before, "stage"):
		was[it["id"]] = it
	var touched: Array = []
	for it: Dictionary in _built(after, "stage"):
		if was.get(it["id"], {}) != it:
			touched.append(it)
		was.erase(it["id"])
	touched.append_array(was.values())
	return MOVE_ONE if touched.is_empty() or touched.any(func(it: Dictionary) -> bool: return it["type"] == "stage_deck") else BUILT_OWN


## The pieces of `doc` built for you as `kind`, in item order.
static func _built(doc: Dictionary, kind: String) -> Array:
	return doc["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == kind)


## The structure's pieces (STRUCTURE) on the floor of the edit `after` of
## `before`: {"was": those of `before` by id, "pieces": those of `after` in
## order, "moved": those of `after` new or changed since `before`}, for
## _top_overlap and _steps_overlap to share.
static func _structure(before: Dictionary, after: Dictionary) -> Dictionary:
	var was := {}
	for it: Dictionary in before["items"]:
		if STRUCTURE.has(it["type"]) and it["placement"]["kind"] == "floor":
			was[it["id"]] = it
	var pieces: Array[Dictionary] = []
	var moved: Array[Dictionary] = []
	for it: Dictionary in after["items"]:
		if not STRUCTURE.has(it["type"]) or it["placement"]["kind"] != "floor":
			continue
		pieces.append(it)
		if was.get(it["id"], {}) != it:
			moved.append(it)
	return {"was": was, "pieces": pieces, "moved": moved}


## OVERLAP when a deck, wing or dock (STANDING) of the edit (`pieces`,
## _structure) that is new or changed is through another at its level
## (through), and the two weren't so before it; else "".
static func _top_overlap(pieces: Dictionary) -> String:
	var was: Dictionary = pieces["was"]
	var decks: Array = []
	for it: Dictionary in pieces["pieces"]:
		if STANDING.has(it["type"]):
			decks.append(it)
	var reach := _deck_reach()
	for a: Dictionary in pieces["moved"]:
		if not STANDING.has(a["type"]):
			continue
		# through(a, b), with a's top worked out once, and a deck whose centre
		# is further off than its longest side and a's half can't be.
		var ra := _rect_of(a)
		var c := ra.get_center()
		var far := ra.size * 0.5 + Vector2.ONE * reach
		for b: Dictionary in decks:
			if is_same(a, b) or not at_level(a, b):
				continue
			if b["type"] == "stage_deck":
				var p: Dictionary = b["placement"]
				if absf(float(p["x"]) - c.x) > far.x or absf(float(p["z"]) - c.y) > far.y:
					continue
			if _over(ra, _rect_of(b)):
				var wa: Dictionary = was.get(a["id"], {})
				var wb: Dictionary = was.get(b["id"], {})
				if wa.is_empty() or wb.is_empty() or not through(wa, wb):
					return OVERLAP
	return ""


## STEPS_OVERLAP when, of the structure's pieces of the edit (`pieces`,
## _structure), one new or changed and another, one of them stairs or a
## ramp (STEPS), clash (steps_clash), and the two didn't before it; else "".
## Only the pairs with stairs or a ramp in them are looked at, so a group of
## decks moved together costs little, and a flight's plan (_plan_of) is
## worked out once for all the tops it might be over.
static func _steps_overlap(pieces: Dictionary) -> String:
	var all: Array = pieces["pieces"]
	var steps: Array = all.filter(func(it: Dictionary) -> bool: return STEPS.has(it["type"]))
	if steps.is_empty():
		return ""
	var was: Dictionary = pieces["was"]
	for a: Dictionary in pieces["moved"]:
		var climbs := STEPS.has(a["type"])
		var plan := _plan_of(a) if climbs else PackedVector2Array()
		for b: Dictionary in (all if climbs else steps):
			if is_same(a, b):
				continue
			var clash := steps_through(a, b) if climbs and STEPS.has(b["type"]) \
				else (_over_top(a, plan, b) if climbs else _over_top(b, _plan_of(b), a))
			if not clash:
				continue
			var wa: Dictionary = was.get(a["id"], {})
			var wb: Dictionary = was.get(b["id"], {})
			if wa.is_empty() or wb.is_empty() or not steps_clash(wa, wb):
				return STEPS_OVERLAP
	return ""


## Whether `a` and `b`, pieces of the structure (STRUCTURE) on the floor, at
## least one of them stairs or a ramp (STEPS), clash:
## - two of STEPS: through each other by their real shapes (steps_through);
## - stairs or a ramp and a deck, a PA wing or the dock (STANDING) whose top
##   is higher than the stairs' or ramp's own base: the flight's true plan,
##   its width × run at its own rotation (_plan_of), and the top's rectangle
##   (StageSurface.SOURCES) overlapping by more than OVERLAP_SLACK along
##   every axis that could part them (_plan_over). So they stop at a top's
##   edge at any turn, never under its frame, and the top they stand on is
##   no clash. Stairs and ramps stand on the ground (PartType.on_ground,
##   KitWorld): their base is 0.
static func steps_clash(a: Dictionary, b: Dictionary) -> bool:
	var a_steps := STEPS.has(a["type"])
	var b_steps := STEPS.has(b["type"])
	if a_steps and b_steps:
		return steps_through(a, b)
	if a_steps == b_steps:
		return false
	var climb: Dictionary = a if a_steps else b
	return _over_top(climb, _plan_of(climb), b if a_steps else a)


## Whether stairs or a ramp `climb`, its plan `plan` (_plan_of), is over the
## top of `top`, a deck, a PA wing or the dock (steps_clash): a top higher
## than its base, the plan and the top's rectangle overlapping by more than
## OVERLAP_SLACK (_plan_over).
static func _over_top(climb: Dictionary, plan: PackedVector2Array, top: Dictionary) -> bool:
	var src: Dictionary = StageSurface.SOURCES[top["type"]]
	if not src["stand"] or not _plan_over(plan, (src["rect"] as Callable).call(top)):
		return false
	return float((src["y"] as Callable).call(top)) > _base_of(climb) + StageSurface.EDGE


## The plan of stairs or a ramp `it` (STEPS) on the floor, at its true
## rotation, not rounded to a quarter turn as its StageSurface footprint
## is: [its centre, half its width along its own X, half its run along its
## own +Z (its facing, toward its top end)], each on (X, Z).
static func _plan_of(it: Dictionary) -> PackedVector2Array:
	var p: Dictionary = it["placement"]
	var a := deg_to_rad(float(p["rot_y"]))
	var half_w := float(it["params"]["width"]) * 0.5
	var half_run := steps_run(it["type"], it["params"]) * 0.5
	return PackedVector2Array([Vector2(float(p["x"]), float(p["z"])), Vector2(cos(a), -sin(a)) * half_w, Vector2(sin(a), cos(a)) * half_run])


## Whether the turned rectangle `plan` (_plan_of) and the rectangle `r`, both
## on (X, Z), overlap by more than OVERLAP_SLACK along each axis that could
## part them (a separating-axis test): X and Z, then the plan's own two. At
## a quarter turn, the same as _over with the plan's own rectangle.
static func _plan_over(plan: PackedVector2Array, r: Rect2) -> bool:
	var c := plan[0]
	var reach := Vector2(absf(plan[1].x) + absf(plan[2].x), absf(plan[1].y) + absf(plan[2].y))
	if not _over(Rect2(c - reach, reach * 2.0), r):
		return false
	var mid := r.get_center()
	var half := r.size * 0.5
	for i in [1, 2]:
		var own := plan[i].length()
		var n := plan[i] / own
		var its := half.x * absf(n.x) + half.y * absf(n.y)
		var at := c.dot(n)
		var to := mid.dot(n)
		if minf(at + own, to + its) - maxf(at - own, to - its) <= OVERLAP_SLACK:
			return false
	return true


## Metres up the stairs or ramp `it` stands: on the ground (PartType.on_ground).
static func _base_of(_it: Dictionary) -> float:
	return 0.0


## The footprint of a piece of the structure `it` (StageSurface.SOURCES).
static func _rect_of(it: Dictionary) -> Rect2:
	return StageSurface.rect_of(it)


## Whether rectangles `a` and `b` overlap by more than OVERLAP_SLACK each way.
static func _over(a: Rect2, b: Rect2) -> bool:
	return minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x) > OVERLAP_SLACK \
		and minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y) > OVERLAP_SLACK


## Whether `a` and `b`, two stairs or ramps (STEPS) on the floor, go through
## each other by their real shapes (Overlap.shapes_of), standing on the
## ground as KitWorld places them: two shapes sunk into each other by more
## than OVERLAP_SLACK, so flights side by side don't count.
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


## Metres from the foot of stairs or a ramp (STEPS) of type `type_id` to
## its top end at `params`' height: its run.
static func steps_run(type_id: String, params: Dictionary) -> float:
	var h := float(params["height"])
	return StageStairs.run(h) if type_id == "stage_stairs" else LoadingRamp.run(h)


## Where stairs or a ramp `it` (STEPS) of `doc` goes with its params changed
## to `params`: when its top end (the middle of its local +Z end) meets the
## edge of a standing top of `doc`'s surface (_meets), it moves along its
## facing by the change in its run, so that end stays at the edge and the
## piece grows or shrinks away from the top; else where it is. A copy.
static func steps_regrown(doc: Dictionary, it: Dictionary, params: Dictionary) -> Dictionary:
	var p: Dictionary = it["placement"]
	var was := steps_run(it["type"], it["params"])
	var run := steps_run(it["type"], params)
	if p["kind"] != "floor" or is_equal_approx(run, was):
		return p.duplicate()
	var a := deg_to_rad(float(p["rot_y"]))
	var facing := Vector2(sin(a), cos(a))
	var end := Vector2(float(p["x"]), float(p["z"])) + facing * was * 0.5
	if not _meets(doc["environment"], end, facing):
		return p.duplicate()
	var at := Vector2(float(p["x"]), float(p["z"])) + facing * (was - run) * 0.5
	return KitDoc.floor_placement(at.x, at.y, p["rot_y"])


## Whether a top end at `end` (x, z) facing `facing` meets the edge of a
## standing top of `env`'s surface: a top is under the point just past it
## (twice OVERLAP_SLACK) and the same top isn't under the point just short
## of it.
static func _meets(env: Dictionary, end: Vector2, facing: Vector2) -> bool:
	var past := end + facing * OVERLAP_SLACK * 2.0
	var short := end - facing * OVERLAP_SLACK * 2.0
	var top := StageSurface.top_at(env, past.x, past.y)
	return not top.is_empty() and not StageSurface.contains(top, short.x, short.y)


## Whether `a` and `b`, each a deck, a PA wing or the loading dock
## (STANDING), are through each other at one level: at one level (at_level),
## their tops (StageSurface.SOURCES) overlapping by more than OVERLAP_SLACK
## each way.
static func through(a: Dictionary, b: Dictionary) -> bool:
	return at_level(a, b) and _over(_rect_of(a), _rect_of(b))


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
## turns its switch off (_canopy_switch); then, Deck by deck with the same
## setting and the same pieces to stand on (_same_standing: only stairs, a
## ramp, truss or the canopy changed), the riser and every deck's legs stand
## as they did, and only the surface and the rig follow; else, with the same
## built pieces, the built ones are laid out again first (_follow).
static func sync(doc: Dictionary, before: Dictionary = {}) -> void:
	var env: Dictionary = doc["environment"]
	if not before.is_empty():
		if _same_stage(doc, before):
			env["surface"] = before["environment"]["surface"]
			return
		_canopy_switch(doc, before)
		if _same_standing(doc, before):
			env["surface"] = StageSurface.tops(doc)
			StageRig.sync(doc)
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
	if not _laid_as_relay_lays(doc):
		relay(doc)


## Whether relay would leave `doc`, Deck by deck, as it is: no canopy to
## mark built or take away, and the riser's decks, one after another in the
## items, each the deck relay lays there (StageLayout.riser_specs, on what
## stands under the riser's centre, with the deck's id, as _add_built makes
## it). A drag of a deck the riser doesn't stand on then lays out nothing.
static func _laid_as_relay_lays(doc: Dictionary) -> bool:
	var env: Dictionary = doc["environment"]
	if env["stage"]["build"] != "decks":
		return false
	var canopy := Setting.is_outdoor(env) and bool(env["stage"]["canopy"])
	var items: Array = doc["items"]
	var at := -1
	var count := 0
	var standing: Array = []
	var has_canopy := false
	for i in items.size():
		var it: Dictionary = items[i]
		var kind: String = it.get("built", "")
		if kind == "riser":
			if at < 0:
				at = i
			elif i != at + count:
				return false
			count += 1
			continue
		if kind == "canopy":
			if not canopy:
				return false
			has_canopy = true
		elif canopy and not has_canopy and it["type"] == "roof_canopy" and it["placement"]["kind"] == "floor":
			return false
		standing.append(it)
	var riser: Dictionary = env["riser"]
	var specs := StageLayout.riser_specs(env, _ground_under(standing, float(riser["x"]), float(riser["z"])))
	if specs.size() != count:
		return false
	for k in count:
		var it: Dictionary = items[at + k]
		var spec: Dictionary = specs[k]
		if it.size() != 6 or it["type"] != spec["type"] or it["locked"] != false or it["placement"] != spec["placement"] \
				or it["params"] != ParamDef.sanitize(PartRegistry.get_type(spec["type"]).params, spec["params"], doc["free_mode"]):
			return false
	return true


## Whether `a`, made from `b`, is Deck by deck (relay lays out the riser
## alone, from the setting and what it stands on) with `b`'s setting (all
## but the surface, which `b` has) and the same decks, PA wings and dock
## (STANDING) in the same order, each the same item: so the riser and the
## decks' legs (sync) stand as they did.
static func _same_standing(a: Dictionary, b: Dictionary) -> bool:
	var ea: Dictionary = a["environment"]
	var eb: Dictionary = b["environment"]
	if not eb.has("surface") or _relaid(ea).has("stage") or ea.size() != eb.size():
		return false
	for k: String in ea:
		if k != "surface" and ea[k] != eb.get(k):
			return false
	var stands := func(it: Dictionary) -> bool: return STANDING.has(it["type"])
	return (a["items"] as Array).filter(stands) == (b["items"] as Array).filter(stands)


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
