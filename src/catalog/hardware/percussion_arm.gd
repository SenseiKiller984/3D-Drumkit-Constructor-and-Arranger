class_name PercussionArm
extends PartType
## Short arm for a clamp: a rod `angle` down from straight up toward local -Z,
## ending in an upright post for a cowbell, block or tambourine.

const POST := 0.06


func _init() -> void:
	id = "percussion_arm"
	name = "Percussion arm"
	category = "hardware"
	subcategory = "Clamps & arms"
	description = "Short arm with an upright post for cowbells, blocks and tambourines."
	mounts_on = PackedStringArray([Socket.CLAMP_OUT])
	params = [
		ParamDef.number("length", "Length", "cm", 10, 30, 20),
		ParamDef.number("angle", "Angle (0 = up, 90 = level)", "deg", 0, 90, 45),
		HardwareCommon.finish_param(),
	]


func _tip(p: Dictionary) -> Vector3:
	return HardwareCommon.arm_dir(p["angle"], 0.0) * Units.to_m(p["length"], "cm")


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("post", Socket.PERCUSSION_POST, "Post", _tip(p) + Vector3(0, POST, 0), Vector3.UP)]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "PercussionArm"
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	root.add_child(MeshKit.tube(Vector3(0, -0.02, 0), Vector3.ZERO, 0.009, hw, 10))
	root.add_child(MeshKit.sphere(0.013, hw, 10))
	root.add_child(MeshKit.tube(Vector3.ZERO, _tip(p), 0.0075, hw, 10))
	var knuckle := MeshKit.sphere(0.012, hw, 10)
	knuckle.position = _tip(p)
	root.add_child(knuckle)
	root.add_child(MeshKit.tube(_tip(p), _tip(p) + Vector3(0, POST, 0), 0.006, hw, 10))
	return root
