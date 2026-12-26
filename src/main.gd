extends Control
## App shell. Toolbar on top, catalog left, the 3D view (a SubViewport with
## its own World3D holding StageView, RoomView, KitView and CameraRig) in the
## centre, properties, the Room tab and the Tips page right, status bar below,
## all driven by one KitStore.
## Command line (after `--`): --screenshot=<png> --kit=<starter> --view=<preset>
## --stage --walls (the room's walls on; --walls=tips also adds the pieces of
## the first two tips) --hoist (a tower, truss and chain hoist in front of
## the stage) --tips (opens the Tips page) --mics (opens the Mics
## page) --micup or --micup=basics (presses Mic up the kit at the start)
## --select=<part type>
## --drummer --reach --parts --measure=x1,y1,z1,x2,y2,z2 (metres) --smoke
## Quality for this run only (never saved): --quality=low (no effects)
## --detail=normal|high --effects=all|none|<comma list of AppSettings.EFFECTS>
## Touch (always on Android): --touch, --layout=phone|tablet|desktop,
## --ui-scale=<physical pixels per logical pixel>, --tab=<phone tab to open>,
## --screenshot-ui=<png> (the whole window once the panels have settled;
## --screenshot saves the whole window too), --expect-layout=<layout> (smoke)

signal selection_changed(ids: PackedStringArray)

const APP_NAME := "Drumkit Constructor & Arranger"
const MIN_WINDOW := Vector2i(1280, 720)
const TOAST_SECONDS := 3.5
const WARNING_DELAY := 0.15
## How far round the pointer (px) a piece must reach for a drop to stand
## under it rather than on the floor beyond it.
const DROP_SOLID_PX := 6.0

var store: KitStore
## Settings ▸ Quality, remembered on this computer.
var app_settings: AppSettings
var view_container: SubViewportContainer
var viewport: SubViewport
var stage_view: StageView
## The room's walls, ceiling and floor while the walls are on.
var room_view: RoomView
## High detail reflections around the kit.
var reflection_rig: ReflectionRig
var kit_view: KitView
var camera_rig: CameraRig
var toolbar: Toolbar
var catalog: CatalogPanel
var properties: PropertiesPanel
var room_panel: RoomPanel
var mics_panel: MicsPanel
var tips_panel: TipsPanel
## The desktop layout's right column: properties, the Room tab, the Mics page
## or the Tips page.
var right_panel: RightPanel
## What the Room tab shows; {} while it isn't shown or the walls are off.
var room_result: Dictionary
## Tip index -> the number of its outline in the 3D view.
var _tip_outlines := {}
## How many times the Room tab has worked the room out (the smoke run checks
## it is at most once a frame).
var room_refreshes := 0
## Set when the kit changed since the room was last worked out: a drag edits
## many times a frame, and the room is worked out once, at the frame's end.
var _room_due := false
## What the Tips page shows (TipsPanel.show_tips' input); {} while it isn't
## shown.
var tips_result: Dictionary
## How many times the Tips page has worked the tips out (the smoke run checks
## it is at most once a frame), and how many rounds of fixes it has finished.
var tips_refreshes := 0
var fix_rounds := 0
## As _room_due, for the tips.
var _tips_due := false
## As _room_due, for the Mics page.
var _mics_due := false
## What the Mics page was last given: [rows, summary].
var _mics_view := []
## How many times the Mics page has worked the input list out (the smoke run
## checks a hidden page doesn't).
var mics_refreshes := 0
## The kit's world and measure the shown tips come from.
var _tips_world := {}
var _tips_measured := {}
## What the Tips page was last given, as it shows it (_tips_view).
var _tips_view := []
## Moves on with every kit change and every refresh: a round of fixes for an
## older kit stops.
var _fix_round := 0
## Waits WARNING_DELAY after the tips change before their fixes are worked out.
var _fix_timer: Timer
var status_bar: StatusBar
var file_actions: FileActions
var autosave: Autosave
var interaction: Interaction
## The see-through copy of what a catalog drag would drop.
var drag_preview: DragPreview
var measure_tool: MeasureTool
var dimension_lines: DimensionLines
var parts_dialog: PartsListDialog
## The phone and tablet layouts; null in the desktop layout.
var touch_shell: TouchShell
var footprint := Rect2()
## The selected item ids (owned by Interaction).
var selection: PackedStringArray:
	get:
		return interaction.selection if interaction != null else PackedStringArray()
var args := {}
## The most recent toast text (the smoke run checks it).
var last_toast := ""

## Asks where a piece goes when there is more than one way (e.g. a tom on a
## bass drum: shell mount or hoop clamp).
var route_menu: PopupMenu
var _route_choices: Array = []
var _route_add := {}
## What the preview last showed: its inputs (type, piece, floor point) and result.
var _drag_key := ""
var _drag_result := {}
var _toast: PanelContainer
## The kit's planning warnings, recomputed 150 ms after the last change.
var warnings: Array = []
var _warn_timer: Timer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	Catalog.register_all()
	args = parse_args(OS.get_cmdline_user_args())
	if args.has("screenshot-ui") and not args.has("screenshot"):
		args["screenshot"] = args["screenshot-ui"]
	_load_settings()
	TouchMode.on = TouchMode.detect(args)
	if TouchMode.on:
		TouchMode.scale = LayoutRules.ui_scale(DisplayServer.screen_get_scale(), DisplayServer.screen_get_dpi(), float(args.get("ui-scale", 0)), OS.has_feature("android"))
		get_window().content_scale_factor = TouchMode.scale
		get_window().theme = UiTheme.build_touch()
	else:
		get_window().min_size = MIN_WINDOW
		get_window().theme = UiTheme.build()
	if OS.has_feature("mobile"):
		# Redraw only when something changes: saves battery and heat.
		OS.low_processor_usage_mode = true
	_build_layout()
	store = KitStore.new(_initial_doc())
	apply_start_args(store, args)
	if args.has("drummer") or args.has("reach"):
		store.doc["drummer"]["visible"] = true
		store.doc["drummer"]["show_reach"] = args.has("reach")
	apply_effects()
	# Bound first, so the handlers below see the kit's pieces already updated.
	kit_view.bind(store)
	store.changed.connect(_on_store_changed)
	store.notice.connect(show_toast)
	# A kit change mid-drag: the next pointer move shows a fresh preview.
	store.changed.connect(func(_r: String) -> void: _drag_key = "")
	# A refused edit leaves the kit as it was: put the fields back too.
	store.notice.connect(func(_t: String) -> void: properties.refresh.call_deferred())
	store.notice.connect(func(_t: String) -> void: room_panel.refresh.call_deferred())
	interaction = Interaction.new()
	interaction.name = "Interaction"
	add_child(interaction)
	interaction.setup(store, kit_view, camera_rig, view_container, viewport, view_container.get_parent())
	interaction.measure = measure_tool
	interaction.faded_surfaces = room_view.faded_surfaces
	toolbar.bind(store)
	properties.bind(store)
	room_panel.build(store)
	tips_panel.build(store)
	file_actions.bind(store)
	_wire()
	_setup_touch()
	_on_store_changed("load")
	refresh_warnings()
	status_bar.show_file("")
	autosave = Autosave.new()
	autosave.name = "Autosave"
	if args.has("smoke"):
		autosave.path = "user://smoke-autosave.drumkit.json"
	add_child(autosave)
	if not args.has("screenshot"):
		autosave.attach(store)
	await get_tree().process_frame
	# Before the view is framed, so that it takes in the mics and their stands.
	if args.has("micup"):
		mic_up(MicUp.BASICS if str(args["micup"]) == "basics" else MicUp.EVERY, false)
	set_view(String(args.get("view", "front")), true)
	if args.has("select"):
		for it in store.doc["items"]:
			if it["type"] == args["select"]:
				select(PackedStringArray([it["id"]]))
				break
	if args.has("measure"):
		var v := String(args["measure"]).split_floats(",")
		if v.size() == 6:
			measure_tool.click(Vector3(v[0], v[1], v[2]))
			measure_tool.click(Vector3(v[3], v[4], v[5]))
	if args.has("parts"):
		open_parts_list()
	if args.has("tab") and touch_shell != null:
		touch_shell.open_tab(str(args["tab"]))
	if args.has("tips"):
		if touch_shell != null:
			touch_shell.open_tab("tips")
		else:
			right_panel.show_page("tips")
	if args.has("room"):
		if touch_shell != null:
			touch_shell.open_tab("room")
		else:
			right_panel.show_page("room")
	if args.has("mics"):
		open_mics()
	if args.has("screenshot"):
		await _screenshot(args["screenshot"])
	elif args.has("smoke"):
		var runner: GDScript = load("res://tests/smoke/touch_smoke.gd" if TouchMode.on else "res://tests/smoke/smoke_runner.gd")
		# A runner that doesn't parse fails the run now, not at the timeout.
		var ok: bool = runner != null and runner.can_instantiate() and await runner.run(self)
		await quit_app(0 if ok else 1)


func touch_mode() -> bool:
	return TouchMode.on


## "desktop", "tablet" or "phone".
func layout_name() -> String:
	return touch_shell.layout if touch_shell != null else LayoutRules.DESKTOP


## Touch mode puts the panels in the phone or tablet layout, unless
## --layout=desktop asks for today's layout.
func _setup_touch() -> void:
	var forced := str(args.get("layout", ""))
	if not TouchMode.on or forced == LayoutRules.DESKTOP:
		return
	touch_shell = TouchShell.new()
	touch_shell.name = "TouchShell"
	touch_shell.forced = forced
	add_child(touch_shell)
	touch_shell.setup(self)
	touch_shell.tab_changed.connect(func(_id: String) -> void:
		refresh_room()
		refresh_mics()
		refresh_tips())
	get_node("Layout").visible = false
	touch_shell.on_cancel_drag = func() -> void:
		if get_viewport().gui_is_dragging():
			get_viewport().gui_cancel_drag()
		interaction.cancel_drag()
	# Keep the kit in the part of the view the phone's panel leaves free.
	touch_shell.inset_changed.connect(func(v: Vector2) -> void: camera_rig.set_inset(v))
	get_tree().root.size_changed.connect(touch_shell.relayout)
	touch_shell.relayout()


## Frames a script run lets pass before it quits (see quit_app).
const SETTLE_FRAMES := 30


## Quits from a script run (screenshot, smoke). With a reflection probe in
## the scene, shutting the engine down in its first frames can leave the
## process hanging, so the probe is released and the app runs at least
## SETTLE_FRAMES frames before it quits. Closing the window is not affected.
func quit_app(code: int) -> void:
	if reflection_rig != null:
		reflection_rig.queue_free()
		reflection_rig = null
	await get_tree().process_frame
	while Engine.get_process_frames() < SETTLE_FRAMES:
		await get_tree().process_frame
	get_tree().quit(code)


## Smoke and screenshot runs never read or write the user's settings file.
func _load_settings() -> void:
	app_settings = AppSettings.new()
	if args.has("smoke") or args.has("screenshot"):
		app_settings.path = "user://smoke-settings.cfg"
		app_settings.read_only = true
	else:
		app_settings.load_file()
	app_settings.apply_args(args)
	Detail.set_level(str(app_settings.get_value("detail")))


func _on_setting_changed(key: String) -> void:
	if key == "detail":
		set_detail(str(app_settings.get_value("detail")))
	else:
		apply_effects()


## Applies the effect switches to the 3D view.
func apply_effects() -> void:
	stage_view.apply_effects(app_settings.effects(), RenderingServer.get_current_rendering_method(), viewport)
	_sync_reflections()


## Reflections are a High detail feature; Live reflections re-render them every frame.
func _sync_reflections() -> void:
	reflection_rig.set_enabled(Detail.high())
	reflection_rig.set_live(Detail.high() and stage_view.live_reflections)


## Shows the kit's surroundings: the floor, the stage or the field, the
## room's walls when they are on, and what metal reflects there.
func _apply_environment() -> void:
	var env: Dictionary = store.doc["environment"]
	stage_view.apply(env)
	stage_view.set_walls(RoomGeometry.enabled(env), env["mode"])
	room_view.apply(env)
	_fade_room(camera_rig.camera().global_position)
	reflection_rig.set_surroundings(stage_view.mode(), stage_view.spot_positions(), env)


var _detail_requests := 0


## Switches model detail: every piece is rebuilt in place; the kit, undo
## history, selection and camera are untouched. The first switch to High
## detail makes its texture maps first, saying so in the status bar; a newer
## switch made meanwhile wins.
func set_detail(level: String) -> void:
	_detail_requests += 1
	var request := _detail_requests
	if level == Detail.HIGH and not SurfaceMaps.is_ready():
		show_activity("Preparing high detail…")
		for i in 2:  # let the message paint before the work starts
			await get_tree().process_frame
		if request != _detail_requests:
			return
		SurfaceMaps.generate_all()
	if level == Detail.HIGH and TouchMode.on:
		# A phone takes a moment to rebuild every piece: say so first.
		show_activity(BUILDING_HIGH)
		for i in 2:
			await get_tree().process_frame
		if request != _detail_requests:
			return
	Detail.set_level(level)
	kit_view.rebuild_all()
	_apply_environment()
	_sync_reflections()
	reflection_rig.request_refresh()
	show_activity("")
	if last_toast == BUILDING_HIGH:
		hide_toast()


const BUILDING_HIGH := "Building High detail…"


## What the app is busy with, in the status bar; in touch mode as a toast too.
## "" clears the status bar.
func show_activity(text: String) -> void:
	status_bar.show_activity(text)
	if TouchMode.on and text != "":
		show_toast(text)


## The shot flags set the kit up through its rules (so a stage comes with
## its hall, and sync lays it out), before the run starts: the run can't undo
## them. --stage or --outdoor picks the setting; --wings and --canopy turn
## those on, before --build=decks makes the stage your own; --day is the
## time of day outdoors. --walls=tips then adds the pieces of the first two
## tips that have one, so a picture can show panels. --hoist puts up a truss
## tower in front of the stage's left corner, a 3 m truss in its sleeve and
## a chain hoist on it (_put_up_a_hoist).
static func apply_start_args(kit: KitStore, run_args: Dictionary) -> void:
	if not ["stage", "outdoor", "walls", "wings", "canopy", "build", "day", "hoist"].any(func(k: String) -> bool: return run_args.has(k)):
		return
	if run_args.has("stage"):
		kit.set_setting("environment.mode", "stage")
	if run_args.has("outdoor"):
		kit.set_setting("environment.mode", "outdoor")
	if run_args.has("wings"):
		kit.set_setting("environment.stage.wings", true)
	if run_args.has("canopy"):
		kit.set_setting("environment.stage.canopy", true)
	if str(run_args.get("build", "")) in ["auto", "decks"]:
		kit.set_setting("environment.stage.build", str(run_args["build"]))
	if run_args.has("day"):
		kit.set_setting("environment.outdoor.time", "day")
	if run_args.has("walls"):
		kit.set_setting("environment.room.enabled", true)
		if str(run_args["walls"]) == "tips":
			var specs := []
			for tip in RoomAnalysis.compute(kit.doc, KitWorld.compute(kit.doc)).get("tips", []):
				if not tip["add"].is_empty() and specs.size() < 2:
					specs.append(tip["add"])
			if not specs.is_empty():
				kit.add_items(specs, {}, false)
	if run_args.has("hoist"):
		_put_up_a_hoist(kit)
	kit.load_doc(kit.doc)


## For --hoist: a 4 m truss tower 1 m left of the stage and 0.5 m in front
## of it, a 3 m truss 2.2 m up running back from it with its end in the
## tower's sleeve (as StageSnap puts it), and a chain hoist in the middle of
## the truss: in the side view, beside the kit.
static func _put_up_a_hoist(kit: KitStore) -> void:
	var stage: Dictionary = kit.doc["environment"]["stage"]
	var x := -float(stage["width"]) * 0.5 - 1.0
	var z := -float(stage["depth"]) * 0.5 - 0.5
	if kit.add_item("truss_tower", KitDoc.floor_placement(x, z), {"height": 4.0}) == "":
		return
	var t := PartRegistry.get_type("box_truss")
	var item := {"id": "", "type": "box_truss", "params": t.defaults().merged({"length": "3", "trim": 2.2}, true),
		"placement": KitDoc.floor_placement(x, z + 1.8, 90.0), "locked": false}
	var r := StageSnap.snap(kit.doc, item, x, z + 1.8, 90.0)
	var truss := kit.add_item("box_truss", KitDoc.floor_placement(r["x"], r["z"], r["rot_y"]), r["params"])
	if truss != "":
		kit.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5))


static func parse_args(user_args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in user_args:
		if not a.begins_with("--"):
			continue
		var kv := a.substr(2).split("=", true, 1)
		out[kv[0]] = kv[1].trim_prefix("\"").trim_suffix("\"") if kv.size() > 1 else true
	return out


## A named starter for scripted runs; otherwise the autosave, or the rock kit
## on first launch.
func _initial_doc() -> Dictionary:
	if args.has("kit") or args.has("screenshot") or args.has("smoke"):
		var kit := String(args.get("kit", "Rock 5-piece"))
		return StarterKits.build(kit if StarterKits.names().has(kit) else "Rock 5-piece")
	var saved := Autosave.restore()
	return saved if not saved.is_empty() else StarterKits.build("Rock 5-piece")


# --- layout --------------------------------------------------------------

func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 0)
	add_child(layout)
	toolbar = Toolbar.new()
	layout.add_child(toolbar)
	var middle := HBoxContainer.new()
	middle.name = "Middle"
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 0)
	layout.add_child(middle)
	catalog = CatalogPanel.new()
	middle.add_child(catalog)
	var area := Control.new()
	area.name = "ViewArea"
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.clip_contents = true
	middle.add_child(area)
	_build_view(area)
	_build_toast(area)
	properties = PropertiesPanel.new()
	room_panel = RoomPanel.new()
	mics_panel = MicsPanel.new()
	tips_panel = TipsPanel.new()
	right_panel = RightPanel.new()
	middle.add_child(right_panel)
	right_panel.setup({"edit": properties, "room": room_panel, "mics": mics_panel, "tips": tips_panel})
	status_bar = StatusBar.new()
	layout.add_child(status_bar)
	file_actions = FileActions.new()
	file_actions.name = "FileActions"
	add_child(file_actions)


func _build_view(area: Control) -> void:
	view_container = SubViewportContainer.new()
	view_container.name = "View"
	view_container.stretch = true
	view_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_container.mouse_filter = Control.MOUSE_FILTER_STOP
	view_container.set_drag_forwarding(Callable(), _can_drop, _drop)
	# Drops land on the container itself, not on the 3D scene inside it.
	view_container.mouse_target = true
	area.add_child(view_container)
	viewport = SubViewport.new()
	viewport.name = "Viewport"
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	view_container.add_child(viewport)
	stage_view = StageView.new()
	viewport.add_child(stage_view)
	room_view = RoomView.new()
	viewport.add_child(room_view)
	reflection_rig = ReflectionRig.new()
	viewport.add_child(reflection_rig)
	kit_view = KitView.new()
	kit_view.name = "KitView"
	viewport.add_child(kit_view)
	camera_rig = CameraRig.new()
	viewport.add_child(camera_rig)
	camera_rig.camera().current = true
	measure_tool = MeasureTool.new()
	viewport.add_child(measure_tool)
	drag_preview = DragPreview.new()
	viewport.add_child(drag_preview)
	if TouchMode.on:
		TouchMode.keep_render_scale(view_container, viewport)
	dimension_lines = DimensionLines.new()
	dimension_lines.visible = false
	viewport.add_child(dimension_lines)


func _build_toast(area: Control) -> void:
	_toast = PanelContainer.new()
	_toast.name = "Toast"
	_toast.theme_type_variation = "ToastPanel"
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	_toast_label = Label.new()
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_child(_toast_label)
	area.add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	route_menu = PopupMenu.new()
	route_menu.name = "RouteMenu"
	route_menu.id_pressed.connect(choose_route)
	add_child(route_menu)


func _wire() -> void:
	catalog.add_requested.connect(func(type_id: String) -> void: add_part(type_id, view_centre_on_floor()))
	catalog.starter_requested.connect(load_starter)
	properties.select_requested.connect(select)
	properties.toast_requested.connect(show_toast)
	properties.add_rug_requested.connect(func() -> void: add_part("drum_rug", Vector2(0, -0.2)))
	right_panel.page_changed.connect(func(_id: String) -> void:
		refresh_room()
		refresh_mics()
		refresh_tips())
	room_panel.show_spot_requested.connect(show_tip_spot)
	room_panel.add_requested.connect(add_room_piece)
	room_panel.mics_requested.connect(open_mics)
	room_panel.fix_requested.connect(apply_room_fix)
	mics_panel.mic_up_requested.connect(mic_up)
	mics_panel.row_pressed.connect(edit_piece)
	tips_panel.show_requested.connect(show_tip_piece)
	tips_panel.fix_requested.connect(apply_tip_fix)
	file_actions.toast_requested.connect(show_toast)
	file_actions.path_changed.connect(func(p: String) -> void: status_bar.show_file(p))
	interaction.selection_changed.connect(_on_selection_changed)
	interaction.toast_requested.connect(show_toast)
	interaction.view_requested.connect(func(preset: String) -> void: set_view(preset))
	toolbar.view_requested.connect(func(preset: String) -> void: set_view(preset))
	toolbar.settings_menu.bind(app_settings)
	app_settings.changed.connect(_on_setting_changed)
	toolbar.file_action.connect(_on_file_action)
	toolbar.measure_toggled.connect(func(on: bool) -> void:
		measure_tool.set_active(on)
		if on:
			show_toast("Tap two points to measure between them. Back clears." if TouchMode.on else "Click two points to measure between them. Esc clears."))
	toolbar.screenshot_requested.connect(take_screenshot)
	status_bar.parts_list_pressed.connect(open_parts_list)
	parts_dialog = PartsListDialog.new()
	parts_dialog.toast_requested.connect(show_toast)
	add_child(parts_dialog)
	status_bar.warning_chosen.connect(select)
	_warn_timer = Timer.new()
	_warn_timer.name = "WarningTimer"
	_warn_timer.one_shot = true
	_warn_timer.wait_time = WARNING_DELAY
	_warn_timer.timeout.connect(refresh_warnings)
	add_child(_warn_timer)
	_fix_timer = Timer.new()
	_fix_timer.name = "FixTimer"
	_fix_timer.one_shot = true
	_fix_timer.wait_time = WARNING_DELAY
	_fix_timer.timeout.connect(_work_out_fixes)
	add_child(_fix_timer)


func _on_file_action(action: String) -> void:
	match action:
		"new":
			file_actions.new_kit()
			select(PackedStringArray())
		"open":
			file_actions.open_dialog()
		"save":
			file_actions.save()
		"save_as":
			file_actions.save_as_dialog()
		"export_parts":
			open_parts_list()


# --- store and selection -------------------------------------------------

func _on_store_changed(reason: String) -> void:
	if reason in ["settings", "load", "undo", "redo"]:
		_apply_environment()
	else:
		# A deck moved Deck by deck moves the skirt, the front edge and the
		# pad, and past a hall's wall the hall widens round it: the room, and
		# what metal reflects of it, are drawn again round the hall.
		var env: Dictionary = store.doc["environment"]
		stage_view.follow_surface(env)
		if room_view.follow(env):
			_fade_room(camera_rig.camera().global_position)
			reflection_rig.set_surroundings(stage_view.mode(), stage_view.spot_positions(), env)
	reflection_rig.fit(kit_view.items_box())
	reflection_rig.request_refresh()
	# A deck a stage slider took away hands the selection to one left
	# (Interaction.kept_after), so the stage's settings page stays up; a
	# kit loaded starts with nothing selected.
	var kept := interaction.kept(reason)
	if kept != selection:
		select(kept)
	toolbar.refresh()
	properties.refresh()
	room_panel.refresh()
	_queue_room()
	_drop_fixes()
	_queue_tips()
	# Mic up's own line goes up after its change, so it outlasts this.
	mics_panel.show_result("")
	_queue_mics()
	catalog.set_room_shown(RoomGeometry.enabled(store.doc["environment"]))
	catalog.set_stage_shown(Setting.has_stage(store.doc["environment"]))
	catalog.set_stage_build(str(store.doc["environment"]["stage"]["build"]))
	status_bar.show_doc(store.doc)
	if _warn_timer != null:
		_warn_timer.start()
	get_window().title = "%s — %s" % [store.doc["name"], APP_NAME]


## Whether the Room tab is the page or tab on show.
func room_shown() -> bool:
	if touch_shell != null:
		return touch_shell.shown_page() == "room"
	return right_panel.current() == "room"


## Works the room out at the end of this frame, once however many edits
## come before it (deferred calls run before the frame is drawn).
func _queue_room() -> void:
	if not _room_due:
		_room_due = true
		_refresh_room_if_due.call_deferred()


func _refresh_room_if_due() -> void:
	if _room_due:
		refresh_room()


## While the sound is worked out (the walls on, or outdoors) and the Room
## tab is shown, works out the room's acoustics or the outdoor sound, shows
## them there and outlines the tips' spots in the 3D view. Otherwise the
## outlines go. A page or tab change calls it at once.
func refresh_room() -> void:
	_room_due = false
	_tip_outlines = {}
	if not Setting.sound(store.doc["environment"]) or not room_shown():
		room_result = {}
		room_view.show_spots([])
		return
	room_result = RoomAnalysis.compute(store.doc, kit_view.latest_world())
	room_refreshes += 1
	room_panel.show_results(room_result)
	var outlines := RoomPanel.outline_spots(room_result["tips"])
	_tip_outlines = outlines["outline_of"]
	room_view.show_spots(outlines["spots"])


## Turns the camera to tip `index`'s spot and highlights its outline.
func show_tip_spot(index: int) -> void:
	if not _tip_outlines.has(index):
		return
	var view := RoomPanel.spot_view(store.doc["environment"], room_result["tips"][index]["spot"])
	camera_rig.look_at_spot(view["point"], view["normal"], view["distance"])
	room_view.highlight_spot(_tip_outlines[index])


# --- mics ----------------------------------------------------------------

## Whether the Mics page or tab is the one on show.
func mics_shown() -> bool:
	if touch_shell != null:
		return touch_shell.shown_page() == "mics"
	return right_panel.current() == "mics"


## Works the input list out at the end of this frame, once however many edits
## come before it (as _queue_room).
func _queue_mics() -> void:
	if not _mics_due:
		_mics_due = true
		_refresh_mics_if_due.call_deferred()


func _refresh_mics_if_due() -> void:
	if _mics_due:
		refresh_mics()


## While the Mics page is shown, works out the input list and shows it, unless
## that is what it already shows: a press held across a rebuild of the rows
## would be lost. A page or tab change calls it at once.
func refresh_mics() -> void:
	_mics_due = false
	if not mics_shown():
		return
	mics_refreshes += 1
	var view := [InputList.rows(store.doc, kit_view.latest_world()), InputList.summary(store.doc)]
	if view == _mics_view:
		return
	_mics_view = view
	mics_panel.show_inputs(view[0], view[1])


## Mics up the kit as one undo step and says what it did. The list follows
## from the kit's change.
func mic_up(choice: String, vocal: bool) -> void:
	var r := MicUp.run(store, kit_view.latest_world(), choice, vocal)
	mics_panel.show_result(r["message"])


func open_mics() -> void:
	if touch_shell != null:
		touch_shell.show_mics()
	else:
		right_panel.show_page("mics")


## Selects piece `id` and opens it in Edit.
func edit_piece(id: String) -> void:
	if KitDoc.index_of(store.doc, id) < 0:
		return
	select(PackedStringArray([id]))
	if touch_shell != null:
		touch_shell.open_tab("edit")
	else:
		right_panel.show_page("edit")


# --- arrangement tips ----------------------------------------------------

## Whether the Tips page or tab is the one on show.
func tips_shown() -> bool:
	if touch_shell != null:
		return touch_shell.current_tab() == "tips"
	return right_panel.current() == "tips"


## Works the tips out at the end of this frame, once however many edits come
## before it (as _queue_room).
func _queue_tips() -> void:
	if not _tips_due:
		_tips_due = true
		_refresh_tips_if_due.call_deferred()


func _refresh_tips_if_due() -> void:
	if _tips_due:
		refresh_tips()


## While the Tips page is shown, measures the kit and shows its tips, the
## room tip last, and how often each piece is played; the fixes come after
## the warnings' pause (_work_out_fixes). The tip highlight goes when no tip
## names its pieces any more (a Fix took the tip away), or when the page is
## not shown. A page or tab change calls it at once.
func refresh_tips() -> void:
	_tips_due = false
	_drop_fixes()
	if not tips_shown():
		tips_result = {}
		_tips_world = {}
		_tips_measured = {}
		if not kit_view.highlighted("tip").is_empty():
			kit_view.set_highlight(PackedStringArray(), "tip")
		return
	tips_refreshes += 1
	var world := kit_view.latest_world()
	var measured := Arrangement.measure(store.doc, world)
	var tips: Array[Dictionary] = []
	var pieces: Array
	if measured.is_empty():
		pieces = _pieces_in_kit_order(world)
	else:
		tips = Arrangement.tips(store.doc, world, measured)
		var room := ArrangementRoom.tip(store.doc, world, measured)
		if not room.is_empty():
			tips.append(room)
		pieces = Arrangement.pieces_in_order(measured)
	_tips_world = world
	_tips_measured = measured
	var lit := kit_view.highlighted("tip")
	if not lit.is_empty() and not tips.any(func(t: Dictionary) -> bool: return t["ids"] == lit):
		kit_view.set_highlight(PackedStringArray(), "tip")
	# Every Fix, the room tip's too, waits for the round, so they all come in
	# together.
	for tip in tips:
		tip["fix"] = []
	var effort := Arrangement.effort(measured)
	tips_result = {"has_body": not measured.is_empty(), "effort": effort, "after": -1.0, "tips": tips, "pieces": pieces}
	if tips.is_empty():
		# Nothing to work out.
		tips_result["after"] = effort
		fix_rounds += 1
	else:
		_fix_timer.start()
	_show_tips()


## Stops the round of fixes in progress: the kit it was for has changed.
func _drop_fixes() -> void:
	_fix_round += 1
	if _fix_timer != null:
		_fix_timer.stop()


## The playable pieces in kit order, for the list on the Tips page of a kit
## with no throne (no zones to sort them by).
func _pieces_in_kit_order(world: Dictionary) -> Array:
	var out := []
	var units: String = store.doc.get("units", "in")
	for it in store.doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t != null and Importance.playable(it["type"]) and not (world["orphans"] as PackedStringArray).has(it["id"]):
			out.append({"id": it["id"], "label": t.parts_label(it["params"], units), "importance": Importance.of(store.doc, it)})
	return out


## Works out each shown tip's fix, one tip a frame so that no frame stalls
## (deferred calls made from a deferred call run in the same frame, so it
## waits for the next frame instead), then the effort after all of them on
## its own frame, and shows them all. Locked tips get none; the room tip's
## is its changes, if the store passes them. A kit change or another refresh
## stops it.
func _work_out_fixes() -> void:
	var round_ := _fix_round
	var tips: Array = tips_result["tips"]
	var fixes := []
	fixes.resize(tips.size())
	fixes.fill([])
	for i in tips.size():
		var tip: Dictionary = tips[i]
		if tip.get("locked", false):
			continue
		await get_tree().process_frame
		if round_ != _fix_round:
			return
		# Only pieces still in the kit: find() can't work on a deleted one.
		if Array(tip["ids"]).all(func(id: String) -> bool: return KitDoc.index_of(store.doc, id) >= 0):
			fixes[i] = ArrangementFix.find(store, _tips_world, _tips_measured, tip)
	await get_tree().process_frame
	if round_ != _fix_round:
		return
	for i in tips.size():
		tips[i]["fix"] = fixes[i]
	tips_result["after"] = ArrangementFix.effort_after(store, tips)
	fix_rounds += 1
	_show_tips()


## Shows tips_result on the Tips page, unless that is what it already shows:
## the page rebuilds its tip buttons each time, and a press held across a
## rebuild would be lost.
func _show_tips() -> void:
	var view := _tips_view_of(tips_result)
	if view == _tips_view:
		return
	_tips_view = view
	tips_panel.show_tips(tips_result)


## What the Tips page shows of `r`.
static func _tips_view_of(r: Dictionary) -> Array:
	var rows := []
	for tip in r["tips"]:
		rows.append([tip["text"], tip.get("locked", false), tip["ids"].is_empty(), tip["fix"].is_empty()])
	return [r["has_body"], TipsPanel.effort_line(r["effort"], r["after"]), rows, r["pieces"]]


## Turns the camera to tip `index`'s piece, from the drummer's side, and
## highlights it. A swap highlights both pieces and turns to the more played
## one, its second.
func show_tip_piece(index: int) -> void:
	var tips: Array = tips_result.get("tips", [])
	if index < 0 or index >= tips.size() or tips[index]["ids"].is_empty():
		return
	var ids: PackedStringArray = tips[index]["ids"]
	var e := Arrangement.entry(_tips_measured, ids[ids.size() - 1])
	if e.is_empty():
		return
	var centre: Vector3 = e["centre"]
	var eye: Vector3 = _tips_measured["body"]["eye"]
	var toward := Vector3(eye.x - centre.x, 0.0, eye.z - centre.z).normalized()
	toward.y = 0.6
	camera_rig.look_at_spot(centre, toward.normalized(), 1.6)
	kit_view.set_highlight(ids, "tip")


## Makes tip `index`'s fix as one undo step. When the kit no longer allows it
## nothing changes: a toast says so and the tips are worked out again.
func apply_tip_fix(index: int) -> void:
	var tips: Array = tips_result.get("tips", [])
	if index < 0 or index >= tips.size() or tips[index]["fix"].is_empty():
		return
	if store.apply_changes(tips[index]["fix"]) != "":
		show_toast(Arrangement.STALE_FIX)
		refresh_tips()


## Makes a Room tab tip's changes (an outdoor back wall swapped for a drape)
## as one undo step; the kit's change works the sound out again, and the tip
## goes. When the kit no longer allows them nothing changes, and a toast says
## why.
func apply_room_fix(changes: Array) -> void:
	var refused := store.apply_changes(changes)
	if refused != "":
		show_toast(refused)


## Adds a tip's piece where the tip says, and selects it. A refusal shows as
## a toast (the store's notice).
func add_room_piece(spec: Dictionary) -> void:
	var ids := store.add_items([spec.duplicate(true)], {}, false)
	if ids.size() > 0:
		select(PackedStringArray([ids[0]]))
		show_if_faded(ids[0])


## Turns the camera to room piece `id` when it went where the camera can't
## see it: on a wall or the ceiling faded out of the camera's way, or in a
## corner whose two walls both are. Other pieces stay as they are.
func show_if_faded(id: String) -> void:
	var it := KitDoc.find_item(store.doc, id)
	if not RoomPieces.is_room_piece(it):
		return
	var faded := room_view.faded_surfaces()
	var p: Dictionary = it["placement"]
	var spot := {}
	if p["kind"] == "surface" and faded.has(p["surface"]):
		spot = {"surface": p["surface"], "u": p["u"], "v": p["v"]}
	elif p["kind"] == "corner" and Array(RoomGeometry.corner_walls(p["corner"])).all(func(w: String) -> bool: return faded.has(w)):
		spot = {"corner": p["corner"]}
	if spot.is_empty():
		return
	var view := RoomPanel.spot_view(store.doc["environment"], spot)
	camera_rig.look_at_spot(view["point"], view["normal"], view["distance"])


## Recomputes the warnings and the footprint now and shows them: warnings in
## the status bar, the properties panel and as a tint on the pieces they name;
## the footprint in the status bar and as the top view's dimension lines.
func refresh_warnings() -> void:
	if _warn_timer != null:
		_warn_timer.stop()
	var world := KitWorld.compute(store.doc)
	footprint = Footprint.compute(store.doc, world)
	status_bar.show_footprint(Footprint.label(footprint, store.doc["units"]))
	dimension_lines.show_rect(footprint, store.doc["units"])
	measure_tool.set_units(store.doc["units"])
	warnings = KitWarnings.compute(store.doc, world)
	status_bar.show_warning_list(warnings)
	properties.set_warnings(warnings)
	kit_view.set_highlight(KitWarnings.ids_of(warnings), "warning")


func _process(_delta: float) -> void:
	if dimension_lines != null:
		dimension_lines.visible = camera_rig.ortho
	if room_view != null and RoomGeometry.enabled(store.doc["environment"]):
		_fade_room(camera_rig.camera().global_position)
	if drag_preview != null and drag_preview.visible and (not get_viewport().gui_is_dragging() or not view_container.get_global_rect().has_point(get_global_mouse_position())):
		end_drag_preview()


## Fades the walls and ceiling out of the camera's way, and the panels on them.
func _fade_room(camera_pos: Vector3) -> void:
	room_view.update_fade(camera_pos)
	kit_view.set_faded_surfaces(room_view.faded_surfaces())


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN and touch_shell != null and touch_shell.layout == LayoutRules.PHONE:
		# The phone's panel slides away so the whole view takes the drop.
		var data: Variant = get_viewport().gui_get_drag_data()
		if data is Dictionary and data.get("kind", "") == CatalogPanel.DRAG_KIND:
			touch_shell.panel.hide_for_drag()
	elif what == NOTIFICATION_DRAG_END:
		end_drag_preview()
		if touch_shell != null:
			touch_shell.panel.restore_after_drag()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and touch_shell != null:
		touch_shell.back()


## Esc cancels a drag from the catalog (Godot doesn't on its own).
func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and k.keycode == KEY_ESCAPE and get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
		get_viewport().set_input_as_handled()


func open_parts_list() -> void:
	parts_dialog.show_for(store.doc)


## Writes the parts list as CSV without asking (scripted runs).
func export_parts_csv(path: String) -> Error:
	parts_dialog.fill(store.doc)
	return parts_dialog.save_csv(path)


## The 3D view rendered at `scale` times its size for one frame, without
## selection or warning highlights.
func capture_view(scale: int = 2) -> Image:
	var saved := {}
	for k in KitView.KINDS:
		saved[k] = kit_view.highlighted(k)
	kit_view.set_highlight(PackedStringArray(), "")
	var ring_was := interaction.ring.visible
	interaction.ring.visible = false
	# Framed as with no panel open: a panel's inset is for the screen only.
	var inset_goal := camera_rig.inset_goal
	camera_rig.set_inset(Vector2.ZERO, true)
	var size := viewport.size
	view_container.stretch = false
	viewport.size = size * scale
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	viewport.size = size
	view_container.stretch = true
	interaction.ring.visible = ring_was
	camera_rig.set_inset(inset_goal, true)
	for k in saved:
		kit_view.set_highlight(saved[k], k)
	return img


## Renders the view at twice its size and asks where to save the PNG.
func take_screenshot() -> void:
	var img: Image = await capture_view(2)
	FileActions.export_dialog(self, "Save screenshot", "*.png ; PNG image", FileActions.safe_name(store.doc["name"]) + ".png", func(path: String) -> void:
		# Encoded in memory and written with FileAccess: Image.save_png can't
		# write to an Android picker URI.
		var p := FilePaths.with_extension(path, ".png")
		var err := FilePaths.write_bytes(p, img.save_png_to_buffer())
		show_toast("Saved %s." % FilePaths.display_name(p) if err == OK else "Couldn't save the screenshot (%s)." % error_string(err)))


func select(ids: PackedStringArray) -> void:
	interaction.select(ids)


func _on_selection_changed(ids: PackedStringArray) -> void:
	kit_view.set_highlight(ids, "selected")
	properties.show_selection(ids)
	selection_changed.emit(ids)


## Adds a part from the catalog at a floor point, onto the selected piece if
## it fits there, moved aside to the nearest clear spot when something is in
## the way. When it can go on in more than one way and no `route` is given, a
## menu asks first. A refusal shows as a toast. A part dragged into the view
## goes through drop_part() instead.
func add_part(type_id: String, at: Vector2, route: String = "") -> void:
	var sel := selection[0] if selection.size() == 1 else ""
	if route == "":
		var choices := PlanAdd.routes(store.doc, type_id, sel)
		if choices.size() > 1:
			_ask_route(type_id, at, choices)
			return
	var plan := PlanAdd.plan(store.doc, type_id, sel, at, "multi_clamp", route, {}, room_view.faded_surfaces())
	if plan.has("error"):
		show_toast(plan["error"])
		return
	# A stage piece goes to the first spot by the decks the store takes
	# (DropPlan.click_specs).
	var ids := store.add_items(DropPlan.click_specs(store, plan["specs"], plan.get("updates", {})), plan.get("updates", {}), true)
	if ids.size() > 0:
		select(PackedStringArray([ids[ids.size() - 1]]))
		show_if_faded(ids[ids.size() - 1])


## `target` is set for a drop: the piece it was dropped on ("" for the floor).
func _ask_route(type_id: String, at: Vector2, choices: Array, target: Variant = null) -> void:
	var t := PartRegistry.get_type(type_id)
	_route_choices = choices
	_route_add = {"type": type_id, "at": at}
	if target != null:
		_route_add["target"] = target
	route_menu.clear()
	route_menu.add_separator("Where should the %s go?" % (t.name.to_lower() if t != null else "piece"))
	for i in choices.size():
		route_menu.add_item(choices[i]["label"], i)
	route_menu.reset_size()
	route_menu.position = Vector2i(get_viewport().get_mouse_position()) + Vector2i(8, 8)
	route_menu.popup()


## Picks choice `index` of the open route menu (also used by the smoke run).
func choose_route(index: int) -> void:
	route_menu.hide()
	if index < 0 or index >= _route_choices.size() or _route_add.is_empty():
		return
	var add := _route_add
	_route_add = {}
	if add.has("target"):
		_drop_planned(add["type"], add["target"], add["at"], _route_choices[index]["id"])
	else:
		add_part(add["type"], add["at"], _route_choices[index]["id"])


## Loads a starter kit, asking first when the current kit has pieces.
func load_starter(kit_name: String) -> void:
	if store.doc["items"].is_empty():
		apply_starter(kit_name)
		return
	var d := ConfirmationDialog.new()
	d.title = "Load %s" % kit_name
	d.dialog_text = "Replace the current kit? (You can undo this.)"
	d.ok_button_text = "Replace"
	d.confirmed.connect(func() -> void:
		apply_starter(kit_name)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()


## Swaps in a starter's pieces and name; units, environment and drummer
## settings stay as they are, and so do the room's panels and traps and the
## stage's pieces (KitStore.with_starter). One undo step. The starter is a
## new kit, so the open file is forgotten and Save asks where to save it.
func apply_starter(kit_name: String) -> void:
	store.replace_doc(KitStore.with_starter(store.doc, StarterKits.build(kit_name)))
	file_actions.forget_path()
	select(PackedStringArray())
	set_view(camera_rig.preset if camera_rig.preset != "" else "front")


func show_toast(text: String) -> void:
	last_toast = text
	_toast_label.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	_place_toast()
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_SECONDS)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)


func hide_toast() -> void:
	if _toast_tween != null:
		_toast_tween.kill()
	_toast.visible = false


## Desktop: centred near the bottom of the 3D view. Touch layouts: near the
## top, where the phone's panel never covers it, centred in the part of the
## view the side panel leaves free, and wrapped to fit a narrow screen.
func _place_toast() -> void:
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_toast_label.custom_minimum_size.x = 0
	_toast.reset_size()
	if touch_shell == null:
		_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
		return
	var area := _toast.get_parent() as Control
	var free_w := maxf(area.size.x - touch_shell.side_cover(), 120.0)
	var most := free_w - 32.0
	if _toast.size.x > most:
		_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_toast_label.custom_minimum_size.x = most - (_toast.size.x - _toast_label.size.x)
		_toast.reset_size()
	_toast.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_toast.position = Vector2(maxf(8.0, (free_w - _toast.size.x) * 0.5), 16.0)


# --- 3D view -------------------------------------------------------------

## World bounds of everything in the kit.
func kit_box() -> AABB:
	return kit_view.items_box()


## The seated drummer's eye on the first throne, from the drummer height
## setting (the figure's own eye when it is shown).
func drummer_eye() -> Vector3:
	var body := BodyDims.for_kit(store.doc, KitWorld.compute(store.doc))
	return body["eye"] if not body.is_empty() else Vector3(0, 1.25, 0.35)


func set_view(preset: String, instant: bool = false) -> void:
	var box := kit_box()
	if preset == "top" and box.size != Vector3.ZERO:
		box = box.grow(DimensionLines.MARGIN)
	camera_rig.apply_preset(preset, box, drummer_eye(), instant)


## Where a point of the 3D view meets the floor, stage deck or riser, as (x, z).
func floor_point(screen: Vector2) -> Vector2:
	var cam := camera_rig.camera()
	var hit: Variant = KitWorld.ray_surface_point(store.doc["environment"], cam.project_ray_origin(screen), cam.project_ray_normal(screen))
	if hit == null:
		return Vector2(camera_rig.target.x, camera_rig.target.z)
	return Vector2((hit as Vector3).x, (hit as Vector3).z)


func view_centre_on_floor() -> Vector2:
	return floor_point(Vector2(viewport.size) / 2.0)


## Over the view a catalog drag shows its preview. Red spots still accept
## the drop, so the drop can say why it's refused.
func _can_drop(at: Vector2, data: Variant) -> bool:
	if not (data is Dictionary and data.get("kind", "") == CatalogPanel.DRAG_KIND):
		return false
	preview_drop(data["type"], at)
	return true


func _drop(at: Vector2, data: Variant) -> void:
	end_drag_preview()
	drop_part(data["type"], at)


## Shows what dropping `type_id` at view point `at` would add, and lights up
## the piece it would go onto. Returns the DropPlan.compute result.
func preview_drop(type_id: String, at: Vector2) -> Dictionary:
	var spot := drop_spot(at)
	var target: String = spot["target"]
	var p: Vector2 = spot["point"]
	var room: Dictionary = spot["room"]
	var key := "%s|%s|%.4f|%.4f|%s|%.4f|%.4f" % [type_id, target, p.x, p.y, room.get("surface", ""), room.get("u", 0.0), room.get("v", 0.0)]
	if key != _drag_key:
		_drag_key = key
		_drag_result = DropPlan.compute(store, type_id, target, p, "", room)
		drag_preview.show_result(_drag_result)
		var on: String = _drag_result.get("target", "")
		kit_view.set_highlight(PackedStringArray([on]) if on != "" else PackedStringArray(), "hover")
	return _drag_result


## The piece under view point `at` ("" for none), the floor point (x, z)
## a part dropped there stands at, and ("room") where the pointer meets the
## room, looking through faded surfaces (Interaction.room_hit_at; {} with the
## walls off), which a room piece goes on. Over a piece that fills the area
## around the pointer (a drum, a cymbal) the floor point is straight below
## where the pointer meets it, not out on the floor far behind it. Through a
## thin tube or leg, or over nothing, it is where the pointer meets the
## floor, deck or riser.
func drop_spot(at: Vector2) -> Dictionary:
	var room := interaction.room_hit_at(at)
	var hit := interaction.pick(at, Interaction.ITEM_MASK)
	if hit.is_empty():
		return {"target": "", "point": floor_point(at), "room": room}
	var id := kit_view.item_id_from(hit.get("collider"))
	for d in [Vector2(DROP_SOLID_PX, 0), Vector2(-DROP_SOLID_PX, 0), Vector2(0, DROP_SOLID_PX), Vector2(0, -DROP_SOLID_PX)]:
		if interaction.item_at(at + d) != id:
			return {"target": id, "point": floor_point(at), "room": room}
	var p: Vector3 = hit["position"]
	return {"target": id, "point": Vector2(p.x, p.z), "room": room}


func end_drag_preview() -> void:
	_drag_key = ""
	_drag_result = {}
	if drag_preview != null and drag_preview.visible:
		drag_preview.hide_preview()
		kit_view.set_highlight(PackedStringArray(), "hover")


## Adds a dragged part exactly where its preview showed it: onto the piece
## under view point `at` if it can go there, else on the floor under it. A
## drop is never moved aside: one into something is refused with a toast.
## When it can go onto a bass drum two clear ways and no `route` is given, a
## menu asks first; with one clear way it takes that one.
func drop_part(type_id: String, at: Vector2, route: String = "") -> void:
	var spot := drop_spot(at)
	var target: String = spot["target"]
	var p: Vector2 = spot["point"]
	var room: Dictionary = spot["room"]
	if route == "":
		# Only the ways that are clear: the preview showed one of them.
		var choices := DropPlan.clear_routes(store, type_id, target, p, room)
		if choices.size() > 1:
			_ask_route(type_id, p, choices, target)
			return
		if choices.size() == 1:
			route = choices[0]["id"]
	_drop_planned(type_id, target, p, route, room)


## `room`: where the pointer met the room (drop_spot), for a room piece.
func _drop_planned(type_id: String, target: String, p: Vector2, route: String, room: Dictionary = {}) -> void:
	var r := DropPlan.compute(store, type_id, target, p, route, room)
	if r["error"] != "":
		show_toast(r["error"])
		return
	var ids := store.add_items(r["specs"], r["updates"], false)
	if ids.size() > 0:
		select(PackedStringArray([ids[ids.size() - 1]]))
		show_if_faded(ids[ids.size() - 1])


func _screenshot(path: String) -> void:
	if touch_shell != null:
		# The phone's panel and the camera slide into place first.
		await get_tree().create_timer(0.4).timeout
	for i in 2:
		await get_tree().process_frame
	# The Tips page's fixes come after the warnings' pause.
	var until := Time.get_ticks_msec() + 3000
	while tips_shown() and tips_result.get("after", 0.0) < 0.0 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	# High detail reflections take a few frames to capture.
	while Detail.high() and Engine.get_process_frames() < SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	print("screenshot saved: %s (%s)" % [path, error_string(err)])
	await quit_app(0 if err == OK else 1)
