class_name SlidePanel
extends Control
## The phone's sliding panel: it holds the tab pages and shows one at a time.
##
## Upright it slides up from the bottom of its parent and has three heights
## (closed, half, full), with a handle to drag it between them. Sideways
## (side = true) it slides in from the right edge and is either closed or open.
##
## It sizes itself from its parent's rect, so its parent should be a plain
## Control (not a Container) that clips its contents. It animates only while
## inside the tree; detached, it takes the final size at once.

enum State { CLOSED, HALF, FULL }

signal state_changed(state: int, page: String)

const SLIDE_TIME := 0.15
const GRIP_SIZE := Vector2(40, 5)

var side := false:
	set(v):
		side = v
		_handle.visible = not v
		if v and state == State.HALF:
			_set_state(State.FULL)
		_snap_now()
var state := State.CLOSED
var page := ""

var _body := PanelContainer.new()
var _handle := Control.new()
var _scroll := ScrollContainer.new()
var _pages_box := VBoxContainer.new()
var _pages := {}
var _shown := 0.0          # px of the panel on screen: height upright, width sideways
var _dragging := false
var _tween: Tween
var _memory := []          # [state, page] kept by hide_for_drag
var _keyboard_h := 0.0
var _keyboard_raised := false  # went FULL for the keyboard, from HALF
var _keyboard_gap := Control.new()  # room under the pages for the keyboard

func _init() -> void:
	clip_contents = true
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_body)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	_body.add_child(box)
	# The handle row is a full touch target tall; the grip drawn in it is small.
	_handle.custom_minimum_size.y = LayoutRules.TOUCH_TARGET
	_handle.mouse_default_cursor_shape = Control.CURSOR_VSIZE
	_handle.gui_input.connect(_on_handle_input)
	_handle.draw.connect(_draw_grip)
	box.add_child(_handle)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_scroll)
	_pages_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pages_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_pages_box)
	_keyboard_gap.name = "KeyboardGap"
	_keyboard_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pages_box.add_child(_keyboard_gap)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			var host := get_parent() as Control
			if host and not host.resized.is_connected(_on_host_resized):
				host.resized.connect(_on_host_resized)
			_snap_now()
		NOTIFICATION_EXIT_TREE:
			var host := get_parent() as Control
			if host and host.resized.is_connected(_on_host_resized):
				host.resized.disconnect(_on_host_resized)

# --- Pages -------------------------------------------------------------------

func add_page(id: String, c: Control) -> void:
	if _pages.has(id):
		take_page(id).queue_free()
	if c.get_parent():
		c.get_parent().remove_child(c)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.visible = id == page
	_pages[id] = c
	_pages_box.add_child(c)
	_pages_box.move_child(_keyboard_gap, -1)

## Removes the page and returns it, without a parent. Closes the panel first
## if that page is showing.
func take_page(id: String) -> Control:
	if not _pages.has(id):
		return null
	if page == id:
		close()
		page = ""
	var c: Control = _pages[id]
	_pages.erase(id)
	_pages_box.remove_child(c)
	c.visible = true
	return c

func has_page(id: String) -> bool:
	return _pages.has(id)

# --- Opening and closing ------------------------------------------------------

## A tab press: opens id (half height, or fully when sideways), or closes the
## panel if id is already showing.
func toggle(id: String) -> void:
	if state != State.CLOSED and page == id:
		close()
	else:
		open(id, State.FULL if side else State.HALF)

func open(id: String, s: int = State.HALF) -> void:
	if not _pages.has(id):
		return
	if s == State.CLOSED:
		close()
		return
	if side:
		s = State.FULL
	var changed := s != state or id != page
	page = id
	for key: String in _pages:
		(_pages[key] as Control).visible = key == id
	state = s as State
	visible = true
	_slide()
	if changed:
		state_changed.emit(state, page)

func close() -> void:
	if state == State.CLOSED:
		return
	_set_state(State.CLOSED)

# --- Dragging the handle ----------------------------------------------------

## Moves the panel's edge by rel px (upright: a finger's y movement; sideways:
## its x movement). Positive rel shrinks the panel.
func drag_handle(rel: float) -> void:
	_dragging = true
	_stop_tween()
	var host := _host_size()
	var most := side_width(host.x) if side else host.y
	_shown = clampf(_shown - rel, 0.0, most)
	_layout()

## Ends a handle drag: snaps to the nearest state.
func release_handle() -> void:
	if not _dragging:
		return
	_dragging = false
	var host := _host_size()
	var s: int
	if side:
		s = State.FULL if _shown >= side_width(host.x) * 0.5 else State.CLOSED
	else:
		s = snap(_shown, host.y)
	if s == state:
		_slide()
	else:
		_set_state(s)

# --- Catalog drags --------------------------------------------------------------

## Slides the panel away while a part is dragged out of it. A second call
## before restore_after_drag keeps what the first one remembered.
func hide_for_drag() -> void:
	if _memory.is_empty():
		_memory = [state, page]
	close()

## The on-screen keyboard is `h` logical px tall (0: hidden). While it is up
## a half-height panel goes full height, the pages leave room under them for
## it, and the field being edited is scrolled into view; when it goes, a
## panel raised for it goes back to half height.
func set_keyboard_height(h: float) -> void:
	h = maxf(h, 0.0)
	if is_equal_approx(h, _keyboard_h):
		return
	_keyboard_h = h
	if h > 0.0:
		if state == State.HALF:
			_keyboard_raised = true
			_set_state(State.FULL)
	else:
		if _keyboard_raised and state == State.FULL:
			_set_state(State.HALF)
		_keyboard_raised = false
	_update_keyboard_gap()
	if h > 0.0 and is_inside_tree():
		_show_focus.call_deferred()


func _update_keyboard_gap() -> void:
	var covered := _keyboard_h
	if covered > 0.0 and is_inside_tree():
		# The keyboard rises from the screen's bottom edge; only the part of it
		# over this panel needs room.
		var below := get_viewport_rect().size.y - get_global_rect().end.y
		covered = maxf(0.0, _keyboard_h - maxf(below, 0.0))
	_keyboard_gap.custom_minimum_size.y = covered
	_pages_box.move_child(_keyboard_gap, -1)


## Scrolls the focused field into view in its nearest scrolling list.
func _show_focus() -> void:
	scroll_to_focus(self)


## Scrolls the focused field, if it is inside `root`, into view in its
## nearest scrolling list.
static func scroll_to_focus(root: Control) -> void:
	var f := root.get_viewport().gui_get_focus_owner()
	if f == null or not root.is_ancestor_of(f):
		return
	var n: Node = f.get_parent()
	while n != null and n != root:
		if n is ScrollContainer:
			(n as ScrollContainer).ensure_control_visible(f)
			return
		n = n.get_parent()


## The state to plan around: while a part is dragged out, the state the panel
## comes back to.
func resting_state() -> int:
	return _memory[0] if not _memory.is_empty() else state


func restore_after_drag() -> void:
	if _memory.is_empty():
		return
	var s: int = _memory[0]
	var pg: String = _memory[1]
	_memory = []
	if s != State.CLOSED:
		open(pg, s)

# --- Sizes ----------------------------------------------------------------------

static func height_for(s: int, host_h: float) -> float:
	match s:
		State.HALF:
			return host_h * LayoutRules.PANEL_HALF
		State.FULL:
			return host_h
	return 0.0

static func snap(h: float, host_h: float) -> int:
	if h < 0.25 * host_h:
		return State.CLOSED
	if h < 0.7 * host_h:
		return State.HALF
	return State.FULL

static func side_width(host_w: float) -> float:
	return minf(LayoutRules.SIDE_PANEL_WIDTH, host_w - 120.0)

# --- Internals -------------------------------------------------------------------

func _set_state(s: int) -> void:
	if s == state:
		return
	state = s as State
	if state != State.CLOSED:
		visible = true
	_slide()
	state_changed.emit(state, page)

func _host_size() -> Vector2:
	var host := get_parent() as Control
	if host:
		return host.size
	if is_inside_tree():
		return get_viewport_rect().size
	return Vector2.ZERO

func _target() -> float:
	var host := _host_size()
	if side:
		return side_width(host.x) if state != State.CLOSED else 0.0
	return height_for(state, host.y)

## Animates to the current state's size, or jumps there when detached.
func _slide() -> void:
	_stop_tween()
	var to := _target()
	if not is_inside_tree() or is_equal_approx(_shown, to):
		_shown = to
		_layout()
		return
	_tween = create_tween()
	_tween.tween_method(_set_shown, _shown, to, SLIDE_TIME)

func _set_shown(v: float) -> void:
	_shown = v
	_layout()

func _stop_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null

func _snap_now() -> void:
	if _dragging:
		return
	_stop_tween()
	_shown = _target()
	_layout()

func _on_host_resized() -> void:
	_snap_now()

func _layout() -> void:
	var host := _host_size()
	if side:
		var w := side_width(host.x)
		position = Vector2(host.x - _shown, 0.0)
		size = Vector2(_shown, host.y)
		_body.position = Vector2.ZERO
		_body.size = Vector2(w, host.y)
	else:
		position = Vector2(0.0, host.y - _shown)
		size = Vector2(host.x, _shown)
		# The body keeps at least its minimum height; the panel clips it while
		# it slides, so the top of the page shows first.
		_body.position = Vector2.ZERO
		_body.size = Vector2(host.x, maxf(_shown, _body.get_combined_minimum_size().y))
	visible = _shown > 0.5 or state != State.CLOSED

func _on_handle_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_dragging = true
			_stop_tween()
		else:
			release_handle()
		_handle.accept_event()
	elif e is InputEventMouseMotion and _dragging and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		drag_handle(e.relative.y)
		_handle.accept_event()

func _draw_grip() -> void:
	var c := get_theme_color("font_color", "Label")
	c.a = 0.45
	var r := Rect2((_handle.size - GRIP_SIZE) * 0.5, GRIP_SIZE)
	_handle.draw_rect(r, c)
