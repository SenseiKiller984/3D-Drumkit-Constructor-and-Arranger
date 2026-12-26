extends TestCase
## Deck by deck: the user places, snaps and turns decks, and each way of
## building keeps its own layout. Built for you's pieces follow their
## settings only, decks never overlap at one level, and drags and drops of
## stage pieces go where StageSnap puts them.

const MOVE_ONE := "Choose Deck by deck on the Kit tab to move a single deck."
const BUILT_OWN := "This piece is built for you from the stage settings on the Kit tab. To change it by hand, choose Deck by deck."
const RISER := "The riser is built from its settings on the Kit tab."
const OVERLAP := "Decks can't overlap."
const STEPS := "Stairs and ramps can't overlap other stage pieces."
const BY_HAND_TIP := "Choose Deck by deck on the Kit tab to place these by hand."


## A metric kit on `mode` (a first visit's 8 × 6 m stage, 0.6 m high).
func _metric(mode := "stage") -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", mode)
	return s


## The same, built Deck by deck.
func _by_hand(mode := "stage") -> KitStore:
	var s := _metric(mode)
	s.set_setting("environment.stage.build", "decks")
	return s


## The items of `type_id` with the build mark `built` ("" for none).
func _of(s: KitStore, type_id: String, built := "") -> Array:
	return s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type_id and it.get("built", "") == built)


func _decks(s: KitStore, built := "") -> Array:
	return _of(s, "stage_deck", built)


## The structure pieces of `doc` (decks not the riser's, stairs, ramp, dock
## and PA wings), as id -> item.
func _structure(doc: Dictionary) -> Dictionary:
	var out := {}
	for it: Dictionary in doc["items"]:
		if ["stage_deck", "stage_stairs", "loading_ramp", "loading_dock", "pa_wing"].has(it["type"]) and it.get("built", "") != "riser":
			out[it["id"]] = it
	return out


## The deck (not the riser's) whose footprint has (x, z) inside it.
func _deck_at(s: KitStore, x: float, z: float) -> Dictionary:
	for it: Dictionary in s.doc["items"]:
		if it["type"] == "stage_deck" and it.get("built", "") != "riser":
			var p: Dictionary = it["placement"]
			var r := StageDecks.footprint(p["x"], p["z"], p["rot_y"], StageDecks.size_of(it["params"]["size"]))
			if r.has_point(Vector2(x, z)):
				return it
	return {}


func _item(type_id: String, p: Dictionary = {}) -> Dictionary:
	var t := PartRegistry.get_type(type_id)
	return {"type": type_id, "params": t.defaults().merged(p, true), "placement": KitDoc.floor_placement(0, 0), "locked": false}


func _y(doc: Dictionary, id: String) -> float:
	return (KitWorld.compute(doc)["xforms"][id] as Transform3D).origin.y


func _assert_place(got: Dictionary, want: Array, what: String) -> void:
	var at := [got["x"], got["z"], got["rot_y"]]
	for i in 3:
		assert_near(float(at[i]), float(want[i]), 1e-6, "%s: %s of %s, want %s" % [what, ["x", "z", "rot_y"][i], at, want])


func _ids(items: Array) -> Array:
	return items.map(func(it: Dictionary) -> String: return it["id"])


func test_first_switch_keeps_the_stage_as_it_is() -> void:
	var s := _metric()
	var built := _structure(s.doc)
	assert_eq(built.size(), 28, "setup: 27 decks and the stairs")
	assert_true(built.values().all(func(it: Dictionary) -> bool: return it.get("built", "") == "stage"), "setup: built for you")
	var was := s.doc.duplicate(true)
	s.set_setting("environment.stage.build", "decks")
	var mine := _structure(s.doc)
	assert_eq(mine.keys(), built.keys(), "the same pieces, with their ids")
	for id in built:
		assert_eq(mine[id]["placement"], built[id]["placement"], "where it was")
		assert_eq(mine[id]["params"], built[id]["params"], "as it was")
		assert_false(mine[id].has("built"), "now the user's own")
	assert_eq(s.doc["environment"]["stage"]["kept"], [], "nothing put aside yet")
	assert_eq(s.doc["environment"]["surface"], StageSurface.tops(s.doc), "the surface in step")
	var switched := s.doc.duplicate(true)
	assert_true(s.undo(), "one step")
	assert_eq(s.doc, was, "undone in one step")
	assert_true(s.redo())
	assert_eq(s.doc, switched, "and redone in one")


func test_each_way_keeps_its_own_layout() -> void:
	var s := _by_hand()
	var gone: Dictionary = _deck_at(s, -3.0, -2.5)
	s.remove(PackedStringArray([gone["id"]]))
	var moved: Dictionary = _deck_at(s, 0.0, 2.5)
	var p: Dictionary = moved["placement"]
	var to := KitDoc.floor_placement(p["x"], float(p["z"]) + 1.0, p["rot_y"])
	assert_eq(s.set_placement(moved["id"], to), "", "setup: a back-row deck moved 1 m back")
	var mine := _structure(s.doc)
	assert_eq(mine.size(), 27, "setup: 26 decks and the stairs")
	var was := s.doc.duplicate(true)
	s.set_setting("environment.stage.build", "auto")
	assert_eq(_decks(s, "stage").size(), 27, "Built for you lays all 27 decks out")
	assert_eq(_of(s, "stage_stairs", "stage").size(), 1, "and its stairs")
	assert_eq(_decks(s).size() + _of(s, "stage_stairs").size(), 0, "none of the custom layout is in the kit")
	var kept: Array = s.doc["environment"]["stage"]["kept"]
	assert_eq(kept.filter(func(it: Dictionary) -> bool: return it["type"] == "stage_deck").size(), 26, "the 26 decks put aside")
	assert_eq(kept.filter(func(it: Dictionary) -> bool: return it["type"] == "stage_stairs").size(), 1, "with the stairs")
	var aside := {}
	for it: Dictionary in kept:
		aside[it["id"]] = it
	assert_eq(aside, mine, "put aside as it was")
	var built_ids := _ids(_decks(s, "stage"))
	assert_false(built_ids.any(func(id: String) -> bool: return mine.has(id)), "the built decks have ids of their own")
	assert_eq(s.doc["environment"]["surface"], StageSurface.tops(s.doc), "the surface in step")
	assert_true(s.undo(), "one step")
	assert_eq(s.doc, was, "undone in one step")
	assert_true(s.redo())
	s.set_setting("environment.stage.build", "decks")
	assert_eq(_structure(s.doc), mine, "the custom layout is back, not the sliders' stage")
	assert_eq(KitDoc.find_item(s.doc, moved["id"])["placement"], to, "the moved deck where it was")
	assert_eq(KitDoc.index_of(s.doc, gone["id"]), -1, "the removed one still gone")
	assert_eq(s.doc["environment"]["stage"]["kept"], [], "nothing put aside")
	assert_eq(_decks(s, "stage").size(), 0, "no built deck left")
	assert_eq(s.doc["environment"]["surface"], StageSurface.tops(s.doc), "the surface in step")
	var back := s.doc.duplicate(true)
	assert_true(s.undo(), "one step")
	assert_eq(_decks(s, "stage").size(), 27, "undone in one step")
	assert_true(s.redo())
	assert_eq(s.doc, back)


func test_start_again_replaces_the_custom_layout() -> void:
	var s := _by_hand()
	for at in [Vector2(-3.0, -2.5), Vector2(-1.0, -2.5), Vector2(1.0, -2.5)]:
		s.remove(PackedStringArray([_deck_at(s, at.x, at.y)["id"]]))
	assert_eq(_decks(s).size(), 24, "setup: three decks removed")
	var was := s.doc.duplicate(true)
	s.restart_stage()
	var decks := _decks(s)
	assert_eq(decks.size(), 27, "the sliders' stage again")
	assert_eq(_decks(s, "stage").size(), 0, "to build on by hand")
	var want := StageLayout.stage_specs(s.doc["environment"]).filter(func(sp: Dictionary) -> bool: return sp["type"] == "stage_deck")
	var got := decks.map(func(it: Dictionary) -> Array: return [it["placement"], it["params"]["size"], it["params"]["height"]])
	var laid := want.map(func(sp: Dictionary) -> Array: return [sp["placement"], sp["params"]["size"], sp["params"]["height"]])
	assert_eq(got, laid, "laid as Built for you lays them")
	assert_eq(_of(s, "stage_stairs").size(), 1, "with the stairs")
	assert_eq(s.doc["environment"]["surface"], StageSurface.tops(s.doc), "the surface in step")
	var ids := {}
	for it: Dictionary in s.doc["items"]:
		ids[it["id"]] = true
	assert_eq(ids.size(), s.doc["items"].size(), "every id unique")
	assert_true(s.undo(), "one step")
	assert_eq(_decks(s).size(), 24, "the custom layout back")
	assert_eq(s.doc, was, "undone in one step")
	# In Built for you there is nothing to start again.
	var auto := _metric()
	var built := auto.doc.duplicate(true)
	auto.restart_stage()
	assert_eq(auto.doc, built, "nothing done in Built for you")


func test_built_decks_stay_put_in_built_for_you() -> void:
	var s := _metric()
	var deck: Dictionary = _decks(s, "stage")[0]
	var at: Dictionary = deck["placement"].duplicate()
	var was := s.doc.duplicate(true)
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	assert_eq(s.move_floor(PackedStringArray([deck["id"]]), 1.0, 0.0), Vector2.ZERO, "it doesn't move")
	assert_eq(KitDoc.find_item(s.doc, deck["id"])["placement"], at, "where it was")
	assert_eq(s.blocked_by, MOVE_ONE)
	assert_eq(s.rotate_floor(PackedStringArray([deck["id"]]), 90.0, Vector2(at["x"], at["z"])), 0.0, "nor turn")
	assert_eq(s.blocked_by, MOVE_ONE)
	assert_eq(s.set_placement(deck["id"], KitDoc.floor_placement(9.0, 9.0)), MOVE_ONE, "nor go somewhere else")
	# Removed, edited or copied: refused the same way.
	s.remove(PackedStringArray([deck["id"]]))
	assert_true(KitDoc.index_of(s.doc, deck["id"]) >= 0, "not removed")
	s.update_params(deck["id"], {"top": "carpet"})
	assert_eq(KitDoc.find_item(s.doc, deck["id"])["params"]["top"], "black", "not edited")
	assert_eq(s.duplicate_items(PackedStringArray([deck["id"]])), PackedStringArray(), "not copied")
	assert_eq(_decks(s, "stage").size(), 27)
	var stairs: Dictionary = _of(s, "stage_stairs", "stage")[0]
	assert_eq(s.move_floor(PackedStringArray([stairs["id"]]), 0.0, 1.0), Vector2.ZERO, "the stairs are built for you too")
	assert_eq(notices, [MOVE_ONE, MOVE_ONE, MOVE_ONE], "each says why")
	assert_eq(s.doc, was, "nothing changed")
	# The kit moves as ever, standing on the decks.
	var tom := s.add_item("floor_tom", KitDoc.floor_placement(2.0, -1.0))
	assert_true(tom != "", "setup: a floor tom")
	assert_eq(s.move_floor(PackedStringArray([tom]), 0.5, 0.0), Vector2(0.5, 0.0), "a drum moves")
	assert_eq(s.blocked_by, "")


func test_riser_decks_follow_their_settings_only() -> void:
	var s := _by_hand()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 2.0)
	s.set_setting("environment.riser.depth", 2.0)
	var riser := _decks(s, "riser")
	assert_eq(riser.size(), 3, "setup: the riser's decks")
	var was := s.doc.duplicate(true)
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	s.remove(PackedStringArray([riser[0]["id"]]))
	assert_eq(_decks(s, "riser").size(), 3, "not removed")
	assert_eq(s.move_floor(PackedStringArray([riser[0]["id"]]), 1.0, 0.0), Vector2.ZERO, "nor moved")
	assert_eq(s.blocked_by, RISER)
	s.update_params(riser[0]["id"], {"height": 1.4})
	assert_eq(s.duplicate_items(PackedStringArray([riser[0]["id"]])), PackedStringArray(), "nor copied")
	assert_eq(notices, [RISER, RISER, RISER], "each says why")
	assert_eq(s.doc, was, "nothing changed")
	# Its own settings lay it out.
	s.set_setting("environment.riser.x", 1.0)
	var xs := _decks(s, "riser").map(func(it: Dictionary) -> float: return it["placement"]["x"])
	xs.sort()
	assert_eq(xs, [0.5, 1.0, 1.5], "the riser moved 1 m right")
	# And in Built for you too.
	s.set_setting("environment.stage.build", "auto")
	riser = _decks(s, "riser")
	assert_eq(s.move_floor(PackedStringArray([riser[0]["id"]]), 1.0, 0.0), Vector2.ZERO)
	assert_eq(s.blocked_by, RISER)


## The riser stands on the decks laid by hand under its centre, and a deck
## raised, moved or removed there re-lays it in the same step.
func test_the_riser_stands_on_the_decks_laid_by_hand() -> void:
	var s := _by_hand()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 2.0)
	s.set_setting("environment.riser.depth", 2.0)
	s.set_setting("environment.riser.z", 0.5)
	var env: Dictionary = s.doc["environment"]
	assert_eq(_decks(s, "riser").size(), 3, "setup: 2 × 2 m at (0, 0.5)")
	for it in _decks(s, "riser"):
		assert_near(it["params"]["height"], 1.0, 1e-9, "on the 0.6 m decks, 0.4 m high")
	assert_near(KitWorld.riser_base(env), 0.6, 1e-9)
	var under: Dictionary = _deck_at(s, 0.0, 0.5)
	assert_false(under.is_empty(), "setup: a deck under its centre")
	var was := s.doc.duplicate(true)
	s.update_params(under["id"], {"height": 1.0})
	assert_near(KitDoc.find_item(s.doc, under["id"])["params"]["height"], 1.0, 1e-9, "the deck raised")
	for it in _decks(s, "riser"):
		assert_near(it["params"]["height"], 1.4, 1e-9, "the riser on it")
	assert_near(KitWorld.riser_base(s.doc["environment"]), 1.0, 1e-9)
	assert_eq(s.doc["environment"]["surface"], StageSurface.tops(s.doc), "the surface in step")
	assert_true(s.undo(), "one step")
	assert_eq(s.doc, was, "undone in one step")
	# Moved from under it: the riser stands on the ground there.
	var p: Dictionary = under["placement"]
	assert_eq(s.set_placement(under["id"], KitDoc.floor_placement(p["x"], 8.0, p["rot_y"])), "")
	for it in _decks(s, "riser"):
		assert_near(it["params"]["height"], 0.4, 1e-9, "on the ground")
	assert_eq(KitWorld.riser_base(s.doc["environment"]), 0.0)
	assert_true(s.undo())
	assert_eq(s.doc, was, "undone in one step")
	s.remove(PackedStringArray([under["id"]]))
	assert_eq(KitWorld.riser_base(s.doc["environment"]), 0.0, "removed from under it")
	assert_true(s.undo())
	assert_eq(s.doc, was, "undone in one step")
	# Decks on decks go as high as a deck does: 2.8 m on a 2.7 m deck.
	var low := s.add_item("stage_deck", KitDoc.floor_placement(7.0, 0.5), {"size": "2x1", "height": 2.7})
	var high := s.add_item("stage_deck", KitDoc.floor_placement(7.0, 0.5), {"size": "1x1", "height": 2.8})
	assert_true(low != "" and high != "", "setup: two decks off the stage")
	assert_eq(PartRegistry.get_type("stage_deck").param("base").max_value, 2.7, "the base reaches a deck's height less its frame")
	assert_near(KitDoc.find_item(s.doc, high)["params"]["base"], 2.7, 1e-9, "the upper deck stands on the lower")


func test_decks_snap_edge_to_edge() -> void:
	var s := _by_hand()
	var deck := _item("stage_deck", {"size": "2x1"})
	var r := StageSnap.snap(s.doc, deck, 5.08, 0.55, 0.0)
	_assert_place(r, [5.0, 0.5, 0.0], "its left edge on the stage's right edge, its sides on a row's")
	assert_eq(r["params"], deck["params"], "the deck as it was")
	r = StageSnap.snap(s.doc, deck, 4.9, -0.4, 0.0)
	_assert_place(r, [5.0, -0.5, 0.0], "from the other side too")
	# More than 0.15 m from every other deck's edge: as given.
	r = StageSnap.snap(s.doc, deck, 5.3, 0.55, 0.0)
	_assert_place(r, [5.3, 0.55, 0.0], "out of reach")
	# A deck already there is no edge for itself: dragged a little, it goes back.
	var own: Dictionary = _deck_at(s, 3.0, -2.5)
	var p: Dictionary = own["placement"]
	r = StageSnap.snap(s.doc, own, float(p["x"]) + 0.1, float(p["z"]) - 0.05, 0.0)
	_assert_place(r, [p["x"], p["z"], 0.0], "back on its own spot, between its neighbours")
	# An imperial stage's edge, 12 ft from the middle, to a micrometre.
	var imperial := KitStore.new()
	imperial.set_setting("environment.deck_set", "imperial")
	imperial.set_setting("environment.mode", "stage")
	imperial.set_setting("environment.stage.build", "decks")
	r = StageSnap.snap(imperial.doc, _item("stage_deck", {"size": "8x4"}), 3.6576 + 1.2192 + 0.1, 0.0, 0.0)
	assert_near(r["x"], 3.6576 + 1.2192, 1e-6, "flush with the imperial edge")


func test_decks_turn_in_quarter_steps() -> void:
	var s := _by_hand()
	var deck := _item("stage_deck", {"size": "2x1"})
	assert_eq(StageSnap.snap(s.doc, deck, 20.0, 20.0, 50.0)["rot_y"], 90.0)
	assert_eq(StageSnap.snap(s.doc, deck, 20.0, 20.0, 30.0)["rot_y"], 0.0)
	assert_eq(StageSnap.snap(s.doc, deck, 20.0, 20.0, -100.0)["rot_y"], -90.0)
	# Turned, its long side runs along Z, and its edges snap as it lies.
	var r := StageSnap.snap(s.doc, deck, 4.58, 0.05, 50.0)
	_assert_place(r, [4.5, 0.0, 90.0], "1 m along X, 2 m along Z")


func test_decks_cant_overlap_at_one_level() -> void:
	var s := _by_hand()
	var spec := func(x: float, z: float, h: float) -> Array:
		return [{"ref": "r0", "type": "stage_deck", "params": {"size": "2x1", "height": h}, "placement": KitDoc.floor_placement(x, z)}]
	assert_eq(s.try_add(spec.call(0.0, 0.0, 0.6))["reason"], OVERLAP, "on the stage at its own height")
	assert_eq(s.try_add(spec.call(-2.0, 1.5, 0.69))["reason"], OVERLAP, "9 cm up is still one level")
	assert_eq(s.try_add(spec.call(-2.0, 1.5, 0.7))["reason"], "", "a deck's frame up is a level of its own")
	assert_eq(s.try_add(spec.call(4.995, 0.5, 0.6))["reason"], "", "a hair over the edge is no overlap")
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var was := s.doc.duplicate(true)
	assert_eq(s.add_items(spec.call(0.0, 0.0, 0.6)), PackedStringArray(), "refused")
	assert_eq(notices, [OVERLAP], "saying why")
	assert_eq(s.doc, was, "nothing added")
	var up := s.add_item("stage_deck", KitDoc.floor_placement(0.0, 0.0), {"size": "2x1", "height": 1.0})
	assert_true(up != "", "a deck up on the stage")
	assert_near(KitDoc.find_item(s.doc, up)["params"]["base"], 0.6, 1e-9, "standing on the stage")
	var stand := s.add_item("snare_stand", KitDoc.floor_placement(0.0, 0.0))
	assert_true(stand != "", "setup: a snare stand on it")
	assert_near(_y(s.doc, stand), 1.0, 1e-6, "stands on its top")
	# Lowered toward the stage's level, it stops a frame above it.
	notices.clear()
	s.update_params(up, {"height": 0.62})
	assert_near(KitDoc.find_item(s.doc, up)["params"]["height"], 0.7, 1e-3, "stopped where it clears")
	assert_true(KitDoc.find_item(s.doc, up)["params"]["height"] >= 0.7 - 1e-6, "never into the stage's level")
	assert_eq(notices, [OVERLAP])
	# Moved onto another deck of its level: stopped short of it.
	var side := s.add_item("stage_deck", KitDoc.floor_placement(5.0, 0.5), {"size": "2x1", "height": 0.6})
	assert_true(side != "", "setup: a deck beside the stage")
	var went := s.move_floor(PackedStringArray([side]), -1.0, 0.0)
	assert_true(went.x > -0.02 and went.x <= 0.0, "it stops at the stage's edge: %s" % went)
	assert_eq(s.blocked_by, OVERLAP)


func test_deck_set_change_keeps_a_custom_layout() -> void:
	var s := _by_hand()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 2.0)
	s.set_setting("environment.riser.depth", 2.0)
	var mine := _structure(s.doc)
	var was: Array = _ids(_decks(s, "riser"))
	s.set_setting("environment.deck_set", "imperial")
	assert_eq(_structure(s.doc), mine, "the custom layout keeps the decks it has")
	var riser := _decks(s, "riser")
	var sizes := {}
	for it in riser:
		sizes[it["params"]["size"]] = true
		assert_near(it["params"]["height"], 1.0, 1e-9, "on the hand-laid decks")
	assert_eq(sizes.keys(), ["8x4", "4x4"], "the riser re-laid in 8 × 4 and 4 × 4 ft decks")
	assert_near(s.doc["environment"]["riser"]["width"], 2.4384, 1e-6, "8 ft wide")
	assert_eq(_ids(riser), was, "with its decks' ids")
	assert_true(s.undo(), "one step")
	assert_eq(_decks(s, "riser").map(func(it: Dictionary) -> String: return it["params"]["size"]), ["2x1", "1x1", "1x1"])


## Stairs and a loading ramp are solid to the kit: a box over their
## footprint, from the ground up to their top (their handrails left out).
## Built for you, a kit piece can't be added into them or dragged into
## them; Deck by deck, they can't be dragged or added onto a kit piece
## either, as other overlaps are refused. Stage pieces are left to the
## stage's own rules (a truss tower beside the stairs is no overlap).
func test_stairs_and_a_ramp_are_solid_to_the_kit() -> void:
	var s := _metric()
	s.set_setting("environment.stage.ramp", true)
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	for type_id in ["stage_stairs", "loading_ramp"]:
		var p: Dictionary = _of(s, type_id, "stage")[0]["placement"]
		notices.clear()
		assert_eq(s.add_item("floor_tom", KitDoc.floor_placement(float(p["x"]), float(p["z"]))), "", "no floor tom in the %s" % type_id)
		var said: String = notices[0] if notices.size() == 1 else ""
		assert_true(said.begins_with("Floor tom") and said.contains("would go through %s" % PartRegistry.get_type(type_id).name), "%s: says why: %s" % [type_id, notices])
	var at: Dictionary = _of(s, "stage_stairs", "stage")[0]["placement"]
	var tom := s.add_item("floor_tom", KitDoc.floor_placement(float(at["x"]) - 1.2, float(at["z"])))
	assert_true(tom != "", "setup: a floor tom on the ground clear of the stairs")
	var got := s.move_floor(PackedStringArray([tom]), 1.2, 0.0)
	assert_true(got.x < 0.9, "it stops short of the stairs: %s" % got)
	assert_true(s.blocked_by.contains("would go through Stage stairs"), "and says why: %s" % s.blocked_by)
	# Deck by deck: the stairs can't be dragged or set down on a floor tom.
	var d := _by_hand()
	var stairs: String = _of(d, "stage_stairs")[0]["id"]
	var by: Dictionary = KitDoc.find_item(d.doc, stairs)["placement"]
	var on_ground := d.add_item("floor_tom", KitDoc.floor_placement(float(by["x"]), float(by["z"]) - 3.0))
	assert_true(on_ground != "", "setup: a floor tom on the ground in the stairs' way")
	got = d.move_floor(PackedStringArray([stairs]), 0.0, -3.0)
	assert_true(got.y > -2.6 and got.y < -1.5, "the stairs stop short of it: %s" % got)
	assert_true(d.blocked_by.begins_with("Stage stairs") and d.blocked_by.contains("would go through Floor tom"), "and say why: %s" % d.blocked_by)
	var away := d.add_item("floor_tom", KitDoc.floor_placement(-7.0, 0.0))
	assert_true(away != "", "setup: a floor tom further off")
	assert_eq(d.add_item("loading_ramp", KitDoc.floor_placement(-7.0, 0.0)), "", "no ramp set down on it")
	assert_eq(d.set_placement(stairs, KitDoc.floor_placement(-7.0, 0.0, 90.0)).contains("would go through Floor tom"), true, "nor the stairs put there")
	# A ramp made higher, so longer, stops where it meets it.
	var ramp := d.add_item("loading_ramp", KitDoc.floor_placement(-7.0, 2.0))
	assert_true(ramp != "", "setup: a ramp just behind it")
	d.update_params(ramp, {"height": 1.0})
	var high := float(KitDoc.find_item(d.doc, ramp)["params"]["height"])
	assert_true(high > 0.6 and high < 1.0, "a 1 m ramp would reach the floor tom: it stops short, at %.3f m" % high)
	assert_eq(Overlap.check(d.doc, KitWorld.compute(d.doc)), [], "nothing through anything")
	var now: Dictionary = KitDoc.find_item(d.doc, stairs)["placement"]
	assert_true(d.add_item("truss_tower", KitDoc.floor_placement(float(now["x"]) - 0.12, float(now["z"]))) != "", "a stage piece in the stairs is the stage's business")


## Overlap checks stairs and a ramp as one box: their width × run, from the
## ground up to their top, with no handrails, turned as they are.
func test_stairs_overlap_as_a_box() -> void:
	var s := _metric()
	var stairs: Dictionary = _of(s, "stage_stairs", "stage")[0]
	var xf := KitWorld.compute(s.doc)["xforms"][stairs["id"]] as Transform3D
	for rails in [true, false]:
		stairs["params"]["handrails"] = rails
		var box: Dictionary = Overlap.steps_shape(stairs, xf)
		assert_eq(box["type"], "box")
		assert_vec_near(box["center"], Vector3(-4.28, 0.3, 1.5), 1e-6, "rails %s: the run's middle, half its height up" % rails)
		var reach := Overlap.box_of(box)
		assert_vec_near(reach.size, Vector3(0.56, 0.6, 1.0), 1e-6, "rails %s: run across X (turned 90), width along Z, the deck's height" % rails)


## Built for you's stairs, ramp and PA wings say what they are when an edit
## of them is refused: built from the stage settings, freed by Deck by deck.
## The deck copy is for decks alone.
func test_built_stairs_ramp_and_wings_say_they_are_built_for_you() -> void:
	var s := _metric()
	s.set_setting("environment.stage.ramp", true)
	s.set_setting("environment.stage.wings", true)
	var was := s.doc.duplicate(true)
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var stairs: String = _of(s, "stage_stairs", "stage")[0]["id"]
	var ramp: String = _of(s, "loading_ramp", "stage")[0]["id"]
	var wing: String = _of(s, "pa_wing", "stage")[0]["id"]
	s.update_params(stairs, {"handrails": false})
	s.remove(PackedStringArray([stairs]))
	assert_eq(s.duplicate_items(PackedStringArray([stairs])), PackedStringArray(), "the stairs aren't copied")
	s.remove(PackedStringArray([ramp]))
	s.update_params(wing, {"width": 3.0})
	assert_eq(notices, [BUILT_OWN, BUILT_OWN, BUILT_OWN, BUILT_OWN, BUILT_OWN], "each says it is built for you")
	assert_eq(s.move_floor(PackedStringArray([stairs]), 0.0, 1.0), Vector2.ZERO, "the stairs don't move")
	assert_eq(s.blocked_by, BUILT_OWN)
	assert_eq(s.set_placement(wing, KitDoc.floor_placement(9.0, 9.0)), BUILT_OWN, "nor a wing")
	assert_eq(s.doc, was, "nothing changed")
	var deck: String = _decks(s, "stage")[0]["id"]
	assert_eq(s.set_placement(deck, KitDoc.floor_placement(9.0, 9.0)), MOVE_ONE, "a deck keeps the deck copy")


## Relay hands each built piece's id on to a piece of its own kind and type:
## a ramp never takes a wing's id, nor a stage deck a riser deck's.
func test_relay_keeps_ids_by_kind_and_type() -> void:
	var s := _metric()
	s.set_setting("environment.stage.wings", true)
	var wings := _ids(_of(s, "pa_wing", "stage"))
	var stairs: String = _of(s, "stage_stairs", "stage")[0]["id"]
	s.set_setting("environment.stage.ramp", true)
	assert_eq(_ids(_of(s, "pa_wing", "stage")), wings, "the wings keep their ids")
	assert_eq(_of(s, "stage_stairs", "stage")[0]["id"], stairs, "and the stairs")
	assert_false(wings.has(_of(s, "loading_ramp", "stage")[0]["id"]), "the ramp has an id of its own")
	s.set_setting("environment.riser.enabled", true)
	var riser := _ids(_decks(s, "riser"))
	var decks := _ids(_decks(s, "stage"))
	s.set_setting("environment.stage.width", 10.0)
	var wider := _ids(_decks(s, "stage"))
	assert_eq(wider.size(), 33, "setup: 10 × 6 m")
	assert_eq(wider.slice(0, 27), decks, "the stage's decks keep theirs, in order")
	assert_eq(_ids(_decks(s, "riser")), riser, "the riser's keep theirs")
	assert_eq(_of(s, "stage_stairs", "stage")[0]["id"], stairs, "the stairs keep theirs")
	assert_eq(_ids(_of(s, "pa_wing", "stage")), wings, "the wings keep theirs")
	for id in wider.slice(27):
		assert_false(riser.has(id) or wings.has(id) or id == stairs, "a new deck takes no other piece's id")


func test_round_trip_through_all_three_settings_loses_nothing() -> void:
	var s := _by_hand()
	s.remove(PackedStringArray([_deck_at(s, 3.0, -2.5)["id"]]))
	s.set_setting("environment.riser.enabled", true)
	var snare := s.add_item("snare_stand", KitDoc.floor_placement(0.3, 0.3))
	assert_true(snare != "", "setup: a snare stand on the riser")
	# A PA wing of the user's own beside the stage.
	var wing := s.add_item("pa_wing", KitDoc.floor_placement(6.0, 0.0))
	assert_true(wing != "", "setup: a PA wing beside the stage")
	# A box truss over the stage's front, with a hoist up to the hall's ceiling.
	var truss := s.add_item("box_truss", KitDoc.floor_placement(0.0, -2.5), {"length": "3", "trim": 5.0})
	var hoist := s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5))
	assert_true(truss != "" and hoist != "", "setup: a truss and its hoist")
	var rig := _rig(s.doc)
	assert_eq(rig.keys(), [truss, hoist], "setup: the Stage's rig")
	var stage := _structure(s.doc)
	var stage_riser := _decks(s, "riser")
	_assert_lands(s, snare, "Stage")
	s.set_setting("environment.mode", "outdoor")
	# Outdoors, the roof canopy with its scrims.
	s.set_setting("environment.stage.canopy", true)
	var outdoor := _structure(s.doc)
	var canopy := _canopy(s.doc)
	assert_eq(canopy.values().map(func(it: Dictionary) -> String: return it["type"]), ["roof_canopy", "scrim_wall", "scrim_wall", "scrim_wall"], "setup: Outdoor's canopy and its three scrims")
	var outdoor_riser := _decks(s, "riser")
	assert_eq(_rig(s.doc), {}, "the truss stays with the Stage")
	_assert_lands(s, snare, "Outdoor")
	s.set_setting("environment.mode", "floor")
	assert_eq(_structure(s.doc), {}, "the Floor has no stage")
	assert_eq(_rig(s.doc), {}, "nor truss")
	assert_eq(_canopy(s.doc), {}, "nor canopy")
	_assert_lands(s, snare, "Floor")
	s.set_setting("environment.mode", "stage")
	assert_eq(s.doc["environment"]["stage"]["build"], "decks", "the Stage built by hand")
	assert_eq(_structure(s.doc), stage, "the Stage's own decks, stairs and wing, with their ids")
	assert_eq(_rig(s.doc), rig, "its truss and hoist, with their ids, the chain to the hall's ceiling")
	assert_eq(_canopy(s.doc), {}, "the canopy stays outdoors")
	assert_eq(_decks(s, "riser"), stage_riser, "its riser")
	_assert_lands(s, snare, "Stage again")
	s.set_setting("environment.mode", "outdoor")
	assert_eq(s.doc["environment"]["stage"]["build"], "auto", "Outdoor built for you")
	assert_eq(_structure(s.doc), outdoor, "Outdoor's own, with their ids")
	assert_eq(_rig(s.doc), {}, "and no truss")
	assert_eq(_canopy(s.doc), canopy, "its canopy and scrims, with their ids")
	assert_eq(_decks(s, "riser"), outdoor_riser, "its riser")
	_assert_lands(s, snare, "Outdoor again")


## The truss pieces, towers and hoists of `doc`, as id -> item.
func _rig(doc: Dictionary) -> Dictionary:
	var out := {}
	for it: Dictionary in doc["items"]:
		if ["box_truss", "truss_corner", "truss_tower", "chain_hoist"].has(it["type"]):
			out[it["id"]] = it
	return out


## The roof canopies and scrims of `doc`, as id -> item.
func _canopy(doc: Dictionary) -> Dictionary:
	var out := {}
	for it: Dictionary in doc["items"]:
		if ["roof_canopy", "scrim_wall"].has(it["type"]):
			out[it["id"]] = it
	return out


## The kit is all there, every id is unique, the surface is in step, and the
## snare stand stands at the surface's height at its spot.
func _assert_lands(s: KitStore, snare: String, what: String) -> void:
	var ids := {}
	for it: Dictionary in s.doc["items"]:
		assert_false(ids.has(it["id"]), "%s: %s once" % [what, it["id"]])
		ids[it["id"]] = true
	for it: Dictionary in s.doc["environment"]["stage"]["kept"]:
		assert_false(ids.has(it["id"]), "%s: %s not both in the kit and put aside" % [what, it["id"]])
	assert_true(ids.has(snare), what + ": the snare stand came along")
	var env: Dictionary = s.doc["environment"]
	assert_eq(env["surface"], StageSurface.tops(s.doc), what + ": the surface in step")
	var p: Dictionary = KitDoc.find_item(s.doc, snare)["placement"]
	var want := KitWorld.surface_height(env, p["x"], p["z"])
	assert_near(_y(s.doc, snare), want, 1e-6, what + ": the snare stand on what's under it")
	assert_true(want > 0.0, what + ": on the riser")


## Stairs and the like slide along an edge only as far as its free run goes,
## and of two edges as near, go to the one whose run holds them.
func test_snapped_pieces_stay_on_the_free_run_of_an_edge() -> void:
	var s := _metric()
	# Off the back-left corner, nearer the back edge than the left: on the
	# back edge, kept clear of the corner (not 0.8 m past it).
	var r := StageSnap.snap(s.doc, _item("stage_stairs"), -4.4, 3.3, 0.0)
	_assert_place(r, [-3.5, 3.28, 180.0], "on the back edge, its side at the corner")
	r = StageSnap.snap(s.doc, _item("stage_stairs"), -4.2, 3.4, 0.0)
	_assert_place(r, [-4.28, 2.5, 90.0], "nearer the left edge: on it, its side at the corner")
	# With the wings on, beside the left wing: on its back side, clear of
	# the stage's deck (not 0.1 m into it).
	s.set_setting("environment.stage.wings", true)
	r = StageSnap.snap(s.doc, _item("stage_stairs"), -4.4, -0.8, 0.0)
	_assert_place(r, [-4.5, -0.72, 180.0], "on the wing's back side")
	# Along the stage's left edge the run stops at the wing.
	r = StageSnap.snap(s.doc, _item("stage_stairs"), -4.3, -0.6, 90.0)
	_assert_place(r, [-4.28, -0.5, 90.0], "on the left edge behind the wing")
	# A PA wing slides on its run too.
	var w := StageSnap.snap(s.doc, _item("pa_wing", {"width": 2.0, "depth": 2.0}), -5.3, 2.8, 0.0)
	_assert_place(w, [-5.0, 2.0, 0.0], "flush with the left edge, its back at the stage's back")
	# A tie, off a corner of a lone 1 × 0.5 m deck: the short side can't
	# hold 1 m stairs, so they go to the long one.
	var d := _by_hand()
	d.remove(PackedStringArray(_structure(d.doc).keys()))
	assert_true(d.add_item("stage_deck", KitDoc.floor_placement(0.0, 0.0), {"size": "1x0.5"}) != "", "setup: one deck")
	r = StageSnap.snap(d.doc, _item("stage_stairs"), 0.6, 0.55, 0.0)
	_assert_place(r, [0.0, 0.53, 180.0], "on the long side, centred on it")


## A floor piece's turning ring lies on the floor, the stage or the riser
## under it; a piece standing on the ground (a deck) has it on its own top.
func test_the_ring_sits_on_a_decks_own_top() -> void:
	var s := _by_hand()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.z", 0.5)
	var under: Dictionary = _deck_at(s, 0.0, 0.5)
	var at := Vector2(under["placement"]["x"], under["placement"]["z"])
	assert_near(KitWorld.surface_height(s.doc["environment"], at.x, at.y), 1.0, 1e-9, "setup: the riser over the deck")
	assert_near(RotateRing.height_for(s.doc, PackedStringArray([under["id"]]), at), 0.61, 1e-9, "on the deck's own top")
	var stand := s.add_item("snare_stand", KitDoc.floor_placement(0.0, 0.5))
	assert_near(RotateRing.height_for(s.doc, PackedStringArray([stand]), Vector2(0.0, 0.5)), 1.01, 1e-9, "a stand's on the riser")


func test_hand_placed_entries_are_off_in_built_for_you() -> void:
	var cat := CatalogPanel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(cat)
	cat.set_stage_shown(true)
	var by_hand := ["stage_deck", "pa_wing", "loading_dock", "stage_stairs", "loading_ramp"]
	for id in by_hand:
		assert_true(cat.entry_for(id) != null, "setup: %s in the catalog" % id)
	cat.set_stage_build("auto")
	for id in by_hand:
		var b := cat.entry_for(id)
		assert_true(b.disabled, id + ": off in Built for you")
		assert_eq(b.tooltip_text, BY_HAND_TIP, id + ": saying where to turn them on")
	assert_false(cat.entry_for("snare_drum").disabled, "the kit's entries stay on")
	cat.set_stage_build("decks")
	for id in by_hand:
		var b := cat.entry_for(id)
		assert_false(b.disabled, id + ": on Deck by deck")
		assert_eq(b.tooltip_text, PartRegistry.get_type(id).description, id + ": its own tooltip back")
	cat.set_stage_build("auto")
	cat.rebuild()
	assert_true(cat.entry_for("stage_deck").disabled, "still off once the catalog is rebuilt")
	cat.free()


## A drag of a stage piece goes where StageSnap puts it, and the height the
## stairs take with them lands in the drag's own undo step.
func test_a_dragged_stage_piece_snaps_in_one_step() -> void:
	var s := _by_hand()
	var wing := s.add_item("pa_wing", KitDoc.floor_placement(6.0, 0.5), {"height": 1.0})
	assert_true(wing != "", "setup: a 1 m wing beside the stage")
	var stairs: Dictionary = _of(s, "stage_stairs")[0]
	var start: Dictionary = stairs["placement"].duplicate()
	var was := s.doc.duplicate(true)
	s.begin_gesture()
	# On the way, in the 1 m gap between the stage and the wing, stairs up to
	# the wing's 1 m top would run 1.12 m: through the stage.
	assert_eq(Interaction.snap_step(s, stairs["id"], start, Vector2(9.0, -0.5), 0.0), STEPS)
	assert_eq(s.doc, was, "refused on the way")
	assert_eq(Interaction.snap_step(s, stairs["id"], start, Vector2(11.5, -1.0), 0.0), "")
	s.end_gesture()
	var now := KitDoc.find_item(s.doc, stairs["id"])
	_assert_place(now["placement"], [7.0 + StageStairs.run(1.0) * 0.5, 0.5, -90.0], "up to the wing's right side")
	assert_near(now["params"]["height"], 1.0, 1e-9, "to the wing's top")
	assert_true(s.undo(), "one step")
	assert_eq(s.doc, was, "the whole drag undone at once")
	# Turned on the ring, a deck turns in quarter steps.
	var deck := s.add_item("stage_deck", KitDoc.floor_placement(8.0, 0.0), {"size": "2x1"})
	assert_true(deck != "", "setup: a deck on its own")
	var p: Dictionary = KitDoc.find_item(s.doc, deck)["placement"].duplicate()
	assert_eq(Interaction.snap_step(s, deck, p, Vector2.ZERO, 20.0), "")
	assert_eq(KitDoc.find_item(s.doc, deck)["placement"], p, "a little turn is none")
	assert_eq(Interaction.snap_step(s, deck, p, Vector2.ZERO, 70.0), "")
	_assert_place(KitDoc.find_item(s.doc, deck)["placement"], [8.0, 0.0, 90.0], "a quarter turn")
	# A built piece in Built for you stays where it is, and says why.
	var auto := _metric()
	var built: Dictionary = _decks(auto, "stage")[0]
	var as_built := auto.doc.duplicate(true)
	assert_eq(Interaction.snap_step(auto, built["id"], built["placement"], Vector2(10.0, 0.0), 0.0), MOVE_ONE)
	assert_eq(auto.doc, as_built, "it stays")
	assert_true(Interaction.snaps(auto.doc, PackedStringArray([built["id"]])), "one stage piece snaps")
	assert_false(Interaction.snaps(auto.doc, PackedStringArray([built["id"], _decks(auto, "stage")[1]["id"]])), "a group moves as a group")


## A stage piece dropped from the catalog goes where StageSnap puts it, and
## the preview shows it there.
func test_a_dropped_stage_piece_snaps() -> void:
	var s := _by_hand()
	var r := DropPlan.compute(s, "stage_stairs", "", Vector2(3.7, -1.0))
	assert_eq([r["error"], r["reason"]], ["", ""])
	var it := KitDoc.find_item(r["work"], r["ids"][0])
	_assert_place(it["placement"], [4.28, -1.0, -90.0], "the stairs against the right edge")
	assert_near(it["params"]["height"], 0.6, 1e-9, "up to the deck")
	r = DropPlan.compute(s, "stage_deck", "", Vector2(5.08, 0.55))
	assert_eq(r["reason"], "")
	_assert_place(KitDoc.find_item(r["work"], r["ids"][0])["placement"], [5.0, 0.5, 0.0], "a deck edge to edge with the stage")
	assert_eq(DropPlan.compute(s, "stage_deck", "", Vector2(0.0, 0.0))["reason"], OVERLAP, "and red over a deck at its level")
	var ids := s.add_items(DropPlan.compute(s, "stage_deck", "", Vector2(5.08, 0.55))["specs"])
	assert_eq(ids.size(), 1, "the drop adds it")
	_assert_place(KitDoc.find_item(s.doc, ids[0])["placement"], [5.0, 0.5, 0.0], "where the preview showed it")


# --- Ruling A: box select -------------------------------------------------

## The Rock 5-piece on a metric first-visit stage, built `build`.
func _kit_on_stage(build: String) -> KitStore:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.stage.build", build)
	return s


## A top view of `s`'s stage and an Interaction on it: {"vp", "inter"}.
func _top_view(s: KitStore) -> Dictionary:
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.own_world_3d = true
	(Engine.get_main_loop() as SceneTree).root.add_child(vp)
	var rig := CameraRig.new()
	vp.add_child(rig)
	var kv := KitView.new()
	kv.bind(s)
	vp.add_child(kv)
	rig.apply_preset("top", AABB(Vector3(-5, 0, -4), Vector3(10, 1.5, 8)), Vector3.ZERO, true)
	var inter := Interaction.new()
	inter.store = s
	inter.kit_view = kv
	inter.rig = rig
	inter.viewport = vp
	inter._box = Panel.new()
	return {"vp": vp, "inter": inter}


func _free_view(view: Dictionary) -> void:
	var inter: Interaction = view["inter"]
	inter._box.free()
	inter.free()
	(view["vp"] as SubViewport).free()


## The kit's pieces (not the stage's), in item order.
func _kit_ids(s: KitStore) -> PackedStringArray:
	var out := PackedStringArray()
	for it: Dictionary in s.doc["items"]:
		if not Setting.is_stage_type(it["type"]):
			out.append(it["id"])
	return out


## The kit's floor outline (x, z), from its pieces' shapes.
func _kit_outline(s: KitStore, inter: Interaction) -> Rect2:
	var out := Rect2()
	var has := false
	for id in _kit_ids(s):
		var b := MeshKit.aabb_of_node(inter.kit_view.node_for(id))
		var r := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
		out = out.merge(r) if has else r
		has = true
	return out


## On screen, the box round the floor rectangle `r` (x, z).
func _on_screen(inter: Interaction, r: Rect2) -> Rect2:
	var cam := inter.rig.camera()
	var out := Rect2(cam.unproject_position(Vector3(r.position.x, 0.0, r.position.y)), Vector2.ZERO)
	for c: Vector2 in [r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		out = out.expand(cam.unproject_position(Vector3(c.x, 0.0, c.y)))
	return out


## The stage decks (not the riser's) whose footprint `r` (x, z) overlaps.
func _decks_under(s: KitStore, r: Rect2) -> PackedStringArray:
	var out := PackedStringArray()
	for it: Dictionary in s.doc["items"]:
		if it["type"] == "stage_deck" and it.get("built", "") != "riser":
			var p: Dictionary = it["placement"]
			if StageDecks.footprint(p["x"], p["z"], p["rot_y"], StageDecks.size_of(it["params"]["size"])).intersects(r):
				out.append(it["id"])
	return out


## Built for you: a box round the kit on the stage takes the kit, not the
## decks it stands on, so the kit can be moved.
func test_a_box_round_the_kit_on_a_built_stage_takes_the_kit() -> void:
	var s := _kit_on_stage("auto")
	var view := _top_view(s)
	var inter: Interaction = view["inter"]
	var round_kit := _on_screen(inter, _kit_outline(s, inter)).grow(10.0)
	var boxed := inter._in_box(round_kit)
	var built := Array(boxed).filter(func(id: String) -> bool: return KitDoc.find_item(s.doc, id).get("built", "") == "stage")
	assert_true(built.size() > 0, "setup: built decks are in the box")
	inter._box_select(round_kit)
	assert_eq(inter.selection, _kit_ids(s), "the kit, and no deck")
	var got := Interaction.drag_step(s, inter.selection, Vector2(0.2, 0.0), Vector2.ZERO)
	assert_near(got.x, 0.2, 1e-6, "the kit moves on the stage")
	assert_eq(s.blocked_by, "")
	_free_view(view)


## Deck by deck: a box round the kit and the decks under it takes the kit
## alone, so moving it leaves the stage where it is.
func test_a_box_round_the_kit_and_its_decks_takes_the_kit() -> void:
	var s := _kit_on_stage("decks")
	var view := _top_view(s)
	var inter: Interaction = view["inter"]
	var outline := _kit_outline(s, inter)
	var under := _decks_under(s, outline)
	assert_true(under.size() > 0, "setup: decks under the kit")
	var all := outline
	for id in under:
		var it := KitDoc.find_item(s.doc, id)
		var p: Dictionary = it["placement"]
		all = all.merge(StageDecks.footprint(p["x"], p["z"], p["rot_y"], StageDecks.size_of(it["params"]["size"])))
	var round_all := _on_screen(inter, all).grow(10.0)
	var boxed := inter._in_box(round_all)
	for id in under:
		assert_true(boxed.has(id), "setup: a deck under the kit is in the box")
	inter._box_select(round_all)
	assert_eq(inter.selection, _kit_ids(s), "the kit alone")
	_free_view(view)


## Deck by deck: a box round bare decks takes them.
func test_a_box_round_bare_decks_takes_them() -> void:
	var s := _kit_on_stage("decks")
	var view := _top_view(s)
	var inter: Interaction = view["inter"]
	var a: Dictionary = _deck_at(s, 3.5, -2.5)
	var b: Dictionary = _deck_at(s, 3.5, -1.5)
	assert_true(a["id"] != b["id"], "setup: two decks")
	# Round their centres, (3, -2.5) and (3.5, -1.5), and no other piece's.
	var round_two := _on_screen(inter, Rect2(2.2, -2.8, 1.6, 1.6))
	assert_eq(inter._in_box(round_two), PackedStringArray([a["id"], b["id"]]) if s.doc["items"].find(a) < s.doc["items"].find(b) \
		else PackedStringArray([b["id"], a["id"]]), "setup: the two decks alone are in the box")
	inter._box_select(round_two)
	assert_eq(inter.selection.size(), 2, "both")
	assert_true(inter.selection.has(a["id"]) and inter.selection.has(b["id"]))
	_free_view(view)


## On the Floor a box round the kit and its rug takes both: only the stage's
## pieces give way to the kit.
func test_a_box_round_the_kit_and_its_rug_takes_both() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var rug := s.add_item("drum_rug", KitDoc.floor_placement(0.0, -0.2))
	assert_true(rug != "", "setup: a rug under the kit")
	var view := _top_view(s)
	var inter: Interaction = view["inter"]
	var b := MeshKit.aabb_of_node(inter.kit_view.node_for(rug))
	var all := _kit_outline(s, inter).merge(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
	var round_all := _on_screen(inter, all).grow(10.0)
	assert_true(inter._in_box(round_all).has(rug), "setup: the rug is in the box")
	inter._box_select(round_all)
	assert_true(inter.selection.has(rug), "the rug")
	assert_eq(inter.selection, _kit_ids(s), "with the kit")
	_free_view(view)


# --- Ruling B: a deck is always at a quarter turn ------------------------

func test_a_deck_lands_at_a_quarter_turn() -> void:
	var s := _by_hand()
	var deck: String = _deck_at(s, 1.0, -2.5)["id"]
	var p: Dictionary = KitDoc.find_item(s.doc, deck)["placement"]
	var at := Vector2(p["x"], p["z"])
	# Off the stage, where it can turn freely.
	var spot := KitDoc.floor_placement(at.x, -6.0, 40.0)
	assert_eq(s.set_placement(deck, spot), "", "setup: placed")
	assert_eq(KitDoc.find_item(s.doc, deck)["placement"]["rot_y"], 0.0, "40° lands at 0°, the nearest quarter turn")
	spot["rot_y"] = 50.0
	assert_eq(s.set_placement(deck, spot), "")
	assert_eq(KitDoc.find_item(s.doc, deck)["placement"]["rot_y"], 90.0, "50° lands at 90°")
	spot["rot_y"] = 0.0
	assert_eq(s.set_placement(deck, spot), "", "setup: squared again")
	var squared := s.doc.duplicate(true)
	assert_eq(s.rotate_floor(PackedStringArray([deck]), 15.0, Vector2(at.x, -6.0)), 0.0, "a 15° turn turns nothing")
	assert_eq(KitDoc.find_item(s.doc, deck)["placement"]["rot_y"], 0.0, "a 15° turn leaves it at 0°")
	assert_eq(s.doc, squared, "and lands nothing")
	assert_eq(s.doc["environment"]["surface"], StageSurface.tops(s.doc), "the surface in step")


func test_a_file_opens_with_its_decks_at_a_quarter_turn() -> void:
	var s := _by_hand()
	var d := s.doc.duplicate(true)
	var deck: Dictionary = {}
	for it: Dictionary in d["items"]:
		if it["type"] == "stage_deck" and it.get("built", "") == "":
			deck = it
			break
	deck["placement"]["rot_y"] = 100.0
	var r := KitFile.parse(KitFile.serialize(d))
	assert_false(r.has("error"), "setup: it opens")
	assert_eq(KitDoc.find_item(r["doc"], deck["id"])["placement"]["rot_y"], 90.0, "100° opens at 90°")


# --- Fix round 1 ------------------------------------------------------------

## Deck by deck, two 2 × 1 decks of the user's own edge to edge beside the
## stage at (8, 0) and (10, 0), selected: {"s", "inter", "ids"}.
func _deck_pair() -> Dictionary:
	var s := _by_hand()
	var a := s.add_item("stage_deck", KitDoc.floor_placement(8.0, 0.0), {"size": "2x1"})
	var b := s.add_item("stage_deck", KitDoc.floor_placement(10.0, 0.0), {"size": "2x1"})
	assert_true(a != "" and b != "", "setup: two decks")
	var inter := Interaction.new()
	inter.store = s
	inter.select(PackedStringArray([a, b]))
	return {"s": s, "inter": inter, "ids": PackedStringArray([a, b])}


## The pair turned a quarter turn anticlockwise about (9, 0): a 2 m column,
## edge to edge, each deck at rot_y 90.
func _assert_column(s: KitStore, ids: PackedStringArray, what: String) -> void:
	var a := KitDoc.find_item(s.doc, ids[0])
	var b := KitDoc.find_item(s.doc, ids[1])
	_assert_place(a["placement"], [9.0, 1.0, 90.0], what + ": the first deck")
	_assert_place(b["placement"], [9.0, -1.0, 90.0], what + ": the second deck")
	var ra := StageDecks.footprint_of(a)
	var rb := StageDecks.footprint_of(b)
	assert_near(ra.position.y, rb.end.y, 1e-6, what + ": edge to edge")
	assert_near(ra.size.y + rb.size.y, 4.0, 1e-6, what + ": a column 4 m long, 1 m wide")
	assert_near(ra.size.x, 1.0, 1e-6)


## A ring drag of a group with decks in it turns the group in whole quarter
## turns, places and decks together, in one undo step.
func test_a_group_with_decks_turns_by_the_ring_in_quarter_turns() -> void:
	var pair := _deck_pair()
	var s: KitStore = pair["s"]
	var inter: Interaction = pair["inter"]
	var was := s.doc.duplicate(true)
	s.begin_gesture()
	inter._begin_turn(Vector2(9.0, 0.0))
	for i in range(1, 45):
		inter._turn_to(2.0 * i)  # to 88°, a step at a time
	s.end_gesture()
	_assert_column(s, pair["ids"], "turned by the ring")
	assert_true(s.undo())
	assert_eq(s.doc, was, "undone in one step")
	inter.free()


## A turn key or button press on a group with decks turns it a whole
## quarter turn the way asked, in one undo step; one that can't be made is
## refused, saying why.
func test_a_press_turns_a_group_with_decks_a_quarter_turn() -> void:
	var pair := _deck_pair()
	var s: KitStore = pair["s"]
	var inter: Interaction = pair["inter"]
	var toasts := []
	inter.toast_requested.connect(func(t: String) -> void: toasts.append(t))
	var was := s.doc.duplicate(true)
	inter.rotate_selection(15.0)
	_assert_column(s, pair["ids"], "Q/E")
	assert_true(s.undo())
	assert_eq(s.doc, was, "undone in one step")
	# The panel's Rotate +15° turns the same way (Interaction.turn_floor).
	assert_eq(Interaction.turn_floor(s, pair["ids"], 15.0), "")
	_assert_column(s, pair["ids"], "Rotate +15°")
	assert_true(s.undo())
	assert_eq(s.doc, was, "undone in one step")
	assert_eq(toasts, [])
	# A deck where the column would go: the turn is refused, nothing moves.
	assert_true(s.add_item("stage_deck", KitDoc.floor_placement(9.0, 1.5), {"size": "1x1"}) != "", "setup: a deck in the way")
	var blocked := s.doc.duplicate(true)
	inter.rotate_selection(15.0)
	assert_eq(s.doc, blocked, "nothing turned")
	assert_eq(toasts, [OVERLAP], "saying why")
	inter.free()


## A catalog click adds at the view's centre: a deck there over a full
## stage goes edge to edge beside it, and stairs to the nearest free edge.
func test_a_clicked_stage_piece_goes_where_it_fits() -> void:
	var s := _by_hand()
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var plan := PlanAdd.plan(s.doc, "stage_deck", "", Vector2.ZERO)
	var ids := s.add_items(DropPlan.click_specs(s, plan["specs"], plan.get("updates", {})), plan.get("updates", {}), true)
	assert_eq(ids.size(), 1, "one deck added")
	assert_eq(notices, [], "with no refusal")
	var r := StageDecks.footprint_of(KitDoc.find_item(s.doc, ids[0]))
	assert_near(r.position.x, 4.0, 1e-6, "edge to edge with the stage's right side")
	assert_true(r.position.y >= -3.0 - 1e-6 and r.end.y <= 3.0 + 1e-6, "beside it")
	assert_eq(_decks(s).size(), 28)
	# On a free spot a deck stays at the centre.
	var off := PlanAdd.plan(s.doc, "stage_deck", "", Vector2(0.0, -8.0))
	ids = s.add_items(DropPlan.click_specs(s, off["specs"], off.get("updates", {})), off.get("updates", {}), true)
	assert_eq(ids.size(), 1)
	_assert_place(KitDoc.find_item(s.doc, ids[0])["placement"], [0.0, -8.0, 0.0], "where it was asked for")
	# Stairs go to the nearest free edge, however far.
	plan = PlanAdd.plan(s.doc, "stage_stairs", "", Vector2(1.0, -2.0))
	ids = s.add_items(DropPlan.click_specs(s, plan["specs"], plan.get("updates", {})), plan.get("updates", {}), true)
	assert_eq(ids.size(), 1)
	var stairs := KitDoc.find_item(s.doc, ids[0])
	var run := (StageSurface.SOURCES["stage_stairs"]["rect"] as Callable).call({"params": stairs["params"], "placement": KitDoc.floor_placement(0, 0, 0)}).size.y as float
	_assert_place(stairs["placement"], [1.0, -3.0 - run * 0.5, 0.0], "against the front edge, facing in")
	assert_eq(notices, [])


# --- Fix round 2 ------------------------------------------------------------

## A catalog click as main.add_part makes it, at (x, z) on the floor: the
## ids added (none when refused).
func _click(s: KitStore, type_id: String, at: Vector2) -> PackedStringArray:
	var plan := PlanAdd.plan(s.doc, type_id, "", at)
	return s.add_items(DropPlan.click_specs(s, plan["specs"], plan.get("updates", {})), plan.get("updates", {}), true)


## With the walls on, a clicked deck goes to the first spot beside the stage
## the store takes: here the front, as PA wings stand at the stage's sides
## and back (the hall's walls give way: they grow round the decks).
func test_a_clicked_deck_goes_where_the_store_takes_it() -> void:
	var s := _metric()
	s.set_setting("environment.stage.stairs", false)
	s.set_setting("environment.stage.wings", true)
	s.set_setting("environment.stage.build", "decks")
	s.set_setting("environment.room.enabled", true)
	for wing: Dictionary in _of(s, "pa_wing"):
		var side := signf(float(wing["placement"]["x"]))
		assert_eq(s.set_placement(wing["id"], KitDoc.floor_placement(side * 5.0, 0.0)), "", "setup: a wing at the stage's side")
	var back := _click(s, "pa_wing", Vector2(0.0, 2.5))
	assert_eq(back.size(), 1, "setup: a wing at the stage's back")
	if back.size() == 1:
		_assert_place(KitDoc.find_item(s.doc, back[0])["placement"], [0.0, 4.0, 0.0], "setup: the back wing")
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var ids := _click(s, "stage_deck", Vector2.ZERO)
	assert_eq(notices, [], "no refusal")
	assert_eq(ids.size(), 1, "one deck added")
	var it := KitDoc.find_item(s.doc, ids[0]) if ids.size() == 1 else {}
	if not it.is_empty():
		_assert_place(it["placement"], [0.0, -3.5, 0.0], "edge to edge with the stage's front")
		assert_eq(RoomFit.blocked_by(s.doc, KitWorld.compute(s.doc), ids[0]), "", "inside the hall")


## Decks, PA wings and the loading dock can't go through each other at one
## level; a deck over a wing, a frame or more higher, can.
func test_decks_and_wings_cant_overlap_at_one_level() -> void:
	var s := _metric()
	s.set_setting("environment.stage.wings", true)
	s.set_setting("environment.stage.build", "decks")
	var wing: Dictionary = {}
	for it: Dictionary in _of(s, "pa_wing"):
		if float(it["placement"]["x"]) > 0.0:
			wing = it
	_assert_place(wing["placement"], [5.0, -2.0, 0.0], "setup: the right wing, the user's own")
	# A deck dropped into the wing, at the stage's height.
	var drop := DropPlan.compute(s, "stage_deck", "", Vector2(5.0, -2.0))
	assert_eq(drop["reason"], OVERLAP, "a deck in the wing is refused")
	# The wing dragged into the stage.
	var p: Dictionary = wing["placement"]
	var was := s.doc.duplicate(true)
	assert_eq(Interaction.snap_step(s, wing["id"], p, Vector2(-5.0, 1.0), 0.0), OVERLAP, "the wing in the stage is refused")
	assert_eq(s.set_placement(wing["id"], KitDoc.floor_placement(0.0, -1.0)), OVERLAP)
	assert_eq(s.doc, was, "nothing changed")
	# Pushed into the stage, it stops at the stage's edge (within the 1 cm
	# two tops may overlap).
	var got := s.move_floor(PackedStringArray([wing["id"]]), -1.0, 0.0)
	assert_true(got.x > -0.02 and got.x <= 0.0, "it stops at the edge (moved %s)" % got.x)
	assert_eq(s.blocked_by, OVERLAP)
	# A deck 0.4 m above the wing's top stands on it.
	var h := float(wing["params"]["height"]) + 0.4
	var on := s.add_item("stage_deck", KitDoc.floor_placement(5.0, -2.0), {"size": "1x1", "height": h})
	assert_true(on != "", "a deck over the wing, higher, is allowed")
	assert_near(KitDoc.find_item(s.doc, on)["params"]["base"], float(wing["params"]["height"]), 1e-6, "standing on the wing")


# --- Fix round 3 ------------------------------------------------------------

## Asserts the STANDING piece `id` of `s` is through no other at its level.
func _through_none(s: KitStore, id: String, what: String) -> void:
	var it := KitDoc.find_item(s.doc, id)
	for other: Dictionary in s.doc["items"]:
		if other["id"] != id and StageRules.STANDING.has(other["type"]) and other["placement"]["kind"] == "floor":
			assert_false(StageRules.through(it, other), "%s: not through %s at %s" % [what, other["type"], other["placement"]])


## Ctrl+D on `id` of `s`: one copy, through no top at its level, with no
## notice; one undo takes it away.
func _assert_copies_clear(s: KitStore, id: String, what: String) -> void:
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var was := s.doc.duplicate(true)
	var copies := s.duplicate_items(PackedStringArray([id]))
	assert_eq(copies.size(), 1, what + ": copied")
	assert_eq(notices, [], what + ": with no notice")
	if copies.size() == 1:
		_through_none(s, copies[0], what + "'s copy")
	assert_true(s.undo())
	assert_eq(s.doc, was, what + ": one undo takes the copy away")


func test_a_copied_wing_goes_beside_it() -> void:
	var s := _metric()
	s.set_setting("environment.stage.wings", true)
	s.set_setting("environment.stage.build", "decks")
	var right := ""
	for it: Dictionary in _of(s, "pa_wing"):
		if float(it["placement"]["x"]) > 0.0:
			right = it["id"]
	_assert_copies_clear(s, right, "the right wing")


func test_a_copied_dock_goes_beside_it() -> void:
	var s := _by_hand()
	var dock := s.add_item("loading_dock", KitDoc.floor_placement(0.0, 4.0))
	assert_true(dock != "", "setup: a dock behind the stage")
	_assert_copies_clear(s, dock, "the dock")


## A PA wing clicked from the catalog over the stage goes flush against the
## stage's nearest free side.
func test_a_clicked_wing_goes_flush_with_the_stage() -> void:
	var s := _by_hand()
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var ids := _click(s, "pa_wing", Vector2.ZERO)
	assert_eq(notices, [], "no refusal")
	assert_eq(ids.size(), 1, "a wing added")
	if ids.size() != 1:
		return
	_through_none(s, ids[0], "the wing")
	var wing := KitDoc.find_item(s.doc, ids[0])
	var r: Rect2 = (StageSurface.SOURCES["pa_wing"]["rect"] as Callable).call(wing)
	var stage := Rect2(-4.0, -3.0, 8.0, 6.0)
	var flush := [absf(r.end.x - stage.position.x), absf(r.position.x - stage.end.x), absf(r.end.y - stage.position.y), absf(r.position.y - stage.end.y)]
	assert_near(flush.min(), 0.0, 1e-6, "flush against a side (%s)" % r)
	assert_true(r.grow(1e-3).intersects(stage), "beside the stage, not away from it (%s)" % r)


## Asserts the footprint (StageSurface.SOURCES) of stairs or a ramp `id` of
## `s` lies over no other piece of the stage's structure by more than
## StageRules.OVERLAP_SLACK each way: their shapes lie inside their
## footprints, so none goes through it.
func _steps_clear(s: KitStore, id: String, what: String) -> void:
	var it := KitDoc.find_item(s.doc, id)
	var rect_of := func(x: Dictionary) -> Rect2: return (StageSurface.SOURCES[x["type"]]["rect"] as Callable).call(x)
	var r: Rect2 = rect_of.call(it)
	for other: Dictionary in s.doc["items"]:
		if other["id"] == id or not StageRules.STRUCTURE.has(other["type"]) or other["placement"]["kind"] != "floor":
			continue
		var o: Rect2 = rect_of.call(other)
		var across := minf(r.end.x, o.end.x) - maxf(r.position.x, o.position.x)
		var deep := minf(r.end.y, o.end.y) - maxf(r.position.y, o.position.y)
		assert_false(across > StageRules.OVERLAP_SLACK and deep > StageRules.OVERLAP_SLACK,
			"%s: clear of the %s at %s" % [what, other["type"], other["placement"]])


## Ctrl+D on the stairs or the ramp: the copy goes edge to edge beside it,
## as a deck's does, on the first side clear of the stage (the stairs' +X
## side is the stage itself), with no notice; one undo takes it away.
func test_copied_stairs_and_ramp_go_beside_them() -> void:
	var s := _metric()
	s.set_setting("environment.stage.ramp", true)
	s.set_setting("environment.stage.build", "decks")
	var stairs: Dictionary = _of(s, "stage_stairs")[0]
	var ramp: Dictionary = _of(s, "loading_ramp")[0]
	_assert_place(stairs["placement"], [-4.0 - StageStairs.run(0.6) * 0.5, 1.5, 90.0], "setup: the stairs at the left edge")
	_assert_place(ramp["placement"], [2.0, 3.0 + LoadingRamp.run(0.6) * 0.5, 180.0], "setup: the ramp at the back")
	var cases := [
		[stairs["id"], [-4.0 - StageStairs.run(0.6) * 1.5, 1.5, 90.0], "the stairs"],
		[ramp["id"], [2.0 + 1.2, 3.0 + LoadingRamp.run(0.6) * 0.5, 180.0], "the ramp"],
	]
	for c: Array in cases:
		var notices := []
		var heard := func(t: String) -> void: notices.append(t)
		s.notice.connect(heard)
		var was := s.doc.duplicate(true)
		var copies := s.duplicate_items(PackedStringArray([c[0]]))
		s.notice.disconnect(heard)
		assert_eq(copies.size(), 1, "%s: copied" % c[2])
		assert_eq(notices, [], "%s: with no notice" % c[2])
		if copies.size() == 1:
			_assert_place(KitDoc.find_item(s.doc, copies[0])["placement"], c[1], "%s's copy, edge to edge beside it" % c[2])
			_steps_clear(s, copies[0], "%s's copy" % c[2])
		assert_true(s.undo())
		assert_eq(s.doc, was, "%s: one undo takes the copy away" % c[2])


## Stairs dragged onto the stage, or into another flight, are refused; a
## move by keys into the stage stops at its edge (their footprint over a
## deck's top by no more than OVERLAP_SLACK); a deck dragged onto the stairs
## is refused the same.
func test_stairs_cant_be_dragged_into_a_stage_piece() -> void:
	var s := _by_hand()
	var stairs: Dictionary = _of(s, "stage_stairs")[0]
	var id: String = stairs["id"]
	var start: Dictionary = stairs["placement"].duplicate()
	var was := s.doc.duplicate(true)
	assert_eq(Interaction.snap_step(s, id, start, Vector2(-float(start["x"]), -1.5), 0.0), STEPS, "onto the middle of the stage, out of reach of its edges")
	assert_eq(s.doc, was, "it stays")
	var went := s.move_floor(PackedStringArray([id]), 1.0, 0.0)
	assert_true(went.x >= 0.0 and went.x <= StageRules.OVERLAP_SLACK + 1e-3, "into the stage, it stops at its edge: %s" % went)
	assert_eq(s.blocked_by, STEPS)
	var other := s.add_item("stage_stairs", KitDoc.floor_placement(start["x"], 0.0, 90.0))
	assert_true(other != "", "setup: another flight along the left edge")
	_steps_clear(s, other, "setup: the other flight")
	assert_eq(s.set_placement(other, KitDoc.floor_placement(start["x"], 1.2, 90.0)), STEPS, "into the first flight")
	var deck := s.add_item("stage_deck", KitDoc.floor_placement(-6.0, 1.5), {"size": "2x1", "height": 0.6})
	assert_true(deck != "", "setup: a deck clear of the stairs")
	assert_eq(s.set_placement(deck, KitDoc.floor_placement(-5.0, 1.5)), STEPS, "a deck onto the stairs")


## Stairs keyed toward the stage stop at its edge, not under the deck's
## frame, so the deck they meet still goes to every height from 0.2 to
## 2.0 m, lowered or raised, with no notice.
func test_keyed_stairs_leave_the_decks_height_free() -> void:
	var s := _by_hand()
	var id: String = _of(s, "stage_stairs")[0]["id"]
	var went := s.move_floor(PackedStringArray([id]), 0.3, 0.0)
	assert_true(went.x >= 0.0 and went.x <= StageRules.OVERLAP_SLACK + 1e-3, "setup: keyed to the stage's edge: %s" % went)
	var deck := _deck_at(s, -3.99, 1.5)
	assert_false(deck.is_empty(), "setup: the deck the stairs meet")
	var notices: Array[String] = []
	s.notice.connect(func(m: String) -> void: notices.append(m))
	for h: float in [0.4, 0.2, 0.5, 1.2, 2.0, 0.6]:
		s.update_params(deck["id"], {"height": h})
		assert_near(float(KitDoc.find_item(s.doc, deck["id"])["params"]["height"]), h, 1e-9, "the deck goes to %s m" % h)
	assert_eq(notices, [], "nothing stops it")


## The Height of stairs or a ramp against a deck: it lands at the value
## asked, its top end stays at the deck's edge and the rest grows or shrinks
## away from it, with no notice. Off every edge it keeps its centre.
func test_stairs_and_ramp_grow_away_from_the_deck() -> void:
	var s := _metric()
	s.set_setting("environment.stage.ramp", true)
	s.set_setting("environment.stage.build", "decks")
	var notices: Array[String] = []
	s.notice.connect(func(m: String) -> void: notices.append(m))
	var rect_of := func(id: String) -> Rect2:
		var it := KitDoc.find_item(s.doc, id)
		return (StageSurface.SOURCES[it["type"]]["rect"] as Callable).call(it)
	# The stairs meet the stage's left edge (x -4) with their +X end.
	var stairs: String = _of(s, "stage_stairs")[0]["id"]
	for h: float in [1.2, 2.0, 0.2, 0.6]:
		s.update_params(stairs, {"height": h})
		var it := KitDoc.find_item(s.doc, stairs)
		assert_near(float(it["params"]["height"]), h, 1e-9, "the stairs go to %s m" % h)
		assert_near((rect_of.call(stairs) as Rect2).end.x, -4.0, 1e-6, "%s m: the stairs' top end at the edge" % h)
		_assert_place(it["placement"], [-4.0 - StageStairs.run(h) * 0.5, 1.5, 90.0], "%s m: the stairs grown away from it" % h)
	# The ramp meets the back edge (z 3) with its -Z end.
	var ramp: String = _of(s, "loading_ramp")[0]["id"]
	for h: float in [1.0, 0.3, 0.6]:
		s.update_params(ramp, {"height": h})
		var it := KitDoc.find_item(s.doc, ramp)
		assert_near(float(it["params"]["height"]), h, 1e-9, "the ramp goes to %s m" % h)
		assert_near((rect_of.call(ramp) as Rect2).position.y, 3.0, 1e-6, "%s m: the ramp's top end at the edge" % h)
		_assert_place(it["placement"], [2.0, 3.0 + LoadingRamp.run(h) * 0.5, 180.0], "%s m: the ramp grown away from it" % h)
	assert_eq(notices, [], "no notice")
	# Stairs on their own on the ground keep their centre.
	var lone := s.add_item("stage_stairs", KitDoc.floor_placement(-8.0, 6.0, 30.0))
	assert_true(lone != "", "setup: stairs off every edge")
	var at: Dictionary = KitDoc.find_item(s.doc, lone)["placement"].duplicate()
	s.update_params(lone, {"height": 1.4})
	assert_near(float(KitDoc.find_item(s.doc, lone)["params"]["height"]), 1.4, 1e-9, "setup: raised")
	assert_eq(KitDoc.find_item(s.doc, lone)["placement"], at, "off every edge: where they were")


## Metres from the centre of stairs `w` wide with a run of `run`, turned
## `degrees`, to the farthest of their true footprint along X.
func _half_x(degrees: float, w: float, run: float) -> float:
	var a := deg_to_rad(degrees)
	return w * 0.5 * absf(cos(a)) + run * 0.5 * absf(sin(a))


## Stairs turned off a quarter turn are judged by their true footprint (the
## flight's width × run at its own rotation), not by the quarter turn's
## rectangle. At the stage's left edge, turned to 50° by the Rotation field
## they would cut 0.26 m into the deck there, so the turn is refused; turned
## with others, the turn stops short. At each of 50°, 60°, 70°, 80°, 100°,
## 110° and 120°, placed clear of the edge, a move 0.15 m into the deck is
## refused with the notice, and keyed toward it they stop at its edge.
func test_turned_stairs_cant_cut_into_a_deck() -> void:
	var s := _by_hand()
	var id: String = _of(s, "stage_stairs")[0]["id"]
	var start: Dictionary = KitDoc.find_item(s.doc, id)["placement"].duplicate()
	var run := StageStairs.run(0.6)
	var cut := func() -> float:
		var p: Dictionary = KitDoc.find_item(s.doc, id)["placement"]
		return float(p["x"]) + _half_x(float(p["rot_y"]), 1.0, run) + 4.0
	var was := s.doc.duplicate(true)
	assert_eq(s.set_placement(id, KitDoc.floor_placement(start["x"], start["z"], 50.0)), STEPS, "turned to 50° where they stand, by the Rotation field")
	assert_eq(s.doc, was, "they stay")
	var turned := s.rotate_floor(PackedStringArray([id]), -40.0, Vector2(start["x"], start["z"]))
	assert_true(absf(turned) < 5.0, "turned toward 50° with others, they stop short: %s°" % turned)
	assert_eq(s.blocked_by, STEPS)
	assert_true(cut.call() <= StageRules.OVERLAP_SLACK + 1e-3, "and stop at the edge: %s m in" % cut.call())
	for a: float in [50.0, 60.0, 70.0, 80.0, 100.0, 110.0, 120.0]:
		var hx := _half_x(a, 1.0, run)
		assert_eq(s.set_placement(id, KitDoc.floor_placement(-4.0 - hx - 0.02, 1.5, a)), "", "%s°: setup: 2 cm clear of the edge" % a)
		var before := s.doc.duplicate(true)
		assert_eq(s.set_placement(id, KitDoc.floor_placement(-4.0 - hx + 0.15, 1.5, a)), STEPS, "%s°: 0.15 m into the deck" % a)
		assert_eq(s.doc, before, "%s°: they stay" % a)
		var went := s.move_floor(PackedStringArray([id]), 0.3, 0.0)
		assert_true(went.x >= 0.02 and went.x <= 0.02 + StageRules.OVERLAP_SLACK + 1e-3, "%s°: keyed in, they stop at the edge: %s" % [a, went])


## Stairs at 45° just clear of the stage are allowed: facing its front-left
## corner with their top end 2 cm off it, where the quarter turn's
## rectangle would reach 7 cm into the deck there; and 5 mm off its left
## edge.
func test_stairs_at_45_degrees_just_clear_of_a_deck_are_allowed() -> void:
	var s := _by_hand()
	var id: String = _of(s, "stage_stairs")[0]["id"]
	var run := StageStairs.run(0.6)
	var c := Vector2(-4.0, -3.0) - Vector2(1.0, 1.0).normalized() * (run * 0.5 + 0.02)
	assert_eq(s.set_placement(id, KitDoc.floor_placement(c.x, c.y, 45.0)), "", "facing the front-left corner, 2 cm off it")
	_assert_place(KitDoc.find_item(s.doc, id)["placement"], [c.x, c.y, 45.0], "there")
	var x := -4.0 - _half_x(45.0, 1.0, run) - 0.005
	assert_eq(s.set_placement(id, KitDoc.floor_placement(x, 1.5, 45.0)), "", "5 mm off the left edge")
	_assert_place(KitDoc.find_item(s.doc, id)["placement"], [x, 1.5, 45.0], "there")


## With stairs turned 60° placed 5 mm clear of the stage's left edge, the
## deck they face still goes to every height with no notice, as with stairs
## at a quarter turn; and a deck put down where they stand, 0.15 m into
## their true footprint (past where the quarter turn's rectangle reaches),
## is refused with the notice, as one put onto stairs at a quarter turn is.
func test_a_deck_cant_be_put_onto_turned_stairs() -> void:
	var s := _by_hand()
	var id: String = _of(s, "stage_stairs")[0]["id"]
	var start: Dictionary = KitDoc.find_item(s.doc, id)["placement"].duplicate()
	var run := StageStairs.run(0.6)
	var hx := _half_x(60.0, 1.0, run)
	assert_eq(s.set_placement(id, KitDoc.floor_placement(-4.0 - hx - 0.005, 1.5, 60.0)), "", "setup: turned 60°, 5 mm off the left edge")
	var edge := _deck_at(s, -3.99, 1.5)
	assert_false(edge.is_empty(), "setup: the deck they face")
	var notices: Array[String] = []
	var heard := func(m: String) -> void: notices.append(m)
	s.notice.connect(heard)
	for h: float in [0.4, 0.2, 0.5, 1.2, 2.0, 0.6]:
		s.update_params(edge["id"], {"height": h})
		assert_near(float(KitDoc.find_item(s.doc, edge["id"])["params"]["height"]), h, 1e-9, "the deck goes to %s m" % h)
	assert_eq(notices, [], "nothing stops it")
	s.notice.disconnect(heard)
	# A 2 × 1 m deck from the left, its right side 0.15 m past the stairs' far
	# corner.
	var deck := s.add_item("stage_deck", KitDoc.floor_placement(-8.0, 1.5), {"size": "2x1", "height": 0.6})
	assert_true(deck != "", "setup: a deck clear of the stairs")
	var far := -4.0 - 0.005 - hx * 2.0
	var was := s.doc.duplicate(true)
	assert_eq(s.set_placement(deck, KitDoc.floor_placement(far + 0.15 - 1.0, 1.5)), STEPS, "a deck put 0.15 m onto them")
	assert_eq(s.doc, was, "it stays")
	# The same at a quarter turn, the stairs back against the edge.
	assert_eq(s.set_placement(id, start), "", "setup: the stairs back at 90°")
	assert_eq(s.set_placement(deck, KitDoc.floor_placement(float(start["x"]) - run * 0.5 + 0.15 - 1.0, 1.5)), STEPS, "at 90°, a deck put 0.15 m onto them")


## How long `step` takes, in ms at the reference speed: the best of up to 7
## (at least 3), as test_mic_cables' drag-step budget measures it.
func _best(step: Callable) -> Array:
	step.call()
	var best := INF
	var runs := 0
	while runs < 3 or (best > 18.0 and runs < 7):
		best = minf(best, KitStats.timed(step))
		runs += 1
	return [best, runs]


## One step of a drag of the stairs on the largest stage laid Deck by deck
## (metric 20 × 15 m, with its riser, PA wings and ramp, and the miked Metal
## kit): the store's edit and the 3D view's redraw, in one gesture, as
## Interaction does them. Snapped along the stage's edge (one stage piece's
## drag, snap_step) and not (a group's drag, drag_step), each at most 18 ms
## at the reference speed. They took 46 and 45 ms while a flight's every
## move routed every mic cable again and checked the flight against every
## deck by its shapes.
func test_a_stairs_drag_step_on_the_largest_stage_is_fast() -> void:
	var s := KitStore.new(StarterKits.build("Metal double-kick"))
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.stage.width", 20.0)
	s.set_setting("environment.stage.depth", 15.0)
	s.set_setting("environment.stage.wings", true)
	s.set_setting("environment.stage.ramp", true)
	s.set_setting("environment.riser.enabled", true)
	var placed := int(MicUp.run(s, KitWorld.compute(s.doc), MicUp.EVERY, false)["placed"])
	assert_true(placed >= 18, "setup: %d mics" % placed)
	s.set_setting("environment.stage.build", "decks")
	assert_true(_decks(s).size() >= 150, "setup: %d decks laid by hand" % _decks(s).size())
	var v := KitView.new()
	v.bind(s)
	var stairs: Dictionary = _of(s, "stage_stairs")[0]
	var id: String = stairs["id"]
	var start: Dictionary = stairs["placement"].duplicate()
	var moves := [0]
	s.changed.connect(func(_reason: String) -> void: moves[0] += 1)
	s.begin_gesture()
	# Back and forth by 5 mm along the stage's left edge.
	var snap := {"want": Vector2.ZERO, "way": 1.0, "refused": ""}
	var snapped := func() -> void:
		snap["want"] += Vector2(0.0, 0.005 * snap["way"])
		snap["way"] = -snap["way"]
		var why := Interaction.snap_step(s, id, start, snap["want"], 0.0)
		if why != "":
			snap["refused"] = why
	var drag := {"want": Vector2.ZERO, "got": Vector2.ZERO, "way": 1.0}
	var unsnapped := func() -> void:
		drag["want"] += Vector2(0.0, 0.005 * drag["way"])
		drag["way"] = -drag["way"]
		drag["got"] = Interaction.drag_step(s, PackedStringArray([id]), drag["want"], drag["got"])
	for c: Array in [["snapped", snapped], ["unsnapped", unsnapped]]:
		var before: int = moves[0]
		var got := _best(c[1])
		assert_eq(moves[0] - before, int(got[1]) + 1, "setup: every %s step moved the stairs" % c[0])
		assert_true(float(got[0]) <= 18.0, "%s: %.1f ms at the reference speed (budget 18, best of %d)" % [c[0], got[0], got[1]])
	assert_eq(snap["refused"], "", "setup: no step refused")
	s.end_gesture()
	v.free()
