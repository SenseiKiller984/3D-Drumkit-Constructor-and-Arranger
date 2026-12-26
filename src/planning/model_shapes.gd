class_name ModelShapes
## A piece's collision shapes, made from its Normal model, so every bar, leg,
## clamp and bracket that is drawn can collide. One shape per mesh, in the
## piece's own space: cylinder meshes, rings and lathes become cylinders,
## spheres and capsules become capsules, and anything else becomes the box
## around it. A shape lying inside a bigger one of the same piece is dropped.
## Kept per type and parameters.
##
## Shapes: {type:"cylinder", center, axis, radius, half_height}
##       | {type:"capsule", a, b, radius}
##       | {type:"box", center, axes: [x, y, z] (unit), half: Vector3}

const CACHE_MAX := 512

static var _cache := {}


static func of(t: PartType, params: Dictionary) -> Array[Dictionary]:
	return _entry(t, params)["shapes"]


## The sphere around all of a piece's shapes, local ({center, radius}), or
## empty when it has none.
static func bounds_of(t: PartType, params: Dictionary) -> Dictionary:
	return _entry(t, params)["bounds"]


static func _entry(t: PartType, params: Dictionary) -> Dictionary:
	var kept: Variant = _cache.get([t.id, params])
	if kept != null:
		return kept
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	# A copy of the settings in the key, so a later edit made in place can't change it.
	var key := [t.id, params.duplicate(true)]
	var root := Detail.build_normal(t, params)
	var shapes: Array[Dictionary] = []
	_walk(root, root.transform, shapes)
	root.free()
	shapes = _pruned(shapes)
	var entry := {"shapes": shapes, "bounds": _sphere_around(shapes)}
	_cache[key] = entry
	return entry


static func _sphere_around(shapes: Array[Dictionary]) -> Dictionary:
	if shapes.is_empty():
		return {}
	var box := AABB()
	for i in shapes.size():
		var b := Overlap.bounds(shapes[i])
		var r := Vector3.ONE * float(b["radius"])
		var s := AABB((b["center"] as Vector3) - r, r * 2.0)
		box = s if i == 0 else box.merge(s)
	var c := box.get_center()
	var radius := 0.0
	for s in shapes:
		var b := Overlap.bounds(s)
		radius = maxf(radius, c.distance_to(b["center"]) + float(b["radius"]))
	return {"center": c, "radius": radius}


static func clear_cache() -> void:
	_cache.clear()


static func _walk(n: Node, xf: Transform3D, out: Array[Dictionary]) -> void:
	if n is Node3D and not (n as Node3D).visible:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var s := _shape_of((n as MeshInstance3D).mesh, xf)
		if not s.is_empty():
			out.append(s)
	for c in n.get_children():
		if c is Node3D:
			_walk(c, xf * (c as Node3D).transform, out)


static func _shape_of(mesh: Mesh, xf: Transform3D) -> Dictionary:
	var b := xf.basis
	var sx := b.x.length()
	var sy := b.y.length()
	var sz := b.z.length()
	if sx < 1e-9 or sy < 1e-9 or sz < 1e-9:
		return {}
	var up := b.y / sy
	var across := maxf(sx, sz)
	if mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		return cylinder(xf.origin, up, maxf(cm.top_radius, cm.bottom_radius) * across, cm.height * 0.5 * sy)
	if mesh is TorusMesh:
		var tm := mesh as TorusMesh
		return cylinder(xf.origin, up, tm.outer_radius * across, (tm.outer_radius - tm.inner_radius) * 0.5 * sy)
	if mesh is SphereMesh:
		var sm := mesh as SphereMesh
		var r := maxf(sm.radius * across, sm.height * 0.5 * sy)
		return {"type": "capsule", "a": xf.origin, "b": xf.origin, "radius": r}
	if mesh is CapsuleMesh:
		var cap := mesh as CapsuleMesh
		var cr := cap.radius * across
		var half := maxf(cap.height * 0.5 * sy - cr, 0.0)
		return {"type": "capsule", "a": xf.origin - up * half, "b": xf.origin + up * half, "radius": cr}
	if mesh is BoxMesh:
		return box(xf, Vector3.ZERO, (mesh as BoxMesh).size * 0.5)
	var aabb := mesh.get_aabb()
	if mesh.has_meta("lathe_radius"):
		var mid := aabb.position.y + aabb.size.y * 0.5
		return cylinder(xf * Vector3(0, mid, 0), up, float(mesh.get_meta("lathe_radius")) * across, aabb.size.y * 0.5 * sy)
	return box(xf, aabb.get_center(), aabb.size * 0.5)


static func cylinder(center: Vector3, axis: Vector3, radius: float, half_height: float) -> Dictionary:
	return {"type": "cylinder", "center": center, "axis": axis, "radius": radius, "half_height": half_height}


## The box `half` around `local_center`, placed by `xf`.
static func box(xf: Transform3D, local_center: Vector3, half: Vector3) -> Dictionary:
	var b := xf.basis
	return {
		"type": "box", "center": xf * local_center,
		"axes": [b.x.normalized(), b.y.normalized(), b.z.normalized()],
		"half": Vector3(half.x * b.x.length(), half.y * b.y.length(), half.z * b.z.length()),
	}


## Drops shapes that lie inside a bigger shape of the same piece.
static func _pruned(shapes: Array[Dictionary]) -> Array[Dictionary]:
	var spheres: Array = shapes.map(func(s: Dictionary) -> Dictionary: return Overlap.bounds(s))
	var order := range(shapes.size())
	order.sort_custom(func(i: int, j: int) -> bool: return float(spheres[i]["radius"]) > float(spheres[j]["radius"]))
	var kept: Array[int] = []
	for i in order:
		var inside := false
		for k in kept:
			if (spheres[i]["center"] as Vector3).distance_to(spheres[k]["center"]) > float(spheres[k]["radius"]):
				continue
			if _contains_all(shapes[k], extremes(shapes[i])):
				inside = true
				break
		if not inside:
			kept.append(i)
	kept.sort()
	var out: Array[Dictionary] = []
	for i in kept:
		out.append(shapes[i])
	return out


static func _contains_all(s: Dictionary, pts: PackedVector3Array) -> bool:
	for p in pts:
		if not Overlap.contains(s, p):
			return false
	return true


## Points on the outside of a shape: if a convex shape holds them all, it
## holds the shape (rounded sides to within a few percent of their radius).
static func extremes(s: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	match s["type"]:
		"box":
			var c: Vector3 = s["center"]
			var h: Vector3 = s["half"]
			for i in 8:
				out.append(c + (s["axes"][0] as Vector3) * h.x * (1 if i & 1 else -1)
					+ (s["axes"][1] as Vector3) * h.y * (1 if i & 2 else -1)
					+ (s["axes"][2] as Vector3) * h.z * (1 if i & 4 else -1))
		"cylinder":
			var ax: Vector3 = s["axis"]
			var f := Overlap.perpendicular(ax)
			var r: float = s["radius"]
			for end in [-1.0, 1.0]:
				var c: Vector3 = (s["center"] as Vector3) + ax * float(s["half_height"]) * end
				for k in 16:
					var ang := TAU * k / 16.0
					out.append(c + (f[0] * cos(ang) + f[1] * sin(ang)) * r)
		"capsule":
			var a: Vector3 = s["a"]
			var b: Vector3 = s["b"]
			var ax := (b - a).normalized() if a.distance_to(b) > 1e-9 else Vector3.UP
			var f := Overlap.perpendicular(ax)
			var r: float = s["radius"]
			out.append(a - ax * r)
			out.append(b + ax * r)
			for c in [a, b]:
				for k in 8:
					var ang := TAU * k / 8.0
					out.append((c as Vector3) + (f[0] * cos(ang) + f[1] * sin(ang)) * r)
	return out
