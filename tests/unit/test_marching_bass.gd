extends TestCase
## The marching bass drum: heads facing left and right, on its own cradle stand.

const IN := 0.0254


func after_each() -> void:
	Detail.set_level("normal")


func _t() -> PartType:
	return PartRegistry.get_type("marching_bass")


func _has() -> bool:
	assert_true(_t() != null, "marching_bass is in the catalog")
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


func test_marching_bass_entry() -> void:
	if not _has():
		return
	var t := _t()
	assert_eq(t.name, "Marching bass drum")
	assert_eq(t.category, "drums")
	assert_eq(t.subcategory, "Marching")
	assert_true(t.is_floor())
	for row in [["diameter", 14.0, 32.0, 22.0], ["depth", 12.0, 16.0, 14.0], ["centre_height", 70.0, 100.0, 85.0]]:
		var d := t.param(row[0])
		assert_true(d != null, row[0])
		if d != null:
			assert_eq([d.min_value, d.max_value, d.default_value], [row[1], row[2], row[3]], row[0])
	var heads := t.param("top_head")
	assert_true(heads != null and heads.label == "Heads", "one head choice for both heads, labelled Heads")
	assert_true(t.param("bottom_head") == null, "no separate second head choice")
	assert_eq(t.sockets(t.defaults()).filter(func(s: Socket) -> bool: return s.kind != Socket.HOOP).size(), 0, "no sockets but the hoops")
	assert_eq(t.parts_label(t.defaults(), "in"), "Marching bass drum 22 × 14 in")


func test_heads_face_left_and_right() -> void:
	if not _has():
		return
	var p := _t().defaults()
	var h := 14 * IN
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n := _t().build(p)
		var right := _bounds_in(n, "TopHead").get_center()
		var left := _bounds_in(n, "BottomHead").get_center()
		assert_near(right.x, h / 2, 0.005, level + " right head at +x")
		assert_near(left.x, -h / 2, 0.005, level + " left head at -x")
		assert_near(right.y, 0.85, 0.003, level + " right head at the centre height")
		assert_near(left.y, 0.85, 0.003, level + " left head at the centre height")
		n.free()
	var strikes := _t().strike_points(p)
	assert_eq(strikes.size(), 2, "a strike point on each head")
	var by_id := {}
	for s in strikes:
		by_id[s["id"]] = s
	assert_true(by_id.has("right_head") and by_id.has("left_head"), "right_head and left_head")
	if by_id.has("right_head") and by_id.has("left_head"):
		assert_vec_near(by_id["right_head"]["normal"], Vector3(1, 0, 0), 1e-6, "right head faces +x")
		assert_vec_near(by_id["left_head"]["normal"], Vector3(-1, 0, 0), 1e-6, "left head faces -x")
		assert_near((by_id["right_head"]["pos"] as Vector3).x, h / 2, 0.003, "right strike x")
		assert_near((by_id["left_head"]["pos"] as Vector3).x, -h / 2, 0.003, "left strike x")
		assert_near((by_id["right_head"]["pos"] as Vector3).y, 0.85, 1e-4, "right strike y")
		assert_near((by_id["left_head"]["pos"] as Vector3).y, 0.85, 1e-4, "left strike y")


func test_bass_stands_on_its_cradle() -> void:
	if not _has():
		return
	for over in [{}, {"diameter": 32.0, "centre_height": 70.0}, {"diameter": 14.0, "centre_height": 100.0}]:
		var p := _with(over)
		var r: float = p["diameter"] * IN * 0.5
		var cy: float = p["centre_height"] * 0.01
		assert_near(_t().centre_y(p), cy, 1e-6, "centre_y %s" % over)
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := _t().build(p)
			var label := "%s %s" % [over, level]
			var low := MeshKit.aabb_of(n).position.y
			assert_true(low >= -0.001 and low <= 0.02, label + " stands on the floor: %.4f" % low)
			assert_near(_bounds_in(n, "Shell").get_center().y, cy, 0.002, label + " shell centre")
			var cradle := _bounds_in(n, "Cradle")
			assert_true(cradle.end.y <= cy - r * 0.5, label + " cradle cups the lower half: %.3f" % cradle.end.y)
			assert_true(cradle.position.y >= cy - r - 0.06, label + " cradle close under the shell: %.3f" % cradle.position.y)
			var stand := _bounds_in(n, "Stand")
			assert_true(stand.end.y <= cy - r, label + " stand under the shell: %.3f vs %.3f" % [stand.end.y, cy - r])
			n.free()


## Lug bodies (and in High their screws), as world-space vertex lists in
## `root`'s space: Normal draws each lug body as a capsule.
static func _lug_vertices(n: Node, xf: Transform3D, high: bool, out: PackedVector3Array) -> void:
	var lug := false
	if high:
		lug = str(n.get_meta("detail_part", "")) in ["lug_body", "lug_screw"]
	else:
		lug = n is MeshInstance3D and (n as MeshInstance3D).mesh is CapsuleMesh
	if lug and n is MeshInstance3D:
		var m: Mesh = (n as MeshInstance3D).mesh
		for s in m.get_surface_count():
			for v in (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				out.append(xf * v)
	for c in n.get_children():
		if c is Node3D:
			_lug_vertices(c, xf * (c as Node3D).transform, high, out)


## The cradle's arms and their pads (each 3 cm wide) stand in a lug-free band
## of the shell: no lug body comes within the arm's half-width of either arm.
func test_cradle_arms_clear_the_lugs() -> void:
	if not _has():
		return
	var half_width := 0.015 + 0.001
	for over in [{}, {"diameter": 14.0}, {"diameter": 32.0, "centre_height": 70.0}, {"depth": 12.0}, {"depth": 16.0}]:
		var p := _with(over)
		var h: float = p["depth"] * IN
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := _t().build(p)
			var shell := n.get_child(0) as Node3D
			var verts := PackedVector3Array()
			_lug_vertices(shell, shell.transform, level == "high", verts)
			var label := "%s %s" % [over, level]
			assert_true(verts.size() > 0, label + " has lugs")
			var nearest := INF
			for v in verts:
				for sx in [1.0, -1.0]:
					nearest = minf(nearest, absf(v.x - sx * (h * 0.5 - MarchingBass.ARM_IN)))
			assert_true(nearest >= half_width, label + " nearest lug %.1f mm from an arm" % (nearest * 1000.0))
			n.free()


func test_search_finds_the_marching_bass() -> void:
	if not _has():
		return
	for q in ["marching bass", "bass drum", "drumline"]:
		assert_true(CatalogPanel.matches(_t(), q), q)
