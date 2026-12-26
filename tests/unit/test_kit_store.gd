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
	assert_eq(s.doc["environment"]["stage"]["height"], 2.0)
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


## A boom stand at (x, 0) holding an instrument mic, as try_add specs.
func _mic_specs(x: float) -> Array:
	return [
		{"ref": "s", "type": "boom_mic_stand", "placement": KitDoc.floor_placement(x, 0)},
		{"type": "instrument_mic", "placement": {"kind": "mount", "parent_ref": "s", "socket": "clip"}},
	]


func test_try_add_on_a_base_and_commit_is_one_undo_step() -> void:
	var s := KitStore.new()
	s.add_item("fx_post", KitDoc.floor_placement(0, 4))
	var before := s.doc.duplicate(true)
	var reasons := []
	s.changed.connect(func(r): reasons.append(r))
	var r1 := s.try_add(_mic_specs(0.0))
	var first: Dictionary = r1["work"].duplicate(true)
	var r2 := s.try_add(_mic_specs(2.0), {}, false, r1["work"])
	assert_eq([r1["reason"], r2["reason"]], ["", ""])
	assert_eq(r1["work"], first, "the base is left alone")
	assert_eq(s.doc, before, "nothing lands before commit")
	s.commit(r2["work"])
	assert_eq(reasons, ["items"])
	for id in Array(r1["ids"]) + Array(r2["ids"]):
		assert_false(KitDoc.find_item(s.doc, id).is_empty())
	assert_eq(s.doc["items"].size(), 5)
	assert_true(s.undo())
	assert_eq(s.doc, before)


func test_try_add_checks_and_plugs_against_the_base() -> void:
	var s := KitStore.new()
	var r1 := s.try_add([{"type": "stage_box", "placement": KitDoc.floor_placement(3, 0)}])
	var r2 := s.try_add(_mic_specs(0.0), {}, false, r1["work"])
	assert_eq(r2["reason"], "")
	assert_eq(KitDoc.find_item(r2["work"], r2["ids"][1])["params"]["plug"], r1["ids"][0])
	# A stand where the base already has one.
	var clash := s.try_add(_mic_specs(0.0), {}, false, r2["work"])
	assert_true(clash["reason"].contains("would go through"), clash["reason"])


func test_with_changes_on_a_try_add_base_then_commit_is_one_undo_step() -> void:
	var s := KitStore.new()
	var before := s.doc.duplicate(true)
	var r := s.try_add(_mic_specs(0.0))
	var mic: String = r["ids"][1]
	var work := KitStore.with_changes(r["work"], [{"id": mic, "params": {"tilt": 30.0}}])
	s.commit(work)
	assert_eq(KitDoc.find_item(s.doc, mic)["params"]["tilt"], 30.0)
	assert_true(s.undo())
	assert_eq(s.doc, before)
	assert_false(s.can_undo())


func test_commit_of_the_kit_as_it_is_does_nothing() -> void:
	var s := KitStore.new()
	var reasons := []
	s.changed.connect(func(r): reasons.append(r))
	s.commit(s.doc.duplicate(true))
	assert_false(s.can_undo())
	assert_eq(reasons, [])


## A drag step's world, which the store works out from the last step's for
## the pieces it moves alone, is the kit's whole world: the stage box, a mic
## stand with its mic, two pieces at once, onto the riser and off it, and a
## stand pressed against a drum (a step cut short), on a stage.
func test_a_drag_steps_world_is_the_whole_world() -> void:
	var s := KitStore.new(StarterKits.build("Metal double-kick"))
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.riser.enabled", true)
	MicUp.run(s, KitWorld.compute(s.doc), MicUp.EVERY, false)
	var seen := {"steps": 0, "bad": []}
	var check := func(_reason: String) -> void:
		var got := s.world()
		var whole := KitWorld.compute(s.doc)
		seen["steps"] += 1
		var a := Array(got["orphans"])
		var b := Array(whole["orphans"])
		a.sort()
		b.sort()
		if got["xforms"] != whole["xforms"] or a != b:
			(seen["bad"] as Array).append(seen["steps"])
	s.changed.connect(check)
	var first := func(type_id: String) -> String:
		return s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type_id)[0]["id"]
	var box: String = first.call("stage_box")
	var stand: String = first.call("boom_mic_stand")
	var floor_tom: String = first.call("floor_tom")
	var drags := [
		[PackedStringArray([box]), Vector2(0.0, 0.05)],
		[PackedStringArray([stand]), Vector2(0.05, 0.0)],
		[PackedStringArray([box, stand]), Vector2(-0.05, 0.05)],
		[PackedStringArray([box]), Vector2(0.0, 3.0)],
		[PackedStringArray([box]), Vector2(0.0, -6.0)],
		[PackedStringArray([floor_tom]), Vector2(-1.0, 0.0)],
	]
	for d: Array in drags:
		s.begin_gesture()
		var got := Vector2.ZERO
		for i in range(1, 11):
			got = Interaction.drag_step(s, d[0], d[1] * i / 10.0, got)
		s.end_gesture()
	s.changed.disconnect(check)
	assert_true(int(seen["steps"]) > 30, "setup: %d steps" % seen["steps"])
	assert_eq(seen["bad"], [], "steps whose world isn't the whole world")
