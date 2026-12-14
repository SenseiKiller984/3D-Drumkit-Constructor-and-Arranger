class_name DoubleTomHolder
extends PartType
## Holder for two toms on a bass drum mount or a multi-clamp: a stem up by
## `height`, then a left and a right L-arm angled outward.


func _init() -> void:
	id = "double_tom_holder"
	name = "Double tom holder"
	category = "hardware"
	subcategory = "Clamps & arms"
	description = "Two tom arms on one stem, for a bass drum mount or a multi-clamp."
	mounts_on = PackedStringArray([Socket.BASS_DRUM_MOUNT, Socket.CLAMP_OUT])
	params = [ParamDef.number("height", "Height", "cm", 5, 30, 15)]
	for side in ["left", "right"]:
		var other: String = "right" if side == "left" else "left"
		var cap: String = side.capitalize()
		params.append_array([
			ParamDef.number(side + "_reach", cap + " arm reach", "cm", 10, 35, 18).in_group(cap + " arm").mirrored("pair:%s_reach" % other),
			ParamDef.number(side + "_tilt", cap + " tom tilt", "deg", 0, 75, 15).in_group(cap + " arm").mirrored("pair:%s_tilt" % other),
			ParamDef.number(side + "_out", cap + " arm angle out", "deg", 0, 90, 30).in_group(cap + " arm").mirrored("pair:%s_out" % other),
		])
	params.append(HardwareCommon.finish_param())


func _hub(p: Dictionary) -> Vector3:
	return Vector3(0, Units.to_m(p["height"], "cm") - TomStand.POST_RISE, 0)


func _posts(p: Dictionary) -> Array:
	return [
		["post_left", "Left tom arm", TomStand.post_pose(_hub(p), p["left_reach"], p["left_tilt"], p["left_out"]), "post_right"],
		["post_right", "Right tom arm", TomStand.post_pose(_hub(p), p["right_reach"], p["right_tilt"], -float(p["right_out"])), "post_left"],
	]


func sockets(p: Dictionary) -> Array[Socket]:
	var out: Array[Socket] = []
	for post in _posts(p):
		out.append(Socket.at(post[0], Socket.TOM_POST, post[1], post[2][0], post[2][1]).with_mirror(post[3]))
	return out


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "DoubleTomHolder"
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var hub := _hub(p) + Vector3(0, 0.02, 0)
	root.add_child(MeshKit.tube(Vector3(0, -0.04, 0), hub, 0.011, hw, 12))
	var block := MeshKit.box(Vector3(0.06, 0.04, 0.045), hw)
	block.position = hub
	root.add_child(block)
	for post in _posts(p):
		TomStand.add_l_arm(root, hub, post[2][0], post[2][1], hw)
	return root


func parts_label(_p: Dictionary, _display: String) -> String:
	return name
