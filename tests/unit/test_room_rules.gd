extends TestCase


func _room(s: KitStore) -> Dictionary:
	return s.doc["environment"]["room"]


func _stage(s: KitStore) -> Dictionary:
	return s.doc["environment"]["stage"]


## A fresh kit on a stage with the walls on: hall 20 x 12 x 6, stage 8 x 6.
func _walled_stage() -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.room.enabled", true)
	return s


func test_new_kits_have_walls_off_and_a_practice_room() -> void:
	var d := KitDoc.new_doc()
	assert_eq(d["version"], 3)
	var want := RoomRules.PRACTICE.duplicate(true)
	want.merge({"enabled": false, "audience": "empty", "playing": "medium", "hidden_pieces": []})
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


func test_stage_and_room_limit_each_other() -> void:
	var s := _walled_stage()
	s.set_setting("environment.room.width", 5.0)
	assert_eq(_room(s)["width"], 8.0)
	s = _walled_stage()
	s.set_setting("environment.room.length", 7.0)
	assert_eq(_room(s)["length"], 8.0)
	s = _walled_stage()
	s.set_setting("environment.stage.width", 15.0)
	assert_eq(_stage(s)["width"], 12.0)
	s.set_setting("environment.room.enabled", false)
	s.set_setting("environment.stage.width", 15.0)
	assert_eq(_stage(s)["width"], 15.0)
	s.set_setting("environment.room.enabled", true)
	assert_eq(_room(s)["width"], 15.0)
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
