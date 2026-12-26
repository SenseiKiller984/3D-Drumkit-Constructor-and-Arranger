class_name MicCables
## The mic cables and digital snakes: where each one runs, the standard length
## to buy for it and how it is drawn. A run goes from its source down whatever
## holds it to the floor, along the floor (the tops pieces stand on, stepping
## straight down or up at each one's edge) and up to the input. A snake on a
## stage runs over the decks to the point of their edge nearest the console,
## comes straight down there and runs on to the console on the audience floor.

const XLR_M: Array[float] = [1.0, 3.0, 5.0, 10.0, 15.0, 20.0, 30.0]
const XLR_FT: Array[float] = [3.0, 10.0, 15.0, 25.0, 50.0, 75.0, 100.0]
const SNAKE_M: Array[float] = [15.0, 30.0, 50.0, 75.0, 100.0]
const SNAKE_FT: Array[float] = [50.0, 100.0, 150.0, 250.0, 330.0]
const SLACK := 0.10
const EXTRA_M := 0.3

const _PAST_M := 10.0  # past the longest, lengths go up in steps of this
const _PAST_FT := 25.0
const _LIFT := 0.01  # a cable's axis above what it lies on
const _XLR_R := 0.003
const _SNAKE_R := 0.0025
const _SNAKE_COLOR := Color("#e07020")
const _BEND := 0.04  # how far from a corner High detail starts to round it
# Draping off a drum.
const _THROUGH := 0.01  # a drop this deep into a shape goes through it; less only skims it
const _SAMPLE := 0.005
const _OVER_TOP := 0.005  # the level run above the drum's highest point
const _STEP := 0.02  # how often the level run tries to drop
const _PAST_SIDE := 0.02  # the level run gives up this far past the drum's footprint
const _UNDER := 0.02  # how far below a drum the cable crosses to its mount
const _NAMES := {"xlr": "XLR mic cable", "snake": "Digital snake (Cat5 / fibre reel)"}


## One "xlr" run per plugged mic or DI box, then one "snake" run per stage box
## with a console: {"kind", "from", "to", "points" (world), "length" (metres,
## with slack), "standard", "unit" ("m" or "ft"), "key"}. A piece that isn't
## placed (an orphan, or on one) has none. "key" holds all that the run is
## worked out from (_key): a run whose key is in `known` ({key: run}, as an
## earlier call gave them) is taken from there, not worked out again, so a
## drag redoes only the runs of what moved.
static func runs(doc: Dictionary, world: Dictionary, known: Dictionary = {}) -> Array[Dictionary]:
	var by_id := {}
	for it in doc["items"]:
		by_id[it["id"]] = it
	var wanted := []  # [kind, from, to]
	for src in Patch.sources(doc):
		if src["to"] != "":
			wanted.append(["xlr", src["id"], src["to"]])
	for it in doc["items"]:
		if it["type"] != "stage_box":
			continue
		var desk: Dictionary = by_id.get(it["params"]["console"], {})
		if desk.get("type", "") == "mixing_console":
			wanted.append(["snake", it["id"], desk["id"]])
	var out: Array[Dictionary] = []
	var drums := {}  # id -> _drum, worked out once for all the runs
	var common := [doc.get("units", "in"), _floor_key(doc["environment"])]
	for w in wanted:
		var key := _key(w, by_id, world, common)
		if known.has(key):
			out.append(known[key])
			continue
		var run := _run(w[0], doc, world, w[1], w[2], drums)
		if not run.is_empty():
			run["key"] = key
			out.append(run)
	return out


## The length to buy for `length_m` metres of run: in metres for a centimetre
## kit (`display` "cm"), in feet for an inch kit.
static func standard(length_m: float, kind: String, display: String) -> float:
	var metric := display == Units.CM
	var lengths := (SNAKE_M if metric else SNAKE_FT) if kind == "snake" else (XLR_M if metric else XLR_FT)
	var v := length_m if metric else Units.from_m(length_m, "ft")
	for s in lengths:
		if v <= s + 1e-6:
			return s
	var step := _PAST_M if metric else _PAST_FT
	return ceilf((v - 1e-6) / step) * step


## "XLR mic cable, 5 m", "Digital snake (Cat5 / fibre reel), 100 ft".
static func label(run: Dictionary, display: String) -> String:
	return "%s, %s" % [_NAMES[run["kind"]], length_label(run["standard"], display)]


## A standard length in the kit's units: "5 m", "15 ft".
static func length_label(value: float, display: String) -> String:
	return "%s %s" % [Units.trim(value, 0), "m" if display == Units.CM else "ft"]


## Piece `id`'s cable from where it leaves the piece down to the floor: through
## each socket it is mounted by, then down the stand it all stands on. Where the
## way from a drum's hoop to its mount would go through the drum, it goes down
## outside the drum, under it and up to the mount instead. When what it all
## stands on is a drum the drop would go through, the cable first runs level over
## it, toward `toward` (x, z; else by the nearest side), until a drop clears it.
## Empty when the piece isn't placed or has no cable.
static func down_path(doc: Dictionary, world: Dictionary, id: String, toward: Variant = null, drums: Dictionary = {}) -> PackedVector3Array:
	var it := KitDoc.find_item(doc, id)
	if not is_placed(doc, world, it):
		return PackedVector3Array()
	var anchor: Variant = PartRegistry.get_type(it["type"]).cable_anchor(it["params"])
	if anchor == null:
		return PackedVector3Array()
	var pts := PackedVector3Array([(world["xforms"][id] as Transform3D) * (anchor as Vector3)])
	while it["placement"]["kind"] == "mount":
		var p: Dictionary = it["placement"]
		var to := KitWorld.socket_world(doc, world, p["parent"], p["socket"], float(p["along"])).origin
		# A cable that has come onto a drum has to get from there to its mount.
		if pts.size() > 1 and PartRegistry.get_type(it["type"]).category == "drums":
			var drum := _drum(drums, world, it)
			var from := pts[pts.size() - 1]
			if _goes_through(drum, from, to):
				_go_under(pts, drum, to)
		pts.append(to)
		it = KitDoc.find_item(doc, p["parent"])
	var root := PartRegistry.get_type(it["type"])
	if root is MicStand:
		var xform: Transform3D = world["xforms"][it["id"]]
		for q in (root as MicStand).cable_path(it["params"]):
			pts.append(xform * q)
	var env: Dictionary = doc["environment"]
	for i in range(1, pts.size()):
		pts[i].y = maxf(pts[i].y, _floor_y(env, pts[i].x, pts[i].z))
	if root.category == "drums":
		_drape(pts, _drum(drums, world, it), env, toward)
	var last := pts[pts.size() - 1]
	pts.append(Vector3(last.x, _floor_y(env, last.x, last.z), last.z))
	return _without_repeats(pts)


## A run's cable: black XLR or a thinner orange snake. High detail: smooth,
## round its corners, with a connector at each end.
static func build(run: Dictionary) -> Node3D:
	var snake: bool = run["kind"] == "snake"
	var mat := Materials.plastic(_SNAKE_COLOR, 0.6) if snake else Materials.rubber()
	var points: PackedVector3Array = run["points"]
	if Detail.high():
		points = _rounded(points)
	var node := Cables.build(points, _SNAKE_R if snake else _XLR_R, mat, 1)
	node.set_meta("mic_cable", run["kind"])
	return node


## Everything run [kind, from, to] is worked out from, to compare with an
## earlier one: `common` (the kit's units and _floor_key), and for each end and
## everything it is mounted on, the piece's type, settings, placement and
## transform and whether it is an orphan. Copies, so a later edit made in place
## can't change it.
static func _key(run: Array, by_id: Dictionary, world: Dictionary, common: Array) -> Array:
	var key := run + common
	var xforms: Dictionary = world["xforms"]
	var orphans: PackedStringArray = world["orphans"]
	for id in [run[1], run[2]]:
		var it: Dictionary = by_id.get(id, {})
		var seen := {}
		while not it.is_empty() and not seen.has(it["id"]):
			seen[it["id"]] = true
			key.append([it["id"], it["type"], it["params"].duplicate(true), it["placement"].duplicate(true),
				xforms.get(it["id"]), orphans.has(it["id"])])
			if it["placement"]["kind"] != "mount":
				break
			it = by_id.get(it["placement"]["parent"], {})
	return key


## What the floor's height and the snake's way off the stage come from: the
## setting and environment.surface, the tops pieces stand on
## (KitWorld.surface_height). A surface is never changed in place
## (StageRules.sync writes a new one): it is kept as it is, uncopied.
static func _floor_key(env: Dictionary) -> Array:
	return [env["mode"], env["surface"]]


## Run `kind` from piece `from` to `to`, or {} when either isn't placed or
## `from` has no cable.
static func _run(kind: String, doc: Dictionary, world: Dictionary, from: String, to: String, drums: Dictionary) -> Dictionary:
	var target := KitDoc.find_item(doc, to)
	if not is_placed(doc, world, target):
		return {}
	var t := PartRegistry.get_type(target["type"])
	var end: Vector3 = (world["xforms"][to] as Transform3D) * (t.cable_anchor(target["params"]) as Vector3)
	var points := down_path(doc, world, from, Vector2(end.x, end.z), drums)
	if points.is_empty():
		return {}
	var env: Dictionary = doc["environment"]
	var at := points[points.size() - 1]
	var here := Vector2(at.x, at.z)
	var there := Vector2(end.x, end.z)
	if kind == "snake" and Setting.has_stage(env):
		# Over the decks the stage box stands on, and those joined to them at
		# their level, to the point of their exposed edge nearest the console,
		# and straight down there: it never jumps a gap or steps off a riser
		# on the way.
		var deck := StageSurface.top_at(env, here.x, here.y)
		var level := StageEdges.joined(env["surface"], deck) if not deck.is_empty() else []
		if not level.is_empty() and not _holds(level, StageSurface.top_at(env, there.x, there.y)):
			var edge := _nearest_edge(level, there)
			var way := _deck_way(env, level, here, edge)
			for i in way.size() - 1:
				points.append_array(_floor_leg(env, way[i], way[i + 1]))
			var out_there := edge + (there - edge).normalized() * 0.001
			points.append(Vector3(edge.x, _floor_y(env, out_there.x, out_there.y), edge.y))
			here = edge
	points.append_array(_floor_leg(env, here, there))
	points.append(end)
	points = _without_repeats(points)
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	length = length * (1.0 + SLACK) + EXTRA_M
	var display: String = doc.get("units", "in")
	return {"kind": kind, "from": from, "to": to, "points": points, "length": length,
		"standard": standard(length, kind, display), "unit": "m" if display == Units.CM else "ft"}


## Drum `item`'s shapes as the cables need them, kept in `drums`: {"xform",
## "into" (world to drum), "cores" (its shapes _THROUGH smaller, those with
## anything left), "boxes" (the box round each core), "box" (the drum's local
## box), "sphere" (its bounds), "bottom" (its lowest point's world height)}.
static func _drum(drums: Dictionary, world: Dictionary, item: Dictionary) -> Dictionary:
	if drums.has(item["id"]):
		return drums[item["id"]]
	var t := PartRegistry.get_type(item["type"])
	var xform: Transform3D = world["xforms"][item["id"]]
	var cores: Array[Dictionary] = []
	var boxes: Array[AABB] = []
	var low := Vector3.ONE * INF
	var high := -low
	var bottom := INF
	for s in ModelShapes.of(t, item["params"]):
		for q in ModelShapes.extremes(s):
			low = low.min(q)
			high = high.max(q)
			bottom = minf(bottom, (xform * q).y)
		var core := Overlap.shrunk(s, _THROUGH)
		if _is_empty(core):
			continue
		var pts := ModelShapes.extremes(core)
		var box := AABB(pts[0], Vector3.ZERO)
		for q in pts:
			box = box.expand(q)
		cores.append(core)
		boxes.append(box.grow(0.002))  # the extremes of a round side fall just short of it
	var drum := {"xform": xform, "into": xform.affine_inverse(), "cores": cores, "boxes": boxes,
		"box": AABB(low, high - low), "sphere": ModelShapes.bounds_of(t, item["params"]), "bottom": bottom}
	drums[item["id"]] = drum
	return drum


static func _is_empty(s: Dictionary) -> bool:
	match s["type"]:
		"box":
			var h: Vector3 = s["half"]
			return minf(h.x, minf(h.y, h.z)) <= 0.0
		"cylinder":
			return float(s["radius"]) <= 0.0 or float(s["half_height"]) <= 0.0
	return float(s["radius"]) <= 0.0


## Whether the straight line from a to b (world) goes into one of the drum's
## cores. Only the cores whose boxes it meets are sampled.
static func _goes_through(drum: Dictionary, a: Vector3, b: Vector3) -> bool:
	var la: Vector3 = (drum["into"] as Transform3D) * a
	var lb: Vector3 = (drum["into"] as Transform3D) * b
	var sphere: Dictionary = drum["sphere"]
	if sphere.is_empty():
		return false
	var centre: Vector3 = sphere["center"]
	if Geometry3D.get_closest_point_to_segment(centre, la, lb).distance_to(centre) > float(sphere["radius"]):
		return false
	if (drum["box"] as AABB).intersects_segment(la, lb) == null:
		return false
	var near: Array[Dictionary] = []
	for i in (drum["cores"] as Array).size():
		if (drum["boxes"][i] as AABB).intersects_segment(la, lb) != null:
			near.append(drum["cores"][i])
	if near.is_empty():
		return false
	var steps := maxi(ceili(la.distance_to(lb) / _SAMPLE), 1)
	for k in steps + 1:
		var q := la.lerp(lb, float(k) / steps)
		for s in near:
			if Overlap.contains(s, q):
				return true
	return false


## From the last of `pts`, on the drum, down its side and under it to below
## `to`. On the high side of a tilted drum, whose underside leans out past the
## point, the cable first steps out until its drop is clear.
static func _go_under(pts: PackedVector3Array, drum: Dictionary, to: Vector3) -> void:
	var from := pts[pts.size() - 1]
	var low := minf(float(drum["bottom"]) - _UNDER, to.y)
	var centre: Vector3 = (drum["xform"] as Transform3D) * (drum["box"] as AABB).get_center()
	var away := Vector3(from.x - centre.x, 0.0, from.z - centre.z).normalized()
	var side := from
	var gone := 0.0
	while gone < (drum["box"] as AABB).size.length() and _goes_through(drum, side, Vector3(side.x, low, side.z)):
		gone += _STEP
		side = from + away * gone
	if gone > 0.0:
		side += away * _THROUGH
		pts.append(side)
	pts.append(Vector3(side.x, low, side.z))
	pts.append(Vector3(to.x, low, to.z))


## Where the straight drop from the last of `pts` would go through the drum it
## stands on, adds the level run over the drum to the first step from which a
## drop clears it (at most to the edge of its box).
static func _drape(pts: PackedVector3Array, drum: Dictionary, env: Dictionary, toward: Variant) -> void:
	var from := pts[pts.size() - 1]
	if not _goes_through(drum, from, Vector3(from.x, _floor_y(env, from.x, from.z), from.z)):
		return
	var xform: Transform3D = drum["xform"]
	var into: Transform3D = drum["into"]
	var low: Vector3 = (drum["box"] as AABB).position
	var high: Vector3 = (drum["box"] as AABB).end
	var level := maxf(from.y, (xform * high).y + _OVER_TOP)
	var here3 := into * from
	var here := Vector2(here3.x, here3.z)
	var min_side := Vector2(low.x, low.z) - Vector2.ONE * _PAST_SIDE
	var max_side := Vector2(high.x, high.z) + Vector2.ONE * _PAST_SIDE
	var dir := Vector2.ZERO
	if toward != null:
		var aim: Vector3 = into * Vector3((toward as Vector2).x, from.y, (toward as Vector2).y)
		dir = (Vector2(aim.x, aim.z) - here).normalized()
	if dir == Vector2.ZERO:
		var nearest := INF
		for side in [[Vector2.LEFT, here.x - min_side.x], [Vector2.RIGHT, max_side.x - here.x],
				[Vector2.UP, here.y - min_side.y], [Vector2.DOWN, max_side.y - here.y]]:
			if side[1] < nearest:
				nearest = side[1]
				dir = side[0]
	# How far along `dir` the box ends.
	var run := INF
	for axis in 2:
		if not is_zero_approx(dir[axis]):
			run = minf(run, ((max_side[axis] if dir[axis] > 0.0 else min_side[axis]) - here[axis]) / dir[axis])
	# The point `gone` along, up on the level run.
	var along := func(gone: float) -> Vector3:
		var at := here + dir * gone
		var p: Vector3 = xform * Vector3(at.x, here3.y, at.y)
		return Vector3(p.x, level, p.z)
	var gone := 0.0
	while gone < run:
		gone = minf(gone + _STEP, run)
		var p: Vector3 = along.call(gone)
		if not _goes_through(drum, p, Vector3(p.x, _floor_y(env, p.x, p.z), p.z)):
			break
	# A drop that passes the check may still be that margin deep in the shell.
	var exit: Vector3 = along.call(minf(gone + _THROUGH, run))
	pts.append(Vector3(from.x, level, from.z))
	pts.append(Vector3(exit.x, level, exit.z))


## Whether `item` and everything it is mounted on is a known piece that sits
## where the kit puts it (no orphan in the chain).
static func is_placed(doc: Dictionary, world: Dictionary, item: Dictionary) -> bool:
	var it := item
	while true:
		if it.is_empty() or PartRegistry.get_type(it["type"]) == null:
			return false
		if not world["xforms"].has(it["id"]) or (world["orphans"] as PackedStringArray).has(it["id"]):
			return false
		if it["placement"]["kind"] != "mount":
			return true
		it = KitDoc.find_item(doc, it["placement"]["parent"])
	return false


## {id: true} for every item that is_placed, in one pass over the kit, where
## is_placed looks its parents up one at a time.
static func placed_ids(doc: Dictionary, world: Dictionary) -> Dictionary:
	var by_id := {}
	for it in doc["items"]:
		by_id[it["id"]] = it
	var orphans := {}
	for id in world["orphans"]:
		orphans[id] = true
	var out := {}
	for item in doc["items"]:
		var it: Dictionary = item
		var seen := {}
		while not it.is_empty() and not seen.has(it["id"]):
			if out.has(it["id"]):  # a parent already found placed
				out[item["id"]] = true
				break
			if PartRegistry.get_type(it["type"]) == null or not world["xforms"].has(it["id"]) or orphans.has(it["id"]):
				break
			if it["placement"]["kind"] != "mount":
				out[item["id"]] = true
				break
			seen[it["id"]] = true
			it = by_id.get(it["placement"]["parent"], {})
	return out


## Along the floor in a straight line from a to b (x, z), stepping straight
## up or down where it crosses the edge of a top pieces stand on
## (environment.surface: the stage's decks, the riser, the PA wings, the
## dock). Stretches at one height between edges run on as one.
static func _floor_leg(env: Dictionary, a: Vector2, b: Vector2) -> PackedVector3Array:
	var cuts: Array[float] = [0.0, 1.0]
	var d := b - a
	var e := StageSurface.EDGE
	for top: Dictionary in env["surface"]:
		if not top["stand"]:
			continue
		var lo := Vector2(top["x0"], top["z0"])
		var hi := Vector2(top["x1"], top["z1"])
		if maxf(a.x, b.x) < lo.x - e or minf(a.x, b.x) > hi.x + e or maxf(a.y, b.y) < lo.y - e or minf(a.y, b.y) > hi.y + e:
			continue
		for axis in 2:
			if is_zero_approx(d[axis]):
				continue
			var other := 1 - axis
			for edge: float in [lo[axis], hi[axis]]:
				var t := (edge - a[axis]) / d[axis]
				var across := a[other] + d[other] * t
				if t > 0.0 and t < 1.0 and across >= lo[other] - e and across <= hi[other] + e:
					cuts.append(t)
	cuts.sort()
	var out := PackedVector3Array()
	var last := NAN
	for i in cuts.size() - 1:
		if cuts[i + 1] - cuts[i] < 1e-12:
			continue
		# The height of a stretch is that under its middle: its ends are on edges.
		var mid := a.lerp(b, (cuts[i] + cuts[i + 1]) * 0.5)
		var y := _floor_y(env, mid.x, mid.y)
		var p := a.lerp(b, cuts[i])
		var q := a.lerp(b, cuts[i + 1])
		if not out.is_empty() and absf(y - last) < 1e-9:
			out[out.size() - 1] = Vector3(q.x, y, q.y)
		else:
			out.append(Vector3(p.x, y, p.y))
			out.append(Vector3(q.x, y, q.y))
		last = y
	return out


static func _floor_y(env: Dictionary, x: float, z: float) -> float:
	return KitWorld.surface_height(env, x, z) + _LIFT


## Whether `top` is one of `tops`.
static func _holds(tops: Array, top: Dictionary) -> bool:
	return not top.is_empty() and tops.any(func(t: Dictionary) -> bool: return is_same(t, top) or t == top)


## The point of the exposed edges of `tops` (StageEdges) nearest `p`, (x, z).
static func _nearest_edge(tops: Array, p: Vector2) -> Vector2:
	var best := p
	var best_d := INF
	for r: Dictionary in StageEdges.exposed_edges(tops):
		var q := Geometry2D.get_closest_point_to_segment(p, r["a"], r["b"])
		var dd := q.distance_squared_to(p)
		if dd < best_d:
			best = q
			best_d = dd
	return best


## A way over `level` (StageEdges.joined: tops at one height) from `a` to
## `b`, both on it: its corners, from a to b. Straight where that stays on
## them; else from top to top through the stretches they share (the shortest
## chain of tops, by their middles), each crossed at its point nearest b,
## then pulled straight wherever it stays on them.
static func _deck_way(env: Dictionary, level: Array, a: Vector2, b: Vector2) -> PackedVector2Array:
	if _stays_on(env, level, a, b):
		return PackedVector2Array([a, b])
	var start := _top_of(level, a)
	var goal := _top_of(level, b)
	if start < 0 or goal < 0:
		return PackedVector2Array([a, b])
	var next := {}  # top -> [[top, lo, hi]]
	for l: Array in StageEdges.links(level):
		(next.get_or_add(l[0], []) as Array).append([l[1], l[2], l[3]])
		(next.get_or_add(l[1], []) as Array).append([l[0], l[2], l[3]])
	var mids := PackedVector2Array()
	for t: Dictionary in level:
		mids.append(Vector2((float(t["x0"]) + float(t["x1"])) * 0.5, (float(t["z0"]) + float(t["z1"])) * 0.5))
	var dist := {start: 0.0}
	var came := {}  # top -> [the top before, lo, hi]
	var done := {}
	while true:
		var at := -1
		for i: int in dist:
			if not done.has(i) and (at < 0 or dist[i] < dist[at]):
				at = i
		if at < 0 or at == goal:
			break
		done[at] = true
		for n: Array in next.get(at, []):
			var cost: float = dist[at] + mids[at].distance_to(mids[n[0]])
			if not done.has(n[0]) and cost < dist.get(n[0], INF):
				dist[n[0]] = cost
				came[n[0]] = [at, n[1], n[2]]
	if not dist.has(goal):
		return PackedVector2Array([a, b])
	var through := []
	var i := goal
	while i != start:
		var c: Array = came[i]
		through.push_front(b.clamp(c[1], c[2]))
		i = c[0]
	var pts := PackedVector2Array([a])
	for q: Vector2 in through:
		pts.append(q)
	pts.append(b)
	var out := PackedVector2Array([a])
	var from := 0
	while from < pts.size() - 1:
		var to := pts.size() - 1
		while to > from + 1 and not _stays_on(env, level, pts[from], pts[to]):
			to -= 1
		out.append(pts[to])
		from = to
	return out


## The index of the first of `tops` with `p` on it, or -1.
static func _top_of(tops: Array, p: Vector2) -> int:
	for i in tops.size():
		if StageSurface.contains(tops[i], p.x, p.y):
			return i
	return -1


## Whether the straight way from `a` to `b` lies on `level` all along (gaps
## of StageEdges.FLUSH between its tops are no gap) and never under a higher
## top pieces stand on (a riser's decks on the stage).
static func _stays_on(env: Dictionary, level: Array, a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var length := d.length()
	if length < 1e-9:
		return _top_of(level, a) >= 0
	var gap := StageEdges.FLUSH / length
	var spans := []
	for t: Dictionary in level:
		var span := _clip(a, d, t, StageSurface.EDGE)
		if span.x <= span.y:
			spans.append(span)
	spans.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	var reached := 0.0
	for span: Vector2 in spans:
		if span.x > reached + gap:
			return false
		reached = maxf(reached, span.y)
	if reached < 1.0 - gap:
		return false
	var y := float(level[0]["y"])
	for t: Dictionary in env["surface"]:
		if t["stand"] and float(t["y"]) > y + StageEdges.FLUSH:
			var span := _clip(a, d, t, -StageSurface.EDGE)
			if (span.y - span.x) * length > StageEdges.FLUSH:
				return false
	return true


## The part of the way from `a` along `d` (t from 0 to 1) over top `t`'s
## rectangle, `grow` larger on every side: (t0, t1), t0 > t1 when none.
static func _clip(a: Vector2, d: Vector2, t: Dictionary, grow: float) -> Vector2:
	var lo := Vector2(float(t["x0"]) - grow, float(t["z0"]) - grow)
	var hi := Vector2(float(t["x1"]) + grow, float(t["z1"]) + grow)
	var t0 := 0.0
	var t1 := 1.0
	for axis in 2:
		if absf(d[axis]) < 1e-12:
			if a[axis] < lo[axis] or a[axis] > hi[axis]:
				return Vector2(1.0, 0.0)
			continue
		var u := (lo[axis] - a[axis]) / d[axis]
		var v := (hi[axis] - a[axis]) / d[axis]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	return Vector2(t0, t1)


static func _without_repeats(pts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in pts:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 1e-4:
			out.append(p)
	return out


## `pts` with each corner rounded off inside the angle it makes, so the cable
## never swings out under the floor or into what it runs along.
static func _rounded(pts: PackedVector3Array) -> PackedVector3Array:
	if pts.size() < 3:
		return pts
	var out := PackedVector3Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var p := pts[i]
		var a := p.move_toward(pts[i - 1], minf(_BEND, p.distance_to(pts[i - 1]) * 0.5))
		var b := p.move_toward(pts[i + 1], minf(_BEND, p.distance_to(pts[i + 1]) * 0.5))
		for k in 5:
			var t := k / 4.0
			out.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	out.append(pts[pts.size() - 1])
	return _without_repeats(out)
