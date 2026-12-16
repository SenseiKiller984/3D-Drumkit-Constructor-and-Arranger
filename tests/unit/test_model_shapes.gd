extends TestCase

const TOL := 0.001
const PER_MESH := 16


## Every bar, leg, clamp and bracket that is drawn lies inside the piece's
## collision shapes, at its smallest, default and largest sizes.
func test_shapes_cover_every_part_of_the_model() -> void:
	for t in PartRegistry.all():
		if t.background:
			continue
		for set in KitStats.param_sets(t):
			var shapes := ModelShapes.of(t, set[1])
			assert_true(shapes.size() > 0, "%s (%s) has shapes" % [t.id, set[0]])
			var root := Detail.build_normal(t, set[1])
			var pts: Array = []
			_sample(root, root.transform, pts)
			root.free()
			var worst := 0.0
			var where := ""
			for e in pts:
				var d := _outside(shapes, e[0])
				if d > worst:
					worst = d
					where = e[1]
			assert_true(worst <= TOL, "%s (%s): %s sticks out of its shapes by %.1f mm" % [t.id, set[0], where, worst * 1000.0])


func test_shapes_are_kept_per_size() -> void:
	var t := PartRegistry.get_type("floor_tom")
	var a := ModelShapes.of(t, t.defaults())
	assert_true(ModelShapes.of(t, t.defaults()) == a, "same sizes give the same shapes")
	var big := t.defaults()
	big["diameter"] = 18.0
	assert_false(ModelShapes.of(t, big) == a, "a bigger drum gets its own shapes")


func _sample(n: Node, xf: Transform3D, out: Array) -> void:
	if n is Node3D and not (n as Node3D).visible:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var m: Mesh = (n as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var vs: PackedVector3Array = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			var step := maxi(1, vs.size() / PER_MESH)
			for i in range(0, vs.size(), step):
				out.append([xf * vs[i], "%s (%s)" % [n.name, m.get_class()]])
	for c in n.get_children():
		if c is Node3D:
			_sample(c, xf * (c as Node3D).transform, out)


## How far `p` lies outside every shape (0 when inside one).
func _outside(shapes: Array, p: Vector3) -> float:
	var best := INF
	for s in shapes:
		var d := 0.0
		match s["type"]:
			"capsule":
				var a: Vector3 = s["a"]
				var ab: Vector3 = (s["b"] as Vector3) - a
				var t := 0.0 if ab.length_squared() < 1e-12 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				d = p.distance_to(a + ab * t) - float(s["radius"])
			"cylinder":
				var v: Vector3 = p - (s["center"] as Vector3)
				var ax: Vector3 = s["axis"]
				var along := v.dot(ax)
				var dr := maxf(0.0, (v - ax * along).length() - float(s["radius"]))
				var da := maxf(0.0, absf(along) - float(s["half_height"]))
				d = sqrt(dr * dr + da * da)
			"box":
				var v: Vector3 = p - (s["center"] as Vector3)
				var half: Vector3 = s["half"]
				var out := Vector3.ZERO
				for i in 3:
					out[i] = maxf(0.0, absf(v.dot(s["axes"][i])) - half[i])
				d = out.length()
		best = minf(best, d)
		if best <= 0.0:
			return 0.0
	return maxf(best, 0.0)
