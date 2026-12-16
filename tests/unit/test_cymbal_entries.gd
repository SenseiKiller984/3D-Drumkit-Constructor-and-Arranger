extends TestCase
## One catalog entry per cymbal type, each with its own sizes, type settings,
## extras, label and search words.

const IN := 0.0254
# id: [name, subcategory, min, max, default size, holes default, low volume offered]
const TABLE := {
	"crash_cymbal": ["Crash cymbal", "Crashes & splashes", 8.0, 24.0, 18.0, "none", true],
	"splash_cymbal": ["Splash cymbal", "Crashes & splashes", 4.0, 14.0, 10.0, "none", true],
	"crash_ride_cymbal": ["Crash/ride cymbal", "Crashes & splashes", 16.0, 24.0, 20.0, "none", true],
	"ride_cymbal": ["Ride cymbal", "Rides", 16.0, 26.0, 20.0, "none", true],
	"china_cymbal": ["China cymbal", "Chinas & effects", 6.0, 26.0, 18.0, "none", true],
	"pang_cymbal": ["Pang cymbal", "Chinas & effects", 12.0, 22.0, 18.0, "none", false],
	"swish_cymbal": ["Swish cymbal", "Chinas & effects", 14.0, 24.0, 20.0, "none", false],
	"effect_cymbal": ["Effect cymbal", "Chinas & effects", 6.0, 22.0, 16.0, "trash", false],
	"bell_cymbal": ["Bell cymbal", "Bells & chimes", 4.0, 12.0, 8.0, "none", false],
}


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _label(id: String, over: Dictionary) -> String:
	var t := _t(id)
	return t.parts_label(t.defaults().merged(over, true), "in")


## The top surface's rise at the edge above its lowest point on the bow.
func _edge_rise(kind: String, size_in: float) -> float:
	var prof := CymbalMesh.profile(kind, size_in, "medium")
	var low := INF
	var edge := 0.0
	for i in prof.size():
		if i > 0 and prof[i].x < prof[i - 1].x:
			break
		low = minf(low, prof[i].y)
		edge = prof[i].y
	return edge - low


func test_every_cymbal_type_has_its_own_entry() -> void:
	assert_eq(Cymbal.SINGLES.size(), 9)
	for id in TABLE:
		var t := _t(id)
		assert_true(t != null, id)
		assert_eq(t.category, "cymbals", id)
		assert_eq(t.subcategory, TABLE[id][1], id)
		assert_eq(t.name, TABLE[id][0], id)
		assert_true(Cymbal.is_single(id), id)
		assert_eq(Array(t.mounts_on), [Socket.CYMBAL_POST], id)
		assert_eq(t.default_holder, "boom_cymbal_stand", id)
	assert_true(_t("cymbal") == null, "the old catch-all entry is gone")
	assert_false(Cymbal.is_single("hihat_cymbals"))


func test_sizes_and_defaults_match_the_table() -> void:
	for id in TABLE:
		var t := _t(id)
		var row: Array = TABLE[id]
		var size := t.param("size")
		assert_eq(size.min_value, row[2], id)
		assert_eq(size.max_value, row[3], id)
		assert_eq(size.default_value, row[4], id)
		assert_eq(size.step, 1.0, id)
		var d := t.defaults()
		assert_eq(d["weight"], "medium", id)
		assert_eq(d["holes"], row[5], id)
		assert_eq(t.param("holes").option_values(), ["none", "o_zone", "trash", "perforated"], id)
		assert_eq(t.param("holes").group, "Extras", id)
		assert_eq(t.param("low_volume") != null, row[6], id)
		assert_eq(d["rivets"], id == "swish_cymbal", id)
		assert_eq(t.param("rivets").label, "Rivets (sizzle)", id)
		assert_false(d["inverted"], id)
		assert_eq(t.param("finish").group, "Finish", id)
	assert_eq(_t("ride_cymbal").param("kind").option_values(), ["standard", "flat", "mega_bell"])
	assert_eq(_t("ride_cymbal").param("kind").label, "Type")
	assert_eq(_t("bell_cymbal").param("kind").option_values(), ["bell", "zil_bel", "ice_bell"])
	assert_true(_t("crash_cymbal").param("kind") == null)


func test_each_entry_builds_to_its_size() -> void:
	for id in TABLE:
		var t := _t(id)
		var kinds: Array = t.param("kind").option_values() if t.param("kind") != null else [""]
		for kind in kinds:
			for size in [TABLE[id][2], TABLE[id][3]]:
				var p := t.defaults()
				if kind != "":
					p["kind"] = kind
				p["size"] = size
				var n := t.build(p)
				assert_near(MeshKit.aabb_of(n).size.x, size * IN, 0.004, "%s %s %s" % [id, kind, size])
				n.free()


func test_mega_bell_is_bigger_than_a_standard_bell() -> void:
	# Profiles sit on the bell's underside, so a bell's height is its top
	# above the top surface where the bell meets the bow.
	var bell_h := func(kind: String) -> float:
		var prof := CymbalMesh.profile(kind, 21, "medium")
		var rb: float = CymbalMesh.SHAPES[kind][0] * 21 * IN * 0.5
		return CymbalMesh.top_y(prof) - CymbalMesh.surface_y(prof, rb)
	assert_true(bell_h.call("mega_ride") > bell_h.call("ride"), "taller")
	assert_true(CymbalMesh.SHAPES["mega_ride"][0] > CymbalMesh.SHAPES["ride"][0], "wider")
	assert_eq(Cymbal.mesh_kind("ride_cymbal", {"kind": "mega_bell"}), "mega_ride")
	assert_eq(Cymbal.mesh_kind("ride_cymbal", {"kind": "flat"}), "flat_ride")
	assert_eq(Cymbal.mesh_kind("ride_cymbal", {"kind": "standard"}), "ride")
	assert_eq(Cymbal.mesh_kind("bell_cymbal", {"kind": "zil_bel"}), "zil_bel")
	assert_eq(Cymbal.mesh_kind("pang_cymbal", {}), "pang")


func test_pang_turns_up_less_than_china() -> void:
	var pang := _edge_rise("pang", 18)
	var china := _edge_rise("china", 18)
	assert_true(pang > 0.0, "pang turns up: %s" % pang)
	assert_true(pang < china, "less than china: %s vs %s" % [pang, china])


func test_labels() -> void:
	assert_eq(_label("crash_cymbal", {}), "Crash cymbal 18 in")
	assert_eq(_label("ride_cymbal", {"kind": "flat"}), "Flat ride cymbal 20 in")
	assert_eq(_label("ride_cymbal", {"kind": "mega_bell", "size": 21.0}), "Mega-bell ride cymbal 21 in")
	assert_eq(_label("ride_cymbal", {}), "Ride cymbal 20 in")
	assert_eq(_label("bell_cymbal", {"kind": "zil_bel", "size": 7.0}), "Zil-Bel 7 in")
	assert_eq(_label("bell_cymbal", {"kind": "ice_bell"}), "Ice bell 8 in")
	assert_eq(_label("bell_cymbal", {}), "Bell cymbal 8 in")
	assert_eq(_label("swish_cymbal", {}), "Swish cymbal 20 in with rivets")
	assert_eq(_label("effect_cymbal", {}), "Effect cymbal 16 in with trash holes")
	assert_eq(_label("crash_cymbal", {"low_volume": true, "holes": "o_zone", "rivets": true}), "Crash cymbal 18 in, low volume, with O-Zone holes and rivets")
	assert_eq(_label("china_cymbal", {"holes": "perforated"}), "China cymbal 18 in with perforations")


## Search also reads the section a part is in, its switches and its type and
## option names, ignores hyphens and spaces, and takes the words in any order.
func test_search_finds_settings_sections_and_spellings() -> void:
	var finds := {
		"hand cymbals": ["clash_cymbals"], "marching cymbals": ["clash_cymbals"], "concert cymbals": ["clash_cymbals"],
		"low volume": ["crash_cymbal", "ride_cymbal", "hihat_cymbals"], "jingle": ["ride_cymbal", "hihat_cymbals"],
		"chain": ["crash_cymbal"], "zil bel": ["bell_cymbal"], "zilbel": ["bell_cymbal"], "mega bell": ["ride_cymbal"],
		"o zone": ["crash_cymbal"], "ozone": ["crash_cymbal"], "hihat pad": ["hihat_pad"], "hihat": ["hihat_cymbals"],
		"upside down": ["crash_cymbal"],
	}
	for q in finds:
		for id in finds[q]:
			assert_true(CatalogPanel.matches(_t(id), q), "'%s' finds %s" % [q, id])
	# Sizes and other measurements are not names: "size" doesn't find every part.
	assert_false(CatalogPanel.matches(_t("crash_cymbal"), "size"))
	assert_false(CatalogPanel.matches(_t("crash_cymbal"), "snare"))


func test_search_finds_them_by_their_usual_names() -> void:
	assert_true(CatalogPanel.matches(_t("effect_cymbal"), "o-zone"))
	assert_true(CatalogPanel.matches(_t("effect_cymbal"), "trash"))
	assert_true(CatalogPanel.matches(_t("effect_cymbal"), "perforated"))
	assert_true(CatalogPanel.matches(_t("ride_cymbal"), "sizzle"))
	assert_true(CatalogPanel.matches(_t("ride_cymbal"), "mega"))
	assert_true(CatalogPanel.matches(_t("ride_cymbal"), "flat"))
	assert_true(CatalogPanel.matches(_t("bell_cymbal"), "zil"))
	assert_true(CatalogPanel.matches(_t("bell_cymbal"), "ice bell"))
	assert_true(CatalogPanel.matches(_t("pang_cymbal"), "pang"))
	assert_true(CatalogPanel.matches(_t("pang_cymbal"), "china-like"))


func test_new_cymbal_entries_route_like_the_old_one() -> void:
	var d := KitDoc.new_doc()
	d["items"] = [
		{"id": "seat", "type": "throne", "params": _t("throne").defaults(), "placement": KitDoc.floor_placement(0, 0.4), "locked": false},
		{"id": "rack", "type": "drum_rack", "params": _t("drum_rack").defaults(), "placement": KitDoc.floor_placement(0, -0.7), "locked": false},
	]
	var types := func(r: Dictionary) -> Array: return r["specs"].map(func(s): return s["type"])
	assert_eq(types.call(PlanAdd.plan(d, "pang_cymbal", "rack", Vector2.ZERO)), ["multi_clamp", "cymbal_arm", "pang_cymbal"])
	assert_eq(types.call(PlanAdd.plan(d, "ride_cymbal", "", Vector2(1.0, 0.0))), ["boom_cymbal_stand", "ride_cymbal"])


func test_catalog_lists_cymbal_subcategories_in_order() -> void:
	var seen: Array = []
	for t in Catalog._types():
		if t.category == "cymbals" and not seen.has(t.subcategory):
			seen.append(t.subcategory)
	assert_eq(seen.slice(0, 6), ["Crashes & splashes", "Rides", "Chinas & effects", "Bells & chimes", "Hi-hats", "Stacks"])
	assert_eq(seen[seen.size() - 1], "Gongs")
