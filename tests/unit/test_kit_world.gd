extends TestCase


func test_new_doc_shape() -> void:
	var d := KitDoc.new_doc("My kit")
	assert_eq(d["format"], "drumkit")
	assert_eq(d["version"], 5)
	assert_eq(d["name"], "My kit")
	assert_eq(d["units"], "in")
	assert_eq(d["free_mode"], false)
	assert_eq(d["environment"]["mode"], "floor")
	assert_eq(d["environment"]["deck_set"], "imperial")
	assert_eq(d["environment"]["stage"], StageRules.defaults("stage", "imperial"))
	assert_eq(d["environment"]["outdoor"], {"time": "night", "crowd": 30.0})
	assert_eq(d["drummer"], {"visible": false, "height_cm": 175.0, "show_reach": false})
	assert_eq(d["items"], [])


func test_new_ids_are_unique() -> void:
	var seen := {}
	for i in 200:
		var id := KitDoc.new_id()
		assert_false(seen.has(id))
		assert_eq(id.length(), 11)
		seen[id] = true


## `d` built by hand, with its stage laid out and its surface worked out, as
## the store keeps a kit (StageRules.relay, then sync). Its environment.
func _laid(d: Dictionary) -> Dictionary:
	StageRules.relay(d)
	StageRules.sync(d)
	return d["environment"]


func test_surface_heights_floor_stage_riser() -> void:
	var d := KitDoc.new_doc()
	var env := _laid(d)
	assert_eq(KitWorld.surface_height(env, 0, 0), 0.0)
	# The 8 x 6 m stage a metric kit's first visit gives.
	env["deck_set"] = "metric"
	env["stage"] = StageRules.defaults("stage", "metric")
	env["mode"] = "stage"
	_laid(d)
	assert_near(KitWorld.surface_height(env, 0, 0), 0.6)
	assert_near(KitWorld.surface_height(env, 4.0, 0), 0.6)
	assert_eq(KitWorld.surface_height(env, 4.01, 0), 0.0)
	env["riser"]["enabled"] = true
	_laid(d)
	assert_near(KitWorld.surface_height(env, 1.0, 1.0), 1.0)
	env["mode"] = "floor"
	_laid(d)
	assert_near(KitWorld.surface_height(env, 1.0, 1.0), 0.4)
	assert_eq(KitWorld.surface_height(env, 1.3, 0), 0.0)


func test_riser_off_the_stage_stands_on_the_hall_floor() -> void:
	var d := KitDoc.new_doc()
	var env: Dictionary = d["environment"]
	env["mode"] = "stage"
	env["riser"]["enabled"] = true
	env["riser"]["x"] = 6.0
	_laid(d)
	assert_near(KitWorld.surface_height(env, 6.0, 0.0), 0.4)
	assert_eq(KitWorld.riser_base(env), 0.0)


func test_floor_item_sits_on_surface_and_rotates() -> void:
	var doc := FixtureTypes.doc_with([{"id": "a", "type": "fx_post", "params": {"height": 100.0}, "placement": KitDoc.floor_placement(1, 2, 90)}])
	doc["environment"]["mode"] = "stage"
	_laid(doc)
	var w: Transform3D = KitWorld.compute(doc)["xforms"]["a"]
	assert_vec_near(w.origin, Vector3(1, 0.6, 2))
	assert_vec_near(w.basis.z, Vector3(1, 0, 0))


func test_mount_chain_post_clamp_arm_disc() -> void:
	var w: Dictionary = KitWorld.compute(FixtureTypes.chain_doc())["xforms"]
	assert_vec_near((w["clamp"] as Transform3D).origin, Vector3(0, 0.5, 0))
	assert_vec_near((w["arm"] as Transform3D).origin, Vector3(0.06, 0.5, 0))
	assert_vec_near((w["disc"] as Transform3D).origin, Vector3(0.06, 0.8, 0))


func test_socket_world() -> void:
	var doc := FixtureTypes.chain_doc()
	var world := KitWorld.compute(doc)
	assert_vec_near(KitWorld.socket_world(doc, world, "post", "tube", 0.25).origin, Vector3(0, 0.25, 0))
	assert_vec_near(KitWorld.socket_world(doc, world, "arm", "top", 0).origin, Vector3(0.06, 0.8, 0))


func test_orphans_and_cycles_do_not_crash() -> void:
	var doc := FixtureTypes.doc_with([
		{"id": "x", "type": "fx_disc", "params": {}, "placement": KitDoc.mount_placement("ghost", "top")},
		{"id": "p", "type": "fx_clamp", "params": {}, "placement": KitDoc.mount_placement("q", "out")},
		{"id": "q", "type": "fx_clamp", "params": {}, "placement": KitDoc.mount_placement("p", "out")},
		{"id": "ok", "type": "fx_post", "params": {"height": 100.0}, "placement": KitDoc.floor_placement(0, 0)},
		{"id": "bad_socket", "type": "fx_disc", "params": {}, "placement": KitDoc.mount_placement("ok", "nope")},
	])
	var r := KitWorld.compute(doc)
	var orphans := Array(r["orphans"])
	orphans.sort()
	assert_eq(orphans, ["bad_socket", "p", "q", "x"])
	assert_vec_near((r["xforms"]["x"] as Transform3D).origin, Vector3.ZERO)


func test_doc_tree_helpers() -> void:
	var doc := FixtureTypes.chain_doc()
	assert_eq(Array(KitDoc.children_of(doc, "post")), ["clamp"])
	var d := Array(KitDoc.descendants_of(doc, "post"))
	d.sort()
	assert_eq(d, ["arm", "clamp", "disc"])
	assert_eq(KitDoc.find_item(doc, "arm")["type"], "fx_arm")
	assert_eq(KitDoc.find_item(doc, "zzz"), {})
	assert_eq(KitDoc.first_throne(doc), {})


## Changing a cymbal stand's height moves the stand and its cymbal; working
## out only that stand's subtree gives what working out the whole kit does,
## and leaves the old world alone.
func test_compute_subtree_matches_compute() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var old := KitWorld.compute(doc)
	var stand: Dictionary = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "boom_cymbal_stand")[0]
	var cymbal: String = KitDoc.children_of(doc, stand["id"])[0]
	var was: Transform3D = old["xforms"][cymbal]
	stand["params"]["height"] = float(stand["params"]["height"]) + 20.0
	var whole := KitWorld.compute(doc)
	var part := KitWorld.compute_subtree(doc, old, stand["id"])
	assert_false((whole["xforms"][cymbal] as Transform3D).is_equal_approx(was), "setup: the cymbal moved")
	assert_eq((part["xforms"] as Dictionary).size(), (whole["xforms"] as Dictionary).size())
	for id in whole["xforms"]:
		assert_true(part["xforms"].has(id) and (part["xforms"][id] as Transform3D).is_equal_approx(whole["xforms"][id]), id)
	assert_eq(part["orphans"], whole["orphans"])
	assert_true((old["xforms"][cymbal] as Transform3D).is_equal_approx(was), "the old world is left alone")


func test_compute_subtree_finds_new_orphans() -> void:
	var doc := FixtureTypes.chain_doc()
	var old := KitWorld.compute(doc)
	KitDoc.find_item(doc, "clamp")["placement"]["socket"] = "nope"
	var part := KitWorld.compute_subtree(doc, old, "clamp")
	assert_eq(part["orphans"], PackedStringArray(["clamp"]))
	assert_eq(part["orphans"], KitWorld.compute(doc)["orphans"])
	for id in ["clamp", "arm", "disc"]:
		assert_true((part["xforms"][id] as Transform3D).is_equal_approx(KitWorld.compute(doc)["xforms"][id]), id)


func _env(mode: String, riser: bool) -> Dictionary:
	var d := KitDoc.new_doc()
	d["environment"]["mode"] = mode
	d["environment"]["riser"]["enabled"] = riser
	return _laid(d)


func test_a_ray_meets_the_floor() -> void:
	var p: Variant = KitWorld.ray_surface_point(_env("floor", false), Vector3(0, 2, 2), Vector3(0, -2, -2).normalized())
	assert_vec_near(p, Vector3.ZERO, 1e-5)


func test_a_ray_meets_the_riser_top_first() -> void:
	var env := _env("floor", true)
	var down: Variant = KitWorld.ray_surface_point(env, Vector3(0.5, 3, 0.5), Vector3.DOWN)
	assert_vec_near(down, Vector3(0.5, 0.4, 0.5), 1e-5)
	var slant: Variant = KitWorld.ray_surface_point(env, Vector3(0, 2, 5), (Vector3(0, 0.4, 0) - Vector3(0, 2, 5)).normalized())
	assert_vec_near(slant, Vector3(0, 0.4, 0), 1e-4)


func test_a_ray_into_the_riser_side_stands_on_its_edge() -> void:
	var p: Variant = KitWorld.ray_surface_point(_env("floor", true), Vector3(0, 0.2, 5), Vector3(0, 0, -1))
	# The back edge of a new kit's 8 x 8 ft riser.
	assert_vec_near(p, Vector3(0, 0.4, 1.2192), 1e-5)


func test_beyond_the_deck_edge_a_ray_meets_the_hall_floor() -> void:
	var env := _env("stage", false)
	var on_deck: Variant = KitWorld.ray_surface_point(env, Vector3(1, 3, 1), Vector3.DOWN)
	assert_vec_near(on_deck, Vector3(1, 0.6, 1), 1e-5)
	var off: Variant = KitWorld.ray_surface_point(env, Vector3(5, 3, 0), Vector3.DOWN)
	assert_vec_near(off, Vector3(5, 0, 0), 1e-5)


func test_a_ray_up_meets_nothing() -> void:
	assert_eq(KitWorld.ray_surface_point(_env("floor", false), Vector3(0, 1, 0), Vector3.UP), null)
