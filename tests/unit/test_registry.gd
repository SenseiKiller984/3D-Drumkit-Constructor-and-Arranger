extends TestCase


func _fixture(id: String, category: String) -> PartType:
	var t := PartType.new()
	t.id = id
	t.name = id
	t.category = category
	t.mounts_on = PackedStringArray(["floor"])
	t.params = [ParamDef.number("size", "Size", "in", 6, 26, 18)]
	return t


func test_registry_orders_and_finds() -> void:
	PartRegistry.clear()
	PartRegistry.register(_fixture("zz_cymbal", "cymbals"))
	PartRegistry.register(_fixture("aa_stand", "hardware"))
	PartRegistry.register(_fixture("kick", "drums"))
	assert_eq(PartRegistry.all().map(func(t): return t.id), ["kick", "zz_cymbal", "aa_stand"])
	assert_eq(PartRegistry.get_type("nope"), null)
	assert_eq(PartRegistry.get_type("kick").category, "drums")


func test_part_type_helpers() -> void:
	var t := _fixture("kick", "drums")
	assert_eq(t.defaults(), {"size": 18.0})
	assert_eq(t.param("size").max_value, 26.0)
	assert_eq(t.param("missing"), null)
	assert_true(t.is_floor())
	assert_eq(t.socket({}, "none"), null)
	assert_eq(t.parts_label({}, "in"), "kick")
	assert_eq(t.mount_offset({}), Transform3D.IDENTITY)
