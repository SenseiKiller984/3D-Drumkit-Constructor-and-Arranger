class_name RoomFit
## Whether each piece stays inside the walls. A piece's shapes (ModelShapes)
## may not reach past the room, and a room piece may not go into the stage or
## the riser either (kit pieces stand on those). With the walls off, nothing
## is outside.

const SLACK := 0.001
## How far a piece may reach below the floor: some stand on feet and clamps
## modelled a little under their base (the FX rack's and post's, 25 mm).
const FLOOR_SLACK := 0.03
const _NAMES := {
	"floor": "the floor", "ceiling": "the ceiling", "front": "the front wall",
	"back": "the back wall", "left": "the left wall", "right": "the right wall",
}


## "" when the piece is inside, else what it goes through: "the floor", "the
## ceiling", "the front wall" (or back, left, right), "the stage" or "the
## riser". The first crossed, in RoomGeometry.SURFACES order, is named.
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
	var obstacles: Dictionary = _obstacles(env) if RoomPieces.is_room_piece(it) else {}
	# Most pieces are well clear of everything: their bounding sphere settles it.
	var c: Vector3 = xf * (sphere["center"] as Vector3)
	var r := Vector3.ONE * float(sphere["radius"])
	var around := AABB(c - r, r * 2.0)
	var near_wall: bool = around.position.x < lo.x or around.position.y < lo.y or around.position.z < lo.z \
		or around.end.x > hi.x or around.end.y > hi.y or around.end.z > hi.z
	var near_obstacles := obstacles.keys().filter(func(n: String) -> bool: return around.intersects(obstacles[n]))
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
	for n in near_obstacles:
		var box: AABB = obstacles[n]
		var solid := ModelShapes.box(Transform3D.IDENTITY, box.get_center(), box.size * 0.5)
		if shapes.any(func(s: Dictionary) -> bool: return Overlap.shapes_overlap(s, solid)):
			return n
	return ""


## The stage's and the riser's boxes, by name, where there are any.
static func _obstacles(env: Dictionary) -> Dictionary:
	var out := {}
	if env["mode"] == "stage":
		var s: Dictionary = env["stage"]
		out["the stage"] = AABB(Vector3(-float(s["width"]) * 0.5, 0.0, -float(s["depth"]) * 0.5), Vector3(s["width"], s["height"], s["depth"]))
	var riser: Dictionary = env["riser"]
	if riser["enabled"]:
		out["the riser"] = AABB(Vector3(float(riser["x"]) - float(riser["width"]) * 0.5, KitWorld.riser_base(env), float(riser["z"]) - float(riser["depth"]) * 0.5),
			Vector3(riser["width"], riser["height"], riser["depth"]))
	return out
