extends Control
## App shell: the 3D view in a SubViewport (its own World3D) holding the
## StageView, KitView and CameraRig, driven by one KitStore.
## Command line (after `--`): --screenshot=<png> --kit=<starter> --view=<preset>
## --stage --quality=low --smoke

var store: KitStore
var view_container: SubViewportContainer
var viewport: SubViewport
var stage_view: StageView
var kit_view: KitView
var camera_rig: CameraRig
var args := {}

var _drag_button := 0


func _ready() -> void:
	Catalog.register_all()
	args = parse_args(OS.get_cmdline_user_args())
	_build_view()
	var kit: String = args.get("kit", "Rock 5-piece")
	var doc := StarterKits.build(kit if StarterKits.names().has(kit) else "Rock 5-piece")
	if args.has("stage"):
		doc["environment"]["mode"] = "stage"
	store = KitStore.new(doc)
	store.changed.connect(_on_store_changed)
	stage_view.apply(store.doc["environment"])
	if args.get("quality", "high") == "low":
		stage_view.set_quality(false)
	kit_view.bind(store)
	camera_rig.apply_preset(args.get("view", "front"), kit_box(), drummer_eye(), true)
	if args.has("screenshot"):
		await _screenshot(args["screenshot"])
	elif args.has("smoke"):
		var runner: GDScript = load("res://tests/smoke/smoke_runner.gd")
		var ok: bool = await runner.run(self)
		get_tree().quit(0 if ok else 1)


static func parse_args(user_args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in user_args:
		if not a.begins_with("--"):
			continue
		var kv := a.substr(2).split("=", true, 1)
		out[kv[0]] = kv[1].trim_prefix("\"").trim_suffix("\"") if kv.size() > 1 else true
	return out


func _build_view() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	view_container = SubViewportContainer.new()
	view_container.name = "View"
	view_container.stretch = true
	view_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_container.mouse_filter = Control.MOUSE_FILTER_STOP
	view_container.gui_input.connect(_on_view_input)
	add_child(view_container)
	viewport = SubViewport.new()
	viewport.name = "Viewport"
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	view_container.add_child(viewport)
	stage_view = StageView.new()
	viewport.add_child(stage_view)
	kit_view = KitView.new()
	kit_view.name = "KitView"
	viewport.add_child(kit_view)
	camera_rig = CameraRig.new()
	viewport.add_child(camera_rig)
	camera_rig.camera().current = true


func _on_store_changed(reason: String) -> void:
	if reason in ["settings", "load", "undo", "redo"]:
		stage_view.apply(store.doc["environment"])


## World bounds of everything in the kit.
func kit_box() -> AABB:
	return MeshKit.aabb_of(kit_view)


## The seated drummer's eye: above the first throne, scaled by drummer height.
func drummer_eye() -> Vector3:
	var height := float(store.doc["drummer"].get("height_cm", 175.0)) / 100.0
	var throne := KitDoc.first_throne(store.doc)
	if throne.is_empty():
		return Vector3(0, 1.25, 0.35)
	var xf: Dictionary = kit_view.latest_world()["xforms"]
	var base: Vector3 = (xf[throne["id"]] as Transform3D).origin if xf.has(throne["id"]) else Vector3.ZERO
	var seat := Units.to_m(float(throne["params"].get("seat_height", 56.0)), "cm")
	return base + Vector3(0, seat + 0.45 * height, 0.02)


func set_view(preset: String, instant: bool = false) -> void:
	camera_rig.apply_preset(preset, kit_box(), drummer_eye(), instant)


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			camera_rig.zoom(0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			camera_rig.zoom(1.0 / 0.9)
		elif mb.pressed:
			_drag_button = mb.button_index
		else:
			_drag_button = 0
	elif event is InputEventMouseMotion and _drag_button != 0:
		var mm := event as InputEventMouseMotion
		if _drag_button == MOUSE_BUTTON_LEFT:
			camera_rig.orbit(mm.relative)
		else:
			camera_rig.pan(mm.relative)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_1:
			set_view("drummer")
		KEY_2:
			set_view("front")
		KEY_3:
			set_view("side")
		KEY_4:
			set_view("top")


func _screenshot(path: String) -> void:
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	print("screenshot saved: %s (%s)" % [path, error_string(err)])
	get_tree().quit(0 if err == OK else 1)
