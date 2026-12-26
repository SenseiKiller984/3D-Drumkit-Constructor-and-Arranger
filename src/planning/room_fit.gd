class_name RoomFit
## Whether each piece stays inside the walls. A piece's shapes (ModelShapes)
## may not reach past the room, and a room piece may not go into a top pieces
## stand on (environment.surface: a deck of the stage or the riser, a PA
## wing, the dock, the Floor's riser) either. Kit pieces stand on those tops:
## one goes into a top only where its middle is inside it, below its top.
## With the walls off, nothing is outside.

const SLACK := 0.001
## How far a piece may reach below the floor: some stand on feet and clamps
## modelled a little under their base (the FX rack's and post's, 25 mm).
const FLOOR_SLACK := 0.03
const _NAMES := {
	"floor": "the floor", "ceiling": "the ceiling", "front": "the front wall",
	"back": "the back wall", "left": "the left wall", "right": "the right wall",
}
## The surface the obstacles were worked out for, its size then, and them.
static var _obstacles_for: Array = []
static var _obstacles_size := -1
static var _obstacle_boxes: Array = []


## "" when the piece is inside, else what it goes through: "the floor", "the
## ceiling", "the front wall" (or back, left, right), or a top by its name
## ("the stage", "the riser", "the PA wing", "the loading dock"). The first
## wall crossed, in RoomGeometry.SURFACES order, is named, else the first top.
static func blocked_by(doc: Dictionary, world: Dictionary, id: String) -> String:
	if not RoomGeometry.enabled(doc["environment"]):
		return ""
	var it := KitDoc.find_item(doc, id)
	if it.is_empty():
		return ""
	return _blocked(doc["environment"], it, world)


static func outside_ids(doc: Dictionary, world: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if not RoomGeometry.enabled(doc["environment"]):
		return out
	for it in doc["items"]:
		if _blocked(doc["environment"], it, world) != "":
			out.append(it["id"])
	return out


static func warnings(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids := outside_ids(doc, world)
	if not ids.is_empty():
		out.append({"kind": "room", "ids": ids, "message": "The kit doesn't fit in the room."})
	return out


static func _blocked(env: Dictionary, it: Dictionary, world: Dictionary) -> String:
	var t := PartRegistry.get_type(it["type"])
	var xforms: Dictionary = world["xforms"]
	if t == null or not xforms.has(it["id"]):
		return ""
	var sphere := ModelShapes.bounds_of(t, it["params"])
	if sphere.is_empty():
		return ""
	var xf: Transform3D = xforms[it["id"]]
	var room := RoomGeometry.bounds(env)
	var lo := room.position - Vector3(SLACK, FLOOR_SLACK, SLACK)
	var hi := room.end + Vector3.ONE * SLACK
	# Most pieces are well clear of everything: their bounding sphere settles it.
	var c: Vector3 = xf * (sphere["center"] as Vector3)
	var r := Vector3.ONE * float(sphere["radius"])
	var around := AABB(c - r, r * 2.0)
	var near_wall: bool = around.position.x < lo.x or around.position.y < lo.y or around.position.z < lo.z \
		or around.end.x > hi.x or around.end.y > hi.y or around.end.z > hi.z
	var near_obstacles := []  # [name, box]
	if RoomPieces.is_room_piece(it):
		near_obstacles = _obstacles(env).filter(func(o: Array) -> bool: return around.intersects(o[1]))
	elif not Setting.is_stage_type(it["type"]):
		near_obstacles = _around(env, c)
	if not near_wall and near_obstacles.is_empty():
		return ""
	var shapes: Array = ModelShapes.of(t, it["params"]).map(func(s: Dictionary) -> Dictionary: return Overlap.to_world(s, xf))
	if near_wall:
		var low := Vector3(INF, INF, INF)
		var high := -low
		for s in shapes:
			for p in ModelShapes.extremes(s):
				low = low.min(p)
				high = high.max(p)
		var crossed := {
			"floor": low.y < lo.y, "ceiling": high.y > hi.y,
			"front": low.z < lo.z, "back": high.z > hi.z,
			"left": low.x < lo.x, "right": high.x > hi.x,
		}
		for surface in RoomGeometry.SURFACES:
			if crossed[surface]:
				return _NAMES[surface]
	# A box test, not the extreme points: a panel can straddle a small riser
	# with every one of its corners clear of it.
	for o: Array in near_obstacles:
		var box: AABB = o[1]
		var solid := ModelShapes.box(Transform3D.IDENTITY, box.get_center(), box.size * 0.5)
		if shapes.any(func(s: Dictionary) -> bool: return Overlap.shapes_overlap(s, solid)):
			return o[0]
	return ""


## Each top pieces stand on as [its name, its box from what it stands on up
## to its top], in surface order; worked out once for each surface (a
## surface is never changed in place: StageRules.sync writes a new one).
static func _obstacles(env: Dictionary) -> Array:
	var surface: Array = env["surface"]
	if is_same(surface, _obstacles_for) and _obstacles_size == surface.size():
		return _obstacle_boxes
	var out := []
	for t: Dictionary in surface:
		if not t["stand"]:
			continue
		var y := float(t["y"])
		var base := minf(float(t["base"]), y)
		out.append([t["name"], AABB(Vector3(t["x0"], base, t["z0"]), Vector3(float(t["x1"]) - float(t["x0"]), y - base, float(t["z1"]) - float(t["z0"])))])
	_obstacles_for = surface
	_obstacles_size = surface.size()
	_obstacle_boxes = out
	return out


## The tops (as _obstacles) a kit piece whose middle is at `c` is inside:
## those whose box holds it more than SLACK below their top. None where it
## is above the highest top there, as a piece standing on a top is.
static func _around(env: Dictionary, c: Vector3) -> Array:
	var top := StageSurface.top_at(env, c.x, c.z)
	if top.is_empty() or c.y >= float(top["y"]) - SLACK:
		return []
	return _obstacles(env).filter(func(o: Array) -> bool:
		var box: AABB = o[1]
		return box.grow(StageSurface.EDGE).has_point(c) and c.y < box.end.y - SLACK)
