extends TestCase
## Starter kits load cleanly and contain what their names promise.


func test_rock_kit_loads_cleanly() -> void:
	var d := StarterKits.build("Rock 5-piece")
	var r := KitFile.parse(KitFile.serialize(d))
	assert_false(r.has("error"))
	assert_eq(r["notes"].size(), 0, str(r.get("notes")))
	assert_eq(Array(KitWorld.compute(d)["orphans"]).size(), 0)


func test_rock_kit_contents() -> void:
	var d := StarterKits.build("Rock 5-piece")
	var count := {}
	for it in d["items"]:
		count[it["type"]] = count.get(it["type"], 0) + 1
	assert_eq(count.get("throne"), 1)
	assert_eq(count.get("kick_drum"), 1)
	assert_eq(count.get("kick_pedal"), 1)
	assert_eq(count.get("snare_drum"), 1)
	assert_eq(count.get("hihat_cymbals"), 1)
	assert_eq(count.get("rack_tom"), 2)
	assert_eq(count.get("floor_tom"), 1)
	assert_eq(count.get("cymbal"), 3)
	assert_eq(count.get("boom_cymbal_stand"), 3)
	assert_eq(count.get("double_tom_holder"), 1)
	assert_has(StarterKits.names(), "Rock 5-piece")


func test_rock_kit_pieces_stay_above_the_floor() -> void:
	var d := StarterKits.build("Rock 5-piece")
	var xf: Dictionary = KitWorld.compute(d)["xforms"]
	for it in d["items"]:
		var t := PartRegistry.get_type(it["type"])
		for sp in t.strike_points(it["params"]):
			var w: Vector3 = xf[it["id"]] * (sp["pos"] as Vector3)
			assert_true(w.y > 0.0, "%s strike point below floor: %s" % [it["type"], w])


func test_kit_builder_merges_defaults() -> void:
	var b := KitBuilder.new()
	var k := b.on_floor("kick_drum", 10, -90, 0, {"tom_mount": true})
	var h := b.on(k, "mount", "tom_arm")
	var d := b.doc("Test")
	assert_eq(d["name"], "Test")
	var kick := KitDoc.find_item(d, k)
	assert_eq(kick["params"]["diameter"], 22.0)
	assert_true(kick["params"]["tom_mount"])
	assert_near(kick["placement"]["x"], 0.10, 1e-9)
	assert_near(kick["placement"]["z"], -0.90, 1e-9)
	assert_eq(KitDoc.find_item(d, h)["placement"]["parent"], k)
