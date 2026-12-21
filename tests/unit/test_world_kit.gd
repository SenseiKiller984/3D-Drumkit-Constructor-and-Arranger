extends TestCase
## Batch 4's world drums together in one kit, added the way the app adds
## them: saved and opened, mirrored, clear of each other, in the parts list,
## and round to the overlap guard.

const WORLD := ["nagado_daiko", "shime_daiko", "okedo_daiko", "surdo", "repinique", "caixa",
	"bodhran", "talking_drum", "cuica", "tabor"]


## Adds `type_id` through PlanAdd (onto `on`, or on the floor at `at_cm`),
## with `params` on the new piece of that type; its id, or "" if refused.
func _add(store: KitStore, type_id: String, on: String, at_cm: Vector2, params := {}) -> String:
	var plan := PlanAdd.plan(store.doc, type_id, on, at_cm / 100.0)
	if plan.has("error"):
		assert_true(false, "%s: %s" % [type_id, plan["error"]])
		return ""
	for spec in plan["specs"]:
		if spec["type"] == type_id:
			spec["params"] = (spec["params"] as Dictionary).merged(params, true)
	var why: String = store.try_add(plan["specs"], plan.get("updates", {}))["reason"]
	assert_eq(why, "", "%s goes on at %s" % [type_id, at_cm])
	var ids := store.add_items(plan["specs"], plan.get("updates", {}))
	for id in ids:
		if KitDoc.find_item(store.doc, id)["type"] == type_id:
			return id
	return ""


func _kit() -> Dictionary:
	var store := KitStore.new(KitBuilder.new().doc("World"))
	_add(store, "throne", "", Vector2(0, 60))
	_add(store, "nagado_daiko", "", Vector2(-160, -90))
	_add(store, "shime_daiko", "", Vector2(-60, -110))
	_add(store, "okedo_daiko", "", Vector2(70, -150))
	_add(store, "surdo", "", Vector2(150, -40))
	_add(store, "repinique", "", Vector2(-50, 0))
	_add(store, "caixa", "", Vector2(50, 0))
	_add(store, "bodhran", "", Vector2(-130, 40))
	_add(store, "talking_drum", "", Vector2(120, 50))
	_add(store, "cuica", "", Vector2(170, 120))
	_add(store, "tabor", "", Vector2(-170, 120))
	return store.doc


func _types(doc: Dictionary) -> Array:
	var out := []
	for it in doc["items"]:
		out.append(it["type"])
	return out


func test_world_kit_holds_every_piece() -> void:
	var types := _types(_kit())
	for t in ["throne"] + WORLD:
		assert_true(types.has(t), "%s in %s" % [t, types])
	# Their stands: two snare stands for the repinique and caixa, one more for
	# the tabor, a tom stand for the bodhrán, a percussion stand each for the
	# talking drum and the cuíca.
	assert_eq(types.count("snare_stand"), 3, "snare stands in %s" % [types])
	assert_true(types.has("tom_stand"), "the bodhrán's tom stand in %s" % [types])
	assert_eq(types.count("percussion_stand"), 2, "percussion stands in %s" % [types])


## Compared as saved text: spots come in as Vector2 (32-bit), which the file
## rounds, so 0.600000024 m saves and opens as 0.6.
func test_world_kit_saves_and_opens_unchanged() -> void:
	var doc := _kit()
	var text := KitFile.serialize(doc)
	var r := KitFile.parse(text)
	assert_eq(r.get("error", ""), "")
	assert_eq(KitFile.serialize(r["doc"]), text)
	assert_eq(r["notes"].size(), 0)
	assert_eq(_types(r["doc"]), _types(doc))


func test_world_kit_mirrors_and_back() -> void:
	var a := _kit()
	var b := KitMirror.mirrored(KitMirror.mirrored(a))
	assert_eq(a["items"].size(), b["items"].size())
	for i in a["items"].size():
		var pa: Dictionary = a["items"][i]["placement"]
		var pb: Dictionary = b["items"][i]["placement"]
		for k in pa:
			if typeof(pa[k]) == TYPE_FLOAT:
				assert_near(pa[k], pb[k], 1e-6, "%s %s" % [a["items"][i]["type"], k])
			else:
				assert_eq(pa[k], pb[k], k)
		assert_eq(a["items"][i]["params"], b["items"][i]["params"], a["items"][i]["type"])


func test_world_kit_pieces_clear_each_other() -> void:
	var doc := _kit()
	assert_eq(Overlap.pairs(doc, KitWorld.compute(doc)), [])


func test_the_parts_list_names_them() -> void:
	var labels := []
	for row in PartsList.rows(_kit()):
		labels.append(row["label"])
	for want in ["Nagado-daiko 18 in on a slanted stand", "Shime-daiko 14 × 6 in, rope", "Okedo-daiko 20 × 24 in",
			"Surdo 18 × 20 in", "Repinique 12 × 12 in", "Caixa 14 × 6 in", "Bodhrán 18 × 4.5 in",
			"Talking drum (tama) 5 × 10 in", "Cuíca 8 × 10 in", "Tabor 14 × 12 in"]:
		assert_true(labels.has(want), "%s in %s" % [want, labels])


## Batch 3's tenor bug: a round thing drawn without lathe_radius becomes the
## box around it, and the guard refuses clear air beside the drum.
func test_no_square_boxes_round_the_world_drums() -> void:
	for id in WORLD:
		var t := PartRegistry.get_type(id)
		assert_true(t != null, id)
		if t == null:
			continue
		for set in KitStats.param_sets(t):
			for sh in ModelShapes.of(t, set[1]):
				if sh["type"] != "box":
					continue
				var h: Vector3 = sh["half"]
				var big := int(h.x >= 0.05) + int(h.y >= 0.05) + int(h.z >= 0.05)
				assert_true(big < 2, "%s %s: a box shape %s at %s" % [id, set[0], h, sh["center"]])
