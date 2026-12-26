extends TestCase
## Walls keep pieces in: edits stop at the walls, a smaller room slides its
## panels inside, and a kit that no longer fits is warned about.

const WARNING := "The kit doesn't fit in the room."


## The Rock 5-piece in a practice room (4.5 x 3.5 x 2.6 m) with the walls on.
func _rock() -> KitStore:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	s.set_setting("environment.room.enabled", true)
	return s


## An empty kit with the walls on.
func _walled(mode: String = "floor") -> KitStore:
	var s := KitStore.new()
	if mode == "stage":
		s.set_setting("environment.deck_set", "metric")
		s.set_setting("environment.mode", "stage")
	s.set_setting("environment.room.enabled", true)
	return s


func _assert_says(text: String, part: String) -> void:
	assert_true(text.contains(part), "'%s' does not say '%s'" % [text, part])


func _first(s: KitStore, type_id: String) -> String:
	for it in s.doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	return ""


func _placement(s: KitStore, id: String) -> Dictionary:
	return KitDoc.find_item(s.doc, id)["placement"]


func _blocked(s: KitStore, id: String) -> String:
	return RoomFit.blocked_by(s.doc, KitWorld.compute(s.doc), id)


func _outside(s: KitStore) -> PackedStringArray:
	return RoomFit.outside_ids(s.doc, KitWorld.compute(s.doc))


func _fit_warnings(s: KitStore) -> Array:
	return KitWarnings.compute(s.doc, KitWorld.compute(s.doc)).filter(func(w: Dictionary) -> bool: return w["message"] == WARNING)


func _right_wall(s: KitStore) -> float:
	return RoomGeometry.bounds(s.doc["environment"]).end.x


func test_drop_through_a_wall_is_refused() -> void:
	var s := _rock()
	assert_eq(_outside(s), PackedStringArray(), "the starter kit fits")
	var r := s.try_add([{"type": "floor_tom", "placement": KitDoc.floor_placement(_right_wall(s) + 0.1, 0.35)}])
	_assert_says(r["reason"], "would go through the right wall")


func test_moving_into_a_wall_stops() -> void:
	var s := _rock()
	var tom := _first(s, "floor_tom")
	var from := float(_placement(s, tom)["x"])
	var made := s.move_floor(PackedStringArray([tom]), 3.0, 0.0)
	assert_true(made.x < 3.0, "stops short")
	assert_near(float(_placement(s, tom)["x"]), from + made.x, 1e-6)
	_assert_says(s.blocked_by, "would go through the right wall")
	assert_eq(_blocked(s, tom), "")


func test_pieces_already_outside_can_still_move() -> void:
	var s := _walled()
	var tom := s.add_item("floor_tom", KitDoc.floor_placement(0.8, 0.35))
	s.set_setting("environment.room.width", 1.5)
	assert_eq(_blocked(s, tom), "the right wall")
	var made := s.move_floor(PackedStringArray([tom]), 0.01, 0.0)
	assert_eq(s.blocked_by, "")
	assert_near(made.x, 0.01)


func test_shrinking_the_room_warns() -> void:
	var s := _rock()
	assert_eq(_fit_warnings(s), [])
	var before: Array = s.doc["items"].duplicate(true)
	s.set_setting("environment.room.width", 1.5)
	var found := _fit_warnings(s)
	assert_eq(found.size(), 1)
	if found.size() == 1:
		assert_eq(found[0]["kind"], "room")
		assert_eq(found[0]["ids"], _outside(s))
		assert_has(found[0]["ids"], _first(s, "floor_tom"))
	assert_eq(s.doc["items"], before, "no placement changed")


func test_shrinking_slides_panels_inside_in_one_undo() -> void:
	var s := _walled()
	var panel := s.add_item("wall_panel", KitDoc.surface_placement("back", 2.8, 1.5), {"size": "120x120"})
	var trap := s.add_item("bass_trap", KitDoc.corner_placement("back_right"))
	assert_true(panel != "" and trap != "", "added")
	s.set_setting("environment.room.width", 2.0)
	assert_near(float(_placement(s, panel)["u"]), 1.4)
	assert_eq(_blocked(s, panel), "")
	var corner := RoomGeometry.corner_frame(s.doc["environment"], "back_right").origin
	assert_vec_near((KitWorld.compute(s.doc)["xforms"][trap] as Transform3D).origin, corner)
	s.set_setting("environment.room.height", 2.0)
	assert_near(float(KitDoc.find_item(s.doc, trap)["params"]["fit_height"]), 2.0)
	assert_eq(_outside(s), PackedStringArray())
	assert_true(s.undo())
	assert_near(float(KitDoc.find_item(s.doc, trap)["params"]["fit_height"]), 2.6)
	assert_true(s.undo())
	assert_eq(s.doc["environment"]["room"]["width"], 3.5)
	assert_eq(_placement(s, panel)["u"], 2.8)


func test_panel_cannot_go_into_the_stage() -> void:
	var s := _walled("stage")
	s.set_setting("environment.stage.height", 0.6)
	var panel := s.add_item("wall_panel", KitDoc.surface_placement("back", 6.0, 1.5), {"size": "60x60"})
	assert_true(panel != "", "added above the stage")
	_assert_says(s.set_placement(panel, KitDoc.surface_placement("back", 6.0, 0.8)), "would go through the stage.")
	assert_eq(_placement(s, panel)["v"], 1.5)
	assert_eq(s.set_placement(panel, KitDoc.surface_placement("back", 6.0, 1.0)), "")
	s.set_setting("environment.stage.height", 1.2)
	assert_near(float(_placement(s, panel)["v"]), 1.5)
	assert_eq(_blocked(s, panel), "")


func test_panel_cannot_go_into_the_riser() -> void:
	var s := _walled()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.height", 0.8)
	s.set_setting("environment.riser.z", 0.55)  # its back edge against the back wall
	var r := s.try_add([{"type": "wall_panel", "params": {"size": "60x60"}, "placement": KitDoc.surface_placement("back", 1.75, 0.5)}])
	_assert_says(r["reason"], "would go through the riser.")


func test_clamp_panel() -> void:
	var size := Vector2(1.2, 0.6)
	var env: Dictionary = _walled().doc["environment"]
	assert_eq(RoomRules.clamp_panel(env, "front", size, Vector2(1.0, 1.0)), Vector2(1.0, 1.0))
	assert_eq(RoomRules.clamp_panel(env, "front", size, Vector2(0.0, 0.0)), Vector2(0.6, 0.3))
	assert_eq(RoomRules.clamp_panel(env, "ceiling", size, Vector2(100, 100)), Vector2(2.9, 4.2))
	# A stage as wide as the hall (8 x 6, 0.6 high, its stairs off so the
	# hall can be): the side walls' panels stay above it where they are beside it.
	var s := _walled("stage")
	s.set_setting("environment.stage.stairs", false)
	s.set_setting("environment.stage.height", 0.6)
	s.set_setting("environment.room.width", 8.0)
	env = s.doc["environment"]
	assert_near(RoomRules.clamp_panel(env, "left", size, Vector2(3.0, 0.0)).y, 0.9)
	assert_near(RoomRules.clamp_panel(env, "left", size, Vector2(10.0, 0.0)).y, 0.3)
	assert_near(RoomRules.clamp_panel(env, "right", size, Vector2(17.0, 0.0)).y, 0.9)
	assert_near(RoomRules.clamp_panel(env, "right", size, Vector2(3.0, 0.0)).y, 0.3)
	assert_near(RoomRules.clamp_panel(env, "front", size, Vector2(3.0, 0.0)).y, 0.3)
	s.set_setting("environment.room.width", 12.0)
	assert_near(RoomRules.clamp_panel(s.doc["environment"], "left", size, Vector2(3.0, 0.0)).y, 0.3, 1e-4, "the stage stops short of the wall")


func test_duplicate_into_a_wall_is_refused() -> void:
	var s := _walled()
	var tom := s.add_item("floor_tom", KitDoc.floor_placement(0.0, 0.35))
	var edge := -INF
	for shape in ModelShapes.of(PartRegistry.get_type("floor_tom"), KitDoc.find_item(s.doc, tom)["params"]):
		for p in ModelShapes.extremes(Overlap.to_world(shape, KitWorld.compute(s.doc)["xforms"][tom])):
			edge = maxf(edge, p.x)
	s.move_floor(PackedStringArray([tom]), _right_wall(s) - 0.1 - edge, 0.0)
	assert_eq(s.blocked_by, "")
	var copies := s.duplicate_items(PackedStringArray([tom]))
	assert_eq(_outside(s), PackedStringArray(), "nothing through a wall")
	assert_eq(s.doc["items"].size(), 1 + copies.size())


func test_floor_pieces_own_feet_are_not_through_the_floor() -> void:
	var s := _walled()
	for type_id in ["fx_rack", "fx_post", "gong_drum"]:
		var r := s.try_add([{"type": type_id, "placement": KitDoc.floor_placement(0.0, -1.0)}])
		assert_eq(r["reason"], "", type_id)


func test_walls_off_never_blocks() -> void:
	var s := KitStore.new()
	var tom := s.add_item("floor_tom", KitDoc.floor_placement(50.0, 0.0))
	assert_true(tom != "", "accepted")
	assert_eq(_blocked(s, tom), "")
	assert_eq(RoomFit.warnings(s.doc, KitWorld.compute(s.doc)), [] as Array[Dictionary])


func test_a_files_panel_opens_inside_its_surface() -> void:
	var s := _walled()
	var id := s.add_item("wall_panel", KitDoc.surface_placement("back", 1.0, 1.5))
	s.doc["items"][0]["placement"]["u"] = 1000.0
	var r := KitFile.parse(KitFile.serialize(s.doc))
	var p: Dictionary = KitDoc.find_item(r["doc"], id)["placement"]
	assert_near(float(p["u"]), 3.2)
	assert_near(float(p["v"]), 1.5)


func test_try_add_puts_a_panel_inside_its_surface() -> void:
	var s := _walled()
	var id := s.add_item("wall_panel", KitDoc.surface_placement("back", 1000.0, 1.5))
	assert_true(id != "", "added")
	if id != "":
		assert_near(float(_placement(s, id)["u"]), 3.2)
