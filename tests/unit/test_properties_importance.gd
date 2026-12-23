extends TestCase
## The Edit panel's "How often you play it" row.


func _of_type(doc: Dictionary, type: String) -> String:
	for it in doc["items"]:
		if it["type"] == type:
			return it["id"]
	return ""


func _panel(s: KitStore) -> PropertiesPanel:
	var panel := PropertiesPanel.new()
	Engine.get_main_loop().root.add_child(panel)
	panel.bind(s)
	return panel


func _labels(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)


func test_edit_panel_has_the_row_for_playable_pieces_only() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var panel := _panel(s)
	var ride := _of_type(s.doc, "ride_cymbal")
	panel.show_selection(PackedStringArray([ride]))
	var choice := panel.importance_choice
	assert_true(choice != null)
	if choice == null:
		panel.free()
		return
	assert_eq(choice.item_count, 4)
	for i in 4:
		assert_eq(choice.get_item_text(i), Importance.LABELS[Importance.VALUES[i]])
	assert_eq(choice.get_item_text(choice.selected), "Often")
	var labels := _labels(panel)
	var at := labels.find("How often you play it")
	var sections := panel.find_children("*", "Label", true, false).filter(func(l): return (l as Label).theme_type_variation == &"SectionLabel")
	assert_true(at >= 0 and not sections.is_empty() and at < labels.find(sections[0].text), "before the first settings section")
	var stand := str(KitDoc.find_item(s.doc, ride)["placement"].get("parent", ""))
	assert_false(stand == "", "setup: the ride is on a stand")
	panel.show_selection(PackedStringArray([stand]))
	assert_eq(panel.importance_choice, null)
	assert_false(_labels(panel).has("How often you play it"))
	panel.free()


func test_choosing_sets_the_store_and_follows_it() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var panel := _panel(s)
	s.changed.connect(func(_why: String) -> void: panel.refresh())
	var ride := _of_type(s.doc, "ride_cymbal")
	s.set_locked(PackedStringArray([ride]), true)
	panel.show_selection(PackedStringArray([ride]))
	var choice := panel.importance_choice
	assert_true(choice != null)
	if choice == null:
		panel.free()
		return
	assert_false(choice.disabled, "a locked piece moves nothing")
	choice.get_popup().index_pressed.emit(Importance.VALUES.find("rarely"))
	assert_eq(Importance.of(s.doc, KitDoc.find_item(s.doc, ride)), "rarely")
	assert_eq(choice.selected, Importance.VALUES.find("rarely"))
	s.undo()
	assert_eq(choice.get_item_text(choice.selected), "Often", "undo shows in the row")
	panel.free()
