extends TestCase
## Cymbal holes: layouts true to the real cymbals, painted in Normal, cut
## (see-through, shadow included) by a shader in High.

const IN := 0.0254


func _r(size_in: float) -> float:
	return size_in * IN * 0.5


func _bodies(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.material_override is ShaderMaterial and mi.material_override.get_meta("cymbal_holes", false):
			out.append(mi)
	return out


func _named(root: Node, name: String) -> Array[Node]:
	return root.find_children(name, "MeshInstance3D", true, false)


func test_o_zone_follows_sabian() -> void:
	assert_eq(CymbalHoles.layout("o_zone", 16).size(), 6)
	var holes := CymbalHoles.layout("o_zone", 18)
	assert_eq(holes.size(), 8)
	for h in holes:
		assert_near(h.z, 0.75 * IN, 1e-6, "1.5 in holes")
		assert_near(Vector2(h.x, h.y).length(), 0.6 * _r(18), 1e-6, "on a ring at 0.6 R")


func test_small_o_zone_holes_shrink() -> void:
	for h in CymbalHoles.layout("o_zone", 4):
		assert_near(h.z, 0.085 * 4 * IN * 0.5, 1e-6)


func test_layouts_stay_on_the_bow_and_apart() -> void:
	for pattern in ["o_zone", "trash", "perforated"]:
		for size in [4.0, 8.0, 14.0, 18.0, 24.0, 26.0]:
			var holes := CymbalHoles.layout(pattern, size)
			var big_r := _r(size)
			var tag := "%s %s" % [pattern, size]
			assert_true(holes.size() > 0 and holes.size() <= 64, "%s: %d holes" % [tag, holes.size()])
			for i in holes.size():
				var h := holes[i]
				var c := Vector2(h.x, h.y).length()
				assert_true(c - h.z >= 0.3 * big_r - 1e-6 and c + h.z <= 0.92 * big_r + 1e-6, "%s hole %d on the bow" % [tag, i])
				for j in range(i + 1, holes.size()):
					var o := holes[j]
					assert_true(Vector2(h.x, h.y).distance_to(Vector2(o.x, o.y)) > h.z + o.z, "%s holes %d and %d apart" % [tag, i, j])


func test_trash_layout_is_the_same_every_time() -> void:
	assert_eq(CymbalHoles.layout("trash", 16), CymbalHoles.layout("trash", 16))
	assert_true(CymbalHoles.layout("trash", 16) != CymbalHoles.layout("trash", 18))


func test_low_volume_lattice_covers_the_bell() -> void:
	var lat := CymbalHoles.lattice(18)
	var bell_r: float = CymbalMesh.SHAPES["crash"][0] * _r(18)
	assert_true(lat["inner"] < bell_r, "the bell is perforated too")
	var first := Vector2(0.0, lat["inner"])  # ring 0, hole 0 at angle 0 (+Z)
	assert_true(CymbalHoles.in_lattice(first, lat), "a hole centre")
	var n0 := floori(TAU * lat["inner"] / lat["pitch"])
	var half := TAU / n0 * 0.5
	assert_false(CymbalHoles.in_lattice(Vector2(sin(half), cos(half)) * lat["inner"], lat), "metal between holes")
	assert_false(CymbalHoles.in_lattice(Vector2(0.0, lat["outer"] + lat["pitch"]), lat), "no holes past the outer ring")


func test_lathe_can_carry_its_xz_as_uv2() -> void:
	var prof := CymbalMesh.profile("crash", 18, "medium")
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var m := MeshKit.lathe(prof, 48, "metres", true)
		var a := m.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		assert_eq(uv2.size(), v.size(), level)
		for i in range(0, v.size(), 37):
			assert_true(uv2[i].is_equal_approx(Vector2(v[i].x, v[i].z)), "%s vertex %d" % [level, i])


func test_normal_holes_are_one_painted_mesh() -> void:
	var plain := CymbalMesh.build("crash", 18, "medium", "traditional")
	var holed := CymbalMesh.build("crash", 18, "medium", "traditional", {"holes": "o_zone"})
	var count := func(n: Node) -> int: return n.find_children("*", "MeshInstance3D", true, false).size()
	assert_eq(count.call(holed), count.call(plain) + 1)
	var spots := _named(holed, "HoleSpots")
	assert_eq(spots.size(), 1)
	assert_false((spots[0] as MeshInstance3D).material_override is ShaderMaterial)
	assert_eq(_bodies(holed).size(), 0, "Normal bronze keeps its own material")
	plain.free()
	holed.free()


## Godot's front faces wind clockwise, so (b - a) × (c - a) points away from
## the side a face is seen from. A painted spot shows from above on the top
## face and from below on the underside, so an upside-down cymbal shows it too.
func test_painted_spots_show_on_both_faces() -> void:
	var holed := CymbalMesh.build("crash", 18, "medium", "traditional", {"holes": "o_zone"})
	var prof := CymbalMesh.mesh_profile("crash", 18, "medium")
	var a := ((_named(holed, "HoleSpots")[0] as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var up := 0
	var down := 0
	var wrong := 0
	for i in range(0, idx.size(), 3):
		var p := v[idx[i]]
		var g := (v[idx[i + 1]] - p).cross(v[idx[i + 2]] - p)
		var r := Vector2(p.x, p.z).length()
		if g.y < 0.0 and p.y > CymbalMesh.surface_y(prof, r) and n[idx[i]].y > 0.0:
			up += 1
		elif g.y > 0.0 and p.y < CymbalMesh.underside_y(prof, r) and n[idx[i]].y < 0.0:
			down += 1
		else:
			wrong += 1
	var holes := CymbalHoles.layout("o_zone", 18).size()
	assert_eq([up, down, wrong], [holes * 16, holes * 16, 0], "[up, down, wrong]")
	holed.free()


func test_high_holes_are_cut_by_the_shader() -> void:
	Detail.set_level("high")
	var c := CymbalMesh.build("crash", 18, "medium", "traditional", {"holes": "o_zone"})
	var bodies := _bodies(c)
	assert_eq(bodies.size(), 1)
	var m := bodies[0].material_override as ShaderMaterial
	assert_true(m.get_shader_parameter("cut"))
	assert_eq(m.get_shader_parameter("hole_count"), 8)
	var want := CymbalHoles.layout("o_zone", 18)
	var got: Array = m.get_shader_parameter("holes")
	for i in want.size():
		assert_true(Vector3(got[i].x, got[i].y, got[i].z).is_equal_approx(want[i]), "hole %d" % i)
	var pbr := Pbr.cymbal("traditional")
	assert_true((m.get_shader_parameter("albedo") as Color).is_equal_approx(pbr.albedo_color))
	assert_near(m.get_shader_parameter("roughness"), pbr.roughness)
	assert_eq(m.get_shader_parameter("normal_tex"), pbr.normal_texture)
	assert_near(m.get_shader_parameter("anisotropy"), pbr.anisotropy)
	assert_true((m.get_shader_parameter("uv1_scale") as Vector3).is_equal_approx(pbr.uv1_scale))
	assert_eq(_named(c, "HoleSpots").size(), 0, "no painted spots in High")
	c.free()


func test_big_holes_show_their_edge_in_high() -> void:
	Detail.set_level("high")
	var oz := CymbalMesh.build("crash", 18, "medium", "traditional", {"holes": "o_zone"})
	assert_eq(_named(oz, "HoleWalls").size(), 1)
	var perf := CymbalMesh.build("crash", 18, "medium", "traditional", {"holes": "perforated"})
	assert_eq(_named(perf, "HoleWalls").size(), 0)
	oz.free()
	perf.free()
	Detail.set_level("normal")
	var flat := CymbalMesh.build("crash", 18, "medium", "traditional", {"holes": "o_zone"})
	assert_eq(_named(flat, "HoleWalls").size(), 0)
	flat.free()


func test_low_volume_paints_in_normal_and_cuts_in_high() -> void:
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var c := CymbalMesh.build("crash", 18, "medium", "traditional", {"low_volume": true})
		var bodies := _bodies(c)
		assert_eq(bodies.size(), 1, level)
		var m := bodies[0].material_override as ShaderMaterial
		assert_true(m.get_shader_parameter("use_lattice"), level)
		assert_eq(m.get_shader_parameter("cut"), level == "high")
		c.free()


func test_inverted_holed_cymbal_keeps_its_holes() -> void:
	Detail.set_level("high")
	var c := CymbalMesh.build("crash", 18, "medium", "traditional", {"holes": "o_zone", "inverted": true})
	var body := _bodies(c)[0]
	var a := body.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	for i in range(0, v.size(), 41):
		assert_true(uv2[i].is_equal_approx(Vector2(v[i].x, v[i].z)), "vertex %d" % i)
	c.free()


func test_tint_on_a_holed_cymbal_keeps_its_holes() -> void:
	Detail.set_level("high")
	var b := KitBuilder.new()
	var stand := b.on_floor("boom_cymbal_stand", 0, 0)
	var crash := b.on(stand, "top", "crash_cymbal", {"size": 18.0, "holes": "o_zone"})
	var s := KitStore.new(b.doc("Holes"))
	var v := KitView.new()
	v.bind(s)
	v.set_highlight(PackedStringArray([crash]), "hover")
	var bodies := _bodies(v.node_for(crash))
	assert_eq(bodies.size(), 1, "the merged body keeps the holes material")
	var body_mat := bodies[0].material_override as ShaderMaterial
	var over := bodies[0].material_overlay as ShaderMaterial
	assert_true(over != null, "hovered")
	assert_eq(over.get_shader_parameter("hole_count"), body_mat.get_shader_parameter("hole_count"))
	assert_eq(over.get_shader_parameter("holes"), body_mat.get_shader_parameter("holes"))
	v.free()


## The selection outline is a grown hull drawn from behind: through a hole it
## would fill the hole unless it cuts the same holes.
func test_selection_outline_on_a_holed_cymbal_keeps_its_holes() -> void:
	Detail.set_level("high")
	var b := KitBuilder.new()
	var stand := b.on_floor("boom_cymbal_stand", 0, 0)
	var crash := b.on(stand, "top", "crash_cymbal", {"size": 18.0, "holes": "o_zone", "low_volume": true})
	var s := KitStore.new(b.doc("Holes"))
	var v := KitView.new()
	v.bind(s)
	for kinds in [["selected"], ["hover", "selected"], ["warning", "hover", "selected"]]:
		for k in ["selected", "hover", "warning"]:
			v.set_highlight(PackedStringArray([crash]) if kinds.has(k) else PackedStringArray(), k)
		var bodies := _bodies(v.node_for(crash))
		var body_mat := bodies[0].material_override as ShaderMaterial
		var pass_mat := bodies[0].material_overlay
		var n := 0
		while pass_mat != null:
			var m := pass_mat as ShaderMaterial
			assert_true(m != null, "%s: pass %d is a shader" % [kinds, n])
			if m != null:
				for key in ["hole_count", "holes", "use_lattice", "lattice", "cut"]:
					assert_eq(m.get_shader_parameter(key), body_mat.get_shader_parameter(key), "%s: pass %d %s" % [kinds, n, key])
			n += 1
			pass_mat = pass_mat.next_pass
		assert_eq(n, kinds.size(), "%s: one pass per highlight" % [kinds])
	v.free()


func test_placement_ignores_holes() -> void:
	var plain := CymbalMesh.build("crash", 18, "medium", "traditional")
	var holed := CymbalMesh.build("crash", 18, "medium", "traditional", {"holes": "trash", "low_volume": true})
	assert_true(MeshKit.aabb_of(plain).is_equal_approx(MeshKit.aabb_of(holed)))
	plain.free()
	holed.free()
	var t := PartRegistry.get_type("crash_cymbal")
	var p := t.defaults()
	var q := p.duplicate()
	q["holes"] = "trash"
	q["low_volume"] = true
	assert_eq(t.strike_points(p), t.strike_points(q))
