extends TestCase
## Brazilian samba drums: the surdo on its three legs, the repinique (a
## marching snare's build without snares) and the caixa (a snare whose wires
## can lie on the batter head). The snare and marching snare they reuse must
## draw exactly as before.

const IN := 0.0254
## [mesh count, triangles, aabb position, aabb size, sum of every vertex]
## at defaults, recorded from the code before this change.
const BEFORE := {
	"snare_drum:normal": [35, 6892, Vector3(-0.1831, -0.07485, -0.1831), Vector3(0.3662, 0.1497, 0.3662), Vector3(4.572132, -1.2248906, 8.276899)],
	"snare_drum:high": [196, 21194, Vector3(-0.18250017, -0.07595, -0.18257505), Vector3(0.36510018, 0.15079999, 0.3651501), Vector3(-19.89225, -122.12424, 152.52177)],
	"marching_snare:normal": [101, 8980, Vector3(-0.1873668, -0.1724, -0.1873668), Vector3(0.37473357, 0.34480003, 0.3747336), Vector3(-4.4377337, -109.06188, 15.232443)],
	"marching_snare:high": [260, 39864, Vector3(-0.1881668, -0.1724, -0.1881668), Vector3(0.3763336, 0.3448, 0.3763336), Vector3(78.25073, -378.8539, -97.23251)],
}


func after_each() -> void:
	Detail.set_level("normal")


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _has() -> bool:
	for id in ["surdo", "repinique", "caixa"]:
		assert_true(_t(id) != null, id + " is in the catalog")
	return _t("surdo") != null and _t("repinique") != null and _t("caixa") != null


## Exact bounds of the vertices under the first node called `node_name`
## (the whole model when empty), in `root`'s space.
static func _verts_in(root: Node3D, node_name := "") -> AABB:
	var n: Node3D = root if node_name == "" else root.find_child(node_name, true, false) as Node3D
	if n == null:
		return AABB(Vector3(INF, INF, INF), Vector3.ZERO)
	return _verts_of(root, n)


static func _verts_of(root: Node3D, n: Node3D) -> AABB:
	var xf := Transform3D.IDENTITY
	var up := n
	while up != null and up != root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	var acc := {"box": AABB(), "has": false, "sum": Vector3.ZERO}
	_walk(n, xf, acc)
	return acc["box"]


static func _walk(n: Node, xf: Transform3D, acc: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w := xf * v
				acc["sum"] += w
				if acc["has"]:
					acc["box"] = (acc["box"] as AABB).expand(w)
				else:
					acc["box"] = AABB(w, Vector3.ZERO)
					acc["has"] = true
	for c in n.get_children():
		if c is Node3D:
			_walk(c, xf * (c as Node3D).transform, acc)


static func _vertex_sum(root: Node3D) -> Vector3:
	var acc := {"box": AABB(), "has": false, "sum": Vector3.ZERO}
	_walk(root, Transform3D.IDENTITY, acc)
	return acc["sum"]


static func _tagged(n: Node, tag: String, out: Array) -> void:
	if n is Node3D and n.get_meta("detail_part", "") == tag:
		out.append(n)
	for c in n.get_children():
		_tagged(c, tag, out)


func _range(t: PartType, key: String) -> Array:
	var d := t.param(key)
	return [d.min_value, d.max_value, d.default_value] if d != null else []


func test_surdo_entry() -> void:
	if not _has():
		return
	var t := _t("surdo")
	assert_eq(t.name, "Surdo")
	assert_eq(t.subcategory, "World drums")
	assert_true(t.is_floor(), "stands on its legs")
	assert_eq(_range(t, "diameter"), [14.0, 24.0, 18.0])
	assert_eq(_range(t, "depth"), [16.0, 24.0, 20.0])
	assert_eq(_range(t, "head_height"), [55.0, 90.0, 70.0])
	var shell := t.param("shell")
	assert_true(shell != null and Array(shell.option_values()) == ["aluminium", "steel", "wood"] and shell.default_value == "aluminium", "shell")
	assert_eq(t.param("top_head").default_value, "coated")
	assert_eq(t.param("bottom_head").default_value, "coated")
	assert_eq(t.parts_label(t.defaults(), "in"), "Surdo 18 × 20 in")
	assert_eq([Surdo.rod_count(16.0), Surdo.rod_count(18.0), Surdo.rod_count(22.0)], [8, 10, 12])


func test_repinique_entry() -> void:
	if not _has():
		return
	var t := _t("repinique")
	assert_eq(t.name, "Repinique")
	assert_eq(t.subcategory, "World drums")
	assert_eq(t.mounts_on, PackedStringArray([Socket.SNARE_BASKET]))
	assert_eq(t.default_holder, "snare_stand")
	assert_eq(t.holder_params, {"height": 45.0, "basket": 12.0})
	assert_eq(_range(t, "diameter"), [10.0, 12.0, 12.0])
	assert_eq(_range(t, "depth"), [10.0, 14.0, 12.0])
	assert_eq(t.param("shell").default_value, "aluminium")
	assert_eq(t.param("top_head").default_value, "clear")
	assert_eq(t.param("top_head").label, "Batter head")
	assert_eq(t.parts_label(t.defaults(), "in"), "Repinique 12 × 12 in")


func test_caixa_entry() -> void:
	if not _has():
		return
	var t := _t("caixa")
	assert_eq(t.name, "Caixa")
	assert_eq(t.subcategory, "World drums")
	assert_eq(t.mounts_on, PackedStringArray([Socket.SNARE_BASKET]))
	assert_eq(t.default_holder, "snare_stand")
	assert_eq(_range(t, "diameter"), [12.0, 14.0, 14.0])
	assert_eq(_range(t, "depth"), [4.0, 8.0, 6.0])
	assert_eq(t.param("shell").default_value, "aluminium")
	var wires := t.param("wires")
	assert_true(wires != null and Array(wires.option_values()) == ["top", "bottom"] and wires.default_value == "top", "wires on top by default")
	assert_eq(t.parts_label(t.defaults(), "in"), "Caixa 14 × 6 in")


func test_surdo_on_its_legs() -> void:
	if not _has():
		return
	var t := _t("surdo") as Surdo
	for size in [[14.0, 16.0], [24.0, 24.0]]:
		var p := t.defaults().merged({"diameter": size[0], "depth": size[1]}, true)
		var bh := t.batter_height(p)
		var s: Dictionary = t.strike_points(p)[0]
		assert_true((s["pos"] as Vector3).distance_to(Vector3(0, bh, 0)) < 1e-6, "%s: strike at the batter" % [size])
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := t.build(p)
			var label := "%s %s" % [size, level]
			var rods := n.find_child("Rods", true, false)
			assert_true(rods != null and rods.get_child_count() == Surdo.rod_count(size[0]), label + ": rods")
			var head := _verts_in(n, "TopHead")
			assert_near(head.get_center().y, bh + 0.0012, 0.0005, label + ": batter head 1.2 mm above the shell edge, as on every drum")
			var all := _verts_in(n)
			assert_true(all.position.y >= -0.001 and all.position.y <= 0.02, label + ": on the floor: %s" % all.position.y)
			n.free()
	var low := t.defaults().merged({"diameter": 24.0, "depth": 24.0, "head_height": 55.0}, true)
	assert_near(t.batter_height(low), 0.6096 + 0.02 + 0.03, 1e-6, "a deep surdo stands on its legs above its bottom hoop")


func test_repinique_has_no_snares() -> void:
	if not _has():
		return
	var t := _t("repinique")
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n := t.build(t.defaults())
		for name in ["TallHoopTop", "TallHoopBottom", "TubeLugs"]:
			assert_true(n.find_child(name, true, false) != null, level + ": " + name)
		var lugs := n.find_child("TubeLugs", true, false)
		assert_true(lugs != null and lugs.get_child_count() == 20, level + ": 2 × 10 lugs")
		assert_true(n.find_child("CableSnares", true, false) == null, level + ": no cable snares")
		assert_true(n.find_child("Strainer", true, false) == null, level + ": no strainer")
		n.free()


func test_caixa_wires_top_or_bottom() -> void:
	if not _has():
		return
	var t := _t("caixa")
	for size in [[12.0, 4.0], [14.0, 8.0]]:
		var h: float = size[1] * IN
		for wires in ["top", "bottom"]:
			var p := t.defaults().merged({"diameter": size[0], "depth": size[1], "wires": wires}, true)
			for level in ["normal", "high"]:
				Detail.set_level(level)
				var n := t.build(p)
				var label := "%s %s %s" % [size, wires, level]
				var found := []
				_tagged(n, "snare_wire", found)
				assert_true(found.size() > 0, label + ": wires")
				for w in found:
					var b := _verts_of(n, w)
					if wires == "top":
						assert_true(b.position.y >= h / 2 and b.end.y <= h / 2 + 0.01, label + ": on the batter head: %s" % b)
					else:
						assert_true(b.position.y >= -h / 2 - 0.01 and b.end.y <= -h / 2, label + ": under the bottom head: %s" % b)
				n.free()
	var snare := _t("snare_drum")
	var sh := 5.5 * IN
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n := snare.build(snare.defaults())
		var found := []
		_tagged(n, "snare_wire", found)
		assert_true(found.size() > 0, level + ": a snare drum has wires")
		for w in found:
			var b := _verts_of(n, w)
			assert_true(b.end.y <= -sh / 2, level + ": a snare drum's wires stay underneath: %s" % b)
		n.free()


func test_snare_and_marching_snare_unchanged() -> void:
	for id in ["snare_drum", "marching_snare"]:
		var t := _t(id)
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := t.build(t.defaults())
			var roots: Array[Node3D] = [n]
			var want: Array = BEFORE["%s:%s" % [id, level]]
			var label := "%s %s" % [id, level]
			assert_eq(KitStats.mesh_count(roots), want[0], label + ": meshes")
			assert_eq(KitStats.triangles(roots), want[1], label + ": triangles")
			var b := MeshKit.aabb_of(n)
			assert_true(b.position.distance_to(want[2]) < 1e-5 and b.size.distance_to(want[3]) < 1e-5, label + ": bounds %s" % b)
			assert_true(_vertex_sum(n).distance_to(want[4]) < 1e-3, label + ": every vertex where it was: %s" % _vertex_sum(n))
			n.free()


func test_search_finds_the_samba_drums() -> void:
	if not _has():
		return
	for row in [["surdo", "surdo"], ["repinique", "repique"], ["repinique", "repinique"], ["caixa", "caixa"], ["surdo", "batucada"]]:
		assert_true(CatalogPanel.matches(_t(row[0]), row[1]), "'%s' finds %s" % [row[1], row[0]])
	for id in ["surdo", "repinique", "caixa"]:
		assert_true(CatalogPanel.matches(_t(id), "samba"), "'samba' finds " + id)
