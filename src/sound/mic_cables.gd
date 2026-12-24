class_name MicCables
## The mic cables and digital snakes: where each one runs, the standard length
## to buy for it and how it is drawn. A run goes from its source down whatever
## holds it to the floor, along the floor and up to the input. A snake on a
## stage leaves it by the front edge for the console on the audience floor.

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


## What the floor's height comes from (KitWorld.surface_height): the stage, if
## it is on, and the riser.
static func _floor_key(env: Dictionary) -> Array:
	return [env["mode"], (env["stage"] as Dictionary).duplicate(true), (env["riser"] as Dictionary).duplicate(true)]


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
	if kind == "snake" and env["mode"] == "stage" and _on_stage(env, here) and not _on_stage(env, there):
		# Over the deck to the edge nearest the console and down it.
		var half := Vector2(env["stage"]["width"], env["stage"]["depth"]) * 0.5
		var edge := there.clamp(-half, half)
		points.append_array(_floor_leg(env, here, edge))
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


## Along the floor in a straight line from a to b (x, z), stepping up or down
## at each riser or stage edge on the way.
static func _floor_leg(env: Dictionary, a: Vector2, b: Vector2) -> PackedVector3Array:
	var boxes: Array[Rect2] = []
	var riser: Dictionary = env["riser"]
	if riser["enabled"]:
		boxes.append(Rect2(riser["x"] - riser["width"] * 0.5, riser["z"] - riser["depth"] * 0.5, riser["width"], riser["depth"]))
	if env["mode"] == "stage":
		var stage: Dictionary = env["stage"]
		boxes.append(Rect2(-stage["width"] * 0.5, -stage["depth"] * 0.5, stage["width"], stage["depth"]))
	var cuts: Array[float] = [0.0, 1.0]
	var d := b - a
	for box in boxes:
		for axis in 2:
			if is_zero_approx(d[axis]):
				continue
			for edge in [box.position[axis], box.end[axis]]:
				var t: float = (float(edge) - a[axis]) / d[axis]
				if t > 0.0 and t < 1.0:
					cuts.append(t)
	cuts.sort()
	var out := PackedVector3Array()
	for i in cuts.size() - 1:
		# The height of a stretch is that under its middle: its ends are on edges.
		var mid := a.lerp(b, (cuts[i] + cuts[i + 1]) * 0.5)
		var y := _floor_y(env, mid.x, mid.y)
		for t in [cuts[i], cuts[i + 1]]:
			var q := a.lerp(b, t)
			out.append(Vector3(q.x, y, q.y))
	return out


static func _floor_y(env: Dictionary, x: float, z: float) -> float:
	return KitWorld.surface_height(env, x, z) + _LIFT


static func _on_stage(env: Dictionary, p: Vector2) -> bool:
	var stage: Dictionary = env["stage"]
	return absf(p.x) <= stage["width"] * 0.5 and absf(p.y) <= stage["depth"] * 0.5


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
