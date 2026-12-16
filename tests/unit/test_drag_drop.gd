extends TestCase
## Dragging a catalog part: the trial add, the drop plan and the preview.


func _first(doc: Dictionary, type_id: String) -> String:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	return ""


func _floor_spec(type_id: String, x: float, z: float) -> Dictionary:
	return {"ref": "r0", "type": type_id, "params": {}, "placement": KitDoc.floor_placement(x, z)}


func test_try_add_leaves_the_kit_alone() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var before := JSON.stringify(s.doc)
	var events := []
	s.changed.connect(func(r: String) -> void: events.append(r))
	s.notice.connect(func(t: String) -> void: events.append(t))
	var r := s.try_add([_floor_spec("floor_tom", 2.0, 1.0)])
	assert_eq(r["reason"], "")
	assert_eq(r["ids"].size(), 1)
	assert_eq(KitDoc.find_item(r["work"], r["ids"][0])["type"], "floor_tom")
	assert_eq(JSON.stringify(s.doc), before, "kit unchanged")
	assert_false(s.can_undo(), "no undo step")
	assert_eq(events, [], "no signals")


func test_try_add_reports_an_overlap() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var tom := KitDoc.find_item(s.doc, _first(s.doc, "floor_tom"))
	var r := s.try_add([_floor_spec("floor_tom", tom["placement"]["x"], tom["placement"]["z"])])
	assert_true(String(r["reason"]).contains("would go through"), r["reason"])


func _types(doc: Dictionary, ids: PackedStringArray) -> Array:
	var out := []
	for id in ids:
		out.append(KitDoc.find_item(doc, id)["type"])
	return out


func test_a_floor_part_drops_where_the_pointer_is() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "floor_tom", "", Vector2(2.0, 1.0))
	assert_eq([r["error"], r["reason"], r["target"]], ["", "", ""])
	var xf: Transform3D = KitWorld.compute(r["work"])["xforms"][r["ids"][0]]
	assert_near(xf.origin.x, 2.0)
	assert_near(xf.origin.z, 1.0)


func test_a_cymbal_over_open_floor_brings_its_stand() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "cymbal", "", Vector2(2.0, 1.0))
	assert_eq(_types(r["work"], r["ids"]), ["boom_cymbal_stand", "cymbal"])
	var stand: Transform3D = KitWorld.compute(r["work"])["xforms"][r["ids"][0]]
	assert_near(stand.origin.x, 2.0)
	assert_near(stand.origin.z, 1.0)


func test_over_a_free_stand_the_part_mounts_on_it() -> void:
	var b := KitBuilder.new()
	var stand := b.on_floor("boom_cymbal_stand", 0, 0)
	var s := KitStore.new(b.doc("Drop"))
	var r := DropPlan.compute(s, "cymbal", stand, Vector2(1.5, 1.5))
	assert_eq(r["target"], stand)
	assert_eq(_types(r["work"], r["ids"]), ["cymbal"])
	assert_eq(KitDoc.find_item(r["work"], r["ids"][0])["placement"]["parent"], stand)


func test_a_drop_into_another_piece_is_red() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var tom := KitDoc.find_item(s.doc, _first(s.doc, "floor_tom"))
	var r := DropPlan.compute(s, "floor_tom", "", Vector2(tom["placement"]["x"], tom["placement"]["z"]))
	assert_eq(r["error"], "")
	assert_true(String(r["reason"]).contains("would go through"), r["reason"])


func test_an_arm_over_open_floor_has_nothing_to_go_on() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "tom_arm", "", Vector2(2.0, 1.0))
	assert_eq(r["error"], "Drop the tom arm onto a stand or mount.")
	assert_eq(r["ids"].size(), 0)


func test_the_drop_lands_where_the_preview_showed() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "cymbal", "", Vector2(2.0, 1.0))
	var want: Dictionary = KitWorld.compute(r["work"])["xforms"]
	var ids := s.add_items(r["specs"], r["updates"], false)
	var got: Dictionary = KitWorld.compute(s.doc)["xforms"]
	assert_eq(ids.size(), r["ids"].size())
	for i in ids.size():
		assert_true((got[ids[i]] as Transform3D).is_equal_approx(want[r["ids"][i]]), _types(s.doc, ids)[i])
