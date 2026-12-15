extends TestCase
## High detail drums: the parts a real drum has (spec §8.3 "Drums"), counted
## by their Detail tags.


func before_each() -> void:
	Detail.set_level("high")


func _tom() -> Node3D:
	return DrumShell.build(12, 8, {})


func _build(type_id: String, over: Dictionary = {}) -> Node3D:
	var t := PartRegistry.get_type(type_id)
	var p := t.defaults()
	p.merge(over, true)
	return t.build(p)


func _tagged(root: Node, kind: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if root.get_meta("detail_part", "") == kind:
		out.append(root as Node3D)
	for c in root.get_children():
		out.append_array(_tagged(c, kind))
	return out


func test_shell_rods_nuts_washers_per_lug_and_head() -> void:
	var n := DrumShell.lug_count(12)
	var tom := _tom()
	for kind in ["tension_rod", "swivel_nut", "rod_washer"]:
		assert_eq(Detail.count(tom, kind), n * 2, kind)
	tom.free()


func test_metal_hoops_have_an_ear_per_rod() -> void:
	var tom := _tom()
	assert_eq(Detail.count(tom, "hoop_ear"), DrumShell.lug_count(12) * 2)
	tom.free()
	var kick := _build("kick_drum", {"diameter": 22, "hoops": "wood"})
	assert_eq(Detail.count(kick, "hoop_ear"), 0, "wood hoops have no ears")
	kick.free()


func test_lugs_have_two_screws() -> void:
	for root in [_tom(), _build("snare_drum", {"diameter": 14, "depth": 5.5}), _build("floor_tom", {"diameter": 16, "depth": 16})]:
		var lugs := Detail.count(root, "lug_body")
		assert_true(lugs > 0, "has lugs")
		assert_eq(Detail.count(root, "lug_screw"), 2 * lugs, "two screws per lug")
		root.free()


func test_heads_have_collars() -> void:
	var tom := _tom()
	assert_eq(Detail.count(tom, "head_collar"), 2)
	tom.free()
	var tube := _build("tube_toms", {"count": 1})
	assert_eq(Detail.count(tube, "head_collar"), 1, "single-headed")
	tube.free()


func test_shell_interior_is_raw_wood() -> void:
	var tom := _tom()
	var inside := _tagged(tom, "shell_interior")
	assert_eq(inside.size(), 1)
	if inside.size() == 1:
		assert_true((inside[0] as MeshInstance3D).material_override == Pbr.surface("shell_interior"))
	tom.free()


func test_vent_grommet_and_badge() -> void:
	for vent in [true, false]:
		var tom := DrumShell.build(12, 8, {"vent": vent})
		assert_eq(Detail.count(tom, "vent_grommet"), 1 if vent else 0, "grommet, vent %s" % vent)
		assert_eq(Detail.count(tom, "badge"), 1 if vent else 0, "badge, vent %s" % vent)
		tom.free()


func test_kick_claws_spurs_port() -> void:
	var kick := _build("kick_drum", {"diameter": 22, "port": true, "tom_mount": true})
	assert_eq(Detail.count(kick, "claw"), DrumShell.lug_count(22) * 2)
	for n in _tagged(kick, "claw"):
		assert_true(_is_tiny(n), "claws are tiny")
	assert_eq(Detail.count(kick, "spur_tip"), 2)
	assert_eq(Detail.count(kick, "port_ring"), 1)
	assert_true(Detail.count(kick, "memory_lock") >= 1, "tom mount memory lock")
	kick.free()
	var plain := _build("kick_drum", {"diameter": 22, "port": false})
	assert_eq(Detail.count(plain, "port_ring"), 0)
	plain.free()


func test_snare_wires_and_strainer() -> void:
	var s := _build("snare_drum")
	assert_eq(Detail.count(s, "snare_wire"), 20)
	assert_eq(Detail.count(s, "snare_end_plate"), 2)
	for kind in ["strainer_lever", "tension_knob", "butt_plate"]:
		assert_eq(Detail.count(s, kind), 1, kind)
	s.free()


func test_metal_snare_bead() -> void:
	for shell in ["brass", "steel", "wood", "aluminium"]:
		var s := _build("snare_drum", {"shell": shell})
		assert_eq(Detail.count(s, "shell_bead"), 1 if shell in ["brass", "steel"] else 0, shell)
		s.free()
	var acrylic: StandardMaterial3D = DrumCommon.shell_material("acrylic", {"color": "#3366cc"})
	assert_eq(acrylic.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA, "acrylic is see-through")


func test_floor_tom_legs() -> void:
	var f := _build("floor_tom")
	for kind in ["leg_bracket", "eye_bolt", "leg_foot"]:
		assert_eq(Detail.count(f, kind), 3, kind)
	f.free()


func test_rack_tom_mount_has_memory_lock() -> void:
	var t := _build("rack_tom")
	assert_true(Detail.count(t, "memory_lock") >= 1)
	t.free()


func test_roto_tom_spindle() -> void:
	var t := _build("roto_tom")
	assert_eq(Detail.count(t, "spindle"), 1)
	t.free()


func test_lug_casings_fit_shallow_drums() -> void:
	var s := _build("snare_drum", {"diameter": 8, "depth": 3})
	var depth := Units.to_m(3, "in")
	var lugs := _tagged(s, "lug_body")
	assert_true(lugs.size() > 0)
	for lug in lugs:
		assert_true(MeshKit.aabb_of_node(lug).size.y <= depth, "lug %.3f m fits a %.3f m shell" % [MeshKit.aabb_of_node(lug).size.y, depth])
	s.free()


func test_small_parts_are_tiny() -> void:
	var tom := _tom()
	for kind in ["lug_screw", "rod_washer", "swivel_nut"]:
		assert_true(_tagged(tom, kind).size() > 0, kind + " present")
		for n in _tagged(tom, kind):
			assert_true(_is_tiny(n), kind + " is tiny")
	tom.free()
	var s := _build("snare_drum")
	assert_true(_tagged(s, "snare_wire").size() > 0, "wires present")
	for n in _tagged(s, "snare_wire"):
		assert_true(_is_tiny(n), "wires are tiny")
	s.free()


func _is_tiny(n: Node) -> bool:
	while n != null:
		if n.get_meta("detail_tiny", false):
			return true
		n = n.get_parent()
	return false
