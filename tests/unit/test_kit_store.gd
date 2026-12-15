extends TestCase


func _rack_doc() -> Dictionary:
	return FixtureTypes.doc_with([
		{"id": "rack", "type": "fx_rack", "params": {"wings": true}, "placement": KitDoc.floor_placement(0, 0)},
		{"id": "c1", "type": "fx_clamp", "params": {}, "placement": KitDoc.mount_placement("rack", "wing_left", 0.5)},
		{"id": "c2", "type": "fx_clamp", "params": {}, "placement": KitDoc.mount_placement("rack", "wing_right", 0.5)},
	])


func _height(s: KitStore, id: String) -> float:
	return KitDoc.find_item(s.doc, id)["params"]["height"]


func test_add_update_undo_redo() -> void:
	var s := KitStore.new()
	var id := s.add_item("fx_post", KitDoc.floor_placement(0, 0))
	assert_eq(_height(s, id), 100.0)
	s.update_params(id, {"height": 120.0})
	assert_eq(_height(s, id), 120.0)
	assert_true(s.undo())
	assert_eq(_height(s, id), 100.0)
	assert_true(s.redo())
	assert_eq(_height(s, id), 120.0)
	assert_true(s.undo())
	assert_true(s.undo())
	assert_eq(s.doc["items"].size(), 0)
	assert_false(s.undo())


func test_params_are_sanitized_on_update() -> void:
	var s := KitStore.new()
	var id := s.add_item("fx_post", KitDoc.floor_placement(0, 0), {"height": 999.0})
	assert_eq(_height(s, id), 185.0)
	s.update_params(id, {"height": 20.0, "junk": 1})
	assert_eq(KitDoc.find_item(s.doc, id)["params"], {"height": 50.0})


func test_free_mode_allows_beyond_range() -> void:
	var s := KitStore.new()
	var id := s.add_item("fx_post", KitDoc.floor_placement(0, 0))
	s.set_setting("free_mode", true)
	s.update_params(id, {"height": 300.0})
	assert_eq(_height(s, id), 300.0)


func test_slider_drag_is_one_undo_step() -> void:
	var s := KitStore.new()
	var id := s.add_item("fx_post", KitDoc.floor_placement(0, 0))
	var signals := [0]
	s.changed.connect(func(_r): signals[0] += 1)
	s.begin_gesture()
	for h in range(100, 160, 5):
		s.update_params(id, {"height": float(h)})
	s.end_gesture()
	assert_true(signals[0] >= 11)
	s.undo()
	assert_eq(_height(s, id), 100.0)
	assert_true(s.can_undo())


func test_unchanged_update_adds_no_history() -> void:
	var s := KitStore.new()
	var id := s.add_item("fx_post", KitDoc.floor_placement(0, 0))
	s.update_params(id, {"height": 100.0})
	s.undo()
	assert_eq(s.doc["items"].size(), 0)


func test_add_items_with_parent_ref_is_one_step() -> void:
	var s := KitStore.new()
	var ids := s.add_items([
		{"ref": "a", "type": "fx_post", "placement": KitDoc.floor_placement(1, 1)},
		{"ref": "b", "type": "fx_disc", "placement": {"kind": "mount", "parent_ref": "a", "socket": "top", "along": 0.5, "spin": 0.0}},
	])
	assert_eq(ids.size(), 2)
	assert_eq(KitDoc.find_item(s.doc, ids[1])["placement"]["parent"], ids[0])
	s.undo()
	assert_eq(s.doc["items"].size(), 0)


func test_refused_batch_adds_nothing() -> void:
	var s := KitStore.new(FixtureTypes.chain_doc())
	var notes := []
	s.notice.connect(func(t): notes.append(t))
	var ids := s.add_items([{"ref": "x", "type": "fx_disc", "placement": KitDoc.mount_placement("arm", "top")}])
	assert_eq(ids.size(), 0)
	assert_eq(s.doc["items"].size(), 4)
	assert_eq(notes, ["That mount is already in use."])
	assert_false(s.can_undo())


func test_remove_cascades_and_undo_restores() -> void:
	var s := KitStore.new(FixtureTypes.chain_doc())
	s.remove(PackedStringArray(["post"]))
	assert_eq(s.doc["items"].size(), 0)
	s.undo()
	assert_eq(s.doc["items"].size(), 4)


func test_removing_a_stand_notes_what_went_with_it() -> void:  # Review Focus 1
	var s := KitStore.new(FixtureTypes.chain_doc())
	var notes := []
	s.notice.connect(func(t): notes.append(t))
	s.remove(PackedStringArray(["post"]))
	assert_eq(notes, ["3 pieces were removed because their mount went away."])
	s.undo()
	assert_eq(s.doc["items"].size(), 4, "one Undo brings everything back")
	notes.clear()
	var all := PackedStringArray()
	for it in s.doc["items"]:
		all.append(it["id"])
	s.remove(all)
	assert_eq(notes, [], "nothing to note when every piece was selected")


func test_vanished_socket_removes_children_with_notice() -> void:
	var s := KitStore.new(_rack_doc())
	var notes := []
	s.notice.connect(func(t): notes.append(t))
	s.update_params("rack", {"wings": false})
	assert_eq(notes, ["2 pieces were removed because their mount went away."])
	assert_eq(s.doc["items"].size(), 1)
	s.undo()
	assert_eq(s.doc["items"].size(), 3)


func test_one_vanished_piece_uses_singular_notice() -> void:
	var d := _rack_doc()
	d["items"].pop_back()
	var s := KitStore.new(d)
	var notes := []
	s.notice.connect(func(t): notes.append(t))
	s.update_params("rack", {"wings": false})
	assert_eq(notes, ["1 piece was removed because its mount went away."])


func test_refused_mount_keeps_doc() -> void:
	var s := KitStore.new(FixtureTypes.chain_doc())
	assert_true(s.set_placement("post", KitDoc.mount_placement("clamp", "out")) != "")
	assert_eq(KitDoc.find_item(s.doc, "post")["placement"]["kind"], "floor")
	assert_false(s.can_undo())


func test_remount_and_unmount() -> void:
	var s := KitStore.new(FixtureTypes.chain_doc())
	assert_eq(s.set_placement("disc", KitDoc.mount_placement("post", "top")), "")
	assert_eq(KitDoc.find_item(s.doc, "disc")["placement"]["parent"], "post")
	assert_eq(s.set_placement("clamp", KitDoc.mount_placement("post", "tube", 0.9, 45)), "")
	assert_eq(KitDoc.find_item(s.doc, "clamp")["placement"]["along"], 0.9)


func test_settings_are_clamped_and_undoable() -> void:
	var s := KitStore.new()
	s.set_setting("environment.stage.height", 5.0)
	assert_eq(s.doc["environment"]["stage"]["height"], 1.5)
	s.set_setting("drummer.height_cm", 120.0)
	assert_eq(s.doc["drummer"]["height_cm"], 150.0)
	s.set_setting("units", "cm")
	assert_eq(s.doc["units"], "cm")
	s.undo()
	assert_eq(s.doc["units"], "in")
	s.set_setting("environment.mode", "stage")
	assert_eq(s.doc["environment"]["mode"], "stage")
	s.set_setting("name", "Gig kit")
	assert_eq(s.doc["name"], "Gig kit")


func test_move_and_rotate_group_about_center() -> void:
	var s := KitStore.new()
	var a := s.add_item("fx_post", KitDoc.floor_placement(1, 0))
	s.rotate_floor(PackedStringArray([a]), 90, Vector2.ZERO)
	var p: Dictionary = KitDoc.find_item(s.doc, a)["placement"]
	assert_near(p["x"], 0.0)
	assert_near(p["z"], -1.0)
	assert_near(p["rot_y"], 90.0)
	s.move_floor(PackedStringArray([a]), 0.5, 0.25)
	p = KitDoc.find_item(s.doc, a)["placement"]
	assert_near(p["x"], 0.5)
	assert_near(p["z"], -0.75)


func test_locked_items_do_not_move() -> void:
	var s := KitStore.new()
	var a := s.add_item("fx_post", KitDoc.floor_placement(1, 0))
	s.set_locked(PackedStringArray([a]), true)
	s.move_floor(PackedStringArray([a]), 0.5, 0.0)
	assert_near(KitDoc.find_item(s.doc, a)["placement"]["x"], 1.0)


func test_duplicate_copies_subtree() -> void:
	var s := KitStore.new(FixtureTypes.chain_doc())
	var ids := s.duplicate_items(PackedStringArray(["post"]))
	assert_eq(ids.size(), 1)
	assert_eq(s.doc["items"].size(), 8)
	var copy := KitDoc.find_item(s.doc, ids[0])
	assert_near(copy["placement"]["x"], 0.25)
	assert_eq(KitDoc.descendants_of(s.doc, ids[0]).size(), 3)


func test_duplicate_mounted_piece_on_a_full_socket_gets_its_holder() -> void:
	var s := KitStore.new(FixtureTypes.chain_doc())
	var ids := s.duplicate_items(PackedStringArray(["disc"]))
	assert_eq(ids.size(), 1)
	var copy := KitDoc.find_item(s.doc, ids[0])
	var holder := KitDoc.find_item(s.doc, copy["placement"]["parent"])
	assert_eq(holder["type"], "fx_post")


func test_mirror_kit_is_undoable() -> void:
	var s := KitStore.new()
	var a := s.add_item("fx_post", KitDoc.floor_placement(1, 0, 30))
	s.mirror_kit()
	assert_near(KitDoc.find_item(s.doc, a)["placement"]["x"], -1.0)
	s.undo()
	assert_near(KitDoc.find_item(s.doc, a)["placement"]["x"], 1.0)


func test_load_doc_clears_history() -> void:
	var s := KitStore.new()
	s.add_item("fx_post", KitDoc.floor_placement(0, 0))
	s.load_doc(FixtureTypes.chain_doc())
	assert_false(s.can_undo())
	assert_eq(s.doc["items"].size(), 4)


func test_replace_doc_is_one_undo_step() -> void:
	var s := KitStore.new()
	var id := s.add_item("fx_post", KitDoc.floor_placement(0, 0))
	var reasons := []
	s.changed.connect(func(r): reasons.append(r))
	var other := KitDoc.new_doc("Other")
	s.replace_doc(other)
	assert_eq(s.doc["name"], "Other")
	assert_eq(s.doc["items"].size(), 0)
	assert_eq(reasons, ["load"])
	other["name"] = "changed after"
	assert_eq(s.doc["name"], "Other", "the store keeps its own copy")
	assert_true(s.undo())
	assert_eq(KitDoc.find_item(s.doc, id)["type"], "fx_post")
