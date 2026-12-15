extends TestCase
## High detail cymbals, hi-hat clutch and gong (spec §8.3 "Cymbals").


func before_each() -> void:
	Detail.set_level("high")


func _build(type_id: String, over: Dictionary = {}) -> Node3D:
	var t := PartRegistry.get_type(type_id)
	var p := t.defaults()
	p.merge(over, true)
	return t.build(p)


func _tagged(root: Node, kind: String) -> Array[Node]:
	var out: Array[Node] = []
	if root.get_meta("detail_part", "") == kind:
		out.append(root)
	for c in root.get_children():
		out.append_array(_tagged(c, kind))
	return out


func _is_tiny(n: Node) -> bool:
	while n != null:
		if n.get_meta("detail_tiny", false):
			return true
		n = n.get_parent()
	return false


func test_cymbal_seat() -> void:
	var c := CymbalMesh.build("crash", 18, "medium", "traditional")
	assert_eq(Detail.count(c, "felt"), 1)
	assert_eq(Detail.count(c, "wing_nut"), 1)
	for n in _tagged(c, "wing_nut"):
		assert_true(_is_tiny(n), "wing nut is tiny")
	c.free()
	var t := StandKit.tilter("chrome")
	for kind in ["felt", "cup_washer", "sleeve"]:
		assert_eq(Detail.count(t, kind), 1, kind)
	for n in _tagged(t, "cup_washer"):
		assert_true(_is_tiny(n), "cup washer is tiny")
	t.free()


func test_hihat_clutch() -> void:
	var h := _build("hihat_cymbals")
	assert_eq(Detail.count(h, "clutch"), 1)
	assert_true(Detail.count(h, "lock_nut") >= 2, "lock nuts above and below")
	for n in _tagged(h, "lock_nut"):
		assert_true(_is_tiny(n), "lock nuts are tiny")
	assert_eq(Detail.count(h, "cup_felt"), 1)
	h.free()


## Points before the outermost one: the top surface, bell to rim.
func _top_points(prof: PackedVector2Array) -> int:
	var big := 0.0
	for p in prof:
		big = maxf(big, p.x)
	for i in prof.size():
		if prof[i].x >= big - 1e-7:
			return i
	return prof.size()


func test_profile_is_finer_in_high() -> void:
	Detail.set_level("normal")
	var normal := CymbalMesh.mesh_profile("crash", 18, "medium")
	assert_eq(normal, CymbalMesh.profile("crash", 18, "medium"), "Normal draws the placement profile")
	Detail.set_level("high")
	var high := CymbalMesh.mesh_profile("crash", 18, "medium")
	assert_true(_top_points(high) >= 2 * _top_points(normal), "top surface %d vs %d points" % [_top_points(high), _top_points(normal)])
	assert_true(high.size() >= 1.5 * normal.size(), "profile %d vs %d points" % [high.size(), normal.size()])
	assert_eq(CymbalMesh.profile("crash", 18, "medium"), normal, "placement profile ignores detail")


func _bronze(root: Node) -> MeshInstance3D:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override == Pbr.cymbal("traditional"):
			return mi
	return null


func test_groove_pitch_constant() -> void:
	var per_metre: Array[float] = []
	for size in [8, 14, 24]:
		var c := CymbalMesh.build("crash", size, "medium", "traditional")
		var mi := _bronze(c)
		assert_true(mi != null, "%d in cymbal mesh" % size)
		if mi != null:
			var a := mi.mesh.surface_get_arrays(0)
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var v_lo := INF
			var v_hi := -INF
			var r_lo := INF
			var r_hi := -INF
			for i in uv.size():
				v_lo = minf(v_lo, uv[i].y)
				v_hi = maxf(v_hi, uv[i].y)
				var rr := Vector2(verts[i].x, verts[i].z).length()
				r_lo = minf(r_lo, rr)
				r_hi = maxf(r_hi, rr)
			per_metre.append((v_hi - v_lo) / (r_hi - r_lo))
		c.free()
	if per_metre.size() == 3:
		for k in 3:
			assert_near(per_metre[k] / per_metre[0], 1.0, 0.01, "groove pitch, size %d" % k)


func test_gong_boss_cord_hooks() -> void:
	var gong := _build("gong")
	var stand := _build("gong_stand")
	assert_eq(Detail.count(gong, "gong_boss"), 1)
	assert_true(Detail.count(gong, "gong_cord") >= 2, "two cords")
	assert_true(Detail.count(gong, "gong_hook") + Detail.count(stand, "gong_hook") >= 2, "hooks to hang it from")
	gong.free()
	stand.free()


## Budget guard: one big ride stays light enough for a kit of them.
func test_cymbal_triangles_bounded() -> void:
	var t := PartRegistry.get_type("cymbal")
	var p := t.defaults()
	p.merge({"kind": "ride", "size": 22}, true)
	var n := KitStats.build_piece(t, p)
	var tris := KitStats.triangles([n] as Array[Node3D])
	assert_true(tris <= 30000, "22 in ride has %d triangles" % tris)
	n.free()
