extends RefCounted
## Drives the running app (main.gd) end to end in touch mode, with fingers:
## touches go in as InputEventScreenTouch and InputEventScreenDrag, and Godot
## makes the mouse events from the first finger, as on a phone. Main runs it
## instead of SmokeRunner when touch mode is on; tools/smoke.sh runs it in a
## phone held upright and sideways, a tablet held upright (phone layout) and a
## tablet held sideways. Prints "SMOKE OK" and returns true when every check
## passes; prints each failure otherwise.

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
	await frames(main, 3)
	var shell: TouchShell = main.touch_shell
	check(shell != null, "the touch layout is up")
	if shell != null:
		var want := str(main.args.get("expect-layout", ""))
		check(want == "" or main.layout_name() == want, "the layout is '%s', expected '%s'" % [main.layout_name(), want])
		await _tabs(main)
		await _parts(main)
		await _camera(main)
		await _pieces(main)
		await _buttons(main)
		await _measure(main)
		await _back(main)
		await _rotation(main)
		await _files(main)
		await _screenshot(main)
		await _room(main)
		await _stage_build(main)
		await _outdoor(main)
		await _tips(main)
		await _mics(main)
		await _quality(main)
	if _failures.is_empty():
		print("SMOKE OK")
		return true
	print("SMOKE FAILED: %d check(s)" % _failures.size())
	return false


# --- fingers -----------------------------------------------------------------

static func _finger(main: Node, pos: Vector2, pressed: bool, index: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await frames(main, 1)


static func _drag_event(index: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = rel
	e.screen_relative = rel
	Input.parse_input_event(e)


## Moves finger `index` from `from` to `to` in up to `steps` frames. Each
## step goes past the slop: on a phone the finger's first move report comes
## a frame after it lands, but under software rendering a frame here can take
## half a second, and a finger still inside the slop that long is a hold.
static func _slide(main: Node, from: Vector2, to: Vector2, index: int = 0, steps: int = 8) -> void:
	steps = clampi(int(from.distance_to(to) / (LayoutRules.SLOP + 4.0)), 1, steps)
	var last := from
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps).round()
		_drag_event(index, p, p - last)
		Input.flush_buffered_events()
		await frames(main, 1)
		last = p


## Moves two fingers at once: finger 0 from a0 to a1, finger 1 from b0 to b1.
static func _slide2(main: Node, a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2, steps: int = 8) -> void:
	var la := a0
	var lb := b0
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var pa := a0.lerp(a1, t).round()
		var pb := b0.lerp(b1, t).round()
		_drag_event(0, pa, pa - la)
		_drag_event(1, pb, pb - lb)
		Input.flush_buffered_events()
		await frames(main, 1)
		la = pa
		lb = pb


static func _tap(main: Node, pos: Vector2) -> void:
	await _finger(main, pos, true)
	await _finger(main, pos, false)


## Real time past a long-press, with the finger still.
static func _hold(main: Node) -> void:
	await main.get_tree().create_timer((LayoutRules.HOLD_MS + 200) / 1000.0).timeout
	await frames(main, 2)


## Lets the phone's panel and the camera finish sliding (0.15 s).
static func _settle(main: Node) -> void:
	await main.get_tree().create_timer(0.3).timeout
	await frames(main, 2)


# --- places ------------------------------------------------------------------

static func _centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center().round()


static func _phone(main: Node) -> bool:
	return (main.touch_shell as TouchShell).layout == LayoutRules.PHONE


## The part of the 3D view (window px) the phone's panel leaves free.
static func _free_view(main: Node) -> Rect2:
	var rect: Rect2 = main.view_container.get_global_rect()
	var inset: Vector2 = (main.touch_shell as TouchShell).view_inset()
	return Rect2(rect.position, rect.size - inset)


## True when nothing floating over the view (the selection's buttons) is at
## the window point.
static func _clear_of_buttons(main: Node, p: Vector2) -> bool:
	var actions: Control = (main.touch_shell as TouchShell).actions
	return not (actions.visible and actions.get_global_rect().grow(12).has_point(p))


## A window point in the free view over `id` that picks it, or null.
static func _point_on(main: Node, id: String) -> Variant:
	var cam: Camera3D = main.camera_rig.camera()
	var box := MeshKit.aabb_of_node(main.kit_view.node_for(id))
	var origin: Vector2 = main.view_container.get_global_rect().position
	var free := _free_view(main).grow(-8)
	for fx: float in [0.5, 0.35, 0.65, 0.2, 0.8]:
		for fz: float in [0.5, 0.35, 0.65, 0.2, 0.8]:
			var p := Vector3(lerpf(box.position.x, box.end.x, fx), box.end.y, lerpf(box.position.z, box.end.z, fz))
			if cam.is_position_behind(p):
				continue
			var s := cam.unproject_position(p).round()
			var w := origin + s
			if free.has_point(w) and _clear_of_buttons(main, w) and main.interaction.item_at(s) == id:
				return w
	return null


## A window point in the free view with no piece within a finger's reach.
static func _empty_point(main: Node) -> Variant:
	var free := _free_view(main)
	var origin: Vector2 = main.view_container.get_global_rect().position
	for f: Vector2 in [Vector2(0.5, 0.15), Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.15, 0.85), Vector2(0.85, 0.85), Vector2(0.5, 0.9)]:
		var w := (free.position + free.size * f).round()
		var ok := _clear_of_buttons(main, w)
		for d: Vector2 in [Vector2.ZERO, Vector2(40, 0), Vector2(-40, 0), Vector2(0, 40), Vector2(0, -40)]:
			ok = ok and main.interaction.item_at(w - origin + d) == ""
		if ok:
			return w
	return null


## A window point in the free view over bare floor where `type_id` could be
## dropped, or null.
static func _clear_spot(main: Node, type_id: String) -> Variant:
	var cam: Camera3D = main.camera_rig.camera()
	var origin: Vector2 = main.view_container.get_global_rect().position
	var free := _free_view(main).grow(-40)
	for p: Vector3 in [Vector3(1.1, 0, 0.5), Vector3(-1.1, 0, 0.5), Vector3(0.7, 0, 1.0), Vector3(-0.7, 0, 1.0), Vector3(0, 0, 1.3), Vector3(1.4, 0, -0.3), Vector3(-1.4, 0, -0.3)]:
		if cam.is_position_behind(p):
			continue
		var s := cam.unproject_position(p).round()
		if not free.has_point(origin + s) or main.interaction.item_at(s) != "":
			continue
		if DropPlan.compute(main.store, type_id, "", main.floor_point(s))["error"] == "":
			return origin + s
	return null


static func _page(main: Node, id: String) -> Control:
	match id:
		"parts":
			return main.catalog
		"edit":
			return main.properties
		"kit":
			return (main.touch_shell as TouchShell).kit_tab
		"tools":
			return (main.touch_shell as TouchShell).tools_tab
		"room":
			return main.room_panel
		"mics":
			return main.mics_panel
		"tips":
			return main.tips_panel
	return null


## Opens a tab by tapping it (a tablet's catalog is always open).
static func _open(main: Node, id: String) -> void:
	var shell: TouchShell = main.touch_shell
	if shell.current_tab() == id or (id == "parts" and not _phone(main)):
		return
	var strip: TabStrip = shell.strip if _phone(main) else shell.right_strip
	var b := strip.button_for(id)
	check(b != null and b.is_visible_in_tree(), "the %s tab is shown" % id)
	if b != null:
		await _tap(main, _centre(b))
		await _settle(main)


static func _close_panel(main: Node) -> void:
	var shell: TouchShell = main.touch_shell
	if _phone(main) and shell.panel.state != SlidePanel.State.CLOSED:
		shell.panel.close()
		await _settle(main)


static func _count(main: Node) -> int:
	return (main.store as KitStore).doc["items"].size()


static func _action(main: Node, tip: String) -> Button:
	for b in (main.touch_shell as TouchShell).actions.find_children("*", "Button", true, false):
		if (b as Button).tooltip_text == tip:
			return b
	return null


# --- checks ------------------------------------------------------------------

## Each tab opens its page: a phone's in the sliding panel, a tablet's in the
## right-hand panel.
static func _tabs(main: Node) -> void:
	var shell: TouchShell = main.touch_shell
	var ids: Array = ["parts", "edit", "kit", "tools", "room", "tips"] if _phone(main) else TouchShell.RIGHT_PAGES
	var window := Rect2(Vector2.ZERO, main.get_viewport_rect().size)
	for id in ids:
		await _open(main, id)
		check(shell.current_tab() == id, "tapping the %s tab opens it (open: '%s')" % [id, shell.current_tab()])
		var page := _page(main, id)
		check(page != null and page.is_visible_in_tree() and window.intersection(page.get_global_rect()).get_area() > 100.0, "the %s page shows" % id)
	if _phone(main):
		await _tap(main, _centre(shell.strip.button_for(shell.current_tab())))
		await _settle(main)
		check(shell.current_tab() == "" and shell.panel.state == SlidePanel.State.CLOSED, "tapping the open tab closes the panel")
	else:
		check(main.catalog.is_visible_in_tree(), "the tablet's catalog is always shown")


## The catalog: a tap adds a part, a hold then a drag drops one in the view,
## a drag lifted over the tabs adds nothing, and a swipe scrolls the list.
static func _parts(main: Node) -> void:
	var store: KitStore = main.store
	var shell: TouchShell = main.touch_shell
	main.select(PackedStringArray())
	main.set_view("front", true)
	await _open(main, "parts")
	main.catalog.set_query("Floor tom")
	await frames(main, 2)
	var entry: Button = main.catalog.entry_for("floor_tom")
	check(entry != null and entry.is_visible_in_tree(), "the catalog shows the floor tom")
	if entry == null:
		return
	var a := _centre(entry)
	var n := _count(main)
	await _tap(main, a)
	await frames(main, 1)
	check(_count(main) == n + 1, "tapping a catalog entry adds it (%d -> %d pieces)" % [n, _count(main)])
	if _count(main) == n + 1:
		store.undo()
	main.select(PackedStringArray())
	await frames(main, 2)
	# Hold, then drag into the view and lift: dropped there.
	var spot: Variant = _clear_spot(main, "floor_tom")
	check(spot != null, "a clear floor spot in the view")
	if spot != null:
		var at: Vector2 = spot
		var kit_before := JSON.stringify(store.doc)
		await _finger(main, a, true)
		await _hold(main)
		await _slide(main, a, at, 0, 10)
		await _settle(main)
		await _slide(main, at, at + Vector2(2, 0), 0, 1)
		at += Vector2(2, 0)
		check(main.get_viewport().gui_is_dragging(), "holding a catalog entry, then moving, drags it")
		check(main.drag_preview.visible, "the preview shows while the finger moves")
		if _phone(main):
			check(shell.panel.state == SlidePanel.State.CLOSED, "the panel slides away during the drag")
		check(JSON.stringify(store.doc) == kit_before, "dragging changes nothing yet")
		await _finger(main, at, false)
		await _settle(main)
		check(_count(main) == n + 1, "lifting over the view adds the part (%d -> %d pieces)" % [n, _count(main)])
		check(not main.drag_preview.visible, "the preview hides after the drop")
		if _phone(main):
			check(shell.panel.state != SlidePanel.State.CLOSED and shell.current_tab() == "parts", "the panel is back after the drop")
		if _count(main) == n + 1:
			store.undo()
		main.select(PackedStringArray())
		await frames(main, 2)
	# Lifted over the tab strip: nothing is added.
	var strip: TabStrip = shell.strip if _phone(main) else shell.right_strip
	var over := _centre(strip)
	await _finger(main, a, true)
	await _hold(main)
	await _slide(main, a, over, 0, 10)
	await _settle(main)
	await _slide(main, over, over + Vector2(2, 0), 0, 1)
	check(main.get_viewport().gui_is_dragging(), "a second hold-drag starts")
	await _finger(main, over + Vector2(2, 0), false)
	await _settle(main)
	check(_count(main) == n, "a drag lifted over the tabs adds nothing")
	check(not main.get_viewport().gui_is_dragging() and not main.drag_preview.visible, "the drag ends over the tabs")
	if _phone(main):
		check(shell.panel.state != SlidePanel.State.CLOSED and shell.current_tab() == "parts", "the panel is back after a drag over the tabs")
	# A vertical swipe scrolls the list and adds nothing.
	main.catalog.set_query("")
	await frames(main, 2)
	var sc: ScrollContainer = main.catalog.scroll_container()
	sc.scroll_vertical = 0
	await frames(main, 1)
	var c := _centre(sc)
	var y0 := sc.scroll_vertical
	await _finger(main, c, true)
	await _slide(main, c, c + Vector2(0, -120), 0, 8)
	var y1 := sc.scroll_vertical
	await _finger(main, c + Vector2(0, -120), false)
	await frames(main, 2)
	check(y1 > y0 + 40, "a swipe up scrolls the list (%d -> %d)" % [y0, y1])
	check(_count(main) == n and not main.get_viewport().gui_is_dragging(), "a swipe adds nothing")
	sc.scroll_vertical = 0


## The camera: one finger on empty floor orbits, a pinch zooms, two fingers
## moving together pan.
static func _camera(main: Node) -> void:
	await _close_panel(main)
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 3)
	var rig: CameraRig = main.camera_rig
	var e: Variant = _empty_point(main)
	check(e != null, "an empty spot in the view")
	if e == null:
		return
	var c: Vector2 = e
	var yaw0 := rig.yaw
	var pitch0 := rig.pitch
	await _finger(main, c, true)
	await _slide(main, c, c + Vector2(80, 0), 0, 8)
	await _finger(main, c + Vector2(80, 0), false)
	check(not is_equal_approx(rig.yaw, yaw0) or not is_equal_approx(rig.pitch, pitch0), "one finger on the floor orbits the camera (yaw %.1f -> %.1f)" % [yaw0, rig.yaw])
	check(main.selection.is_empty(), "orbiting selects nothing")
	main.set_view("front", true)
	await frames(main, 2)
	# Spread two fingers: closer.
	var d0 := rig.distance
	var l := c - Vector2(50, 0)
	var r := c + Vector2(50, 0)
	await _finger(main, l, true, 0)
	await _finger(main, r, true, 1)
	await _slide2(main, l, l - Vector2(40, 0), r, r + Vector2(40, 0))
	await _finger(main, l - Vector2(40, 0), false, 0)
	await _finger(main, r + Vector2(40, 0), false, 1)
	check(rig.distance < d0 - 0.01, "spreading two fingers zooms in (%.2f -> %.2f m)" % [d0, rig.distance])
	# Two fingers moving together: the view pans.
	var t0 := rig.target
	await _finger(main, l, true, 0)
	await _finger(main, r, true, 1)
	await _slide2(main, l, l + Vector2(0, 60), r, r + Vector2(0, 60))
	await _finger(main, l + Vector2(0, 60), false, 0)
	await _finger(main, r + Vector2(0, 60), false, 1)
	check(rig.target.distance_to(t0) > 0.01, "two fingers moving together pan the view")
	check(main.selection.is_empty(), "two-finger gestures select nothing")
	main.set_view("front", true)
	await frames(main, 2)


## Pieces: a tap selects, dragging the selected floor tom moves it as one
## undo step, a long-press adds a second piece to the selection.
static func _pieces(main: Node) -> void:
	var store: KitStore = main.store
	await _close_panel(main)
	main.select(PackedStringArray())
	main.set_view("top", true)
	await frames(main, 3)
	await main.get_tree().physics_frame
	await main.get_tree().physics_frame
	var tom := SmokeRunner._first(store, "floor_tom")
	var at: Variant = _point_on(main, tom)
	check(at != null, "the floor tom can be touched in the top view")
	if at == null:
		return
	var a: Vector2 = at
	await _tap(main, a)
	await frames(main, 1)
	check(main.selection == PackedStringArray([tom]), "tapping the floor tom selects it")
	var p0 := _floor_pos(store, tom)
	var undo0: int = store._undo.size()
	await _finger(main, a, true)
	await _slide(main, a, a + Vector2(100, 0), 0, 10)
	await _finger(main, a + Vector2(100, 0), false)
	await frames(main, 1)
	var p1 := _floor_pos(store, tom)
	check(p1.distance_to(p0) > 0.05, "dragging the floor tom moves it (%s -> %s)" % [str(p0), str(p1)])
	check(store._undo.size() == undo0 + 1, "the move is one undo step (%d)" % (store._undo.size() - undo0))
	store.undo()
	await frames(main, 2)
	check(_floor_pos(store, tom).distance_to(p0) < 1e-4, "one undo puts the floor tom back")
	# Long-press a second piece: added to the selection.
	main.select(PackedStringArray([tom]))
	await frames(main, 2)
	var snare := SmokeRunner._first(store, "snare_drum")
	var b: Variant = _point_on(main, snare)
	check(b != null, "the snare can be touched in the top view")
	if b != null:
		await _finger(main, b, true)
		await _hold(main)
		await _finger(main, b, false)
		await frames(main, 1)
		check(main.selection.has(tom) and main.selection.has(snare), "long-pressing the snare adds it to the selection (%s)" % str(main.selection))
	main.select(PackedStringArray())


static func _floor_pos(store: KitStore, id: String) -> Vector2:
	var pl: Dictionary = KitDoc.find_item(store.doc, id)["placement"]
	return Vector2(pl["x"], pl["z"])


## The buttons over the selection: turn, duplicate, delete.
static func _buttons(main: Node) -> void:
	var store: KitStore = main.store
	var shell: TouchShell = main.touch_shell
	await _close_panel(main)
	main.set_view("front", true)
	var tom := SmokeRunner._first(store, "floor_tom")
	main.select(PackedStringArray([tom]))
	await frames(main, 3)
	check(shell.actions.visible, "the selection's buttons show")
	var turn := _action(main, "Turn left 15°")
	var dup := _action(main, "Duplicate")
	var del := _action(main, "Delete")
	check(turn != null and dup != null and del != null, "turn, duplicate and delete buttons")
	if turn == null or dup == null or del == null:
		return
	var rot0: float = KitDoc.find_item(store.doc, tom)["placement"]["rot_y"]
	await _tap(main, _centre(turn))
	var rot1: float = KitDoc.find_item(store.doc, tom)["placement"]["rot_y"]
	check(is_equal_approx(rot1, wrapf(rot0 + 15.0, -180.0, 180.0)), "⟲ turns the floor tom 15° (%.1f -> %.1f)" % [rot0, rot1])
	store.undo()
	await frames(main, 2)
	var n := _count(main)
	var toms := SmokeRunner._count(store, "floor_tom")
	await _tap(main, _centre(dup))
	await frames(main, 2)
	check(SmokeRunner._count(store, "floor_tom") == toms + 1, "⧉ duplicates the floor tom")
	check(main.selection.size() == 1 and not main.selection.has(tom), "the copy is selected")
	await frames(main, 2)
	await _tap(main, _centre(del))
	await frames(main, 2)
	check(_count(main) == n and SmokeRunner._first(store, "floor_tom") == tom, "🗑 deletes the copy")
	check(main.selection.is_empty() and not shell.actions.visible, "nothing selected after deleting")


## Measuring: on in Tools, then two taps in the view; Back stops it. Then
## Mirror kit, from Tools too.
static func _measure(main: Node) -> void:
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 2)
	await _open(main, "tools")
	var b: Button = main.toolbar.measure_btn
	check(b.is_visible_in_tree(), "Tools has the measure button")
	await _tap(main, _centre(b))
	await _settle(main)
	check(main.measure_tool.active, "tapping Measure turns measuring on")
	var free := _free_view(main)
	await _tap(main, (free.position + free.size * Vector2(0.3, 0.8)).round())
	await frames(main, 1)
	await _tap(main, (free.position + free.size * Vector2(0.7, 0.8)).round())
	await frames(main, 1)
	check(main.measure_tool.point_count() == 2 and main.measure_tool.distance() > 0.05, "two taps measure a distance (%d points)" % main.measure_tool.point_count())
	check(main.selection.is_empty(), "measuring selects nothing")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(main, 2)
	check(not main.measure_tool.active and not b.button_pressed, "Back stops measuring")
	# Mirror kit, also in Tools: the hi-hat goes to the other side; undo.
	await _open(main, "tools")
	var store: KitStore = main.store
	var hat := SmokeRunner._first(store, "hihat_stand")
	var x0: float = KitDoc.find_item(store.doc, hat)["placement"]["x"] if hat != "" else 0.0
	var m: Button = main.toolbar.mirror_btn
	check(hat != "" and m.is_visible_in_tree(), "Tools has Mirror kit, and the kit a hi-hat")
	if hat != "" and m.is_visible_in_tree():
		await _tap(main, _centre(m))
		await frames(main, 1)
		var x1: float = KitDoc.find_item(store.doc, hat)["placement"]["x"]
		check(signf(x1) == -signf(x0) and absf(x0) > 0.05, "Mirror kit moves the hi-hat to the other side (x %.2f -> %.2f)" % [x0, x1])
		store.undo()
		await frames(main, 1)
		check(is_equal_approx(KitDoc.find_item(store.doc, hat)["placement"]["x"], x0), "one undo takes the mirror back")
	await _close_panel(main)


## Android's Back: closes the panel, cancels a piece drag, and with nothing
## open would save and leave.
static func _back(main: Node) -> void:
	var store: KitStore = main.store
	var shell: TouchShell = main.touch_shell
	if _phone(main):
		await _open(main, "parts")
		main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await _settle(main)
		check(shell.panel.state == SlidePanel.State.CLOSED and shell.current_tab() == "", "Back closes the panel")
	await _close_panel(main)
	main.set_view("top", true)
	await frames(main, 3)
	await main.get_tree().physics_frame
	var tom := SmokeRunner._first(store, "floor_tom")
	main.select(PackedStringArray([tom]))
	await frames(main, 2)
	var at: Variant = _point_on(main, tom)
	check(at != null, "the floor tom can be touched for Back")
	if at != null:
		var a: Vector2 = at
		var before := JSON.stringify(store.doc)
		var undo0: int = store._undo.size()
		await _finger(main, a, true)
		await _slide(main, a, a + Vector2(60, 0), 0, 6)
		check(JSON.stringify(store.doc) != before, "the floor tom follows the finger")
		main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await frames(main, 1)
		check(JSON.stringify(store.doc) == before, "Back during a move puts the kit back as it was")
		await _slide(main, a + Vector2(60, 0), a + Vector2(90, 0), 0, 3)
		await _finger(main, a + Vector2(90, 0), false)
		await frames(main, 1)
		check(JSON.stringify(store.doc) == before and store._undo.size() == undo0, "lifting the finger after Back changes nothing")
	main.select(PackedStringArray())
	await _close_panel(main)
	await frames(main, 1)
	check(BackRules.action(shell.back_state()) == "quit", "with nothing open, Back would save and leave (%s)" % BackRules.action(shell.back_state()))
	main.set_view("front", true)


## Turning the device: the layout follows, the open tab and the selection
## stay.
static func _rotation(main: Node) -> void:
	var store: KitStore = main.store
	var shell: TouchShell = main.touch_shell
	var size0: Vector2i = main.get_window().size
	var tom := SmokeRunner._first(store, "floor_tom")
	main.select(PackedStringArray([tom]))
	await _open(main, "edit")
	var lay0 := shell.layout
	var port0 := shell.portrait
	var turned := Vector2i(size0.y, size0.x)
	await _resize(main, turned)
	var want := LayoutRules.choose(Vector2(turned) / TouchMode.scale, true)
	check(shell.layout == want and shell.portrait != port0, "turning the device gives the %s layout, %s (got %s, %s)" % [want, "sideways" if port0 else "upright", shell.layout, "upright" if shell.portrait else "sideways"])
	check(shell.current_tab() == "edit", "the Edit tab stays open after turning (open: '%s')" % shell.current_tab())
	check(main.selection == PackedStringArray([tom]), "the selection stays after turning")
	await _resize(main, size0)
	check(shell.layout == lay0 and shell.portrait == port0, "turning back gives the %s layout again" % lay0)
	check(shell.current_tab() == "edit" and main.selection == PackedStringArray([tom]), "the tab and the selection stay after turning back")
	main.select(PackedStringArray())
	await _close_panel(main)


static func _resize(main: Node, to: Vector2i) -> void:
	main.get_window().size = to
	for i in 120:
		await frames(main, 1)
		if Vector2i(main.get_viewport_rect().size * TouchMode.scale) == to:
			break
	check(main.get_window().size == to, "the window turned to %s (is %s)" % [str(to), str(main.get_window().size)])
	await _settle(main)


static func _files(main: Node) -> void:
	var store: KitStore = main.store
	var n := _count(main)
	var path := "user://smoke-touch.drumkit.json"
	check(main.file_actions.save_path(path) == "", "saved " + path)
	main.file_actions.new_kit()
	await frames(main, 1)
	check(store.doc["items"].is_empty(), "a new kit is empty")
	check(main.file_actions.open_path(path) == "", "reopened " + path)
	await frames(main, 1)
	check(_count(main) == n, "the reopened kit has its %d pieces (%d)" % [n, _count(main)])


## Scrolls `c` into view in its page's `scroll` list, then taps it.
static func _tap_in(main: Node, scroll: ScrollContainer, c: Control) -> void:
	scroll.ensure_control_visible(c)
	await frames(main, 3)
	check(c.is_visible_in_tree() and c.size.x >= LayoutRules.TOUCH_TARGET - 0.5 and c.size.y >= LayoutRules.TOUCH_TARGET - 0.5,
		"%s is finger-sized (%s)" % [(c as Button).text, str(c.size)])
	await _tap(main, _centre(c))
	await _settle(main)


## A toggle on the Kit tab, tapped.
static func _tap_toggle(main: Node, b: Button) -> void:
	await _open(main, "kit")
	await _tap_in(main, (main.touch_shell as TouchShell).kit_tab.scroll_container(), b)


## Room acoustics with fingers: walls on, the Room tab, a tip added and
## undone, a stage, walls off.
static func _room(main: Node) -> void:
	var store: KitStore = main.store
	var rv: RoomView = main.room_view
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	var n0 := _count(main)
	await _tap_toggle(main, main.toolbar.walls_btn)
	check(RoomGeometry.enabled(store.doc["environment"]), "tapping Walls turns the walls on")
	check(SmokeRunner._room_header(main) != null and SmokeRunner._room_header(main).visible, "the catalog has its Room section")
	await _open(main, "room")
	var r: Dictionary = main.room_result
	check(not r.is_empty() and SmokeRunner._room_says(main, "%.1f s" % r.get("ringing", {}).get("mid", -1.0)), "the Room tab shows the mid ringing")
	if r.is_empty() or r["tips"].is_empty():
		check(false, "the practice room has tips")
		return
	var mid: float = r["ringing"]["mid_raw"]
	await _tap_in(main, main.room_panel.scroll_container(), main.room_panel.tip_row(0)["add"])
	check(_count(main) == n0 + 1, "tapping Add puts one piece in the kit (%d -> %d)" % [n0, _count(main)])
	check(main.room_result.get("ringing", {}).get("mid_raw", mid) < mid, "and the mid ringing drops")
	store.undo()
	main.select(PackedStringArray())
	await frames(main, 2)
	check(_count(main) == n0, "undo takes the panel out")
	check(is_equal_approx(main.room_result.get("ringing", {}).get("mid_raw", -1.0), mid), "and the ringing is back")
	await _tap_toggle(main, main.toolbar.stage_btn)
	check(store.doc["environment"]["mode"] == "stage", "Stage tapped")
	await _open(main, "room")
	var title: String = main.room_result.get("verdict", {}).get("title", "")
	check(title in ["Mics needed", "Mics needed for clarity", "Loud enough on its own"], "a stage verdict ('%s')" % title)
	check(SmokeRunner._room_says(main, title), "the Room tab shows the verdict")
	await _tap_toggle(main, main.toolbar.walls_btn)
	check(not RoomGeometry.enabled(store.doc["environment"]), "tapping Walls again turns them off")
	var drawn := false
	for s in RoomGeometry.SURFACES:
		var node: MeshInstance3D = rv.surface_node(s)
		drawn = drawn or (node != null and node.is_visible_in_tree())
	check(not drawn, "no room surface is drawn")
	check(is_zero_approx((main.stage_view.get_node("Floor") as Node3D).position.y), "the open floor is back at 0")
	var env: Dictionary = store.doc["environment"]
	var decks := StageLayout.stage_specs(env).size() + StageLayout.riser_specs(env, KitWorld.riser_base(env)).size()
	check(decks > 0 and SmokeRunner._built(store) == decks, "the stage is laid out in decks (%d of %d)" % [SmokeRunner._built(store), decks])
	check(_count(main) - SmokeRunner._built(store) == n0, "the same pieces as before the walls, beside the decks")
	var header := SmokeRunner._room_header(main)
	check(header != null and not header.visible, "the catalog's Room section is hidden again")
	for i in 3:
		store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "three undos put the kit back")
	await _close_panel(main)
	main.set_view("front", true)


## Outdoor with a finger on the Kit tab: it lights alone, Walls goes and
## its cell stays empty, so in and cm still share a row; the Setting row
## reads Outdoor. Undone at the end. Then, on a phone held upright, the
## stage built outdoors with fingers (_shared).
static func _outdoor(main: Node) -> void:
	var store: KitStore = main.store
	var tb: Toolbar = main.toolbar
	main.select(PackedStringArray())
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	await _tap_toggle(main, tb.outdoor_btn)
	check(store.doc["environment"]["mode"] == "outdoor", "Outdoor tapped")
	var lit: Array = [tb.floor_btn, tb.stage_btn, tb.outdoor_btn].map(func(b: Button) -> bool: return b.button_pressed)
	check(lit == [false, false, true], "Outdoor is lit alone (%s)" % str(lit))
	check(not tb.walls_btn.visible, "no Walls outdoors")
	check(is_equal_approx(tb.in_btn.global_position.y, tb.cm_btn.global_position.y) and is_equal_approx(tb.in_btn.global_position.x, tb.floor_btn.global_position.x),
		"in | cm still share a row, under Floor")
	var panel: KitSettingsPanel = (main.touch_shell as TouchShell).kit_tab.settings_panel()
	var f: ParamField = panel.fields.get("environment.mode") if panel != null else null
	check(f != null and f.option.selected >= 0 and f.option.get_item_text(f.option.selected) == "Outdoor", "the Setting row reads Outdoor")
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "undo takes the kit back indoors")
	check(tb.walls_btn.visible, "with Walls back")
	await _close_panel(main)
	if _upright_phone(main):
		await _shared(main, "outdoor")


## On a phone held upright, the stage built indoors with fingers (_shared).
static func _stage_build(main: Node) -> void:
	if _upright_phone(main):
		await _shared(main, "stage")


## Whether this is the run on a phone held upright, the smallest window: the
## stage sections (_shared) run there alone, as they take a while.
static func _upright_phone(main: Node) -> bool:
	return _phone(main) and main.get_viewport().get_visible_rect().size.x < 600.0


## The desktop run's stage section (SmokeRunner.stage_run) in `mode`, with
## fingers (_hands); its failures are this run's.
static func _shared(main: Node, mode: String) -> void:
	var before := SmokeRunner._failures.size()
	await SmokeRunner.stage_run(main, mode, _hands())
	_failures.append_array(SmokeRunner._failures.slice(before))
	await _close_panel(main)


## How SmokeRunner.stage_run works the app with fingers: the tabs, taps and
## a finger's drag.
static func _hands() -> Dictionary:
	return {"page": _hand_page, "press": _hand_press, "drag": _hand_drag, "settings": _hand_settings, "point_on": _point_on}


## The Kit tab ("kit"), the Room tab's Room half ("room"), or the view clear
## of the phone's panel ("view").
static func _hand_page(main: Node, id: String) -> void:
	if id == "view":
		await _close_panel(main)
		return
	await _open(main, id)
	var shell: TouchShell = main.touch_shell
	if id == "room" and shell.shown_page() == "mics":
		await _tap(main, _centre(_switch_half(shell, "Room")))
		await _settle(main)


## A tap on `c`, scrolled to first; it must be finger-sized (_tap_in).
static func _hand_press(main: Node, c: Control) -> void:
	var scroll := SmokeRunner.scroll_of(c)
	if scroll != null:
		await _tap_in(main, scroll, c)
	else:
		await _tap(main, _centre(c))
		await _settle(main)


static func _hand_drag(main: Node, from: Vector2, to: Vector2) -> void:
	await _finger(main, from, true)
	await _slide(main, from, to, 0, 10)
	await _finger(main, to, false)
	await frames(main, 2)


static func _hand_settings(main: Node) -> KitSettingsPanel:
	return (main.touch_shell as TouchShell).kit_tab.settings_panel()


## Arrangement tips with fingers, through the Tips tab: the ride pushed out
## and set to Every bar gets a tip; Show turns to it and Fix brings it in.
## Undone at the end.
static func _tips(main: Node) -> void:
	var store: KitStore = main.store
	var panel: TipsPanel = main.tips_panel
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	var rounds: int = main.fix_rounds
	await _open(main, "tips")
	check(main.tips_shown() and panel.is_visible_in_tree(), "the Tips tab shows the Tips page")
	check(await SmokeRunner.tips_ready(main, rounds), "the Tips page works its fixes out")
	check(panel.effort_text() == "Effort: 0", "Rock at its starting values: effort 0 ('%s')" % panel.effort_text())
	# 1. The ride pushed 20 cm out and set to Every bar from the list.
	var ride := ""
	for it in store.doc["items"]:
		if it["type"] == "ride_cymbal":
			ride = it["id"]
	var stand: String = KitDoc.find_item(store.doc, ride)["placement"]["parent"]
	SmokeRunner.push_out(store, stand, ride, 0.2)
	await frames(main, 2)
	check(SmokeRunner.tip_index(main, ride) < 0, "the ride pushed out is still in reach played often")
	rounds = main.fix_rounds
	check(SmokeRunner.choose_importance(panel, ride, "every_bar"), "the Tips page lists the ride")
	await frames(main, 2)
	var i := SmokeRunner.tip_index(main, ride)
	check(i >= 0 and (main.tips_result["tips"][i]["text"] as String).contains(": you play it every bar"), "a tip names the ride")
	check(await SmokeRunner.tips_ready(main, rounds), "the fixes are worked out after the pause")
	i = SmokeRunner.tip_index(main, ride)
	if i < 0:
		return
	var scroll := panel.scroll_container()
	var from: Vector3 = main.camera_rig.camera().global_position
	await _tap_in(main, scroll, panel.tip_row(i)["show"])
	await main.get_tree().create_timer(CameraRig.TWEEN_TIME + 0.2).timeout
	await frames(main, 2)
	check(main.kit_view.highlighted("tip") == PackedStringArray([ride]), "tapping Show highlights the ride")
	check((main.camera_rig.camera() as Camera3D).global_position.distance_to(from) > 0.1, "and turns the camera to it")
	# 2. Fix: the effort drops, nothing overlaps, one undo takes it back.
	var fix: Button = panel.tip_row(i)["fix"]
	check(fix.visible, "the ride's tip has a Fix")
	if not fix.visible:
		return
	var effort0 := SmokeRunner.effort_number(panel)
	var before := KitFile.serialize(store.doc)
	await _tap_in(main, scroll, fix)
	check(KitFile.serialize(store.doc) != before, "tapping Fix changes the kit ('%s')" % main.last_toast)
	check(SmokeRunner.effort_number(panel) < effort0, "the effort drops (%d -> %d)" % [effort0, SmokeRunner.effort_number(panel)])
	check(Overlap.check(store.doc, KitWorld.compute(store.doc)).is_empty(), "nothing overlaps after the fix")
	check(main.kit_view.highlighted("tip").is_empty(), "the ride's highlight goes with its tip")
	rounds = main.fix_rounds
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == before, "one undo takes the fix back")
	# Shown again, once the page has settled, for leaving the tab to take away.
	check(await SmokeRunner.tips_ready(main, rounds), "the fixes are worked out again")
	i = SmokeRunner.tip_index(main, ride)
	if i >= 0:
		await _tap_in(main, scroll, panel.tip_row(i)["show"])
		await frames(main, 2)
	check(main.kit_view.highlighted("tip") == PackedStringArray([ride]), "tapping Show again highlights the ride")
	if _phone(main):
		await _close_panel(main)
	else:
		await _open(main, "edit")
	check(not main.tips_shown() and main.kit_view.highlighted("tip").is_empty(), "leaving the Tips tab takes the tip highlight away")
	store.undo()
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "two more undos: the ride as it was")
	main.set_view("front", true)


## The phone's Room | Mics switch's button reading `text`, or null.
static func _switch_half(shell: TouchShell, text: String) -> Button:
	for b in shell.find_children("*", "Button", true, false):
		if (b as Button).text == text and b.get_parent().name == "RoomMicsSwitch":
			return b
	return null


## The Mics page with fingers: a phone's Room tab switched to Mics, or a
## tablet's Mics tab; on a phone Mic up the kit and a row. Undone at the end.
static func _mics(main: Node) -> void:
	var store: KitStore = main.store
	var shell: TouchShell = main.touch_shell
	var panel: MicsPanel = main.mics_panel
	main.apply_starter("Rock 5-piece")
	main.select(PackedStringArray())
	main.set_view("front", true)
	await frames(main, 2)
	var doc0 := KitFile.serialize(store.doc)
	if not _phone(main):
		await _open(main, "mics")
		check(main.mics_shown() and panel.is_visible_in_tree(), "the Mics tab opens the Mics page")
		await _open(main, "edit")
		return
	await _open(main, "room")
	var half := _switch_half(shell, "Mics")
	check(half != null and half.is_visible_in_tree(), "the Room tab has a Mics half")
	if half == null:
		return
	await _tap(main, _centre(half))
	await _settle(main)
	check(main.mics_shown() and panel.is_visible_in_tree(), "tapping Mics shows the Mics page")
	var scroll := panel.scroll_container()
	await _tap_in(main, scroll, SmokeRunner.button_reading(panel, "Mic up the kit"))
	var rows := InputList.rows(store.doc, main.kit_view.latest_world())
	check(SmokeRunner.mic_result(panel).begins_with("Placed "), "tapping Mic up the kit says what it did ('%s')" % SmokeRunner.mic_result(panel))
	# The Rock kit's eight: kick, snare, hi-hat, three toms, two overheads.
	check(rows.size() == 8 and SmokeRunner.mic_rows(panel).size() == rows.size(), "and lists the inputs (%d)" % rows.size())
	var tabs: int = shell.strip.find_children("*", "Button", true, false).size()
	check(tabs == 6, "the tab bar still has six tabs (%d)" % tabs)
	if not rows.is_empty():
		await _tap_in(main, scroll, panel.row_button(0))
		check(main.selection == PackedStringArray([rows[0]["id"]]), "tapping a row selects its mic (%s)" % main.selection)
		check(shell.current_tab() == "edit", "and opens Edit ('%s')" % shell.current_tab())
	# Back on the Room half, as the next run of this tab expects.
	await _open(main, "room")
	await _tap(main, _centre(_switch_half(shell, "Room")))
	await _settle(main)
	await _close_panel(main)
	main.select(PackedStringArray())
	store.undo()
	await frames(main, 2)
	check(KitFile.serialize(store.doc) == doc0, "one undo takes the mics out")


## High detail says it is building, the effects a phone's renderer lacks are
## listed as unavailable, and it goes back to Normal.
## A screenshot frames the kit as with no panel open, whichever panel is open
## (Screenshot itself lives in the Tools panel).
static func _screenshot(main: Node) -> void:
	main.select(PackedStringArray())
	await _close_panel(main)
	await _settle(main)
	var bare: Image = await main.capture_view(1)
	await _open(main, "tools")
	var with_panel: Image = await main.capture_view(1)
	var d := _image_diff(bare, with_panel)
	check(d < 0.01, "a screenshot with the Tools panel open frames the kit as with none (%.4f)" % d)
	await _close_panel(main)


## Mean difference in brightness between two pictures, sampled every 8 px
## (1 when their sizes differ).
static func _image_diff(a: Image, b: Image) -> float:
	if a.get_size() != b.get_size():
		return 1.0
	var d := 0.0
	var n := 0
	for y in range(0, a.get_height(), 8):
		for x in range(0, a.get_width(), 8):
			d += absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance())
			n += 1
	return d / maxi(n, 1)


static func _quality(main: Node) -> void:
	main.set_detail("high")
	var seen := false
	for i in 900:
		seen = seen or main.last_toast == main.BUILDING_HIGH
		if Detail.high():
			break
		await frames(main, 1)
	seen = seen or main.last_toast == main.BUILDING_HIGH
	check(Detail.high(), "High detail on")
	check(seen, "High detail shows the toast '%s' (last: '%s')" % [main.BUILDING_HIGH, main.last_toast])
	for renderer in ["mobile", "gl_compatibility"]:
		for k in ["ambient_occlusion", "screen_reflections", "bounced_light"]:
			check(QualityRules.unavailable_reason(k, renderer, "normal") != "", "%s is unavailable with the %s renderer" % [k, renderer])
	await main.set_detail("normal")
	await frames(main, 2)
	check(not Detail.high(), "back to Normal")
