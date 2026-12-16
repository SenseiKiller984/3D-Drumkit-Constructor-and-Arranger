extends TestCase
## The store keeps pieces from being put through each other: edits that
## would make a new overlap stop short or are refused with a notice.


func _store(items: Array) -> KitStore:
	var d := KitDoc.new_doc("Guard")
	d["items"] = items
	return KitStore.new(d)


func _item(id: String, type_id: String, params: Dictionary, placement: Dictionary) -> Dictionary:
	return {"id": id, "type": type_id, "params": ParamDef.sanitize(PartRegistry.get_type(type_id).params, params, false), "placement": placement, "locked": false}


func _tom(id: String, x: float, z: float, diameter: float = 16.0) -> Dictionary:
	return _item(id, "floor_tom", {"diameter": diameter}, KitDoc.floor_placement(x, z))


func _overlaps(s: KitStore) -> Array:
	return Overlap.check(s.doc, KitWorld.compute(s.doc)).map(func(w: Dictionary) -> String: return w["message"])


func _notes(s: KitStore) -> Array:
	var notes := []
	s.notice.connect(func(t: String) -> void: notes.append(t))
	return notes


func _x(s: KitStore, id: String) -> float:
	return KitDoc.find_item(s.doc, id)["placement"]["x"]


func test_a_drag_stops_where_the_pieces_meet() -> void:
	var s := _store([_tom("a", 0, 0), _tom("b", 1.2, 0)])
	assert_eq(_overlaps(s), [], "setup: apart")
	var got := s.move_floor(PackedStringArray(["a"]), 1.0, 0.0)
	assert_true(got.x > 0.3 and got.x < 1.0, "stopped short: moved %.3f m" % got.x)
	assert_near(_x(s, "a"), got.x)
	assert_eq(_overlaps(s), [])
	var after := s.move_floor(PackedStringArray(["a"]), 0.02, 0.0)
	assert_true(after.x < 0.02, "no further into the other tom")


func test_a_drag_jumps_to_free_floor_beyond() -> void:
	var s := _store([_tom("a", 0, 0), _tom("b", 1.2, 0)])
	var got := s.move_floor(PackedStringArray(["a"]), 2.4, 0.0)
	assert_near(got.x, 2.4)
	assert_near(_x(s, "a"), 2.4)
	assert_eq(_overlaps(s), [])


func test_a_turn_stops_where_the_pieces_meet() -> void:
	var s := _store([_tom("a", 0, 0), _tom("b", 1.2, 0)])
	var got := s.rotate_floor(PackedStringArray(["a"]), 180.0, Vector2(0.6, 0.0))
	assert_true(got > 30.0 and got < 180.0, "turned %.1f degrees" % got)
	assert_eq(_overlaps(s), [])


func test_a_blocked_move_adds_no_undo_step() -> void:
	var s := _store([_tom("a", 0, 0), _tom("b", 0.55, 0)])
	assert_eq(_overlaps(s), [], "setup: apart")
	var got := s.move_floor(PackedStringArray(["a"]), 0.3, 0.0)
	assert_true(got.length() < 0.2)
	if got == Vector2.ZERO:
		assert_false(s.can_undo())


func test_a_size_change_stops_where_the_pieces_meet() -> void:
	var s := _store([_tom("a", 0, 0, 14.0), _tom("b", 0.45, 0)])
	assert_eq(_overlaps(s), [], "setup: apart")
	var notes := _notes(s)
	s.update_params("a", {"diameter": 20.0})
	var d: float = KitDoc.find_item(s.doc, "a")["params"]["diameter"]
	assert_true(d > 14.0 and d < 20.0, "grew to %.2f in" % d)
	assert_eq(_overlaps(s), [])
	assert_eq(notes.size(), 1)
	assert_true(notes[0].contains("would go through"), str(notes))


func test_a_choice_that_would_overlap_is_refused() -> void:
	var s := _store([_item("stand", "straight_cymbal_stand", {"height": 70.0, "tilt": 0.0}, KitDoc.floor_placement(0.3, 0.3)),
		_item("tom", "floor_tom", {"batter_height": 75.0}, KitDoc.floor_placement(0, 0)),
		_item("cym", "cymbal", {"kind": "splash", "size": 8.0}, KitDoc.mount_placement("stand", "top"))])
	assert_eq(_overlaps(s), [], "setup: a splash clears the tom")
	var notes := _notes(s)
	s.update_params("cym", {"kind": "ride", "size": 22.0})
	assert_eq(KitDoc.find_item(s.doc, "cym")["params"]["kind"], "splash")
	assert_true(notes.size() == 1 and notes[0].contains("would go through"), str(notes))


func test_a_size_that_stays_clear_is_kept() -> void:
	var s := _store([_tom("a", 0, 0, 14.0), _tom("b", 1.5, 0)])
	s.update_params("a", {"diameter": 18.0})
	assert_eq(KitDoc.find_item(s.doc, "a")["params"]["diameter"], 18.0)


func test_adding_a_piece_into_another_is_refused() -> void:
	var s := _store([_tom("a", 0, 0)])
	var notes := _notes(s)
	var ids := s.add_items([{"ref": "r0", "type": "floor_tom", "placement": KitDoc.floor_placement(0.1, 0)}])
	assert_eq(ids.size(), 0)
	assert_eq(s.doc["items"].size(), 1)
	assert_true(notes.size() == 1 and notes[0].contains("would go through"), str(notes))


func test_adding_with_room_finding_moves_the_new_piece_aside() -> void:
	var s := _store([_tom("a", 0, 0)])
	var ids := s.add_items([{"ref": "r0", "type": "floor_tom", "placement": KitDoc.floor_placement(0.1, 0)}], {}, true)
	assert_eq(ids.size(), 1)
	assert_eq(_overlaps(s), [])


func test_mounting_into_a_piece_is_refused() -> void:
	var s := _store([_item("tom", "floor_tom", {"batter_height": 75.0}, KitDoc.floor_placement(0, 0)), _item("stand", "straight_cymbal_stand", {"height": 70.0, "tilt": 0.0}, KitDoc.floor_placement(0.3, 0.3))])
	assert_eq(_overlaps(s), [], "setup: apart")
	var notes := _notes(s)
	var ids := s.add_items([{"ref": "r0", "type": "cymbal", "params": {"kind": "ride", "size": 22.0}, "placement": KitDoc.mount_placement("stand", "top")}])
	assert_eq(ids.size(), 0, "a 22 in ride at tom height runs into the tom")
	assert_true(notes.size() == 1 and notes[0].contains("would go through"), str(notes))


func test_moving_onto_a_mount_inside_a_piece_is_refused() -> void:
	var s := _store([_item("tom", "floor_tom", {"batter_height": 75.0}, KitDoc.floor_placement(0, 0)),
		_item("low", "straight_cymbal_stand", {"height": 70.0, "tilt": 0.0}, KitDoc.floor_placement(0.3, 0.3)),
		_item("high", "straight_cymbal_stand", {"height": 150.0, "tilt": 0.0}, KitDoc.floor_placement(-1.0, 0.0)),
		_item("ride", "cymbal", {"kind": "ride", "size": 22.0}, KitDoc.mount_placement("high", "top"))])
	assert_eq(_overlaps(s), [], "setup: apart")
	var reason := s.set_placement("ride", KitDoc.mount_placement("low", "top"))
	assert_true(reason.contains("would go through"), reason)
	assert_eq(KitDoc.find_item(s.doc, "ride")["placement"]["parent"], "high")


func test_a_duplicate_finds_its_own_room() -> void:
	var s := _store([_tom("a", 0, 0)])
	var ids := s.duplicate_items(PackedStringArray(["a"]))
	assert_eq(ids.size(), 1)
	assert_eq(_overlaps(s), [])


func test_mirroring_into_an_overlap_is_refused() -> void:
	# Tripod legs are not symmetric: find a spot where a tom clears a throne's
	# legs as built but not mirrored.
	var found := -1.0
	for i in 60:
		var x := 0.3 + i * 0.005
		var d := KitDoc.new_doc("Probe")
		d["items"] = [_item("throne", "throne", {}, KitDoc.floor_placement(0, 0)), _tom("tom", x, 0)]
		var m := KitMirror.mirrored(d)
		if Overlap.check(d, KitWorld.compute(d)).is_empty() and not Overlap.check(m, KitWorld.compute(m)).is_empty():
			found = x
			break
	assert_true(found > 0.0, "setup: a spot that only overlaps mirrored")
	if found < 0.0:
		return
	var s := _store([_item("throne", "throne", {}, KitDoc.floor_placement(0, 0)), _tom("tom", found, 0)])
	var notes := _notes(s)
	s.mirror_kit()
	assert_near(_x(s, "tom"), found, 1e-6, "not mirrored")
	assert_true(notes.size() == 1 and notes[0].contains("would go through"), str(notes))
	assert_false(s.can_undo())


func test_pieces_already_through_each_other_can_still_be_edited() -> void:
	var s := _store([_tom("a", 0, 0), _tom("b", 0.2, 0), _tom("c", 2.0, 0)])
	assert_eq(_overlaps(s).size(), 1, "setup: a file that came in overlapping")
	var got := s.move_floor(PackedStringArray(["c"]), 0.1, 0.0)
	assert_near(got.x, 0.1)
	got = s.move_floor(PackedStringArray(["a"]), -0.02, 0.0)
	assert_near(got.x, -0.02, 1e-6, "still through b, but no new overlap")


func test_loading_and_undo_are_never_blocked() -> void:
	var s := KitStore.new()
	var d := KitDoc.new_doc("Overlapping")
	d["items"] = [_tom("a", 0, 0), _tom("b", 0.1, 0)]
	s.load_doc(d)
	assert_eq(s.doc["items"].size(), 2)
	s.move_floor(PackedStringArray(["a"]), -2.0, 0.0)
	assert_true(s.undo())
	assert_near(_x(s, "a"), 0.0)


func test_dragging_past_a_piece_waits_then_jumps_clear() -> void:
	var s := _store([_tom("a", 0, 0), _tom("b", 1.2, 0)])
	var want := Vector2.ZERO
	var got := Vector2.ZERO
	var waited := false
	for i in 50:
		want += Vector2(0.05, 0.0)
		got = Interaction.drag_step(s, PackedStringArray(["a"]), want, got)
		assert_eq(_overlaps(s), [], "step %d" % i)
		if want.x - got.x > 0.1:
			waited = true
	assert_true(waited, "the tom waited at the other tom")
	assert_near(_x(s, "a"), 2.5, 1e-4, "and ended under the cursor")
