extends TestCase
## Dragging a catalog part: the trial add, the drop plan and the preview.


func _first(doc: Dictionary, type_id: String) -> String:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	return ""


func _floor_spec(type_id: String, x: float, z: float) -> Dictionary:
	return {"ref": "r0", "type": type_id, "params": {}, "placement": KitDoc.floor_placement(x, z)}


func test_try_add_leaves_the_kit_alone() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var before := JSON.stringify(s.doc)
	var events := []
	s.changed.connect(func(r: String) -> void: events.append(r))
	s.notice.connect(func(t: String) -> void: events.append(t))
	var r := s.try_add([_floor_spec("floor_tom", 2.0, 1.0)])
	assert_eq(r["reason"], "")
	assert_eq(r["ids"].size(), 1)
	assert_eq(KitDoc.find_item(r["work"], r["ids"][0])["type"], "floor_tom")
	assert_eq(JSON.stringify(s.doc), before, "kit unchanged")
	assert_false(s.can_undo(), "no undo step")
	assert_eq(events, [], "no signals")


func test_try_add_reports_an_overlap() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var tom := KitDoc.find_item(s.doc, _first(s.doc, "floor_tom"))
	var r := s.try_add([_floor_spec("floor_tom", tom["placement"]["x"], tom["placement"]["z"])])
	assert_true(String(r["reason"]).contains("would go through"), r["reason"])


func _types(doc: Dictionary, ids: PackedStringArray) -> Array:
	var out := []
	for id in ids:
		out.append(KitDoc.find_item(doc, id)["type"])
	return out


func test_a_floor_part_drops_where_the_pointer_is() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "floor_tom", "", Vector2(2.0, 1.0))
	assert_eq([r["error"], r["reason"], r["target"]], ["", "", ""])
	var xf: Transform3D = KitWorld.compute(r["work"])["xforms"][r["ids"][0]]
	assert_near(xf.origin.x, 2.0)
	assert_near(xf.origin.z, 1.0)


func test_a_cymbal_over_open_floor_brings_its_stand() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "crash_cymbal", "", Vector2(2.0, 1.0))
	assert_eq(_types(r["work"], r["ids"]), ["boom_cymbal_stand", "crash_cymbal"])
	var stand: Transform3D = KitWorld.compute(r["work"])["xforms"][r["ids"][0]]
	assert_near(stand.origin.x, 2.0)
	assert_near(stand.origin.z, 1.0)


func test_over_a_free_stand_the_part_mounts_on_it() -> void:
	var b := KitBuilder.new()
	var stand := b.on_floor("boom_cymbal_stand", 0, 0)
	var s := KitStore.new(b.doc("Drop"))
	var r := DropPlan.compute(s, "crash_cymbal", stand, Vector2(1.5, 1.5))
	assert_eq(r["target"], stand)
	assert_eq(_types(r["work"], r["ids"]), ["crash_cymbal"])
	assert_eq(KitDoc.find_item(r["work"], r["ids"][0])["placement"]["parent"], stand)


func test_a_drop_into_another_piece_is_red() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var tom := KitDoc.find_item(s.doc, _first(s.doc, "floor_tom"))
	var r := DropPlan.compute(s, "floor_tom", "", Vector2(tom["placement"]["x"], tom["placement"]["z"]))
	assert_eq(r["error"], "")
	assert_true(String(r["reason"]).contains("would go through"), r["reason"])


func test_an_arm_over_open_floor_has_nothing_to_go_on() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "tom_arm", "", Vector2(2.0, 1.0))
	assert_eq(r["error"], "Drop the tom arm onto a stand or mount.")
	assert_eq(r["ids"].size(), 0)


func test_the_drop_lands_where_the_preview_showed() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "crash_cymbal", "", Vector2(2.0, 1.0))
	var want: Dictionary = KitWorld.compute(r["work"])["xforms"]
	var ids := s.add_items(r["specs"], r["updates"], false)
	var got: Dictionary = KitWorld.compute(s.doc)["xforms"]
	assert_eq(ids.size(), r["ids"].size())
	for i in ids.size():
		assert_true((got[ids[i]] as Transform3D).is_equal_approx(want[r["ids"][i]]), _types(s.doc, ids)[i])


func _empty_store() -> KitStore:
	return KitStore.new(KitDoc.new_doc("Drop"))


func test_the_preview_shows_each_new_piece_where_it_will_go() -> void:
	var r := DropPlan.compute(_empty_store(), "crash_cymbal", "", Vector2(1.0, 0.5))
	var p := DragPreview.new()
	p.show_result(r)
	assert_true(p.visible)
	assert_eq(p.piece_count(), 2)
	var xf: Dictionary = KitWorld.compute(r["work"])["xforms"]
	for i in p.piece_count():
		assert_true(p.piece(i).transform.is_equal_approx(xf[r["ids"][i]]), "piece %d" % i)
	p.free()


func test_the_preview_is_see_through_and_casts_no_shadow() -> void:
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(_empty_store(), "floor_tom", "", Vector2.ZERO))
	assert_false(p.blocked)
	assert_eq(p.material().transparency, BaseMaterial3D.TRANSPARENCY_ALPHA)
	assert_eq(p.material().albedo_color, DragPreview.CLEAR_COLOR)
	assert_true(p.geometry().size() > 0)
	for g in p.geometry():
		assert_eq(g.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_true(g.material_override == p.material())
	p.free()


func test_the_preview_turns_red_when_the_drop_would_be_refused() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var tom := KitDoc.find_item(s.doc, _first(s.doc, "floor_tom"))
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(s, "floor_tom", "", Vector2(tom["placement"]["x"], tom["placement"]["z"])))
	assert_true(p.blocked)
	assert_eq(p.material().albedo_color, DragPreview.BLOCKED_COLOR)
	for g in p.geometry():
		assert_true(g.material_override == p.material())
	p.free()


func test_the_preview_reuses_its_models() -> void:
	var s := _empty_store()
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(s, "crash_cymbal", "", Vector2(1.0, 0.5)))
	var built := p.build_count
	p.show_result(DropPlan.compute(s, "crash_cymbal", "", Vector2(-1.0, 0.2)))
	assert_eq(p.build_count, built)
	p.free()


func test_nothing_to_show_hides_the_preview() -> void:
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(_empty_store(), "crash_cymbal", "", Vector2.ZERO))
	p.show_result(DropPlan.compute(_empty_store(), "tom_arm", "", Vector2.ZERO))
	assert_false(p.visible)
	p.show_result(DropPlan.compute(_empty_store(), "crash_cymbal", "", Vector2.ZERO))
	p.hide_preview()
	assert_false(p.visible)
	p.free()


func test_on_stage_the_preview_stands_on_the_deck() -> void:
	var s := _empty_store()
	s.set_setting("environment.mode", "stage")
	var h := float(s.doc["environment"]["stage"]["height"])
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(s, "floor_tom", "", Vector2.ZERO))
	assert_near(p.piece(0).transform.origin.y, h, 1e-6)
	p.free()


func _mesh_count(n: Node) -> int:
	var c := 1 if n is MeshInstance3D else 0
	for ch in n.get_children():
		c += _mesh_count(ch)
	return c


func test_the_preview_is_built_at_normal_detail() -> void:
	var was := Detail.level
	Detail.set_level(Detail.HIGH)
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(_empty_store(), "floor_tom", "", Vector2.ZERO))
	var t := PartRegistry.get_type("floor_tom")
	var normal := Detail.build_normal(t, t.defaults())
	assert_eq(_mesh_count(p.piece(0)), _mesh_count(normal))
	normal.free()
	p.free()
	Detail.set_level(was)


## Metal double-kick: a kick where a rack tom's shell mount would hit its
## other rack tom but the hoop clamp is clear.
func _metal_kick(s: KitStore) -> String:
	for it in s.doc["items"]:
		if it["type"] == "kick_drum" and PlanAdd.routes(s.doc, "rack_tom", it["id"]).size() == 2:
			return it["id"]
	return ""


func test_a_blocked_first_way_onto_a_kick_gives_way_to_a_clear_one() -> void:
	var s := KitStore.new(StarterKits.build("Metal double-kick"))
	var kick := _metal_kick(s)
	assert_true(kick != "", "setup: a kick with two ways on")
	assert_true(DropPlan.compute(s, "rack_tom", kick, Vector2.ZERO, "shell")["reason"] != "", "setup: the shell mount is blocked")
	var r := DropPlan.compute(s, "rack_tom", kick, Vector2.ZERO)
	assert_eq(r["reason"], "")
	assert_has(_types(r["work"], r["ids"]), "hoop_clamp")
	assert_eq(DropPlan.clear_routes(s, "rack_tom", kick, Vector2.ZERO).map(func(c: Dictionary) -> String: return c["id"]), ["hoop"])


func test_a_red_preview_reads_red() -> void:
	var p := DragPreview.new()
	p.blocked = true
	var m := p.material()
	assert_true(m.emission_enabled, "blocked glows")
	assert_true(m.emission.r > 0.3 and m.emission.g < 0.1 and m.emission.b < 0.1, "glows red: %s" % m.emission)
	p.blocked = false
	assert_false(p.material().emission_enabled, "clear doesn't glow")
	p.free()
