class_name StageSnap
## Where a stage piece goes when it is placed by the decks: stairs, the
## loading ramp and the loading dock meet the nearest free deck edge with
## their local +Z end, facing in, and a PA wing's side goes flush with one.
## A free edge is the side of a standing top (environment.surface) with the
## ground beyond it, so a join between two decks is no edge. No nodes: it
## tests headless.

## Metres a piece's footprint can be from a free edge and still go to it.
const REACH := 0.5
## Metres past an edge where the ground is looked for.
const BEYOND := 0.01
## The pieces that meet an edge with their local +Z end, facing in.
const FACING := ["stage_stairs", "loading_ramp", "loading_dock"]
## Of those, the ones that climb to the deck: they take its top as `height`.
const CLIMBING := ["stage_stairs", "loading_ramp"]


## Where `item` goes when placed at (x, z) turned `rot_y` in `doc`:
## {"x", "z", "rot_y", "params"}.
## - Stairs, ramp and dock whose footprint is within REACH of a free edge:
##   their +Z end flush against the nearest (by the point (x, z)), facing
##   in, slid along it to (x, z). Stairs and ramp take that top's height;
##   the dock keeps its own.
## - A PA wing within REACH of one: turned to the nearest quarter turn, its
##   side facing the edge flush with it, slid along it to (x, z).
## - Anything else, or nothing in reach, as given.
static func snap(doc: Dictionary, item: Dictionary, x: float, z: float, rot_y: float) -> Dictionary:
	var out := {"x": x, "z": z, "rot_y": rot_y, "params": (item["params"] as Dictionary).duplicate(true)}
	var type_id: String = item["type"]
	if not (FACING.has(type_id) or type_id == "pa_wing"):
		return out
	var tops := _standing(doc, item.get("id", ""))
	var rect_of: Callable = StageSurface.SOURCES[type_id]["rect"]
	var here: Rect2 = rect_of.call({"params": item["params"], "placement": KitDoc.floor_placement(x, z, rot_y)})
	var edge := _nearest_edge(tops, here, Vector2(x, z))
	if edge.is_empty():
		return out
	var n: Vector2 = edge["n"]
	var line: float = edge["line"]
	var params: Dictionary = out["params"]
	var t := PartRegistry.get_type(type_id)
	var reach: float
	if FACING.has(type_id):
		# Turned so local +Z, (sin, cos) of rot_y on (X, Z), points in: -n.
		out["rot_y"] = (90.0 if n.x < 0.0 else -90.0) if n.x != 0.0 else (180.0 if n.y > 0.0 else 0.0)
		if CLIMBING.has(type_id):
			params["height"] = float(edge["top"]["y"])
			out["params"] = ParamDef.sanitize(t.params, params, doc.get("free_mode", false))
		# From its +Z end to its centre: half its length along its own Z.
		var unturned: Rect2 = rect_of.call({"params": out["params"], "placement": KitDoc.floor_placement(0, 0, 0)})
		reach = unturned.size.y * 0.5
	else:
		out["rot_y"] = roundf(rot_y / 90.0) * 90.0
		var turned: Rect2 = rect_of.call({"params": params, "placement": KitDoc.floor_placement(0, 0, out["rot_y"])})
		reach = (turned.size.x if n.x != 0.0 else turned.size.y) * 0.5
	if n.x != 0.0:
		out["x"] = line + n.x * reach
	else:
		out["z"] = line + n.y * reach
	return out


## The standing tops of `doc`'s surface, but `own_id`'s.
static func _standing(doc: Dictionary, own_id: String) -> Array:
	return (doc["environment"].get("surface", []) as Array).filter(func(top: Dictionary) -> bool:
		return top["stand"] and (own_id == "" or top["id"] != own_id))


## The free edge of `tops` nearest `at` among those within REACH of `here`:
## {"top", "n": its outward normal on (X, Z), "line": its X (n along X) or
## Z}, or {}.
static func _nearest_edge(tops: Array, here: Rect2, at: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	for top: Dictionary in tops:
		var x0 := float(top["x0"])
		var z0 := float(top["z0"])
		var x1 := float(top["x1"])
		var z1 := float(top["z1"])
		if _gap(here, Rect2(x0, z0, x1 - x0, z1 - z0)) > REACH + StageSurface.EDGE:
			continue
		# Each side: its outward normal, its line (the top's own X or Z) and
		# its two ends.
		for side in [[Vector2(-1, 0), x0, Vector2(x0, z0), Vector2(x0, z1)], [Vector2(1, 0), x1, Vector2(x1, z0), Vector2(x1, z1)],
				[Vector2(0, -1), z0, Vector2(x0, z0), Vector2(x1, z0)], [Vector2(0, 1), z1, Vector2(x0, z1), Vector2(x1, z1)]]:
			var n: Vector2 = side[0]
			var a: Vector2 = side[2]
			var b: Vector2 = side[3]
			if _gap(here, Rect2(a, b - a)) > REACH + StageSurface.EDGE:
				continue
			var on := Geometry2D.get_closest_point_to_segment(at, a, b)
			var d := at.distance_to(on)
			if d >= best_d or not _ground_at(tops, on + n * BEYOND):
				continue
			best_d = d
			best = {"top": top, "n": n, "line": side[1]}
	return best


## Metres between two rectangles on (X, Z); 0 when they touch or overlap.
static func _gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x))
	var dz := maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))
	return sqrt(dx * dx + dz * dz)


## Whether no top of `tops` is at `p`.
static func _ground_at(tops: Array, p: Vector2) -> bool:
	for top: Dictionary in tops:
		if StageSurface.contains(top, p.x, p.y):
			return false
	return true
