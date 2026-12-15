extends SceneTree
## Lays out catalog part types at their defaults in a row and saves a screenshot.
## xvfb-run godot --path . -s res://tests/visual/catalog_board.gd -- out.png [id,id,...|category]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://catalog.png"
	var filter := args[1] if args.size() > 1 else ""
	Catalog.register_all()
	var types: Array[PartType] = []
	for t in PartRegistry.all():
		if filter == "" or t.category == filter or filter.split(",").has(t.id):
			types.append(t)
	var world := Node3D.new()
	root.add_child(world)
	var x := 0.0
	var tallest := 0.3
	for t in types:
		var n := t.build(t.defaults())
		var b := MeshKit.aabb_of(n)
		n.position = Vector3(x - b.position.x, -minf(b.position.y, 0.0) if t.is_floor() else 0.4 - b.position.y, -b.get_center().z)
		world.add_child(n)
		x += b.size.x + 0.25
		tallest = maxf(tallest, n.position.y + b.end.y)
	var width := maxf(x - 0.25, 0.5)
	var centre := Vector3(width * 0.5, tallest * 0.4, 0)
	var dist := maxf(width * 0.95, tallest * 1.6) + 0.4
	VisualBoard.studio(world, centre + Vector3(0, dist * 0.35, dist), centre)
	await VisualBoard.capture(self, out)
	quit()
