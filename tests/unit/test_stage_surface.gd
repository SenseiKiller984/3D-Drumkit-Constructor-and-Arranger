extends TestCase
## Where pieces stand: on the highest deck top under them. StageRules.sync
## works the tops out from the decks into environment.surface, which the
## store keeps in step with every kit it lands, and KitWorld reads.


## A metric kit on `mode` (a first visit's 8 × 6 m stage, 0.6 m high).
func _metric(mode := "stage") -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", mode)
	return s


## The same with the riser on: 2 × 2 m at (0, 1), 0.4 m high.
func _with_riser(mode := "stage") -> KitStore:
	var s := _metric(mode)
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 2.0)
	s.set_setting("environment.riser.depth", 2.0)
	s.set_setting("environment.riser.z", 1.0)
	s.set_setting("environment.riser.height", 0.4)
	return s


func _decks(s: KitStore, built := "stage") -> Array:
	return s.doc["items"].filter(func(it): return it["type"] == "stage_deck" and it.get("built", "") == built)


func _y(doc: Dictionary, id: String) -> float:
	return (KitWorld.compute(doc)["xforms"][id] as Transform3D).origin.y


func test_pieces_stand_on_the_highest_deck() -> void:
	for mode in ["stage", "outdoor"]:
		var s := _with_riser(mode)
		var env: Dictionary = s.doc["environment"]
		assert_near(KitWorld.surface_height(env, 0, 1), 1.0, 1e-9, "%s: on the riser" % mode)
		assert_near(KitWorld.surface_height(env, 3, -2), 0.6, 1e-9, "%s: on the stage" % mode)
		assert_eq(KitWorld.surface_height(env, 5, 0), 0.0, "%s: off the stage" % mode)
		assert_near(KitWorld.riser_base(env), 0.6, 1e-9, "%s: the riser stands on the stage" % mode)
		var seat := s.add_item("throne", KitDoc.floor_placement(0, 1))
		var tom := s.add_item("floor_tom", KitDoc.floor_placement(3, -2))
		assert_true(seat != "" and tom != "", "%s: added" % mode)
		assert_near(_y(s.doc, seat), 1.0, 1e-6, "%s: the throne stands on the riser's decks" % mode)
		assert_near(_y(s.doc, tom), 0.6, 1e-6, "%s: the floor tom on the stage's" % mode)
		# On the Floor the riser is a box on the ground, and the kit comes along.
		s.set_setting("environment.mode", "floor")
		env = s.doc["environment"]
		assert_near(KitWorld.surface_height(env, 0, 1), 0.4, 1e-9, "Floor: on the riser box")
		assert_eq(KitWorld.surface_height(env, 3, -2), 0.0, "Floor: no stage")
		assert_eq(KitWorld.riser_base(env), 0.0, "Floor: the box stands on the ground")
		assert_near(_y(s.doc, seat), 0.4, 1e-6, "Floor: the throne on the box")


## Every point of a 0.25 m grid reads what today's stage box gave: the stage's
## height over its rectangle, edges included, and the ground elsewhere.
func test_built_stage_matches_the_old_box() -> void:
	var metric := _metric()
	var imperial := KitStore.new()
	imperial.set_setting("environment.mode", "stage")
	for c in [[metric, 4.0, 3.0], [imperial, 3.6576, 3.048]]:
		var env: Dictionary = (c[0] as KitStore).doc["environment"]
		var half_w: float = c[1]
		var half_d: float = c[2]
		assert_eq([env["stage"]["width"], env["stage"]["depth"]], [half_w * 2.0, half_d * 2.0], "setup: the first visit's stage")
		var wrong := 0
		for i in range(-24, 25):
			for j in range(-20, 21):
				var x := i * 0.25
				var z := j * 0.25
				var want := 0.6 if absf(x) <= half_w and absf(z) <= half_d else 0.0
				var got := KitWorld.surface_height(env, x, z)
				if absf(got - want) > 1e-9:
					wrong += 1
					if wrong <= 5:
						fail("%s at (%s, %s): %s, not %s" % [env["deck_set"], x, z, got, want])
		assert_eq(wrong, 0, "%s: every point as the old box" % env["deck_set"])
		# The very edge is on it (an 8 ft deck's size is single precision).
		assert_near(KitWorld.surface_height(env, half_w, half_d), 0.6, 1e-9, "%s: the corner" % env["deck_set"])
		assert_eq(KitWorld.surface_height(env, half_w + 1e-4, 0.0), 0.0, "%s: just past the edge" % env["deck_set"])


func test_deck_legs_reach_what_is_under_them() -> void:
	var s := _with_riser()
	var riser := _decks(s, "riser")
	assert_eq(riser.size(), 3)
	for it in riser:
		assert_eq([it["params"]["height"], it["params"]["base"]], [1.0, 0.6], "a riser deck stands on the stage")
	for it in _decks(s):
		assert_eq(it["params"]["base"], 0.0, "a stage deck on the ground")
	# A riser over the stage's right edge (Deck by deck: Built for you keeps
	# it on the stage): the decks past it reach the ground.
	s.set_setting("environment.stage.build", "decks")
	s.set_setting("environment.riser.x", 4.0)
	var bases := []
	for it in _decks(s, "riser"):
		assert_eq(it["params"]["height"], 1.0, "one height for the whole riser")
		bases.append([it["placement"]["x"], it["params"]["base"]])
	bases.sort()
	assert_eq(bases, [[3.5, 0.6], [4.0, 0.6], [4.5, 0.0]], "the deck off the stage stands on the ground")
	var off: Dictionary = _decks(s, "riser").filter(func(it): return it["placement"]["x"] == 4.5)[0]
	var parts := PartRegistry.get_type("stage_deck").parts_extras(off["params"], "cm")
	assert_eq(parts[0], "Deck leg, 90 cm", "its legs run from the ground")
	assert_near(KitWorld.surface_height(s.doc["environment"], 4.5, 1.5), 1.0, 1e-9, "and pieces on it stand on its top")
	# Deck by deck, a deck over bare ground stands on the ground, whatever
	# base the kit had.
	var d := KitDoc.new_doc()
	var env: Dictionary = d["environment"]
	env["deck_set"] = "metric"
	env["mode"] = "stage"
	env["stage"] = StageRules.defaults("stage", "metric")
	env["stage"]["build"] = "decks"
	var t := PartRegistry.get_type("stage_deck")
	d["items"] = [{"id": "deck", "type": "stage_deck", "params": ParamDef.sanitize(t.params, {"size": "2x1", "height": 1.0, "base": 0.5}, false),
		"placement": KitDoc.floor_placement(0, 0), "locked": false}]
	StageRules.sync(d)
	assert_eq(d["items"][0]["params"]["base"], 0.0, "on the ground")
	assert_eq(env["surface"], StageSurface.tops(d))
	assert_eq(env["surface"].size(), 1)
	assert_eq([env["surface"][0]["y"], env["surface"][0]["base"], env["surface"][0]["name"], env["surface"][0]["id"]], [1.0, 0.0, "the stage", "deck"])


## Each top says what it is, and the outline bounds them: all of them, or
## those of the names asked for.
func test_tops_have_names_and_an_outline() -> void:
	var s := _with_riser()
	var env: Dictionary = s.doc["environment"]
	var riser := StageSurface.top_at(env, 0, 1)
	assert_eq([riser["name"], riser["y"], riser["base"], riser["stand"]], ["the riser", 1.0, 0.6, true])
	assert_true(_decks(s, "riser").any(func(it): return it["id"] == riser["id"]), "a riser deck's")
	assert_eq(StageSurface.top_at(env, 3, -2)["name"], "the stage")
	assert_eq(StageSurface.top_at(env, 5, 0), {}, "nothing off the stage")
	# All of them: the stairs at stage left too.
	var all := StageSurface.outline(env)
	assert_vec_near(all.position, Vector3(-4.0 - StageStairs.run(0.6), 0, -3), 1e-5, "all the tops")
	assert_vec_near(all.size, Vector3(8.0 + StageStairs.run(0.6), 1.0, 6), 1e-5, "all the tops")
	assert_eq(StageSurface.outline(env, ["the riser"]), AABB(Vector3(-1, 0, 0), Vector3(2, 1.0, 2)))
	assert_eq(StageSurface.outline(env, ["the stage"]), AABB(Vector3(-4, 0, -3), Vector3(8, 0.6, 6)))
	s.set_setting("environment.mode", "floor")
	env = s.doc["environment"]
	assert_eq(env["surface"], [{"x0": -1.0, "z0": 0.0, "x1": 1.0, "z1": 2.0, "y": 0.4, "base": 0.0, "name": "the riser", "id": "", "stand": true}],
		"Floor: the riser box alone")
	s.set_setting("environment.riser.enabled", false)
	assert_eq(StageSurface.outline(s.doc["environment"]), AABB(), "Floor with no riser: none")


func test_ray_meets_the_riser_top_first() -> void:
	var env: Dictionary = _with_riser().doc["environment"]
	var p: Variant = KitWorld.ray_surface_point(env, Vector3(0, 10, 1), Vector3.DOWN)
	assert_true(p != null, "it meets the riser")
	assert_vec_near(p, Vector3(0, 1.0, 1), 1e-6)
	var stage: Variant = KitWorld.ray_surface_point(env, Vector3(3, 10, -2), Vector3.DOWN)
	assert_vec_near(stage, Vector3(3, 0.6, -2), 1e-6, "beside it, the stage")
	var side: Variant = KitWorld.ray_surface_point(env, Vector3(0, 0.8, 5), Vector3(0, 0, -1))
	assert_vec_near(side, Vector3(0, 1.0, 2), 1e-6, "into the riser's back side: on its top edge")


func test_an_edit_to_a_deck_moves_what_stands_on_it() -> void:
	var d := KitDoc.new_doc()
	var env: Dictionary = d["environment"]
	env["deck_set"] = "metric"
	env["mode"] = "stage"
	env["stage"] = StageRules.defaults("stage", "metric")
	env["stage"]["build"] = "decks"
	var t := PartRegistry.get_type("stage_deck")
	var tom_t := PartRegistry.get_type("floor_tom")
	d["items"] = [
		{"id": "deck", "type": "stage_deck", "params": ParamDef.sanitize(t.params, {"size": "2x1", "height": 0.6}, false), "placement": KitDoc.floor_placement(0, 0), "locked": false},
		{"id": "tom", "type": "floor_tom", "params": tom_t.defaults(), "placement": KitDoc.floor_placement(0.5, 0.1), "locked": false},
	]
	StageRules.sync(d)
	var s := KitStore.new(d)
	var before := KitWorld.compute(s.doc)
	assert_near((before["xforms"]["tom"] as Transform3D).origin.y, 0.6, 1e-6, "setup: the floor tom on the deck")
	s.update_params("deck", {"height": 1.0})
	assert_eq(KitDoc.find_item(s.doc, "deck")["params"]["height"], 1.0, "setup: the deck went up")
	var after := KitWorld.compute_subtree(s.doc, before, "deck")
	assert_near((after["xforms"]["tom"] as Transform3D).origin.y, 1.0, 1e-6, "the floor tom went up with it")
	assert_eq(after["xforms"], KitWorld.compute(s.doc)["xforms"], "as working out the whole kit gives")


func test_files_never_store_the_surface() -> void:
	var s := _with_riser()
	assert_eq(s.doc["environment"]["surface"].size(), 31, "setup: 27 stage decks, the stairs and 3 riser decks")
	var text := KitFile.serialize(s.doc)
	var raw: Dictionary = JSON.parse_string(text)
	assert_false(raw["environment"].has("surface"), "the file has no surface")
	var parsed: Dictionary = KitFile.parse(text)["doc"]
	assert_eq(parsed["environment"]["surface"], StageSurface.tops(parsed), "it is worked out again")
	assert_eq(parsed["environment"]["surface"].size(), 31)


func test_undo_keeps_the_surface_in_step() -> void:
	var s := _metric()
	var stand := s.add_item("snare_stand", KitDoc.floor_placement(4.7, 0))
	assert_true(stand != "", "setup: added")
	var in_step := func(want: float, what: String) -> void:
		var env: Dictionary = s.doc["environment"]
		var p: Dictionary = KitDoc.find_item(s.doc, stand)["placement"]
		assert_eq(env["surface"], StageSurface.tops(s.doc), "%s: the surface matches the decks" % what)
		assert_near(_y(s.doc, stand), KitWorld.surface_height(env, p["x"], p["z"]), 1e-6, "%s: the stand on what is under it" % what)
		assert_near(_y(s.doc, stand), want, 1e-6, what)
	in_step.call(0.0, "off the 8 m stage")
	s.set_setting("environment.stage.width", 10.0)
	in_step.call(0.6, "on the 10 m stage")
	s.move_floor(PackedStringArray([stand]), 0.5, 0.0)
	assert_near(KitDoc.find_item(s.doc, stand)["placement"]["x"], 5.2, 1e-9, "setup: moved")
	in_step.call(0.0, "moved off it")
	assert_true(s.undo())
	in_step.call(0.6, "undo the move")
	assert_true(s.undo())
	in_step.call(0.0, "undo the width")
	assert_true(s.redo())
	in_step.call(0.6, "redo the width")


## A drum drag changes no stage piece: the kit keeps the surface it had.
func test_a_drum_drag_costs_no_stage_work() -> void:
	var s := _with_riser()
	var stand := s.add_item("snare_stand", KitDoc.floor_placement(0, 1))
	var surface: Array = s.doc["environment"]["surface"]
	s.move_floor(PackedStringArray([stand]), 0.1, 0.0)
	assert_true(is_same(s.doc["environment"]["surface"], surface), "the same surface, not worked out again")
	s.set_setting("environment.stage.height", 0.8)
	assert_false(is_same(s.doc["environment"]["surface"], surface), "a stage change works it out again")
	assert_near(KitWorld.surface_height(s.doc["environment"], 3, -2), 0.8, 1e-9)


func test_hand_edited_file_is_cleaned() -> void:
	for c in [["metric", "2x1", 7.0], ["imperial", "8x4", 7.3152]]:
		var deck_set: String = c[0]
		var s := KitStore.new()
		s.set_setting("environment.deck_set", deck_set)
		s.set_setting("environment.mode", "stage")
		var ids := s.add_items([
			{"ref": "stand", "type": "snare_stand", "placement": KitDoc.floor_placement(0, -1)},
			{"ref": "snare", "type": "snare_drum", "placement": {"kind": "mount", "parent_ref": "stand", "socket": "basket"}},
		])
		assert_eq(ids.size(), 2, "setup: a snare on its stand")
		var raw: Dictionary = JSON.parse_string(KitFile.serialize(s.doc))
		var t := PartRegistry.get_type("stage_deck")
		var odd := {"id": "odd", "type": "stage_deck", "params": t.defaults(), "placement": KitDoc.floor_placement(0, 5), "locked": false}
		odd["params"]["size"] = "3x3"
		raw["items"].append(odd)
		for it in raw["items"]:
			if it["id"] == ids[1]:
				it["built"] = "stage"
		raw["environment"]["surface"] = [{"y": 9}]
		raw["environment"]["stage"]["width"] = 7.4
		var doc: Dictionary = KitFile.parse(JSON.stringify(raw))["doc"]
		var env: Dictionary = doc["environment"]
		assert_eq(KitDoc.find_item(doc, "odd")["params"]["size"], c[1], "%s: the deck is the set's full deck" % deck_set)
		assert_false(KitDoc.find_item(doc, ids[1]).has("built"), "%s: the snare is never built for you" % deck_set)
		assert_near(env["stage"]["width"], c[2], 1e-9, "%s: the width snaps to the grid" % deck_set)
		assert_eq(env["surface"], StageSurface.tops(doc), "%s: the surface is worked out again" % deck_set)
		assert_true(env["surface"].all(func(top: Dictionary) -> bool: return top["y"] < 1.0), "%s: nothing of the stale one" % deck_set)
		assert_near(_y(doc, ids[0]), 0.6, 1e-6, "%s: the snare stand on the stage" % deck_set)
		assert_near(KitWorld.surface_height(env, 0, 5), 0.6, 1e-9, "%s: the full deck is a top" % deck_set)


## Deck by deck on the metric stage, with the hall's walls on.
func _walled_decks() -> KitStore:
	var s := _metric()
	s.set_setting("environment.stage.build", "decks")
	s.set_setting("environment.room.enabled", true)
	return s


## Whether the kit's surface is the one its decks make.
func _in_step(s: KitStore, what: String) -> void:
	assert_eq(s.doc["environment"]["surface"], StageSurface.tops(s.doc), "%s: the surface matches the decks" % what)


## A deck dropped partly through another at its level is nudged clear, and
## the kit lands with the top of where it went, not of where it was asked for.
## (A wall gives way to a deck: the hall grows round it.)
func test_a_deck_nudged_off_another_lands_in_step() -> void:
	var s := _walled_decks()
	var other := s.add_item("stage_deck", KitDoc.floor_placement(0.0, -7.0), {"size": "2x1", "height": 0.4})
	assert_true(other != "", "setup: a deck")
	# 0.9 m into it: clear only 0.9 m to its right, the furthest the store looks.
	var ids := s.add_items([{"type": "stage_deck", "params": {"size": "2x1", "height": 0.4}, "placement": KitDoc.floor_placement(1.1, -7.0)}], {}, true)
	assert_eq(ids.size(), 1, "setup: the deck went on")
	var x := float(KitDoc.find_item(s.doc, ids[0])["placement"]["x"])
	assert_near(x, 2.0, 1e-6, "setup: nudged clear of the other deck")
	_in_step(s, "the deck landed")
	# Its right end, where the deck was not asked for.
	var tom := s.add_item("floor_tom", KitDoc.floor_placement(x + 0.7, -7.0))
	assert_true(tom != "", "setup: a floor tom on it")
	_in_step(s, "a drum added")
	assert_near(_y(s.doc, tom), 0.4, 1e-6, "the floor tom stands on the deck")
	s.move_floor(PackedStringArray([tom]), -0.1, 0.0)
	_in_step(s, "the drum dragged")
	assert_near(_y(s.doc, tom), 0.4, 1e-6, "and still does")


## A copy of a deck against a wall goes past it, the hall growing round it,
## and one with no room anywhere is left out: either way the surface is the
## decks that landed.
func test_a_copied_deck_against_a_wall_lands_in_step() -> void:
	var s := _walled_decks()
	var wall := RoomGeometry.bounds(s.doc["environment"]).end.x
	var a := s.add_item("stage_deck", KitDoc.floor_placement(wall - 1.05, -7.0), {"size": "2x1", "height": 0.4})
	assert_true(a != "", "setup: a deck against the wall")
	var copies := s.duplicate_items(PackedStringArray([a]))
	assert_eq(copies.size(), 1, "setup: copied")
	var x := float(KitDoc.find_item(s.doc, copies[0])["placement"]["x"])
	assert_near(x, wall + 0.95, 1e-6, "setup: the copy beside it, past the wall")
	assert_true(RoomGeometry.bounds(s.doc["environment"]).end.x >= x + 1.0 - 1e-6, "setup: the hall grew round it")
	_in_step(s, "the copy landed")
	# A deck through the ceiling has no room for a copy: its copy is left out,
	# after the first deck's copy has gone on.
	var tall := s.add_item("stage_deck", KitDoc.floor_placement(-wall + 1.5, -7.0), {"size": "1x1", "height": 2.8})
	assert_true(tall != "", "setup: a tall deck")
	s.set_setting("environment.room.height", 2.6)
	assert_true(RoomFit.blocked_by(s.doc, KitWorld.compute(s.doc), tall) != "", "setup: the tall deck is through the ceiling")
	var decks: int = s.doc["items"].filter(func(it): return it["type"] == "stage_deck").size()
	copies = s.duplicate_items(PackedStringArray([a, tall]))
	assert_eq(copies.size(), 1, "setup: only the first deck copied")
	assert_eq(s.doc["items"].filter(func(it): return it["type"] == "stage_deck").size(), decks + 1, "setup: one more deck")
	_in_step(s, "one copy landed and one was left out")


## A trap stands on what is in its corner, so its height follows a deck
## moved, changed or taken away there.
## (A back corner: a deck in a front one would push the front wall out, to
## keep the audience's floor in front of it.)
func test_a_trap_follows_the_deck_in_its_corner() -> void:
	var s := _walled_decks()
	var trap := s.add_item("bass_trap", KitDoc.corner_placement("back_right"))
	assert_true(trap != "", "setup: a trap")
	var b := RoomGeometry.bounds(s.doc["environment"])
	var fits := func(what: String) -> void:
		var want := RoomRules.trap_fit_height(s.doc["environment"], "back_right")
		assert_near(KitDoc.find_item(s.doc, trap)["params"]["fit_height"], want, 1e-9, "%s: the trap reaches the ceiling" % what)
	var full: float = KitDoc.find_item(s.doc, trap)["params"]["fit_height"]
	var deck := s.add_item("stage_deck", KitDoc.floor_placement(b.end.x - 0.52, b.end.z - 0.52), {"size": "1x1", "height": 0.4})
	assert_true(deck != "", "setup: a deck in the corner")
	assert_near(KitDoc.find_item(s.doc, trap)["params"]["fit_height"], full - 0.4, 1e-6, "setup: the trap stands on it")
	s.move_floor(PackedStringArray([deck]), 0.0, -2.0)
	fits.call("the deck dragged away")
	assert_true(s.undo(), "setup: back in the corner")
	s.update_params(deck, {"height": 0.8})
	fits.call("the deck raised")
	s.remove(PackedStringArray([deck]))
	fits.call("the deck taken away")
	assert_near(KitDoc.find_item(s.doc, trap)["params"]["fit_height"], full, 1e-9, "on the ground again")


func test_sync_is_fast_on_the_largest_stage() -> void:
	var s := _metric()
	s.set_setting("environment.stage.width", 20.0)
	s.set_setting("environment.stage.depth", 15.0)
	s.set_setting("environment.riser.enabled", true)
	var doc: Dictionary = s.doc
	assert_eq(doc["environment"]["surface"].size(), 157 + 1 + 6, "setup: 157 stage decks, the stairs and 6 riser decks (3 x 3 m)")
	var work := func() -> void: StageRules.sync(doc)
	work.call()
	var best := INF
	var runs := 0
	while runs < 3 or (best > 3.0 and runs < 7):
		best = minf(best, KitStats.timed(work))
		runs += 1
	assert_true(best <= 3.0, "%.2f ms at the reference speed (budget 3, best of %d)" % [best, runs])
	assert_eq(doc["environment"]["surface"], StageSurface.tops(doc), "and it still matches")


## Applying a starter kit swaps the kit, not the setting: on a stage with the
## riser and the walls on, the stage's decks, the riser's and the room's trap
## stay, the surface is theirs and the trap still stands on the stage, in one
## undo step (main.apply_starter).
func test_a_starter_kit_keeps_the_stage() -> void:
	var s := _with_riser()
	s.set_setting("environment.room.enabled", true)
	# The hall as wide as the stage, with no stairs at its side: its back
	# corners are on the stage.
	s.set_setting("environment.stage.stairs", false)
	s.set_setting("environment.room.width", 8.0)
	var trap := s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	assert_true(trap != "", "setup: a trap")
	var env: Dictionary = s.doc["environment"]
	assert_true(RoomPieces.base_height(env, "back_left") > 0.5, "setup: the trap's corner is on the stage")
	var built := func(what: String) -> Array:
		return s.doc["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == what).map(
			func(it: Dictionary) -> String: return it["id"])
	var stage_ids: Array = built.call("stage")
	var riser_ids: Array = built.call("riser")
	assert_eq(stage_ids.size(), StageLayout.stage_specs(env).size(), "setup: the stage is built")
	assert_true(riser_ids.size() > 0, "setup: the riser is built")
	var before := s.doc.duplicate(true)
	s.replace_doc(KitStore.with_starter(s.doc, StarterKits.build("Rock 5-piece")))
	env = s.doc["environment"]
	assert_eq(built.call("stage"), stage_ids, "the stage's pieces stay")
	assert_eq(built.call("riser"), riser_ids, "the riser's decks stay")
	assert_eq(env["surface"], StageSurface.tops(s.doc), "the surface is the decks'")
	assert_false(KitDoc.find_item(s.doc, trap).is_empty(), "the trap stays")
	assert_near(KitDoc.find_item(s.doc, trap)["params"]["fit_height"], RoomRules.trap_fit_height(env, "back_left"), 1e-9,
		"the trap stands on the stage")
	assert_true(s.doc["items"].any(func(it: Dictionary) -> bool: return it["type"] == "kick_drum"), "the starter is in")
	assert_true(s.undo())
	assert_eq(s.doc, before, "one undo step")
