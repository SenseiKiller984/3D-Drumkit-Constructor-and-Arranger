extends TestCase
## The sub-kick: a speaker in a drum shell on a low cradle, set in front of the
## bass drum with its grille toward it to pick up the lowest notes.

const IN := 0.0254


func _t() -> PartType:
	return PartRegistry.get_type("sub_kick")


func _has() -> bool:
	assert_true(_t() != null, "sub_kick is in the catalog")
	return _t() != null


func _with(over: Dictionary) -> Dictionary:
	return _t().defaults().merged(over, true)


## Bounds of the first node called `node_name` under `root`, in `root`'s space.
static func _bounds_in(root: Node3D, node_name: String) -> AABB:
	var n := root.find_child(node_name, true, false) as Node3D
	if n == null:
		return AABB(Vector3(INF, INF, INF), Vector3.ZERO)
	var xf := Transform3D.IDENTITY
	var up := n.get_parent() as Node3D
	while up != null and up != root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	return xf * MeshKit.aabb_of_node(n)


func _floor_spec(type_id: String, x: float, z: float) -> Dictionary:
	return {"ref": "r0", "type": type_id, "params": {}, "placement": KitDoc.floor_placement(x, z)}


func test_sub_kick_entry() -> void:
	if not _has():
		return
	var t := _t()
	assert_eq(t.name, "Sub-kick")
	assert_eq(t.category, "drums")
	assert_eq(t.subcategory, "Specialty")
	assert_true(t.is_floor())
	for row in [["diameter", 16.0, 22.0, 20.0], ["depth", 6.0, 8.0, 7.0], ["centre_height", 20.0, 45.0, 30.0]]:
		var d := t.param(row[0])
		assert_true(d != null, row[0])
		if d != null:
			assert_eq([d.min_value, d.max_value, d.default_value], [row[1], row[2], row[3]], row[0])
	assert_eq(t.sockets(t.defaults()).size(), 0, "no sockets")
	assert_eq(t.strike_points(t.defaults()).size(), 0, "no strike points")
	assert_eq(t.parts_label(t.defaults(), "in"), "Sub-kick 20 × 7 in")


func test_grille_faces_the_kick_and_the_head_faces_out() -> void:
	if not _has():
		return
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n: Node3D = _t().build(_t().defaults())
		var grille := _bounds_in(n, "Grille")
		var head := _bounds_in(n, "TopHead")
		assert_true(grille.get_center().z > 0.07, "%s: grille toward +Z (%s)" % [level, grille])
		assert_true(head.get_center().z < -0.07, "%s: head toward -Z (%s)" % [level, head])
		assert_true(n.find_child("BottomHead", true, false) == null, level + ": no second head")
		n.free()


func test_sub_kick_stands_on_its_cradle() -> void:
	if not _has():
		return
	var t = _t()
	var big := _with({"diameter": 22.0, "centre_height": 20.0})
	assert_near(t.centre_y(big), 11 * IN + 0.045, 1e-6)
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n: Node3D = t.build(t.defaults())
		var low := MeshKit.aabb_of(n).position.y
		assert_true(low >= -0.001 and low <= 0.02, "%s: lowest point %.4f" % [level, low])
		assert_near(_bounds_in(n, "Shell").get_center().y, 0.30, 0.002, level + " shell centre")
		n.free()
		var b: Node3D = t.build(big)
		assert_true(MeshKit.aabb_of(b).position.y >= -0.001, "%s 22 in at 20 cm: %s" % [level, MeshKit.aabb_of(b)])
		b.free()


func test_the_overlap_guard_keeps_it_off_the_kick() -> void:
	if not _has():
		return
	var b := KitBuilder.new()
	b.on_floor("kick_drum", 0, 0)
	var s := KitStore.new(b.doc("Kick and sub-kick"))
	var near := s.try_add([_floor_spec("sub_kick", 0.0, -0.25)])
	assert_true(String(near["reason"]) != "", "touching the front head is refused")
	var clear := s.try_add([_floor_spec("sub_kick", 0.0, -0.6)])
	assert_eq(clear["reason"], "")


func test_search_finds_the_sub_kick() -> void:
	if not _has():
		return
	for q in ["sub kick", "subkick", "sub-kick", "speaker"]:
		assert_true(CatalogPanel.matches(_t(), q), "%s finds the sub-kick" % q)
