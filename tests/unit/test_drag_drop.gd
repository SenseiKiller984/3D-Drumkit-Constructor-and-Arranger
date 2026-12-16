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
