extends TestCase
## Marching tenors: quads, quints and sextets of single-headed cut-away drums
## on a tenor stand, in the drumline layout, right- or left-handed.

const IN := 0.0254
const SETS := ["quads", "small_quints", "large_quints", "sextets"]


func after_each() -> void:
	Detail.set_level("normal")


func _t() -> PartType:
	return PartRegistry.get_type("marching_tenors")


func _has() -> bool:
	assert_true(_t() != null, "marching_tenors is in the catalog")
	return _t() != null


func _with(over: Dictionary) -> Dictionary:
	return _t().defaults().merged(over, true)


## The node a drum entry is built as: "drum_1" → "Drum1", "spock_2" → "Spock2".
static func _node_name(id: String) -> String:
	return id.capitalize().replace(" ", "")


## A drum's "Shell" mesh vertices in its shell root's space (axis centred, head at +h/2).
static func _shell_vertices(drum: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var shell := drum.find_child("Shell", true, false) as MeshInstance3D
	if shell == null or shell.mesh == null:
		return out
	for s in shell.mesh.get_surface_count():
		var verts: PackedVector3Array = shell.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			out.append(shell.transform * v)
	return out


func test_drum_shell_can_leave_the_shell_out() -> void:
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var bare := DrumShell.build(10, 10, {"single": true, "shell": false})
		assert_true(bare.find_child("TopHead", true, false) != null, level + " keeps its head")
		assert_true(bare.find_child("Shell", true, false) == null, level + " has no shell")
		assert_true(bare.find_child("Interior", true, false) == null, level + " has no interior")
		bare.free()
		var whole := DrumShell.build(10, 10, {"single": true})
		assert_true(whole.find_child("Shell", true, false) != null, level + " draws its shell by default")
		whole.free()


func test_marching_tenors_entry() -> void:
	if not _has():
		return
	var t := _t()
	assert_eq(t.name, "Marching tenors")
	assert_eq(t.category, "drums")
	assert_eq(t.subcategory, "Marching")
	assert_true(t.is_floor())
	var set_def := t.param("set")
	assert_true(set_def != null, "set")
	if set_def != null:
		assert_eq(set_def.option_values(), SETS)
		assert_eq(set_def.default_value, "quads")
	var layout := t.param("layout")
	assert_true(layout != null and layout.default_value == "right" and layout.mirror == "swap_enum", "layout swaps when mirrored")
	var height := t.param("height")
	assert_true(height != null, "height")
	if height != null:
		assert_eq([height.min_value, height.max_value, height.default_value], [75.0, 100.0, 85.0])
	assert_eq(t.sockets(t.defaults()).filter(func(s: Socket) -> bool: return s.kind != Socket.HOOP).size(), 0, "no sockets but the hoops")
	var labels := {"quads": "Quad tenors 10/12/13/14 in", "small_quints": "Small quint tenors 6/8/10/12/13 in",
		"large_quints": "Large quint tenors 6/10/12/13/14 in", "sextets": "Sextet tenors 6/6/10/12/13/14 in"}
	for s in labels:
		assert_eq(t.parts_label(_with({"set": s}), "in"), labels[s])
	assert_eq(t.parts_label(t.defaults(), "cm"), "Quad tenors 25.4/30.5/33/35.6 cm")


func test_drums_follow_the_drumline_layout() -> void:
	if not _has():
		return
	var want := {
		"quads": {"drum_1": Vector2(0.150, -0.135), "drum_2": Vector2(-0.150, -0.135), "drum_3": Vector2(0.393, 0.061), "drum_4": Vector2(-0.413, 0.096)},
		"small_quints": {"drum_1": Vector2(0.124, -0.143), "spock": Vector2(0, 0.042)},
		"large_quints": {"spock": Vector2(0, 0.064)},
		"sextets": {"spock_1": Vector2(-0.086, 0.105), "spock_2": Vector2(0.086, 0.105)},
	}
	var counts := {"quads": 4, "small_quints": 5, "large_quints": 5, "sextets": 6}
	for s in SETS:
		var drums: Array = _t().drums(_with({"set": s}))
		assert_eq(drums.size(), counts[s], s + " drum count")
		var by_id := {}
		for d in drums:
			by_id[d["id"]] = d
			assert_near((d["pos"] as Vector3).y, 0.85, 1e-6, "%s %s head height" % [s, d["id"]])
		for id in want[s]:
			assert_true(by_id.has(id), "%s has %s" % [s, id])
			if by_id.has(id):
				var pos: Vector3 = by_id[id]["pos"]
				var at: Vector2 = want[s][id]
				assert_near(pos.x, at.x, 0.002, "%s %s x" % [s, id])
				assert_near(pos.z, at.y, 0.002, "%s %s z" % [s, id])


func test_no_two_drums_touch_and_the_frame_clears_them() -> void:
	if not _has():
		return
	for s in SETS:
		for lay in ["right", "left"]:
			var p := _with({"set": s, "layout": lay})
			var label := "%s %s" % [s, lay]
			var drums: Array = _t().drums(p)
			var posts: Array = _t().posts(p)
			assert_eq(posts.size(), drums.size(), label + " a post per drum")
			for i in drums.size():
				var a: Dictionary = drums[i]
				var ra: float = a["diameter"] * IN * 0.5
				for j in range(i + 1, drums.size()):
					var b: Dictionary = drums[j]
					var rb: float = b["diameter"] * IN * 0.5
					var gap := Vector2(a["pos"].x, a["pos"].z).distance_to(Vector2(b["pos"].x, b["pos"].z))
					assert_true(gap >= ra + rb + 0.02 - 1e-4, "%s: %s and %s touch (%.4f)" % [label, a["id"], b["id"], gap - ra - rb])
				for k in drums.size():
					if k == i or posts.size() != drums.size():
						continue
					var c: Dictionary = drums[k]
					var rc: float = c["diameter"] * IN * 0.5
					var post: Vector3 = posts[i]
					var d := Vector2(post.x, post.z).distance_to(Vector2(c["pos"].x, c["pos"].z))
					assert_true(d >= rc + 0.0095, "%s: %s's post hits %s (%.4f)" % [label, a["id"], c["id"], d - rc])
				var bottom: float = a["pos"].y - a["depth"] * IN
				assert_true(_t().hub_y(p) <= bottom - 0.05, "%s: hub under %s" % [label, a["id"]])
			for level in ["normal", "high"]:
				Detail.set_level(level)
				var n := _t().build(p)
				var low := MeshKit.aabb_of(n).position.y
				assert_true(low >= -0.001 and low <= 0.02, "%s %s stands on the floor: %.4f" % [label, level, low])
				n.free()
			Detail.set_level("normal")


func test_left_handed_layout_is_the_mirror() -> void:
	if not _has():
		return
	for s in SETS:
		var right: Array = _t().drums(_with({"set": s, "layout": "right"}))
		var left: Array = _t().drums(_with({"set": s, "layout": "left"}))
		var rp: Array = _t().posts(_with({"set": s, "layout": "right"}))
		var lp: Array = _t().posts(_with({"set": s, "layout": "left"}))
		assert_eq(left.size(), right.size(), s)
		for i in mini(left.size(), right.size()):
			var a: Vector3 = right[i]["pos"]
			assert_eq(left[i]["id"], right[i]["id"], s + " same order")
			assert_vec_near(left[i]["pos"], Vector3(-a.x, a.y, a.z), 1e-6, "%s %s mirrored" % [s, right[i]["id"]])
		for i in mini(lp.size(), rp.size()):
			var a: Vector3 = rp[i]
			assert_vec_near(lp[i], Vector3(-a.x, a.y, a.z), 1e-6, "%s post %d mirrored" % [s, i])


func test_strike_point_on_every_head() -> void:
	if not _has():
		return
	for s in SETS:
		var p := _with({"set": s})
		var drums: Array = _t().drums(p)
		var strikes := _t().strike_points(p)
		assert_eq(strikes.size(), drums.size(), s + " a strike point per drum")
		var ids := {}
		for i in mini(strikes.size(), drums.size()):
			ids[strikes[i]["id"]] = true
			assert_vec_near(strikes[i]["pos"], drums[i]["pos"], 1e-4, "%s %s at its head" % [s, drums[i]["id"]])
			assert_vec_near(strikes[i]["normal"], Vector3.UP, 1e-6, s + " faces up")
		assert_eq(ids.size(), strikes.size(), s + " unique ids")


func test_shells_are_cut_away_from_the_player() -> void:
	if not _has():
		return
	var h := 0.3
	assert_near(CutawayShell.bottom_y(h, 0.0), -h / 2 + 0.45 * h, 1e-6, "full cut facing out")
	assert_near(CutawayShell.bottom_y(h, PI), -h / 2, 1e-6, "full depth toward the player")
	for s in ["quads", "sextets"]:
		var p := _with({"set": s})
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := _t().build(p)
			for d in _t().drums(p):
				var label := "%s %s %s" % [s, level, d["id"]]
				var drum := n.find_child(_node_name(d["id"]), true, false) as Node3D
				assert_true(drum != null, label + " node")
				if drum == null:
					continue
				var depth: float = d["depth"] * IN
				var pos: Vector3 = d["pos"]
				var out := Vector3(pos.x, 0, pos.z - MarchingTenors.ARC_Z).normalized()
				var verts := _shell_vertices(drum)
				assert_true(verts.size() > 0, label + " has a shell mesh")
				var low_out := INF
				var low_in := INF
				for v in verts:
					var flat := Vector3(v.x, 0, v.z)
					if flat.length() < 1e-4:
						continue
					var c := flat.normalized().dot(out)
					if c >= cos(deg_to_rad(15.0)):
						low_out = minf(low_out, v.y)
					elif c <= -cos(deg_to_rad(15.0)):
						low_in = minf(low_in, v.y)
				assert_true(low_out >= -depth / 2 + 0.4 * depth, label + " cut away facing out: %.4f" % low_out)
				assert_near(low_in, -depth / 2, 0.001, label + " full depth toward the player")
			n.free()


## High detail shares each size's lug hardware between builds: every drum must
## still carry exactly the lugs the High drum builder would give it, in every
## hardware finish.
func test_high_drums_keep_the_drum_builders_lugs() -> void:
	if not _has():
		return
	Detail.set_level("high")
	for f in Materials.HARDWARE_FINISHES:
		var finish: String = f[0]
		var p := _with({"set": "sextets", "hardware": finish})
		var n := _t().build(p)
		var opts := DrumCommon.single_opts(p)
		opts["shell"] = false
		var shell_mat := Materials.drum(str(p["finish"]), DrumCommon.color_of(p))
		for d in _t().drums(p):
			var label := "%s %s" % [finish, d["id"]]
			var drum := n.find_child(_node_name(d["id"]), true, false) as Node3D
			assert_true(drum != null and drum.get_child_count() == 1, label + " node")
			if drum == null or drum.get_child_count() != 1:
				continue
			var body := drum.get_child(0) as Node3D
			var ref := DrumShell.build(d["diameter"], d["depth"], opts)
			ref.position = body.position
			var pos: Vector3 = d["pos"]
			CutawayShell.add(ref, d["diameter"], d["depth"], Vector3(pos.x, 0, pos.z - MarchingTenors.ARC_Z).normalized(), shell_mat)
			var bodies: Array[Node3D] = [body]
			var refs: Array[Node3D] = [ref]
			assert_eq(KitStats.triangles(bodies), KitStats.triangles(refs), label + " triangles")
			var got := MeshKit.aabb_of_node(body)
			var want := MeshKit.aabb_of_node(ref)
			assert_true(got.position.is_equal_approx(want.position) and got.size.is_equal_approx(want.size),
				label + " bounds %s vs %s" % [got, want])
			ref.free()
		n.free()


## The overlap guard sees each cut-away shell as the round drum it is: no
## shape centred on a drum's axis reaches further out than its hoop. A box
## round a round shell would refuse a stand set in clear air beside it.
func test_overlap_shapes_hug_the_round_shells() -> void:
	if not _has():
		return
	for s in SETS:
		for layout in ["right", "left"]:
			var p := _with({"set": s, "layout": layout})
			var shapes := ModelShapes.of(_t(), p)
			for d in _t().drums(p):
				var c: Vector3 = d["pos"]
				var r: float = d["diameter"] * IN * 0.5
				for sh in shapes:
					var at: Vector3 = sh["center"] if sh.has("center") else (sh["a"] + sh["b"]) * 0.5
					if Vector2(at.x - c.x, at.z - c.z).length() > 0.01:
						continue
					var reach: float = sh.get("radius", 0.0)
					if sh["type"] == "box":
						reach = Vector2(sh["half"].x, sh["half"].z).length()
					assert_true(reach <= r + 0.012, "%s %s %s: a %s shape reaches %.3f m from the axis, the shell %.3f" % [s, layout, d["id"], sh["type"], reach, r])


## The reviewer's case: a cymbal stand 5 cm off drum 3's shell, in clear air.
func test_a_stand_fits_in_clear_air_beside_a_drum() -> void:
	if not _has():
		return
	var p := _t().defaults()
	var d3: Dictionary = _t().drums(p).filter(func(d: Dictionary) -> bool: return d["id"] == "drum_3")[0]
	var r: float = d3["diameter"] * IN * 0.5
	var spot: Vector3 = d3["pos"] + Vector3(r + 0.05, 0, 0)
	var store := KitStore.new(KitBuilder.new().doc("Beside the tenors"))
	store.add_items([{"ref": "t", "type": "marching_tenors", "params": {}, "placement": {"kind": "floor", "x": 0.0, "z": 0.0, "rot_y": 0.0}}])
	var res := store.try_add([{"ref": "s", "type": "straight_cymbal_stand", "params": {}, "placement": {"kind": "floor", "x": spot.x, "z": spot.z, "rot_y": 0.0}}])
	assert_eq(res["reason"], "", "a stand at %s, 5 cm off drum 3" % spot)


## The shared lug meshes already carry tangents, and say so: the app's final
## merge must not make them again on every High rebuild.
func test_shared_lug_meshes_keep_their_tangents() -> void:
	if not _has():
		return
	Detail.set_level("high")
	var p := _with({"set": "sextets"})
	for d in _t().drums(p):
		var parts := MarchingTenors._lug_parts(d["diameter"], d["depth"], "chrome")
		assert_true(parts.size() > 0, "%s has lug parts" % d["id"])
		for part in parts:
			var m: Mesh = part[0]
			for sidx in m.get_surface_count():
				assert_true((m.surface_get_format(sidx) & Mesh.ARRAY_FORMAT_TANGENT) != 0, "%s surface %d has tangents" % [d["id"], sidx])
				assert_false(MeshMerge._needs_tangents(m, sidx), "%s surface %d is not given tangents again" % [d["id"], sidx])


func test_search_finds_the_tenors() -> void:
	if not _has():
		return
	for q in ["tenors", "tenor drums", "quads", "quints", "sextet", "spock", "drumline"]:
		assert_true(CatalogPanel.matches(_t(), q), q)
