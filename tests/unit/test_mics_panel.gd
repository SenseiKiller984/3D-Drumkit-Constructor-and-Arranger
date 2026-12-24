extends TestCase
## The Mics page: the Mic up controls and the input list, the Room tab's way
## in to it, and where the touch and desktop layouts put it.

const HEADERS := ["In", "Picks up", "Mic", "Held by", "Cable"]

var _made: Array[Node] = []


func _keep(n: Node) -> void:
	Engine.get_main_loop().root.add_child(n)
	_made.append(n)


func _free() -> void:
	for n in _made:
		n.queue_free()
	_made.clear()


func _panel() -> MicsPanel:
	var p := MicsPanel.new()
	_keep(p)
	return p


func _buttons(n: Node, text: String) -> Array:
	return n.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text and b.is_visible_in_tree())


## The texts of the labels on show, top to bottom.
func _labels(n: Node) -> Array:
	var out := []
	for l in n.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree():
			out.append((l as Label).text)
	return out


func _row(id: String, input: String) -> Dictionary:
	return {"id": id, "input": input, "picks_up": "Kick " + id, "mic": "Kick drum mic",
		"held_by": "Short boom", "cable": "5 m"}


func test_page_has_the_controls_and_copy() -> void:
	var p := _panel()
	assert_eq(_buttons(p, "Mic up the kit").size(), 1)
	var choices := p.find_children("*", "OptionButton", true, false)
	assert_eq(choices.size(), 1)
	var choice: OptionButton = choices[0]
	assert_eq(range(choice.item_count).map(func(i: int) -> String: return choice.get_item_text(i)),
		["Every drum", "Basics: kick, snare and two overheads"])
	assert_eq(_buttons(p, "Vocal mic for the drummer").filter(func(b: Button) -> bool: return b is CheckBox).size(), 1)
	_free()


func test_pressing_mic_up_sends_the_choice() -> void:
	var p := _panel()
	var sent := []
	p.mic_up_requested.connect(func(c: String, v: bool) -> void: sent.append([c, v]))
	var mic_up: Button = _buttons(p, "Mic up the kit")[0]
	mic_up.pressed.emit()
	assert_eq(sent, [["every", false]], "every drum and no vocal mic to start")
	sent.clear()
	var choice: OptionButton = p.find_children("*", "OptionButton", true, false)[0]
	choice.select(1)
	var box: CheckBox = _buttons(p, "Vocal mic for the drummer")[0]
	box.button_pressed = true
	mic_up.pressed.emit()
	assert_eq(sent, [["basics", true]])
	_free()


func test_the_result_and_summary_show() -> void:
	var p := _panel()
	p.show_inputs([] as Array[Dictionary], "Nothing to plug into yet.")
	assert_eq(_labels(p), ["Nothing to plug into yet."], "no result line and no headers yet")
	p.show_result("Placed 8 mics.")
	assert_eq(_labels(p), ["Placed 8 mics.", "Nothing to plug into yet."], "the result line is above the summary")
	p.show_result("")
	assert_eq(_labels(p), ["Nothing to plug into yet."])
	_free()


func test_rows_show_and_press() -> void:
	var p := _panel()
	var pressed := []
	p.row_pressed.connect(func(id: String) -> void: pressed.append(id))
	p.show_inputs([_row("a", "1"), _row("b", "—")], "2 of 16 console channels")
	assert_eq(_labels(p), ["2 of 16 console channels"] + HEADERS
		+ ["1", "Kick a", "Kick drum mic", "Short boom", "5 m"]
		+ ["—", "Kick b", "Kick drum mic", "Short boom", "5 m"])
	p.row_button(1).pressed.emit()
	assert_eq(pressed, ["b"])
	p.show_inputs([_row("c", "3")], "1 of 16 console channels")
	assert_eq(_labels(p), ["1 of 16 console channels"] + HEADERS + ["3", "Kick c", "Kick drum mic", "Short boom", "5 m"], "the old rows go")
	p.row_button(0).pressed.emit()
	assert_eq(pressed, ["b", "c"])
	_free()


func test_rows_are_finger_sized_and_fit_a_phone_on_touch() -> void:
	var was := TouchMode.on
	TouchMode.on = true
	var p := _panel()
	p.theme = UiTheme.build_touch()
	p.custom_minimum_size.x = 0
	p.show_inputs([_row("a", "1")], "1 of 16 console channels")
	TouchMode.on = was
	assert_true(p.row_button(0).custom_minimum_size.y >= LayoutRules.TOUCH_TARGET)
	assert_true(p.get_combined_minimum_size().x <= 360.0, "fits 360 dp, not %.0f" % p.get_combined_minimum_size().x)
	_free()


## A RoomPanel with the walls on, shown a stage result titled `title`.
func _room_shown(title: String) -> RoomPanel:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	store.set_setting("environment.room.enabled", true)
	store.set_setting("environment.mode", "stage")
	var p := RoomPanel.new()
	_keep(p)
	p.build(store)
	var r := RoomAnalysis.compute(store.doc, KitWorld.compute(store.doc))
	r["verdict"] = {"title": title, "lines": []}
	p.show_results(r)
	return p


func test_room_verdict_offers_mic_up() -> void:
	for title in ["Mics needed", "Mics needed for clarity"]:
		var p := _room_shown(title)
		var asked := [0]
		p.mics_requested.connect(func() -> void: asked[0] += 1)
		var found := _buttons(p, "Mic up the kit")
		assert_eq(found.size(), 1, title)
		if found.size() == 1:
			(found[0] as Button).pressed.emit()
			assert_eq(asked[0], 1)
	for title in ["Loud enough on its own", "No mics needed: the kit is about 90 dB at your ears"]:
		assert_eq(_buttons(_room_shown(title), "Mic up the kit").size(), 0, title)
	_free()


func test_right_panel_has_the_mics_page() -> void:
	assert_eq(RightPanel.PAGES, [["edit", "Edit"], ["room", "Room"], ["mics", "Mics"], ["tips", "Tips"]])


func _shell() -> TouchShell:
	var s := TouchShell.new()
	_keep(s)
	var parts := {}
	for k in ["view_area", "catalog", "properties", "kit_tab", "tools_tab", "room_tab", "mics_tab", "tips_tab", "top_bar"]:
		var c: Control = RoomPanel.new() if k == "room_tab" else MicsPanel.new() if k == "mics_tab" else Control.new()
		c.name = k
		parts[k] = c
	s.setup_parts(parts)
	return s


func _part(s: TouchShell, k: String) -> Control:
	return s.find_child(k, true, false) as Control


## [the Room panel shows, the Mics panel shows]
func _shows(s: TouchShell) -> Array:
	return [_part(s, "room_tab").is_visible_in_tree(), _part(s, "mics_tab").is_visible_in_tree()]


func _switch(s: TouchShell, text: String) -> Button:
	for b in s.find_child("RoomMicsSwitch", true, false).get_children():
		if (b as Button).text == text:
			return b
	return null


func test_phone_room_tab_switches_between_room_and_mics() -> void:
	var s := _shell()
	s.relayout_for(Vector2(412, 915))
	var changes := []
	s.tab_changed.connect(func(_id: String) -> void: changes.append(s.shown_page()))
	s.open_tab("room")
	assert_eq(_shows(s), [true, false], "Room to start")
	assert_true(_switch(s, "Room").button_pressed and not _switch(s, "Mics").button_pressed)
	assert_true(_switch(s, "Mics").custom_minimum_size.y >= LayoutRules.TOUCH_TARGET)
	_switch(s, "Mics").pressed.emit()
	assert_eq(_shows(s), [false, true])
	assert_eq([s.current_tab(), s.shown_page()], ["room", "mics"])
	assert_true(_switch(s, "Mics").button_pressed and not _switch(s, "Room").button_pressed)
	_switch(s, "Room").pressed.emit()
	assert_eq(_shows(s), [true, false])
	assert_eq(changes, ["room", "mics", "room"], "each change of page is told")
	_free()


func test_show_mics_opens_the_page_in_each_layout() -> void:
	var s := _shell()
	s.relayout_for(Vector2(412, 915))
	var changes := []
	s.tab_changed.connect(func(_id: String) -> void: changes.append(s.shown_page()))
	s.show_mics()
	assert_eq(s.panel.state, SlidePanel.State.HALF)
	assert_eq(_shows(s), [false, true])
	assert_eq(changes, ["mics"], "opening it says Mics, never Room first")
	_switch(s, "Room").pressed.emit()
	s.show_mics()
	assert_eq(_shows(s), [false, true], "from the Room half too")
	s.relayout_for(Vector2(1280, 800))
	s.open_tab("room")
	s.show_mics()
	assert_eq([s.current_tab(), s.shown_page()], ["mics", "mics"])
	assert_eq(_shows(s), [false, true])
	_free()


func test_the_mics_page_is_kept_through_a_change_of_layout() -> void:
	var s := _shell()
	s.relayout_for(Vector2(412, 915))
	s.show_mics()
	var last := [""]
	s.tab_changed.connect(func(_id: String) -> void: last[0] = s.shown_page())
	s.relayout_for(Vector2(1280, 800))
	assert_eq([s.current_tab(), last[0]], ["mics", "mics"], "phone to tablet")
	assert_eq(_shows(s), [false, true])
	s.relayout_for(Vector2(412, 915))
	assert_eq([s.current_tab(), s.shown_page(), last[0]], ["room", "mics", "mics"], "and back")
	assert_eq(_shows(s), [false, true])
	s.relayout_for(Vector2(1280, 800))
	s.open_tab("room")
	s.relayout_for(Vector2(412, 915))
	assert_eq(s.shown_page(), "room", "the tablet's Room tab comes back as Room")
	assert_eq(_shows(s), [true, false])
	_free()
