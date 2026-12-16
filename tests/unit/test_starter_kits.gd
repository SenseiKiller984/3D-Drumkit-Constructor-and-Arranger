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
	assert_eq(count.get("crash_cymbal"), 2)
	assert_eq(count.get("ride_cymbal"), 1)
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


# --- every starter ---------------------------------------------------------

func _count(d: Dictionary) -> Dictionary:
	var count := {}
	for it in d["items"]:
		count[it["type"]] = count.get(it["type"], 0) + 1
	return count


func _sizes(d: Dictionary, type_id: String, key: String) -> Array:
	var out := []
	for it in d["items"]:
		if it["type"] == type_id:
			out.append(it["params"][key])
	out.sort()
	return out


func _kinds(d: Dictionary) -> Array:
	var out := []
	for it in d["items"]:
		if Cymbal.is_single(it["type"]):
			out.append(Cymbal.mesh_kind(it["type"], it["params"]))
	out.sort()
	return out


## Every item's strike points in `m` are those of `d` reflected in x = c.
func _all_strike_points_reflect(d: Dictionary, m: Dictionary, c: float, eps: float) -> bool:
	var xd: Dictionary = KitWorld.compute(d)["xforms"]
	var xm: Dictionary = KitWorld.compute(m)["xforms"]
	for it in d["items"]:
		var mi := KitDoc.find_item(m, it["id"])
		if mi.is_empty():
			fail("item %s missing after mirroring" % it["id"])
			return false
		var t := PartRegistry.get_type(it["type"])
		var want: Array[Vector3] = []
		for sp in t.strike_points(it["params"]):
			var p: Vector3 = (xd[it["id"]] as Transform3D) * (sp["pos"] as Vector3)
			want.append(Vector3(2.0 * c - p.x, p.y, p.z))
		var got: Array[Vector3] = []
		for sp in t.strike_points(mi["params"]):
			got.append((xm[mi["id"]] as Transform3D) * (sp["pos"] as Vector3))
		if want.size() != got.size():
			fail("%s: %d strike points, %d after mirroring" % [it["type"], want.size(), got.size()])
			return false
		for w in want:
			var best := INF
			for g in got:
				best = minf(best, w.distance_to(g))
			if best > eps:
				fail("%s: a strike point moved %.4f m off its reflection" % [it["type"], best])
				return false
	return true


func test_names() -> void:
	assert_eq(StarterKits.names(), PackedStringArray(["Jazz 4-piece", "Rock 5-piece", "Fusion", "Metal double-kick", "Hybrid"]))


func test_every_starter_is_clean() -> void:
	for kit in StarterKits.names():
		var d := StarterKits.build(kit)
		d["drummer"]["visible"] = true
		var w := KitWorld.compute(d)
		assert_eq(Array(w["orphans"]).size(), 0, kit)
		var warnings := KitWarnings.compute(d, w)
		assert_eq(warnings.size(), 0, "%s: %s" % [kit, str(warnings.map(func(x: Dictionary) -> String: return x["message"]))])
		var r := KitFile.parse(KitFile.serialize(d))
		assert_eq(r["notes"].size(), 0, "%s file notes: %s" % [kit, str(r.get("notes"))])


## Mirror is one click away, and refused when it would put pieces through
## each other: every starter mirrors clean.
func test_mirrored_starters_are_clean() -> void:
	for kit in StarterKits.names():
		var d := KitMirror.mirrored(StarterKits.build(kit))
		d["drummer"]["visible"] = true
		var warnings := KitWarnings.compute(d, KitWorld.compute(d))
		assert_eq(warnings.size(), 0, "%s mirrored: %s" % [kit, str(warnings.map(func(x: Dictionary) -> String: return x["message"]))])


func test_mirrored_starters_reflect_every_strike_point() -> void:
	for kit in StarterKits.names():
		var d := StarterKits.build(kit)
		var m := KitMirror.mirrored(d)
		var c: float = KitDoc.first_throne(d)["placement"]["x"]
		assert_true(_all_strike_points_reflect(d, m, c, 0.001), kit)


func test_every_starter_strikes_above_the_floor() -> void:
	for kit in StarterKits.names():
		var d := StarterKits.build(kit)
		var xf: Dictionary = KitWorld.compute(d)["xforms"]
		for it in d["items"]:
			for sp in PartRegistry.get_type(it["type"]).strike_points(it["params"]):
				var p: Vector3 = xf[it["id"]] * (sp["pos"] as Vector3)
				assert_true(p.y > 0.0, "%s: %s below the floor" % [kit, it["type"]])


func test_jazz_contents() -> void:
	var d := StarterKits.build("Jazz 4-piece")
	var c := _count(d)
	assert_eq(_sizes(d, "kick_drum", "diameter"), [18.0])
	assert_eq(_sizes(d, "kick_drum", "depth"), [14.0])
	assert_eq(_sizes(d, "snare_drum", "depth"), [5.0])
	assert_eq(_sizes(d, "rack_tom", "diameter"), [12.0])
	assert_eq(_sizes(d, "floor_tom", "diameter"), [14.0])
	assert_eq(_sizes(d, "hihat_cymbals", "size"), [14.0])
	assert_eq(_kinds(d), ["crash_ride", "ride"])
	assert_eq(c.get("straight_cymbal_stand"), 2)
	var tom := KitDoc.find_item(d, d["items"].filter(func(it): return it["type"] == "rack_tom")[0]["id"])
	var kick_id: String = d["items"].filter(func(it): return it["type"] == "kick_drum")[0]["id"]
	var arm := KitDoc.find_item(d, tom["placement"]["parent"])
	assert_eq(arm["placement"]["parent"], kick_id, "the rack tom sits on the bass drum")


func test_fusion_contents() -> void:
	var d := StarterKits.build("Fusion")
	var c := _count(d)
	assert_eq(_sizes(d, "kick_drum", "diameter"), [20.0])
	assert_eq(_sizes(d, "snare_drum", "diameter"), [10.0, 14.0])
	assert_eq(_sizes(d, "rack_tom", "diameter"), [8.0, 10.0, 12.0])
	assert_eq(_sizes(d, "floor_tom", "diameter"), [14.0])
	assert_eq(_sizes(d, "hihat_cymbals", "size"), [13.0, 13.0])
	assert_eq(c.get("closed_hihat_arm"), 1)
	assert_eq(c.get("cymbal_stack"), 1)
	assert_eq(_kinds(d), ["crash", "crash", "ride", "splash"])


func test_metal_contents() -> void:
	var d := StarterKits.build("Metal double-kick")
	var c := _count(d)
	assert_eq(c.get("drum_rack"), 1)
	assert_eq(_sizes(d, "kick_drum", "diameter"), [22.0])
	var pedal: Dictionary = d["items"].filter(func(it): return it["type"] == "kick_pedal")[0]
	assert_eq(pedal["params"]["style"], "double")
	assert_eq(_sizes(d, "snare_drum", "depth"), [6.5])
	assert_eq(_sizes(d, "rack_tom", "diameter"), [10.0, 12.0, 13.0])
	assert_eq(_sizes(d, "floor_tom", "diameter"), [16.0, 18.0])
	assert_eq(c.get("remote_hihat_pedal"), 1)
	assert_eq(c.get("remote_hihat_top"), 1)
	assert_eq(c.get("hihat_stand", 0), 0)
	assert_eq(_sizes(d, "tube_toms", "count"), [4.0, 4.0], "eight tubes in two banks of four")
	assert_eq(c.get("gong"), 1)
	assert_eq(c.get("gong_stand"), 1)
	assert_true(_kinds(d).count("china") >= 1 and _kinds(d).count("crash") >= 2 and _kinds(d).has("ride"), str(_kinds(d)))
	# Every cymbal hangs from the rack.
	var rack_id: String = d["items"].filter(func(it): return it["type"] == "drum_rack")[0]["id"]
	for it in d["items"]:
		if Cymbal.is_single(it["type"]):
			var root: Dictionary = it
			while root["placement"]["kind"] == "mount":
				root = KitDoc.find_item(d, root["placement"]["parent"])
			assert_eq(root["id"], rack_id, "cymbal on the rack")
	# The rack toms hang from the rack too.
	for it in d["items"]:
		if it["type"] == "rack_tom":
			var root: Dictionary = it
			while root["placement"]["kind"] == "mount":
				root = KitDoc.find_item(d, root["placement"]["parent"])
			assert_eq(root["id"], rack_id, "rack tom on the rack")


func test_hybrid_contents() -> void:
	var d := StarterKits.build("Hybrid")
	var c := _count(d)
	assert_eq(c.get("kick_drum"), 1)
	assert_eq(c.get("snare_drum"), 1)
	assert_eq(c.get("rack_tom"), 1)
	assert_eq(c.get("floor_tom"), 1)
	assert_eq(c.get("mesh_pad"), 1)
	assert_eq(c.get("multi_pad"), 1)
	assert_eq(c.get("cymbal_pad"), 1)
	assert_eq(c.get("kick_trigger_pad"), 1)
	assert_eq(c.get("kick_pedal"), 2)
	assert_eq(c.get("drum_module"), 1)
	var trigger_id: String = d["items"].filter(func(it): return it["type"] == "kick_trigger_pad")[0]["id"]
	assert_true(d["items"].any(func(it): return it["type"] == "kick_pedal" and it["placement"].get("parent", "") == trigger_id), "the trigger pad has its own pedal")
