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
