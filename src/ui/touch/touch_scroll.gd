class_name TouchScroll
extends Node
## Finger scrolling for a ScrollContainer full of buttons and sliders, in
## touch mode. A press inside the list is held back until it is clear what
## the finger means:
## - it lifts without moving: a tap, so the press and release are replayed
##   and the control under it is clicked;
## - it moves up or down (or sideways over a button): the list scrolls, and
##   nothing is clicked;
## - it moves sideways over a slider, or is held still for HOLD_MS: the press
##   is replayed and the finger's events go through, so the slider moves or a
##   catalog part starts dragging.
## It reads the mouse events Godot makes from the first finger, and holds back
## the finger's own touch events while it decides. It does nothing outside
## touch mode, and real mouse events always go straight through.

var scroll: ScrollContainer

enum _S { IDLE, WAIT, SCROLL, PASS }

var _s := _S.IDLE
var _start := Vector2.ZERO
var _now := Vector2.ZERO
var _start_ms := 0
var _start_offset := 0
var _over_slider := false
var _replaying := false


func attach(p_scroll: ScrollContainer) -> void:
	scroll = p_scroll
	name = "TouchScroll"
	p_scroll.add_child(self)


## What a finger that went down at `start`, is now at `now` and has been down
## `held_ms` means: "wait" (not clear yet), "scroll" or "pass" (let it through).
static func decide(start: Vector2, now: Vector2, held_ms: int, over_slider: bool) -> String:
	var d := now - start
	if d.length() < LayoutRules.SLOP:
		return "pass" if held_ms >= LayoutRules.HOLD_MS else "wait"
	if absf(d.x) > absf(d.y) and over_slider:
		return "pass"
	return "scroll"


## True when a visible slider (any Range but a scroll bar) under `root`
## contains the point.
static func slider_at(root: Control, global_pos: Vector2) -> bool:
	for n in root.find_children("*", "Range", true, false):
		var c := n as Control
		if c == null or c is ScrollBar or not c.is_visible_in_tree():
			continue
		if c.get_global_rect().has_point(global_pos):
			return true
	return false


## The mouse events a held-back press becomes: "tap" is a left press and
## release at `at`, "pass" the press alone.
static func replay(kind: String, at: Vector2) -> Array:
	var out := []
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.position = at
	press.global_position = at
	out.append(press)
	if kind == "tap":
		var up := press.duplicate() as InputEventMouseButton
		up.pressed = false
		up.button_mask = 0
		out.append(up)
	return out


func _input(event: InputEvent) -> void:
	if _replaying or not TouchMode.on or scroll == null:
		return
	if not scroll.is_visible_in_tree():
		# Hidden mid-gesture (a phone's panel slides away while a part is
		# dragged out of it): the finger's lift still ends the gesture.
		var up := event as InputEventMouseButton
		if up != null and Interaction.is_emulated(up) and up.button_index == MOUSE_BUTTON_LEFT and not up.pressed:
			_s = _S.IDLE
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		# The finger's own events: held back while deciding, so the
		# container's built-in touch scrolling does not scroll twice.
		if _s == _S.WAIT or _s == _S.SCROLL:
			get_viewport().set_input_as_handled()
		return
	if not Interaction.is_emulated(event):
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_on_press(mb.position)
		else:
			_on_release()
		return
	var mm := event as InputEventMouseMotion
	if mm != null and (_s == _S.WAIT or _s == _S.SCROLL):
		_now = mm.position
		_update()
		if _s != _S.PASS:
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _s == _S.WAIT:
		_update()


func _on_press(at: Vector2) -> void:
	if _s != _S.IDLE or not scroll.get_global_rect().has_point(at):
		return
	_s = _S.WAIT
	_start = at
	_now = at
	_start_ms = Time.get_ticks_msec()
	_start_offset = scroll.scroll_vertical
	_over_slider = slider_at(scroll, at)
	get_viewport().set_input_as_handled()


func _on_release() -> void:
	match _s:
		_S.WAIT:
			get_viewport().set_input_as_handled()
			_push(replay("tap", _start))
		_S.SCROLL:
			get_viewport().set_input_as_handled()
	_s = _S.IDLE


func _update() -> void:
	if _s == _S.SCROLL:
		scroll.scroll_vertical = int(_start_offset - (_now.y - _start.y))
		return
	match decide(_start, _now, Time.get_ticks_msec() - _start_ms, _over_slider):
		"scroll":
			_s = _S.SCROLL
			scroll.scroll_vertical = int(_start_offset - (_now.y - _start.y))
		"pass":
			_s = _S.PASS
			_push(replay("pass", _start))


func _push(events: Array) -> void:
	_replaying = true
	for e in events:
		get_viewport().push_input(e, true)
	_replaying = false
