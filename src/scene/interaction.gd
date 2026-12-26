class_name Interaction
extends Node
## Mouse and keys in the 3D view. Left-click selects (Shift adds or removes);
## dragging a floor piece moves the selection (one undo step), a single deck,
## stairs, ramp, dock or PA wing going where StageSnap puts it; dragging a
## mounted piece shows free sockets to drop it on; dragging a room piece
## slides a panel over the walls and the ceiling, or takes a bass trap from
## corner to corner (one undo step); dragging the ring turns the
## selection; dragging empty space orbits, Shift-dragging box-selects (not
## the pieces built for you, nor a deck under the kit: box_picks); right
## or middle drag pans; the wheel zooms. Keys: Delete, Ctrl+Z, Ctrl+Shift+Z or
## Ctrl+Y, Ctrl+D, Q/E turn 15° (Shift 5°; a single stage piece, or pieces
## with a deck among them, a quarter turn: turn_floor), 1-4 views, Esc.

signal selection_changed(ids: PackedStringArray)
signal toast_requested(text: String)
signal view_requested(preset: String)

const DRAG_THRESHOLD := 4.0
const ITEM_MASK := 1 << (KitView.PICK_LAYER - 1)
const MARKER_MASK := 1 << (SocketMarkers.LAYER - 1)
const RING_MASK := 1 << (RotateRing.LAYER - 1)
const KEY_TURN := 15.0
const KEY_TURN_FINE := 5.0

enum Mode { NONE, HOLD, PRESS_ITEM, PRESS_EMPTY, MOVE, MOUNT, ROTATE, ORBIT, PAN, BOX, ROOM }
## How far (metres, degrees) the cursor runs ahead of a stopped piece before
## a toast says what it ran into.
const BLOCK_TOAST_M := 0.05
const BLOCK_TOAST_DEG := 5.0

var selection := PackedStringArray()
## The selected pieces laid out for you, as built_of had them at the last
## select or change (kept).
var _built_selected := {}
var store: KitStore
var kit_view: KitView
var rig: CameraRig
var container: Control
var viewport: SubViewport
var markers: SocketMarkers
var ring: RotateRing
## While its `active` is on, clicks set its points instead of selecting.
var measure: MeasureTool
## Returns the room surfaces faded out of the camera's way ({surface: true},
## RoomView.faded_surfaces): room drags and drops look through them.
var faded_surfaces := Callable()

var _mode := Mode.NONE
var _press_pos := Vector2.ZERO
var _last_pos := Vector2.ZERO
var _press_item := ""
var _press_background := ""  # a background piece under a press that has not grabbed it
var _press_shift := false
var _press_measure := false
var _plane_y := 0.0
var _changed := false
var _ring_angle := 0.0
## Where the cursor has asked a drag to take the selection, and how far it
## has gone: a piece stops where it meets another and catches up with the
## cursor once the spot under it is clear (floor metres, or ring degrees).
var _drag_want := Vector2.ZERO
var _drag_got := Vector2.ZERO
var _turn_want := 0.0
var _turn_got := 0.0
## While a drag moves or turns a single stage piece that StageSnap places
## (snaps): its floor placement when the drag took hold of it; else {}.
var _snap_start := {}
## The point (x, z) a ring drag turns the selection about.
var _turn_centre := Vector2.ZERO
## While a ring drag turns a selection with a deck in it (turns_in_quarters):
## its floor pieces' placements when the drag took hold (quarter_hold); else {}.
var _quarter_start := {}
var _block_shown := false
var _hover := ""
var _box: Panel
## A tap this close (logical px) to a piece, marker or ring still hits it.
var finger_radius := LayoutRules.FINGER_RADIUS
## While a touch step runs: how far round the touch point pick() may look.
var _pick_radius := 0.0
var _gestures := TouchGestures.new()


# --- pure helpers ----------------------------------------------------------

## What a touch gesture (TouchGestures) does here, as the mouse steps it
## stands for: ["down", pos, shift], ["move", pos], ["up", pos],
## ["zoom", factor], ["pan", rel] or ["cancel"]. A long-press is a
## Shift+press: it toggles a piece in the selection, or starts a box select
## on empty space. Spreading two fingers zooms in, as the wheel does.
static func touch_steps(g: Dictionary) -> Array:
	match String(g.get("kind", "")):
		"tap":
			return [["down", g["pos"], false], ["up", g["pos"]]]
		"hold":
			return [["down", g["pos"], true]]
		"hold_end", "drag_end":
			return [["up", g["pos"]]]
		"drag_begin":
			if g["held"]:
				return [["move", g["pos"]]]
			return [["down", g["from"], false], ["move", g["pos"]]]
		"drag_move":
			return [["move", g["pos"]]]
		"pinch":
			return [["zoom", 1.0 / float(g["factor"])]]
		"pan":
			return [["pan", g["rel"]]]
		"cancel":
			return [["cancel"]]
	return []


## A mouse event Godot made from a touch. The view reads the touch itself.
static func is_emulated(e: InputEvent) -> bool:
	return e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION


## Where a missed tap looks next: 8 directions at r/2, then at r, starting
## at +x and turning 45° at a time.
static func finger_offsets(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for ring_r in [r * 0.5, r]:
		for i in 8:
			out.append(Vector2.RIGHT.rotated(-i * PI / 4.0) * ring_r)
	return out

## Where `p` lies along a polyline, 0..1 by arc length (nearest point).
static func nearest_along(points: PackedVector3Array, p: Vector3) -> float:
	if points.size() < 2:
		return 0.0
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	if total <= 0.0:
		return 0.0
	var best_d := INF
	var best_s := 0.0
	var run := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var seg := b - a
		var l := seg.length()
		var t := 0.0 if l <= 0.0 else clampf((p - a).dot(seg) / (l * l), 0.0, 1.0)
		var d := p.distance_to(a + seg * t)
		if d < best_d - 1e-9:
			best_d = d
			best_s = run + t * l
		run += l
	return clampf(best_s / total, 0.0, 1.0)


## How far a drag from one screen point to another moves along the floor
## plane y = plane_y, as (dx, dz). Zero if either ray misses the plane.
static func floor_delta(cam: Camera3D, from_screen: Vector2, to_screen: Vector2, plane_y: float) -> Vector2:
	var a: Variant = _on_plane(cam, from_screen, plane_y)
	var b: Variant = _on_plane(cam, to_screen, plane_y)
	if a == null or b == null:
		return Vector2.ZERO
	return Vector2((b as Vector3).x - (a as Vector3).x, (b as Vector3).z - (a as Vector3).z)


static func _on_plane(cam: Camera3D, screen: Vector2, plane_y: float) -> Variant:
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	if absf(n.y) < 1e-6:
		return null
	var t := (plane_y - o.y) / n.y
	if t <= 0.0:
		return null
	return o + n * t


## Where a ray from the camera meets the room for a room piece's drag or
## drop: RoomGeometry.ray_hit on the surfaces that aren't in `faded`
## ({surface: true}), so pointing through a faded wall reaches the far one.
## {} with the walls off or when the ray meets none.
static func room_ray_hit(env: Dictionary, from: Vector3, dir: Vector3, faded: Dictionary) -> Dictionary:
	if not RoomGeometry.enabled(env):
		return {}
	var allowed := PackedStringArray()
	for surface in RoomGeometry.SURFACES:
		if not faded.has(surface):
			allowed.append(surface)
	return RoomGeometry.ray_hit(env, from, dir, allowed) if not allowed.is_empty() else {}


## Where a drag to `hit` (room_ray_hit) takes room piece `it`: a panel onto
## the wall or the ceiling hit, centred at the hit but inside the surface
## (RoomRules.clamp_panel); a trap into the corner nearest the hit. {} when
## it can't go there (a panel over the floor).
static func room_drag_placement(env: Dictionary, it: Dictionary, hit: Dictionary) -> Dictionary:
	if it["placement"]["kind"] == "corner":
		return KitDoc.corner_placement(RoomGeometry.nearest_corner(env, hit["point"]))
	var surface: String = hit["surface"]
	if not RoomGeometry.WALLS.has(surface) and surface != "ceiling":
		return {}
	var uv := RoomRules.clamp_panel(env, surface, AcousticPanel.panel_size(it["params"]), Vector2(hit["u"], hit["v"]))
	return KitDoc.surface_placement(surface, uv.x, uv.y)


## Whether a press on item `id` takes hold of it (to select and drag). A
## background piece such as a rug only does once it is selected; until then a
## drag across it orbits the view and a click selects it.
static func grabs_on_press(doc: Dictionary, id: String, sel: PackedStringArray) -> bool:
	var it := KitDoc.find_item(doc, id)
	var t := PartRegistry.get_type(it["type"]) if not it.is_empty() else null
	return t == null or not t.background or sel.has(id)


## The floor items among `ids` (optionally only unlocked ones).
static func floor_ids(doc: Dictionary, ids: PackedStringArray, unlocked_only: bool = false) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids:
		var it := KitDoc.find_item(doc, id)
		if not it.is_empty() and it["placement"]["kind"] == "floor" and not (unlocked_only and it["locked"]):
			out.append(id)
	return out


## Each of `ids` that Built for you laid out, as id -> "<built>/<type>"
## ("stage/stage_deck"): what kept_after needs to find another of its kind.
static func built_of(doc: Dictionary, ids: PackedStringArray) -> Dictionary:
	var out := {}
	for id in ids:
		var it := KitDoc.find_item(doc, id)
		if it.has("built"):
			out[id] = "%s/%s" % [it["built"], it["type"]]
	return out


## The selection `ids` as it stands in `doc` after an edit: each piece still
## there, in order. A piece gone is dropped, unless it was laid out for you
## (`built`, from built_of before the edit) and the re-lay left others of its
## kind and type: a stage slider that takes decks away drops the last ids
## (StageRules.relay), so the last of those left not already selected takes
## its place, and the stage's settings page it showed stays up.
static func kept_after(doc: Dictionary, ids: PackedStringArray, built: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids:
		if KitDoc.index_of(doc, id) >= 0:
			out.append(id)
	if out.size() == ids.size():
		return out
	out.clear()
	for id in ids:
		if KitDoc.index_of(doc, id) >= 0:
			out.append(id)
		elif built.has(id):
			var items: Array = doc["items"]
			for i in range(items.size() - 1, -1, -1):
				var it: Dictionary = items[i]
				if it.has("built") and "%s/%s" % [it["built"], it["type"]] == built[id] and not out.has(it["id"]) and not ids.has(it["id"]):
					out.append(it["id"])
					break
	return out


## Mean floor position of the floor items among `ids`, or null if none.
static func selection_centre(doc: Dictionary, ids: PackedStringArray) -> Variant:
	var sum := Vector2.ZERO
	var n := 0
	for id in floor_ids(doc, ids):
		var p: Dictionary = KitDoc.find_item(doc, id)["placement"]
		sum += Vector2(p["x"], p["z"])
		n += 1
	return sum / n if n > 0 else null


# --- setup and selection -----------------------------------------------------

func setup(p_store: KitStore, p_view: KitView, p_rig: CameraRig, p_container: Control, p_viewport: SubViewport, overlay_parent: Control) -> void:
	store = p_store
	kit_view = p_view
	rig = p_rig
	container = p_container
	viewport = p_viewport
	markers = SocketMarkers.new()
	viewport.add_child(markers)
	ring = RotateRing.new()
	viewport.add_child(ring)
	_box = Panel.new()
	_box.name = "BoxSelect"
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiTheme.box(Color(UiTheme.ACCENT, 0.12), UiTheme.ACCENT, 0, 0)
	_box.add_theme_stylebox_override("panel", style)
	_box.visible = false
	overlay_parent.add_child(_box)
	container.gui_input.connect(_on_input)
	store.changed.connect(func(_r: String) -> void: _refresh_ring())


func select(ids: PackedStringArray) -> void:
	selection = ids
	_built_selected = built_of(store.doc, ids) if store != null else {}
	_refresh_ring()
	selection_changed.emit(ids)


## The selection as it stands in the kit after a change with `reason`
## (KitStore.changed): kept_after, which then notes afresh which of those
## pieces are built for you, since an undo can build a selected deck for you
## again. A kit loaded (opened, new, a starter) starts with nothing selected.
func kept(reason: String) -> PackedStringArray:
	if reason == "load":
		_built_selected = {}
		return PackedStringArray()
	var out := kept_after(store.doc, selection, _built_selected)
	_built_selected = built_of(store.doc, out)
	return out


func toggle(id: String) -> void:
	var ids := selection.duplicate()
	var i := ids.find(id)
	if i >= 0:
		ids.remove_at(i)
	else:
		ids.append(id)
	select(ids)


func clear() -> void:
	select(PackedStringArray())


## True while a press, drag, turn, mount or box select is in progress.
func busy() -> bool:
	return _mode != Mode.NONE


func duplicate_selection() -> void:
	if selection.is_empty():
		return
	var ids := store.duplicate_items(selection)
	if ids.size() > 0:
		select(ids)


func delete_selection() -> void:
	if selection.is_empty():
		return
	store.remove(selection)
	clear()


## Moves a piece onto another mount. Returns "" or the refusal (also toasted).
func try_mount(id: String, parent_id: String, socket_id: String, along: float) -> String:
	var it := KitDoc.find_item(store.doc, id)
	if it.is_empty():
		return "That piece no longer exists."
	var spin := float(it["placement"].get("spin", 0.0)) if it["placement"]["kind"] == "mount" else 0.0
	var reason := store.set_placement(id, {"kind": "mount", "parent": parent_id, "socket": socket_id, "along": along, "spin": spin})
	if reason != "":
		toast_requested.emit(reason)
	return reason


## Turns the selection: floor pieces around their shared centre
## (turn_floor), or a single mounted piece about its mount.
func rotate_selection(degrees: float) -> void:
	var on_floor := floor_ids(store.doc, selection)
	if not on_floor.is_empty():
		if floor_ids(store.doc, selection, true).is_empty():
			toast_requested.emit("Locked pieces can't be turned.")
			return
		var reason := turn_floor(store, selection, degrees)
		if reason != "":
			toast_requested.emit(reason)
		return
	if selection.size() == 1:
		var it := KitDoc.find_item(store.doc, selection[0])
		if not it.is_empty() and it["placement"]["kind"] == "mount":
			var p: Dictionary = it["placement"].duplicate()
			p["spin"] = wrapf(float(p["spin"]) + degrees, -180.0, 180.0)
			var reason := store.set_placement(selection[0], p)
			if reason != "":
				toast_requested.emit(reason)


## Turns the floor pieces of `ids` by `degrees` about their shared centre,
## as Q/E and the turn buttons do: a single stage piece StageSnap places
## (snap_step), or pieces with a deck among them (quarter_step), a whole
## quarter turn the way asked; anything else as far as it goes
## (KitStore.rotate_floor). Returns why a quarter turn can't be made, or "".
static func turn_floor(s: KitStore, ids: PackedStringArray, degrees: float) -> String:
	if snaps(s.doc, ids):
		var p: Dictionary = KitDoc.find_item(s.doc, ids[0])["placement"]
		return snap_step(s, ids[0], p, Vector2.ZERO, signf(degrees) * 90.0)
	if turns_in_quarters(s.doc, ids):
		return quarter_step(s, quarter_hold(s.doc, ids), signf(degrees) * 90.0, selection_centre(s.doc, ids))
	s.rotate_floor(ids, degrees, selection_centre(s.doc, ids))
	return ""


## Whether turning `ids` goes in whole quarter turns, places and decks
## together: a deck stands at a quarter turn (StageRules.sync), so pieces
## with a deck on the floor among them turn so. A single stage piece
## StageSnap places turns its own way (snaps).
static func turns_in_quarters(doc: Dictionary, ids: PackedStringArray) -> bool:
	if snaps(doc, ids):
		return false
	for id in floor_ids(doc, ids):
		if KitDoc.find_item(doc, id)["type"] == "stage_deck":
			return true
	return false


## The unlocked floor pieces of `ids`, as id -> placement: what a quarter
## turn (quarter_step) turns, and from where.
static func quarter_hold(doc: Dictionary, ids: PackedStringArray) -> Dictionary:
	var out := {}
	for id in floor_ids(doc, ids, true):
		out[id] = (KitDoc.find_item(doc, id)["placement"] as Dictionary).duplicate()
	return out


## The pieces of `start` (id -> floor placement) turned about `centre` by
## `turn` degrees rounded to whole quarter turns, from those placements, as
## one checked edit (KitStore.apply_changes, which a gesture keeps in one
## undo step): all of them or none. Returns "" or why they can't turn; they
## then stay as they were.
static func quarter_step(s: KitStore, start: Dictionary, turn: float, centre: Vector2) -> String:
	var q := roundf(turn / 90.0) * 90.0
	var b := Basis(Vector3.UP, deg_to_rad(q))
	var changes: Array = []
	for id: String in start:
		var p: Dictionary = start[id]
		var v := b * Vector3(float(p["x"]) - centre.x, 0.0, float(p["z"]) - centre.y)
		changes.append({"id": id, "placement": KitDoc.floor_placement(centre.x + v.x, centre.y + v.z, wrapf(float(p["rot_y"]) + q, -180.0, 180.0))})
	return s.apply_changes(changes)


func _refresh_ring() -> void:
	if ring != null and store != null and _mode != Mode.ROTATE:
		ring.show_for(store.doc, kit_view, selection)


# --- picking -----------------------------------------------------------------

## What is under `screen`, or (for a finger) a little way round it.
func pick(screen: Vector2, mask: int) -> Dictionary:
	var hit := pick_exact(screen, mask)
	return hit if not hit.is_empty() else pick_near(screen, mask)


## What is exactly under `screen`.
func pick_exact(screen: Vector2, mask: int) -> Dictionary:
	kit_view.flush_picks()
	var cam := rig.camera()
	var from := cam.project_ray_origin(screen)
	var space := viewport.find_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(screen) * 500.0, mask))


## For a finger, which is wider than a pointer: what is a little way round
## `screen` (nothing for a mouse).
func pick_near(screen: Vector2, mask: int) -> Dictionary:
	if _pick_radius <= 0.0:
		return {}
	kit_view.flush_picks()
	var cam := rig.camera()
	var space := viewport.find_world_3d().direct_space_state
	for o in finger_offsets(_pick_radius):
		var p := screen + o
		var f := cam.project_ray_origin(p)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(f, f + cam.project_ray_normal(p) * 500.0, mask))
		if not hit.is_empty():
			return hit
	return {}


## Whether a press turns the selection: the ring exactly under the finger
## wins (as with the mouse), then a piece exactly under it, and only then the
## ring a little way round it.
static func press_on_ring(exact_ring: bool, exact_item: bool, near_ring: bool) -> bool:
	return exact_ring or (not exact_item and near_ring)


## The 3D point under the mouse: on a piece if there is one, else on the
## floor or stage surface. Null if the ray misses both.
func point_at(screen: Vector2) -> Variant:
	var hit := pick(screen, ITEM_MASK)
	if not hit.is_empty():
		return hit["position"]
	var cam := rig.camera()
	var p: Variant = _on_plane(cam, screen, 0.0)
	if p == null:
		return null
	var y := KitWorld.surface_height(store.doc["environment"], (p as Vector3).x, (p as Vector3).z)
	return _on_plane(cam, screen, y) if y != 0.0 else p


func item_at(screen: Vector2) -> String:
	var hit := pick(screen, ITEM_MASK)
	return kit_view.item_id_from(hit.get("collider")) if not hit.is_empty() else ""


## Where the ray from the camera through `screen` meets the room
## (room_ray_hit), looking through the faded surfaces.
func room_hit_at(screen: Vector2) -> Dictionary:
	var env: Dictionary = store.doc["environment"]
	if not RoomGeometry.enabled(env):
		return {}
	var cam := rig.camera()
	var faded: Dictionary = faded_surfaces.call() if faded_surfaces.is_valid() else {}
	return room_ray_hit(env, cam.project_ray_origin(screen), cam.project_ray_normal(screen), faded)


# --- mouse -------------------------------------------------------------------

func _on_input(event: InputEvent) -> void:
	if is_emulated(event):
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch_input(event)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					rig.zoom(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					rig.zoom(1.0 / 0.9)
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_left_down(mb.position, mb.shift_pressed)
				else:
					_left_up(mb.position)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				if mb.pressed and _mode == Mode.NONE:
					_mode = Mode.PAN
				elif not mb.pressed and _mode == Mode.PAN:
					_mode = Mode.NONE
	elif event is InputEventMouseMotion:
		_motion((event as InputEventMouseMotion).position, (event as InputEventMouseMotion).relative)


# --- touch -------------------------------------------------------------------

## A finger event in the view: recognised as a gesture, then run as the
## mouse steps it stands for, with finger-sized picking.
func touch_input(event: InputEvent) -> void:
	_run_touch(_gestures.feed(event, Time.get_ticks_msec()))


func _process(_delta: float) -> void:
	if _gestures.active():
		_run_touch(_gestures.tick(Time.get_ticks_msec()))


func _run_touch(gestures: Array) -> void:
	for g in gestures:
		for step in touch_steps(g):
			_pick_radius = finger_radius
			match step[0]:
				"down":
					_left_down(step[1], step[2])
				"move":
					_motion(step[1], step[1] - _last_pos)
				"up":
					_left_up(step[1])
				"zoom":
					rig.zoom(step[1])
				"pan":
					rig.pan(step[1])
				"cancel":
					cancel_drag()
					_mode = Mode.NONE
			_pick_radius = 0.0


func _left_down(pos: Vector2, shift: bool) -> void:
	_press_pos = pos
	_last_pos = pos
	_press_shift = shift
	_changed = false
	_press_measure = measure != null and measure.active and not shift
	if _press_measure:
		_mode = Mode.PRESS_EMPTY
		return
	var exact := pick_exact(pos, ITEM_MASK)
	if ring.visible and not shift and press_on_ring(not pick_exact(pos, RING_MASK).is_empty(), not exact.is_empty(), exact.is_empty() and not pick_near(pos, RING_MASK).is_empty()):
		_mode = Mode.ROTATE
		_ring_angle = _angle_on_ring(pos)
		_begin_turn(ring.centre)
		ring.set_active(true)
		store.begin_gesture()
		return
	var hit := exact if not exact.is_empty() else pick_near(pos, ITEM_MASK)
	var id := kit_view.item_id_from(hit.get("collider")) if not hit.is_empty() else ""
	_press_background = ""
	if id != "" and not shift and not grabs_on_press(store.doc, id, selection):
		_press_background = id
		id = ""
	if id == "":
		_mode = Mode.BOX if shift else Mode.PRESS_EMPTY
		return
	if shift:
		toggle(id)
		_mode = Mode.HOLD
		return
	if not selection.has(id):
		select(PackedStringArray([id]))
	_press_item = id
	_mode = Mode.PRESS_ITEM


func _motion(pos: Vector2, rel: Vector2) -> void:
	match _mode:
		Mode.NONE:
			_set_hover(item_at(pos))
		Mode.PRESS_ITEM:
			if pos.distance_to(_press_pos) >= DRAG_THRESHOLD:
				_start_item_drag()
				_motion(pos, Vector2.ZERO)
		Mode.PRESS_EMPTY:
			if pos.distance_to(_press_pos) >= DRAG_THRESHOLD:
				_mode = Mode.ORBIT
				rig.orbit(pos - _press_pos)
		Mode.ORBIT:
			rig.orbit(rel)
		Mode.PAN:
			rig.pan(rel)
		Mode.MOVE:
			var d := floor_delta(rig.camera(), _last_pos, pos, _plane_y)
			if d.length() > 0.0:
				_drag_want += d
				if not _snap_start.is_empty():
					_snap_drag(_drag_want, 0.0)
				else:
					var was := _drag_got
					_drag_got = drag_step(store, selection, _drag_want, _drag_got)
					_changed = _changed or _drag_got != was
					_toast_block(_drag_want.distance_to(_drag_got) > BLOCK_TOAST_M)
		Mode.MOUNT:
			var hit := pick(pos, MARKER_MASK)
			markers.set_hover(hit.get("collider"))
		Mode.ROOM:
			_room_drag(room_hit_at(pos))
		Mode.ROTATE:
			var a := _angle_on_ring(pos)
			var delta := rad_to_deg(wrapf(a - _ring_angle, -PI, PI))
			if absf(delta) > 0.0:
				_turn_to(_turn_want + delta)
			_ring_angle = a
		Mode.BOX:
			var r := Rect2(_press_pos, pos - _press_pos).abs()
			_box.position = r.position
			_box.size = r.size
			_box.visible = r.size.length() >= DRAG_THRESHOLD
	_last_pos = pos


## One step of a floor drag: moves the selection toward `want` (the
## cursor's offset since the press) from `got` (how far it has gone) as far
## as it can. Returns the new `got`.
static func drag_step(s: KitStore, ids: PackedStringArray, want: Vector2, got: Vector2) -> Vector2:
	var left := want - got
	if left.length() <= 0.0:
		return got
	return got + s.move_floor(ids, left.x, left.y)


## A ring drag takes hold of the selection, to turn it about `centre`.
func _begin_turn(centre: Vector2) -> void:
	_turn_want = 0.0
	_turn_got = 0.0
	_turn_centre = centre
	_snap_start = _snap_hold()
	_quarter_start = quarter_hold(store.doc, selection) if turns_in_quarters(store.doc, selection) else {}
	_block_shown = false


## One step of a ring drag: the selection turned `want` degrees in all since
## the drag took hold (_begin_turn), as far as it goes; a single stage piece
## StageSnap places where it puts it (_snap_drag); pieces with a deck among
## them by the nearest whole quarter turn (quarter_step). A refused turn is
## said once per drag.
func _turn_to(want: float) -> void:
	_turn_want = want
	if not _snap_start.is_empty():
		_snap_drag(Vector2.ZERO, _turn_want)
		return
	if not _quarter_start.is_empty():
		var q := roundf(want / 90.0) * 90.0
		if q == _turn_got:
			return
		_turn_got = q
		var before := store.doc
		var reason := quarter_step(store, _quarter_start, q, _turn_centre)
		_changed = _changed or not is_same(store.doc, before)
		if reason != "" and not _block_shown:
			_block_shown = true
			toast_requested.emit(reason)
		return
	var got := store.rotate_floor(selection, _turn_want - _turn_got, _turn_centre)
	_turn_got += got
	_changed = _changed or got != 0.0
	_toast_block(absf(_turn_want - _turn_got) > BLOCK_TOAST_DEG)


## Whether a drag of `ids` goes where StageSnap puts it: they are one deck,
## or one piece that goes to a deck's edge, on the floor.
static func snaps(doc: Dictionary, ids: PackedStringArray) -> bool:
	if ids.size() != 1:
		return false
	var it := KitDoc.find_item(doc, ids[0])
	return not it.is_empty() and it["placement"]["kind"] == "floor" and StageSnap.snaps(it["type"])


## One step of a drag of stage piece `id`: from `start`, its floor placement
## when the drag took hold of it, moved by `want` and turned by `turn`
## degrees, to where StageSnap puts it there, with what comes with it (the
## stairs' height) in the same edit (KitStore.apply_changes, which a
## gesture keeps in one undo step). Returns "" or why it can't go there; it
## then stays where it was.
static func snap_step(s: KitStore, id: String, start: Dictionary, want: Vector2, turn: float) -> String:
	var it := KitDoc.find_item(s.doc, id)
	if it.is_empty():
		return "That piece no longer exists."
	var r := StageSnap.snap(s.doc, it, float(start["x"]) + want.x, float(start["z"]) + want.y, wrapf(float(start["rot_y"]) + turn, -180.0, 180.0))
	var patch := {}
	for k in r["params"]:
		if r["params"][k] != it["params"].get(k):
			patch[k] = r["params"][k]
	var changes: Array = []
	if not patch.is_empty():
		changes.append({"id": id, "params": patch})
	changes.append({"id": id, "placement": KitDoc.floor_placement(r["x"], r["z"], r["rot_y"])})
	return s.apply_changes(changes)


## A snapped drag's step (snap_step) for the piece the drag holds; a refusal
## is said once per drag.
func _snap_drag(want: Vector2, turn: float) -> void:
	var before := store.doc
	var reason := snap_step(store, selection[0], _snap_start, want, turn)
	_changed = _changed or not is_same(store.doc, before)
	if reason != "" and not _block_shown:
		_block_shown = true
		toast_requested.emit(reason)


## The selection's placement for a snapped drag (snaps), or {}.
func _snap_hold() -> Dictionary:
	if not snaps(store.doc, selection):
		return {}
	return (KitDoc.find_item(store.doc, selection[0])["placement"] as Dictionary).duplicate()


## One step of a room piece's drag: to where the pointer meets the room
## (`hit`). A refused place keeps the last good one and, once per drag, says
## why.
func _room_drag(hit: Dictionary) -> void:
	var it := KitDoc.find_item(store.doc, _press_item)
	if it.is_empty() or hit.is_empty():
		return
	var p := room_drag_placement(store.doc["environment"], it, hit)
	if p.is_empty():
		return
	var before := store.doc
	var reason := store.set_placement(_press_item, p)
	_changed = _changed or not is_same(store.doc, before)
	if reason != "" and not _block_shown:
		_block_shown = true
		toast_requested.emit(reason)


## Once per drag, says why the selection stopped while the cursor ran on.
func _toast_block(behind: bool) -> void:
	if behind and not _block_shown and store.blocked_by != "":
		_block_shown = true
		toast_requested.emit(store.blocked_by)


func _start_item_drag() -> void:
	var it := KitDoc.find_item(store.doc, _press_item)
	if it.is_empty():
		_mode = Mode.HOLD
		return
	if it["locked"]:
		toast_requested.emit("That piece is locked. Unlock it to move it.")
		_mode = Mode.HOLD
		return
	if RoomPieces.is_room_piece(it):
		_changed = false
		_block_shown = false
		_mode = Mode.ROOM
		store.begin_gesture()
		return
	if it["placement"]["kind"] == "floor":
		var xf: Transform3D = kit_view.latest_world()["xforms"].get(_press_item, Transform3D.IDENTITY)
		_plane_y = xf.origin.y
		_drag_want = Vector2.ZERO
		_drag_got = Vector2.ZERO
		_snap_start = _snap_hold()
		_block_shown = false
		_mode = Mode.MOVE
		store.begin_gesture()
	else:
		markers.show_for(store.doc, kit_view.latest_world(), _press_item)
		if markers.count() == 0:
			toast_requested.emit("There is no free mount this piece can go on.")
		_mode = Mode.MOUNT


func _left_up(pos: Vector2) -> void:
	match _mode:
		Mode.PRESS_ITEM:
			if selection.size() > 1:
				select(PackedStringArray([_press_item]))
		Mode.PRESS_EMPTY:
			if _press_measure:
				var p: Variant = point_at(pos)
				if p != null:
					measure.click(p)
			elif _press_background != "":
				select(PackedStringArray([_press_background]))
			else:
				clear()
		Mode.MOVE, Mode.ROTATE:
			store.end_gesture()
			ring.set_active(false)
		Mode.ROOM:
			store.end_gesture()
		Mode.MOUNT:
			var hit := pick(pos, MARKER_MASK)
			var body: Object = hit.get("collider")
			markers.clear()
			if body != null and body.has_meta("parent"):
				var along := 0.5
				if body.has_meta("points"):
					along = nearest_along(body.get_meta("points"), hit["position"])
				try_mount(_press_item, body.get_meta("parent"), body.get_meta("socket"), along)
		Mode.BOX:
			_box_select(Rect2(_press_pos, pos - _press_pos).abs())
	_mode = Mode.NONE
	_refresh_ring()


func _box_select(r: Rect2) -> void:
	_box.visible = false
	if r.size.length() < DRAG_THRESHOLD:
		return
	var ids := selection.duplicate()
	for id in box_picks(store.doc, _in_box(r)):
		if not ids.has(id):
			ids.append(id)
	select(ids)


## Of the pieces `found` in a box, those a box select takes: never a piece
## built for you, which can't be moved, turned or deleted on its own; and a
## stage piece (Setting.is_stage_type: a deck, the stairs) only when the box
## holds nothing but stage pieces. So a box round the kit takes the kit (and
## its rug), not the stage under it, and a box round bare decks takes the
## decks.
static func box_picks(doc: Dictionary, found: PackedStringArray) -> PackedStringArray:
	var kit := PackedStringArray()
	var stage := PackedStringArray()
	for id in found:
		var it := KitDoc.find_item(doc, id)
		if it.is_empty() or it.get("built", "") != "":
			continue
		if Setting.is_stage_type(it["type"]):
			stage.append(id)
		else:
			kit.append(id)
	return kit if not kit.is_empty() else stage


## The pieces whose centre is inside the screen rectangle `r`, in item order;
## not a hidden one, as a click can't pick it either.
func _in_box(r: Rect2) -> PackedStringArray:
	var cam := rig.camera()
	var out := PackedStringArray()
	var xf: Dictionary = kit_view.latest_world()["xforms"]
	for it in store.doc["items"]:
		var n := kit_view.node_for(it["id"])
		if n != null and not n.visible:
			continue  # hidden, e.g. a panel on a faded wall: as unpickable as by click
		var p: Vector3 = MeshKit.aabb_of_node(n).get_center() if n != null else (xf.get(it["id"], Transform3D.IDENTITY) as Transform3D).origin
		if cam.is_position_behind(p):
			continue
		if r.has_point(cam.unproject_position(p)):
			out.append(it["id"])
	return out


## Cancels the drag in progress: moves and turns are undone, markers hidden.
func cancel_drag() -> bool:
	match _mode:
		Mode.MOVE, Mode.ROTATE:
			store.end_gesture()
			ring.set_active(false)
			if _changed:
				store.undo()
		Mode.ROOM:
			store.end_gesture()
			if _changed:
				store.undo()
		Mode.MOUNT:
			markers.clear()
		Mode.BOX:
			_box.visible = false
		Mode.NONE:
			return false
	_mode = Mode.HOLD
	return true


func _angle_on_ring(pos: Vector2) -> float:
	var p: Variant = _on_plane(rig.camera(), pos, ring.position.y)
	if p == null:
		return _ring_angle
	var v := p as Vector3
	return atan2(-(v.z - ring.centre.y), v.x - ring.centre.x)


func _set_hover(id: String) -> void:
	if id == _hover:
		return
	_hover = id
	kit_view.set_highlight(PackedStringArray([id]) if id != "" else PackedStringArray(), "hover")


# --- keys --------------------------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or store == null:
		return
	if handle_key(k):
		get_viewport().set_input_as_handled()


## Runs a shortcut. Returns true if the key did something.
func handle_key(k: InputEventKey) -> bool:
	var ctrl := k.is_command_or_control_pressed()
	match k.keycode:
		KEY_Z when ctrl:
			if k.shift_pressed:
				store.redo()
			else:
				store.undo()
		KEY_Y when ctrl:
			store.redo()
		KEY_D when ctrl and not k.echo:
			duplicate_selection()
		KEY_DELETE, KEY_BACKSPACE:
			if selection.is_empty() or k.echo:
				return false
			delete_selection()
		KEY_Q when not ctrl:
			rotate_selection(KEY_TURN_FINE if k.shift_pressed else KEY_TURN)
		KEY_E when not ctrl:
			rotate_selection(-(KEY_TURN_FINE if k.shift_pressed else KEY_TURN))
		KEY_ESCAPE:
			if cancel_drag():
				pass
			elif measure != null and measure.point_count() > 0:
				measure.clear()
			else:
				clear()
		KEY_1 when not ctrl:
			view_requested.emit("drummer")
		KEY_2 when not ctrl:
			view_requested.emit("front")
		KEY_3 when not ctrl:
			view_requested.emit("side")
		KEY_4 when not ctrl:
			view_requested.emit("top")
		_:
			return false
	return true
