class_name StageEdges
## The edges of the tops pieces stand on (environment.surface, StageSurface):
## which stretches of them are exposed, which run along the stage's front,
## and which tops are joined into one level. The skirt and the front edge's
## marker (StageView) hang from them, and the snake comes down the deck's
## edge nearest the console (MicCables). No nodes: it tests headless.

## Two tops whose heights differ by FLUSH at most are one level, and edges
## FLUSH apart meet.
const FLUSH := 0.001
## The sides of a top's rectangle: [the axis across the edge (0 = x, 1 = z),
## the way it faces along it].
const _SIDES := [[0, -1.0], [0, 1.0], [1, -1.0], [1, 1.0]]
## Metres on a side of a cell of the index the tops are looked up in, and
## where the cells start (off the deck grids, as StageSurface's).
const _CELL := 2.0
const _CELL_AT := 0.37
## The tops exposed_edges and links last worked from, and what they found:
## a drag of stairs, a ramp or truss leaves the standing tops as they were,
## and the snake (MicCables) and the skirt (StageView) ask for the same again.
## A surface's tops are never changed in place (StageRules.sync makes new
## ones), so the tops kept can be compared with those asked for.
static var _exposed_from: Array = []
static var _exposed: Array = []
static var _links_from: Array = []
static var _links: Array = []
static var _joined_from: Array = []
static var _joined: Array[int] = []


## The exposed edges of `surface`'s standing tops: a run for each stretch of
## a top's edge that no other standing top at its level (FLUSH) is flush
## against or runs under. A run is {"a", "b": its ends (x, z), lower first,
## "y0": the top's base, "y1": its height, "out": the way it faces (x, z),
## "name": the top's}. A new array each time, of runs shared with the last
## call for the same tops: read them, don't change them.
static func exposed_edges(surface: Array) -> Array:
	var tops: Array = surface.filter(func(t: Dictionary) -> bool: return t["stand"])
	if tops.size() != _exposed_from.size() or tops != _exposed_from:
		_exposed = _exposed_edges(tops)
		_exposed_from = tops
	return _exposed.duplicate()


static func _exposed_edges(tops: Array) -> Array:
	var rects := _rects(tops)
	var cells := _index(rects)
	var out := []
	for i in tops.size():
		var r := rects[i]
		for side: Array in _SIDES:
			# Across the edge k, along it j; the edge at c, facing s.
			var k: int = side[0]
			var s: float = side[1]
			var j := 1 - k
			var c: float = r[k] if s < 0.0 else r[2 + k]
			var ck := _cell(c)
			var covered := []
			var seen := {i: true}
			for cj in range(_cell(r[j]), _cell(r[2 + j]) + 1):
				for u: int in cells.get(Vector2i(ck, cj) if k == 0 else Vector2i(cj, ck), []):
					if seen.has(u):
						continue
					seen[u] = true
					var o := rects[u]
					if absf(o[4] - r[4]) > FLUSH:
						continue
					# It lies against the edge or runs under it, on the edge's outside.
					var beyond: bool = (o[k] < c - FLUSH and o[2 + k] >= c - FLUSH) if s < 0.0 \
						else (o[2 + k] > c + FLUSH and o[k] <= c + FLUSH)
					var from := maxf(r[j], o[j])
					var to := minf(r[2 + j], o[2 + j])
					# A top that only meets the edge's end, corner to corner, covers none of it.
					if beyond and to - from > FLUSH:
						covered.append([from, to])
			var faces := Vector2(s, 0.0) if k == 0 else Vector2(0.0, s)
			for piece: Array in _uncovered(r[j], r[2 + j], covered):
				out.append({
					"a": Vector2(c, piece[0]) if k == 0 else Vector2(piece[0], c),
					"b": Vector2(c, piece[1]) if k == 0 else Vector2(piece[1], c),
					"y0": float(tops[i]["base"]), "y1": r[4], "out": faces, "name": tops[i]["name"],
				})
	return out


## Of `edges` (exposed_edges), those along the stage's front: the -Z edges
## of "the stage" tops whose z0 is the front of their outline.
static func front_edges(surface: Array, edges: Array) -> Array:
	var front := StageSurface.outline({"surface": surface}, ["the stage"]).position.z
	return edges.filter(func(r: Dictionary) -> bool:
		return r["name"] == "the stage" and r["out"] == Vector2(0.0, -1.0) and absf(float(r["a"].y) - front) <= FLUSH)


## `runs` with the stretches that touch along one line, at one base and one
## height, joined into one run each; without their tops' names.
static func merged(runs: Array) -> Array:
	var lines := {}
	for r: Dictionary in runs:
		var faces: Vector2 = r["out"]
		var c: float = r["a"].y if absf(faces.y) > 0.5 else r["a"].x
		var key := "%d|%d|%d|%d|%d" % [roundi(faces.x), roundi(faces.y), roundi(c * 1e4), roundi(float(r["y0"]) * 1e4), roundi(float(r["y1"]) * 1e4)]
		(lines.get_or_add(key, []) as Array).append(r)
	var keys := lines.keys()
	keys.sort()
	var out := []
	for key: String in keys:
		var line: Array = lines[key]
		line.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return _from(p) < _from(q))
		var cur: Dictionary = {}
		for r: Dictionary in line:
			if not cur.is_empty() and _from(r) <= _to(cur) + FLUSH:
				if _to(r) > _to(cur):
					cur["b"] = r["b"]
				continue
			if not cur.is_empty():
				out.append(cur)
			cur = r.duplicate()
			cur.erase("name")
		out.append(cur)
	return out


## The pairs of `tops` (rectangles of StageSurface) at one level (FLUSH)
## that are joined: flush along a stretch of their edges longer than FLUSH,
## or lying over each other. Each is [i, j (i < j, indices into `tops`),
## lo, hi: the corners (x, z) of what they share, a stretch of their edge].
## A new array each time, as exposed_edges.
static func links(tops: Array) -> Array:
	if tops.size() != _links_from.size() or tops != _links_from:
		_links = _links_of(tops)
		_links_from = tops.duplicate()
	return _links.duplicate()


static func _links_of(tops: Array) -> Array:
	var rects := _rects(tops)
	var cells := _index(rects)
	var out := []
	for i in rects.size():
		var r := rects[i]
		var seen := {i: true}
		for cx in range(_cell(r[0] - FLUSH), _cell(r[2] + FLUSH) + 1):
			for cz in range(_cell(r[1] - FLUSH), _cell(r[3] + FLUSH) + 1):
				for u: int in cells.get(Vector2i(cx, cz), []):
					if u < i or seen.has(u):
						continue
					seen[u] = true
					var o := rects[u]
					if absf(o[4] - r[4]) > FLUSH:
						continue
					var lo := Vector2(maxf(r[0], o[0]), maxf(r[1], o[1]))
					var hi := Vector2(minf(r[2], o[2]), minf(r[3], o[3]))
					var gap := lo - hi  # > 0 apart, < 0 overlapping, on each axis
					if not ((gap.x <= FLUSH and gap.y < -FLUSH) or (gap.y <= FLUSH and gap.x < -FLUSH)):
						continue
					# Within FLUSH apart, the stretch lies between them.
					for axis in 2:
						if gap[axis] > 0.0:
							var mid := (lo[axis] + hi[axis]) * 0.5
							lo[axis] = mid
							hi[axis] = mid
					out.append([i, u, lo, hi])
	return out


## The standing tops of `surface` joined to `top` (links) at its level, one
## after another, `top` with them: the level a piece on `top` can go round
## without a step. In `surface`'s order; empty when `top` isn't a standing
## top of it.
## A new array each time, of `surface`'s own tops.
static func joined(surface: Array, top: Dictionary) -> Array:
	var level: Array = surface.filter(func(t: Dictionary) -> bool:
		return t["stand"] and absf(float(t["y"]) - float(top.get("y", INF))) <= FLUSH)
	var from := [top, level]
	if from != _joined_from:
		_joined = _joined_in(level, top)
		_joined_from = from
	var out := []
	for i: int in _joined:
		out.append(level[i])
	return out


## The indices into `level` (standing tops at one height) of those joined
## to `top` (joined), in order.
static func _joined_in(level: Array, top: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var start := -1
	for i in level.size():
		if is_same(level[i], top) or level[i] == top:
			start = i
			break
	if start < 0:
		return out
	var next := {}
	for l: Array in links(level):
		(next.get_or_add(l[0], []) as Array).append(l[1])
		(next.get_or_add(l[1], []) as Array).append(l[0])
	var found := {start: true}
	var queue: Array[int] = [start]
	while not queue.is_empty():
		for n: int in next.get(queue.pop_back(), []):
			if not found.has(n):
				found[n] = true
				queue.append(n)
	for i in level.size():
		if found.has(i):
			out.append(i)
	return out


## Each top's [x0, z0, x1, z1, y].
static func _rects(tops: Array) -> Array[PackedFloat64Array]:
	var out: Array[PackedFloat64Array] = []
	for t: Dictionary in tops:
		out.append(PackedFloat64Array([t["x0"], t["z0"], t["x1"], t["z1"], t["y"]]))
	return out


## The cells each of `rects` covers, FLUSH round it: {Vector2i: indices}.
static func _index(rects: Array[PackedFloat64Array]) -> Dictionary:
	var cells := {}
	for i in rects.size():
		var r := rects[i]
		for cx in range(_cell(r[0] - FLUSH), _cell(r[2] + FLUSH) + 1):
			for cz in range(_cell(r[1] - FLUSH), _cell(r[3] + FLUSH) + 1):
				(cells.get_or_add(Vector2i(cx, cz), []) as Array).append(i)
	return cells


## Where run `r` starts and ends along its line.
static func _from(r: Dictionary) -> float:
	return r["a"].x if absf(r["out"].y) > 0.5 else r["a"].y


static func _to(r: Dictionary) -> float:
	return r["b"].x if absf(r["out"].y) > 0.5 else r["b"].y


## The stretches of `from`..`to` that none of `covered` ([start, end]) covers,
## longer than FLUSH.
static func _uncovered(from: float, to: float, covered: Array) -> Array:
	covered.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var out := []
	var at := from
	for c: Array in covered:
		if minf(c[0], to) - at > FLUSH:
			out.append([at, minf(c[0], to)])
		at = maxf(at, c[1])
	if to - at > FLUSH:
		out.append([at, to])
	return out


static func _cell(v: float) -> int:
	return floori((v - _CELL_AT) / _CELL)
