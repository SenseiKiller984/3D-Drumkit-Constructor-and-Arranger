extends TestCase


func test_compatible_free_socket_is_allowed() -> void:
	var doc := FixtureTypes.chain_doc()
	assert_eq(MountRules.can_mount(doc, "fx_disc", "", "post", "top"), "")


func test_full_socket_is_refused() -> void:
	assert_eq(MountRules.can_mount(FixtureTypes.chain_doc(), "fx_disc", "", "arm", "top"), "That mount is already in use.")


func test_moving_the_occupant_onto_its_own_socket_is_allowed() -> void:
	assert_eq(MountRules.can_mount(FixtureTypes.chain_doc(), "fx_disc", "disc", "arm", "top"), "")


func test_wrong_kind_is_refused() -> void:
	var doc := FixtureTypes.chain_doc()
	assert_eq(MountRules.can_mount(doc, "fx_disc", "", "post", "tube"), "A fixture disc can't go on a post tube.")
	assert_true(MountRules.can_mount(doc, "fx_clamp", "clamp", "arm", "top").begins_with("A "))


func test_cycle_is_refused() -> void:
	var doc := FixtureTypes.chain_doc()
	# a clamp moved onto the tube of a post that hangs below it:
	doc["items"].append({"id": "post2", "type": "fx_post", "params": {"height": 100.0}, "placement": KitDoc.mount_placement("arm", "top"), "locked": false})
	assert_eq(MountRules.can_mount(doc, "fx_clamp", "clamp", "post2", "tube"), "A piece can't be mounted on itself or on something mounted on it.")
	assert_true(MountRules.can_mount(doc, "fx_post", "post", "clamp", "out") != "")


func test_missing_parent_or_socket() -> void:
	var doc := FixtureTypes.chain_doc()
	assert_eq(MountRules.can_mount(doc, "fx_disc", "", "ghost", "top"), "That piece no longer exists.")
	assert_eq(MountRules.can_mount(doc, "fx_disc", "", "post", "nope"), "Fixture post has no 'nope' mount.")


func test_tubes_are_unlimited() -> void:
	assert_eq(MountRules.can_mount(FixtureTypes.chain_doc(), "fx_clamp", "", "post", "tube"), "")
