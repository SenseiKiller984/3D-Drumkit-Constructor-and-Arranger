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
	await _interface(main)
	if _failures.is_empty():
		print("SMOKE OK")
		return true
	print("SMOKE FAILED: %d check(s)" % _failures.size())
	return false


static func _first(store: KitStore, type_id: String) -> String:
	for it in store.doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	return ""


static func _count(store: KitStore, type_id: String) -> int:
	return store.doc["items"].filter(func(it): return it["type"] == type_id).size()


## Panels: edit through the properties panel, add from the catalog, save and
## reopen a file.
static func _interface(main: Node) -> void:
	var store: KitStore = main.store
	# Snare depth through its ParamField, then undo.
	var snare := _first(store, "snare_drum")
	main.select(PackedStringArray([snare]))
	await frames(main, 1)
	var depth: ParamField = main.properties.field("depth")
	check(depth != null, "snare depth field shown")
	if depth != null:
		depth.set_display_value(6.5)
		await frames(main, 1)
		check(is_equal_approx(KitDoc.find_item(store.doc, snare)["params"]["depth"], 6.5), "depth set to 6.5")
		check(main.properties.field("depth") == depth, "field kept while editing")
		store.undo()
		await frames(main, 1)
		check(is_equal_approx(KitDoc.find_item(store.doc, snare)["params"]["depth"], 5.5), "undo restores depth 5.5")
		check(is_equal_approx(depth.value, 5.5), "field shows the restored depth")
	# A crash with nothing selected brings its boom stand.
	main.select(PackedStringArray())
	await frames(main, 1)
	check(main.properties.settings_panel() != null, "kit settings shown with nothing selected")
	var stands := _count(store, "boom_cymbal_stand")
	var cymbals := _count(store, "cymbal")
	var entry: Button = main.catalog.entry_for("cymbal")
	check(entry != null, "catalog lists cymbals")
	if entry != null:
		entry.pressed.emit()
		await frames(main, 1)
	check(_count(store, "boom_cymbal_stand") == stands + 1, "crash brought a boom stand")
	check(_count(store, "cymbal") == cymbals + 1, "crash added")
	check(main.selection.size() == 1 and KitDoc.find_item(store.doc, main.selection[0])["type"] == "cymbal", "new crash selected")
	# Save, start a new kit, reopen, compare.
	var path := "user://smoke.drumkit.json"
	var before := KitFile.serialize(store.doc)
	check(main.file_actions.save_path(path) == "", "saved " + path)
	main.file_actions.new_kit()
	await frames(main, 1)
	check(store.doc["items"].is_empty(), "new kit is empty")
	check(main.file_actions.open_path(path) == "", "reopened " + path)
	await frames(main, 1)
	check(KitFile.serialize(store.doc) == before, "reopened kit matches the saved one")
	check(main.status_bar.pieces.text == "%d pieces" % store.doc["items"].size(), "status bar counts pieces")
	# A starter over a non-empty kit asks first; applying it is undoable.
	main.load_starter("Rock 5-piece")
	await frames(main, 1)
	var asked := false
	for c in main.get_children():
		if c is ConfirmationDialog and c.visible and String(c.dialog_text).begins_with("Replace the current kit?"):
			asked = true
			c.hide()
			c.queue_free()
	check(asked, "starter over a kit asks first")
	var n_before: int = store.doc["items"].size()
	main.apply_starter("Rock 5-piece")
	store.undo()
	check(store.doc["items"].size() == n_before, "undo brings the kit back after a starter")
	# Autosave writes the kit.
	main.autosave.save_now()
	check(FileAccess.file_exists(main.autosave.path), "autosave written")
