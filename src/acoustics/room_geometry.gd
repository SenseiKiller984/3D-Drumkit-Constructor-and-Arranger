class_name RoomGeometry
## The room as a box: its size, where it stands, and its surfaces and corners.
## Reads `doc["environment"]`. The drummer faces -Z: the back wall is at +Z,
## the front wall at -Z, and left is -X.

const SURFACES := ["floor", "ceiling", "front", "back", "left", "right"]
const WALLS := ["front", "back", "left", "right"]
const CORNERS := ["back_left", "back_right", "front_left", "front_right"]
## (x, z) on the floor that a practice room is measured from.
const DRUMMER_SPOT := Vector2(0.0, 0.35)


## Whether the room's walls stand: turned on, and never outdoors.
static func enabled(env: Dictionary) -> bool:
	return Setting.walls(env)


## (width, height, length) in metres.
static func size(env: Dictionary) -> Vector3:
	var room: Dictionary = env["room"]
	return Vector3(room["width"], room["height"], room["length"])


## A practice room is placed from the drummer's spot. A hall stands round the
## stage: its back wall at the back of the stage's whole outline (every top:
## the decks, the riser, the PA wings, the dock, the stairs, the ramp and
## the truss; StageSurface.outline), centred side to side on x 0.
static func bounds(env: Dictionary) -> AABB:
	var room: Dictionary = env["room"]
	var s := size(env)
	var x0 := -s.x / 2.0
	var z1: float
	if env["mode"] == "stage":
		z1 = StageSurface.outline(env).end.z
	else:
		x0 = DRUMMER_SPOT.x - float(room["from_left"])
		z1 = DRUMMER_SPOT.y + float(room["from_back"])
	return AABB(Vector3(x0, 0.0, z1 - s.z), s)


## Origin at the surface's (u 0, v 0) corner, X along u, Y along v, Z into the
## room. On a wall u runs from the left edge as seen facing it from inside and
## v from the floor; on the ceiling from the left and front walls.
static func surface_frame(env: Dictionary, surface: String) -> Transform3D:
	var b := bounds(env)
	var lo := b.position
	var hi := b.end
	match surface:
		"back":
			return _frame(Vector3(hi.x, 0, hi.z), Vector3.LEFT, Vector3.UP, Vector3.FORWARD)
		"front":
			return _frame(Vector3(lo.x, 0, lo.z), Vector3.RIGHT, Vector3.UP, Vector3.BACK)
		"left":
			return _frame(Vector3(lo.x, 0, hi.z), Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
		"right":
			return _frame(Vector3(hi.x, 0, lo.z), Vector3.BACK, Vector3.UP, Vector3.LEFT)
		"ceiling":
			return _frame(Vector3(lo.x, hi.y, lo.z), Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
		"floor":
			return _frame(Vector3(lo.x, 0, hi.z), Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	push_error("Unknown room surface '%s'" % surface)
	return Transform3D.IDENTITY


## The surface's extent along u and v.
static func surface_size(env: Dictionary, surface: String) -> Vector2:
	var s := size(env)
	match surface:
		"front", "back":
			return Vector2(s.x, s.y)
		"left", "right":
			return Vector2(s.z, s.y)
	return Vector2(s.x, s.z)


static func surface_point(env: Dictionary, surface: String, u: float, v: float) -> Vector3:
	return surface_frame(env, surface) * Vector3(u, v, 0.0)


## (u, v) of the point of the surface's plane nearest `p`.
static func surface_uv(env: Dictionary, surface: String, p: Vector3) -> Vector2:
	var local := surface_frame(env, surface).affine_inverse() * p
	return Vector2(local.x, local.y)


## How far `p` is beyond the surface's plane (> 0 outside the room).
static func outside_distance(env: Dictionary, surface: String, p: Vector3) -> float:
	var f := surface_frame(env, surface)
	return (f.origin - p).dot(f.basis.z)


## Origin at the floor corner, Y up, X and Z along the two walls into the room.
static func corner_frame(env: Dictionary, corner: String) -> Transform3D:
	var b := bounds(env)
	var lo := b.position
	var hi := b.end
	match corner:
		"back_left":
			return _frame(Vector3(lo.x, 0, hi.z), Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
		"back_right":
			return _frame(Vector3(hi.x, 0, hi.z), Vector3.LEFT, Vector3.UP, Vector3.FORWARD)
		"front_left":
			return _frame(Vector3(lo.x, 0, lo.z), Vector3.RIGHT, Vector3.UP, Vector3.BACK)
		"front_right":
			return _frame(Vector3(hi.x, 0, lo.z), Vector3.BACK, Vector3.UP, Vector3.LEFT)
	push_error("Unknown room corner '%s'" % corner)
	return Transform3D.IDENTITY


## The two walls that meet at `corner` ("back_left": back and left).
static func corner_walls(corner: String) -> PackedStringArray:
	return corner.split("_")


## The corner nearest `p` across the floor.
static func nearest_corner(env: Dictionary, p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for corner in CORNERS:
		var o := corner_frame(env, corner).origin
		var d := Vector2(p.x - o.x, p.z - o.z).length_squared()
		if d < best_d:
			best = corner
			best_d = d
	return best


## {"surface", "u", "v", "point"} of the nearest surface the ray meets from
## inside, or {}. Surfaces `from` is outside of are looked through, and so are
## those not in `allowed` when it is given.
static func ray_hit(env: Dictionary, from: Vector3, dir: Vector3, allowed: PackedStringArray = PackedStringArray()) -> Dictionary:
	var best := {}
	var best_t := INF
	for surface in SURFACES:
		if not allowed.is_empty() and not allowed.has(surface):
			continue
		var f := surface_frame(env, surface)
		var inside := (from - f.origin).dot(f.basis.z)
		var closing := -dir.dot(f.basis.z)
		if inside < 0.0 or closing <= 1e-9:
			continue
		var t := inside / closing
		if t >= best_t:
			continue
		var point := from + dir * t
		var uv := surface_uv(env, surface, point)
		var extent := surface_size(env, surface)
		if uv.x < -1e-4 or uv.y < -1e-4 or uv.x > extent.x + 1e-4 or uv.y > extent.y + 1e-4:
			continue
		best = {"surface": surface, "u": uv.x, "v": uv.y, "point": point}
		best_t = t
	return best


static func _frame(origin: Vector3, x: Vector3, y: Vector3, z: Vector3) -> Transform3D:
	return Transform3D(Basis(x, y, z), origin)
