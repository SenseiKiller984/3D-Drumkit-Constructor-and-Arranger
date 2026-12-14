class_name SmokeRunner
## Drives the running app (main.gd) end to end. Prints "SMOKE OK" and returns
## true when every check passes; prints each failure otherwise.

static var _failures: PackedStringArray = []


static func check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
		printerr("SMOKE FAIL: ", what)


static func frames(main: Node, n: int = 2) -> void:
	for i in n:
		await main.get_tree().process_frame


static func run(main: Node) -> bool:
	_failures = PackedStringArray()
	await frames(main)
	var store: KitStore = main.store
	var view: KitView = main.kit_view
	# Every piece of the starter kit is in the 3D view, where KitWorld puts it.
	var xf: Dictionary = view.latest_world()["xforms"]
	for it in store.doc["items"]:
		var n := view.node_for(it["id"])
		check(n != null and n.is_inside_tree(), "node for " + it["type"])
		if n != null and xf.has(it["id"]):
			check(n.global_transform.origin.distance_to((xf[it["id"]] as Transform3D).origin) < 1e-4, "placement of " + it["type"])
	# Camera presets.
	for preset in CameraRig.PRESETS:
		main.set_view(preset, true)
		await frames(main, 1)
		check(main.camera_rig.camera().current, "camera current after " + preset)
	check(main.camera_rig.camera().projection == Camera3D.PROJECTION_ORTHOGONAL, "top view is orthographic")
	# Stage on and off, with undo.
	store.set_setting("environment.mode", "stage")
	await frames(main, 1)
	check(main.stage_view.mode() == "stage", "stage mode shown")
	store.undo()
	await frames(main, 1)
	check(main.stage_view.mode() == "floor", "undo returns to floor")
	if _failures.is_empty():
		print("SMOKE OK")
		return true
	print("SMOKE FAILED: %d check(s)" % _failures.size())
	return false
