class_name MicCables
## The mic cables and digital snakes: where each one runs, the standard length
## to buy for it and how it is drawn. A run goes from its source down whatever
## holds it to the floor, along the floor (the tops pieces stand on, stepping
## straight down or up at each one's edge) and up to the input. A snake on a
## stage runs over the decks to the point of their edge nearest the console
## and clear of stairs and ramps, comes straight down there and runs on to
## the console on the audience floor, round the stairs and ramps.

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
## The tops of the pieces a stage is climbed by (StageSurface.SOURCES): the
## snake keeps _WAY_CLEAR off them, coming down the deck's edge and on the
## floor.
static var _WAYS_UP := [StageSurface.SOURCES["stage_stairs"]["name"], StageSurface.SOURCES["loading_ramp"]["name"]]
## Metres the snake keeps off the footprint of stairs or a ramp: its radius
## and 5 cm.
const _WAY_CLEAR := _SNAKE_R + 0.05


## One "xlr" run per plugged mic or DI box, then one "snake" run per stage box
## with a console: {"kind", "from", "to", "points" (world), "length" (metres,
## with slack), "standard", "unit" ("m" or "ft"), "key", "down": the points of
## its way down from its source to the floor (down_path)}. A piece that isn't
## placed (an orphan, or on one) has none. "key" holds all that the run is
## worked out from (_key): a run whose key is in `known` ({key: run}, as an
## earlier call gave them) is taken from there, not worked out again, so a
## drag redoes only the runs of what moved. A mic's cable goes by the tops
## it lies over alone: one of `known` is taken when all else it is worked
## out from is as it was and so are the tops under it (its "floor"), and its
## way down is taken when only its far end has moved; its key holds its
## points, so a cable that runs another way has another key.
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
	var env: Dictionary = doc["environment"]
	var units: String = doc.get("units", "in")
	var floor_no: int = _floor_key(env, false)[0]
	var snake_common := [units, _floor_key(env, true)]
	var moved := {}  # floor number -> the tops changed since (_moved_since)
	# The known mic cables by all they are worked out from but the floor, and by their ways down.
	var by_core := {}
	var downs := {}
	for run: Dictionary in known.values():
		if run.has("core"):
			by_core[run["core"]] = run
			downs[run["down_key"]] = run
	for w in wanted:
		var source := _chain(w[1], by_id, world)
		var ends: Array = source + _chain(w[2], by_id, world)
		if w[0] == "snake":
			var key: Array = w + snake_common + ends
			if known.has(key):
				out.append(known[key])
				continue
			var run := _run(w[0], doc, world, w[1], w[2], drums, null, by_id)
			if not run.is_empty():
				run["key"] = key
				out.append(run)
			continue
		var core: Array = w + [units, env["mode"]] + ends
		var was: Dictionary = by_core.get(core, {})
		if not was.is_empty() and _floor_as_it_was(env, floor_no, was, "", moved):
			out.append(was)
			continue
		var down_key := _down_key(source, w[2], by_id, world, env["mode"])
		var had: Dictionary = downs.get(down_key, {})
		var down: Variant = null
		if not had.is_empty() and _floor_as_it_was(env, floor_no, had, "down_", moved):
			down = had["down"]
		var run := _run(w[0], doc, world, w[1], w[2], drums, down, by_id)
		if run.is_empty():
			continue
		run["core"] = core
		run["down_key"] = down_key
		run["floor_no"] = floor_no
		run["down_floor_no"] = floor_no
		run["down_box"] = _box(run["down"])
		run["key"] = core + [run["points"]]
		out.append(run)
	return out


## Whether the floor under mic cable `run`, or (`part` "down_") under its
## way down, is as it was: the standing tops in its "box" as they were on
## its "surface" when its "floor_no" was the floor's number (_floor_key).
## On that floor, or when none of the tops changed since that floor
## (_moved_since: `moved` keeps them for the call) reaches into the box, or
## the same tops are there; then the run is as good on this floor
## (floor_no), and says so.
static func _floor_as_it_was(env: Dictionary, floor_no: int, run: Dictionary, part: String, moved: Dictionary) -> bool:
	var was := int(run[part + "floor_no"])
	if was == floor_no:
		return true
	var box: Rect2 = run[part + "box"]
	if not moved.has(was):
		moved[was] = _moved_since(was, floor_no)
	var since: Variant = moved[was]
	var same: bool
	if since != null:
		same = not (since as Array).any(func(r: Rect2) -> bool: return r.intersects(box, true))
	else:
		same = _standing(env["surface"], box) == _standing(run["surface"], box)
	if same:
		run[part + "floor_no"] = floor_no
	return same


## The standing tops of `surface` reaching into `r` (x, z) or within EDGE of
## it, in its order: all the heights there can come from. (A walk through
## them all: `surface` may be one gone, which the index top_at looks in
## isn't kept for.)
static func _standing(surface: Array, r: Rect2) -> Array:
	var e := StageSurface.EDGE
	return surface.filter(func(t: Dictionary) -> bool:
		return t["stand"] and float(t["x0"]) - e <= r.end.x and float(t["x1"]) + e >= r.position.x \
			and float(t["z0"]) - e <= r.end.y and float(t["z1"]) + e >= r.position.y)


## The rectangles (x, z) of the standing tops of floor number `was` (of
## _floors) changed, in their places, in floor number `now`: those that
## were and those that are, a hair larger. Null when they can't be told so
## (a floor no longer kept, a different number of tops, or many changed).
static func _moved_since(was: int, now: int) -> Variant:
	var a: Array = []
	var b: Array = []
	for f: Array in _floors:
		if f[1] == was:
			a = f[0]
		elif f[1] == now:
			b = f[0]
	if a.is_empty() or b.is_empty() or a[0] != b[0]:
		return null
	var tops_a: Array = a[1]
	var tops_b: Array = b[1]
	if tops_a.size() != tops_b.size():
		return null
	var out: Array[Rect2] = []
	for i in tops_a.size():
		if tops_a[i] != tops_b[i]:
			if out.size() >= 16:
				return null
			for t: Dictionary in [tops_a[i], tops_b[i]]:
				out.append(Rect2(float(t["x0"]), float(t["z0"]), float(t["x1"]) - float(t["x0"]), float(t["z1"]) - float(t["z0"])).grow(StageSurface.EDGE * 2.0))
	return out


## The rectangle (x, z) round `points`, the tops whose height any of the
## run's points or the floor between them takes lie in or by.
static func _box(points: PackedVector3Array) -> Rect2:
	var r := Rect2(points[0].x, points[0].z, 0.0, 0.0)
	for p in points:
		r = r.expand(Vector2(p.x, p.z))
	return r.grow(StageSurface.EDGE)


## All that a source's way down to the floor (down_path) is worked out from
## but the floor: the setting (`mode`), the source and all it is mounted on
## (`chain`, _chain), and when it all stands on a drum, where the cable runs
## to (piece `to`'s end of it), as the drop drapes over the drum toward it.
static func _down_key(chain: Array, to: String, by_id: Dictionary, world: Dictionary, mode: String) -> Array:
	var key: Array = ["down", mode] + chain
	var root := PartRegistry.get_type(chain[-1][1]) if not chain.is_empty() else null
	var target: Dictionary = by_id.get(to, {})
	if root != null and root.category == "drums" and not target.is_empty() and world["xforms"].has(to):
		var t := PartRegistry.get_type(target["type"])
		var anchor: Variant = t.cable_anchor(target["params"]) if t != null else null
		if anchor != null:
			var end: Vector3 = (world["xforms"][to] as Transform3D) * (anchor as Vector3)
			key.append(Vector2(end.x, end.z))
	return key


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


## Lays `node`, the cable build made for a run like `run` (the same kind),
## along `run`'s way instead (Cables.restretch). False, changing nothing,
## when it can't (High detail).
static func restretch(node: Node3D, run: Dictionary) -> bool:
	return node.get_meta("mic_cable", "") == run["kind"] \
		and Cables.restretch(node, run["points"], _SNAKE_R if run["kind"] == "snake" else _XLR_R)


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


## Piece `id` and everything it is mounted on, as a run's key holds them
## (runs): for each, its id, type, settings, placement and transform and
## whether it is an orphan, from the piece down. Copies, so a later edit
## made in place can't change it.
static func _chain(id: String, by_id: Dictionary, world: Dictionary) -> Array:
	var out := []
	var xforms: Dictionary = world["xforms"]
	var orphans: PackedStringArray = world["orphans"]
	var it: Dictionary = by_id.get(id, {})
	var seen := {}
	while not it.is_empty() and not seen.has(it["id"]):
		seen[it["id"]] = true
		out.append([it["id"], it["type"], it["params"].duplicate(true), it["placement"].duplicate(true),
			xforms.get(it["id"]), orphans.has(it["id"])])
		if it["placement"]["kind"] != "mount":
			break
		it = by_id.get(it["placement"]["parent"], {})
	return out


## What the floor's height and, for the snake (`snake`), its way off the
## stage come from: the setting and environment.surface. A mic's cable goes
## by the tops pieces stand on alone (KitWorld.surface_height), so stairs,
## a ramp or truss moved re-route only the snake, which keeps clear of the
## stairs and ramps (_ways_up). A surface is never changed in place
## (StageRules.sync writes a new one): it is kept as it is, uncopied, and
## its tops are shared with the standing ones taken from it.
static func _floor_key(env: Dictionary, snake: bool) -> Array:
	var surface: Array = env["surface"]
	if _keyed.is_empty() or not is_same(_keyed[0], surface) or _keyed[1] != surface.size() or _keyed[2] != env["mode"]:
		_keyed = [surface, surface.size(), env["mode"], [], []]
	var key: Array = _keyed[4 if snake else 3]
	if key.is_empty():
		var floor := [env["mode"], surface if snake else surface.filter(func(t: Dictionary) -> bool: return t["stand"])]
		key.append(_floor_number(floor))
	return key


## The surface the floor keys were last asked for (a surface is never
## changed in place), its size and the setting then, and its keys (_floor_key:
## the standing tops', the snake's), each [] till asked for.
static var _keyed: Array = []


## The floors runs were last worked out on, the newest last, each [floor,
## its number]: a snake's key holds the number, and a mic cable the one it
## was worked out on, quick to look up, not the floor's every top. Numbers
## are never given again, so a key holding one is only ever for its own
## floor.
static var _floors: Array = []
static var _floors_made := 0


## `floor`'s number (_floors): the number it was given, when it is one of
## the last few; else a new one.
static func _floor_number(floor: Array) -> int:
	for i in range(_floors.size() - 1, -1, -1):
		if _floors[i][0] == floor:
			return _floors[i][1]
	_floors_made += 1
	_floors.append([floor, _floors_made])
	if _floors.size() > 4:
		_floors.pop_front()
	return _floors_made


## Run `kind` from piece `from` to `to`, or {} when either isn't placed or
## `from` has no cable.
## `down`, when given, is its way down (as down_path gives it); `by_id`
## (id -> item), when given, where its pieces are looked up. A mic cable
## ("xlr") also has "box", the rectangle (x, z) round it, and "surface",
## the surface it was worked out on: all the heights it takes come from its
## standing tops in the box.
static func _run(kind: String, doc: Dictionary, world: Dictionary, from: String, to: String, drums: Dictionary, down: Variant = null, by_id: Dictionary = {}) -> Dictionary:
	var target: Dictionary = by_id.get(to, {}) if not by_id.is_empty() else KitDoc.find_item(doc, to)
	if not is_placed(doc, world, target):
		return {}
	var t := PartRegistry.get_type(target["type"])
	var end: Vector3 = (world["xforms"][to] as Transform3D) * (t.cable_anchor(target["params"]) as Vector3)
	var points: PackedVector3Array = (down as PackedVector3Array).duplicate() if down != null \
		else down_path(doc, world, from, Vector2(end.x, end.z), drums)
	if points.is_empty():
		return {}
	var down_points := points.duplicate()
	var env: Dictionary = doc["environment"]
	var at := points[points.size() - 1]
	var here := Vector2(at.x, at.z)
	var there := Vector2(end.x, end.z)
	var floor_way := PackedVector2Array([here, there])
	# A mic cable runs straight on from its way down to its end: it lies in
	# the rectangle round the two, over the tops there.
	var box := Rect2()
	if kind == "xlr":
		box = _box(points).expand(there).grow(StageSurface.EDGE)
	if kind == "snake" and Setting.has_stage(env):
		# Over the decks the stage box stands on, and those joined to them at
		# their level, to the point of their exposed edge nearest the console
		# clear of stairs and ramps, and straight down there: it never jumps
		# a gap or steps off a riser on the way. On the floor it goes round
		# the stairs and ramps.
		var ways := _ways_up(env)
		var deck := StageSurface.top_at(env, here.x, here.y)
		var level := StageEdges.joined(env["surface"], deck) if not deck.is_empty() else []
		if not level.is_empty() and not _holds(level, StageSurface.top_at(env, there.x, there.y)):
			var edge := _nearest_edge(env["surface"], level, there, ways)
			var way := _deck_way(env, level, here, edge)
			for i in way.size() - 1:
				points.append_array(_floor_leg(env, way[i], way[i + 1]))
			var out_there := edge + (there - edge).normalized() * 0.001
			points.append(Vector3(edge.x, _floor_y(env, out_there.x, out_there.y), edge.y))
			here = edge
		floor_way = _round_ways(ways, here, there)
	for i in floor_way.size() - 1:
		points.append_array(_floor_leg(env, floor_way[i], floor_way[i + 1]))
	points.append(end)
	points = _without_repeats(points)
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	length = length * (1.0 + SLACK) + EXTRA_M
	var display: String = doc.get("units", "in")
	var run := {"kind": kind, "from": from, "to": to, "points": points, "length": length,
		"standard": standard(length, kind, display), "unit": "m" if display == Units.CM else "ft", "down": down_points}
	if kind == "xlr":
		run["box"] = box
		run["surface"] = env["surface"]
	return run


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
	var lo_x := minf(a.x, b.x) - e
	var hi_x := maxf(a.x, b.x) + e
	var lo_z := minf(a.y, b.y) - e
	var hi_z := maxf(a.y, b.y) + e
	var along_x := not is_zero_approx(d.x)
	var along_z := not is_zero_approx(d.y)
	# The standing tops the line passes over or by (each once): only those
	# can cut it.
	for top: Dictionary in StageSurface.standing_near(env["surface"], Rect2(lo_x, lo_z, hi_x - lo_x, hi_z - lo_z)):
		var x0 := float(top["x0"])
		var x1 := float(top["x1"])
		var z0 := float(top["z0"])
		var z1 := float(top["z1"])
		if x0 > hi_x or x1 < lo_x or z0 > hi_z or z1 < lo_z:
			continue
		# Where the line crosses each of the top's edges, along it.
		if along_x:
			var t := (x0 - a.x) / d.x
			var across := a.y + d.y * t
			if t > 0.0 and t < 1.0 and across >= z0 - e and across <= z1 + e:
				cuts.append(t)
			t = (x1 - a.x) / d.x
			across = a.y + d.y * t
			if t > 0.0 and t < 1.0 and across >= z0 - e and across <= z1 + e:
				cuts.append(t)
		if along_z:
			var t := (z0 - a.y) / d.y
			var across := a.x + d.x * t
			if t > 0.0 and t < 1.0 and across >= x0 - e and across <= x1 + e:
				cuts.append(t)
			t = (z1 - a.y) / d.y
			across = a.x + d.x * t
			if t > 0.0 and t < 1.0 and across >= x0 - e and across <= x1 + e:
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


## The footprints of `env`'s stairs and ramps (_WAYS_UP), _WAY_CLEAR larger.
static func _ways_up(env: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for t: Dictionary in env["surface"]:
		if _WAYS_UP.has(t["name"]):
			out.append(Rect2(t["x0"], t["z0"], float(t["x1"]) - float(t["x0"]), float(t["z1"]) - float(t["z0"])).grow(_WAY_CLEAR))
	return out


## The point of the exposed edges of `level` (StageEdges.level_edges: tops of
## `surface` joined at one height) nearest `p`, (x, z), off the stretches
## where they pass through `ways` (_ways_up): the snake doesn't come down
## onto stairs or a ramp, nor beside them closer than _WAY_CLEAR. Any point
## of the edges when they all do.
static func _nearest_edge(surface: Array, level: Array, p: Vector2, ways: Array[Rect2]) -> Vector2:
	var runs := StageEdges.level_edges(surface, level)
	var best := p
	var best_d := INF
	for r: Dictionary in runs:
		# No stretch of a run is nearer than the run.
		if Geometry2D.get_closest_point_to_segment(p, r["a"], r["b"]).distance_squared_to(p) >= best_d:
			continue
		for piece: Array in _off(r["a"], r["b"], ways):
			var q := Geometry2D.get_closest_point_to_segment(p, piece[0], piece[1])
			var dd := q.distance_squared_to(p)
			if dd < best_d:
				best = q
				best_d = dd
	if best_d < INF:
		return best
	for r: Dictionary in runs:
		var q := Geometry2D.get_closest_point_to_segment(p, r["a"], r["b"])
		var dd := q.distance_squared_to(p)
		if dd < best_d:
			best = q
			best_d = dd
	return best


## The shortest way on the floor from `a` to `b` (x, z) that never goes into
## one of `ways` (_ways_up: rectangles), going round them by their corners:
## its corners, from a to b. A rectangle that `a` or `b` is in is no
## obstacle; with no way round, the straight way.
static func _round_ways(ways: Array[Rect2], a: Vector2, b: Vector2) -> PackedVector2Array:
	# Their insides, by a hair: a way along a side or through a corner is clear.
	var walls: Array[Rect2] = []
	for r in ways:
		var inner := r.grow(-1e-6)
		if not inner.has_point(a) and not inner.has_point(b):
			walls.append(inner)
	if not walls.any(func(w: Rect2) -> bool: return _into(a, b, w)):
		return PackedVector2Array([a, b])
	var points := PackedVector2Array([a, b])
	for w in walls:
		var r := w.grow(1e-6)
		for q: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			if not walls.any(func(o: Rect2) -> bool: return o.has_point(q)):
				points.append(q)
	# Dijkstra over the few points: each step one that goes into no rectangle.
	var n := points.size()
	var dist: Array[float] = []
	dist.resize(n)
	dist.fill(INF)
	dist[0] = 0.0
	var came: Array[int] = []
	came.resize(n)
	came.fill(-1)
	var done: Array[bool] = []
	done.resize(n)
	done.fill(false)
	while true:
		var at := -1
		for i in n:
			if not done[i] and dist[i] < INF and (at < 0 or dist[i] < dist[at]):
				at = i
		if at < 0 or at == 1:
			break
		done[at] = true
		for i in n:
			if done[i]:
				continue
			var cost := dist[at] + points[at].distance_to(points[i])
			if cost < dist[i] and not walls.any(func(w: Rect2) -> bool: return _into(points[at], points[i], w)):
				dist[i] = cost
				came[i] = at
	if came[1] < 0:
		return PackedVector2Array([a, b])
	var back: Array[int] = [1]
	while back[0] != 0:
		back.push_front(came[back[0]])
	var out := PackedVector2Array()
	for i in back:
		out.append(points[i])
	return out


## Whether the straight way from `a` to `b` goes into `r` (its inside: along
## a side, or through a corner, is not into it).
static func _into(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for axis in 2:
		var lo: float = r.position[axis]
		var hi: float = r.end[axis]
		if absf(d[axis]) < 1e-12:
			if a[axis] <= lo or a[axis] >= hi:
				return false
			continue
		var u := (lo - a[axis]) / d[axis]
		var v := (hi - a[axis]) / d[axis]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	return t1 > t0


## The stretches [from, to] of the edge run `a`..`b` (along x or z, a first)
## outside every one of `rects`.
static func _off(a: Vector2, b: Vector2, rects: Array[Rect2]) -> Array:
	var axis := 0 if absf(b.x - a.x) >= absf(b.y - a.y) else 1
	var across := 1 - axis
	var cut := []  # [lo, hi] along `axis`
	for r in rects:
		if a[across] >= r.position[across] and a[across] <= r.end[across] \
				and r.end[axis] >= a[axis] and r.position[axis] <= b[axis]:
			cut.append([maxf(r.position[axis], a[axis]), minf(r.end[axis], b[axis])])
	cut.sort_custom(func(u: Array, v: Array) -> bool: return u[0] < v[0])
	var out := []
	var at: float = a[axis]
	for c: Array in cut:
		if c[0] > at:
			out.append([_on_run(a, axis, at), _on_run(a, axis, c[0])])
		at = maxf(at, c[1])
	if at < b[axis]:
		out.append([_on_run(a, axis, at), b])
	return out


## The point of the run through `a` along `axis` at `v` on that axis.
static func _on_run(a: Vector2, axis: int, v: float) -> Vector2:
	var q := a
	q[axis] = v
	return q


## A way over `level` (StageEdges.joined: tops at one height) from `a` to
## `b`, both on it: its corners, from a to b. Straight where that stays on
## them; else the shortest way between the points where it may turn (_route)
## that never goes under or over a higher top, pulled straight wherever it
## stays on them and clear of them. Where higher tops leave no such way (the
## box's top boxed in by them), the way takes no notice of them.
static func _deck_way(env: Dictionary, level: Array, a: Vector2, b: Vector2) -> PackedVector2Array:
	var higher := _higher(env, level)
	if _stays_on(level, higher, a, b):
		return PackedVector2Array([a, b])
	var pts := _route(level, higher, a, b, true)
	if pts.is_empty():
		pts = _route(level, higher, a, b, false)
	if pts.is_empty():
		return PackedVector2Array([a, b])
	var out := PackedVector2Array([a])
	var from := 0
	while from < pts.size() - 1:
		var to := pts.size() - 1
		while to > from + 1 and not _stays_on(level, higher, pts[from], pts[to]):
			to -= 1
		out.append(pts[to])
		from = to
	return out


## The shortest way over `level` from `a` to `b` (A*), from a to b:
## between the points it may turn at (a, b, and on each stretch two tops of
## it share, StageEdges.links, the point nearest b and its two ends), each
## step across one top. With `clear`, no step goes under or over a higher
## top (_under_higher). Empty when there is none.
static func _route(level: Array, higher: Array, a: Vector2, b: Vector2, clear: bool) -> PackedVector2Array:
	if a.is_equal_approx(b):
		return PackedVector2Array()
	var points := PackedVector2Array([a, b])
	var on := [_tops_of(level, a), _tops_of(level, b)]  # the tops each point is on
	var seen := {}  # a point, to the micrometre -> its index
	for l: Array in StageEdges.links(level):
		var lo: Vector2 = l[2]
		var hi: Vector2 = l[3]
		for q: Vector2 in [b.clamp(lo, hi), lo, hi]:
			var key := Vector2i(roundi(q.x * 1e6), roundi(q.y * 1e6))
			var i: int = seen.get(key, -1)
			if i < 0:
				i = points.size()
				seen[key] = i
				points.append(q)
				on.append([])
			var have: Array = on[i]
			for t: int in [l[0], l[1]]:
				if not have.has(t):
					have.append(t)
	var by_top := {}
	for i in points.size():
		for t: int in on[i]:
			(by_top.get_or_add(t, []) as Array).append(i)
	# A step lies on the top it crosses, so only the higher tops over that
	# top can be in its way.
	var over := {}
	if clear:
		for h: Dictionary in higher:
			for t: int in by_top:
				var top: Dictionary = level[t]
				if float(h["x0"]) < float(top["x1"]) - StageSurface.EDGE and float(h["x1"]) > float(top["x0"]) + StageSurface.EDGE \
						and float(h["z0"]) < float(top["z1"]) - StageSurface.EDGE and float(h["z1"]) > float(top["z0"]) + StageSurface.EDGE:
					(over.get_or_add(t, []) as Array).append(h)
	var dist := {0: 0.0}
	var came := {}
	var done := {}
	# [the way's length so far and on in a straight line to b, a point]: the shortest first.
	var heap := [[a.distance_to(b), 0]]
	while not heap.is_empty():
		var at: int = _pop(heap)[1]
		if done.has(at):
			continue
		if at == 1:
			break
		done[at] = true
		for t: int in on[at]:
			var check: Array = over.get(t, [])
			for n: int in by_top[t]:
				if done.has(n):
					continue
				var cost: float = dist[at] + points[at].distance_to(points[n])
				if cost < dist.get(n, INF) and (check.is_empty() or not _under_higher(check, points[at], points[n])):
					dist[n] = cost
					came[n] = at
					_push(heap, [cost + points[n].distance_to(b), n])
	if not dist.has(1):
		return PackedVector2Array()
	var back := [1]
	while back[0] != 0:
		back.push_front(came[back[0]])
	var out := PackedVector2Array()
	for i: int in back:
		out.append(points[i])
	return out


## Puts `entry` ([cost, ...]) into the binary heap `heap`, least cost first.
static func _push(heap: Array, entry: Array) -> void:
	heap.append(entry)
	var i := heap.size() - 1
	while i > 0:
		var up := (i - 1) >> 1
		if heap[up][0] <= entry[0]:
			break
		heap[i] = heap[up]
		i = up
	heap[i] = entry


## Takes the entry of least cost out of the binary heap `heap`.
static func _pop(heap: Array) -> Array:
	var first: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return first
	var i := 0
	var n := heap.size()
	while true:
		var child := 2 * i + 1
		if child >= n:
			break
		if child + 1 < n and heap[child + 1][0] < heap[child][0]:
			child += 1
		if heap[child][0] >= last[0]:
			break
		heap[i] = heap[child]
		i = child
	heap[i] = last
	return first


## The indices of the tops of `tops` with `p` on them.
static func _tops_of(tops: Array, p: Vector2) -> Array:
	var out := []
	for i in tops.size():
		if StageSurface.contains(tops[i], p.x, p.y):
			out.append(i)
	return out


## The tops pieces stand on of `env` higher than `level`'s (by more than
## StageEdges.FLUSH): a riser's decks over the stage's.
static func _higher(env: Dictionary, level: Array) -> Array:
	var y := float(level[0]["y"])
	return env["surface"].filter(func(t: Dictionary) -> bool: return t["stand"] and float(t["y"]) > y + StageEdges.FLUSH)


## Whether the straight way from `a` to `b` goes under (or over) one of
## `higher` for more than StageEdges.FLUSH.
static func _under_higher(higher: Array, a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var length := d.length()
	for t: Dictionary in higher:
		var span := _clip(a, d, t, -StageSurface.EDGE)
		if (span.y - span.x) * length > StageEdges.FLUSH:
			return true
	return false


## Whether the straight way from `a` to `b` lies on `level` all along (gaps
## of StageEdges.FLUSH between its tops are no gap) and never under or over
## one of `higher` (_higher: a riser's decks on the stage; _under_higher).
static func _stays_on(level: Array, higher: Array, a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var length := d.length()
	if length < 1e-9:
		return not _tops_of(level, a).is_empty()
	var gap := StageEdges.FLUSH / length
	var lo := a.min(b) - Vector2.ONE * StageSurface.EDGE
	var hi := a.max(b) + Vector2.ONE * StageSurface.EDGE
	var spans := []
	for t: Dictionary in level:
		if float(t["x1"]) < lo.x or float(t["x0"]) > hi.x or float(t["z1"]) < lo.y or float(t["z0"]) > hi.y:
			continue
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
	return not _under_higher(higher, a, b)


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
