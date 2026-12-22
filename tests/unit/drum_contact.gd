class_name DrumContact
extends RefCounted
## Test helpers for a drum resting on its stand: every vertex under a node,
## in the model's space, and how many of them lie inside a box.


## Every vertex under the first node called `node_name`, in `root`'s space.
static func points(root: Node3D, node_name: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := root.find_child(node_name, true, false) as Node3D
	if n == null:
		return out
	var xf := Transform3D.IDENTITY
	var up := n
	while up != null and up != root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	_collect(n, xf, out)
	return out


static func _collect(n: Node, xf: Transform3D, out: PackedVector3Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				out.append(xf * v)
	for c in n.get_children():
		if c is Node3D:
			_collect(c, xf * (c as Node3D).transform, out)


## The bounds of `pts`.
static func bounds(pts: PackedVector3Array) -> AABB:
	if pts.is_empty():
		return AABB(Vector3(INF, INF, INF), Vector3.ZERO)
	var box := AABB(pts[0], Vector3.ZERO)
	for v in pts:
		box = box.expand(v)
	return box


## How many of `pts` lie inside `box` shrunk by `tol` on every side.
static func inside(pts: PackedVector3Array, box: AABB, tol := 0.001) -> int:
	var inner := box.grow(-tol)
	var n := 0
	for v in pts:
		if inner.has_point(v):
			n += 1
	return n


## The lowest of `pts` over the top face of `box` (within its x and z), or INF.
static func lowest_over(pts: PackedVector3Array, box: AABB) -> float:
	var low := INF
	for v in pts:
		if v.x >= box.position.x and v.x <= box.end.x and v.z >= box.position.z and v.z <= box.end.z:
			low = minf(low, v.y)
	return low


## How many of `pts` lie closer than `dist` to `box` (0 inside it): for the
## centre line of a rope or rod of radius `dist`.
static func near(pts: PackedVector3Array, box: AABB, dist: float) -> int:
	var n := 0
	for v in pts:
		var out := Vector3(maxf(maxf(box.position.x - v.x, v.x - box.end.x), 0.0),
			maxf(maxf(box.position.y - v.y, v.y - box.end.y), 0.0),
			maxf(maxf(box.position.z - v.z, v.z - box.end.z), 0.0))
		if out.length() < dist:
			n += 1
	return n
