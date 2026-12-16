extends TestCase
## A side snare added or dropped with a stand or rack tube as its target goes
## on a clamp and a side snare holder by itself; every other piece that sits
## in a snare basket is added as before.

const IN := 0.0254


func _types(plan: Dictionary) -> Array:
	return plan.get("specs", []).map(func(s): return s["type"])


func _new_types(r: Dictionary) -> Array:
	var out := []
	for id in r["ids"]:
		out.append(KitDoc.find_item(r["work"], id)["type"])
	return out


func _first(doc: Dictionary, type_id: String) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it
	return {}


## A throne at (0, 60) cm and a straight cymbal stand at (40, -10) cm turned `rot`.
func _stand_kit(rot: float = 0.0) -> Array:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var stand := b.on_floor("straight_cymbal_stand", 40, -10, rot)
	return [KitStore.new(b.doc("Stand")), stand]


func test_side_snare_dropped_on_a_stand_clamps_on() -> void:
	var k := _stand_kit()
	var store: KitStore = k[0]
	var r := DropPlan.compute(store, "side_snare", k[1], Vector2(0.4, -0.1))
	assert_eq(r["error"], "")
	assert_eq(_new_types(r), ["multi_clamp", "side_snare_holder", "side_snare"])
	assert_eq(r["target"], k[1])
	assert_eq(r["reason"], "")
	var clamp := _first(r["work"], "multi_clamp")
	assert_eq([clamp["placement"].get("parent", ""), clamp["placement"].get("socket", "")], [k[1], "tube"])


func test_side_snare_hangs_clear_of_the_tube_toward_the_drummer() -> void:
	for rot in [0.0, 90.0, 180.0, 270.0]:
		var k := _stand_kit(rot)
		var store: KitStore = k[0]
		var r := DropPlan.compute(store, "side_snare", k[1], Vector2(0.4, -0.1))
		assert_eq(r["reason"], "", "turned %s" % rot)
		if r["ids"].size() != 3:
			continue
		var xf: Dictionary = KitWorld.compute(r["work"])["xforms"]
		var snare: Vector3 = (xf[r["ids"][2]] as Transform3D).origin
		var stand: Vector3 = (xf[k[1]] as Transform3D).origin
		var throne := Vector3(0, 0, 0.6)
		var off := Vector2(snare.x - stand.x, snare.z - stand.z).length()
		assert_true(off >= 5 * IN + 0.02, "turned %s: %.3f m from the tube" % [rot, off])
		var near := Vector2(snare.x - throne.x, snare.z - throne.z).length() < Vector2(stand.x - throne.x, stand.z - throne.z).length()
		assert_true(near, "turned %s: on the drummer's side (%s, stand %s)" % [rot, snare, stand])


func test_side_snare_clamps_onto_a_rack() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var rack := b.on_floor("drum_rack", 0, -20)
	var doc := b.doc("Rack")
	var plan := PlanAdd.plan(doc, "side_snare", rack, Vector2.ZERO)
	assert_eq(_types(plan), ["multi_clamp", "side_snare_holder", "side_snare"])
	if _types(plan).size() != 3:
		return
	var rt := PartRegistry.get_type("drum_rack")
	var tubes := rt.sockets(KitDoc.find_item(doc, rack)["params"]).filter(func(s): return s.is_tube()).map(func(s): return s.id)
	var placement: Dictionary = plan["specs"][0]["placement"]
	assert_eq(placement["parent"], rack)
	assert_true(tubes.has(placement["socket"]), "on a rack tube: %s" % placement["socket"])


func test_side_snare_beside_a_full_snare_stand() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var stand := b.on_floor("snare_stand", 0, 20)
	b.on(stand, "basket", "snare_drum")
	var plan := PlanAdd.plan(b.doc("Snare"), "side_snare", stand, Vector2.ZERO)
	assert_eq(_types(plan), ["multi_clamp", "side_snare_holder", "side_snare"])
	if _types(plan).size() == 3:
		assert_eq([plan["specs"][0]["placement"]["parent"], plan["specs"][0]["placement"]["socket"]], [stand, "tube"])


func test_other_pieces_add_as_before() -> void:
	var k := _stand_kit()
	var doc: Dictionary = (k[0] as KitStore).doc
	var want := {
		"snare_drum": ["snare_stand", "snare_drum"],
		"darbuka": ["snare_stand", "darbuka"],
		"mesh_pad": ["multi_clamp", "tom_arm", "mesh_pad"],
		"multi_pad": ["multi_clamp", "tom_arm", "multi_pad"],
		"cowbell": ["multi_clamp", "percussion_arm", "cowbell"],
	}
	for id in want:
		var plan := PlanAdd.plan(doc, id, k[1], Vector2.ZERO)
		assert_eq(_types(plan), want[id], id)
		if id == "cowbell" and _types(plan).size() == 3:
			assert_eq(float(plan["specs"][0]["placement"]["spin"]), 0.0, "the cowbell's clamp keeps today's spin")


func test_one_undo_takes_the_whole_chain_back() -> void:
	var k := _stand_kit()
	var store: KitStore = k[0]
	var before := JSON.stringify(store.doc)
	var plan := PlanAdd.plan(store.doc, "side_snare", k[1], Vector2.ZERO)
	assert_eq(store.add_items(plan["specs"]).size(), 3)
	store.undo()
	assert_eq(JSON.stringify(store.doc), before)
