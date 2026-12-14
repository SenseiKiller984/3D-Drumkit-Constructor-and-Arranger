class_name TomArm
extends PartType
## L-shaped tom arm for a clamp or a bass drum mount: up by `height`, out by
## `reach` toward local -Z, then the tilted post the tom's bracket slides onto.


func _init() -> void:
	id = "tom_arm"
	name = "Tom arm"
	category = "hardware"
	subcategory = "Clamps & arms"
	description = "L-arm for one tom, on a multi-clamp or a bass drum mount."
	mounts_on = PackedStringArray([Socket.CLAMP_OUT, Socket.BASS_DRUM_MOUNT])
	params = [
		ParamDef.number("height", "Height", "cm", 5, 30, 15),
		ParamDef.number("reach", "Reach", "cm", 10, 35, 18),
		ParamDef.number("tilt", "Tom tilt", "deg", 0, 75, 15),
		HardwareCommon.finish_param(),
	]


func _pose(p: Dictionary) -> Array:
	return TomStand.post_pose(Vector3(0, Units.to_m(p["height"], "cm") - TomStand.POST_RISE, 0), p["reach"], p["tilt"], 0.0)


func sockets(p: Dictionary) -> Array[Socket]:
	var pose := _pose(p)
	return [Socket.at("post", Socket.TOM_POST, "Tom arm", pose[0], pose[1])]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "TomArm"
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var h := Units.to_m(p["height"], "cm")
	root.add_child(MeshKit.tube(Vector3(0, -0.04, 0), Vector3(0, h - 0.03, 0), 0.011, hw, 12))
	var pose := _pose(p)
	TomStand.add_l_arm(root, Vector3(0, h - 0.03, 0), pose[0], pose[1], hw)
	return root


func parts_label(_p: Dictionary, _display: String) -> String:
	return name
