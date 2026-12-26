extends TestCase


func _room(s: KitStore) -> Dictionary:
	return s.doc["environment"]["room"]


func _stage(s: KitStore) -> Dictionary:
	return s.doc["environment"]["stage"]


## The stairs' run beside a stage `height` high: the hall, centred on the
## stage, is twice that wider than its decks to fit round them (the stage
## stairs stand at its left edge).
func _stairs(height := 0.6) -> float:
	return 2.0 * StageStairs.run(height)


## A fresh kit on a stage with the walls on: hall 20 x 12 x 6, stage 8 x 6
## (metric decks).
func _walled_stage() -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.room.enabled", true)
	return s


func test_new_kits_have_walls_off_and_a_practice_room() -> void:
	var d := KitDoc.new_doc()
	assert_eq(d["version"], 5)
	var want := RoomRules.PRACTICE.duplicate(true)
	want.merge({"enabled": false, "audience": "empty", "playing": "medium", "hidden_pieces": [], "saved": {}})
	assert_eq(d["environment"]["room"], want)
	assert_eq(RoomRules.PRACTICE["length"], 4.5)
	assert_eq(RoomRules.PRACTICE["width"], 3.5)
	assert_eq(RoomRules.PRACTICE["materials"]["floor"], "wood_floor")
	assert_eq(RoomRules.HALL["width"], 12.0)
	assert_eq(RoomRules.HALL["materials"]["back"], "painted_concrete")


func test_defaults_are_copies() -> void:
	var d := RoomRules.defaults("floor")
	d["materials"]["floor"] = "carpet"
	assert_eq(RoomRules.defaults("floor")["materials"]["floor"], "wood_floor")
	assert_eq(RoomRules.defaults("stage"), RoomRules.HALL)


func test_mode_switch_gives_that_settings_room() -> void:
	var s := KitStore.new()
	s.set_setting("environment.room.playing", "loud")
	s.set_setting("environment.room.audience", "half")
	s.set_setting("environment.room.materials.floor", "carpet")
	var before: Dictionary = s.doc.duplicate(true)
	s.set_setting("environment.mode", "stage")
	for key in RoomRules.HALL:
		assert_eq(_room(s)[key], RoomRules.HALL[key], key)
	assert_eq(_room(s)["playing"], "loud")
	assert_eq(_room(s)["audience"], "half")
	assert_false(_room(s)["enabled"])
	assert_true(s.undo())
	assert_eq(s.doc, before, "one undo restores the practice room")


## Each setting remembers its own room: a practice room changed, then left
## for the stage and come back to, is the one the person made.
func test_each_setting_keeps_its_own_room() -> void:
	var s := KitStore.new()
	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.room.length", 6.0)
	s.set_setting("environment.room.materials.left", "brick")
	s.set_setting("environment.room.playing", "loud")
	s.set_setting("environment.mode", "stage")
	for key in RoomRules.HALL:
		assert_eq(_room(s)[key], RoomRules.HALL[key], "the first visit to the stage gives the hall: " + key)
	s.set_setting("environment.room.height", 9.0)
	s.set_setting("environment.room.materials.front", "curtains")
	s.set_setting("environment.room.audience", "full")
	s.set_setting("environment.mode", "floor")
	assert_eq(_room(s)["length"], 6.0, "the practice room's length is back")
	assert_eq(_room(s)["materials"]["left"], "brick", "and its left wall")
	assert_eq(_room(s)["width"], RoomRules.PRACTICE["width"])
	assert_eq(_room(s)["height"], RoomRules.PRACTICE["height"])
	# What goes with the room whichever setting it is.
	assert_true(_room(s)["enabled"])
	assert_eq(_room(s)["playing"], "loud")
	assert_eq(_room(s)["audience"], "full")
	s.set_setting("environment.mode", "stage")
	assert_eq(_room(s)["height"], 9.0, "the hall is the one left")
	assert_eq(_room(s)["materials"]["front"], "curtains")
	assert_eq(_room(s)["length"], RoomRules.HALL["length"])
	assert_eq(_room(s)["materials"]["left"], RoomRules.HALL["materials"]["left"])


## One undo takes back each switch, and the room the switch saved with it.
func test_undo_each_switch() -> void:
	var s := KitStore.new()
	s.set_setting("environment.room.length", 6.0)
	var practice: Dictionary = s.doc.duplicate(true)
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.room.width", 14.0)
	var hall: Dictionary = s.doc.duplicate(true)
	s.set_setting("environment.mode", "floor")
	assert_eq(_room(s)["length"], 6.0)
	assert_true(s.undo())
	assert_eq(s.doc, hall, "one undo goes back to the hall")
	assert_true(s.undo())
	assert_true(s.undo())
	assert_eq(s.doc, practice, "and back to the practice room, with nothing saved")
	assert_true(s.redo())
	assert_true(s.redo())
	assert_true(s.redo())
	assert_eq(_room(s)["length"], 6.0, "redo brings the practice room back again")


## A stage grown while the hall was away, or while it was there with the
## walls off, still gets a hall that fits round it when the hall comes back.
## Each stage setting keeps its own stage, so the one way it grows while the
## hall is away is a version 4 kit, saved on the floor, whose stage outgrew
## the hall it kept.
func test_a_grown_stage_gets_a_hall_that_fits() -> void:
	var hall := RoomRules.defaults("stage")
	hall["length"] = 9.0
	var r := KitFile.parse(JSON.stringify({"format": "drumkit", "version": 4, "units": "cm", "environment": {"mode": "floor",
		"stage": {"width": 16.0, "depth": 14.0, "height": 0.6}, "room": {"enabled": true, "saved": {"stage": hall}}}}))
	var s := KitStore.new(r["doc"])
	s.set_setting("environment.mode", "stage")
	assert_near(_room(s)["width"], 16.0 + _stairs(), 1e-6, "the hall widens round the stage and its stairs")
	assert_eq(_room(s)["length"], 14.0 + RoomRules.AUDIENCE_FLOOR, "and lengthens")
	assert_eq(_stage(s)["width"], 16.0, "the stage keeps its size")
	s = _walled_stage()
	s.set_setting("environment.room.enabled", false)
	s.set_setting("environment.stage.width", 18.0)
	s.set_setting("environment.mode", "floor")
	s.set_setting("environment.mode", "stage")
	assert_eq(_stage(s)["width"], 18.0)
	assert_near(_room(s)["width"], 18.0 + _stairs(), 1e-6)
	s.set_setting("environment.room.enabled", true)
	assert_eq(_stage(s)["width"], 18.0, "the hall fits round it")


func test_stage_and_room_limit_each_other() -> void:
	var s := _walled_stage()
	s.set_setting("environment.room.width", 5.0)
	assert_near(_room(s)["width"], 8.0 + _stairs(), 1e-6, "round the stage and its stairs")
	s = _walled_stage()
	s.set_setting("environment.room.length", 7.0)
	assert_eq(_room(s)["length"], 8.0)
	s = _walled_stage()
	s.set_setting("environment.stage.width", 15.0)
	assert_eq(_stage(s)["width"], 10.0, "the whole metres that leave the stairs room in 12 m")
	s.set_setting("environment.room.enabled", false)
	s.set_setting("environment.stage.width", 15.0)
	assert_eq(_stage(s)["width"], 15.0)
	s.set_setting("environment.room.enabled", true)
	assert_near(_room(s)["width"], 15.0 + _stairs(), 1e-6)
	assert_eq(_stage(s)["width"], 15.0)


func test_stage_depth_stops_short_of_the_audience_floor() -> void:
	var s := _walled_stage()
	s.set_setting("environment.room.length", 9.0)
	s.set_setting("environment.stage.depth", 15.0)
	assert_eq(_stage(s)["depth"], 7.0)
	assert_eq(_room(s)["length"], 9.0)


## A value the rules put straight back is not an edit: the last real one is
## still what undo takes back, and the panels are told to show the value again.
func test_a_value_held_by_a_limit_makes_no_undo_step() -> void:
	var s := _walled_stage()
	s.set_setting("environment.room.width", 8.0)
	s.set_setting("environment.room.height", 5.0)
	s.undo()
	var heard := []
	s.changed.connect(func(reason: String) -> void: heard.append(reason))
	s.set_setting("environment.room.width", 5.0)
	assert_eq(heard, ["settings"])
	assert_true(s.can_redo(), "redo kept")
	s.undo()
	assert_eq(_room(s)["width"], 12.0)


func test_kit_spot_stays_inside_the_practice_room() -> void:
	var s := KitStore.new()
	s.set_setting("environment.room.from_back", 6.0)
	assert_eq(_room(s)["from_back"], 4.5)
	s.set_setting("environment.room.length", 2.0)
	assert_eq(_room(s)["from_back"], 2.0)
	s.undo()
	assert_eq(_room(s)["length"], 4.5)
	assert_eq(_room(s)["from_back"], 4.5, "one undo restores both")
	s.set_setting("environment.room.from_left", 50.0)
	assert_eq(_room(s)["from_left"], 3.5)


func test_room_settings_reject_bad_values() -> void:
	assert_eq(KitStore.coerce_setting("environment.room.materials.floor", "glass"), null)
	assert_eq(KitStore.coerce_setting("environment.room.materials.left", "acoustic_tiles"), null)
	assert_eq(KitStore.coerce_setting("environment.room.materials.left", "lava"), null)
	assert_eq(KitStore.coerce_setting("environment.room.materials.ceiling", "acoustic_tiles"), "acoustic_tiles")
	assert_eq(KitStore.coerce_setting("environment.room.materials.floor", "carpet"), "carpet")
	assert_eq(KitStore.coerce_setting("environment.room.length", 0.5), 1.5)
	assert_eq(KitStore.coerce_setting("environment.room.width", 500), 100.0)
	assert_eq(KitStore.coerce_setting("environment.room.height", 50), 30.0)
	assert_eq(KitStore.coerce_setting("environment.room.audience", "crowd"), null)
	assert_eq(KitStore.coerce_setting("environment.room.playing", "loud"), "loud")


func _room_pieces(s: KitStore) -> Array:
	return s.doc["items"].filter(func(it: Dictionary) -> bool: return RoomPieces.is_room_piece(it))


## Each setting keeps its own room pieces: a hall panelled on the stage puts
## nothing in the practice room, and its panels and traps come back exactly
## where they were, not crammed into the practice room's walls.
func test_each_setting_keeps_its_own_room_pieces() -> void:
	var s := _walled_stage()
	var ids := PackedStringArray()
	ids.append(s.add_item("wall_panel", KitDoc.surface_placement("back", 9.0, 3.0)))
	ids.append(s.add_item("wall_panel", KitDoc.surface_placement("left", 12.0, 2.5)))
	ids.append(s.add_item("ceiling_panel", KitDoc.surface_placement("ceiling", 6.0, 10.0)))
	ids.append(s.add_item("bass_trap", KitDoc.corner_placement("front_left")))
	assert_false(ids.has(""), "all four added on the stage: %s" % ids)
	var stage_pieces := _room_pieces(s).duplicate(true)
	assert_eq(stage_pieces.size(), 4)
	s.set_setting("environment.mode", "floor")
	assert_eq(_room_pieces(s), [], "the practice room has none of the hall's pieces")
	assert_eq(_room(s)["hidden_pieces"], [])
	var practice_id := s.add_item("wall_panel", KitDoc.surface_placement("back", 1.5, 1.4))
	assert_true(practice_id != "", "a panel added in the practice room")
	var practice_pieces := _room_pieces(s).duplicate(true)
	s.set_setting("environment.mode", "stage")
	assert_eq(_room_pieces(s), stage_pieces, "the hall's pieces are back where they were")
	s.set_setting("environment.mode", "floor")
	assert_eq(_room_pieces(s), practice_pieces, "and the practice room's panel is back")
	s.set_setting("environment.mode", "stage")
	assert_true(s.undo())
	assert_eq(_room_pieces(s), practice_pieces, "one undo takes back a switch, pieces and all")


## With the walls off the pieces put away go with their own room too.
func test_put_away_pieces_go_with_their_own_room() -> void:
	var s := _walled_stage()
	var id := s.add_item("wall_panel", KitDoc.surface_placement("back", 9.0, 3.0))
	assert_true(id != "")
	var panel: Dictionary = KitDoc.find_item(s.doc, id).duplicate(true)
	s.set_setting("environment.room.enabled", false)
	assert_eq(_room(s)["hidden_pieces"], [panel])
	s.set_setting("environment.mode", "floor")
	assert_eq(_room(s)["hidden_pieces"], [], "the practice room has nothing put away")
	s.set_setting("environment.room.enabled", true)
	assert_eq(_room_pieces(s), [], "nor on its walls")
	s.set_setting("environment.mode", "stage")
	assert_eq(_room_pieces(s), [panel], "the hall's panel is back on its wall, where it was")


## A kit saved in one setting keeps the other setting's pieces.
func test_the_other_settings_pieces_are_saved_in_the_file() -> void:
	var s := _walled_stage()
	var id := s.add_item("wall_panel", KitDoc.surface_placement("back", 9.0, 3.0))
	assert_true(id != "")
	var panel: Dictionary = KitDoc.find_item(s.doc, id).duplicate(true)
	s.set_setting("environment.mode", "floor")
	var r := KitFile.parse(KitFile.serialize(s.doc))
	assert_eq(r.get("error", ""), "")
	var t := KitStore.new()
	t.replace_doc(r["doc"])
	assert_eq(_room_pieces(t), [], "opened in the practice room")
	t.set_setting("environment.mode", "stage")
	assert_eq(_room_pieces(t), [panel], "the hall's panel comes back from the file")
