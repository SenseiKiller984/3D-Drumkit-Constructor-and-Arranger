extends SceneTree
## Close-up of one piece in High detail, with reflections, from a chosen eye:
## xvfb-run godot --path . -s res://tests/visual/closeup.gd -- out.png <type_id> ex,ey,ez tx,ty,tz [param=value ...]
## The camera stands at (ex, ey, ez) looking at (tx, ty, tz), in metres from
## the piece's origin; params override its defaults (numbers or choice ids).

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	Catalog.register_all()
	Detail.set_level(Detail.HIGH)
	SurfaceMaps.generate_all()
	var world := Node3D.new()
	root.add_child(world)
	var t := PartRegistry.get_type(args[1])
	var p := t.defaults()
	for kv in args.slice(4):
		var bits: PackedStringArray = kv.split("=")
		p[bits[0]] = bits[1] if not bits[1].is_valid_float() else float(bits[1])
	var n := MeshMerge.merge(t.build(p))
	world.add_child(n)
	var e: PackedStringArray = args[2].split(",")
	var g: PackedStringArray = args[3].split(",")
	var eye := Vector3(float(e[0]), float(e[1]), float(e[2]))
	var target := Vector3(float(g[0]), float(g[1]), float(g[2]))
	var stage := StageView.new()
	world.add_child(stage)
	stage.apply(KitDoc.new_doc()["environment"])
	var rig := ReflectionRig.new()
	world.add_child(rig)
	rig.fit(MeshKit.aabb_of(n))
	rig.set_surroundings("floor", [] as Array[Vector3])
	rig.set_enabled(true)
	var cam := Camera3D.new()
	cam.fov = 40
	cam.near = 0.01
	cam.set_cull_mask_value(ReflectionRig.PROBE_LAYER, false)
	world.add_child(cam)
	cam.look_at_from_position(eye, target)
	while Engine.get_process_frames() < 30:
		await process_frame
	await VisualBoard.capture(self, args[0])
	rig.queue_free()
	await process_frame
	while Engine.get_process_frames() < 40:
		await process_frame
	quit()
