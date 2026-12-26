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
## The standing tops last worked from and, for each, by its place among
## them: its exposed edges (_runs_at) and the places of the tops joined to
## it (_next_at, links). Both hang on the top and the tops within FLUSH of
## it alone, so when an edit changes a few tops in their places (a deck
## dragged), only the tops near them are worked out again (_update), and
## the skirt (StageView: every standing top) and the snake (MicCables: the
## level its stage box is on) share them. A surface's tops are never
## changed in place (StageRules.sync makes new ones), so the tops kept can
## be compared with those asked for.
static var _memo_from: Array = []
static var _runs_at: Array = []
static var _next_at: Array[PackedInt32Array] = []
## The exposed edges of _memo_from, one top's after another, once asked for.
static var _exposed: Array = []
static var _exposed_made := false
## The level joined last found: [it, a PackedByteArray with 1 at its tops'
## places in _memo_from].
static var _joined_last: Array = []
## More tops changed than this (or than a quarter of them), all are worked
## out afresh.
const _FEW := 12
## The tops links last worked from, and what it found.
static var _links_from: Array = []
static var _links: Array = []


## The exposed edges of `surface`'s standing tops: a run for each stretch of
## a top's edge that no other standing top at its level (FLUSH) is flush
## against or runs under. A run is {"a", "b": its ends (x, z), lower first,
## "y0": the top's base, "y1": its height, "out": the way it faces (x, z),
## "name": the top's}. A new array each time, of runs shared with the last
## call for the same tops: read them, don't change them.
static func exposed_edges(surface: Array) -> Array:
	_update(surface.filter(func(t: Dictionary) -> bool: return t["stand"]))
	if not _exposed_made:
		_exposed = []
		for runs: Array in _runs_at:
			_exposed.append_array(runs)
		_exposed_made = true
	return _exposed.duplicate()


## The exposed edges of `level`, standing tops of `surface` at one height
## joined to each other, as exposed_edges(level) has them. For the level
## joined (surface, …) last found, those each of its tops has among all of
## `surface`'s standing tops, as every top joined to one of them is one of
## them too. (Should one not be, as a top a hair off the level's height
## could be, or for another level, the level's are worked out by themselves.)
static func level_edges(surface: Array, level: Array) -> Array:
	_update(surface.filter(func(t: Dictionary) -> bool: return t["stand"]))
	if _joined_last.is_empty() or not is_same(level, _joined_last[0]):
		return _exposed_edges(level)
	var on: PackedByteArray = _joined_last[1]
	var out := []
	for i in on.size():
		if on[i] == 0:
			continue
		for n in _next_at[i]:
			if on[n] == 0:
				return _exposed_edges(level)
		out.append_array(_runs_at[i])
	return out


## Brings _runs_at and _next_at from _memo_from up to `tops` (standing
## tops): when as many as before, the tops changed in their places and
## every top within FLUSH of one of them, old or new, are worked out again
## among the tops near them; else, or when many changed, all are.
static func _update(tops: Array) -> void:
	var few := maxi(_FEW, tops.size() / 4)
	var changed: Array[int] = []
	var afresh := tops.size() != _memo_from.size()
	if not afresh:
		for i in tops.size():
			if tops[i] != _memo_from[i]:
				changed.append(i)
				if changed.size() > few:
					afresh = true
					break
		if changed.is_empty():
			return
	_exposed_made = false
	_joined_last = []
	if afresh:
		_memo_from = tops
		_runs_at = []
		_next_at = []
		for t in tops:
			_runs_at.append([])
			_next_at.append(PackedInt32Array())
		_work_out(tops, range(tops.size()))
		return
	# What changed, a hair more than FLUSH round it, old and new: the tops it reaches.
	var dirty: Array[Rect2] = []
	for i in changed:
		dirty.append(_rect2(_memo_from[i]).grow(FLUSH * 2.0))
		dirty.append(_rect2(tops[i]).grow(FLUSH * 2.0))
	var redo: Array[int] = []
	var region := Rect2()
	for i in tops.size():
		var r := _rect2(tops[i])
		for d in dirty:
			if d.intersects(r, true):
				region = r if redo.is_empty() else region.merge(r)
				redo.append(i)
				break
	# Every top within FLUSH of one of those is among `near`.
	region = region.grow(FLUSH * 2.0)
	var near: Array[int] = []
	for i in tops.size():
		if region.intersects(_rect2(tops[i]), true):
			near.append(i)
	_memo_from = tops
	for i in redo:
		_runs_at[i] = []
		_next_at[i] = PackedInt32Array()
	_work_out(tops, near, redo)


static func _rect2(t: Dictionary) -> Rect2:
	return Rect2(float(t["x0"]), float(t["z0"]), float(t["x1"]) - float(t["x0"]), float(t["z1"]) - float(t["z0"]))


## Works out, among the tops of `tops` at places `near`, the exposed edges
## (into _runs_at) and the joined tops (into _next_at, by place in `tops`)
## of those at places `redo` (all of `near` when not given).
static func _work_out(tops: Array, near: Array, redo: Array = []) -> void:
	var some: Array = []
	for i: int in near:
		some.append(tops[i])
	var wanted := {}
	for i: int in (redo if not redo.is_empty() else near):
		wanted[i] = true
	var per := []
	for t in some:
		per.append({"runs": []})
	_exposed_edges(some, per)
	for k in near.size():
		if wanted.has(near[k]):
			_runs_at[near[k]] = per[k]["runs"]
	for l: Array in _links_of(some):
		var i: int = near[l[0]]
		var j: int = near[l[1]]
		if wanted.has(i):
			_next_at[i].append(j)
		if wanted.has(j):
			_next_at[j].append(i)


## The exposed edges of `tops`, one top's after another; each top's also
## into its entry of `per` ({"runs"}) when given.
static func _exposed_edges(tops: Array, per: Array = []) -> Array:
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
				var run := {
					"a": Vector2(c, piece[0]) if k == 0 else Vector2(piece[0], c),
					"b": Vector2(c, piece[1]) if k == 0 else Vector2(piece[1], c),
					"y0": float(tops[i]["base"]), "y1": r[4], "out": faces, "name": tops[i]["name"],
				}
				out.append(run)
				if not per.is_empty():
					(per[i]["runs"] as Array).append(run)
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
	var tops: Array = surface.filter(func(t: Dictionary) -> bool: return t["stand"])
	var start := -1
	for i in tops.size():
		if is_same(tops[i], top):
			start = i
			break
	if start < 0:
		for i in tops.size():
			if tops[i] == top:
				start = i
				break
	if start < 0:
		return []
	_update(tops)
	# From one to the next (links), each within FLUSH of `top`'s height.
	var y := float(top["y"])
	var on := PackedByteArray()
	on.resize(tops.size())
	on[start] = 1
	var queue := PackedInt32Array([start])
	while not queue.is_empty():
		var at := queue[queue.size() - 1]
		queue.resize(queue.size() - 1)
		for n in _next_at[at]:
			if on[n] == 0 and absf(float(tops[n]["y"]) - y) <= FLUSH:
				on[n] = 1
				queue.append(n)
	var out := []
	for i in tops.size():
		if on[i] == 1:
			out.append(tops[i])
	_joined_last = [out, on]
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
