extends TestCase

var _made: Array[Node] = []


func _doc(walls: bool = true, stage: bool = false, empty: bool = false) -> Dictionary:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	if stage:
		store.set_setting("environment.mode", "stage")
	if walls:
		store.set_setting("environment.room.enabled", true)
	if empty:
		store.doc["items"] = []
	return store.doc


func _panel(doc: Dictionary) -> RoomPanel:
	var p := RoomPanel.new()
	_keep(p)
	p.build(KitStore.new(doc))
	return p


func _keep(n: Node) -> void:
	Engine.get_main_loop().root.add_child(n)
	_made.append(n)


func _free() -> void:
	for n in _made:
		n.queue_free()
	_made.clear()


func _results(p: RoomPanel) -> Dictionary:
	var r := RoomAnalysis.compute(p.store.doc, KitWorld.compute(p.store.doc))
	p.show_results(r)
	return r


func _labels(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)


func _button(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).text == text:
			return b
	return null


func _sections(p: RoomPanel) -> Array:
	var out := []
	for l in p.find_children("*", "Label", true, false):
		if (l as Label).theme_type_variation == &"SectionLabel":
			out.append((l as Label).text)
	return out


func test_walls_off_says_how_to_turn_them_on() -> void:
	var p := _panel(_doc(false))
	assert_eq(_labels(p), ["Turn on Walls to work out the room's acoustics"])
	var on := _button(p, "Turn on walls")
	assert_true(on != null, "a button turns them on")
	if on != null:
		on.pressed.emit()
		assert_true(p.store.doc["environment"]["room"]["enabled"])
	_free()


func test_rows_come_in_the_spec_order() -> void:
	var p := _panel(_doc())
	_results(p)
	assert_eq(_sections(p), ["Room", "Materials", "How hard you play", "Results", "Tips"])
	assert_eq(_labels(p)[-1], RoomAnalysis.ESTIMATES)
	_free()


func test_practice_only_and_stage_only_rows() -> void:
	var practice := _labels(_panel(_doc()))
	assert_has(practice, "From back wall")
	assert_has(practice, "From left wall")
	assert_false(practice.has("Audience"), "no audience in a practice room")
	var stage := _labels(_panel(_doc(true, true)))
	assert_has(stage, "Audience")
	assert_false(stage.has("From back wall") or stage.has("From left wall"), "a hall stands round the stage")
	_free()


func _values(f: ParamField) -> Array:
	var out := []
	for d in f.option.item_count:
		out.append(f.option.get_item_text(d))
	return out


func _names(kind: String) -> Array:
	return AcousticMaterials.options(kind).map(func(o): return o[1])


func test_materials_offer_the_right_lists() -> void:
	var p := _panel(_doc())
	assert_eq(_values(p.fields["environment.room.materials.floor"]), _names("floor"))
	var ceiling := _values(p.fields["environment.room.materials.ceiling"])
	assert_eq(ceiling, _names("ceiling"))
	assert_has(ceiling, "Suspended acoustic tiles")
	for wall in RoomGeometry.WALLS:
		var values := _values(p.fields["environment.room.materials." + wall])
		assert_eq(values, _names("wall"))
		assert_false(values.has("Suspended acoustic tiles"), "%s wall" % wall)
	p.fields["environment.room.materials.front"].set_display_value("brick")
	assert_eq(p.store.doc["environment"]["room"]["materials"]["front"], "brick")
	_free()


func test_results_rows() -> void:
	var p := _panel(_doc())
	var r := _results(p)
	var labels := _labels(p)
	for name_ in ["Low", "Middle", "High"]:
		assert_has(labels, name_)
	assert_has(labels, "%.1f s" % r["ringing"]["mid"])
	assert_has(labels, "Suits drums: 0.3–0.5 s")
	assert_eq(labels.has("Too long"), r["too_long"])
	assert_eq(labels.has("Boomy"), r["boomy"])
	var booms: Array = r["booms"]
	assert_has(labels, "%d Hz · %s" % [booms[0]["freq"], booms[0]["axis"]])
	var rows := labels.filter(func(t): return t.contains(" Hz · ")).size()
	assert_eq(rows, mini(booms.size(), 8))
	assert_has(labels, "%s · %d dB" % [r["levels"][0]["name"], r["levels"][0]["db"]])
	assert_has(labels, r["verdict"]["title"])
	_free()
	var hall := _panel(_doc(true, true))
	var h := _results(hall)
	assert_has(_labels(hall), "Suits drums: up to %.1f s" % h["target"].y)
	_free()


func test_no_kit_rows_say_add_pieces() -> void:
	var p := _panel(_doc(true, false, true))
	_results(p)
	var labels := _labels(p)
	for name_ in ["Low", "Middle", "High"]:
		assert_has(labels, name_)
	assert_eq(labels.count(RoomAnalysis.NO_KIT), 3, "loudness, verdict and tips")
	assert_false(labels.any(func(t): return t.ends_with(" dB")), "no loudness row")
	_free()


func test_tip_show_and_add_emit() -> void:
	var p := _panel(_doc())
	var r := _results(p)
	assert_false(r["tips"].is_empty(), "a plasterboard room has tips")
	var shown := []
	var added := []
	p.show_spot_requested.connect(func(i: int) -> void: shown.append(i))
	p.add_requested.connect(func(s: Dictionary) -> void: added.append(s))
	var row := p.tip_row(0)
	assert_eq((row["label"] as Label).text, r["tips"][0]["text"])
	(row["show"] as Button).pressed.emit()
	(row["add"] as Button).pressed.emit()
	assert_eq(shown, [0])
	assert_eq(added, [r["tips"][0]["add"]])
	_free()


func test_a_tip_with_nothing_to_show_or_add_has_no_buttons() -> void:
	var p := _panel(_doc())
	var r := _results(p)
	r["tips"] = [{"kind": "damped", "text": RoomAnalysis.DAMPED, "spot": {}, "add": {}}]
	p.show_results(r)
	var row := p.tip_row(0)
	assert_false((row["show"] as Button).visible)
	assert_false((row["add"] as Button).visible)
	_free()


func test_outlines_follow_the_tips_that_have_spots() -> void:
	var a := {"surface": "left", "u": 1.0, "v": 1.2, "size": "60x60", "turned": false, "cut": 0.1}
	var b := {"corner": "back_left"}
	var out := RoomPanel.outline_spots([{"spot": a}, {"spot": {}}, {"spot": b}])
	assert_eq(out["spots"], [a, b])
	assert_eq(out["outline_of"], {0: 0, 2: 1})


func test_the_view_of_a_spot() -> void:
	var env: Dictionary = _doc()["environment"]
	var v := RoomPanel.spot_view(env, {"surface": "left", "u": 1.0, "v": 1.2})
	assert_vec_near(v["point"], RoomGeometry.surface_point(env, "left", 1.0, 1.2))
	assert_vec_near(v["normal"], Vector3.RIGHT)
	assert_near(v["distance"], 2.5, 1e-4, "0.8 x 3.5 m wide is further than 2.5 m")
	var up := RoomPanel.spot_view(env, {"surface": "ceiling", "u": 1.0, "v": 1.0})
	assert_near(up["distance"], 0.8 * 2.6, 1e-4, "a low ceiling keeps the camera closer")
	var c := RoomPanel.spot_view(env, {"corner": "back_left"})
	var f := RoomGeometry.corner_frame(env, "back_left")
	assert_vec_near(c["point"], f.origin + Vector3.UP * 1.3)
	assert_vec_near(c["normal"], Vector3(1, 0, -1).normalized())


func test_typing_keeps_focus() -> void:
	var p := _panel(_doc())
	var length: ParamField = p.fields["environment.room.length"]
	length.box.grab_focus()
	length.set_display_value(length.to_display(6.0))
	p.refresh()
	assert_near(p.store.doc["environment"]["room"]["length"], 6.0, 1e-4)
	assert_true(p.fields["environment.room.length"] == length and length.is_inside_tree(), "the same field stays")
	assert_true(length.box.has_focus())
	_free()


## The size sliders run exponentially, so normal rooms get most of their
## travel; the kit's spot sliders stop at the room's length and width.
func test_room_sliders_fit_the_room() -> void:
	for units in ["in", "cm"]:
		var doc := _doc()
		doc["units"] = units
		var p := _panel(doc)
		for key in ["length", "width", "height"]:
			var f: ParamField = p.fields["environment.room." + key]
			assert_true(f.slider.exp_edit, key + " slider is exponential")
			assert_near(f.slider.min_value, f.to_display(KitStore._SETTINGS["environment.room." + key]["min"]), 1e-6, key)
			assert_near(f.slider.max_value, f.to_display(KitStore._SETTINGS["environment.room." + key]["max"]), 1e-6, key)
		var back: ParamField = p.fields["environment.room.from_back"]
		var left: ParamField = p.fields["environment.room.from_left"]
		assert_false(back.slider.exp_edit)
		assert_near(back.slider.max_value, back.to_display(4.5), 1e-6, "from the back wall: up to the room's length")
		assert_near(left.slider.max_value, left.to_display(3.5), 1e-6, "from the left wall: up to its width")
		p.store.set_setting("environment.room.length", 3.0)
		p.store.set_setting("environment.room.width", 2.5)
		p.refresh()
		assert_near(back.slider.max_value, back.to_display(3.0), 1e-6, "follows the length")
		assert_near(left.slider.max_value, left.to_display(2.5), 1e-6, "follows the width")
		assert_near(p.store.doc["environment"]["room"]["from_left"], 1.75, 1e-9, "the kit's spot is where it was")
		# Typed in, a value past the wall is still held at it.
		back.set_display_value(back.to_display(50.0))
		assert_near(p.store.doc["environment"]["room"]["from_back"], 3.0, 1e-9)
	_free()


func test_a_change_of_units_rebuilds() -> void:
	var p := _panel(_doc())
	var length: ParamField = p.fields["environment.room.length"]
	p.store.set_setting("units", "cm")
	p.refresh()
	assert_true(p.fields["environment.room.length"] != length)
	assert_eq((p.fields["environment.room.length"] as ParamField).unit_text(), "m")
	_free()


func test_right_panel_edit_room_row() -> void:
	var right := RightPanel.new()
	_keep(right)
	var edit := PropertiesPanel.new()
	var room := RoomPanel.new()
	right.setup({"edit": edit, "room": room})
	assert_eq(right.current(), "edit")
	assert_true(edit.visible and not room.visible)
	var pages := []
	right.page_changed.connect(func(id: String) -> void: pages.append(id))
	right.show_page("room")
	assert_true(room.visible and not edit.visible)
	assert_eq(pages, ["room"])
	assert_eq(right.current(), "room")
	assert_true(_button(right, "Room").button_pressed)
	assert_false(_button(right, "Edit").button_pressed, "only the page on show looks pressed")
	_button(right, "Edit").pressed.emit()
	assert_true(edit.visible and not room.visible)
	assert_eq(pages, ["room", "edit"])
	_free()


func test_floor_button_reads_practice_room_with_walls() -> void:
	var tb := Toolbar.new()
	_keep(tb)
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	tb.bind(store)
	assert_eq(tb.floor_btn.text, "Floor")
	assert_false(tb.walls_btn.button_pressed)
	assert_eq(tb.walls_btn.tooltip_text, "Walls round the kit, and the room's acoustics")
	tb.walls_btn.button_pressed = true
	tb.walls_btn.pressed.emit()
	assert_true(store.doc["environment"]["room"]["enabled"])
	tb.refresh()
	assert_eq(tb.floor_btn.text, "Practice room")
	assert_true(tb.walls_btn.button_pressed)
	store.set_setting("environment.room.enabled", false)
	tb.refresh()
	assert_eq(tb.floor_btn.text, "Floor")
	_free()


## Only the chosen setting's button and units button are lit, however the
## choice was made: by the button, by undo or from the Edit page.
func test_the_toolbar_lights_only_the_chosen_setting_and_units() -> void:
	var tb := Toolbar.new()
	_keep(tb)
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	tb.bind(store)
	assert_true(tb.floor_btn.button_pressed and not tb.stage_btn.button_pressed)
	store.set_setting("environment.mode", "stage")
	tb.refresh()
	assert_true(tb.stage_btn.button_pressed, "Stage is lit")
	assert_false(tb.floor_btn.button_pressed, "and Floor is not")
	store.undo()
	tb.refresh()
	assert_true(tb.floor_btn.button_pressed, "undo lights Floor again")
	assert_false(tb.stage_btn.button_pressed, "and not Stage")
	store.set_setting("units", "cm")
	tb.refresh()
	assert_true(tb.cm_btn.button_pressed and not tb.in_btn.button_pressed, "cm alone")
	store.undo()
	tb.refresh()
	assert_true(tb.in_btn.button_pressed and not tb.cm_btn.button_pressed, "in alone")
	_free()


func test_the_toolbar_fits_the_smallest_window_with_walls_on() -> void:
	var tb := Toolbar.new()
	tb.theme = UiTheme.build()
	_keep(tb)
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	store.set_setting("environment.room.enabled", true)
	tb.bind(store)
	var width := tb.get_combined_minimum_size().x
	assert_true(width <= 1280.0, "the toolbar needs %.0f px" % width)
	_free()


func test_the_setting_choice_reads_practice_room_with_walls() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var tab := KitTab.new()
	_keep(tab)
	tab.build(store)
	var read := func() -> Array: return _values(tab.settings_panel().fields["environment.mode"])
	assert_eq(read.call(), ["Floor", "Stage", "Outdoor"])
	store.set_setting("environment.room.enabled", true)
	assert_eq(read.call(), ["Practice room", "Stage", "Outdoor"])
	store.set_setting("environment.room.enabled", false)
	assert_eq(read.call(), ["Floor", "Stage", "Outdoor"])
	_free()
