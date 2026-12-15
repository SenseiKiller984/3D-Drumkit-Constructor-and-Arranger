class_name MeshKit
## Small procedural mesh helpers. All sizes in metres.


## Surface of revolution around +Y. `profile` points are (radius, y), ordered so
## the surface's outside is on the left of travel (e.g. a top surface runs from
## the axis outward). uv_mode "radial": v = r / r_max; "length": v = distance along profile;
## "metres": v = r / 0.1 (one texture repeat per 10 cm, the same on every size)
## and u in whole repeats of about 10 cm around the widest circle;
## "axial": v = y / 0.01 (one repeat per centimetre along the axis, for threads).
## In High detail the mesh is smoother (Detail.segments) and carries tangents.
static func lathe(profile: PackedVector2Array, segments: int = 48, uv_mode: String = "radial") -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var tans := PackedFloat32Array()
	var with_tangents := Detail.high()
	var n := profile.size()
	if n < 2:
		return ArrayMesh.new()
	var r_max := 0.0
	var total := 0.0
	for i in n:
		r_max = maxf(r_max, profile[i].x)
		if i > 0:
			total += profile[i - 1].distance_to(profile[i])
	r_max = maxf(r_max, 1e-6)
	total = maxf(total, 1e-6)
	segments = Detail.segments(segments, r_max)
	var seg_n: Array[Vector2] = []
	for i in n - 1:
		var d := profile[i + 1] - profile[i]
		seg_n.append(Vector2(-d.y, d.x).normalized() if d.length() > 1e-9 else Vector2.UP)
	var cs := PackedFloat32Array()
	var sns := PackedFloat32Array()
	for s in segments + 1:
		var ang := TAU * float(s) / float(segments)
		cs.append(cos(ang))
		sns.append(sin(ang))
	var u_repeats := maxf(1.0, roundf(TAU * r_max / 0.1)) if uv_mode == "metres" else 1.0
	var smooth := cos(deg_to_rad(40.0))
	var walked := 0.0
	for i in n - 1:
		var a := profile[i]
		var b := profile[i + 1]
		var na := seg_n[i]
		var nb := seg_n[i]
		if i > 0 and seg_n[i - 1].dot(seg_n[i]) > smooth:
			na = (seg_n[i - 1] + seg_n[i]).normalized()
		if i < n - 2 and seg_n[i + 1].dot(seg_n[i]) > smooth:
			nb = (seg_n[i + 1] + seg_n[i]).normalized()
		var va := _lathe_v(uv_mode, a, r_max, walked, total)
		walked += a.distance_to(b)
		var vb := _lathe_v(uv_mode, b, r_max, walked, total)
		# Tangents run around the axis (+u), already at right angles to the
		# normal; the sign makes the binormal follow +v (n × t · dp reduces to
		# n.y·dx − n.x·dy, the same at every angle).
		var dx := b.x - a.x
		var dy := b.y - a.y
		var wa := 1.0 if (vb - va) * (na.y * dx - na.x * dy) >= 0.0 else -1.0
		var wb := 1.0 if (vb - va) * (nb.y * dx - nb.x * dy) >= 0.0 else -1.0
		var base := verts.size()
		for s in segments + 1:
			var c := cs[s]
			var sn := sns[s]
			var u := float(s) / float(segments) * u_repeats
			verts.append(Vector3(a.x * c, a.y, a.x * sn))
			norms.append(Vector3(na.x * c, na.y, na.x * sn))
			uvs.append(Vector2(u, va))
			verts.append(Vector3(b.x * c, b.y, b.x * sn))
			norms.append(Vector3(nb.x * c, nb.y, nb.x * sn))
			uvs.append(Vector2(u, vb))
			if with_tangents:
				tans.append_array([-sn, 0.0, c, wa, -sn, 0.0, c, wb])
		for s in segments:
			var i0 := base + s * 2
			idx.append_array([i0, i0 + 1, i0 + 2, i0 + 1, i0 + 3, i0 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	if with_tangents:
		arrays[Mesh.ARRAY_TANGENT] = tans
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _lathe_v(uv_mode: String, p: Vector2, r_max: float, walked: float, total: float) -> float:
	match uv_mode:
		"radial":
			return p.x / r_max
		"metres":
			return p.x / 0.1
		"axial":
			return p.y / 0.01
	return walked / total


static func lathe_instance(profile: PackedVector2Array, mat: Material, segments: int = 48, uv_mode: String = "radial") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = lathe(profile, segments, uv_mode)
	mi.material_override = mat
	return mi


## Closed lathe outline of a rectangle with rounded corners in the (radius, y)
## plane: radii i..o, heights b..t, corner radius k (30° steps, so the lathe
## shades the corners smooth). Clockwise, so its outside faces out.
static func rounded_outline(i: float, o: float, b: float, t: float, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners := [[Vector2(o - k, t - k), 0.0], [Vector2(o - k, b + k), 90.0], [Vector2(i + k, b + k), 180.0], [Vector2(i + k, t - k), 270.0]]
	for c in corners:
		for step in 4:
			var a := deg_to_rad(c[1] + step * 30.0)
			out.append(c[0] + Vector2(sin(a), cos(a)) * k)
	out.append(out[0])
	return out


## A flat oval disc along +Y, centred: half-widths ax (x) and az (z), with
## true normals and tangents (a scaled cylinder's would skew once merged).
static func oval_disc(ax: float, az: float, thick: float, mat: Material, segments: int = 32) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var ht := thick * 0.5
	for cap in [1.0, -1.0]:
		var base := verts.size()
		verts.append(Vector3(0, cap * ht, 0))
		uvs.append(Vector2(0.5, 0.5))
		for s in segments + 1:
			var a := TAU * float(s) / float(segments)
			verts.append(Vector3(ax * cos(a), cap * ht, az * sin(a)))
			uvs.append(Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
		for i in segments + 2:
			norms.append(Vector3(0, cap, 0))
			tans.append_array([1.0, 0.0, 0.0, 1.0])
		for s in segments:
			if cap > 0.0:
				idx.append_array([base + 1 + s, base + 2 + s, base])
			else:
				idx.append_array([base + 2 + s, base + 1 + s, base])
	var base := verts.size()
	for s in segments + 1:
		var a := TAU * float(s) / float(segments)
		var n := Vector3(cos(a) / ax, 0, sin(a) / az).normalized()
		var t := Vector3(-ax * sin(a), 0, az * cos(a)).normalized()
		for y in [ht, -ht]:
			verts.append(Vector3(ax * cos(a), y, az * sin(a)))
			norms.append(n)
			tans.append_array([t.x, t.y, t.z, 1.0])
			uvs.append(Vector2(float(s) / float(segments), 0.0 if y > 0.0 else 1.0))
	for s in segments:
		var i0 := base + s * 2
		idx.append_array([i0, i0 + 1, i0 + 2, i0 + 1, i0 + 3, i0 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi


## A solid rod along +Y, centred, with "axial" UVs (v = 1 per cm along it),
## for threaded parts. Share one mesh between rods of the same size.
static func rod_mesh(length: float, radius: float, segments: int = 8) -> ArrayMesh:
	var hl := length * 0.5
	return lathe(PackedVector2Array([Vector2(0, hl), Vector2(radius, hl), Vector2(radius, -hl), Vector2(0, -hl)]), segments, "axial")


## `mesh`, built along +Y and centred, placed to run from a to b.
static func along(mesh: Mesh, a: Vector3, b: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	var dir := (b - a).normalized() if a.distance_to(b) > 1e-6 else Vector3.UP
	mi.transform = Transform3D(Socket.frame(Vector3.ZERO, dir).basis, (a + b) * 0.5)
	return mi


## A solid rod from a to b.
static func tube(a: Vector3, b: Vector3, radius: float, mat: Material, segments: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var length := a.distance_to(b)
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = maxf(length, 1e-4)
	cm.radial_segments = Detail.segments(segments, radius, false)
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	var dir := (b - a).normalized() if length > 1e-6 else Vector3.UP
	mi.transform = Transform3D(Socket.frame(Vector3.ZERO, dir).basis, (a + b) * 0.5)
	return mi


static func cylinder(radius: float, height: float, mat: Material, segments: int = 32) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = Detail.segments(segments, radius)
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	return mi


## A torus lying in the XZ plane.
static func ring(radius: float, tube_radius: float, mat: Material, segments: int = 48) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - tube_radius
	tm.outer_radius = radius + tube_radius
	tm.rings = Detail.segments(segments, radius)
	tm.ring_segments = Detail.segments(8, tube_radius, false)
	mi.mesh = tm
	mi.material_override = mat
	return mi


static func box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	return mi


static func sphere(radius: float, mat: Material, segments: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	var seg := Detail.segments(segments, radius)
	sm.radial_segments = seg
	sm.rings = maxi(4, seg / 2)
	mi.mesh = sm
	mi.material_override = mat
	return mi


static func capsule(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = maxf(height, radius * 2.0)
	cm.radial_segments = Detail.segments(12, radius, false)
	cm.rings = 8 if Detail.high() else 4
	mi.mesh = cm
	mi.material_override = mat
	return mi


## Adds `child` to `parent` at `xf` and returns the child.
static func put(parent: Node3D, child: Node3D, xf: Transform3D = Transform3D.IDENTITY) -> Node3D:
	child.transform = xf * child.transform
	parent.add_child(child)
	return child


static func at(pos: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, pos)


## Union of the mesh bounds under `root`, in `root`'s own space (headless-safe).
static func aabb_of(root: Node3D) -> AABB:
	var acc := {"box": AABB(), "has": false}
	for c in root.get_children():
		if c is Node3D:
			_walk(c, (c as Node3D).transform, acc)
	_add_mesh(root, Transform3D.IDENTITY, acc)
	return acc["box"]


## Like aabb_of, but includes the node's own transform.
static func aabb_of_node(n: Node3D) -> AABB:
	var acc := {"box": AABB(), "has": false}
	_walk(n, n.transform, acc)
	return acc["box"]


static func _walk(n: Node3D, xf: Transform3D, acc: Dictionary) -> void:
	_add_mesh(n, xf, acc)
	for c in n.get_children():
		if c is Node3D:
			_walk(c, xf * (c as Node3D).transform, acc)


static func _add_mesh(n: Node, xf: Transform3D, acc: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible:
		var b: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
		if acc["has"]:
			acc["box"] = (acc["box"] as AABB).merge(b)
		else:
			acc["box"] = b
			acc["has"] = true
