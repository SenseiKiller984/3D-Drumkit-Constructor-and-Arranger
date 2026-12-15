extends TestCase
## High detail percussion, electronics, rug, cables, hand and orchestral drums
## (spec §8.3 "Percussion, electronics, rug").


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


## The first material found on `n` or under it.
func _material(n: Node) -> Material:
	if n is MeshInstance3D and (n as MeshInstance3D).material_override != null:
		return (n as MeshInstance3D).material_override
	for c in n.get_children():
		var m := _material(c)
		if m != null:
			return m
	return null


## The first mesh instance at or under `n`.
func _mesh_node(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _mesh_node(c)
		if m != null:
			return m
	return null


func _verts(mi: MeshInstance3D) -> PackedVector3Array:
	var arr := mi.mesh.surface_get_arrays(0)
	return arr[Mesh.ARRAY_VERTEX]


## Distinct directions round a lathe's axis (its local Y) among its vertices.
func _sides_around(mi: MeshInstance3D) -> int:
	var steps := int(round(TAU / 0.01))
	var seen := {}
	for v in _verts(mi):
		if Vector2(v.x, v.z).length() < 1e-4:
			continue
		seen[int(round(fposmod(atan2(v.z, v.x), TAU) / 0.01)) % steps] = true
	return seen.size()


## Distinct heights among a lathe's vertices: how finely its profile is drawn.
func _profile_rings(mi: MeshInstance3D) -> int:
	var seen := {}
	for v in _verts(mi):
		seen[int(round(v.y / 0.0005))] = true
	return seen.size()


func _cull_disabled(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		var m := (n as MeshInstance3D).material_override as BaseMaterial3D
		if m != null and m.cull_mode == BaseMaterial3D.CULL_DISABLED:
			return n
	for c in n.get_children():
		var f := _cull_disabled(c)
		if f != null:
			return f
	return null


# --- percussion -----------------------------------------------------------------

func test_tambourine_jingle_pairs() -> void:
	for d in [6.0, 8.0, 10.0]:
		var t := _build("tambourine", {"diameter": d})
		var n := Detail.count(t, "jingle")
		assert_true(n >= 8 and n % 2 == 0, "%d in tambourine: %d jingles" % [int(d), n])
		assert_eq(Detail.count(t, "jingle_pin"), n / 2, "a pin through each pair")
		t.free()


func test_cowbell_is_still_square() -> void:
	var high := _build("cowbell")
	var bodies := _tagged(high, "cowbell_body")
	assert_eq(bodies.size(), 1)
	Detail.set_level("normal")
	var normal := _build("cowbell")
	var nb := _cull_disabled(normal)
	assert_true(nb != null, "Normal cowbell body found")
	if bodies.size() == 1 and nb != null:
		assert_eq(_sides_around(_mesh_node(bodies[0])), _sides_around(nb))
		assert_eq(_sides_around(nb), 4)
	high.free()
	normal.free()


func test_cowbell_lip_and_mount() -> void:
	var c := _build("cowbell")
	assert_eq(Detail.count(c, "cowbell_lip"), 1)
	assert_eq(Detail.count(c, "cowbell_mount"), 1)
	var body := _material(_tagged(c, "cowbell_body")[0]) as StandardMaterial3D
	assert_true(body.roughness >= 0.3 and body.metallic < 0.5, "painted, not bare metal")
	c.free()


func test_jam_block_is_rounded_with_a_slot() -> void:
	var j := _build("jam_block")
	var bodies := _tagged(j, "jam_block_body")
	assert_eq(bodies.size(), 1)
	if bodies.size() == 1:
		assert_true(_verts(_mesh_node(bodies[0])).size() > 100, "rounded edges, not a box")
	assert_eq(Detail.count(j, "jam_block_slot"), 1)
	j.free()


func test_bar_chimes_hang_on_strings() -> void:
	var c := _build("bar_chimes", {"bars": 25})
	assert_eq(Detail.count(c, "chime_bar"), 25)
	assert_eq(Detail.count(c, "chime_string"), 25)
	assert_eq(Detail.count(c, "screw_eye"), 25)
	var bar := _material(_tagged(c, "chime_bar")[0]) as StandardMaterial3D
	assert_true(bar.metallic >= 0.9, "metal bars")
	c.free()


func test_triangle_is_one_bent_rod() -> void:
	var t := _build("triangle")
	assert_eq(Detail.count(t, "triangle_rod"), 1)
	assert_eq(Detail.count(t, "triangle_clip"), 1)
	t.free()


# --- electronics ------------------------------------------------------------------

func test_module_buttons_and_display() -> void:
	var m := _build("drum_module")
	assert_true(Detail.count(m, "module_button") >= 6, "buttons: %d" % Detail.count(m, "module_button"))
	assert_eq(Detail.count(m, "module_display"), 1)
	assert_true(Detail.count(m, "module_knob") >= 4, "knobs: %d" % Detail.count(m, "module_knob"))
	m.free()


func test_pad_surfaces_by_kind() -> void:
	var weave := SurfaceMaps.get_map("weave_normal")
	for id in ["mesh_pad", "kick_trigger_pad"]:
		var mesh := _build(id)
		var s := _tagged(mesh, "pad_surface")
		assert_eq(s.size(), 1, "%s playing surface" % id)
		if s.size() == 1:
			var mm := _material(s[0]) as StandardMaterial3D
			assert_eq(mm.normal_texture, weave, "%s is woven mesh" % id)
		mesh.free()
	for id in ["cymbal_pad", "multi_pad"]:
		var r := _build(id)
		var pads := _tagged(r, "pad_surface")
		assert_true(pads.size() >= 1, "%s playing surfaces" % id)
		for pad in pads:
			var m := _material(pad) as StandardMaterial3D
			assert_true(m.roughness >= 0.8, "%s rubber roughness %.2f" % [id, m.roughness])
			assert_true(m.metallic == 0.0, "%s rubber is not metal" % id)
			assert_true(m.normal_texture != null, "%s rubber is textured" % id)
		r.free()


func test_pads_have_output_jacks() -> void:
	for id in ["mesh_pad", "cymbal_pad", "kick_trigger_pad", "multi_pad", "drum_module"]:
		var r := _build(id)
		assert_true(Detail.count(r, "jack") >= 1, "%s has a jack" % id)
		r.free()


func test_pad_body_is_matte_plastic() -> void:
	var r := _build("mesh_pad")
	var shell := r.find_child("Shell", true, false)
	assert_true(shell != null, "mesh pad shell")
	if shell != null:
		var m := _material(shell) as StandardMaterial3D
		assert_true(m.roughness >= 0.5 and m.metallic == 0.0, "matte plastic shell: %.2f" % m.roughness)
	r.free()


# --- rug and cables ----------------------------------------------------------------

func test_rug_binding() -> void:
	var r := _build("drum_rug", {"width": 200, "depth": 160})
	var bindings := _tagged(r, "rug_binding")
	assert_eq(bindings.size(), 4)
	var long := 0
	for b in bindings:
		var size := MeshKit.aabb_of_node(b as Node3D).size
		if maxf(size.x, size.z) >= 1.55:
			long += 1
	assert_eq(long, 4, "each binding runs a whole edge")
	var carpet := _tagged(r, "rug_carpet")
	assert_eq(carpet.size(), 1)
	if carpet.size() == 1:
		var m := _material(carpet[0]) as StandardMaterial3D
		assert_true(m.roughness >= 0.9, "carpet roughness %.2f" % m.roughness)
		assert_eq(m.normal_texture, SurfaceMaps.get_map("carpet_normal"))
	r.free()


func test_cables_are_smooth_with_plugs() -> void:
	var pts := Cables.curve(Vector3(0, 0.5, 0), Vector3(1, 0.9, 0), 2.0)
	var c := Cables.build(pts)
	assert_eq(Detail.count(c, "cable_run"), 1, "one continuous cable")
	assert_eq(Detail.count(c, "cable_plug"), 2)
	var b := MeshKit.aabb_of(c)
	assert_true(b.position.x <= 0.005, "cable starts at its first anchor")
	assert_true(b.end.x >= 0.995, "cable reaches its last anchor")
	c.free()


# --- hand and orchestral drums -------------------------------------------------------

func test_hand_drum_hardware() -> void:
	var bongos := _build("bongos")
	assert_eq(Detail.count(bongos, "tension_rod"), 8)
	bongos.free()
	var conga := _build("conga")
	assert_eq(Detail.count(conga, "tension_rod"), 6)
	assert_eq(Detail.count(conga, "side_plate"), 6)
	conga.free()
	var djembe := _build("djembe")
	assert_true(Detail.count(djembe, "djembe_rope") >= 1)
	djembe.free()
	var cajon := _build("cajon")
	assert_true(Detail.count(cajon, "tapa_screw") >= 4)
	assert_eq(Detail.count(cajon, "rubber_foot"), 4)
	cajon.free()
	var darbuka := _build("darbuka")
	assert_eq(Detail.count(darbuka, "tension_rod"), 6)
	darbuka.free()


func test_hand_drum_bodies_are_smooth() -> void:
	for id in ["conga", "djembe", "darbuka", "bongos"]:
		var d := _build(id)
		var shells := _tagged(d, "hand_shell")
		assert_true(shells.size() >= 1, "%s shell" % id)
		for s in shells:
			var rings := _profile_rings(_mesh_node(s))
			assert_true(rings >= 24, "%s profile drawn with %d rings" % [id, rings])
		d.free()


func test_timpani_detail() -> void:
	var t := _build("timpani")
	assert_eq(Detail.count(t, "t_handle"), 8)
	assert_eq(Detail.count(t, "caster"), 3)
	assert_eq(Detail.count(t, "bowl_lip"), 1)
	var boards := _tagged(t, "footboard")
	assert_eq(boards.size(), 1)
	if boards.size() == 1:
		assert_eq((_material(boards[0]) as StandardMaterial3D).normal_texture, SurfaceMaps.get_map("grip_normal"))
	t.free()
	var bass := _build("concert_bass_drum")
	assert_eq(Detail.count(bass, "caster"), 4)
	assert_eq(Detail.count(bass, "tilt_knob"), 2)
	bass.free()


func test_small_parts_are_tiny() -> void:
	var roots: Array[Node3D] = [_build("tambourine"), _build("bar_chimes"), _build("cajon"), _build("drum_module")]
	var nodes: Array[Node] = []
	for kind in ["jingle_pin", "chime_string", "screw_eye", "tapa_screw", "module_button"]:
		for root in roots:
			nodes.append_array(_tagged(root, kind))
	assert_true(nodes.size() > 0, "found small parts")
	for n in nodes:
		assert_true(_is_tiny(n), "%s is tiny" % n.get_meta("detail_part"))
	for root in roots:
		root.free()


func test_normal_has_no_detail_parts() -> void:
	Detail.set_level("normal")
	for id in ["cowbell", "jam_block", "tambourine", "bar_chimes", "triangle", "mesh_pad", "cymbal_pad",
			"kick_trigger_pad", "multi_pad", "drum_module", "drum_rug", "bongos", "conga", "djembe", "cajon",
			"darbuka", "timpani", "concert_bass_drum"]:
		var r := _build(id)
		var found := _any_tag(r)
		assert_eq(found, "", "%s at Normal has a detail part %s" % [id, found])
		r.free()
	var c := Cables.build(Cables.curve(Vector3.ZERO, Vector3(1, 0, 0), 1.5))
	assert_eq(_any_tag(c), "")
	c.free()


func _any_tag(n: Node) -> String:
	var t: String = n.get_meta("detail_part", "")
	if t != "":
		return t
	for c in n.get_children():
		var f := _any_tag(c)
		if f != "":
			return f
	return ""


## A mirrored frame (negative determinant) turns a part's faces inside out.
func test_no_part_is_mirrored() -> void:
	for t in PartRegistry.all():
		var n := t.build(t.defaults())
		var bad := _mirrored(n, Transform3D.IDENTITY)
		assert_eq(bad, "", "%s has a mirrored part: %s" % [t.id, bad])
		n.free()


func _mirrored(n: Node, xf: Transform3D) -> String:
	var here := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D and here.basis.determinant() < 0.0:
		return str(n.name)
	for c in n.get_children():
		var f := _mirrored(c, here)
		if f != "":
			return f
	return ""
