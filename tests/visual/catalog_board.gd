extends SceneTree
## Lays out catalog part types at their defaults in a row and saves a screenshot.
## xvfb-run godot --path . -s res://tests/visual/catalog_board.gd -- out.png [id,id,...|category] [high|normal] [view] [zoom]
## "high": High detail pieces (merged, as the app shows them), lit by the app's
## own StageView with the High detail reflection rig.
## view: front (default), back, left, right, top, or low (from near the floor,
## looking up at raised pieces' undersides); zoom > 1 moves the camera closer.
## An id may carry settings, "id@key=value@key=value" (for example
## crash_cymbal@holes=o_zone@size=18); with any of those the pieces are laid
## out in the order given, the same id as often as it is listed.

const VIEWS := {"front": Vector3(0, 0.35, 1), "back": Vector3(0, 0.35, -1), "left": Vector3(-1, 0.35, 0),
	"right": Vector3(1, 0.35, 0), "top": Vector3(0, 1.2, 0.35)}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://catalog.png"
	var filter := args[1] if args.size() > 1 else ""
	var high := args.size() > 2 and args[2] == "high"
	var view := args[3] if args.size() > 3 else "front"
	var zoom := float(args[4]) if args.size() > 4 else 1.0
	Catalog.register_all()
	if high:
		Detail.set_level(Detail.HIGH)
		SurfaceMaps.generate_all()
	var pieces: Array = []
	if filter.contains("@"):
		for entry in filter.split(","):
			var bits := entry.split("@")
			var t := PartRegistry.get_type(bits[0])
			if t == null:
				push_error("catalog_board: no part type '%s'" % bits[0])
				continue
			var over := {}
			for kv in bits.slice(1):
				var pair := kv.split("=")
				over[pair[0]] = _value(pair[1])
			pieces.append([t, t.defaults().merged(over, true)])
	else:
		for t in PartRegistry.all():
			if filter == "" or t.category == filter or filter.split(",").has(t.id):
				pieces.append([t, t.defaults()])
	var world := Node3D.new()
	root.add_child(world)
	var x := 0.0
	var tallest := 0.3
	var lowest := INF
	for piece in pieces:
		var t: PartType = piece[0]
		var n := t.build(piece[1])
		if high:
			var merged := MeshMerge.merge(n)
			n.free()
			n = merged
		var b := MeshKit.aabb_of(n)
		n.position = Vector3(x - b.position.x, -minf(b.position.y, 0.0) if t.is_floor() else 0.4 - b.position.y, -b.get_center().z)
		world.add_child(n)
		x += b.size.x + 0.25
		tallest = maxf(tallest, n.position.y + b.end.y)
		lowest = minf(lowest, n.position.y + b.position.y)
	var width := maxf(x - 0.25, 0.5)
	# Aim 40% up the pieces' height, so a raised piece alone (a hi-hat top) stays in frame.
	lowest = minf(lowest, tallest)
	var centre := Vector3(width * 0.5, lowest + (tallest - lowest) * 0.4, 0)
	var dist := (maxf(width * 0.95, tallest * 1.6) + 0.4) / maxf(zoom, 0.1)
	var eye: Vector3 = centre + VIEWS.get(view, VIEWS["front"]) * dist
	if view == "low":
		eye = Vector3(centre.x, 0.03, centre.z + dist * 0.8)
	var rig: ReflectionRig = null
	if high:
		var stage := StageView.new()
		world.add_child(stage)
		stage.apply(KitDoc.new_doc()["environment"])
		rig = ReflectionRig.new()
		world.add_child(rig)
		rig.fit(AABB(Vector3(0, 0, -0.5), Vector3(width, tallest, 1.0)))
		rig.set_surroundings("floor", [] as Array[Vector3])
		rig.set_enabled(true)
		var cam := Camera3D.new()
		cam.fov = 40
		cam.set_cull_mask_value(ReflectionRig.PROBE_LAYER, false)
		world.add_child(cam)
		cam.look_at_from_position(eye, centre)
	else:
		VisualBoard.studio(world, eye, centre)
	# High detail reflections take a few frames to capture.
	while high and Engine.get_process_frames() < 30:
		await process_frame
	await VisualBoard.capture(self, out)
	# Shutting down with a reflection probe in its first frames can hang the process.
	if rig != null:
		rig.queue_free()
	await process_frame
	while Engine.get_process_frames() < 30:
		await process_frame
	quit()


## A setting's value from its text: true or false, a number, or the text.
static func _value(text: String) -> Variant:
	if text == "true" or text == "false":
		return text == "true"
	return float(text) if text.is_valid_float() else text
