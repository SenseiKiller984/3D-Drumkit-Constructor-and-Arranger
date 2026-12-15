extends TestCase
## ParamField: display-unit conversion, clamping and per-kind values.


func _height() -> ParamDef:
	return ParamDef.number("height", "Height", "cm", 75, 185, 140)


func _collect(f: ParamField) -> Array:
	var got := []
	f.value_changed.connect(func(v): got.append(v))
	return got


func test_param_field_converts_display_units_without_drift() -> void:  # Review Focus 3
	var f := ParamField.create(_height(), 140.0, "in", false)
	var got := _collect(f)
	f.set_display_value(55.0)  # 55 in
	assert_near(got[0], 139.7, 0.001)
	f.free()


func test_showing_a_value_never_emits_or_changes_it() -> void:
	var f := ParamField.create(_height(), 140.0, "in", false)
	var got := _collect(f)
	assert_near(f.display_value(), 140.0 / 2.54, 1e-9)
	f.set_value(150.0)
	assert_near(f.display_value(), 150.0 / 2.54, 1e-9)
	assert_eq(got.size(), 0, "refreshing from the store emits nothing")
	assert_eq(f.value, 150.0)
	f.free()


func test_same_unit_values_pass_through_exactly() -> void:
	var f := ParamField.create(_height(), 140.0, "cm", false)
	var got := _collect(f)
	f.set_display_value(123.4)
	assert_eq(got[0], 123.4)
	f.free()


func test_typed_values_clamp_to_the_range_unless_free_mode() -> void:
	var f := ParamField.create(_height(), 140.0, "in", false)
	var got := _collect(f)
	f.set_display_value(100.0)  # 254 cm
	assert_near(got[0], 185.0, 1e-9)
	f.free()
	var g := ParamField.create(_height(), 140.0, "in", true)
	var got2 := _collect(g)
	g.set_display_value(100.0)
	assert_near(got2[0], 254.0, 1e-6)
	g.free()


func test_slider_moves_snap_to_the_display_step() -> void:
	var f := ParamField.create(_height(), 140.0, "in", false)
	var got := _collect(f)
	f.slider.value_changed.emit(55.1)  # what a drag emits
	assert_near(got[-1], 139.7, 0.001, "55.1 in snaps to 55 in")
	f.free()


func test_typing_text_converts_once() -> void:
	var f := ParamField.create(_height(), 140.0, "in", false)
	var got := _collect(f)
	f.box.text = "55"
	f.box.text_submitted.emit("55")
	assert_eq(got.size(), 1)
	assert_near(got[0], 139.7, 0.001)
	f.free()


func test_unchanged_value_emits_nothing() -> void:
	var f := ParamField.create(_height(), 140.0, "cm", false)
	var got := _collect(f)
	f.set_display_value(140.0)
	assert_eq(got.size(), 0)
	f.free()


func test_enum_bool_and_color_fields_emit_their_values() -> void:
	var e := ParamField.create(ParamDef.choice("shell", "Shell", [["wood", "Wood"], ["brass", "Brass"]], "wood"), "wood", "in", false)
	var got := _collect(e)
	e.option.select(1)
	e.option.item_selected.emit(1)
	assert_eq(got, ["brass"])
	e.free()
	var b := ParamField.create(ParamDef.boolean("port", "Port", false), false, "in", false)
	var got_b := _collect(b)
	b.check.button_pressed = true
	assert_eq(got_b, [true])
	b.free()
	var c := ParamField.create(ParamDef.color("color", "Colour", "#8c1c1c"), "#8c1c1c", "in", false)
	var got_c := _collect(c)
	c.set_display_value("#102030")
	assert_eq(got_c, ["#102030"])
	c.free()


func test_out_of_range_values_are_flagged() -> void:
	var f := ParamField.create(_height(), 200.0, "cm", true)
	assert_true(f.is_flagged(), "200 cm is outside 75-185")
	f.set_value(150.0)
	assert_false(f.is_flagged())
	f.free()


func test_environment_metres_show_as_feet_or_metres() -> void:
	var d := ParamDef.number("width", "Width", "m", 2, 20, 8)
	var f := ParamField.create(d, 8.0, "in", false)
	assert_near(f.display_value(), 8.0 / 0.3048, 1e-9)
	assert_eq(f.unit_text(), "ft")
	f.free()
	var g := ParamField.create(d, 8.0, "cm", false)
	assert_near(g.display_value(), 8.0, 1e-12)
	assert_eq(g.unit_text(), "m")
	g.free()


func test_catalog_search_matches_name_and_description() -> void:
	var t := PartRegistry.get_type("floor_tom")
	assert_true(CatalogPanel.matches(t, ""))
	assert_true(CatalogPanel.matches(t, "FLOOR"))
	assert_true(CatalogPanel.matches(t, t.description.substr(0, 12).to_upper()))
	assert_false(CatalogPanel.matches(t, "zzz-not-there"))


func _seat() -> ParamDef:
	return ParamDef.number("seat_height", "Seat height", "cm", 46, 74, 56)


func test_leaving_the_box_without_an_edit_emits_nothing() -> void:  # Review Focus 3
	var f := ParamField.create(_seat(), 56.0, "in", false)
	var got := _collect(f)
	assert_eq(f.box.text, "22.05", "the box shows a rounded value")
	f.box.focus_exited.emit()
	assert_eq(got.size(), 0, "the rounded text is not written back")
	assert_eq(f.value, 56.0)
	f.free()


func test_leaving_the_box_after_typing_applies_the_edit() -> void:
	var f := ParamField.create(_seat(), 56.0, "in", false)
	var got := _collect(f)
	f.box.text = "23"
	f.box.focus_exited.emit()
	assert_eq(got.size(), 1)
	assert_near(got[0], 58.42, 1e-6)
	f.free()


func test_a_box_removed_from_the_panel_emits_nothing() -> void:
	var host := Node.new()
	Engine.get_main_loop().root.add_child(host)
	var f := ParamField.create(_seat(), 56.0, "in", false)
	host.add_child(f)
	var got := _collect(f)
	f.box.text = "23"
	host.remove_child(f)
	f.box.focus_exited.emit()
	assert_eq(got.size(), 0, "a field on its way out never writes back")
	f.free()
	host.free()
