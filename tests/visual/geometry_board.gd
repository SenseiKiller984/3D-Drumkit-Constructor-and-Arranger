extends SceneTree
## xvfb-run godot --path . -s res://tests/visual/geometry_board.gd -- out.png


func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://geometry.png"
	var world := Node3D.new()
	root.add_child(world)
	VisualBoard.studio(world, Vector3(0.0, 1.0, 1.6), Vector3(0, 0.3, 0))
	var snare := DrumShell.build(14, 5.5, {"finish": "sparkle", "color": Color(0.1, 0.25, 0.7), "hardware": "chrome", "top_head": "coated", "bottom_head": "clear"})
	snare.position = Vector3(-0.45, 0.45, 0)
	world.add_child(snare)
	var tom := DrumShell.build(12, 9, {"finish": "wood_natural", "hardware": "black", "top_head": "clear", "bottom_head": "clear"})
	tom.position = Vector3(-0.1, 0.6, -0.3)
	world.add_child(tom)
	var ride := CymbalMesh.build("ride", 20, "medium", "traditional")
	ride.position = Vector3(0.3, 0.7, 0)
	ride.rotation_degrees = Vector3(15, 0, 0)
	world.add_child(ride)
	var china := CymbalMesh.build("china", 16, "thin", "raw", {"inverted": true})
	china.position = Vector3(0.05, 1.0, -0.2)
	world.add_child(china)
	var tri := StandKit.tripod(55, 30, "chrome", "double")
	tri.position = Vector3(0.45, 0, 0.35)
	world.add_child(tri)
	var tubes := StandKit.telescoping(60, "chrome")
	tubes.position = Vector3(0.45, 0, 0.35)
	world.add_child(tubes)
	var tilt := StandKit.tilter("chrome")
	tilt.position = Vector3(0.45, 0.6, 0.35)
	world.add_child(tilt)
	await VisualBoard.capture(self, out)
	quit()
