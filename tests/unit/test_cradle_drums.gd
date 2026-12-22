extends TestCase
## The talking drum and the cuíca, each held in a U cradle that clamps onto a
## percussion post like a cowbell.

const IN := 0.0254


func after_each() -> void:
	Detail.set_level("normal")


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _has() -> bool:
	for id in ["talking_drum", "cuica"]:
		assert_true(_t(id) != null, id + " is in the catalog")
	return _t("talking_drum") != null and _t("cuica") != null


func _range(t: PartType, key: String) -> Array:
	var d := t.param(key)
	return [d.min_value, d.max_value, d.default_value] if d != null else []


func _p(id: String, over: Dictionary) -> Dictionary:
	return _t(id).defaults().merged(over, true)


## Exact bounds of the vertices under the first node called `node_name`
## (the whole model when empty), in `root`'s space, leaving out any node
## called `skip`.
static func _verts_in(root: Node3D, node_name := "", skip := "") -> AABB:
	var n: Node3D = root if node_name == "" else root.find_child(node_name, true, false) as Node3D
	if n == null:
		return AABB(Vector3(INF, INF, INF), Vector3.ZERO)
	var xf := Transform3D.IDENTITY
	var up := n
	while up != null and up != root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	var acc := {"box": AABB(), "has": false}
	_walk(n, xf, acc, skip)
	return acc["box"]


static func _walk(n: Node, xf: Transform3D, acc: Dictionary, skip: String) -> void:
	if skip != "" and n.name == skip:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w := xf * v
				if acc["has"]:
					acc["box"] = (acc["box"] as AABB).expand(w)
				else:
					acc["box"] = AABB(w, Vector3.ZERO)
					acc["has"] = true
	for c in n.get_children():
		if c is Node3D:
			_walk(c, xf * (c as Node3D).transform, acc, skip)


## Every vertex under the node called `node_name`, in `root`'s space.
static func _points_in(root: Node3D, node_name: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := root.find_child(node_name, true, false) as Node3D
	if n == null:
		return out
	var xf := Transform3D.IDENTITY
	var up := n
	while up != null and up != root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	_collect(n, xf, out)
	return out


static func _collect(n: Node, xf: Transform3D, out: PackedVector3Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				out.append(xf * v)
	for c in n.get_children():
		if c is Node3D:
			_collect(c, xf * (c as Node3D).transform, out)


static func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _first_mesh(c)
		if m != null:
			return m
	return null


func _strike(t: PartType, p: Dictionary, sid: String) -> Dictionary:
	for s in t.strike_points(p):
		if s["id"] == sid:
			return s
	return {}


func test_talking_drum_entry() -> void:
	if not _has():
		return
	var t := _t("talking_drum")
	assert_eq(t.name, "Talking drum")
	assert_eq(t.subcategory, "World drums")
	assert_eq(Array(t.mounts_on), [Socket.PERCUSSION_POST])
	assert_eq(t.default_holder, "percussion_stand")
	assert_eq(t.holder_params, {"height": 80.0})
	assert_eq(_range(t, "diameter"), [4.0, 8.0, 5.0])
	assert_eq(_range(t, "length"), [9.0, 16.0, 10.0])
	assert_eq(t.param("top_head").default_value, "skin")
	var p := t.defaults()
	var r := 5.0 * IN * 0.5
	var cy := WorldCommon.cradle_centre_y(TalkingDrum.WAIST * r)
	var right := _strike(t, p, "right_head")
	var left := _strike(t, p, "left_head")
	assert_true(not right.is_empty() and (right["pos"] as Vector3).distance_to(Vector3(5.0 * IN + 0.004, cy, 0)) < 1e-6, "right head strike: %s" % [right])
	assert_true(not left.is_empty() and (left["pos"] as Vector3).distance_to(Vector3(-(5.0 * IN + 0.004), cy, 0)) < 1e-6, "left head strike: %s" % [left])
	if not right.is_empty() and not left.is_empty():
		assert_eq(right["normal"], Vector3.RIGHT)
		assert_eq(left["normal"], Vector3.LEFT)
		assert_near(right["ring"], r * 0.3, 1e-6)
	assert_eq(t.parts_label(p, "in"), "Talking drum (tama) 5 × 10 in")


func test_cuica_entry() -> void:
	if not _has():
		return
	var t := _t("cuica")
	assert_eq(t.name, "Cuíca")
	assert_eq(t.subcategory, "World drums")
	assert_eq(Array(t.mounts_on), [Socket.PERCUSSION_POST])
	assert_eq(t.default_holder, "percussion_stand")
	assert_eq(t.holder_params, {"height": 80.0})
	assert_eq(_range(t, "diameter"), [6.0, 10.0, 8.0])
	assert_eq(_range(t, "depth"), [9.0, 12.0, 10.0])
	assert_eq(t.param("hardware").default_value, "brushed")
	assert_eq(t.param("top_head").default_value, "skin")
	var p := t.defaults()
	var cy := WorldCommon.cradle_centre_y(8.0 * IN * 0.5)
	var s := _strike(t, p, "head")
	assert_true(not s.is_empty() and (s["pos"] as Vector3).distance_to(Vector3(0, cy, 10.0 * IN * 0.5)) < 1e-6, "head strike: %s" % [s])
	if not s.is_empty():
		assert_eq(s["normal"], Vector3.BACK)
	assert_eq(t.parts_label(p, "in"), "Cuíca 8 × 10 in")


func test_talking_drum_type_by_size() -> void:
	if not _has():
		return
	var t := _t("talking_drum") as TalkingDrum
	assert_eq(t.kind(_p("talking_drum", {"diameter": 5.0, "length": 10.0})), "tama")
	assert_eq(t.kind(_p("talking_drum", {"diameter": 6.0, "length": 12.0})), "tama")
	assert_eq(t.kind(_p("talking_drum", {"diameter": 7.0, "length": 15.0})), "dondo")
	assert_eq(t.kind(_p("talking_drum", {"diameter": 6.0, "length": 12.5})), "dondo")
	assert_eq(t.parts_label(_p("talking_drum", {"diameter": 7.0, "length": 15.0}), "in"), "Talking drum (dondo) 7 × 15 in")


func test_hourglass_and_cords() -> void:
	if not _has():
		return
	var t := _t("talking_drum") as TalkingDrum
	for size in [[4.0, 9.0], [8.0, 16.0]]:
		var p := _p("talking_drum", {"diameter": size[0], "length": size[1]})
		var r: float = size[0] * IN * 0.5
		var half: float = size[1] * IN * 0.5 + 0.004
		var cy := WorldCommon.cradle_centre_y(TalkingDrum.WAIST * r)
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var label := "%s %s" % [size, level]
			var n := t.build(p)
			# The body's middle: the vertices nearest x = 0 lie at 0.55 r from the axis.
			var waist := INF
			for v in _points_in(n, "Body"):
				if absf(v.x) < 0.004:
					waist = minf(waist, Vector2(v.y - cy, v.z).length())
			assert_near(waist, TalkingDrum.WAIST * r, 0.002, label + ": the waist")
			var rh := _verts_in(n, "RightHead")
			var lh := _verts_in(n, "LeftHead")
			assert_near(rh.get_center().x, half, 0.003, label + ": right head at +(L/2 + 4 mm): %s" % rh)
			assert_near(lh.get_center().x, -half, 0.003, label + ": left head at -(L/2 + 4 mm): %s" % lh)
			var cords := n.find_child("Cords", true, false)
			var cm := _first_mesh(cords) if cords != null else null
			assert_true(cm != null, label + ": cords")
			if cm != null:
				assert_near(float(cm.mesh.get_meta("lathe_radius", 0.0)), r + 0.0012, 1e-5, label + ": the cords look round to the overlap guard")
				var cb := _verts_in(n, "Cords")
				assert_true(cb.position.x <= -half + 0.002 and cb.end.x >= half - 0.002, label + ": the cords span the heads: %s" % cb)
			n.free()


func test_cuica_stick_inside() -> void:
	if not _has():
		return
	var t := _t("cuica")
	var p := t.defaults()
	var h := 10.0 * IN
	var cy := WorldCommon.cradle_centre_y(8.0 * IN * 0.5)
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n := t.build(p)
		var pts := _points_in(n, "Stick")
		assert_true(pts.size() > 0, level + ": a stick")
		var far := 0.0
		var zmin := INF
		var zmax := -INF
		for v in pts:
			far = maxf(far, Vector2(v.x, v.y - cy).length())
			zmin = minf(zmin, v.z)
			zmax = maxf(zmax, v.z)
		assert_true(far < 0.01, level + ": the stick lies along the axis (%.4f)" % far)
		assert_true(zmax <= h * 0.5 + 0.003, level + ": it starts at the head (%.4f)" % zmax)
		assert_near(zmax - zmin, 0.7 * h, 0.003, level + ": it runs back 0.7 h")
		n.free()


func test_cradle_drums_come_on_a_percussion_stand() -> void:
	if not _has():
		return
	for id in ["talking_drum", "cuica"]:
		var plan := PlanAdd.plan(KitDoc.new_doc(), id, "", Vector2.ZERO)
		var specs: Array = plan.get("specs", [])
		assert_eq(specs.size(), 2, id + ": a stand and the drum")
		if specs.size() != 2:
			continue
		assert_eq(specs[0]["type"], "percussion_stand", id)
		assert_eq(specs[0]["params"], {"height": 80.0}, id + ": at 80 cm")
		assert_eq(specs[1]["type"], id)
		assert_eq(specs[1]["placement"]["socket"], "post", id + ": on the post")
		assert_eq(KitStore.new().try_add(specs)["reason"], "", id + ": the guard lets it in")
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := _t(id).build(_t(id).defaults())
			# Every point of the drum at or below the clamp's top is more than 3 cm from the post.
			var worst := INF
			for c in n.get_children():
				if c.name != "Cradle" and c is Node3D:
					for v in _points_in(n, c.name):
						if v.y <= PercussionAccessory.CLAMP_TOP:
							worst = minf(worst, Vector2(v.x, v.z).length())
			assert_true(worst > 0.03, "%s %s: the drum clears the clamp and post (nearest low point %.4f m from the post)" % [id, level, worst])
			n.free()


func test_search_finds_the_cradle_drums() -> void:
	if not _has():
		return
	for q in ["talking drum", "tama", "dondo", "dundun"]:
		assert_true(CatalogPanel.matches(_t("talking_drum"), q), q)
	for q in ["cuica", "cuíca", "friction drum"]:
		assert_true(CatalogPanel.matches(_t("cuica"), q), q)
