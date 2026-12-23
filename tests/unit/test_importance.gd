extends TestCase


func _first(doc: Dictionary, type_id: String) -> String:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	fail("no %s in the kit" % type_id)
	return ""


func test_every_playable_type_has_a_starting_value() -> void:
	var playable := 0
	for t in Catalog._types():
		if not t.strike_points(t.defaults()).is_empty():
			playable += 1
			assert_true(Importance.STARTING.has(t.id), "%s has a starting value" % t.id)
			assert_has(Importance.VALUES, Importance.STARTING.get(t.id, ""))
			assert_true(Importance.playable(t.id), t.id)
		else:
			assert_false(Importance.playable(t.id), t.id)
	assert_eq(playable, 59)
	assert_eq(Importance.STARTING.size(), 59, "no starting value for a piece nobody plays")


func test_labels_and_weights() -> void:
	for v in Importance.VALUES:
		assert_true(Importance.LABELS.has(v), v)
		assert_true(Importance.WEIGHTS.has(v), v)
	assert_eq(Importance.LABELS["every_bar"], "Every bar")
	assert_eq(Importance.WEIGHTS, {"every_bar": 4.0, "often": 2.0, "sometimes": 1.0, "rarely": 0.25})


func test_starting_values_follow_the_spec() -> void:
	var cases := {"kick_pedal": "every_bar", "hihat_stand": "every_bar", "hihat_pad": "every_bar",
		"ride_cymbal": "often", "crash_ride_cymbal": "often", "ride_pad": "often", "conga": "often", "nagado_daiko": "often",
		"rack_tom": "sometimes", "floor_tom": "sometimes", "crash_cymbal": "sometimes", "side_snare": "sometimes",
		"remote_hihat_pedal": "sometimes", "cymbal_pad": "sometimes",
		"splash_cymbal": "rarely", "china_cymbal": "rarely", "cowbell": "rarely", "gong": "rarely", "multi_pad": "rarely"}
	for id in cases:
		assert_eq(Importance.STARTING.get(id, ""), cases[id], id)


func test_only_the_first_snare_and_hihat_start_at_every_bar() -> void:
	var doc := StarterKits.build("Fusion")   # two snare drums, two hi-hat cymbals
	var seen := {}
	var count := 0
	for it in doc["items"]:
		if it["type"] in ["snare_drum", "hihat_cymbals"]:
			assert_eq(Importance.of(doc, it), "sometimes" if seen.has(it["type"]) else "every_bar", it["type"])
			seen[it["type"]] = true
			count += 1
	assert_eq(count, 4)


func test_mesh_pad_on_a_snare_stand_starts_at_every_bar() -> void:
	var b := KitBuilder.new()
	var snare_stand := b.on_floor("snare_stand", 0, 0)
	var in_basket := b.on(snare_stand, "basket", "mesh_pad")
	var tom_stand := b.on_floor("tom_stand", 60, 0)
	var on_post := b.on(tom_stand, "post", "mesh_pad")
	var doc := b.doc("Pads")
	assert_eq(MountRules.can_mount(doc, "mesh_pad", in_basket, snare_stand, "basket"), "")
	assert_eq(MountRules.can_mount(doc, "mesh_pad", on_post, tom_stand, "post"), "")
	assert_eq(Importance.of(doc, KitDoc.find_item(doc, in_basket)), "every_bar")
	assert_eq(Importance.of(doc, KitDoc.find_item(doc, on_post)), "sometimes")


func test_stands_and_the_throne_have_none() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var checked := 0
	for it in doc["items"]:
		if it["type"] in ["throne", "snare_stand", "boom_cymbal_stand", "kick_drum", "double_tom_holder"]:
			assert_eq(Importance.of(doc, it), "", it["type"])
			checked += 1
	assert_true(checked > 0)
	assert_eq(Importance.of(doc, {"id": "x", "type": "laser_harp", "importance": "often"}), "")


func test_of_reads_the_items_own_valid_value() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var ride := KitDoc.find_item(doc, _first(doc, "ride_cymbal"))
	ride["importance"] = "rarely"
	assert_eq(Importance.of(doc, ride), "rarely")
	ride["importance"] = "loud"
	assert_eq(Importance.of(doc, ride), "often")
	assert_eq(Importance.clean("sometimes"), "sometimes")
	assert_eq(Importance.clean("loud"), "")
	assert_eq(Importance.clean(4), "")
	assert_eq(Importance.clean(null), "")


func test_set_importance_is_one_undo_step() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var ride := _first(store.doc, "ride_cymbal")
	var floor_tom := _first(store.doc, "floor_tom")
	var reasons: Array = []
	store.changed.connect(func(r: String) -> void: reasons.append(r))
	store.set_importance(PackedStringArray([ride, floor_tom]), "every_bar")
	assert_eq(reasons, ["importance"])
	assert_eq(Importance.of(store.doc, KitDoc.find_item(store.doc, ride)), "every_bar")
	assert_eq(Importance.of(store.doc, KitDoc.find_item(store.doc, floor_tom)), "every_bar")
	assert_true(store.undo())
	assert_false(store.can_undo())
	assert_eq(Importance.of(store.doc, KitDoc.find_item(store.doc, ride)), "often")
	assert_eq(Importance.of(store.doc, KitDoc.find_item(store.doc, floor_tom)), "sometimes")


func test_set_importance_ignores_bad_values_and_stands() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var ride := _first(store.doc, "ride_cymbal")
	var stand := _first(store.doc, "snare_stand")
	var reasons: Array = []
	store.changed.connect(func(r: String) -> void: reasons.append(r))
	store.set_importance(PackedStringArray([ride]), "loud")
	store.set_importance(PackedStringArray([stand, "gone"]), "often")
	store.set_importance(PackedStringArray([ride]), "often")   # what it already is
	assert_false(store.can_undo())
	assert_eq(reasons, [])
	assert_false(KitDoc.find_item(store.doc, ride).has("importance"))
	assert_false(KitDoc.find_item(store.doc, stand).has("importance"))
	store.set_importance(PackedStringArray([stand, ride]), "rarely")
	assert_false(KitDoc.find_item(store.doc, stand).has("importance"))
	assert_eq(KitDoc.find_item(store.doc, ride)["importance"], "rarely")


func test_locked_pieces_can_change_importance() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var ride := _first(store.doc, "ride_cymbal")
	store.set_locked(PackedStringArray([ride]), true)
	store.set_importance(PackedStringArray([ride]), "sometimes")
	assert_eq(Importance.of(store.doc, KitDoc.find_item(store.doc, ride)), "sometimes")


func test_copies_and_mirror_keep_importance() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var ride := _first(store.doc, "ride_cymbal")
	store.set_importance(PackedStringArray([ride]), "rarely")
	var copies := store.duplicate_items(PackedStringArray([ride]))
	assert_eq(copies.size(), 1)
	if copies.size() == 1:
		assert_eq(Importance.of(store.doc, KitDoc.find_item(store.doc, copies[0])), "rarely")
	store.mirror_kit()
	assert_eq(Importance.of(store.doc, KitDoc.find_item(store.doc, ride)), "rarely")


## A copy plays like its source, though it isn't the first of its type.
func test_copy_of_the_first_snare_keeps_every_bar() -> void:
	for type_id in ["snare_drum", "hihat_cymbals"]:
		var store := KitStore.new(StarterKits.build("Rock 5-piece"))
		var source := _first(store.doc, type_id)
		var copies := store.duplicate_items(PackedStringArray([source]))
		assert_eq(copies.size(), 1, type_id)
		if copies.size() == 1:
			var copy := KitDoc.find_item(store.doc, copies[0])
			assert_eq(Importance.of(store.doc, copy), "every_bar", type_id)
			assert_eq(copy.get("importance"), "every_bar", type_id)
		assert_false(KitDoc.find_item(store.doc, source).has("importance"), "the source is left alone")


## What a copied stand carries keeps its value too; stands get no key.
func test_copying_a_stand_keeps_what_it_carries() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var snare_stand: String = KitDoc.find_item(store.doc, _first(store.doc, "snare_drum"))["placement"]["parent"]
	var copies := store.duplicate_items(PackedStringArray([snare_stand]))
	assert_eq(copies.size(), 1)
	if copies.size() != 1:
		return
	assert_false(KitDoc.find_item(store.doc, copies[0]).has("importance"))
	var carried := KitDoc.children_of(store.doc, copies[0])
	assert_eq(carried.size(), 1)
	for id in carried:
		assert_eq(KitDoc.find_item(store.doc, id).get("importance"), "every_bar")
