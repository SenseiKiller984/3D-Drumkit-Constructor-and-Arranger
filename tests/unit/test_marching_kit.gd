extends TestCase
## Batch 3's marching drums together in one kit, added the way the app adds
## them: saved and opened, mirrored, clear of each other, and in the parts list.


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
	var store := KitStore.new(KitBuilder.new().doc("Marching"))
	_add(store, "throne", "", Vector2(0, 60))
	_add(store, "marching_snare", "", Vector2(0, 10))
	_add(store, "marching_tenors", "", Vector2(100, -50), {"set": "sextets"})
	_add(store, "marching_bass", "", Vector2(-110, -40))
	return store.doc


func _types(doc: Dictionary) -> Array:
	var out := []
	for it in doc["items"]:
		out.append(it["type"])
	return out


func _first(doc: Dictionary, type_id: String) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it
	return {}


func test_the_kit_holds_every_marching_piece() -> void:
	var types := _types(_kit())
	for t in ["throne", "snare_stand", "marching_snare", "marching_tenors", "marching_bass"]:
		assert_true(types.has(t), "%s in %s" % [t, types])


## Compared as saved text: spots come in as Vector2 (32-bit), which the file
## rounds, so 0.600000024 m saves and opens as 0.6.
func test_marching_kit_saves_and_opens_unchanged() -> void:
	var doc := _kit()
	var text := KitFile.serialize(doc)
	var r := KitFile.parse(text)
	assert_eq(r.get("error", ""), "")
	assert_eq(KitFile.serialize(r["doc"]), text)
	assert_eq(r["notes"].size(), 0)
	assert_eq(_types(r["doc"]), _types(doc))


func test_marching_kit_mirrors_and_back() -> void:
	var a := _kit()
	var once := KitMirror.mirrored(a)
	assert_eq(_first(a, "marching_tenors")["params"]["layout"], "right")
	assert_eq(_first(once, "marching_tenors")["params"]["layout"], "left", "mirrored tenors play left-handed")
	var b := KitMirror.mirrored(once)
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


func test_marching_kit_pieces_clear_each_other() -> void:
	var doc := _kit()
	assert_eq(Overlap.pairs(doc, KitWorld.compute(doc)), [])


func test_the_parts_list_names_them() -> void:
	var labels := []
	for row in PartsList.rows(_kit()):
		labels.append(row["label"])
	for want in ["Marching snare 14 × 12 in", "Sextet tenors 6/6/10/12/13/14 in", "Marching bass drum 22 × 14 in"]:
		assert_true(labels.has(want), "%s in %s" % [want, labels])
