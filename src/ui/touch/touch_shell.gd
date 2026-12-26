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
##   Kit, Tools, Room, Mics, Tips) side by side.
##
## A phone has no Mics tab: its Room tab has a Room | Mics switch over the two
## panels (see show_mics).
##
## One box flips between a column and a row, so the 3D view keeps the same
## parent in every layout and is never taken out of the scene. Only the panels
## move. Everything sits inside `safe`, whose margins keep it clear of
## notches, rounded corners and the gesture bar.

signal layout_changed(layout: String, portrait: bool)
## How much of the 3D view the panel covers changed (see view_inset).
signal inset_changed(inset: Vector2)
## The open tab or page changed (see current_tab and shown_page).
signal tab_changed(id: String)

## Tab id -> the part that is its page.
const PAGES := {"parts": "catalog", "edit": "properties", "kit": "kit_tab", "tools": "tools_tab", "room": "room_tab", "mics": "mics_tab", "tips": "tips_tab"}
## The tabs of the tablet's right-hand column.
const RIGHT_PAGES := ["edit", "kit", "tools", "room", "mics", "tips"]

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
## ⟲ ⟳ ⧉ 🗑 floating over the 3D view while something is selected.
var actions := SelectionActions.new()

var _parts := {}
var _tab := "":
	set(v):
		if v != _tab:
			_tab = v
			tab_changed.emit(v)
var _relaying := false
var _outer := BoxContainer.new()   # vertical: phone upright and tablet; a row: phone sideways
var _column := VBoxContainer.new() # top bar over the body
var _body := HBoxContainer.new()   # [catalog] middle [right column]
var _middle := Control.new()       # the 3D view, with the phone's panel over it
var _right_col := VBoxContainer.new()
var _page_host := PanelContainer.new()
var _right_keyboard_gap := Control.new()  # tablet: room under the right column for the keyboard
var _stash := Control.new()        # parts the current layout doesn't show
var _room_page := VBoxContainer.new() # phone: the Room tab's page
var _switch := HBoxContainer.new()    # its Room | Mics buttons
var _mics_on := false                 # which of the two it shows
var _inset := Vector2.ZERO
var _app = null                    # main (setup): the selection and the camera
var _sel_box := AABB()             # world bounds of the selected pieces
var _sel_box_stale := true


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
	actions.visible = false
	_middle.add_child(actions)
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
	_right_keyboard_gap.name = "RightKeyboardGap"
	_right_keyboard_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_col.add_child(_right_keyboard_gap)
	_stash.name = "Stash"
	_stash.visible = false
	add_child(_stash)
	_stash.add_child(_right_col)
	panel.name = "Panel"
	panel.state_changed.connect(_on_panel_state)
	_stash.add_child(panel)
	_room_page.name = "RoomPage"
	_switch.name = "RoomMicsSwitch"
	_room_page.add_child(_switch)
	var group := ButtonGroup.new()
	for choice in [["Room", false], ["Mics", true]]:
		var b := Button.new()
		b.text = choice[0]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = LayoutRules.TOUCH_TARGET
		var mics: bool = choice[1]
		b.pressed.connect(func() -> void: _set_mics(mics))
		_switch.add_child(b)
	_stash.add_child(_room_page)
	_show_room_half()


## Takes the parts to arrange: "view_area", "catalog", "properties",
## "kit_tab", "tools_tab", "room_tab", "mics_tab", "tips_tab" and "top_bar".
## A page whose part isn't given is left out.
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
		if parts.has(PAGES[id]):
			_move(parts[PAGES[id]], _stash)


## Builds the real parts from the app's panels and toolbar, then takes them.
func setup(main: Control) -> void:
	var app = main
	var tb: Toolbar = app.toolbar
	var status: StatusBar = app.status_bar
	tb.file_menu.text = "☰"
	tb.file_menu.tooltip_text = "File"
	TouchIcons.apply(tb.undo_btn, "undo")  # ↶ ↷, drawn
	TouchIcons.apply(tb.redo_btn, "redo")
	tb.settings_menu.text = "⚙"
	tb.settings_menu.tooltip_text = "Settings"
	tb.mirror_btn.text = "Mirror kit"
	var bar := TopBar.new()
	bar.adopt(tb.file_menu, tb.undo_btn, tb.redo_btn, tb.view_menu, tb.settings_menu, status.warnings)
	status.set_short(true)
	status.set_stacked(true)
	status.parts_list.visible = false  # the Tools tab has it
	var kit := KitTab.new()
	var toggles: Array[Button] = [tb.floor_btn, tb.stage_btn, tb.outdoor_btn, tb.walls_btn, tb.in_btn, tb.cm_btn, tb.drummer_btn, tb.reach_btn]
	kit.adopt(toggles, status)
	kit.hold_place_of(tb.walls_btn)
	kit.build(app.store)
	kit.add_rug_requested.connect(func() -> void: app.properties.add_rug_requested.emit())
	var tools := ToolsTab.new()
	var buttons: Array[Button] = [tb.measure_btn, tb.mirror_btn, tb.screenshot_btn]
	tools.adopt(buttons)
	tools.parts_list_pressed.connect(func() -> void: app.open_parts_list())
	var inter: Interaction = app.interaction
	actions.turn.connect(func(deg: float) -> void: inter.rotate_selection(deg))
	actions.duplicate_pressed.connect(func() -> void: inter.duplicate_selection())
	actions.delete_pressed.connect(func() -> void: inter.delete_selection())
	_app = app
	app.selection_changed.connect(func(_ids: PackedStringArray) -> void: _sel_box_stale = true)
	(app.store as KitStore).changed.connect(func(_reason: String) -> void: _sel_box_stale = true)
	var props: PropertiesPanel = app.properties
	props.kit_when_empty = false
	var cat: CatalogPanel = app.catalog
	cat.set_touch(true)
	var room: RoomPanel = app.room_panel
	var mics: MicsPanel = app.mics_panel
	var tips: TipsPanel = app.tips_panel
	for sc: ScrollContainer in [props.scroll_container(), kit.scroll_container(), tools.scroll_container(), room.scroll_container(), mics.scroll_container(), tips.scroll_container()]:
		TouchScroll.new().attach(sc)
	setup_parts({
		"view_area": (app.view_container as Control).get_parent(),
		"catalog": cat,
		"properties": props,
		"kit_tab": kit,
		"tools_tab": tools,
		"room_tab": room,
		"mics_tab": mics,
		"tips_tab": tips,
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
	var tab_before := _tab
	var page_before := shown_page()
	_relaying = true
	if lay == LayoutRules.PHONE:
		_arrange_phone(port)
	else:
		_arrange_tablet()
	_relaying = false
	layout = lay
	portrait = port
	layout_changed.emit(layout, portrait)
	# A tab changed while arranging was told under the old layout: tell again.
	if _tab != tab_before or shown_page() != page_before:
		tab_changed.emit(_tab)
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


## The page on show: the open tab, but "mics" for a phone's Room tab switched
## to Mics.
func shown_page() -> String:
	return "mics" if layout == LayoutRules.PHONE and _tab == "room" and _mics_on else _tab


## Opens the Mics page: a tablet's tab, or a phone's Room tab switched to Mics.
func show_mics() -> void:
	if layout == LayoutRules.PHONE:
		_set_mics(true)
		open_tab("room")
	else:
		open_tab("mics")


func _set_mics(on: bool) -> void:
	var changed := on != _mics_on
	_mics_on = on
	_show_room_half()
	if changed and _tab == "room":
		tab_changed.emit(_tab)


## Shows the half of a phone's Room tab the switch is on, and presses it.
func _show_room_half() -> void:
	for i in _switch.get_child_count():
		(_switch.get_child(i) as Button).set_pressed_no_signal((i == 1) == _mics_on)
	for id in ["room", "mics"]:
		var c: Control = _parts.get(PAGES[id])
		if c != null and c.get_parent() == _room_page:
			c.visible = (id == "mics") == _mics_on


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


## Android's Back button or gesture: closes a menu or dialog, else cancels a
## drag or box select, else stops measuring, else closes the phone's panel,
## else saves and leaves.
func back() -> void:
	match BackRules.action(back_state()):
		"close_popup":
			var w := _top_popup()
			w.notification(NOTIFICATION_WM_CLOSE_REQUEST)
			if is_instance_valid(w) and w.visible:
				w.hide()
		"cancel_drag":
			if get_viewport().gui_is_dragging():
				get_viewport().gui_cancel_drag()
			if _app != null:
				(_app.interaction as Interaction).cancel_drag()
		"stop_measuring":
			var b: Button = _app.toolbar.measure_btn
			b.button_pressed = false
			b.pressed.emit()  # the toolbar turns the tool off on its press signal
		"close_panel":
			panel.close()
		"quit":
			if _app != null:
				(_app.autosave as Autosave).save_now()
			get_tree().quit()


## What Back has to deal with now (see BackRules).
func back_state() -> Dictionary:
	var busy := false
	var measuring := false
	if _app != null:
		busy = (_app.interaction as Interaction).busy()
		measuring = (_app.measure_tool as MeasureTool).active
	return {
		"popup_open": _top_popup() != null,
		"dragging": get_viewport().gui_is_dragging() or busy,
		"measuring": measuring,
		"panel_open": layout == LayoutRules.PHONE and panel.state != SlidePanel.State.CLOSED,
	}


## The front-most open menu or dialog, or null.
func _top_popup() -> Window:
	var open := get_viewport().get_embedded_subwindows()
	for i in range(open.size() - 1, -1, -1):
		var w: Window = open[i]
		if w.visible:
			return w
	return null


## How tall the on-screen keyboard is, in logical px (0: hidden, or a display
## with no on-screen keyboard, where asking would log a warning every frame).
static func keyboard_height() -> float:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	return DisplayServer.virtual_keyboard_get_height() / maxf(TouchMode.scale, 0.001)


## Makes room for the on-screen keyboard (`h` logical px, 0 when hidden): the
## phone's panel goes full height; a tablet's right column (Edit, Kit, Tools,
## Room, Mics, Tips) ends above the keyboard. Either way the field being edited
## scrolls into view.
func set_keyboard_height(h: float) -> void:
	h = maxf(h, 0.0)
	if layout == LayoutRules.PHONE:
		panel.set_keyboard_height(h)
		return
	var cover := 0.0
	if layout == LayoutRules.TABLET and h > 0.0 and is_inside_tree():
		# The keyboard rises from the screen's bottom edge; only the part of
		# it over the column needs room.
		var below := get_viewport_rect().size.y - _right_col.get_global_rect().end.y
		cover = maxf(0.0, h - maxf(below, 0.0))
	if is_equal_approx(cover, _right_keyboard_gap.custom_minimum_size.y):
		return
	_right_keyboard_gap.custom_minimum_size.y = cover
	if cover > 0.0:
		_show_right_focus()


## Once the column has its new height, scrolls the focused field into view.
func _show_right_focus() -> void:
	await get_tree().process_frame
	if is_inside_tree():
		SlidePanel.scroll_to_focus(_right_col)


## The view point the selection's buttons float above: the top centre of the
## selected pieces' bounds, or null when there are none or it is behind the
## camera.
static func anchor_for(cam: Camera3D, box: AABB) -> Variant:
	if box.size == Vector3.ZERO:
		return null
	var top := box.get_center()
	top.y = box.end.y
	if cam.is_position_behind(top):
		return null
	return cam.unproject_position(top)


func _process(_delta: float) -> void:
	if _app == null:
		return
	set_keyboard_height(keyboard_height())
	var ids: PackedStringArray = _app.selection
	# A full-height panel covers the whole view: nothing to float over.
	var covered := layout == LayoutRules.PHONE and not panel.side and panel.state == SlidePanel.State.FULL
	if ids.is_empty() or covered or layout == "":
		actions.visible = false
		return
	if _sel_box_stale:
		_sel_box = _selection_box(ids)
		_sel_box_stale = false
	var cam: Camera3D = _app.camera_rig.camera()
	var view := Rect2(Vector2.ZERO, Vector2(_middle.size.x - side_cover(), _middle.size.y))
	var avoid := Rect2()
	if layout == LayoutRules.PHONE and not panel.side and panel.visible:
		avoid = panel.get_rect()
	actions.size = actions.get_combined_minimum_size()
	actions.position = SelectionActions.place(anchor_for(cam, _sel_box), actions.size, view, avoid)
	actions.visible = true


func _selection_box(ids: PackedStringArray) -> AABB:
	var kv: KitView = _app.kit_view
	var box := AABB()
	var has := false
	for id in ids:
		var n := kv.node_for(id)
		if n == null or not n.visible:
			continue
		var b := kv.global_transform * MeshKit.aabb_of_node(n)
		if b.size == Vector3.ZERO:
			continue
		box = box.merge(b) if has else b
		has = true
	return box


func _arrange_phone(port: bool) -> void:
	_outer.vertical = port
	_right_keyboard_gap.custom_minimum_size.y = 0.0
	_move(_right_col, _stash)
	# A tablet's Mics or Room tab is the phone's Room tab, switched to match.
	if layout == LayoutRules.TABLET and _tab in ["room", "mics"]:
		_mics_on = _tab == "mics"
		_tab = "room"
	for id in PAGES:
		if not _parts.has(PAGES[id]):
			continue
		var c: Control = _parts[PAGES[id]]
		c.custom_minimum_size.x = 0
		if id == "room" or id == "mics":
			c.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_move(c, _room_page)
		elif not panel.has_page(id):
			panel.add_page(id, c)
	if not panel.has_page("room"):
		panel.add_page("room", _room_page)
	_show_room_half()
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
	var tab := "mics" if shown_page() == "mics" else _tab
	for id in PAGES:
		if panel.has_page(id):
			var page := panel.take_page(id)
			if page == _room_page:
				_stash.add_child(page)
	_move(panel, _stash)
	var cat: Control = _parts["catalog"]
	cat.custom_minimum_size.x = LayoutRules.CATALOG_WIDTH
	_move(cat, _body, 0)
	_right_col.custom_minimum_size.x = LayoutRules.RIGHT_PANEL_WIDTH
	_move(_right_col, _body)
	_body.move_child(_right_col, -1)
	for id in RIGHT_PAGES:
		if not _parts.has(PAGES[id]):
			continue
		var c: Control = _parts[PAGES[id]]
		c.custom_minimum_size.x = 0
		_move(c, _page_host)
	_show_right(tab if tab in RIGHT_PAGES else "edit")


func _show_right(id: String) -> void:
	_tab = id
	for pid in RIGHT_PAGES:
		if _parts.has(PAGES[pid]):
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
