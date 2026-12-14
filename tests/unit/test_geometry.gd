extends TestCase


func test_snare_shell_is_true_to_scale() -> void:
	var n := DrumShell.build(14, 5.5, {"finish": "lacquer", "color": Color.RED, "hardware": "chrome", "top_head": "coated", "bottom_head": "clear", "hoops": "metal"})
	var box := MeshKit.aabb_of(n)
	assert_near(box.size.y, 5.5 * 0.0254, 0.012)
	assert_true(box.size.x >= 14 * 0.0254 and box.size.x <= 14 * 0.0254 + 0.06, "width %s" % box.size.x)
	assert_near(box.get_center().y, 0.0, 0.002)
	n.free()


func test_lug_counts() -> void:
	assert_eq(DrumShell.lug_count(10), 6)
	assert_eq(DrumShell.lug_count(14), 8)
	assert_eq(DrumShell.lug_count(16), 8)
	assert_eq(DrumShell.lug_count(18), 10)


func test_cymbal_profile_matches_size() -> void:
	for kind in ["ride", "flat_ride", "crash", "crash_ride", "china", "splash", "bell", "effect", "swish"]:
		var p := CymbalMesh.profile(kind, 20, "medium")
		var max_r := 0.0
		var max_y := -1.0
		for v in p:
			max_r = maxf(max_r, v.x)
			max_y = maxf(max_y, v.y)
		assert_near(max_r, 0.254, 0.001, kind)
		assert_true(max_y > 0.0 and max_y < 0.02, "%s rests on its bell (top %s)" % [kind, max_y])


func test_heavier_cymbals_are_thicker() -> void:
	assert_true(CymbalMesh.edge_thickness("heavy") > CymbalMesh.edge_thickness("medium"))
	assert_true(CymbalMesh.edge_thickness("medium") > CymbalMesh.edge_thickness("thin"))
	assert_true(CymbalMesh.edge_thickness("thin") > CymbalMesh.edge_thickness("paper_thin"))


func test_cymbal_build_width() -> void:
	var n := CymbalMesh.build("crash", 18, "thin", "traditional")
	assert_near(MeshKit.aabb_of(n).size.x, 18 * 0.0254, 0.004)
	n.free()


func test_tripod_spread() -> void:
	var n := StandKit.tripod(55, 30, "chrome", "double")
	var b := MeshKit.aabb_of(n)
	assert_true(b.size.x <= 0.55 + 0.03 and b.size.x >= 0.45, "x %s" % b.size.x)
	assert_near(b.position.y, 0.0, 0.005)
	assert_near(b.end.y, 0.30, 0.03)
	n.free()


func test_telescoping_height() -> void:
	var n := StandKit.telescoping(140, "black")
	assert_near(MeshKit.aabb_of(n).end.y, 1.40, 0.01)
	n.free()


func test_tube_between_points() -> void:
	var m := MeshKit.tube(Vector3(0, 0, 0), Vector3(0, 0, 1), 0.01, null)
	var b := MeshKit.aabb_of_node(m)
	assert_near(b.size.z, 1.0, 0.001)
	assert_near(b.size.x, 0.02, 0.002)
	m.free()


func test_lathe_disc_normals_point_up_on_top() -> void:
	var mesh := MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(1, 0)]), 8)
	var arrays := mesh.surface_get_arrays(0)
	for nrm in arrays[Mesh.ARRAY_NORMAL]:
		assert_vec_near(nrm, Vector3.UP, 1e-4)


func test_materials_are_fresh_each_call() -> void:
	assert_true(Materials.hardware("chrome") != Materials.hardware("chrome"))
	for f in Materials.DRUM_FINISHES:
		assert_true(Materials.drum(f[0], Color.RED) is StandardMaterial3D, f[0])
	for f in Materials.CYMBAL_FINISHES:
		assert_true(Materials.cymbal(f[0]) is StandardMaterial3D, f[0])
	for k in ["coated", "clear", "black", "mesh"]:
		assert_true(Materials.head(k) is StandardMaterial3D, k)
