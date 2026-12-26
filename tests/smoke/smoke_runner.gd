class_name SmokeRunner
## Drives the running app (main.gd) end to end. Prints "SMOKE OK" and returns
## true when every check passes; prints each failure otherwise.

static var _failures: PackedStringArray = []


## Collects engine and script errors while a section runs.
class ErrorCatcher:
	extends Logger
	var errors: PackedStringArray = []
	var mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		mutex.lock()
		errors.append("%s (%s:%d %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])
		mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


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
	# The run started with the walls on gets only this.
	if main.args.has("walls"):
		await _walls_start(main)
		return _report()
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
	await _hands_on(main)
	await _drag_and_drop(main)
	await _new_cymbals(main)
	await _new_drums(main)
	await _marching(main)
	await _world(main)
	await _room(main)
	await _outdoor_room(main)
	await _stage_controls(main)
	await _stage_build(main)
	await _outdoor(main)
	await _tips(main)
	await _warnings(main)
	await _measure_and_lists(main)
	await _mics(main)
	await _mics_walls(main)
	await _quality(main)
	return _report()


static func _report() -> bool:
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


## The pieces Built for you laid out (the stage's decks and the riser's).
static func _built(store: KitStore) -> int:
	return store.doc["items"].filter(func(it): return it.has("built")).size()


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
	var cymbals := _count(store, "crash_cymbal")
	var entry: Button = main.catalog.entry_for("crash_cymbal")
	check(entry != null, "catalog lists cymbals")
	if entry != null:
		entry.pressed.emit()
		await frames(main, 1)
	check(_count(store, "boom_cymbal_stand") == stands + 1, "crash brought a boom stand")
	check(_count(store, "crash_cymbal") == cymbals + 1, "crash added")
	check(main.selection.size() == 1 and KitDoc.find_item(store.doc, main.selection[0])["type"] == "crash_cymbal", "new crash selected")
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
	check(main.file_actions.current_path == "", "a starter is a new kit: Save asks for a file instead of overwriting the open one")
	store.undo()
	check(store.doc["items"].size() == n_before, "undo brings the kit back after a starter")
	# Autosave writes the kit.
	main.autosave.save_now()
	check(FileAccess.file_exists(main.autosave.path), "autosave written")


static func _mouse(main: Node, pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = pos
	e.global_position = pos
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await frames(main, 1)


static func _move_to(main: Node, from: Vector2, to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = to
	e.global_position = to
	e.relative = to - from
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await frames(main, 1)


## A window point over `id` that picks it, or null.
static func _point_on(main: Node, id: String) -> Variant:
	var cam: Camera3D = main.camera_rig.camera()
	var box := MeshKit.aabb_of_node(main.kit_view.node_for(id))
	var origin: Vector2 = main.view_container.get_global_rect().position
	for fx in [0.5, 0.35, 0.65, 0.2, 0.8]:
		for fz in [0.5, 0.35, 0.65, 0.2, 0.8]:
			var p := Vector3(lerpf(box.position.x, box.end.x, fx), box.end.y, lerpf(box.position.z, box.end.z, fz))
			var s := cam.unproject_position(p)
			if main.interaction.item_at(s) == id:
				return origin + s
	return null


## Mouse work in the 3D view: drag a floor piece, refuse a full mount.
static func _hands_on(main: Node) -> void:
	var store: KitStore = main.store
	main.select(PackedStringArray())
	main.set_view("top", true)
	await frames(main, 3)
	await main.get_tree().physics_frame
	await main.get_tree().physics_frame
	var tom := _first(store, "floor_tom")
	var x0: float = KitDoc.find_item(store.doc, tom)["placement"]["x"]
	var at: Variant = _point_on(main, tom)
	check(at != null, "floor tom can be clicked in the top view")
	if at != null:
		var a: Vector2 = at
		await _mouse(main, a, true)
		var last := a
		for i in range(1, 11):
			var to := a + Vector2(10 * i, 0)
			await _move_to(main, last, to)
			last = to
		await _mouse(main, last, false)
		check(main.selection == PackedStringArray([tom]), "clicking the floor tom selects it")
		var x1: float = KitDoc.find_item(store.doc, tom)["placement"]["x"]
		check(x1 > x0 + 0.05, "dragging 100 px moved the floor tom (%.3f -> %.3f)" % [x0, x1])
		store.undo()
		await frames(main, 1)
		check(is_equal_approx(KitDoc.find_item(store.doc, tom)["placement"]["x"], x0), "one undo puts the floor tom back")
	# The ride can't go onto the crash stand: its top is taken.
	var ride := ""
	var crash_stand := ""
	for it in store.doc["items"]:
		if it["type"] == "ride_cymbal" and ride == "":
			ride = it["id"]
		if it["type"] == "crash_cymbal" and crash_stand == "" and it["placement"]["kind"] == "mount":
			crash_stand = it["placement"]["parent"]
	var reason: String = main.interaction.try_mount(ride, crash_stand, "top", 0.5)
	check(reason == "That mount is already in use.", "full socket refused: '%s'" % reason)
	check(main.last_toast == reason, "refusal shown as a toast")
	# Keys: Q turns the selection, Escape clears it.
	main.select(PackedStringArray([tom]))
	var rot0: float = KitDoc.find_item(store.doc, tom)["placement"]["rot_y"]
	var q := InputEventKey.new()
	q.keycode = KEY_Q
	q.pressed = true
	main.interaction.handle_key(q)
	check(is_equal_approx(KitDoc.find_item(store.doc, tom)["placement"]["rot_y"], wrapf(rot0 + 15.0, -180.0, 180.0)), "Q turns 15°")
	store.undo()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	main.interaction.handle_key(esc)
	check(main.selection.is_empty(), "Escape clears the selection")
	await _tom_on_kick(main)


## Godot drops a GUI drag where the real cursor is, so a catalog drag moves
## it as well as sending the event.
static func _drag_move(main: Node, from: Vector2, to: Vector2) -> void:
	Input.warp_mouse(to)
	await _move_to(main, from, to)


static func _drag_release(main: Node, pos: Vector2) -> void:
	Input.warp_mouse(pos)
	await _mouse(main, pos, false)


## Presses on a catalog entry and moves far enough to start dragging it.
## Returns the press point, or null when no drag started.
static func _start_drag(main: Node, type_id: String, query: String) -> Variant:
	main.catalog.set_query(query)
	await frames(main, 1)
	var entry: Button = main.catalog.entry_for(type_id)
	check(entry != null and entry.is_visible_in_tree(), "catalog shows " + type_id)
	if entry == null:
		return null
	var a := entry.get_global_rect().get_center().round()
	Input.warp_mouse(a)
	await _mouse(main, a, true)
	await _drag_move(main, a, a + Vector2(15, 0))
	await _drag_move(main, a + Vector2(15, 0), a + Vector2(30, 0))
	var dragging: bool = main.get_viewport().gui_is_dragging()
	check(dragging, "dragging %s from the catalog" % type_id)
	return a if dragging else null


## Dragging parts in from the catalog: a see-through preview follows the
## pointer, red where the drop would be refused; Esc cancels; over a bass
## drum it snaps on and the drop asks which way.
static func _drag_and_drop(main: Node) -> void:
	var store: KitStore = main.store
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 3)
	await main.get_tree().physics_frame
	await main.get_tree().physics_frame
	var cam: Camera3D = main.camera_rig.camera()
	var origin: Vector2 = main.view_container.get_global_rect().position
	# Whole pixels: the real cursor can only stand on those.
	var clear := (origin + cam.unproject_position(Vector3(1.1, 0, 0.5))).round()
	check(main.view_container.get_global_rect().has_point(clear), "the clear spot is in the view")
	var toms := _count(store, "floor_tom")
	var kit_before := JSON.stringify(store.doc)
	# Over a clear spot: a pale preview, and the kit untouched.
	var a: Variant = await _start_drag(main, "floor_tom", "Floor tom")
	if a == null:
		return
	await _drag_move(main, a + Vector2(30, 0), clear)
	check(main.drag_preview.visible, "the preview shows over the view")
	check(not main.drag_preview.blocked, "the preview is pale over a clear spot")
	check(JSON.stringify(store.doc) == kit_before, "hovering changes nothing")
	# Back over the catalog: hidden.
	await _drag_move(main, clear, a)
	await frames(main, 1)
	check(not main.drag_preview.visible, "the preview hides off the view")
	# The drop lands where the preview was.
	await _drag_move(main, a, clear)
	var want: Vector2 = main.floor_point(clear - origin)
	await _drag_release(main, clear)
	check(_count(store, "floor_tom") == toms + 1, "the drop added a floor tom")
	check(not main.drag_preview.visible, "the preview hides after the drop")
	if _count(store, "floor_tom") == toms + 1:
		var it := KitDoc.find_item(store.doc, main.selection[0]) if main.selection.size() == 1 else {}
		check(not it.is_empty() and it["type"] == "floor_tom", "the dropped floor tom is selected")
		if not it.is_empty():
			check(Vector2(it["placement"]["x"], it["placement"]["z"]).distance_to(want) < 0.001, "it landed under the pointer")
		store.undo()
		await frames(main, 1)
		check(_count(store, "floor_tom") == toms, "one undo takes the drop back")
	# Into the floor tom's own spot: red, and the drop is refused.
	var old := KitDoc.find_item(store.doc, _first(store, "floor_tom"))
	var into := (origin + cam.unproject_position(Vector3(old["placement"]["x"], 0, old["placement"]["z"]))).round()
	a = await _start_drag(main, "floor_tom", "Floor tom")
	if a == null:
		return
	await _drag_move(main, a + Vector2(30, 0), into)
	check(main.drag_preview.visible and main.drag_preview.blocked, "the preview is red over another piece")
	await _drag_release(main, into)
	check(_count(store, "floor_tom") == toms, "a red drop adds nothing")
	check(main.last_toast.contains("would go through"), "a red drop says why: '%s'" % main.last_toast)
	# Over a piece the part can't go onto: the preview stands right under the
	# pointer, not out on the floor far behind the piece.
	var ride := ""
	var on_ride: Variant = null
	for it in store.doc["items"]:
		if on_ride == null and it["type"] in ["rack_tom", "hihat_cymbals"]:
			var c := cam.unproject_position(MeshKit.aabb_of_node(main.kit_view.node_for(it["id"])).get_center())
			if main.interaction.item_at(c) == it["id"]:
				on_ride = origin + c
				ride = it["id"]
	check(on_ride != null, "a raised piece can be pointed at")
	a = await _start_drag(main, "floor_tom", "Floor tom")
	if a == null:
		return
	if on_ride != null:
		on_ride = (on_ride as Vector2).round()
		await _drag_move(main, a + Vector2(30, 0), on_ride)
		var ride_at: Vector3 = main.kit_view.node_for(ride).global_position
		var shown: Vector3 = main.drag_preview.piece(0).global_position if main.drag_preview.piece_count() > 0 else Vector3(INF, 0, INF)
		var off := Vector2(shown.x - ride_at.x, shown.z - ride_at.z).length()
		check(off < 0.3, "over a raised piece the preview stands under the pointer (%.2f m off)" % off)
	main.get_viewport().gui_cancel_drag()
	await _drag_release(main, a)
	check(_count(store, "floor_tom") == toms, "a cancelled drag adds nothing")
	# On a drum riser the preview stands on the riser under the pointer.
	store.set_setting("environment.riser.enabled", true)
	await frames(main, 2)
	await main.get_tree().physics_frame
	var on_riser := (origin + cam.unproject_position(Vector3(1.0, 0.4, 0.9))).round()
	a = await _start_drag(main, "floor_tom", "Floor tom")
	if a == null:
		return
	await _drag_move(main, a + Vector2(30, 0), on_riser)
	var shown_r: Vector3 = main.drag_preview.piece(0).global_position if main.drag_preview.piece_count() > 0 else Vector3(INF, 0, INF)
	check(Vector2(shown_r.x - 1.0, shown_r.z - 0.9).length() < 0.02 and is_equal_approx(shown_r.y, 0.4), "on the riser the preview stands under the pointer (at %s)" % shown_r)
	main.get_viewport().gui_cancel_drag()
	await _drag_release(main, on_riser)
	store.undo()
	await frames(main, 1)
	# The kit changes under the preview: the next look is fresh.
	a = await _start_drag(main, "floor_tom", "Floor tom")
	if a == null:
		return
	await _drag_move(main, a + Vector2(30, 0), clear)
	check(not main.drag_preview.blocked, "pale again over the clear spot")
	var p: Vector2 = main.floor_point(clear - origin)
	store.add_items([{"ref": "r0", "type": "floor_tom", "params": {}, "placement": KitDoc.floor_placement(p.x, p.y)}], {}, false)
	var again: Dictionary = main.preview_drop("floor_tom", clear - origin)
	check(again.get("reason", "") != "" and main.drag_preview.blocked, "a kit change mid-drag shows a fresh preview")
	store.undo()
	# Esc cancels the drag.
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	await frames(main, 1)
	check(not main.get_viewport().gui_is_dragging(), "Esc cancels the drag")
	check(not main.drag_preview.visible, "the preview hides on Esc")
	check(_count(store, "floor_tom") == toms, "a cancelled drag adds nothing")
	await _drag_release(main, clear)
	# Over a bass drum the preview snaps on and the drop asks which way.
	var b := KitBuilder.new()
	var kick := b.on_floor("kick_drum", 0, -50)
	store.replace_doc(b.doc("Drop"))
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 3)
	await main.get_tree().physics_frame
	await main.get_tree().physics_frame
	var on_kick: Variant = _point_on(main, kick)
	check(on_kick != null, "the bass drum can be pointed at")
	a = await _start_drag(main, "rack_tom", "Rack tom")
	if a != null and on_kick != null:
		on_kick = (on_kick as Vector2).round()
		await _drag_move(main, a + Vector2(30, 0), on_kick)
		check(main.drag_preview.visible and not main.drag_preview.blocked, "a pale rack tom over the bass drum")
		check(main.kit_view.highlighted("hover") == PackedStringArray([kick]), "the bass drum lights up")
		await _drag_release(main, on_kick)
		check(main.route_menu.visible, "dropping on the bass drum asks which way")
		main.choose_route(1)
		await frames(main, 1)
		check(_count(store, "rack_tom") == 1 and _count(store, "hoop_clamp") == 1, "the rack tom went on a hoop clamp")
		check(main.kit_view.highlighted("hover").is_empty(), "the highlight goes with the drag")
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	await frames(main, 1)


## With the kick selected, adding a rack tom asks: shell mount or hoop clamp.
static func _tom_on_kick(main: Node) -> void:
	var store: KitStore = main.store
	# From the plain Rock kit: the crash added earlier stands by the kick hoop.
	main.apply_starter("Rock 5-piece")
	await frames(main, 1)
	var kick := _first(store, "kick_drum")
	var holder := _first(store, "double_tom_holder")
	var count0: int = store.doc["items"].size()
	store.remove(PackedStringArray([holder]))
	main.select(PackedStringArray([kick]))
	main.add_part("rack_tom", Vector2.ZERO)
	await frames(main, 1)
	check(main.route_menu.visible and main.route_menu.item_count == 3, "adding a tom to the kick asks where it goes")
	main.choose_route(0)
	await frames(main, 1)
	var tom: String = main.selection[0] if main.selection.size() == 1 else ""
	var placed := KitDoc.find_item(store.doc, tom)
	var parent := KitDoc.find_item(store.doc, placed.get("placement", {}).get("parent", ""))
	check(parent.get("type", "") == "double_tom_holder" and parent["placement"]["parent"] == kick, "the tom went on the kick's shell mount")
	main.select(PackedStringArray([kick]))
	main.last_toast = ""
	main.add_part("rack_tom", Vector2.ZERO, "hoop")
	var on_hoop := KitDoc.find_item(store.doc, main.selection[0])
	check(on_hoop.get("type", "") == "rack_tom", "the hoop route adds a tom ('%s')" % main.last_toast)
	var arm := KitDoc.find_item(store.doc, on_hoop.get("placement", {}).get("parent", ""))
	var clamp := KitDoc.find_item(store.doc, arm.get("placement", {}).get("parent", ""))
	check(clamp.get("type", "") == "hoop_clamp" and clamp["placement"]["parent"] == kick, "the hoop route clamps the tom to the kick hoop")
	store.undo()
	store.undo()
	store.undo()
	check(store.doc["items"].size() == count0, "undo restores the kit")


## Warnings follow edits after a short pause: a ride moved far away shows in
## the status bar, its list, the properties panel and as a tint; the drummer
## figure and its reach spheres follow the kit settings.
static func _warnings(main: Node) -> void:
	var store: KitStore = main.store
	var view: KitView = main.kit_view
	main.apply_starter("Rock 5-piece")
	await main.get_tree().create_timer(0.3).timeout
	check(main.warnings.is_empty(), "the rock kit has no warnings: %s" % str(main.warnings.map(func(w): return w["message"])))
	check(main.status_bar.warnings.disabled, "no warnings: the button is idle")
	var ride := ""
	for it in store.doc["items"]:
		if it["type"] == "ride_cymbal":
			ride = it["id"]
	var stand: String = KitDoc.find_item(store.doc, ride)["placement"]["parent"]
	store.set_placement(stand, KitDoc.floor_placement(1.9, -0.2, 0.0))
	check(main.warnings.is_empty(), "warnings wait for the pause after a change")
	await main.get_tree().create_timer(0.3).timeout
	check(main.warnings.size() == 1 and main.warnings[0]["kind"] == "reach", "moving the ride away warns about reach")
	check(main.status_bar.warnings.text == "1 warning", "status bar counts the warning")
	check(view.highlighted("warning").has(ride), "the ride is tinted")
	main.status_bar.open_warning_list()
	check(main.status_bar.warning_popup.visible and main.status_bar.warning_list.item_count == 1, "the warnings list opens")
	main.status_bar.choose_warning(0)
	await frames(main, 1)
	check(main.selection == PackedStringArray([ride]), "choosing a warning selects its piece")
	var lines: PackedStringArray = main.properties.warning_lines()
	check(lines.size() == 1 and lines[0].begins_with("⚠ ") and lines[0].contains("out of comfortable reach"), "the properties panel shows the warning: %s" % str(lines))
	store.undo()
	await main.get_tree().create_timer(0.3).timeout
	check(main.warnings.is_empty() and view.highlighted("warning").is_empty(), "undo clears the warning")
	store.set_setting("drummer.visible", true)
	await frames(main, 1)
	check(view.drummer.visible and not view.drummer.reach_visible(), "the drummer sits on the throne")
	store.set_setting("drummer.show_reach", true)
	await frames(main, 1)
	check(view.drummer.reach_visible(), "reach spheres show")
	store.undo()
	store.undo()
	await frames(main, 1)
	check(not view.drummer.visible, "undo hides the drummer")


## The footprint, parts list export, measuring tape, top-view dimension lines
## and the double-size screenshot.
static func _measure_and_lists(main: Node) -> void:
	var store: KitStore = main.store
	main.apply_starter("Rock 5-piece")
	await main.get_tree().create_timer(0.3).timeout
	check(main.status_bar.footprint.text.begins_with("Footprint ") and main.status_bar.footprint.text.ends_with(" in") and not main.status_bar.footprint.text.contains("—"), "footprint shown: " + main.status_bar.footprint.text)
	# Parts list: the table, and a CSV written without a dialog.
	check(not main.toolbar.measure_btn.disabled and not main.toolbar.screenshot_btn.disabled and not main.status_bar.parts_list.disabled, "measure, screenshot and parts list are enabled")
	main.open_parts_list()
	await frames(main, 1)
	check(main.parts_dialog.visible and main.parts_dialog.rows().size() > 5, "the parts list opens with rows")
	main.parts_dialog.hide()
	var path := "user://smoke_parts.csv"
	check(main.export_parts_csv(path) == OK, "parts list saved")
	var f := FileAccess.open(path, FileAccess.READ)
	check(f != null and f.get_line() == "Category,Item,Qty", "the CSV starts with its header")
	if f != null:
		check(f.get_as_text().contains("Boom cymbal stand,3"), "the CSV counts the stands")
	# Measuring: two clicks in the view, then Esc.
	main.set_view("front", true)
	await frames(main, 1)
	main.toolbar.measure_btn.button_pressed = true
	main.toolbar.measure_btn.pressed.emit()
	await frames(main, 1)
	check(main.measure_tool.active, "measure mode is on")
	var sel_before: PackedStringArray = main.selection
	var rect: Rect2 = main.view_container.get_global_rect()
	await _mouse(main, rect.position + rect.size * Vector2(0.3, 0.85), true)
	await _mouse(main, rect.position + rect.size * Vector2(0.3, 0.85), false)
	await _mouse(main, rect.position + rect.size * Vector2(0.7, 0.85), true)
	await _mouse(main, rect.position + rect.size * Vector2(0.7, 0.85), false)
	check(main.measure_tool.point_count() == 2 and main.measure_tool.label.visible and main.measure_tool.distance() > 0.2, "two clicks measure a distance (%d points)" % main.measure_tool.point_count())
	check(main.selection == sel_before, "measuring does not select")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	main.interaction.handle_key(esc)
	check(main.measure_tool.point_count() == 0, "Esc clears the measurement")
	main.toolbar.measure_btn.button_pressed = false
	main.toolbar.measure_btn.pressed.emit()
	await frames(main, 1)
	check(not main.measure_tool.active, "measure mode is off")
	# Top view: dimension lines around the footprint.
	main.set_view("top", true)
	await frames(main, 1)
	check(main.dimension_lines.visible and main.dimension_lines.labels().size() == 2, "the top view shows width and depth")
	main.set_view("front", true)
	await frames(main, 1)
	check(not main.dimension_lines.visible, "other views hide the dimension lines")
	# Screenshot at twice the view's size, view size restored after.
	var size: Vector2i = main.viewport.size
	var img: Image = await main.capture_view(2)
	check(img != null and img.get_size() == size * 2, "screenshot is twice the view (%s vs %s)" % [str(img.get_size() if img != null else Vector2i.ZERO), str(size)])
	await frames(main, 1)
	check(main.viewport.size == size, "the view returns to its size")


## The Mics page: Mic up the kit on the Rock kit, its rows and result line,
## the cables in the parts list, undo, save and reopen, and when the page
## works its list out. Ends on the Rock kit and the Edit page.
static func _mics(main: Node) -> void:
	var store: KitStore = main.store
	var panel: MicsPanel = main.mics_panel
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 2)
	var page := _page_button(main, "Mics")
	check(page != null, "the right panel has a Mics button")
	if page == null:
		return
	await _click(main, page)
	check(main.mics_shown() and panel.is_visible_in_tree(), "the Mics button opens the Mics page")
	check(mic_choice(panel).get_item_text(mic_choice(panel).selected) == "Every drum", "Every drum is chosen")
	var mic_up := button_reading(panel, "Mic up the kit")
	check(mic_up != null, "the page has Mic up the kit")
	if mic_up == null:
		return
	await _click(main, mic_up)
	# Kick, snare, hi-hat, three toms and two overheads.
	check(mic_rows(panel).size() == 8, "the input list has the Rock kit's 8 rows (%d)" % mic_rows(panel).size())
	check(mic_result(panel).begins_with("Placed "), "the result line outlasts the kit's refresh ('%s')" % mic_result(panel))
	var rows := InputList.rows(store.doc, main.kit_view.latest_world())
	check(rows.size() == mic_rows(panel).size(), "a row for each input (%d, %d)" % [rows.size(), mic_rows(panel).size()])
	# The parts list dialog, and what it saves.
	main.open_parts_list()
	await frames(main, 1)
	check(main.parts_dialog.visible and main.parts_dialog.rows().any(func(r: Dictionary) -> bool: return (r["label"] as String).begins_with("XLR mic cable, ")), "the parts list has an XLR mic cable row")
	main.parts_dialog.hide()
	var csv := "user://smoke_mics.csv"
	check(main.export_parts_csv(csv) == OK, "parts list with mics saved")
	check(FileAccess.get_file_as_string(csv).contains("\nInput list\n"), "and it has the input list")
	# Save, undo (every Sound piece goes), reopen: the same rows.
	var path := "user://smoke_mics.drumkit.json"
	check(main.file_actions.save_path(path) == "", "saved " + path)
	store.undo()
	await frames(main, 2)
	check(_sound_pieces(store) == 0, "one undo removes every Sound piece (%d left)" % _sound_pieces(store))
	check(mic_rows(panel).is_empty(), "and empties the input list")
	check(main.file_actions.open_path(path) == "", "reopened " + path)
	await frames(main, 2)
	check(InputList.rows(store.doc, main.kit_view.latest_world()) == rows, "the reopened kit has the same input list")
	check(mic_rows(panel).size() == rows.size(), "and the page shows it (%d)" % mic_rows(panel).size())
	# A hand edit clears the result line.
	main.apply_starter("Rock 5-piece")
	await frames(main, 2)
	await _click(main, mic_up)
	check(mic_result(panel) != "", "Mic up says what it did again")
	var snare := _first(store, "snare_drum")
	store.update_params(snare, {"depth": 6.5})
	await frames(main, 2)
	check(mic_result(panel) == "", "a hand edit clears the result line ('%s')" % mic_result(panel))
	store.undo()
	await frames(main, 2)
	# While the page is hidden an edit doesn't work the list out.
	var before: int = main.mics_refreshes
	await _click(main, _page_button(main, "Edit"))
	store.update_params(snare, {"depth": 6.5})
	await frames(main, 2)
	store.undo()
	await frames(main, 2)
	check(main.mics_refreshes == before, "a hidden Mics page isn't refreshed (%d)" % (main.mics_refreshes - before))
	await _click(main, page)
	check(main.mics_refreshes == before + 1, "and is once shown again (%d)" % (main.mics_refreshes - before))
	# A row selects its piece and opens Edit.
	rows = InputList.rows(store.doc, main.kit_view.latest_world())
	if rows.is_empty():
		check(false, "there is a row to press")
		return
	await _click(main, panel.row_button(0))
	check(main.selection == PackedStringArray([rows[0]["id"]]), "a row selects its mic (%s)" % main.selection)
	check(main.right_panel.current() == "edit" and main.properties.is_visible_in_tree(), "and opens Edit")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	await frames(main, 2)


## Mic up with the walls on: in a practice room a console inside the room and
## no stage box; on a stage, a stage box on it and the console out on the
## audience floor. Undone at the end.
static func _mics_walls(main: Node) -> void:
	var store: KitStore = main.store
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	store.set_setting("environment.room.enabled", true)
	await frames(main, 2)
	check(store.doc["environment"]["mode"] != "stage", "a practice room")
	main.mic_up(MicUp.EVERY, false)
	await frames(main, 2)
	check(_count(store, "stage_box") == 0, "no stage box in a practice room")
	check(_count(store, "mixing_console") == 1, "one console in a practice room")
	if _count(store, "mixing_console") == 1:
		var at := _origin_of(main, _first(store, "mixing_console"))
		var room := RoomGeometry.bounds(store.doc["environment"])
		check(room.grow(0.001).has_point(at), "the console is inside the room (%s in %s)" % [at, room])
	store.undo()
	store.set_setting("environment.mode", "stage")
	await frames(main, 2)
	main.mic_up(MicUp.EVERY, false)
	await frames(main, 2)
	var stage: Dictionary = store.doc["environment"]["stage"]
	var half := Vector2(float(stage["width"]), float(stage["depth"])) * 0.5
	check(_count(store, "stage_box") == 1 and _count(store, "mixing_console") == 1, "a stage box and a console on a stage")
	if _count(store, "stage_box") == 1 and _count(store, "mixing_console") == 1:
		var box := _origin_of(main, _first(store, "stage_box"))
		check(absf(box.x) <= half.x and absf(box.z) <= half.y and absf(box.y - float(stage["height"])) < 0.01, "the stage box is on the stage (%s)" % box)
		var desk := _origin_of(main, _first(store, "mixing_console"))
		check(desk.z < -half.y and absf(desk.y) < 0.01, "the console is on the audience floor (%s)" % desk)
		check(RoomGeometry.bounds(store.doc["environment"]).grow(0.001).has_point(desk), "and in the hall")
	store.undo()
	store.undo()
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "the Rock kit as it was")


static func _sound_pieces(store: KitStore) -> int:
	return store.doc["items"].filter(func(it): return PartRegistry.get_type(it["type"]).category == "sound").size()


static func _origin_of(main: Node, id: String) -> Vector3:
	return (main.kit_view.latest_world()["xforms"][id] as Transform3D).origin


## The Mics page's choice of what to mic.
static func mic_choice(panel: MicsPanel) -> OptionButton:
	return panel.find_children("*", "OptionButton", true, false)[0]


static func button_reading(root: Node, text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).text == text:
			return b
	return null


## The input list's row buttons (they have no text of their own).
static func mic_rows(panel: MicsPanel) -> Array:
	return panel.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.get_class() == "Button" and (b as Button).text == "")


## What the page says Mic up did; "" when it says nothing.
static func mic_result(panel: MicsPanel) -> String:
	for l in panel.find_children("*", "Label", true, false):
		var text := (l as Label).text
		if (l as Label).visible and (text.begins_with("Placed ") or text == "Every piece already has a mic."):
			return text
	return ""


## Settings ▸ Quality: switching detail keeps the kit, undo and selection;
## every effect switch can be turned on and off; nothing is saved by the run.
static func _quality(main: Node) -> void:
	var settings_path := ProjectSettings.globalize_path(AppSettings.PATH)
	var existed := FileAccess.file_exists(settings_path)
	var stamp := FileAccess.get_modified_time(settings_path) if existed else 0
	var tb: Toolbar = main.toolbar
	var menu: SettingsMenu = tb.settings_menu
	check(menu != null and menu.is_inside_tree() and menu.text == "Settings", "Settings menu on the toolbar")
	var vpm := tb.view_menu.get_popup()
	var lighting := false
	for i in vpm.item_count:
		lighting = lighting or vpm.get_item_text(i).to_lower().contains("lighting")
	check(not lighting, "View menu no longer has the lighting item")
	var store: KitStore = main.store
	var kick := _first(store, "kick_drum")
	main.select(PackedStringArray([kick]))
	await frames(main, 1)
	var doc_json := JSON.stringify(store.doc)
	var undo := store._undo.size()
	var built: int = main.kit_view.rebuild_count
	# Changing your mind before the first switch is done ends where you left it.
	SurfaceMaps.clear_cache()
	menu.choose(SettingsMenu.ID_HIGH)
	menu.choose(SettingsMenu.ID_NORMAL)
	await frames(main, 4)
	check(not Detail.high(), "High then Normal at once ends in Normal")
	built = main.kit_view.rebuild_count
	var activity: Label = main.status_bar.activity_label
	menu.choose(SettingsMenu.ID_HIGH)
	check(activity.visible and activity.text == "Preparing high detail…", "the status bar says High detail is being prepared")
	await frames(main, 4)
	check(not activity.visible, "the message goes once High detail is ready")
	check(SurfaceMaps.is_ready(), "texture maps made")
	check(Detail.high(), "High detail on")
	check(main.kit_view.rebuild_count - built == store.doc["items"].size(), "every piece rebuilt for High detail")
	check(JSON.stringify(store.doc) == doc_json, "switching leaves the kit unchanged")
	check(store._undo.size() == undo, "switching leaves undo history unchanged")
	check(main.selection == PackedStringArray([kick]), "switching keeps the selection")
	check(_point_on(main, kick) != null, "a High piece can be picked after the switch")
	store.update_params(kick, {"depth": 16})
	check(main.kit_view.picks_pending() > 0, "an edited High piece waits for its picking shapes")
	check(_point_on(main, kick) != null, "an edited High piece can be picked at once")
	store.undo()
	check(JSON.stringify(store.doc) == doc_json, "undo restores the kick")
	var rig: ReflectionRig = main.reflection_rig
	check(rig.probe.visible, "reflections on in High detail")
	check(rig.panel_count() == 4, "studio light panels for reflections on the floor")
	store.set_setting("environment.mode", "stage")
	await frames(main, 2)
	check(rig.panel_count() == main.stage_view.spot_positions().size(), "a glare disc per stage spot")
	var shot: Image = await main.capture_view(1)
	check(_mean_luminance(shot) > 0.02, "High detail stage view is not black")
	store.undo()
	await frames(main, 1)
	check(main.stage_view.mode() == "floor" and rig.panel_count() == 4, "back on the floor with its panels")
	# choose() applies each switch at once. No frame is drawn between them:
	# under software rendering each heavy effect made those frames cost several
	# seconds, and _high_all_effects draws every effect on, catching errors.
	for i in AppSettings.EFFECTS.size():
		menu.choose(SettingsMenu.EFFECT_ID0 + i)
	for k in AppSettings.EFFECTS:
		if QualityRules.unavailable_reason(k, menu.renderer, "high") == "":
			check(main.app_settings.get_value(k) != AppSettings.DEFAULTS[k], "effect switch toggles: " + k)
	for i in AppSettings.EFFECTS.size():
		menu.choose(SettingsMenu.EFFECT_ID0 + i)
	await frames(main, 2)
	for k in AppSettings.EFFECTS:
		check(main.app_settings.get_value(k) == AppSettings.DEFAULTS[k], "effect switch back: " + k)
	await _high_all_effects(main)
	await _holes_see_through(main)
	menu.choose(SettingsMenu.ID_NORMAL)
	await frames(main, 2)
	check(not Detail.high(), "back to Normal")
	check(not main.reflection_rig.probe.visible, "no reflection probe in Normal")
	var now_exists := FileAccess.file_exists(settings_path)
	check(now_exists == existed and (not existed or FileAccess.get_modified_time(settings_path) == stamp), "the run never wrote the user's settings file")


## High detail with every effect switch on, as `--effects=all` gives: the floor
## and the stage render at twice the view size, are not black, and nothing logs
## an engine error. The switches go back as they were afterwards.
static func _high_all_effects(main: Node) -> void:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var store: KitStore = main.store
	var was := PackedStringArray()
	for k in AppSettings.EFFECTS:
		if main.app_settings.get_value(k):
			was.append(k)
	main.app_settings.apply_args({"effects": "all"})
	main.apply_effects()
	await frames(main, 2)
	check(Detail.high(), "still in High detail for the all-effects check")
	for mode in ["floor", "stage"]:
		if mode == "stage":
			store.set_setting("environment.mode", "stage")
			await frames(main, 2)
		var want: Vector2i = main.viewport.size * 2
		var shot: Image = await main.capture_view(2)
		check(shot != null and shot.get_size() == want, "High detail, all effects: %s view captured at twice the size" % mode)
		check(shot != null and _mean_luminance(shot) > 0.02, "High detail, all effects: %s view is not black" % mode)
	store.undo()
	await frames(main, 1)
	check(main.stage_view.mode() == "floor", "back on the floor after the all-effects check")
	main.app_settings.apply_args({"effects": ",".join(was)})
	main.apply_effects()
	await frames(main, 1)
	OS.remove_logger(catcher)
	check(catcher.errors.is_empty(), "no engine errors in High detail with every effect on: " + "; ".join(catcher.errors))
	for k in AppSettings.EFFECTS:
		check(main.app_settings.get_value(k) == was.has(k), "effect switch restored after the all-effects check: " + k)


## The new cymbal entries in the app: a Pang from its catalog entry comes on
## a stand of its own, and a Ride dragged onto a clear spot of the floor lands
## there on a boom stand.
static func _new_cymbals(main: Node) -> void:
	var store: KitStore = main.store
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 3)
	var pangs := _count(store, "pang_cymbal")
	var entry: Button = main.catalog.entry_for("pang_cymbal")
	check(entry != null, "catalog lists the Pang")
	if entry != null:
		entry.pressed.emit()
		await frames(main, 1)
	check(_count(store, "pang_cymbal") == pangs + 1, "Pang added from its catalog entry")
	if main.selection.size() == 1:
		var pang := KitDoc.find_item(store.doc, main.selection[0])
		var holder := KitDoc.find_item(store.doc, pang["placement"].get("parent", "")) if pang.get("type", "") == "pang_cymbal" else {}
		check(holder.get("type", "") == "boom_cymbal_stand", "the Pang came on a boom stand")
	store.undo()
	main.select(PackedStringArray())
	await frames(main, 1)
	check(_count(store, "pang_cymbal") == pangs, "one undo takes the Pang back")
	# From the top, where nothing stands over the spot: over a stand the drop
	# would clamp the Ride to it instead.
	main.set_view("top", true)
	await frames(main, 3)
	await main.get_tree().physics_frame
	var cam: Camera3D = main.camera_rig.camera()
	var origin: Vector2 = main.view_container.get_global_rect().position
	var clear := (origin + cam.unproject_position(Vector3(1.5, 0, 1.0))).round()
	check(main.view_container.get_global_rect().has_point(clear), "the open spot is in the top view")
	var rides := _count(store, "ride_cymbal")
	var stands := _count(store, "boom_cymbal_stand")
	var a: Variant = await _start_drag(main, "ride_cymbal", "Ride")
	if a == null:
		return
	await _drag_move(main, a + Vector2(30, 0), clear)
	check(main.drag_preview.visible and not main.drag_preview.blocked, "a pale Ride preview over a clear spot")
	var want: Vector2 = main.floor_point(clear - origin)
	await _drag_release(main, clear)
	check(_count(store, "ride_cymbal") == rides + 1, "dragging a Ride onto the floor added it")
	check(_count(store, "boom_cymbal_stand") == stands + 1, "the dragged Ride came on a boom stand")
	if main.selection.size() == 1:
		var ride := KitDoc.find_item(store.doc, main.selection[0])
		var stand := KitDoc.find_item(store.doc, ride["placement"].get("parent", "")) if ride.get("type", "") == "ride_cymbal" else {}
		var on_floor: bool = not stand.is_empty() and stand["placement"]["kind"] == "floor"
		check(on_floor and Vector2(stand["placement"]["x"], stand["placement"]["z"]).distance_to(want) < 0.001, "the Ride's stand stands under the pointer")
	store.undo()
	await frames(main, 1)
	check(_count(store, "ride_cymbal") == rides, "one undo takes the dragged Ride back")
	main.catalog.set_query("")


## Batch 2's drums from their catalog entries: a side snare clamps onto the
## selected stand with its holder, and the cocktail drum and the sub-kick each
## go on the floor; one undo takes each back.
static func _new_drums(main: Node) -> void:
	var store: KitStore = main.store
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	await frames(main, 2)
	var plan := PlanAdd.plan(store.doc, "straight_cymbal_stand", "", Vector2(1.5, 1.0))
	var stand := ""
	for id in store.add_items(plan.get("specs", []), plan.get("updates", {})):
		if KitDoc.find_item(store.doc, id)["type"] == "straight_cymbal_stand":
			stand = id
	check(stand != "", "a straight cymbal stand at a clear spot")
	if stand == "":
		return
	main.select(PackedStringArray([stand]))
	await frames(main, 1)
	var counts := {}
	for t in ["multi_clamp", "side_snare_holder", "side_snare"]:
		counts[t] = _count(store, t)
	var entry: Button = main.catalog.entry_for("side_snare")
	check(entry != null, "catalog lists the side snare")
	if entry != null:
		entry.pressed.emit()
		await frames(main, 1)
	for t in counts:
		check(_count(store, t) == counts[t] + 1, "the side snare's chain added one " + t)
	var snare := KitDoc.find_item(store.doc, main.selection[0]) if main.selection.size() == 1 else {}
	check(snare.get("type", "") == "side_snare", "the side snare is selected")
	var holder := KitDoc.find_item(store.doc, snare["placement"].get("parent", "")) if not snare.is_empty() else {}
	var clamp := KitDoc.find_item(store.doc, holder["placement"].get("parent", "")) if not holder.is_empty() else {}
	check(holder.get("type", "") == "side_snare_holder", "the side snare sits in its holder")
	check(clamp.get("type", "") == "multi_clamp" and clamp["placement"].get("parent", "") == stand, "the holder's clamp is on the selected stand")
	store.undo()
	await frames(main, 1)
	for t in counts:
		check(_count(store, t) == counts[t], "one undo takes the side snare's %s back" % t)
	main.select(PackedStringArray())
	await frames(main, 1)
	for type_id in ["cocktail_drum", "sub_kick"]:
		var before := _count(store, type_id)
		var e: Button = main.catalog.entry_for(type_id)
		check(e != null, "catalog lists " + type_id)
		if e == null:
			continue
		e.pressed.emit()
		await frames(main, 1)
		check(_count(store, type_id) == before + 1, type_id + " added from its catalog entry")
		var added := KitDoc.find_item(store.doc, main.selection[0]) if main.selection.size() == 1 else {}
		check(added.get("type", "") == type_id and added["placement"]["kind"] == "floor", type_id + " stands on the floor")
		store.undo()
		main.select(PackedStringArray())
		await frames(main, 1)
		check(_count(store, type_id) == before, "one undo takes the %s back" % type_id)
	store.undo()
	await frames(main, 1)
	check(_count(store, "straight_cymbal_stand") == 0 or KitDoc.find_item(store.doc, stand).is_empty(), "the added stand undone")


## Batch 3: the marching snare comes in on its own snare stand, the tenors and
## the marching bass on their own stands; one undo takes each back.
static func _marching(main: Node) -> void:
	var store: KitStore = main.store
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	await frames(main, 2)
	var counts := {"snare_stand": _count(store, "snare_stand"), "marching_snare": _count(store, "marching_snare")}
	var entry: Button = main.catalog.entry_for("marching_snare")
	check(entry != null, "catalog lists the marching snare")
	if entry != null:
		entry.pressed.emit()
		await frames(main, 1)
		for t in counts:
			check(_count(store, t) == counts[t] + 1, "the marching snare added one " + t)
		var snare := KitDoc.find_item(store.doc, main.selection[0]) if main.selection.size() == 1 else {}
		check(snare.get("type", "") == "marching_snare", "the marching snare is selected")
		var stand := KitDoc.find_item(store.doc, snare["placement"].get("parent", "")) if not snare.is_empty() else {}
		check(stand.get("type", "") == "snare_stand", "the marching snare sits in a snare stand's basket")
		store.undo()
		main.select(PackedStringArray())
		await frames(main, 1)
		for t in counts:
			check(_count(store, t) == counts[t], "one undo takes the marching snare's %s back" % t)
	for type_id in ["marching_tenors", "marching_bass"]:
		var before := _count(store, type_id)
		var e: Button = main.catalog.entry_for(type_id)
		check(e != null, "catalog lists " + type_id)
		if e == null:
			continue
		e.pressed.emit()
		await frames(main, 1)
		check(_count(store, type_id) == before + 1, type_id + " added from its catalog entry")
		var added := KitDoc.find_item(store.doc, main.selection[0]) if main.selection.size() == 1 else {}
		check(added.get("type", "") == type_id and added["placement"]["kind"] == "floor", type_id + " stands on the floor")
		store.undo()
		main.select(PackedStringArray())
		await frames(main, 1)
		check(_count(store, type_id) == before, "one undo takes the %s back" % type_id)


## Batch 4's world drums from the catalog: the nagado stands on the floor on
## its own stand; the talking drum comes on a percussion stand's post and the
## caixa in a snare stand's basket; one undo takes each back.
static func _world(main: Node) -> void:
	var store: KitStore = main.store
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	await frames(main, 2)
	var before := _count(store, "nagado_daiko")
	var e: Button = main.catalog.entry_for("nagado_daiko")
	check(e != null, "catalog lists the nagado-daiko")
	if e != null:
		e.pressed.emit()
		await frames(main, 1)
		check(_count(store, "nagado_daiko") == before + 1, "the nagado-daiko added from its catalog entry")
		var added := KitDoc.find_item(store.doc, main.selection[0]) if main.selection.size() == 1 else {}
		check(added.get("type", "") == "nagado_daiko" and added["placement"]["kind"] == "floor", "the nagado-daiko stands on the floor")
		store.undo()
		main.select(PackedStringArray())
		await frames(main, 1)
		check(_count(store, "nagado_daiko") == before, "one undo takes the nagado-daiko back")
	for pair in [["talking_drum", "percussion_stand", "post"], ["caixa", "snare_stand", "basket"]]:
		var type_id: String = pair[0]
		var holder: String = pair[1]
		var counts := {holder: _count(store, holder), type_id: _count(store, type_id)}
		var entry: Button = main.catalog.entry_for(type_id)
		check(entry != null, "catalog lists " + type_id)
		if entry == null:
			continue
		entry.pressed.emit()
		await frames(main, 1)
		for t in counts:
			check(_count(store, t) == counts[t] + 1, "%s added one %s" % [type_id, t])
		var drum := KitDoc.find_item(store.doc, main.selection[0]) if main.selection.size() == 1 else {}
		check(drum.get("type", "") == type_id, type_id + " is selected")
		var stand := KitDoc.find_item(store.doc, drum["placement"].get("parent", "")) if not drum.is_empty() else {}
		check(stand.get("type", "") == holder and drum["placement"].get("socket", "") == pair[2], "%s sits on a %s's %s" % [type_id, holder, pair[2]])
		store.undo()
		main.select(PackedStringArray())
		await frames(main, 1)
		for t in counts:
			check(_count(store, t) == counts[t], "one undo takes the %s's %s back" % [type_id, t])


## The catalog's Room section header.
static func _room_header(main: Node) -> Button:
	for b in main.catalog.find_children("*", "Button", true, false):
		if (b as Button).text == "Room" and (b as Button).theme_type_variation == "HeaderRow":
			return b
	return null


static func _room_section_shown(main: Node) -> bool:
	var h := _room_header(main)
	var entry: Button = main.catalog.entry_for("wall_panel")
	return h != null and h.visible and entry != null and entry.visible


## A label on the Room tab reads `text`.
static func _room_says(main: Node, text: String) -> bool:
	for l in main.room_panel.find_children("*", "Label", true, false):
		if (l as Label).text == text and (l as Label).is_visible_in_tree():
			return true
	return false


static func _click(main: Node, c: Control) -> void:
	var at := c.get_global_rect().get_center().round()
	await _mouse(main, at, true)
	await _mouse(main, at, false)
	await frames(main, 2)


## The app started with --walls: the Room catalog section shows straight away.
static func _walls_start(main: Node) -> void:
	check(RoomGeometry.enabled((main.store as KitStore).doc["environment"]), "--walls starts with the walls on")
	check(main.toolbar.walls_btn.button_pressed, "the Walls button is down from the start")
	check(_room_section_shown(main), "the catalog's Room section shows from the start")
	check(main.room_view.visible and main.room_view.surface_node("back") != null, "the walls are drawn from the start")


## Room acoustics: walls on, the Room tab, a tip shown and added, a panel
## dragged onto the ceiling, the front wall fading, a stage, walls off.
static func _room(main: Node) -> void:
	var store: KitStore = main.store
	var rv: RoomView = main.room_view
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	var n0: int = store.doc["items"].size()
	check(not _room_section_shown(main), "no Room section with the walls off")
	await _click(main, main.toolbar.walls_btn)
	check(RoomGeometry.enabled(store.doc["environment"]), "the Walls button turns the walls on")
	check(_room_section_shown(main), "the catalog's Room section shows with the walls on")
	main.right_panel.show_page("room")
	await frames(main, 2)
	check(main.room_shown(), "the Room tab is on show")
	var r: Dictionary = main.room_result
	check(not r.is_empty() and _room_says(main, "%.1f s" % r.get("ringing", {}).get("mid", -1.0)), "the Room tab shows the mid ringing")
	if r.is_empty() or r["tips"].is_empty():
		check(false, "the Rock kit's practice room has tips")
		return
	await _room_once_a_frame(main)
	await _starter_keeps_the_room(main)
	# Show: every tip's spot is outlined and the camera goes to the first.
	var with_spot: int = r["tips"].filter(func(t: Dictionary) -> bool: return not t["spot"].is_empty()).size()
	check(not r["tips"][0]["spot"].is_empty(), "tip 0 has a spot")
	var cam: Camera3D = main.camera_rig.camera()
	var from := cam.global_position
	(main.room_panel.tip_row(0)["show"] as Button).pressed.emit()
	await main.get_tree().create_timer(CameraRig.TWEEN_TIME + 0.2).timeout
	await frames(main, 2)
	check(rv.spot_count() == with_spot, "one outline per tip with a spot (%d, %d)" % [rv.spot_count(), with_spot])
	check(cam.global_position.distance_to(from) > 0.1, "Show moves the camera")
	# Add: one more piece, selected, and less ringing.
	var mid: float = r["ringing"]["mid_raw"]
	(main.room_panel.tip_row(0)["add"] as Button).pressed.emit()
	await frames(main, 2)
	check(store.doc["items"].size() == n0 + 1, "Add puts one piece in the kit")
	check(main.room_result["ringing"]["mid_raw"] < mid, "the mid ringing drops (%.3f -> %.3f s)" % [mid, main.room_result["ringing"]["mid_raw"]])
	var added := KitDoc.find_item(store.doc, main.selection[0]) if main.selection.size() == 1 else {}
	check(added.get("type", "") == "wall_panel", "tip 0's wall panel is selected (%s)" % added.get("type", ""))
	if added.get("type", "") == "wall_panel":
		await _panel_to_ceiling(main, added["id"])
	store.undo()
	main.select(PackedStringArray())
	await frames(main, 2)
	check(store.doc["items"].size() == n0, "undo takes the panel out")
	check(is_equal_approx(main.room_result["ringing"]["mid_raw"], mid), "and the ringing is back")
	# Seen from the front the front wall is out of the way.
	main.set_view("front", true)
	await frames(main, 3)
	check(rv.opacity("front") < 1.0, "the front wall fades for the front view (%.2f)" % rv.opacity("front"))
	check(rv.faded_surfaces().has("front"), "the front wall is faded away")
	await _room_clicks(main)
	await _click(main, main.toolbar.stage_btn)
	check(store.doc["environment"]["mode"] == "stage", "Stage pressed")
	var title: String = main.room_result.get("verdict", {}).get("title", "")
	check(title in ["Mics needed", "Mics needed for clarity", "Loud enough on its own"], "a stage verdict ('%s')" % title)
	check(_room_says(main, title), "the Room tab shows the verdict")
	await _hall_follows_a_deck(main)
	await _click(main, main.toolbar.walls_btn)
	check(not RoomGeometry.enabled(store.doc["environment"]), "the Walls button turns the walls off")
	var drawn := false
	for s in RoomGeometry.SURFACES:
		var node: MeshInstance3D = rv.surface_node(s)
		drawn = drawn or (node != null and node.is_visible_in_tree())
	check(not drawn, "no room surface is drawn")
	check(is_zero_approx((main.stage_view.get_node("Floor") as Node3D).position.y), "the open floor is back at 0")
	var env: Dictionary = store.doc["environment"]
	var decks := StageLayout.stage_specs(env).size() + StageLayout.riser_specs(env, KitWorld.riser_base(env)).size()
	check(decks > 0 and _built(store) == decks, "the stage is laid out in decks (%d of %d)" % [_built(store), decks])
	check(store.doc["items"].size() - _built(store) == n0, "the same pieces as before the walls, beside the decks")
	check(not _room_section_shown(main), "the catalog's Room section is hidden again")
	# Back as it was for the sections after: walls off, the stage, walls on.
	for i in 3:
		store.undo()
	main.right_panel.show_page("edit")
	main.set_view("front", true)
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "three undos put the kit back")


## In a hall Deck by deck, a deck dragged past the right wall: the hall
## widens round it, and the room is drawn round the hall as it is now, the
## right wall's panel on it. Undone at the end.
static func _hall_follows_a_deck(main: Node) -> void:
	var store: KitStore = main.store
	var rv: RoomView = main.room_view
	var kv: KitView = main.kit_view
	var at_right := func(env: Dictionary, what: String) -> void:
		var mi := rv.surface_node("right")
		var f := RoomGeometry.surface_frame(env, "right")
		check(mi != null and (mi.transform * mi.mesh.get_aabb().position).distance_to(f.origin) < 1e-4, "%s: the right wall drawn where the hall has it" % what)
	store.set_setting("environment.stage.build", "decks")
	var panel := store.add_item("wall_panel", KitDoc.surface_placement("right", 3.0, 1.5))
	await frames(main, 2)
	var env: Dictionary = store.doc["environment"]
	var wall := RoomGeometry.bounds(env).end.x
	var deck := ""
	var right := -INF
	for t: Dictionary in env["surface"]:
		if t["name"] == "the stage" and float(t["x1"]) > right:
			right = float(t["x1"])
			deck = t["id"]
	check(panel != "" and deck != "", "a panel on the right wall and the stage's rightmost deck")
	var by := wall - right + 1.0
	check(store.move_floor(PackedStringArray([deck]), by, 0.0).x > by - 1e-6, "the deck dragged past the right wall")
	await frames(main, 2)
	env = store.doc["environment"]
	check(RoomGeometry.bounds(env).end.x > wall + 0.9, "the hall widens round it (%.2f -> %.2f m)" % [wall, RoomGeometry.bounds(env).end.x])
	at_right.call(env, "widened")
	if panel != "":
		check(absf(kv.node_for(panel).global_position.x - RoomGeometry.bounds(env).end.x) < 0.2, "the panel on the right wall as drawn")
	for i in 3:
		store.undo()
	await frames(main, 2)
	check(is_equal_approx(RoomGeometry.bounds(store.doc["environment"]).end.x, wall), "three undos: the hall as it was")
	at_right.call(store.doc["environment"], "undone")


## The Room tab outdoors: no room to set, the sound worked out with no walls,
## and a solid back wall right behind the drummer gets a tip whose Fix, from
## the app, swaps it for a drape. Undone at the end.
static func _outdoor_room(main: Node) -> void:
	var store: KitStore = main.store
	var panel: RoomPanel = main.room_panel
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	store.set_setting("environment.deck_set", "metric")
	store.set_setting("environment.mode", "outdoor")
	main.right_panel.show_page("room")
	await frames(main, 2)
	check(main.room_shown() and main.room_result.get("outdoor", false), "outdoors the Room tab works the sound out, with no walls")
	check(_room_says(main, OutdoorSound.NO_WALLS), "and says why there is no ringing")
	check(_room_says(main, OutdoorSound.OPEN_AIR), "in open air nothing bounces back")
	check(panel.fields.has("environment.room.playing") and not panel.fields.has("environment.room.length"), "how hard you play stays, the room's size goes")
	# The kit 2.2 m back on the stage, under a canopy whose solid back wall
	# is just behind the stage's back edge.
	var kit := PackedStringArray()
	var setting := Setting.setting_pieces(store.doc)
	for it in store.doc["items"]:
		if it["placement"]["kind"] == "floor" and not setting.has(it["id"]):
			kit.append(it["id"])
	store.move_floor(kit, 0.0, 2.2)
	store.set_setting("environment.stage.build", "decks")
	var canopy := store.add_item("roof_canopy", KitDoc.floor_placement(0.0, -0.29), {"depth": 6.6})
	var back := store.add_item("scrim_wall", KitDoc.mount_placement(canopy, "back_wall", 0.5), {"kind": "solid"})
	await frames(main, 2)
	var tips: Array = main.room_result.get("tips", [])
	check(back != "" and tips.size() == 1 and tips[0]["kind"] == "outdoor_back_wall", "a solid back wall right behind the drummer gets a tip (%d)" % tips.size())
	if back != "" and tips.size() == 1:
		check(_room_says(main, tips[0]["text"]), "the Room tab shows it")
		var fix: Button = panel.tip_row(0)["fix"]
		check(fix.is_visible_in_tree(), "with a Fix button")
		fix.pressed.emit()
		await frames(main, 2)
		check(KitDoc.find_item(store.doc, back).get("params", {}).get("kind", "") == "drape", "Fix hangs a drape there")
		check(main.room_result.get("tips", [null]).is_empty(), "and the tip goes")
	# Back as it was, a step at a time (the history may be full).
	for i in 10:
		if KitFile.serialize(store.doc) == doc0 or not store.undo():
			break
	main.right_panel.show_page("edit")
	main.set_view("front", true)
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "undone, the kit is as it was")


## The stage's controls through the real app: Build on the Kit tab turns the
## catalog's Decks entries on and off, "Start again from the sliders" lays
## the stage out again in one undo step, and the toolbar's Outdoor button
## lights alone, hides Walls and reads on the Kit tab. Undone at the end.
static func _stage_controls(main: Node) -> void:
	var store: KitStore = main.store
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.right_panel.show_page("edit")
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	store.set_setting("environment.deck_set", "metric")
	await _click(main, main.toolbar.stage_btn)
	check(store.doc["environment"]["mode"] == "stage", "Stage pressed")
	var row := func(path: String) -> ParamField:
		var p: KitSettingsPanel = main.properties.settings_panel()
		return p.fields.get(path) if p != null else null
	var choose := func(path: String, value: String) -> void:
		var f: ParamField = row.call(path)
		check(f != null, "the Kit tab has its %s row" % path)
		if f != null:
			var i := f.def.option_values().find(value)
			f.option.select(i)
			f.option.item_selected.emit(i)
	var deck: Button = main.catalog.entry_for("stage_deck")
	check(deck != null and deck.visible, "the catalog's Stage section lists the decks")
	check(deck != null and deck.disabled and deck.tooltip_text == CatalogPanel.BY_HAND_TIP, "Built for you: the Decks entry is off, saying where to turn it on")
	choose.call("environment.stage.build", "decks")
	await frames(main, 2)
	check(store.doc["environment"]["stage"]["build"] == "decks", "Build chosen Deck by deck on the Kit tab")
	check(deck != null and not deck.disabled, "Deck by deck: the catalog's Decks entry turns on")
	choose.call("environment.stage.build", "auto")
	await frames(main, 2)
	check(store.doc["environment"]["stage"]["build"] == "auto", "and Built for you again")
	check(deck != null and deck.disabled and deck.tooltip_text == CatalogPanel.BY_HAND_TIP, "Built for you: off again, with the tooltip")
	# Deck by deck, a deck taken away; the button lays the sliders' stage again.
	choose.call("environment.stage.build", "decks")
	await frames(main, 2)
	var decks := func() -> Array:
		return store.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "stage_deck" and it.get("built", "") != "riser") \
			.map(func(it: Dictionary) -> Dictionary: return it["placement"])
	var laid: Array = decks.call()
	var gone := ""
	for it: Dictionary in store.doc["items"]:
		if it["type"] == "stage_deck" and not it.has("built"):
			gone = it["id"]
			break
	store.remove(PackedStringArray([gone]))
	await frames(main, 2)
	var custom := KitFile.serialize(store.doc)
	check(gone != "" and decks.call().size() == laid.size() - 1, "a deck of your own taken away")
	var again: Button = button_reading(main.properties, KitSettingsPanel.RESTART)
	check(again != null and again.is_visible_in_tree(), "the Kit tab has \"%s\"" % KitSettingsPanel.RESTART)
	if again != null:
		again.pressed.emit()
		await frames(main, 2)
		check(decks.call() == laid, "the stage is laid from the sliders again (%d decks)" % decks.call().size())
		store.undo()
		await frames(main, 2)
		check(KitFile.serialize(store.doc) == custom, "one undo puts the custom layout back")
	# Outdoor from the toolbar.
	await _click(main, main.toolbar.outdoor_btn)
	check(store.doc["environment"]["mode"] == "outdoor", "the Outdoor button chooses Outdoor")
	var lit: Array = [main.toolbar.floor_btn, main.toolbar.stage_btn, main.toolbar.outdoor_btn].map(func(b: Button) -> bool: return b.button_pressed)
	check(lit == [false, false, true], "the Outdoor button is lit alone (%s)" % str(lit))
	check(not main.toolbar.walls_btn.visible, "Walls is hidden outdoors")
	var setting: ParamField = row.call("environment.mode")
	var reads: String = setting.option.get_item_text(setting.option.selected) if setting != null and setting.option.selected >= 0 else ""
	check(reads == "Outdoor", "the Kit tab's Setting row reads Outdoor ('%s')" % reads)
	await _click(main, main.toolbar.stage_btn)
	check(main.toolbar.walls_btn.visible and main.toolbar.stage_btn.button_pressed and not main.toolbar.outdoor_btn.button_pressed, "back on the Stage: Walls shows, Stage alone is lit")
	for i in 12:
		if KitFile.serialize(store.doc) == doc0 or not store.undo():
			break
	check(KitFile.serialize(store.doc) == doc0, "undone, the kit is as it was before the stage")
	# On a first stage, a deck clicked Deck by deck that an undo builds for
	# you again: its page is the stage's settings, and it outlives a slider
	# that takes the deck away (the selection goes to a deck still there). A
	# kit opened starts with nothing selected.
	store.set_setting("environment.deck_set", "metric")
	await _click(main, main.toolbar.stage_btn)
	choose.call("environment.stage.build", "decks")
	await frames(main, 2)
	var own := ""
	for it: Dictionary in store.doc["items"]:
		if it["type"] == "stage_deck" and not it.has("built"):
			own = it["id"]
	main.select(PackedStringArray([own]))
	await frames(main, 2)
	check(own != "" and main.properties.field("size") != null, "Deck by deck, a deck of your own on its own page")
	store.undo()
	await frames(main, 2)
	var page: KitSettingsPanel = main.properties.settings_panel()
	check(store.doc["environment"]["stage"]["build"] == "auto" and main.selection == PackedStringArray([own]) and page != null, "an undo builds it for you again, still selected: the stage's settings")
	var width: ParamField = row.call("environment.stage.width")
	check(width != null, "with the Stage width slider")
	if width != null:
		width.edit_started.emit()
		width.set_display_value(width.to_display(width.value - 2.0))
		await frames(main, 2)
		check(KitDoc.index_of(store.doc, own) < 0, "a stage 2 m narrower takes the deck away")
		var kept_up: bool = main.properties.settings_panel() == page and is_instance_valid(width) and width.is_inside_tree()
		check(main.selection.size() == 1 and kept_up, "the page and its slider stay up, on a deck still there (%s)" % main.selection)
		if is_instance_valid(width):
			width.edit_finished.emit()
		await frames(main, 1)
	var path := "user://smoke_stage.drumkit.json"
	var built_deck := ""
	for it: Dictionary in store.doc["items"]:
		if it["type"] == "stage_deck" and it.get("built", "") == "stage":
			built_deck = it["id"]
	main.select(PackedStringArray([built_deck]))
	await frames(main, 1)
	check(built_deck != "" and main.selection.size() == 1, "a built deck selected before Open")
	check(main.file_actions.save_path(path) == "", "saved " + path)
	check(main.file_actions.open_path(path) == "", "reopened " + path)
	await frames(main, 2)
	check(main.selection.is_empty(), "a kit opened starts with nothing selected (%s)" % main.selection)
	for i in 20:
		if KitFile.serialize(store.doc) == doc0 or not store.undo():
			break
	main.select(PackedStringArray())
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "undone, the kit is as it was")


## The stage built through the app indoors, on the Stage (stage_run).
static func _stage_build(main: Node) -> void:
	await stage_run(main, "stage", desktop_hands())


## The stage built through the app outdoors (stage_run), with the canopy:
## its solid back wall gets the Room tab's tip, whose Fix hangs a drape.
static func _outdoor(main: Node) -> void:
	await stage_run(main, "outdoor", desktop_hands())


## How stage_run works the app on the desktop: the mouse, and the right
## panel's pages (see stage_run).
static func desktop_hands() -> Dictionary:
	return {"page": _desk_page, "press": press, "drag": _desk_drag, "settings": _desk_settings, "point_on": _point_on}


static func _desk_page(main: Node, id: String) -> void:
	if id != "view":
		main.right_panel.show_page("edit" if id == "kit" else id)
	await frames(main, 2)


static func _desk_drag(main: Node, from: Vector2, to: Vector2) -> void:
	await _mouse(main, from, true)
	var last := from
	for i in range(1, 11):
		var p := from.lerp(to, i / 10.0).round()
		await _move_to(main, last, p)
		last = p
	await _mouse(main, last, false)
	await frames(main, 2)


static func _desk_settings(main: Node) -> KitSettingsPanel:
	return main.properties.settings_panel()


## Clicks `c`, scrolled into view first when it is in a scroll container.
static func press(main: Node, c: Control) -> void:
	var scroll := scroll_of(c)
	if scroll != null:
		scroll.ensure_control_visible(c)
		await frames(main, 3)
	await _click(main, c)


## The scroll container `c` is in, or null.
static func scroll_of(c: Control) -> ScrollContainer:
	var n := c.get_parent()
	while n != null and not n is ScrollContainer:
		n = n.get_parent()
	return n as ScrollContainer


## The stage built through the app in `mode` ("stage" or "outdoor"), with
## `hands`: {"page": shows the kit's settings ("kit"), the Room tab
## ("room") or clears the 3D view of panels ("view"); "press": presses a
## control; "drag": drags in the 3D view from one window point to another;
## "settings": the kit's settings panel on show; "point_on": a window point
## over a piece that picks it, or null}. The Setting chosen on the Kit tab
## lays a stage Built for you; its switches each bring their pieces and a
## slider step lays it again; Deck by deck its decks are yours, one dragged
## off the right edge snaps flush against it, and "Start again from the
## sliders" lays the sliders' stage in one undo step. A truss with a hoist
## on it; outdoors the canopy's back wall made solid behind the drummer
## gets the Room tab's tip, whose Fix hangs a drape. The parts list has a
## Stage group; an undo, a save and an open give the kit back as it was.
## Back as it was at the end.
static func stage_run(main: Node, mode: String, hands: Dictionary) -> void:
	var store: KitStore = main.store
	var page: Callable = hands["page"]
	var push: Callable = hands["press"]
	var panel := func() -> KitSettingsPanel:
		main.select(PackedStringArray())
		return (hands["settings"] as Callable).call(main)
	var choose := func(path: String, value: String) -> void:
		var p: KitSettingsPanel = panel.call()
		var f: ParamField = p.fields.get(path) if p != null else null
		check(f != null and f.option != null, "%s: the Kit tab has its %s row" % [mode, path])
		if f != null and f.option != null:
			var i := f.def.option_values().find(value)
			f.option.select(i)
			f.option.item_selected.emit(i)
		await frames(main, 2)
	var turn := func(path: String, on: bool) -> void:
		var p: KitSettingsPanel = panel.call()
		var f: ParamField = p.fields.get(path) if p != null else null
		check(f != null and f.check != null and f.check.is_visible_in_tree(), "%s: the Kit tab shows the %s switch" % [mode, path])
		if f != null and f.check != null:
			f.check.button_pressed = on
		await frames(main, 1)
		check(KitSettingsPanel._read(store.doc, path) == on, "%s: %s turned %s" % [mode, path, "on" if on else "off"])
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.set_view("top", true)
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	var start := "user://smoke_%s_start.drumkit.json" % mode
	check(main.file_actions.save_path(start) == "", "%s: saved %s" % [mode, start])
	store.set_setting("environment.deck_set", "metric")
	await page.call(main, "kit")
	# Built for you: the Setting row lays the stage out.
	await choose.call("environment.mode", mode)
	check(store.doc["environment"]["mode"] == mode, "%s chosen on the Kit tab" % mode)
	var env: Dictionary = store.doc["environment"]
	check(_built(store) > 0 and _built(store) == StageLayout.stage_specs(env).size(), "%s: the stage Built for you (%d decks)" % [mode, _built(store)])
	for path in ["environment.stage.stairs", "environment.stage.ramp", "environment.stage.wings", "environment.stage.skirt", "environment.riser.enabled"]:
		await turn.call(path, true)
	if mode == "outdoor":
		await turn.call("environment.stage.canopy", true)
		check(_count(store, "roof_canopy") == 1, "outdoor: the canopy over the stage")
	check(_count(store, "stage_stairs") == 1 and _count(store, "loading_ramp") == 1 and _count(store, "pa_wing") == 2,
		"%s: the stairs, the ramp and two PA wings (%d, %d, %d)" % [mode, _count(store, "stage_stairs"), _count(store, "loading_ramp"), _count(store, "pa_wing")])
	var riser: int = store.doc["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == "riser").size()
	check(riser > 0, "%s: the riser's decks (%d)" % [mode, riser])
	check(main.stage_view.skirt_runs().size() > 0, "%s: the skirt hangs round the stage" % mode)
	# The ramp off again: the back edge is clear for the canopy's back wall.
	await turn.call("environment.stage.ramp", false)
	check(_count(store, "loading_ramp") == 0, "%s: the ramp switched off goes" % mode)
	# A slider step lays the stage again, a metre narrower.
	var width: ParamField = (panel.call() as KitSettingsPanel).fields.get("environment.stage.width")
	var was_wide: float = store.doc["environment"]["stage"]["width"]
	check(width != null, "%s: the Stage width slider" % mode)
	if width != null:
		width.edit_started.emit()
		width.set_display_value(width.to_display(width.value - 1.0))
		width.edit_finished.emit()
		await frames(main, 2)
	env = store.doc["environment"]
	check(is_equal_approx(float(env["stage"]["width"]), was_wide - 1.0), "%s: a slider step 1 m narrower (%.2f m)" % [mode, env["stage"]["width"]])
	check(store.doc["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == "stage" and it["type"] == "stage_deck").size() \
		== StageLayout.stage_specs(env).filter(func(s: Dictionary) -> bool: return s["type"] == "stage_deck").size(), "%s: the decks laid again" % mode)
	# Deck by deck: the decks are yours, where they were.
	var decks := func() -> Array:
		return store.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "stage_deck" and it.get("built", "") != "riser") \
			.map(func(it: Dictionary) -> Dictionary: return it["placement"])
	var laid: Array = decks.call()
	await choose.call("environment.stage.build", "decks")
	check(store.doc["environment"]["stage"]["build"] == "decks", "%s: Deck by deck chosen" % mode)
	check(decks.call() == laid and store.doc["items"].all(func(it: Dictionary) -> bool: return it["type"] != "stage_deck" or it.get("built", "") != "stage"),
		"%s: Deck by deck, the decks are yours, where they were" % mode)
	# A deck on the right edge, clear of the PA wing, dragged off it and a
	# little back: it snaps flush against the edge, in its row.
	await page.call(main, "view")
	main.set_view("top", true)
	await frames(main, 1)
	await main.get_tree().physics_frame
	var right := -INF
	for it: Dictionary in store.doc["items"]:
		if it["type"] == "stage_deck" and not it.has("built"):
			right = maxf(right, StageDecks.footprint_of(it).end.x)
	# Zoomed out till the stage's right edge, and room past it, are in the
	# view (the camera moves at once).
	var cam: Camera3D = main.camera_rig.camera()
	for i in 8:
		var view: Rect2 = main.view_container.get_global_rect().grow(-30.0)
		var origin: Vector2 = main.view_container.get_global_rect().position
		if [-2.0, 2.5].all(func(dx: float) -> bool: return view.has_point(origin + cam.unproject_position(Vector3(right + dx, 0.6, 1.0)))):
			break
		main.camera_rig.zoom(1.5)
	var deck := ""
	var at: Variant = null
	var best := INF
	for it: Dictionary in store.doc["items"]:
		if it["type"] != "stage_deck" or it.has("built"):
			continue
		var r := StageDecks.footprint_of(it)
		if absf(r.end.x - right) > 1e-6 or absf(r.get_center().y - 1.0) >= best:
			continue
		var p: Variant = (hands["point_on"] as Callable).call(main, it["id"])
		if p != null:
			deck = it["id"]
			at = p
			best = absf(r.get_center().y - 1.0)
	check(deck != "", "%s: a deck on the stage's right edge to drag" % mode)
	if deck != "":
		# Selected first: a background piece, as a deck is, takes hold only
		# once it is.
		main.select(PackedStringArray([deck]))
		await frames(main, 2)
		at = (hands["point_on"] as Callable).call(main, deck)
		check(at != null, "%s: the deck selected can still be picked" % mode)
	if deck != "" and at != null:
		var it := KitDoc.find_item(store.doc, deck)
		var r := StageDecks.footprint_of(it)
		var x0 := float(it["placement"]["x"])
		var z0 := float(it["placement"]["z"])
		var c := Vector3(r.get_center().x, float(it["params"]["height"]), r.get_center().y)
		var by := Vector2.ZERO
		# Zoomed out till the whole drag is in the view.
		for i in 6:
			at = (hands["point_on"] as Callable).call(main, deck)
			by = cam.unproject_position(c + Vector3(r.size.x + 0.08, 0.0, 0.05)) - cam.unproject_position(c)
			var view: Rect2 = main.view_container.get_global_rect().grow(-20.0)
			if at != null and view.has_point(at) and view.has_point(at + by):
				break
			main.camera_rig.zoom(1.5)
		check(at != null, "%s: the deck to drag in the view" % mode)
		if at != null:
			await (hands["drag"] as Callable).call(main, at, at + by)
		var p: Dictionary = KitDoc.find_item(store.doc, deck)["placement"]
		check(absf(float(p["x"]) - (x0 + r.size.x)) < 1e-6 and absf(float(p["z"]) - z0) < 1e-6,
			"%s: the deck dragged off the right edge snaps flush against it (%.3f, %.3f from %.3f, %.3f; %s by %s; '%s', %s)" % [mode, p["x"], p["z"], x0, z0, at, by, main.last_toast, main.selection])
	var custom := KitFile.serialize(store.doc)
	# Start again from the sliders, one undo step.
	await page.call(main, "kit")
	var again: Button = button_reading(panel.call(), KitSettingsPanel.RESTART)
	check(again != null, "%s: the Kit tab has \"%s\"" % [mode, KitSettingsPanel.RESTART])
	if again != null:
		var before: Dictionary = store.doc
		await push.call(main, again)
		check(not is_same(store.doc, before) and decks.call() == laid, "%s: the stage is laid from the sliders again" % mode)
		if not is_same(store.doc, before):
			store.undo()
			await frames(main, 2)
			check(KitFile.serialize(store.doc) == custom, "%s: one undo puts your layout back" % mode)
	# A truss over the stage's front, a hoist on it (under the canopy
	# outdoors, whose grid it hangs from).
	var front := StageSurface.outline(store.doc["environment"], ["the stage"]).position.z
	var truss := store.add_item("box_truss", KitDoc.floor_placement(0.0, front + 0.5), {"trim": 5.0})
	var hoist := store.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5)) if truss != "" else ""
	await frames(main, 2)
	check(truss != "" and hoist != "", "%s: a truss over the stage, a hoist on it ('%s')" % [mode, main.last_toast])
	if hoist != "":
		check(main.kit_view.node_for(truss).visible and main.kit_view.node_for(hoist).visible, "%s: the truss and the hoist drawn" % mode)
	var undo_to := ""
	if mode == "outdoor":
		undo_to = await _back_wall_tip(main, hands)
	# The parts list's Stage group.
	main.open_parts_list()
	await frames(main, 1)
	var groups := {}
	for row: Dictionary in main.parts_dialog.rows():
		groups[row["category"]] = true
	check(groups.has("Stage"), "%s: the parts list has a Stage group (%s)" % [mode, groups.keys()])
	main.parts_dialog.hide()
	await frames(main, 1)
	if undo_to != "":
		store.undo()
		await frames(main, 2)
		check(KitFile.serialize(store.doc) == undo_to, "outdoor: an undo takes the drape back off")
	# Saved and opened: the kit as it was.
	var path := "user://smoke_%s_build.drumkit.json" % mode
	var saved := KitFile.serialize(store.doc)
	check(main.file_actions.save_path(path) == "", "%s: saved %s" % [mode, path])
	check(main.file_actions.open_path(path) == "", "%s: opened %s" % [mode, path])
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == saved, "%s: the kit opened is the kit saved" % mode)
	# Back as it was: the kit saved at the start opened again (in one step,
	# not one undo for each).
	check(main.file_actions.open_path(start) == "", "%s: opened %s" % [mode, start])
	main.select(PackedStringArray())
	await page.call(main, "kit")
	main.set_view("front", true)
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "%s: back as it was" % mode)


## Outdoors: the kit 2.2 m back on the stage, the canopy's back wall made
## solid right behind the drummer: the Room tab's tip, and its Fix (pressed
## with `hands`, stage_run) hangs a drape there. Returns the kit as it was
## before the Fix (KitFile.serialize), or "" when there was none to press.
static func _back_wall_tip(main: Node, hands: Dictionary) -> String:
	var store: KitStore = main.store
	var kit := PackedStringArray()
	var setting := Setting.setting_pieces(store.doc)
	for it: Dictionary in store.doc["items"]:
		if it["placement"]["kind"] == "floor" and not setting.has(it["id"]):
			kit.append(it["id"])
	check(store.move_floor(kit, 0.0, 2.2).y > 2.2 - 1e-6, "outdoor: the kit 2.2 m back")
	var canopy := ""
	for it: Dictionary in store.doc["items"]:
		if it["type"] == "roof_canopy" and it.get("built", "") == "canopy":
			canopy = it["id"]
	var back := ""
	for it: Dictionary in store.doc["items"]:
		var p: Dictionary = it["placement"]
		if it["type"] == "scrim_wall" and p["kind"] == "mount" and p["parent"] == canopy and p["socket"] == "back_wall":
			back = it["id"]
	# The canopy, Deck by deck where it was put, brought forward to the
	# stage's back edge: its back wall right behind the drummer.
	var box := StageSurface.outline(store.doc["environment"], ["the stage"])
	var reach: float = KitDoc.find_item(store.doc, canopy)["params"]["depth"] * 0.5 if canopy != "" else 0.0
	var by := box.end.z + 0.01 - (float(KitDoc.find_item(store.doc, canopy)["placement"]["z"]) + reach) if canopy != "" else 0.0
	var moved := store.move_floor(PackedStringArray([canopy]), 0.0, by) if canopy != "" else Vector2.ZERO
	check(canopy != "" and moved.y < by + 1e-6, "outdoor: the canopy brought forward %.2f m (%.2f: '%s')" % [by, moved.y, store.blocked_by])
	if back != "":
		store.update_params(back, {"kind": "solid"})
		check(KitDoc.find_item(store.doc, back)["params"]["kind"] == "solid", "outdoor: the canopy's back wall made solid")
	else:
		back = store.add_item("scrim_wall", KitDoc.mount_placement(canopy, "back_wall", 0.5), {"kind": "solid"}) if canopy != "" else ""
		check(back != "", "outdoor: a solid back wall hung on the canopy")
	await (hands["page"] as Callable).call(main, "room")
	await frames(main, 2)
	check(main.room_shown(), "outdoor: the Room tab on show")
	var tips: Array = main.room_result.get("tips", [])
	var i := -1
	for n in tips.size():
		if tips[n]["kind"] == "outdoor_back_wall":
			i = n
	check(i >= 0, "outdoor: the solid back wall gets a tip (%s)" % str(main.room_result.get("bounces", [])))
	if i < 0:
		return ""
	var before := KitFile.serialize(store.doc)
	var fix: Button = main.room_panel.tip_row(i)["fix"]
	await (hands["press"] as Callable).call(main, fix)
	await frames(main, 2)
	check(KitDoc.find_item(store.doc, back).get("params", {}).get("kind", "") == "drape", "outdoor: the tip's Fix hangs a drape there")
	check(not (main.room_result.get("tips", []) as Array).any(func(t: Dictionary) -> bool: return t["kind"] == "outdoor_back_wall"), "outdoor: and the tip goes")
	return before


## Arrangement tips on the Tips page: the ride set to Every bar from its list
## gets a tip, which Show and Fix act on; a swap between the left crash and a
## splash further out; the room tip with the walls on. Undone at the end.
static func _tips(main: Node) -> void:
	var store: KitStore = main.store
	var panel: TipsPanel = main.tips_panel
	main.catalog.set_query("")
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	var rounds: int = main.fix_rounds
	var tips_button := _page_button(main, "Tips")
	check(tips_button != null, "the right panel has a Tips button")
	if tips_button == null:
		return
	await _click(main, tips_button)
	check(main.tips_shown() and panel.is_visible_in_tree(), "the Tips button opens the Tips page")
	check(await tips_ready(main, rounds), "the Tips page works its fixes out")
	check(_tips_say(main, Arrangement.NO_TIPS), "Rock at its starting values suits how it is played")
	check(panel.effort_text() == "Effort: 0", "and its effort is 0 ('%s')" % panel.effort_text())
	await _tips_once_a_frame(main)

	# 1. The ride pushed 20 cm out is fine played often, not every bar.
	var ride := _first(store, "ride_cymbal")
	var stand: String = KitDoc.find_item(store.doc, ride)["placement"]["parent"]
	push_out(store, stand, ride, 0.2)
	await frames(main, 2)
	check(tip_index(main, ride) < 0, "the ride pushed out is still in reach played often")
	rounds = main.fix_rounds
	check(choose_importance(panel, ride, "every_bar"), "the Tips page lists the ride")
	check(Importance.of(store.doc, KitDoc.find_item(store.doc, ride)) == "every_bar", "the list sets the ride to Every bar")
	await frames(main, 2)
	var i := tip_index(main, ride)
	var label := _label_of(store, ride)
	check(i >= 0 and (main.tips_result["tips"][i]["text"] as String).begins_with(label + ": you play it every bar"), "a tip names the ride: %s" % str(main.tips_result.get("tips", []).map(func(t): return t["text"])))
	if i < 0:
		return
	check((panel.tip_row(i)["label"] as Label).text == main.tips_result["tips"][i]["text"], "the page shows the tip")
	# Fixes wait for the pause after a change, then come in a round.
	main.refresh_tips()
	rounds = main.fix_rounds
	check(main.tips_result["after"] < 0.0 and panel.effort_text().ends_with("→ …") and not (panel.tip_row(i)["fix"] as Button).visible, "a new kit's fixes are pending ('%s')" % panel.effort_text())
	check(await tips_ready(main, rounds), "the fixes are worked out after the pause")
	# Show: the camera goes to the ride, which is highlighted.
	var cam: Camera3D = main.camera_rig.camera()
	var from := cam.global_position
	await _click(main, panel.tip_row(i)["show"])
	await main.get_tree().create_timer(CameraRig.TWEEN_TIME + 0.2).timeout
	await frames(main, 2)
	check(main.kit_view.highlighted("tip") == PackedStringArray([ride]), "Show highlights the ride (%s)" % main.kit_view.highlighted("tip"))
	check(cam.global_position.distance_to(from) > 0.1, "Show moves the camera")
	check(main.camera_rig.target.distance_to(_centre_of(main, ride)) < 0.05, "to the ride")

	# 2. Fix: the effort drops, nothing overlaps, one undo takes it back.
	i = tip_index(main, ride)
	var fix: Button = panel.tip_row(i)["fix"] if i >= 0 else null
	check(fix != null and fix.is_visible_in_tree(), "the ride's tip has a Fix")
	if fix == null or not fix.is_visible_in_tree():
		return
	var effort0 := effort_number(panel)
	check(panel.effort_text() == "Effort: %d → %d after all fixes" % [effort0, roundi(main.tips_result["after"])] and main.tips_result["after"] < effort0, "the effort after all fixes is lower ('%s')" % panel.effort_text())
	var seen := PackedStringArray(["'%s', %s" % [main.tips_result["tips"][i]["text"], panel.effort_text()]])
	var before := KitFile.serialize(store.doc)
	await _click(main, fix)
	check(KitFile.serialize(store.doc) != before, "Fix changes the kit ('%s')" % main.last_toast)
	check(effort_number(panel) < effort0, "the effort drops (%d -> %d)" % [effort0, effort_number(panel)])
	seen.append("after Fix %s" % panel.effort_text())
	check(Overlap.check(store.doc, KitWorld.compute(store.doc)).is_empty(), "nothing overlaps after the fix")
	check(tip_index(main, ride) < 0, "the ride's tip is gone")
	check(main.kit_view.highlighted("tip").is_empty(), "and so is its highlight (%s)" % main.kit_view.highlighted("tip"))
	rounds = main.fix_rounds
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == before, "one undo takes the fix back")
	check(tip_index(main, ride) >= 0, "and the tip is back")
	# A fix the kit no longer allows (its stand locked in the same frame)
	# changes nothing: a toast says so and the tip says it's locked.
	check(await tips_ready(main, rounds), "the fixes are worked out again")
	i = tip_index(main, ride)
	store.set_locked(PackedStringArray([stand]), true)
	var locked := KitFile.serialize(store.doc)
	main.last_toast = ""
	main.apply_tip_fix(i)
	check(main.last_toast == Arrangement.STALE_FIX, "a stale fix shows '%s' ('%s')" % [Arrangement.STALE_FIX, main.last_toast])
	check(KitFile.serialize(store.doc) == locked, "and changes nothing")
	await frames(main, 2)
	i = tip_index(main, ride)
	check(i >= 0 and _tips_say(main, Arrangement.LOCKED) and not (panel.tip_row(i)["fix"] as Button).visible, "the locked ride's tip says it's locked, with no Fix")
	store.undo()
	store.undo()
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "three more undos: the ride as it was")
	# With no throne the page says to add one, and still sets importances.
	store.remove(PackedStringArray([_first(store, "throne")]))
	await frames(main, 2)
	check(_tips_say(main, Arrangement.NO_THRONE) and panel.effort_text() == "", "with no throne the Tips page asks for one")
	var playable: Array = store.doc["items"].filter(func(it: Dictionary) -> bool: return Importance.playable(it["type"])).map(func(it: Dictionary) -> String: return it["id"])
	check(main.tips_result.get("pieces", []).map(func(p: Dictionary) -> String: return p["id"]) == playable, "and lists the pieces in kit order")
	check(choose_importance(panel, ride, "rarely") and Importance.of(store.doc, KitDoc.find_item(store.doc, ride)) == "rarely", "where the ride can be set to Rarely")
	store.undo()
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "two undos: the throne back")

	# 3. The close left crash played rarely, a splash further out played every
	# bar: they should trade stands.
	var crash := _first(store, "crash_cymbal")
	check(choose_importance(panel, crash, "rarely"), "the Tips page lists the left crash")
	var plan := PlanAdd.plan(store.doc, "splash_cymbal", "", Vector2(-0.95, -0.2))
	var added := store.add_items(plan.get("specs", []), plan.get("updates", {}), false)
	var splash := added[added.size() - 1] if added.size() == 2 else ""
	check(splash != "" and KitDoc.find_item(store.doc, splash)["type"] == "splash_cymbal", "a splash on its own stand out on the left ('%s')" % main.last_toast)
	if splash == "":
		return
	await frames(main, 2)
	rounds = main.fix_rounds
	check(choose_importance(panel, splash, "every_bar"), "the Tips page lists the new splash")
	check(await tips_ready(main, rounds), "the swap's fix is worked out")
	i = _swap_index(main, crash, splash)
	check(i >= 0, "a swap tip for the crash and the splash: %s" % str(main.tips_result.get("tips", []).map(func(t): return t["text"])))
	if i < 0:
		return
	check((main.tips_result["tips"][i]["text"] as String).begins_with(_label_of(store, crash) + ": you rarely play it, but it has a better spot than the " + _label_of(store, splash)), "the swap's copy")
	seen.append("'%s'" % main.tips_result["tips"][i]["text"])
	await _click(main, panel.tip_row(i)["show"])
	await main.get_tree().create_timer(CameraRig.TWEEN_TIME + 0.2).timeout
	await frames(main, 2)
	check(main.kit_view.highlighted("tip") == PackedStringArray([crash, splash]), "Show highlights both")
	check(main.camera_rig.target.distance_to(_centre_of(main, splash)) < 0.05, "and goes to the splash, the more played")
	fix = panel.tip_row(i)["fix"]
	check(fix.is_visible_in_tree(), "the swap has a Fix")
	var crash_on: String = KitDoc.find_item(store.doc, crash)["placement"]["parent"]
	var splash_on: String = KitDoc.find_item(store.doc, splash)["placement"]["parent"]
	before = KitFile.serialize(store.doc)
	await _click(main, fix)
	check(KitDoc.find_item(store.doc, crash)["placement"]["parent"] == splash_on and KitDoc.find_item(store.doc, splash)["placement"]["parent"] == crash_on, "Fix swaps their stands")
	check(Overlap.check(store.doc, KitWorld.compute(store.doc)).is_empty(), "nothing overlaps after the swap")
	check(_swap_index(main, crash, splash) < 0, "the swap tip is gone")
	check(main.kit_view.highlighted("tip").is_empty(), "and so is its highlight (%s)" % main.kit_view.highlighted("tip"))
	rounds = main.fix_rounds
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == before, "one undo takes the swap back")
	# Shown again, then leaving the page takes the highlight away.
	check(await tips_ready(main, rounds), "the swap's fix is worked out again")
	i = _swap_index(main, crash, splash)
	if i >= 0:
		await _click(main, panel.tip_row(i)["show"])
		await frames(main, 2)
	check(main.kit_view.highlighted("tip") == PackedStringArray([crash, splash]), "Show again highlights both")
	await _click(main, _page_button(main, "Edit"))
	check(not main.tips_shown() and main.kit_view.highlighted("tip").is_empty(), "leaving the Tips page takes the tip highlight away")
	await _click(main, tips_button)
	check(main.tips_shown(), "back on the Tips page")
	for n in 3:
		store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "three more undos: no splash, the crash as it was")

	# 4. The walls on round a practice room, the drummer's head in the middle
	# of its length: the room tip, whose Fix moves the room round the kit.
	await _click(main, main.toolbar.walls_btn)
	check(RoomGeometry.enabled(store.doc["environment"]) and store.doc["environment"]["mode"] == "floor", "the walls are on round a practice room")
	var room: Dictionary = store.doc["environment"]["room"]
	var eye: Vector3 = BodyDims.for_kit(store.doc, KitWorld.compute(store.doc))["eye"]
	store.set_setting("environment.room.from_back", snappedf(eye.z + float(room["length"]) * 0.5 - RoomGeometry.DRUMMER_SPOT.y, 0.01))
	var bounds := RoomGeometry.bounds(store.doc["environment"])
	var along := (eye.z - bounds.position.z) / bounds.size.z
	check(along > 0.45 and along < 0.55, "the head is in the middle of the room (%.2f of its length)" % along)
	rounds = main.fix_rounds
	await frames(main, 2)
	check(await tips_ready(main, rounds), "the room tip's Fix is ready")
	var tips: Array = main.tips_result.get("tips", [])
	i = tips.size() - 1
	var text: String = tips[i]["text"] if i >= 0 else ""
	check(i >= 0 and tips[i]["kind"] == "room" and text.begins_with("Move the kit ") and text.ends_with(": in the middle of the room the low notes build up."), "the room tip comes last: '%s'" % text)
	if i < 0 or tips[i]["kind"] != "room":
		return
	check(panel.tip_row(i)["show"] == null, "the room tip has no Show")
	seen.append("'%s'" % text)
	fix = panel.tip_row(i)["fix"]
	check(fix.is_visible_in_tree(), "the room tip has a Fix")
	var from_back: float = store.doc["environment"]["room"]["from_back"]
	before = KitFile.serialize(store.doc)
	await _click(main, fix)
	check(not is_equal_approx(store.doc["environment"]["room"]["from_back"], from_back), "Fix changes From back wall (%.2f -> %.2f)" % [from_back, store.doc["environment"]["room"]["from_back"]])
	tips = main.tips_result.get("tips", [])
	check(tips.is_empty() or tips[-1]["kind"] != "room", "the room tip is gone")
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == before, "one undo takes the room's move back")
	store.undo()
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "two more undos: the walls off again")
	# Leaving the page takes the tip highlight away.
	await _click(main, _page_button(main, "Edit"))
	check(not main.tips_shown() and main.tips_result.is_empty(), "the Edit button leaves the Tips page")
	check(main.kit_view.highlighted("tip").is_empty(), "and the tip highlight goes")
	print("tips: %s; %d refreshes, %d rounds of fixes" % ["; ".join(seen), main.tips_refreshes, main.fix_rounds])
	main.set_view("front", true)
	await frames(main, 2)


## Edits faster than frames, as in a drag: the Tips page works the tips out
## at most once a frame. Undone at the end.
static func _tips_once_a_frame(main: Node) -> void:
	var store: KitStore = main.store
	var stand: String = KitDoc.find_item(store.doc, _first(store, "ride_cymbal"))["placement"]["parent"]
	var height: float = KitDoc.find_item(store.doc, stand)["params"]["height"]
	var edits := [0]
	var count := func(_reason: String) -> void: edits[0] += 1
	store.changed.connect(count)
	var before: int = main.tips_refreshes
	for n in 5:
		store.update_params(stand, {"height": height + n + 1.0})
	store.changed.disconnect(count)
	check(edits[0] == 5, "five edits to the ride's stand (%d)" % edits[0])
	check(main.tips_refreshes == before, "five edits in a frame wait for the frame's end (%d refreshes)" % (main.tips_refreshes - before))
	await frames(main, 2)
	check(main.tips_refreshes == before + 1, "and are worked out once (%d)" % (main.tips_refreshes - before))
	for n in edits[0]:
		store.undo()
	await frames(main, 2)


## Waits (up to 5 s) for the Tips page to finish a round of fixes after round
## `since`; true when it did.
static func tips_ready(main: Node, since: int) -> bool:
	var until := Time.get_ticks_msec() + 5000
	while main.fix_rounds <= since and Time.get_ticks_msec() < until:
		await frames(main, 1)
	return main.fix_rounds > since


## Moves floor item `stand` `metres` further from the drummer, along the line
## from the shoulders to piece `id`.
static func push_out(store: KitStore, stand: String, id: String, metres: float) -> void:
	var m := Arrangement.measure(store.doc, KitWorld.compute(store.doc))
	var mid: Vector3 = (m["body"]["shoulder_l"] + m["body"]["shoulder_r"]) * 0.5
	var c: Vector3 = Arrangement.entry(m, id)["centre"]
	var away: Vector2 = Vector2(c.x - mid.x, c.z - mid.z).normalized() * metres
	store.move_floor(PackedStringArray([stand]), away.x, away.y)


## Picks `value` for piece `id` in the Tips page's list, as a click on it
## would. False when the list hasn't the piece.
static func choose_importance(panel: TipsPanel, id: String, value: String) -> bool:
	var choice := panel.importance_choice(id)
	if choice == null:
		return false
	var at := Importance.VALUES.find(value)
	choice.select(at)
	choice.item_selected.emit(at)
	return true


## The index of the shown tip about piece `id` (first of its ids), -1 if none.
static func tip_index(main: Node, id: String) -> int:
	var tips: Array = main.tips_result.get("tips", [])
	for i in tips.size():
		if not tips[i]["ids"].is_empty() and tips[i]["ids"][0] == id:
			return i
	return -1


## The number on the Tips page's effort line.
static func effort_number(panel: TipsPanel) -> int:
	return int(panel.effort_text().trim_prefix("Effort: ").get_slice(" ", 0))


static func _swap_index(main: Node, less: String, more: String) -> int:
	var tips: Array = main.tips_result.get("tips", [])
	for i in tips.size():
		if tips[i]["kind"] == "swap" and tips[i]["ids"] == PackedStringArray([less, more]):
			return i
	return -1


static func _label_of(store: KitStore, id: String) -> String:
	var it := KitDoc.find_item(store.doc, id)
	return PartRegistry.get_type(it["type"]).parts_label(it["params"], store.doc["units"])


static func _centre_of(main: Node, id: String) -> Vector3:
	var e := Arrangement.entry(Arrangement.measure(main.store.doc, KitWorld.compute(main.store.doc)), id)
	return e.get("centre", Vector3.INF)


## A label on the Tips page reads `text`.
static func _tips_say(main: Node, text: String) -> bool:
	for l in main.tips_panel.find_children("*", "Label", true, false):
		if (l as Label).text == text and (l as Label).is_visible_in_tree():
			return true
	return false


## The desktop right panel's page button reading `text`.
static func _page_button(main: Node, text: String) -> Button:
	for b in main.right_panel.get_node("PageRow").get_children():
		if (b as Button).text == text:
			return b
	return null


## A starter kit chosen with the walls on replaces the kit, not the room: a
## panel keeps its id and place (KitStore.with_starter) and the walls stay
## on. Undone at the end.
static func _starter_keeps_the_room(main: Node) -> void:
	var store: KitStore = main.store
	var name0: String = store.doc["name"]
	var id := store.add_item("wall_panel", KitDoc.surface_placement("left", 1.0, 1.5))
	check(id != "", "a wall panel is hung for the starter kit")
	if id == "":
		return
	var at: Dictionary = KitDoc.find_item(store.doc, id)["placement"].duplicate(true)
	main.apply_starter("Jazz 4-piece")
	await frames(main, 2)
	check(store.doc["name"] != name0, "the starter kit is in (%s)" % store.doc["name"])
	var it := KitDoc.find_item(store.doc, id)
	check(not it.is_empty(), "the panel keeps its id")
	check(it.get("placement", {}) == at, "and its place (%s)" % it.get("placement", {}))
	check(RoomGeometry.enabled(store.doc["environment"]), "the walls stay on")
	var n: Node3D = main.kit_view.node_for(id)
	check(n != null and n.visible, "the panel is drawn")
	store.undo()
	store.undo()
	main.select(PackedStringArray())
	await frames(main, 2)
	check(store.doc["name"] == name0 and KitDoc.find_item(store.doc, id).is_empty(), "two undos: the kit back, no panel")


## Edits that come faster than frames, as in a drag: the Room tab works the
## room out at most once a frame, for the latest kit. Undone at the end.
static func _room_once_a_frame(main: Node) -> void:
	var store: KitStore = main.store
	var before: int = main.room_refreshes
	var mid: float = main.room_result["ringing"]["mid_raw"]
	for h in [2.55, 2.5, 2.45, 2.4, 2.35]:
		store.set_setting("environment.room.height", h)
	check(main.room_refreshes == before, "five edits in a frame wait for the frame's end (%d refreshes)" % (main.room_refreshes - before))
	await frames(main, 2)
	check(main.room_refreshes == before + 1, "and are worked out once (%d)" % (main.room_refreshes - before))
	var now := RoomAnalysis.compute(store.doc, KitWorld.compute(store.doc))
	check(is_equal_approx(main.room_result["ringing"]["mid_raw"], now["ringing"]["mid_raw"]), "for the last of them")
	for i in 5:
		store.undo()
	await frames(main, 2)
	check(main.room_refreshes == before + 2, "five undos: once more (%d)" % (main.room_refreshes - before))
	check(is_equal_approx(main.room_result["ringing"]["mid_raw"], mid), "and the room is back")


## Wall panels clicked in from the catalog, from the front view (its front
## wall faded): each lands on a free spot, the tips' first and then the free
## walls, and is never refused. One that lands on a surface the camera can't
## see turns the camera to it, so every one ends up in view. Undone at the end.
const ROOM_CLICKS := 8


static func _room_clicks(main: Node) -> void:
	var store: KitStore = main.store
	var rv: RoomView = main.room_view
	var entry: Button = main.catalog.entry_for("wall_panel")
	check(entry != null, "the catalog lists the wall panel")
	if entry == null:
		return
	var n0: int = store.doc["items"].size()
	var landed := PackedStringArray()
	var turned := 0
	for i in ROOM_CLICKS:
		main.set_view("front", true)
		await frames(main, 2)
		var faded: Dictionary = rv.faded_surfaces()
		var from: Vector3 = main.camera_rig.camera().global_position
		main.last_toast = ""
		entry.pressed.emit()
		await main.get_tree().create_timer(CameraRig.TWEEN_TIME + 0.2).timeout
		await frames(main, 2)
		var it := KitDoc.find_item(store.doc, main.selection[0]) if main.selection.size() == 1 else {}
		var surface: String = it.get("placement", {}).get("surface", "")
		var node: Node3D = main.kit_view.node_for(it.get("id", ""))
		check(store.doc["items"].size() == n0 + i + 1 and it.get("type", "") == "wall_panel",
			"catalog click %d adds a wall panel ('%s')" % [i + 1, main.last_toast])
		check(node != null and node.is_visible_in_tree() and not rv.faded_surfaces().has(surface),
			"click %d's panel on the %s wall is in view" % [i + 1, surface])
		landed.append(surface)
		if faded.has(surface):
			turned += 1
			check(main.camera_rig.camera().global_position.distance_to(from) > 0.1, "click %d turns the camera to the faded %s wall" % [i + 1, surface])
	check(turned > 0, "a click onto the faded front wall turns the camera (%s)" % ", ".join(landed))
	print("room clicks: %s; the camera turned %d times" % [", ".join(landed), turned])
	for i in ROOM_CLICKS:
		store.undo()
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 2)
	check(store.doc["items"].size() == n0, "undo takes the clicked panels out")


## A drag with the pointer takes the wall panel `id` up onto the ceiling,
## seen from inside the room. Undone at the end.
static func _panel_to_ceiling(main: Node, id: String) -> void:
	var store: KitStore = main.store
	var env: Dictionary = store.doc["environment"]
	var p: Dictionary = KitDoc.find_item(store.doc, id)["placement"].duplicate()
	var n := RoomGeometry.surface_frame(env, p["surface"]).basis.z
	var look := RoomGeometry.surface_point(env, p["surface"], p["u"], 1.9)
	main.camera_rig.look_at_spot(look, n + Vector3.DOWN * 0.3, 2.6, true)
	await frames(main, 3)
	await main.get_tree().physics_frame
	await main.get_tree().physics_frame
	var cam: Camera3D = main.camera_rig.camera()
	var origin: Vector2 = main.view_container.get_global_rect().position
	var a: Variant = null
	for dv: float in [0.4, 0.25, 0.1, 0.5, 0.0]:
		for du: float in [0.0, 0.3, -0.3, 0.45, -0.45]:
			var s := cam.unproject_position(RoomGeometry.surface_point(env, p["surface"], p["u"] + du, p["v"] + dv) + n * 0.1)
			if a == null and Rect2(Vector2.ZERO, Vector2(main.viewport.size)).has_point(s) and main.interaction.item_at(s) == id:
				a = origin + s
	check(a != null, "the panel can be picked from inside the room")
	# A point of the ceiling a little way in from the panel's wall.
	var at := RoomGeometry.surface_point(env, p["surface"], p["u"], RoomGeometry.size(env).y) + n * 0.4
	var to := origin + cam.unproject_position(at).round()
	check(main.view_container.get_global_rect().has_point(to), "the ceiling is in the view")
	if a == null:
		return
	var start: Vector2 = (a as Vector2).round()
	await _mouse(main, start, true)
	await _move_to(main, start, start.lerp(to, 0.5))
	await _move_to(main, start.lerp(to, 0.5), to)
	await _mouse(main, to, false)
	await frames(main, 2)
	var it := KitDoc.find_item(store.doc, id)
	check(it.get("type", "") == "ceiling_panel" and it["placement"].get("surface", "") == "ceiling",
		"the wall panel dragged onto the ceiling is a ceiling panel (%s on %s)" % [it.get("type", ""), it["placement"].get("surface", "")])
	var node: Node3D = main.kit_view.node_for(id)
	check(node != null and node.is_inside_tree(), "the ceiling panel is in the view")
	check(main.selection == PackedStringArray([id]), "and still selected")
	store.undo()
	await frames(main, 2)
	check(KitDoc.find_item(store.doc, id).get("type", "") == "wall_panel", "one undo takes the drag back")


## In High detail a holed cymbal's holes are see-through in the app: seen from
## the top, the pixel at a hole's centre is what was there before the cymbal,
## and the pixel on its bow is not.
static func _holes_see_through(main: Node) -> void:
	var store: KitStore = main.store
	var view: KitView = main.kit_view
	check(Detail.high(), "High detail for the see-through check")
	main.select(PackedStringArray())
	main.set_view("top", true)
	await frames(main, 2)
	var at := Vector2(-1.3, 0.9)
	var plan := PlanAdd.plan(store.doc, "crash_cymbal", "", at)
	var specs: Array = plan.get("specs", [])
	for spec in specs:
		if spec["type"] == "crash_cymbal":
			spec["params"] = {"size": 18, "holes": "o_zone"}
	check(specs.size() == 2 and store.try_add(specs)["reason"] == "", "room for a holed crash at a clear spot")
	var ids := store.add_items(specs)
	main.select(PackedStringArray())
	await frames(main, 3)
	var crash := ""
	for id in ids:
		if KitDoc.find_item(store.doc, id)["type"] == "crash_cymbal":
			crash = id
	var node := view.node_for(crash) if crash != "" else null
	check(node != null, "the holed crash is in the view")
	if node == null:
		return
	# The hole farthest from the stand: nothing of the stand is under it.
	var p: Dictionary = KitDoc.find_item(store.doc, crash)["params"]
	var prof := CymbalMesh.profile(Cymbal.mesh_kind("crash_cymbal", p), p["size"], p["weight"])
	var base := Vector3(at.x, 0, at.y)
	var hole := Vector3.ZERO
	var far := -1.0
	for h in CymbalHoles.layout("o_zone", p["size"]):
		var w := node.global_transform * Vector3(h.x, CymbalMesh.surface_y(prof, Vector2(h.x, h.y).length()), h.y)
		if Vector2(w.x - base.x, w.z - base.z).length() > far:
			far = Vector2(w.x - base.x, w.z - base.z).length()
			hole = w
	# A point on the bow beside it, half-way to the next hole.
	var lh := node.global_transform.affine_inverse() * hole
	var turn := Basis(Vector3.UP, PI / CymbalHoles.layout("o_zone", p["size"]).size())
	var lb := turn * Vector3(lh.x, 0, lh.z)
	var bow := node.global_transform * Vector3(lb.x, CymbalMesh.surface_y(prof, Vector2(lb.x, lb.z).length()), lb.z)
	var cam: Camera3D = main.camera_rig.camera()
	var hp := cam.unproject_position(hole).round()
	var bp := cam.unproject_position(bow).round()
	var rect := Rect2(Vector2.ZERO, Vector2(main.viewport.size))
	check(rect.has_point(hp) and rect.has_point(bp), "the holed crash is in the top view (%s, %s)" % [hp, bp])
	if not (rect.has_point(hp) and rect.has_point(bp)):
		store.undo()
		return
	var with_it: Image = await main.capture_view(1)
	store.undo()
	await frames(main, 2)
	var without: Image = await main.capture_view(1)
	var h0 := with_it.get_pixelv(Vector2i(hp))
	var h1 := without.get_pixelv(Vector2i(hp))
	var b0 := with_it.get_pixelv(Vector2i(bp))
	var b1 := without.get_pixelv(Vector2i(bp))
	var dh := maxf(absf(h0.r - h1.r), maxf(absf(h0.g - h1.g), absf(h0.b - h1.b)))
	var db := maxf(absf(b0.r - b1.r), maxf(absf(b0.g - b1.g), absf(b0.b - b1.b)))
	check(dh < 0.08, "you can see through a hole in High (%.3f)" % dh)
	check(db > 0.15, "the bow hides what's behind it (%.3f)" % db)


## Average brightness of an image, sampled every 16 pixels.
static func _mean_luminance(img: Image) -> float:
	var lum := 0.0
	var n := 0
	for y in range(0, img.get_height(), 16):
		for x in range(0, img.get_width(), 16):
			lum += img.get_pixel(x, y).get_luminance()
			n += 1
	return lum / maxi(n, 1)
