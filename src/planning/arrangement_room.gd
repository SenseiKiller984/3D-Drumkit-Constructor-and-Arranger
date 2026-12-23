class_name ArrangementRoom
## The tip about where the kit stands in a practice room with the walls on,
## and its fix: the room's "From back wall" and "From left wall" settings,
## which move the room round the kit. The limits are my call, from common
## room-setup advice: the low notes build up with the drummer's head in the
## middle of the room, and boom with the kit right against a wall.

## The middle tenth of the room's length and width, to keep the head out of.
const MIDDLE := Vector2(0.45, 0.55)
## Metres to keep between every wall and every piece.
const WALL_GAP := 0.5
## Where to take a head out of the middle: this far along the length from the
## front or back wall, or to one of WIDTH_OUT across.
const PREFERRED := 0.38
const WIDTH_OUT := Vector2(0.44, 0.56)
## A shorter move is left as it is.
const _MIN_MOVE := 0.03
const _EPS := 1e-6


## Each piece's outline from the last kit_extent, by item id: {"type",
## "params", "spheres": [[local centre, radius]] round its shapes, "xform",
## "low", "high"}. An edit frame changes few pieces, so the rest need no
## shapes worked out again.
static var _outlines := {}


## {} unless the walls are on round a practice room, there is a body, the kit
## breaks a rule and there is a spot that meets both; else {"kind": "room",
## "ids" (none), "text", "rank", "fix": [], "changes"}: the settings changes
## that move the room, unchecked. The fix round checks them (ArrangementFix):
## clean, they become the fix; refused, the tip stays as advice. `measured`
## is Arrangement.measure's.
static func tip(doc: Dictionary, world: Dictionary, measured: Dictionary) -> Dictionary:
	var env: Dictionary = doc["environment"]
	if measured.is_empty() or env["mode"] != "floor" or not RoomGeometry.enabled(env):
		return {}
	var room := RoomGeometry.bounds(env)
	var eye: Vector3 = measured["body"]["eye"]
	var kit := kit_extent(doc, world)
	# x is across (from the left wall), y along (from the front wall).
	var head := Vector2(eye.x - room.position.x, eye.z - room.position.z)
	var size := Vector2(room.size.x, room.size.z)
	var low := kit.position - Vector2(eye.x, eye.z)
	var high := kit.end - Vector2(eye.x, eye.z)

	var across := head.x / size.x
	var along := head.y / size.y
	var mid_across := across >= MIDDLE.x and across <= MIDDLE.y
	var mid_along := along >= MIDDLE.x and along <= MIDDLE.y
	var want := head
	if mid_across:
		want.x = size.x * _nearer(across, WIDTH_OUT.x, WIDTH_OUT.y)
	if mid_along:
		want.y = size.y * _nearer(along, PREFERRED, 1.0 - PREFERRED)

	# Moving the kit toward the back wall lowers from_back; to the right
	# raises from_left.
	var from_back: float = env["room"]["from_back"]
	var from_left: float = env["room"]["from_left"]
	var back := _spot(from_back, -1.0, head.y, want.y, size.y, low.y, high.y)
	var left := _spot(from_left, 1.0, head.x, want.x, size.x, low.x, high.x)
	if is_nan(back) or is_nan(left):
		return {}

	var display: String = doc.get("units", "in")
	var moves := PackedStringArray()
	var changes: Array = []
	if absf(back - from_back) >= _MIN_MOVE - _EPS:
		moves.append("%s toward the %s wall" % [Units.format_short(absf(back - from_back), display),
			"back" if back < from_back else "front"])
		changes.append({"setting": "environment.room.from_back", "value": back})
	if absf(left - from_left) >= _MIN_MOVE - _EPS:
		moves.append("%s to the %s" % [Units.format_short(absf(left - from_left), display),
			"right" if left > from_left else "left"])
		changes.append({"setting": "environment.room.from_left", "value": left})
	if changes.is_empty():
		return {}
	var why := "in the middle of the room the low notes build up." if mid_across or mid_along \
		else "right against a wall the low notes boom."
	return {"kind": "room", "ids": PackedStringArray(), "text": "Move the kit %s: %s" % [" and ".join(moves), why],
		"rank": 0.0, "fix": [], "changes": changes}


## The floor outline (x, z) of the kit: every piece but the room's and the
## background ones (the rug), from the spheres round its shapes.
static func kit_extent(doc: Dictionary, world: Dictionary) -> Rect2:
	var low := Vector2(INF, INF)
	var high := -low
	var xforms: Dictionary = world["xforms"]
	var kept := {}
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null or t.background or RoomPieces.is_room_piece(it) or not xforms.has(it["id"]):
			continue
		var e := _outline(it, t, xforms[it["id"]])
		kept[it["id"]] = e
		if e["spheres"].is_empty():
			continue
		low = low.min(e["low"])
		high = high.max(e["high"])
	_outlines = kept
	if low.x > high.x:
		return Rect2()
	return Rect2(low, high - low)


## Item `it`'s outline on the floor at `xf`: kept from the last kit_extent
## when its type and settings are the same, moved when only `xf` changed.
static func _outline(it: Dictionary, t: PartType, xf: Transform3D) -> Dictionary:
	var e: Dictionary = _outlines.get(it["id"], {})
	if e.is_empty() or e["type"] != it["type"] or e["params"] != it["params"]:
		var spheres := []
		for shape in ModelShapes.of(t, it["params"]):
			var b := Overlap.bounds(shape)
			spheres.append([b["center"], float(b["radius"])])
		e = {"type": it["type"], "params": (it["params"] as Dictionary).duplicate(true), "spheres": spheres}
	elif e["xform"] == xf:
		return e
	else:
		e = e.duplicate()
	var low := Vector2(INF, INF)
	var high := -low
	for s in e["spheres"]:
		var c: Vector3 = xf * (s[0] as Vector3)
		var r: float = s[1]
		low = low.min(Vector2(c.x - r, c.z - r))
		high = high.max(Vector2(c.x + r, c.z + r))
	e["xform"] = xf
	e["low"] = low
	e["high"] = high
	return e


static func _nearer(v: float, a: float, b: float) -> float:
	return a if absf(v - a) <= absf(v - b) else b


## One axis: the whole-centimetre setting value nearest to the one that takes
## the head from `head` to `want` (metres from the low wall of a room `size`
## long), with the kit (`low` to `high` round the head) WALL_GAP clear of both
## walls and the head out of the middle. `value` is the setting now, and it
## changes by `sense` per metre the kit moves away from the low wall. NAN when
## there is no such spot.
static func _spot(value: float, sense: float, head: float, want: float, size: float, low: float, high: float) -> float:
	var at := func(h: float) -> float: return value + sense * (h - head)
	var target: float = at.call(want)
	var a: float = at.call(WALL_GAP - low)
	var b: float = at.call(size - WALL_GAP - high)
	if WALL_GAP - low > size - WALL_GAP - high + _EPS:
		return NAN
	# The setting itself stays between 0 and the room's size.
	var lo := maxf(minf(a, b), 0.0)
	var hi := minf(maxf(a, b), size)
	var m: float = at.call(MIDDLE.x * size)
	var n: float = at.call(MIDDLE.y * size)
	var best := NAN
	for span in [Vector2(lo, minf(hi, minf(m, n) - _EPS * 10.0)), Vector2(maxf(lo, maxf(m, n) + _EPS * 10.0), hi)]:
		var from := ceilf(span.x * 100.0 - _EPS) / 100.0
		var to := floorf(span.y * 100.0 + _EPS) / 100.0
		if from > to + _EPS:
			continue
		var spot := clampf(snappedf(target, 0.01), from, to)
		if is_nan(best) or absf(spot - target) < absf(best - target):
			best = spot
	return best
