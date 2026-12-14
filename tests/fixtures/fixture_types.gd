class_name FixtureTypes
## Small test-only part types (ids start with "fx_").


class FxPost:
	extends PartType

	func _init() -> void:
		id = "fx_post"
		name = "Fixture post"
		category = "hardware"
		mounts_on = PackedStringArray(["floor"])
		params = [ParamDef.number("height", "Height", "cm", 50, 185, 100)]

	func sockets(p: Dictionary) -> Array[Socket]:
		var h := Units.to_m(p["height"], "cm")
		return [
			Socket.at("top", Socket.CYMBAL_POST, "Post top", Vector3(0, h, 0), Vector3.UP),
			Socket.tube("tube", "Post tube", PackedVector3Array([Vector3.ZERO, Vector3(0, h, 0)]), 0.012),
		]

	func build(_p: Dictionary) -> Node3D:
		return FixtureTypes.box()


class FxDisc:
	extends PartType

	func _init() -> void:
		id = "fx_disc"
		name = "Fixture disc"
		category = "cymbals"
		mounts_on = PackedStringArray([Socket.CYMBAL_POST])
		default_holder = "fx_post"

	func build(_p: Dictionary) -> Node3D:
		return FixtureTypes.box()


class FxClamp:
	extends PartType

	func _init() -> void:
		id = "fx_clamp"
		name = "Fixture clamp"
		category = "hardware"
		mounts_on = PackedStringArray([Socket.TUBE])

	func sockets(_p: Dictionary) -> Array[Socket]:
		return [Socket.at("out", Socket.CLAMP_OUT, "Clamp jaw", Vector3(0, 0, 0.06), Vector3.UP)]

	func build(_p: Dictionary) -> Node3D:
		return FixtureTypes.box()


class FxArm:
	extends PartType

	func _init() -> void:
		id = "fx_arm"
		name = "Fixture arm"
		category = "hardware"
		mounts_on = PackedStringArray([Socket.CLAMP_OUT])

	func sockets(_p: Dictionary) -> Array[Socket]:
		return [Socket.at("top", Socket.CYMBAL_POST, "Arm top", Vector3(0, 0.3, 0), Vector3.UP)]

	func build(_p: Dictionary) -> Node3D:
		return FixtureTypes.box()


class FxRack:
	extends PartType

	func _init() -> void:
		id = "fx_rack"
		name = "Fixture rack"
		category = "hardware"
		mounts_on = PackedStringArray(["floor"])
		params = [ParamDef.boolean("wings", "Wings", true)]

	func sockets(p: Dictionary) -> Array[Socket]:
		if not p["wings"]:
			return []
		return [
			Socket.tube("wing_left", "Left wing", PackedVector3Array([Vector3(-0.1, 1, 0), Vector3(-0.6, 1, 0)]), 0.02).with_mirror("wing_right"),
			Socket.tube("wing_right", "Right wing", PackedVector3Array([Vector3(0.1, 1, 0), Vector3(0.6, 1, 0)]), 0.02).with_mirror("wing_left"),
		]

	func build(_p: Dictionary) -> Node3D:
		return FixtureTypes.box()


static func box() -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(0.05, 0.05, 0.05), null))
	return n


static func register() -> void:
	for t in [FxPost.new(), FxDisc.new(), FxClamp.new(), FxArm.new(), FxRack.new()]:
		if PartRegistry.get_type(t.id) == null:
			PartRegistry.register(t)


## post (floor, 100 cm) → clamp on its tube at along 0.5, spin 90 → arm → disc.
static func chain_doc() -> Dictionary:
	var d := KitDoc.new_doc("Chain")
	d["items"] = [
		{"id": "post", "type": "fx_post", "params": {"height": 100.0}, "placement": KitDoc.floor_placement(0, 0), "locked": false},
		{"id": "clamp", "type": "fx_clamp", "params": {}, "placement": KitDoc.mount_placement("post", "tube", 0.5, 90), "locked": false},
		{"id": "arm", "type": "fx_arm", "params": {}, "placement": KitDoc.mount_placement("clamp", "out"), "locked": false},
		{"id": "disc", "type": "fx_disc", "params": {}, "placement": KitDoc.mount_placement("arm", "top"), "locked": false},
	]
	return d


static func doc_with(items: Array) -> Dictionary:
	var d := KitDoc.new_doc("Test")
	for it in items:
		if not it.has("locked"):
			it["locked"] = false
		d["items"].append(it)
	return d
