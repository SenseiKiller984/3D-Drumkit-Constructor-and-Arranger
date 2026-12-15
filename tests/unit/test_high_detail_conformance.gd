extends TestCase
## High detail must not move anything: same bounds (within 2 cm), same
## attachment data, same planning results.


func _build(t: PartType, p: Dictionary, level: String) -> Node3D:
	Detail.set_level(level)
	return t.build(p)


func test_high_builds_are_finite() -> void:
	for t in PartRegistry.all():
		for set in KitStats.param_sets(t):
			var n := _build(t, set[1], "high")
			var b := MeshKit.aabb_of(n)
			var label := "%s (%s)" % [t.id, set[0]]
			assert_true(b.size.length() > 0.001 and is_finite(b.size.x) and is_finite(b.position.y), label)
			n.free()


func test_high_bounds_within_2cm_of_normal() -> void:
	for t in PartRegistry.all():
		for set in KitStats.param_sets(t):
			var a := _build(t, set[1], "normal")
			var b := _build(t, set[1], "high")
			var na := MeshKit.aabb_of(a)
			var hb := MeshKit.aabb_of(b)
			var label := "%s (%s)" % [t.id, set[0]]
			for axis in 3:
				assert_true(absf(hb.position[axis] - na.position[axis]) <= 0.02, "%s min %d: %.3f vs %.3f" % [label, axis, hb.position[axis], na.position[axis]])
				assert_true(absf(hb.end[axis] - na.end[axis]) <= 0.02, "%s max %d: %.3f vs %.3f" % [label, axis, hb.end[axis], na.end[axis]])
			a.free()
			b.free()


func _attachment(t: PartType, p: Dictionary) -> String:
	var parts := PackedStringArray()
	for s in t.sockets(p):
		parts.append("%s %s" % [s.id, s.pose(0.5)])
	parts.append(str(t.strike_points(p)))
	parts.append(str(t.collision_shapes(p)))
	parts.append(str(t.mount_offset(p)))
	parts.append(t.parts_label(p, "in"))
	return "\n".join(parts)


func test_attachment_data_ignores_detail() -> void:
	for t in PartRegistry.all():
		for set in KitStats.param_sets(t):
			Detail.set_level("normal")
			var a := _attachment(t, set[1])
			Detail.set_level("high")
			assert_eq(_attachment(t, set[1]), a, "%s (%s)" % [t.id, set[0]])


func _planning(doc: Dictionary) -> String:
	var world := KitWorld.compute(doc)
	return "\n".join([str(KitWarnings.compute(doc, world)), str(PartsList.rows(doc)), str(Reach.check(doc, world)), str(Footprint.compute(doc, world))])


func test_starter_planning_ignores_detail() -> void:
	for kit in StarterKits.names():
		var doc := StarterKits.build(kit)
		Detail.set_level("normal")
		var a := _planning(doc)
		Detail.set_level("high")
		assert_eq(_planning(doc), a, kit)


func _overlays_on(n: Node) -> bool:
	var meshes := n.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		if (mi as MeshInstance3D).material_overlay == null:
			return false
	return not meshes.is_empty()


func test_highlight_reaches_merged_meshes() -> void:
	Detail.set_level("high")
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var id: String = s.doc["items"][1]["id"]
	v.set_highlight(PackedStringArray([id]), "selected")
	assert_true(_overlays_on(v.node_for(id)))
	assert_true(v.node_for(id).find_children("Merged_*", "MeshInstance3D", true, false).size() > 0, "merged in High")
	v.free()


func test_undo_after_switch_rebuilds_high() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var snare := ""
	for it in s.doc["items"]:
		if it["type"] == "snare_drum":
			snare = it["id"]
	s.update_params(snare, {"depth": 6.5})
	Detail.set_level("high")
	v.rebuild_all()
	s.undo()
	assert_true(v.node_for(snare).find_children("Merged_*", "MeshInstance3D", true, false).size() > 0, "undone piece rebuilt in High")
	v.free()
