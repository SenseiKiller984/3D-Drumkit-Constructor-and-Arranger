extends TestCase
## Batch 2's drums together in one kit, added the way the app adds them:
## saved and opened, mirrored, clear of each other, and in the parts list.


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
	var store := KitStore.new(KitBuilder.new().doc("New drums"))
	_add(store, "throne", "", Vector2(0, 60))
	_add(store, "kick_drum", "", Vector2(0, -40))
	_add(store, "sub_kick", "", Vector2(0, -100))
	_add(store, "rack_tom", "", Vector2(-60, -20), {"depth": 3.0})
	_add(store, "floor_tom", "", Vector2(60, 20), {"single_headed": true})
	var stand := _add(store, "straight_cymbal_stand", "", Vector2(-90, 30))
	if stand != "":
		_add(store, "side_snare", stand, Vector2(-90, 30))
	var drum := _add(store, "cocktail_drum", "", Vector2(110, -70), {"cymbal_holder": true})
	if drum != "":
		_add(store, "crash_cymbal", drum, Vector2(110, -70))
	return store.doc


func _types(doc: Dictionary) -> Array:
	var out := []
	for it in doc["items"]:
		out.append(it["type"])
	return out


func test_the_kit_holds_every_new_piece() -> void:
	var types := _types(_kit())
	for t in ["sub_kick", "rack_tom", "tom_stand", "floor_tom", "multi_clamp", "side_snare_holder", "side_snare", "cocktail_drum", "crash_cymbal"]:
		assert_true(types.has(t), "%s in %s" % [t, types])


## Compared as saved text: spots come in as Vector2 (32-bit), which the file
## rounds, so 0.600000024 m saves and opens as 0.6.
func test_the_new_drums_save_and_open_unchanged() -> void:
	var doc := _kit()
	var text := KitFile.serialize(doc)
	var r := KitFile.parse(text)
	assert_eq(r.get("error", ""), "")
	assert_eq(KitFile.serialize(r["doc"]), text)
	assert_eq(r["notes"].size(), 0)
	assert_eq(_types(r["doc"]), _types(doc))


func test_the_new_drums_mirror_and_back() -> void:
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


func test_the_new_drums_clear_each_other() -> void:
	var doc := _kit()
	assert_eq(Overlap.pairs(doc, KitWorld.compute(doc)), [])


func test_the_parts_list_names_them() -> void:
	var labels := []
	for row in PartsList.rows(_kit()):
		labels.append(row["label"])
	for want in ["Sub-kick 20 × 7 in", "Concert floor tom 16 × 16 in", "Sopranino snare 10 × 5 in", "Side snare holder", "Cocktail drum 14 × 22 in"]:
		assert_true(labels.has(want), "%s in %s" % [want, labels])
	var pancake := labels.filter(func(l: String) -> bool: return l.ends_with("× 3 in"))
	assert_eq(pancake.size(), 1, "one 3 in deep tom in %s" % [labels])
