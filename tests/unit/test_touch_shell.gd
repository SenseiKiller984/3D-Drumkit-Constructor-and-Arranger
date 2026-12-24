extends TestCase

func _shell() -> TouchShell:
	var s := TouchShell.new()
	Engine.get_main_loop().root.add_child(s)
	var parts := {}
	for k in ["view_area", "catalog", "properties", "kit_tab", "tools_tab", "room_tab", "tips_tab", "top_bar"]:
		var c: Control = RoomPanel.new() if k == "room_tab" else TipsPanel.new() if k == "tips_tab" else Control.new()
		c.name = k
		parts[k] = c
	s.setup_parts(parts)
	return s

func _part(s: TouchShell, k: String) -> Control:
	return s.find_child(k, true, false) as Control

func test_phone_upright() -> void:
	var s := _shell()
	s.relayout_for(Vector2(412, 915))
	assert_eq([s.layout, s.portrait], ["phone", true])
	assert_true(s.panel.has_page("parts") and s.panel.has_page("edit") and s.panel.has_page("kit") and s.panel.has_page("tools"))
	assert_false(s.panel.side)
	assert_true(s.strip.visible)
	s.queue_free()

func test_phone_sideways_uses_a_side_panel() -> void:
	var s := _shell()
	s.relayout_for(Vector2(915, 412))
	assert_eq([s.layout, s.portrait], ["phone", false])
	assert_true(s.panel.side)
	s.queue_free()

func test_tablet_docks_the_catalog() -> void:
	var s := _shell()
	s.relayout_for(Vector2(1280, 800))
	assert_eq(s.layout, "tablet")
	assert_false(s.panel.has_page("parts"))
	assert_true(_part(s, "catalog").is_visible_in_tree())
	assert_false(s.strip.visible)
	s.queue_free()

func test_rotation_keeps_the_tab_and_moves_the_same_view() -> void:
	var s := _shell()
	var view := _part(s, "view_area")
	s.relayout_for(Vector2(412, 915))
	s.open_tab("kit")
	s.relayout_for(Vector2(915, 412))
	assert_eq(s.current_tab(), "kit")
	assert_true(_part(s, "view_area") == view, "the 3D view is moved, never rebuilt")
	s.relayout_for(Vector2(1280, 800))
	assert_eq(s.current_tab(), "kit")
	s.queue_free()

func test_relayout_cancels_a_drag() -> void:
	var s := _shell()
	var cancels := [0]
	s.on_cancel_drag = func() -> void: cancels[0] += 1
	s.relayout_for(Vector2(412, 915))
	var first: int = cancels[0]
	s.relayout_for(Vector2(412, 915))
	assert_eq(cancels[0], first, "no change, no cancel")
	s.relayout_for(Vector2(915, 412))
	assert_eq(cancels[0], first + 1, "rotation cancels a gesture in progress")
	s.queue_free()

func test_bars_fit_a_small_phone() -> void:
	var strip := TabStrip.new()
	strip.theme = UiTheme.build_touch()
	Engine.get_main_loop().root.add_child(strip)
	assert_eq(LayoutRules.PHONE_TABS.size(), 6)
	strip.set_tabs(LayoutRules.PHONE_TABS)
	assert_true(strip.get_combined_minimum_size().x <= 360.0, "six tabs fit 360 dp")
	var bar := TopBar.new()
	bar.theme = UiTheme.build_touch()
	Engine.get_main_loop().root.add_child(bar)
	var m := MenuButton.new(); m.text = "☰"
	var u := Button.new(); u.text = "↶"
	var r := Button.new(); r.text = "↷"
	var v := MenuButton.new(); v.text = "View"
	var g := MenuButton.new(); g.text = "⚙"
	var w := Button.new(); w.text = "⚠ 12"
	bar.adopt(m, u, r, v, g, w)
	assert_true(bar.get_combined_minimum_size().x <= 360.0, "top bar fits 360 dp")
	strip.queue_free(); bar.queue_free()

func test_safe_area_keeps_bars_clear() -> void:
	var s := _shell()
	s.relayout_for(Vector2(412, 915))
	s.apply_safe_area({"left": 0.0, "top": 40.0, "right": 0.0, "bottom": 30.0})
	assert_eq(s.safe.get_theme_constant("margin_top"), 40, "bars below the notch")
	assert_eq(s.safe.get_theme_constant("margin_bottom"), 30, "tabs above the gesture bar")
	assert_true(s.safe.is_ancestor_of(s.top_bar) and s.safe.is_ancestor_of(s.strip))
	s.relayout_for(Vector2(915, 412))
	assert_eq(s.safe.get_theme_constant("margin_top"), 40, "kept after rotating")
	assert_true(s.safe.is_ancestor_of(s.top_bar))
	s.queue_free()

func test_properties_hint_when_nothing_selected() -> void:
	var p := PropertiesPanel.new()
	p.kit_when_empty = false
	Engine.get_main_loop().root.add_child(p)
	p.bind(KitStore.new(StarterKits.build("Rock 5-piece")))
	assert_true(p.settings_panel() == null, "no kit settings in Edit")
	var labels := p.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert_has(labels, "Tap a piece to edit it.")
	p.queue_free()

func test_status_bar_short_and_stacked() -> void:
	var b := StatusBar.new()
	Engine.get_main_loop().root.add_child(b)
	b.set_short(true)
	b.show_warnings(2)
	assert_eq(b.warnings.text, "⚠ 2")
	b.show_warnings(0)
	assert_eq(b.warnings.text, "⚠ 0", "the badge shows the count; \"No warnings\" is too wide for a 360 dp phone")
	b.set_short(false)
	assert_eq(b.warnings.text, "No warnings")
	b.show_warnings(1)
	assert_eq(b.warnings.text, "1 warning")
	b.queue_free()

func test_back_closes_a_menu_then_the_panel() -> void:
	var s := _shell()
	s.relayout_for(Vector2(412, 915))
	s.open_tab("kit")
	var menu := PopupMenu.new()
	menu.add_item("Open…")
	s.add_child(menu)
	menu.popup(Rect2i(10, 10, 120, 40))
	assert_eq(BackRules.action(s.back_state()), "close_popup")
	s.back()
	assert_false(menu.visible, "the menu closes first")
	assert_eq(s.panel.state, SlidePanel.State.HALF, "and only the menu")
	s.back()
	assert_eq(s.panel.state, SlidePanel.State.CLOSED, "then the panel")
	assert_eq(BackRules.action(s.back_state()), "quit", "next, Back leaves")
	s.queue_free()

class _Warnings:
	extends Logger
	var seen: Array[String] = []
	var mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			mutex.lock()
			seen.append(rationale if rationale != "" else code)
			mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

func test_no_keyboard_warning_without_an_on_screen_keyboard() -> void:
	# The shell asks every frame: where the display has no on-screen keyboard
	# (Windows, Linux, the test runner) that must not log a warning each time.
	var w := _Warnings.new()
	OS.add_logger(w)
	var h := TouchShell.keyboard_height()
	OS.remove_logger(w)
	assert_eq(h, 0.0)
	assert_eq(w.seen, [] as Array[String], "warnings: %s" % str(w.seen))

## Lays a control tree out now, as the next frame would.
func _lay_out(c: Node) -> void:
	if c is Container:
		c.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for k in c.get_children():
		_lay_out(k)

func test_six_tab_labels_fit_a_small_phone() -> void:
	var strip := TabStrip.new()
	strip.theme = UiTheme.build_touch()
	Engine.get_main_loop().root.add_child(strip)
	strip.set_tabs(LayoutRules.PHONE_TABS)
	strip.size = Vector2(360, 56)
	_lay_out(strip)
	for id in ["parts", "edit", "kit", "tools", "room", "tips"]:
		var b := strip.button_for(id)
		var sb := b.get_theme_stylebox("normal")
		var room := b.size.x - sb.get_margin(SIDE_LEFT) - sb.get_margin(SIDE_RIGHT)
		var need := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		assert_true(need <= room, "'%s' needs %.0f px, has %.0f" % [b.text, need, room])
		assert_true(b.size.y >= LayoutRules.TOUCH_TARGET, "'%s' is finger-sized" % b.text)
	strip.queue_free()

func test_tablet_makes_room_for_the_keyboard() -> void:
	var s := _shell()
	s.size = Vector2(1280, 800)
	s.relayout_for(Vector2(1280, 800))
	_lay_out(s)
	s.set_keyboard_height(300.0)
	var gap := s.find_child("RightKeyboardGap", true, false) as Control
	assert_true(gap != null and gap.custom_minimum_size.y > 0.0, "the right column leaves room under its fields")
	s.set_keyboard_height(0.0)
	assert_true(gap != null and gap.custom_minimum_size.y == 0.0, "and gives it back")
	s.relayout_for(Vector2(412, 915))
	s.panel.open("edit", SlidePanel.State.HALF)
	s.set_keyboard_height(300.0)
	assert_eq(s.panel.state, SlidePanel.State.FULL, "on a phone the panel goes full height")
	s.set_keyboard_height(0.0)
	s.queue_free()

func test_phone_has_a_room_tab() -> void:
	assert_eq(LayoutRules.PHONE_TABS.map(func(t): return t["id"]), ["parts", "edit", "kit", "tools", "room", "tips"])
	var s := _shell()
	s.relayout_for(Vector2(412, 915))
	var changes := []
	s.tab_changed.connect(func(id: String) -> void: changes.append(id))
	s.open_tab("room")
	assert_eq(s.current_tab(), "room")
	assert_true(_part(s, "room_tab") is RoomPanel and _part(s, "room_tab").is_visible_in_tree())
	s.panel.close()
	assert_eq(changes, ["room", ""])
	s.queue_free()

func test_tablet_right_tabs_include_room() -> void:
	assert_eq(LayoutRules.TABLET_TABS.map(func(t): return t["id"]), ["edit", "kit", "tools", "room", "mics", "tips"])
	assert_eq(TouchShell.RIGHT_PAGES, ["edit", "kit", "tools", "room", "mics", "tips"])
	var s := _shell()
	s.relayout_for(Vector2(1280, 800))
	s.open_tab("room")
	assert_eq(s.current_tab(), "room")
	assert_true(_part(s, "room_tab").is_visible_in_tree())
	assert_false(_part(s, "properties").is_visible_in_tree())
	s.queue_free()

func test_tips_tab_on_phone_and_tablet() -> void:
	assert_eq(LayoutRules.PHONE_TABS[-1], {"id": "tips", "label": "Tips"}, "Tips comes after Room")
	assert_eq(LayoutRules.TABLET_TABS[-1], {"id": "tips", "label": "Tips"})
	var s := _shell()
	s.relayout_for(Vector2(412, 915))
	var tab := s.strip.button_for("tips")
	assert_true(tab != null and tab.text == "Tips", "the phone's tab bar has Tips")
	s.open_tab("tips")
	assert_eq(s.current_tab(), "tips")
	assert_true(_part(s, "tips_tab") is TipsPanel and _part(s, "tips_tab").is_visible_in_tree(), "the phone's panel shows the Tips page")
	assert_false(_part(s, "room_tab").is_visible_in_tree())
	s.relayout_for(Vector2(1280, 800))
	assert_true(s.right_strip.button_for("tips") != null, "the tablet's right-hand tabs have Tips")
	assert_eq(s.current_tab(), "tips", "kept through the turn to a tablet layout")
	assert_true(_part(s, "tips_tab").is_visible_in_tree(), "the tablet shows it in the right-hand column")
	assert_false(_part(s, "room_tab").is_visible_in_tree())
	s.open_tab("room")
	assert_false(_part(s, "tips_tab").is_visible_in_tree(), "and swaps it for another tab")
	s.open_tab("tips")
	assert_true(_part(s, "tips_tab").is_visible_in_tree())
	s.queue_free()
