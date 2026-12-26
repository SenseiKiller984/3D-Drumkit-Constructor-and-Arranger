class_name Toolbar
extends PanelContainer
## Top bar: File menu, kit name, Floor/Stage/Outdoor and Walls, in/cm,
## Undo/Redo, View and Settings menus, Drummer and Reach, Measure, Mirror,
## Screenshot. Kit settings go straight to the store; app-level actions are
## signals. Only the chosen setting's button is lit, and Walls is hidden
## outdoors, where there are none.

signal file_action(action: String)  # "new" | "open" | "save" | "save_as" | "export_parts"
signal view_requested(preset: String)
signal measure_toggled(on: bool)
signal screenshot_requested

const VIEWS := [["drummer", "1  Drummer"], ["front", "2  Front"], ["side", "3  Side"], ["top", "4  Top"]]
const _FILE_ITEMS := [["new", "New kit"], ["open", "Open…"], ["save", "Save"], ["save_as", "Save As…"], [], ["export_parts", "Export parts list…"]]

var store: KitStore
var file_menu: MenuButton
var name_edit: LineEdit
var floor_btn: Button
var stage_btn: Button
var outdoor_btn: Button
## Walls round the kit; with them on, Floor reads "Practice room". Hidden
## outdoors.
var walls_btn: Button
var in_btn: Button
var cm_btn: Button
var undo_btn: Button
var redo_btn: Button
var view_menu: MenuButton
## Settings ▸ Quality (bound to the app's settings by main).
var settings_menu: SettingsMenu
var drummer_btn: Button
var reach_btn: Button
var measure_btn: Button
var mirror_btn: Button
var screenshot_btn: Button
var _row: HBoxContainer


func _ready() -> void:
	name = "Toolbar"
	theme_type_variation = "ToolbarPanel"
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	add_child(_row)
	file_menu = _menu("File", _FILE_ITEMS, func(id: int) -> void: file_action.emit(_FILE_ITEMS[id][0]))
	_sep()
	name_edit = LineEdit.new()
	name_edit.custom_minimum_size.x = 110
	name_edit.placeholder_text = "Kit name"
	name_edit.tooltip_text = "Kit name"
	name_edit.text_submitted.connect(func(t: String) -> void:
		_commit_name(t)
		name_edit.release_focus())
	name_edit.focus_exited.connect(func() -> void: _commit_name(name_edit.text))
	_row.add_child(name_edit)
	_sep()
	var env := ButtonGroup.new()
	floor_btn = _toggle("Floor", "Kit on a plain floor", env, func() -> void: _setting("environment.mode", "floor"))
	stage_btn = _toggle("Stage", "Kit on a stage", env, func() -> void: _setting("environment.mode", "stage"))
	outdoor_btn = _toggle("Outdoor", "Kit on an outdoor stage", env, func() -> void: _setting("environment.mode", "outdoor"))
	walls_btn = _toggle("Walls", "Walls round the kit, and the room's acoustics", null, func() -> void: _setting("environment.room.enabled", walls_btn.button_pressed))
	_sep()
	var units := ButtonGroup.new()
	in_btn = _toggle("in", "Show sizes in inches", units, func() -> void: _setting("units", "in"))
	cm_btn = _toggle("cm", "Show sizes in centimetres", units, func() -> void: _setting("units", "cm"))
	_sep()
	undo_btn = _button("Undo", "Undo the last change (Ctrl+Z)", func() -> void: store.undo())
	redo_btn = _button("Redo", "Redo (Ctrl+Shift+Z)", func() -> void: store.redo())
	_sep()
	var view_items: Array = VIEWS.duplicate()
	view_menu = _menu("View", view_items, func(id: int) -> void: view_requested.emit(VIEWS[id][0]))
	settings_menu = SettingsMenu.new()
	_row.add_child(settings_menu)
	drummer_btn = _toggle("Drummer", "Show a seated drummer at the throne", null, func() -> void: _setting("drummer.visible", drummer_btn.button_pressed))
	reach_btn = _toggle("Reach", "Show the drummer's comfortable reach", null, func() -> void: _setting("drummer.show_reach", reach_btn.button_pressed))
	_sep()
	measure_btn = _toggle("Measure", "Measure between two points", null, func() -> void: measure_toggled.emit(measure_btn.button_pressed))
	mirror_btn = _button("Mirror", "Mirror the whole kit left to right (right- to left-handed)", func() -> void: store.mirror_kit())
	screenshot_btn = _button("Screenshot", "Save a PNG of the 3D view", func() -> void: screenshot_requested.emit())


func bind(p_store: KitStore) -> void:
	store = p_store
	refresh()


## Shows the store's current state.
func refresh() -> void:
	if store == null:
		return
	var doc := store.doc
	if not name_edit.has_focus():
		name_edit.text = doc["name"]
	# Every button of each group: a group only lets go of the others on a
	# click, not when undo or the Kit tab made the choice.
	var env: Dictionary = doc["environment"]
	var mode: String = env["mode"]
	stage_btn.set_pressed_no_signal(mode == "stage")
	outdoor_btn.set_pressed_no_signal(mode == "outdoor")
	floor_btn.set_pressed_no_signal(mode != "stage" and mode != "outdoor")
	var walls := RoomGeometry.enabled(env)
	walls_btn.set_pressed_no_signal(walls)
	walls_btn.visible = not Setting.is_outdoor(env)
	floor_btn.text = "Practice room" if walls else "Floor"
	cm_btn.set_pressed_no_signal(doc["units"] == "cm")
	in_btn.set_pressed_no_signal(doc["units"] != "cm")
	undo_btn.disabled = not store.can_undo()
	redo_btn.disabled = not store.can_redo()
	drummer_btn.set_pressed_no_signal(doc["drummer"]["visible"])
	reach_btn.set_pressed_no_signal(doc["drummer"]["show_reach"])


## Turns a feature's control on or off: "measure", "screenshot", "export_parts".
func set_feature_enabled(feature: String, on: bool) -> void:
	match feature:
		"measure":
			measure_btn.disabled = not on
		"screenshot":
			screenshot_btn.disabled = not on
		"export_parts":
			var pm := file_menu.get_popup()
			for i in _FILE_ITEMS.size():
				if not _FILE_ITEMS[i].is_empty() and _FILE_ITEMS[i][0] == "export_parts":
					pm.set_item_disabled(pm.get_item_index(i), not on)


func _commit_name(t: String) -> void:
	var n := t.strip_edges()
	if store != null and n != "" and n != store.doc["name"]:
		store.set_setting("name", n)
	elif store != null:
		name_edit.text = store.doc["name"]


func _setting(path: String, v: Variant) -> void:
	if store != null:
		store.set_setting(path, v)


## A narrow line between groups: the toolbar fits the smallest window
## (main.gd's MIN_WINDOW) with all three settings and Walls.
func _sep() -> void:
	var s := VSeparator.new()
	s.add_theme_constant_override("separation", 4)
	_row.add_child(s)


func _button(text: String, tip: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	_row.add_child(b)
	return b


func _toggle(text: String, tip: String, group: ButtonGroup, on_press: Callable) -> Button:
	var b := _button(text, tip, on_press)
	b.toggle_mode = true
	if group != null:
		b.button_group = group
	return b


func _menu(text: String, items: Array, on_id: Callable) -> MenuButton:
	var m := MenuButton.new()
	m.text = text
	m.flat = false
	m.focus_mode = Control.FOCUS_NONE
	var pm := m.get_popup()
	for i in items.size():
		if items[i].is_empty():
			pm.add_separator()
		else:
			pm.add_item(items[i][1], i)
	pm.id_pressed.connect(on_id)
	_row.add_child(m)
	return m
