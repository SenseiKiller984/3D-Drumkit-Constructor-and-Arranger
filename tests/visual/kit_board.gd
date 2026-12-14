extends SceneTree
## Renders a starter kit from a chosen viewpoint.
## xvfb-run godot --path . -s res://tests/visual/kit_board.gd -- out.png "Rock 5-piece" [front|drummer|top|left]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://kit.png"
	var kit_name := args[1] if args.size() > 1 else "Rock 5-piece"
	var view := args[2] if args.size() > 2 else "front"
	Catalog.register_all()
	var doc := StarterKits.build(kit_name)
	var world := Node3D.new()
	root.add_child(world)
	var xforms: Dictionary = KitWorld.compute(doc)["xforms"]
	for it in doc["items"]:
		if not xforms.has(it["id"]):
			continue
		var n := PartRegistry.get_type(it["type"]).build(it["params"])
		n.transform = xforms[it["id"]]
		world.add_child(n)
	var views := {
		"front": [Vector3(0.9, 1.6, -2.6), Vector3(0, 0.75, -0.3)],
		"drummer": [Vector3(0, 1.55, 1.1), Vector3(0, 0.8, -0.5)],
		"top": [Vector3(0, 3.6, -0.15), Vector3(0, 0, -0.2)],
		"left": [Vector3(-2.4, 1.3, -0.2), Vector3(0, 0.7, -0.3)],
	}
	var v: Array = views.get(view, views["front"])
	VisualBoard.studio(world, v[0], v[1])
	await VisualBoard.capture(self, out)
	quit()
