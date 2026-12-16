extends TestCase
## High detail building blocks: the segment rule, tangents, metre UVs and
## per-material merging.


func test_segments_rule() -> void:
	assert_eq(Detail.segments(6, 0.003, false), 6, "Normal keeps every count")
	Detail.set_level("high")
	# High: 1.5× the count, more where a 0.1 mm sagitta needs it, at most 3×.
	assert_eq(Detail.segments(6, 0.003, false), 13, "a 3 mm rod needs 13 sides for 0.1 mm")
	assert_eq(Detail.segments(56, 0.28), 118, "a 28 cm hoop needs 118")
	assert_eq(Detail.segments(48, 0.02), 72, "a small knob gets 1.5×")
	assert_eq(Detail.segments(16, 0.5), 48, "never more than 3×")
	assert_eq(Detail.segments(24, 0.0), 36, "a zero radius still gets 1.5×")
	assert_eq(Detail.segments(4, 0.05), 4, "deliberate polygons stay")
	assert_eq(Detail.segments(6, 0.009), 6, "hex nut stays")


func test_high_lathe_has_tangents() -> void:
	var prof := PackedVector2Array([Vector2(0, 0.01), Vector2(0.1, 0.0)])
	Detail.set_level("high")
	var m := MeshKit.lathe(prof)
	assert_true(m.surface_get_format(0) & Mesh.ARRAY_FORMAT_TANGENT, "High lathe has tangents")
	var a := m.surface_get_arrays(0)
	var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	assert_eq(t.size(), n.size() * 4)
	assert_near(Vector3(t[0], t[1], t[2]).dot(n[0]), 0.0, 1e-4, "tangent is perpendicular to the normal")
	# The first vertex sits at angle 0, where "around the axis" is +Z.
	assert_vec_near(Vector3(t[0], t[1], t[2]), Vector3(0, 0, 1), 1e-3, "tangent runs around the axis")


## Where the profile turns smoothly, neighbouring bands share one ring of
## vertices (same point, normal and v), so a fine profile costs half the
## vertices; sharp corners keep a ring per side. Same triangles either way.
func test_high_lathe_shares_rings_on_smooth_profiles() -> void:
	var arc := PackedVector2Array()
	for i in 20:
		var a := PI * 0.5 * i / 19.0
		arc.append(Vector2(0.1 * sin(a), 0.1 * cos(a)))
	Detail.set_level("high")
	var segs := Detail.segments(16, 0.1)
	var a := MeshKit.lathe(arc, 16).surface_get_arrays(0)
	assert_eq((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 20 * (segs + 1), "one ring per profile point")
	assert_eq((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), 19 * segs * 6, "same triangles")
	# A box corner (90°) is sharp: its two sides keep their own rings.
	var box := PackedVector2Array([Vector2(0, 0.05), Vector2(0.05, 0.05), Vector2(0.05, 0.0), Vector2(0, 0.0)])
	var b := MeshKit.lathe(box, 16).surface_get_arrays(0)
	assert_eq((b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 6 * (Detail.segments(16, 0.05) + 1), "sharp corners split")


func test_metres_uv_mode() -> void:
	var m := MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.2, -0.01)]), 12, "metres")
	var uv: PackedVector2Array = m.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var vmax := 0.0
	for u in uv:
		vmax = maxf(vmax, u.y)
	assert_near(vmax, 2.0, 1e-4)
	uv = MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.1, -0.01)]), 12, "metres").surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	vmax = 0.0
	for u in uv:
		vmax = maxf(vmax, u.y)
	assert_near(vmax, 1.0, 1e-4, "one repeat per 10 cm")


## Threads keep the same pitch on every rod: v runs one repeat per centimetre
## along the axis, whatever the rod's length.
func test_rod_mesh_uv_runs_along_in_centimetres() -> void:
	for length in [0.02, 0.05]:
		var uv: PackedVector2Array = MeshKit.rod_mesh(length, 0.002).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var lo := INF
		var hi := -INF
		for u in uv:
			lo = minf(lo, u.y)
			hi = maxf(hi, u.y)
		assert_near(hi - lo, length / 0.01, 1e-4, "%.2f m rod" % length)


## Every triangle of `m` faces the way its vertex normals point (Godot's front
## faces wind clockwise, so (b - a) × (c - a) points against the normal), and
## every normal points away from `inside` (a function giving the nearest
## point inside the shape) and carries a tangent at right angles to it.
func _faces_out(m: ArrayMesh, inside: Callable) -> int:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var wrong := 0
	for i in range(0, idx.size(), 3):
		var g := (v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]])
		if g.length() > 1e-14 and g.dot(n[idx[i]] + n[idx[i + 1]] + n[idx[i + 2]]) > 0.0:
			wrong += 1
	for i in v.size():
		var c: Vector3 = inside.call(v[i])
		if n[i].dot(v[i] - c) <= 0.0 or absf(Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2]).dot(n[i])) > 0.01:
			wrong += 1
	return wrong


func test_surface_grid_sweep_and_coil_face_outward() -> void:
	Detail.set_level("high")
	# A dome: radius 0.1 over the XZ plane, from its top point outward.
	var dome := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var e := v * PI * 0.5
		return Vector3(0.1 * sin(e) * cos(a), 0.1 * cos(e), 0.1 * sin(e) * sin(a))
	# u runs round, v down from the top: dP/du × dP/dv points out.
	var m := MeshKit.surface_grid(dome, 16, 8)
	assert_eq(_faces_out(m, func(_p: Vector3) -> Vector3: return Vector3.ZERO), 0, "dome")
	# A ring of wire round the Y axis, radius 0.2.
	var loop := func(u: float) -> Vector3:
		return Vector3(0.2 * cos(TAU * u), 0, 0.2 * sin(TAU * u))
	var ring := MeshKit.sweep(loop, 0.01, 32, 8, true)
	assert_eq(_faces_out(ring, func(p: Vector3) -> Vector3: return Vector3(p.x, 0, p.z).normalized() * 0.2), 0, "swept ring")
	var spring := MeshKit.coil(0.02, 0.002, 0.1, 5.0)
	var tris: int = (spring.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	assert_true(tris > 5 * 12 * 6 * 2 - 1, "five turns of coil: %d triangles" % tris)
	var axis := func(p: Vector3) -> Vector3:
		# Nearest point on the wire's centre line, near enough for a tight coil.
		return Vector3(p.x, 0, p.z).normalized() * 0.02 + Vector3(0, p.y, 0)
	assert_true(_faces_out(spring, axis) < tris / 20, "coil faces outward")


func test_rounded_box_and_path_tube_face_outward() -> void:
	Detail.set_level("high")
	var size := Vector3(0.2, 0.1, 0.3)
	var box := MeshKit.rounded_box(size, 0.01)
	assert_vec_near(box.get_aabb().size, size, 1e-5)
	assert_vec_near(box.get_aabb().position, -size * 0.5, 1e-5)
	# Every vertex's normal points away from the inner box it is rounded off.
	var inner := size * 0.5 - Vector3.ONE * 0.01
	assert_eq(_faces_out(box, func(p: Vector3) -> Vector3: return p.clamp(-inner, inner) - (p - p.clamp(-inner, inner)).normalized() * 1e-6), 0, "rounded box")
	# A bent rod through four points, including a straight-up run.
	var pts := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.2, 0, 0), Vector3(0.2, 0.3, 0), Vector3(0.2, 0.3, 0.2)])
	var path := MeshKit.spline(pts, 8)
	assert_eq(path.size(), 3 * 8 + 1)
	assert_vec_near(path[0], pts[0], 1e-6)
	assert_vec_near(path[8], pts[1], 1e-6)
	assert_vec_near(path[path.size() - 1], pts[3], 1e-6)
	var rod := MeshKit.tube_path(path, 0.005, 8)
	var near := func(p: Vector3) -> Vector3:
		var best := path[0]
		for i in range(1, path.size()):
			var q := Geometry3D.get_closest_point_to_segment(p, path[i - 1], path[i])
			if q.distance_to(p) < best.distance_to(p):
				best = q
		return best
	assert_eq(_faces_out(rod, near), 0, "path tube")
	# No twist: each ring keeps its vertices about one wire radius from the path.
	for v in rod.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		assert_true(absf((near.call(v) as Vector3).distance_to(v) - 0.005) < 0.0008, "ring radius at %s" % v)


func test_arc_block_faces_outward() -> void:
	Detail.set_level("high")
	var m := MeshKit.arc_block(0.1, 0.11, -0.01, 0.01, 0.2, 1.0, 6)
	# Normals point away from the block's middle line (radius 0.105, height 0).
	var mid := func(p: Vector3) -> Vector3:
		var a := clampf(atan2(p.x, p.z), 0.25, 0.95)
		return Vector3(sin(a), 0, cos(a)) * 0.105
	assert_eq(_faces_out(m, mid), 0, "arc block")
	var b := m.get_aabb()
	assert_true(b.end.y <= 0.0100001 and b.position.y >= -0.0100001, "height")


func _tri(root: Node3D) -> int:
	return KitStats.triangles([root] as Array[Node3D])


func test_merge_keeps_triangles_bounds_and_groups_by_material() -> void:
	var a := StandardMaterial3D.new()
	var b := StandardMaterial3D.new()
	var root := Node3D.new()
	root.name = "Piece"
	for i in 3:
		root.add_child(MeshKit.tube(Vector3(i * 0.1, 0, 0), Vector3(i * 0.1, 0.5, 0), 0.01, a))
	var box := MeshKit.box(Vector3(0.2, 0.1, 0.3), b)
	box.position = Vector3(0, 0.6, 0.2)
	root.add_child(box)
	var holder := Node3D.new()
	holder.position = Vector3(0.3, 0, 0)
	root.add_child(holder)
	holder.add_child(Detail.tiny(MeshKit.sphere(0.005, a)))
	var merged := MeshMerge.merge(root)
	assert_eq(merged.name, &"Piece")
	assert_eq(merged.get_child_count(), 3, "two materials, plus tiny parts apart")
	assert_eq(_tri(merged), _tri(root))
	var ab := MeshKit.aabb_of(root)
	var mb := MeshKit.aabb_of(merged)
	assert_vec_near(mb.position, ab.position, 1e-4)
	assert_vec_near(mb.size, ab.size, 1e-4)
	var tiny := 0
	for c in merged.get_children():
		var mi := c as MeshInstance3D
		if String(mi.name).begins_with("Tiny_"):
			tiny += 1
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert_near(mi.visibility_range_end, Detail.TINY_FADE)
	assert_eq(tiny, 1)
	root.free()
	merged.free()


func test_merge_odd_inputs() -> void:
	var empty := Node3D.new()
	var m0 := MeshMerge.merge(empty)
	assert_eq(m0.get_child_count(), 0)
	m0.free()
	empty.free()
	var root := Node3D.new()
	var hidden := MeshKit.box(Vector3.ONE, StandardMaterial3D.new())
	hidden.visible = false
	root.add_child(hidden)
	var cable := Cables.build(PackedVector3Array([Vector3.ZERO, Vector3(0.5, 0, 0), Vector3(1, 0.2, 0)]))
	root.add_child(cable)
	var clear := Materials.head("clear")
	var opaque := StandardMaterial3D.new()
	opaque.albedo_color = clear.albedo_color
	root.add_child(MeshKit.cylinder(0.1, 0.01, clear))
	root.add_child(MeshKit.cylinder(0.1, 0.01, opaque))
	hidden.visible = true
	var expected := _tri(root) - KitStats.mesh_triangles(hidden.mesh)
	hidden.visible = false
	var merged := MeshMerge.merge(root)
	assert_eq(_tri(merged), expected, "hidden skipped, nothing else lost")
	var mats := {}
	for c in merged.get_children():
		mats[(c as MeshInstance3D).material_override] = true
	assert_true(mats.has(clear) and mats.has(opaque), "see-through and opaque stay apart")
	root.free()
	merged.free()


## A mesh made without tangents still gets ones that follow its texture after
## the merge (Godot fills in a stand-in that ignores the UVs, and normal maps
## come out wrong with it); meshes MeshKit made with tangents keep theirs.
func test_merge_makes_tangents_for_meshes_without_them() -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var bare := ArrayMesh.new()
	bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = bare
	mi.material_override = StandardMaterial3D.new()
	root.add_child(mi)
	var merged := MeshMerge.merge(root)
	var t: PackedFloat32Array = (merged.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_TANGENT]
	for i in t.size() / 4:
		assert_vec_near(Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2]), Vector3.RIGHT, 1e-3, "tangent %d follows +u" % i)
	root.free()
	merged.free()
	Detail.set_level("high")
	var lathe := MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.1)]))
	Detail.set_level("normal")
	assert_true(lathe.get_meta("tangents", false), "MeshKit marks the tangents it made")
