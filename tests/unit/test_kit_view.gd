extends TestCase
## KitView keeps one node per item, rebuilds only what changed, and maps
## picking colliders back to item ids.


func _first_of_type(doc: Dictionary, type: String) -> String:
	for it in doc["items"]:
		if it["type"] == type:
			return it["id"]
	return ""


func test_only_changed_items_rebuild() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var before := v.rebuild_count
	var snare_id := _first_of_type(s.doc, "snare_drum")
	s.update_params(snare_id, {"depth": 6.5})
	assert_eq(v.rebuild_count - before, 1)
	assert_eq(s.move_floor(PackedStringArray([_first_of_type(s.doc, "floor_tom")]), 0.1, 0), Vector2(0.1, 0), "setup: the floor tom moved")
	assert_eq(v.rebuild_count - before, 1)
	v.free()


func test_every_item_gets_a_node_at_its_world_transform() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var xf: Dictionary = v.latest_world()["xforms"]
	for it in s.doc["items"]:
		var n := v.node_for(it["id"])
		assert_true(n != null, it["type"])
		assert_vec_near(n.transform.origin, (xf[it["id"]] as Transform3D).origin, 1e-6, it["type"])
	assert_eq(v.rebuild_count, s.doc["items"].size())
	v.free()


func test_moving_a_stand_moves_what_is_on_it() -> void:
	var b := KitBuilder.new()
	var stand := b.on_floor("snare_stand", 0, 0)
	var snare := b.on(stand, "basket", "snare_drum")
	var s := KitStore.new(b.doc("Snare"))
	var v := KitView.new()
	v.bind(s)
	var before := v.node_for(snare).transform.origin
	assert_eq(s.move_floor(PackedStringArray([stand]), 0.2, 0.0), Vector2(0.2, 0.0))
	assert_vec_near(v.node_for(snare).transform.origin, before + Vector3(0.2, 0, 0), 1e-6)
	v.free()


func test_removed_items_lose_their_nodes_and_undo_brings_them_back() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var stand := _first_of_type(s.doc, "snare_stand")
	var snare := _first_of_type(s.doc, "snare_drum")
	s.remove(PackedStringArray([stand]))
	assert_eq(v.node_for(stand), null)
	assert_eq(v.node_for(snare), null)
	s.undo()
	assert_true(v.node_for(snare) != null)
	v.free()


func test_picking_bodies_map_back_to_items() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var kick := _first_of_type(s.doc, "kick_drum")
	var body: StaticBody3D = null
	for c in v.node_for(kick).get_children():
		if c is StaticBody3D:
			body = c
	assert_true(body != null)
	assert_eq(body.collision_layer, 2)
	assert_true(body.get_child_count() > 0, "has shapes")
	assert_eq(v.item_id_from(body), kick)
	assert_eq(v.item_id_from(null), "")
	v.free()


func test_highlights_set_and_clear_overlays() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var kick := _first_of_type(s.doc, "kick_drum")
	v.set_highlight(PackedStringArray([kick]), "selected")
	assert_true(_any_overlay(v.node_for(kick)))
	v.set_highlight(PackedStringArray(), "selected")
	assert_false(_any_overlay(v.node_for(kick)))
	v.set_highlight(PackedStringArray([kick]), "warning")
	assert_true(_any_overlay(v.node_for(kick)))
	# A rebuilt node keeps its highlight.
	s.update_params(kick, {"depth": 20.0})
	assert_true(_any_overlay(v.node_for(kick)))
	v.set_highlight(PackedStringArray(), "")
	assert_false(_any_overlay(v.node_for(kick)))
	v.free()


func _any_overlay(n: Node) -> bool:
	if n is MeshInstance3D and (n as MeshInstance3D).material_overlay != null:
		return true
	for c in n.get_children():
		if _any_overlay(c):
			return true
	return false


## The views frame the kit, not the stage it stands on: the decks Built for
## you lays out are drawn, but stay out of the kit's bounds.
func test_camera_frame_skips_the_stage_decks() -> void:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.riser.enabled", true)
	var v := KitView.new()
	v.bind(s)
	var built: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return it.has("built"))
	assert_eq(built.size(), 34, "the stage's decks and stairs, and the riser's decks (3 x 3 m)")
	assert_true(built.all(func(it: Dictionary) -> bool: return v.node_for(it["id"]) != null and v.node_for(it["id"]).visible), "all drawn")
	assert_eq(v.items_box(), AABB(), "nothing of the kit yet")
	s.add_item("throne", KitDoc.floor_placement(0, 0.35))
	var throne := v.items_box()
	assert_true(throne.size.x < 1.0 and throne.size.z < 1.0, "the throne alone: %s" % throne)
	v.free()


## The drawn riser's top is where pieces on it stand, in floor and stage
## mode, and also when the riser sits off the stage. In Floor it is a box
## StageView draws; on a stage it is decks, pieces KitView draws, and
## StageView draws no box.
func test_riser_is_drawn_where_pieces_stand() -> void:
	var cases := [["floor", 0.0, 0.0], ["stage", 0.0, 0.0], ["stage", 6.0, 0.0]]
	for c in cases:
		var d := KitDoc.new_doc()
		var env: Dictionary = d["environment"]
		env["mode"] = c[0]
		env["riser"]["enabled"] = true
		env["riser"]["x"] = c[1]
		env["riser"]["z"] = c[2]
		StageRules.relay(d)
		StageRules.sync(d)
		var sv := StageView.new()
		sv.apply(env)
		var top := sv.riser_top()
		var want := KitWorld.surface_height(env, c[1], c[2])
		var decks: Array = d["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == "riser")
		if c[0] == "floor":
			assert_near(top, want, 1e-6, "riser top, %s at x=%s" % [c[0], c[1]])
			assert_eq(decks.size(), 0, "no riser decks in Floor")
		else:
			assert_eq(top, -1.0, "no riser box on a stage, at x=%s" % c[1])
			assert_eq(decks.size(), 3, "an 8 x 8 ft riser: one 8 x 4 ft deck and two 4 x 4 ft, at x=%s" % c[1])
			for it in decks:
				assert_near(float(it["params"]["height"]), want, 1e-6, "riser deck top, %s at x=%s" % [c[0], c[1]])
		sv.free()
	var off: Dictionary = KitDoc.new_doc()["environment"]
	var sv2 := StageView.new()
	sv2.apply(off)
	assert_eq(sv2.riser_top(), -1.0, "no riser drawn when it is off")
	sv2.free()


func test_detail_switch_rebuilds_every_piece_and_keeps_the_doc() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	s.update_params(_first_of_type(s.doc, "snare_drum"), {"depth": 6.5})
	var v := KitView.new()
	v.bind(s)
	var before := v.rebuild_count
	var doc_json := JSON.stringify(s.doc)
	var undo_depth := s._undo.size()
	Detail.set_level("high")
	v.rebuild_all()
	assert_eq(v.rebuild_count - before, s.doc["items"].size())
	assert_eq(JSON.stringify(s.doc), doc_json, "doc unchanged")
	assert_eq(s._undo.size(), undo_depth, "undo history unchanged")
	# Detail is part of what decides a rebuild.
	Detail.set_level("normal")
	before = v.rebuild_count
	v.sync()
	assert_eq(v.rebuild_count - before, s.doc["items"].size(), "sync after a level change rebuilds")
	v.free()


func test_highlight_survives_detail_switch() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var kick := _first_of_type(s.doc, "kick_drum")
	v.set_highlight(PackedStringArray([kick]), "selected")
	Detail.set_level("high")
	v.rebuild_all()
	var all_on := true
	for mi in v.node_for(kick).find_children("*", "MeshInstance3D", true, false):
		all_on = all_on and (mi as MeshInstance3D).material_overlay != null
	assert_true(all_on, "every mesh of the selected piece keeps its highlight")
	v.free()


func _pick_of(v: KitView, id: String) -> StaticBody3D:
	for c in v.node_for(id).get_children():
		if c is StaticBody3D:
			return c
	return null


## Triangles in a pick body's shapes.
func _pick_triangles(body: StaticBody3D) -> int:
	var n := 0
	for c in body.get_children():
		n += (c as CollisionShape3D).shape.get_faces().size() / 3
	return n


func _normal_triangles(type: String, params: Dictionary) -> int:
	var level := Detail.level
	Detail.set_level("normal")
	var root := PartRegistry.get_type(type).build(params)
	Detail.set_level(level)
	var n := KitStats.triangles([root] as Array[Node3D])
	root.free()
	return n


func test_detail_switch_reuses_pick_shapes() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var kick := _first_of_type(s.doc, "kick_drum")
	var body := _pick_of(v, kick)
	Detail.set_level("high")
	v.rebuild_all()
	assert_eq(_pick_of(v, kick), body, "the same pick body moves to the High piece")
	assert_true(body.get_child_count() > 0, "with its shapes")
	assert_eq(v.item_id_from(body), kick)
	v.free()


func test_high_picks_use_the_normal_model_after_flush() -> void:
	Detail.set_level("high")
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var snare := _first_of_type(s.doc, "snare_drum")
	s.update_params(snare, {"depth": 6.5})
	var body := _pick_of(v, snare)
	assert_true(body != null, "an edited High piece has a pick body at once")
	assert_eq(v.item_id_from(body), snare)
	v.flush_picks()
	var it := KitDoc.find_item(s.doc, snare)
	assert_eq(_pick_triangles(_pick_of(v, snare)), _normal_triangles("snare_drum", it["params"]), "picking uses the Normal model")
	assert_eq(_pick_triangles(_pick_of(v, _first_of_type(s.doc, "kick_drum"))), _normal_triangles("kick_drum", KitDoc.find_item(s.doc, _first_of_type(s.doc, "kick_drum"))["params"]), "pieces built in High too")
	v.free()


func test_tip_highlight() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var ride := _first_of_type(s.doc, "ride_cymbal")
	v.set_highlight(PackedStringArray([ride]), "tip")
	assert_eq(v.highlighted("tip"), PackedStringArray([ride]))
	assert_true(_any_overlay(v.node_for(ride)))
	var teal := Color(0.2, 0.85, 0.75, 0.35)
	var mi: MeshInstance3D = v.node_for(ride).find_children("*", "MeshInstance3D", true, false)[0]
	var tint := mi.material_overlay as ShaderMaterial
	assert_eq(tint.get_shader_parameter("color"), teal)
	assert_true(tint.next_pass == null)
	# Selected too: the tint, with the selection outline over it.
	v.set_highlight(PackedStringArray([ride]), "selected")
	var both := mi.material_overlay as ShaderMaterial
	assert_eq(both.get_shader_parameter("color"), teal)
	assert_true(both.next_pass != null, "the outline follows")
	if both.next_pass != null:
		assert_eq((both.next_pass as ShaderMaterial).get_shader_parameter("color"), Color(1.0, 0.62, 0.16))
	v.set_highlight(PackedStringArray(), "")
	assert_eq(v.highlighted("tip"), PackedStringArray())
	assert_false(_any_overlay(v.node_for(ride)))
	v.free()


func test_tip_highlight_keeps_cymbal_holes() -> void:
	Detail.set_level("high")  # real holes are High's
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var v := KitView.new()
	v.bind(s)
	var ride := _first_of_type(s.doc, "ride_cymbal")
	s.update_params(ride, {"holes": "perforated"})
	v.set_highlight(PackedStringArray([ride]), "tip")
	var holed := 0
	for n in v.node_for(ride).find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var own := mi.material_override as ShaderMaterial
		if own == null or not own.get_meta("cymbal_holes", false):
			continue
		holed += 1
		var over := mi.material_overlay as ShaderMaterial
		assert_eq(over.get_shader_parameter("color"), Color(0.2, 0.85, 0.75, 0.35))
		assert_eq(over.get_shader_parameter("hole_count"), own.get_shader_parameter("hole_count"))
		assert_eq(over.get_shader_parameter("cut"), own.get_shader_parameter("cut"))
	assert_true(holed > 0, "setup: the ride has holed surfaces")
	v.free()
