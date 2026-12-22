class_name TouchGestures
extends RefCounted
## Turns finger events into gestures: tap, hold (long-press), one-finger drag,
## and two-finger pinch and pan. Pure: feed it InputEventScreenTouch and
## InputEventScreenDrag with the time, call tick() while a finger is down, and
## act on the returned events:
##   {"kind": "tap", "pos"}                 finger lifted without moving or holding
##   {"kind": "hold", "pos"}                finger held still for hold_ms
##   {"kind": "hold_end", "pos"}            lifted after a hold, without dragging
##   {"kind": "drag_begin", "from", "pos", "held"}   moved past the slop
##   {"kind": "drag_move", "pos", "rel"}
##   {"kind": "drag_end", "pos"}
##   {"kind": "pinch", "factor", "centre"}  two fingers: new spread / old spread
##   {"kind": "pan", "rel"}                 two fingers: how far their midpoint moved
##   {"kind": "cancel"}                     the system took the touch away
## A second finger ends any one-finger gesture first; once two fingers have
## been down, nothing new starts until every finger is up. A third finger is
## ignored.

var slop := LayoutRules.SLOP
var hold_ms := LayoutRules.HOLD_MS

enum _State { IDLE, ONE, TWO, SPENT }

var _state := _State.IDLE
## Finger index -> current position, for the fingers being tracked.
var _fingers := {}
var _down_pos := Vector2.ZERO
var _down_ms := 0
var _last_pos := Vector2.ZERO
var _held := false
var _dragging := false
var _spread := 0.0
var _centre := Vector2.ZERO


func active() -> bool:
	return not _fingers.is_empty()


func reset() -> void:
	_state = _State.IDLE
	_fingers.clear()
	_held = false
	_dragging = false


func feed(event: InputEvent, now_ms: int) -> Array:
	if event is InputEventScreenTouch:
		return _touch(event as InputEventScreenTouch, now_ms)
	if event is InputEventScreenDrag:
		return _drag(event as InputEventScreenDrag)
	return []


## Fires "hold" once a still finger has been down hold_ms.
func tick(now_ms: int) -> Array:
	if _state == _State.ONE and not _held and not _dragging and now_ms - _down_ms >= hold_ms:
		_held = true
		return [{"kind": "hold", "pos": _down_pos}]
	return []


func _touch(e: InputEventScreenTouch, now_ms: int) -> Array:
	if e.canceled:
		var was := _state
		reset()
		return [] if was == _State.IDLE else [{"kind": "cancel"}]
	if e.pressed:
		return _press(e.index, e.position, now_ms)
	return _release(e.index, e.position)


func _press(index: int, pos: Vector2, now_ms: int) -> Array:
	match _state:
		_State.IDLE:
			_fingers[index] = pos
			_state = _State.ONE
			_down_pos = pos
			_last_pos = pos
			_down_ms = now_ms
			_held = false
			_dragging = false
			return []
		_State.ONE:
			var out := []
			if _dragging:
				out.append({"kind": "drag_end", "pos": _last_pos})
			elif _held:
				out.append({"kind": "hold_end", "pos": _last_pos})
			_fingers[index] = pos
			_state = _State.TWO
			_held = false
			_dragging = false
			_measure_two()
			return out
		_State.SPENT:
			if _fingers.size() < 2:
				_fingers[index] = pos
	return []


func _release(index: int, pos: Vector2) -> Array:
	if not _fingers.has(index):
		return []
	_fingers.erase(index)
	match _state:
		_State.ONE:
			_state = _State.IDLE
			if _dragging:
				_dragging = false
				return [{"kind": "drag_end", "pos": pos}]
			if _held:
				_held = false
				return [{"kind": "hold_end", "pos": pos}]
			return [{"kind": "tap", "pos": _down_pos}]
		_State.TWO, _State.SPENT:
			_state = _State.SPENT if active() else _State.IDLE
	return []


func _drag(e: InputEventScreenDrag) -> Array:
	if not _fingers.has(e.index):
		return []
	_fingers[e.index] = e.position
	match _state:
		_State.ONE:
			var out := []
			if not _dragging:
				if e.position.distance_to(_down_pos) > slop:
					_dragging = true
					out.append({"kind": "drag_begin", "from": _down_pos, "pos": e.position, "held": _held})
			else:
				out.append({"kind": "drag_move", "pos": e.position, "rel": e.relative})
			_last_pos = e.position
			return out
		_State.TWO:
			var spread0 := _spread
			var centre0 := _centre
			_measure_two()
			var out := []
			if spread0 > 0.0:
				var f := _spread / spread0
				if absf(f - 1.0) > 0.001:
					out.append({"kind": "pinch", "factor": f, "centre": _centre})
			var rel := _centre - centre0
			if rel != Vector2.ZERO:
				out.append({"kind": "pan", "rel": rel})
			return out
	return []


func _measure_two() -> void:
	var p: Array = _fingers.values()
	if p.size() < 2:
		return
	_spread = (p[0] as Vector2).distance_to(p[1])
	_centre = ((p[0] as Vector2) + (p[1] as Vector2)) / 2.0
