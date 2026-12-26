extends TestCase
## Checks every registered part type against the catalog rules.


func _param_sets(t: PartType) -> Array:
	var lo := {}
	var hi := {}
	for d in t.params:
		match d.kind:
			"number":
				lo[d.key] = d.min_value
				hi[d.key] = d.max_value
			"enum":
				lo[d.key] = d.options[0][0]
				hi[d.key] = d.options[-1][0]
			"bool":
				lo[d.key] = false
				hi[d.key] = true
			_:
				lo[d.key] = d.default_value
				hi[d.key] = d.default_value
	return [["defaults", t.defaults()], ["min", lo], ["max", hi]]


func _finite(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)


func test_defaults_in_range() -> void:
	for t in PartRegistry.all():
		for d in t.params:
			if d.kind == "number":
				assert_true(d.min_value < d.max_value, "%s.%s range" % [t.id, d.key])
				assert_true(d.in_range(d.default_value), "%s.%s default" % [t.id, d.key])
			elif d.kind == "enum":
				assert_true(d.option_values().has(d.default_value), "%s.%s default option" % [t.id, d.key])
			if d.mirror.begins_with("pair:"):
				assert_true(t.param(d.mirror.substr(5)) != null, "%s.%s pair partner" % [t.id, d.key])


func test_builds_are_finite_and_sane() -> void:
	for t in PartRegistry.all():
		for set in _param_sets(t):
			var n := t.build(set[1])
			var b := MeshKit.aabb_of(n)
			var label := "%s (%s)" % [t.id, set[0]]
			# A stage piece is as big as a stage needs: a 1:4 ramp up to a 2 m
			# deck runs 8 m, and the tallest truss tower stands 10 m.
			var most := 10.0 if t.category == "stage" else 5.0
			var bound := Vector3(most, most, most)
			var p: Dictionary = set[1]
			if t.id == "chain_hoist":
				# As big as its body and its chain, which rises as far as the
				# hall's ceiling, or leans to a tower's sleeve block, its end
				# where chain_x, _y and _z say (ChainHoist.chain_to).
				bound = ChainHoist.BODY + ChainHoist.chain_to(p).abs() + Vector3.ONE * ChainHoist.CHAIN_R * 2.0
			elif t.id == "roof_canopy":
				# As wide and deep as it is set (its 2 cm roof's eaves a hair
				# past the depth, tilted 10°), and as tall as its ridge.
				var pitch := deg_to_rad(10.0)
				bound = Vector3(p["width"], float(p["clear"]) + 0.29 + float(p["depth"]) * 0.5 * tan(pitch) + 0.02 * cos(pitch),
					float(p["depth"]) + 0.04 * sin(pitch))
			elif t.id == "scrim_wall":
				# As wide as it is set, as long as its drop, 1 cm thick.
				bound = Vector3(p["width"], p["drop"], 0.01)
			# Up to its bound and no further, but for float noise: the
			# tallest tower is exactly 10 m.
			var over := func(v: float, most_v: float) -> bool: return v > most_v + 1e-5
			assert_true(b.size.length() > 0.001, label + " is empty")
			assert_false(over.call(b.size.x, bound.x) or over.call(b.size.y, bound.y) or over.call(b.size.z, bound.z), label + " is over %s m: %s" % [bound, b.size])
			assert_true(_finite(b.position) and _finite(b.size), label + " not finite")
			n.free()


func test_sockets_strikes_and_shapes_are_finite() -> void:
	for t in PartRegistry.all():
		for set in _param_sets(t):
			var p: Dictionary = set[1]
			var label := "%s (%s)" % [t.id, set[0]]
			var ids := {}
			for s in t.sockets(p):
				ids[s.id] = true
				assert_true(Socket.KINDS.has(s.kind), label + " socket kind " + s.kind)
				for along in [0.0, 0.5, 1.0]:
					var pose := s.pose(along)
					assert_true(_finite(pose.origin) and _finite(pose.basis.y), label + " socket " + s.id)
			for s in t.sockets(p):
				if s.mirror_id != "":
					assert_true(ids.has(s.mirror_id), label + " mirror of " + s.id)
			for sp in t.strike_points(p):
				assert_true(_finite(sp["pos"]) and ["hand", "foot"].has(sp["limb"]), label + " strike " + str(sp.get("id")))


func test_sockets_lie_on_the_centre_plane_or_have_a_mirror() -> void:
	for t in PartRegistry.all():
		var p := t.defaults()
		for s in t.sockets(p):
			if s.mirror_id != "":
				continue
			var on_plane := true
			if s.kind == Socket.HOOP:
				# A ring on the plane mirrors onto itself though its points are off it.
				var pose := s.pose(0)
				on_plane = absf(pose.origin.x - pose.basis.z.x * s.radius) < 1e-5 and absf(pose.basis.y.x) < 1e-5
			elif s.is_tube():
				for pt in s.points():
					on_plane = on_plane and absf(pt.x) < 1e-5
			else:
				on_plane = absf(s.pose(0).origin.x) < 1e-5 and absf(s.pose(0).basis.y.x) < 1e-5
			assert_true(on_plane, "%s socket %s is off the centre plane without a mirror pair" % [t.id, s.id])


func test_labels_kinds_and_holders() -> void:
	for t in PartRegistry.all():
		assert_true(t.name != "" and t.parts_label(t.defaults(), "in") != "" and t.parts_label(t.defaults(), "cm") != "", t.id + " label")
		assert_true(PartRegistry.CATEGORY_ORDER.has(t.category), t.id + " category")
		assert_true(t.mounts_on.size() > 0, t.id + " mounts_on")
		for k in t.mounts_on:
			assert_true(k == "floor" or Socket.KINDS.has(k) or RoomPieces.MOUNT_KINDS.has(k), t.id + " mounts_on " + k)
		if t.default_holder != "":
			var h := PartRegistry.get_type(t.default_holder)
			assert_true(h != null, t.id + " holder exists")
			if h != null:
				assert_true(h.sockets(h.defaults()).any(func(s): return t.mounts_on.has(s.kind)), t.id + " fits its holder")


func _placed_doc(t: PartType) -> Dictionary:
	var d := KitDoc.new_doc()
	d["items"].append({"id": "seat", "type": "throne", "params": {}, "placement": KitDoc.floor_placement(0, 0.6), "locked": false})
	if t.is_floor():
		d["items"].append({"id": "x", "type": t.id, "params": t.defaults(), "placement": KitDoc.floor_placement(0.4, 0.2, 30), "locked": false})
		return d
	# Room pieces, in a practice room with the walls on.
	var room_spot := {
		"wall": KitDoc.surface_placement("left", 1.0, 1.4),
		"ceiling": KitDoc.surface_placement("ceiling", 1.5, 2.0),
		"corner": KitDoc.corner_placement("back_left"),
	}
	for k in t.mounts_on:
		if room_spot.has(k):
			d["environment"]["room"]["enabled"] = true
			d["items"].append({"id": "x", "type": t.id, "params": t.defaults(), "placement": room_spot[k], "locked": false})
			return d
	var h := PartRegistry.get_type(t.default_holder)
	if h == null:
		return {}
	for s in h.sockets(h.defaults()):
		if t.mounts_on.has(s.kind):
			d["items"].append({"id": "h", "type": h.id, "params": h.defaults(), "placement": KitDoc.floor_placement(0.4, 0.2, 30), "locked": false})
			d["items"].append({"id": "x", "type": t.id, "params": t.defaults(), "placement": KitDoc.mount_placement("h", s.id, 0.5, 20), "locked": false})
			return d
	return {}


func _world_points(doc: Dictionary, id: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var it := KitDoc.find_item(doc, id)
	var t := PartRegistry.get_type(it["type"])
	var xf: Transform3D = KitWorld.compute(doc)["xforms"][id]
	for s in t.sockets(it["params"]):
		for along in ([0.0, 0.5, 1.0] if s.is_tube() else [0.0]):
			out.append((xf * s.pose(along)).origin)
	for sp in t.strike_points(it["params"]):
		out.append(xf * (sp["pos"] as Vector3))
	return out


## A stage piece is the setting's, not the kit's: a mirror leaves it, and
## its every point, where it is.
func test_mirror_reflects_every_socket_and_strike_point() -> void:
	for t in PartRegistry.all():
		var d := _placed_doc(t)
		if d.is_empty():
			continue
		var before := _world_points(d, "x")
		var after := _world_points(KitMirror.mirrored(d), "x")
		assert_eq(before.size(), after.size(), t.id)
		var stays := Setting.is_stage_type(t.id)
		for p in before:
			var want := p if stays else Vector3(-p.x, p.y, p.z)
			var best := INF
			for q in after:
				best = minf(best, q.distance_to(want))
			assert_true(best < 0.001, "%s: point %s has no mirror image (off by %s m)" % [t.id, p, best])
