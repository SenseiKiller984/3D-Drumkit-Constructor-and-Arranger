class_name TouchShell
extends Control
## The phone and tablet layouts. It arranges the app's existing panels around
## the 3D view and re-chooses the arrangement on every resize or rotation.
##
## - Phone, upright: top bar, the 3D view with a panel that slides up over its
##   bottom, and a tab bar.
## - Phone, sideways: top bar over the 3D view, a panel that slides in from the
##   right, and a tab rail on the right.
## - Tablet: top bar; the catalog, the 3D view and a right-hand column (Edit,
##   Kit, Tools) side by side.
##
## One box flips between a column and a row, so the 3D view keeps the same
## parent in every layout and is never taken out of the scene. Only the panels
## move. Everything sits inside `safe`, whose margins keep it clear of
## notches, rounded corners and the gesture bar.

signal layout_changed(layout: String, portrait: bool)
## How much of the 3D view the panel covers changed (see view_inset).
signal inset_changed(inset: Vector2)

## Tab id -> the part that is its page.
const PAGES := {"parts": "catalog", "edit": "properties", "kit": "kit_tab", "tools": "tools_tab"}
## The tabs of the tablet's right-hand column.
const RIGHT_PAGES := ["edit", "kit", "tools"]

var layout := ""
var portrait := false
var panel := SlidePanel.new()
var strip := TabStrip.new()
var right_strip := TabStrip.new()
## A TopBar, KitTab and ToolsTab in the app (the tests pass plain Controls).
var top_bar: Control
var kit_tab: Control
var tools_tab: Control
## Runs before a layout change, to end a drag or gesture in progress.
var on_cancel_drag := Callable()
## "phone" or "tablet" forces that layout (--layout).
var forced := ""
var safe := MarginContainer.new()

var _parts := {}
var _tab := ""
var _relaying := false
var _outer := BoxContainer.new()   # vertical: phone upright and tablet; a row: phone sideways
var _column := VBoxContainer.new() # top bar over the body
var _body := HBoxContainer.new()   # [catalog] middle [right column]
var _middle := Control.new()       # the 3D view, with the phone's panel over it
var _right_col := VBoxContainer.new()
var _page_host := PanelContainer.new()
var _stash := Control.new()        # parts the current layout doesn't show
var _inset := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.name = "Safe"
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "top", "right", "bottom"]:
		safe.add_theme_constant_override("margin_" + k, 0)
	add_child(safe)
	_outer.vertical = true
	_outer.add_theme_constant_override("separation", 0)
	safe.add_child(_outer)
	_column.add_theme_constant_override("separation", 0)
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_outer.add_child(_column)
	_body.add_theme_constant_override("separation", 0)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(_body)
	_middle.name = "Middle"
	_middle.clip_contents = true
	_middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_middle.resized.connect(_update_inset)
	_body.add_child(_middle)
	strip.name = "Tabs"
	strip.set_tabs(LayoutRules.PHONE_TABS)
	strip.tab_pressed.connect(_on_strip_tab)
	_outer.add_child(strip)
	_right_col.name = "RightColumn"
	_right_col.add_theme_constant_override("separation", 0)
	right_strip.name = "RightTabs"
	right_strip.set_tabs(LayoutRules.TABLET_TABS)
	right_strip.tab_pressed.connect(_on_right_tab)
	_right_col.add_child(right_strip)
	_page_host.name = "RightPages"
	_page_host.theme_type_variation = "SidePanel"
	_page_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_col.add_child(_page_host)
	_stash.name = "Stash"
	_stash.visible = false
	add_child(_stash)
	_stash.add_child(_right_col)
	panel.name = "Panel"
	panel.state_changed.connect(_on_panel_state)
	_stash.add_child(panel)


## Takes the parts to arrange: "view_area", "catalog", "properties",
## "kit_tab", "tools_tab" and "top_bar".
func setup_parts(parts: Dictionary) -> void:
	_parts = parts
	top_bar = parts["top_bar"]
	kit_tab = parts["kit_tab"]
	tools_tab = parts["tools_tab"]
	_move(top_bar, _column, 0)
	var view: Control = parts["view_area"]
	_move(view, _middle, 0)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for id in PAGES:
		_move(parts[PAGES[id]], _stash)


## Builds the real parts from the app's panels and toolbar, then takes them.
func setup(main: Control) -> void:
	var app = main
	var tb: Toolbar = app.toolbar
	var status: StatusBar = app.status_bar
	tb.file_menu.text = "☰"
	tb.file_menu.tooltip_text = "File"
	tb.undo_btn.text = "↶"
	tb.redo_btn.text = "↷"
	tb.settings_menu.text = "⚙"
	tb.settings_menu.tooltip_text = "Settings"
	tb.mirror_btn.text = "Mirror kit"
	var bar := TopBar.new()
	bar.adopt(tb.file_menu, tb.undo_btn, tb.redo_btn, tb.view_menu, tb.settings_menu, status.warnings)
	status.set_short(true)
	status.set_stacked(true)
	status.parts_list.visible = false  # the Tools tab has it
	var kit := KitTab.new()
	var toggles: Array[Button] = [tb.floor_btn, tb.stage_btn, tb.in_btn, tb.cm_btn, tb.drummer_btn, tb.reach_btn]
	kit.adopt(toggles, status)
	kit.build(app.store)
	kit.add_rug_requested.connect(func() -> void: app.properties.add_rug_requested.emit())
	var tools := ToolsTab.new()
	var buttons: Array[Button] = [tb.measure_btn, tb.mirror_btn, tb.screenshot_btn]
	tools.adopt(buttons)
	tools.parts_list_pressed.connect(func() -> void: app.open_parts_list())
	var props: PropertiesPanel = app.properties
	props.kit_when_empty = false
	var cat: CatalogPanel = app.catalog
	cat.set_touch(true)
	for sc: ScrollContainer in [props.scroll_container(), kit.scroll_container(), tools.scroll_container()]:
		TouchScroll.new().attach(sc)
	setup_parts({
		"view_area": (app.view_container as Control).get_parent(),
		"catalog": cat,
		"properties": props,
		"kit_tab": kit,
		"tools_tab": tools,
		"top_bar": bar,
	})


## Lays everything out for this window size (logical px). Does nothing when
## neither the layout nor the orientation changes.
func relayout_for(size_: Vector2) -> void:
	var lay := LayoutRules.choose(size_, true, forced)
	if lay == LayoutRules.DESKTOP:
		lay = LayoutRules.TABLET  # the shell has no desktop layout; docked panels are closest
	var port := LayoutRules.portrait(size_)
	if lay == layout and port == portrait:
		return
	if layout != "" and on_cancel_drag.is_valid():
		on_cancel_drag.call()
	_relaying = true
	if lay == LayoutRules.PHONE:
		_arrange_phone(port)
	else:
		_arrange_tablet()
	_relaying = false
	layout = lay
	portrait = port
	layout_changed.emit(layout, portrait)
	_update_inset()


## Re-lays out for the window, and keeps the bars inside the safe area.
func relayout() -> void:
	relayout_for(get_viewport_rect().size)
	var win := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	apply_safe_area(LayoutRules.safe_margins(win, DisplayServer.get_display_safe_area(), TouchMode.scale))


## Margins (logical px) keeping the bars and panels clear of the screen's
## cut-outs: {"left", "top", "right", "bottom"}.
func apply_safe_area(m: Dictionary) -> void:
	for k in ["left", "top", "right", "bottom"]:
		safe.add_theme_constant_override("margin_" + k, roundi(float(m.get(k, 0.0))))


func open_tab(id: String) -> void:
	if layout == LayoutRules.TABLET:
		if id in RIGHT_PAGES:
			_show_right(id)
		return  # "parts" is always open on a tablet
	if panel.has_page(id):
		_tab = id
		panel.open(id, SlidePanel.State.FULL if panel.side else SlidePanel.State.HALF)
		strip.set_current(id)


## The open tab: on a phone "" while the panel is closed.
func current_tab() -> String:
	return _tab


## The px of the 3D view the panel covers when settled: x from the right,
## y from the bottom. A full-height panel leaves nothing to keep in view.
static func inset_for(lay: String, side: bool, s: int, host: Vector2) -> Vector2:
	if lay != LayoutRules.PHONE or s == SlidePanel.State.CLOSED:
		return Vector2.ZERO
	if side:
		return Vector2(SlidePanel.side_width(host.x), 0.0)
	if s == SlidePanel.State.HALF:
		return Vector2(0.0, SlidePanel.height_for(s, host.y))
	return Vector2.ZERO


func view_inset() -> Vector2:
	return _inset


func _update_inset() -> void:
	var v := inset_for(layout, panel.side, panel.resting_state(), _middle.size)
	if not v.is_equal_approx(_inset):
		_inset = v
		inset_changed.emit(v)


## How much of the 3D view's right side the phone's side panel covers (px).
func side_cover() -> float:
	if layout != LayoutRules.PHONE or not panel.side or not panel.visible:
		return 0.0
	return panel.size.x


func _arrange_phone(port: bool) -> void:
	_outer.vertical = port
	_move(_right_col, _stash)
	for id in PAGES:
		var c: Control = _parts[PAGES[id]]
		c.custom_minimum_size.x = 0
		if not panel.has_page(id):
			panel.add_page(id, c)
	_move(panel, _middle)
	panel.side = not port
	strip.visible = true
	strip.set_vertical(not port)
	if _tab != "" and panel.has_page(_tab):
		panel.open(_tab, SlidePanel.State.FULL if panel.side else SlidePanel.State.HALF)
	else:
		_tab = ""
		panel.close()
	strip.set_current(_tab)


func _arrange_tablet() -> void:
	_outer.vertical = true
	strip.visible = false
	for id in PAGES:
		if panel.has_page(id):
			panel.take_page(id)
	_move(panel, _stash)
	var cat: Control = _parts["catalog"]
	cat.custom_minimum_size.x = LayoutRules.CATALOG_WIDTH
	_move(cat, _body, 0)
	_right_col.custom_minimum_size.x = LayoutRules.RIGHT_PANEL_WIDTH
	_move(_right_col, _body)
	_body.move_child(_right_col, -1)
	for id in RIGHT_PAGES:
		var c: Control = _parts[PAGES[id]]
		c.custom_minimum_size.x = 0
		_move(c, _page_host)
	_show_right(_tab if _tab in RIGHT_PAGES else "edit")


func _show_right(id: String) -> void:
	_tab = id
	for pid in RIGHT_PAGES:
		(_parts[PAGES[pid]] as Control).visible = pid == id
	right_strip.set_current(id)


func _on_strip_tab(id: String) -> void:
	panel.toggle(id)
	strip.set_current(_tab)


func _on_right_tab(id: String) -> void:
	_show_right(id)


func _on_panel_state(s: int, p: String) -> void:
	if _relaying:
		return
	_update_inset()
	_tab = p if s != SlidePanel.State.CLOSED else ""
	strip.set_current(_tab)


func _move(c: Control, to: Control, index: int = -1) -> void:
	if c.get_parent() == null:
		to.add_child(c)
	elif c.get_parent() != to:
		c.reparent(to, false)
	if index >= 0:
		to.move_child(c, index)
