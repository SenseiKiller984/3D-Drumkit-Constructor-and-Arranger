extends TestCase


func _post_only_doc() -> Dictionary:
	return FixtureTypes.doc_with([{"id": "post", "type": "fx_post", "params": {"height": 100.0}, "placement": KitDoc.floor_placement(0, 0)}])


func _types(r: Dictionary) -> Array:
	return r["specs"].map(func(s): return s["type"])


func test_floor_type_goes_on_the_floor() -> void:
	var r := PlanAdd.plan(KitDoc.new_doc(), "fx_post", "", Vector2(0.5, -1))
	assert_eq(_types(r), ["fx_post"])
	assert_eq(r["specs"][0]["placement"], KitDoc.floor_placement(0.5, -1))


func test_cymbal_onto_selected_stand() -> void:
	var r := PlanAdd.plan(_post_only_doc(), "fx_disc", "post", Vector2.ZERO)
	assert_eq(_types(r), ["fx_disc"])
	assert_eq(r["specs"][0]["placement"]["parent"], "post")
	assert_eq(r["specs"][0]["placement"]["socket"], "top")


func test_cymbal_with_nothing_selected_brings_default_stand() -> void:
	var r := PlanAdd.plan(KitDoc.new_doc(), "fx_disc", "", Vector2(0.5, 0))
	assert_eq(_types(r), ["fx_post", "fx_disc"])
	assert_eq(r["specs"][1]["placement"]["parent_ref"], r["specs"][0]["ref"])
	assert_eq(r["specs"][1]["placement"]["socket"], "top")


func test_cymbal_with_full_selected_stand_brings_default_stand() -> void:
	var r := PlanAdd.plan(FixtureTypes.chain_doc(), "fx_disc", "arm", Vector2.ZERO)
	assert_eq(_types(r), ["fx_post", "fx_disc"])


func test_arm_on_selected_stand_gets_a_clamp() -> void:
	var r := PlanAdd.plan(_post_only_doc(), "fx_arm", "post", Vector2.ZERO, "fx_clamp")
	assert_eq(_types(r), ["fx_clamp", "fx_arm"])
	assert_eq(r["specs"][0]["placement"]["socket"], "tube")
	assert_near(r["specs"][0]["placement"]["along"], 0.6)
	assert_eq(r["specs"][1]["placement"]["socket"], "out")


func test_no_target_gives_reason() -> void:
	var r := PlanAdd.plan(KitDoc.new_doc(), "fx_clamp", "", Vector2.ZERO)
	assert_eq(r["error"], "Select a stand or mount for the fixture clamp first.")


func test_planned_specs_are_accepted_by_the_store() -> void:
	var s := KitStore.new()
	var r := PlanAdd.plan(s.doc, "fx_disc", "", Vector2(0.5, 0))
	assert_eq(s.add_items(r["specs"]).size(), 2)
