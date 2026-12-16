class_name CymbalArm
extends PartType
## Cymbal boom arm for a clamp or a bass drum mount: a rod `angle` down from
## straight up toward local -Z, with a tilter at its tip.


func _init() -> void:
	id = "cymbal_arm"
	name = "Cymbal boom arm"
	category = "hardware"
	subcategory = "Clamps & arms"
	description = "Boom arm with a tilter, on a multi-clamp or a bass drum mount."
	mounts_on = PackedStringArray([Socket.CLAMP_OUT, Socket.BASS_DRUM_MOUNT])
	params = [
		ParamDef.number("length", "Length", "cm", 30, 60, 40),
		ParamDef.number("angle", "Angle (0 = up, 90 = level)", "deg", 0, 135, 45),
		ParamDef.number("tilt", "Cymbal tilt", "deg", -90, 90, 20).in_group("Tilter"),
		ParamDef.number("tilt_direction", "Tilt direction", "deg", -180, 180, 0).in_group("Tilter").mirrored("negate"),
		HardwareCommon.finish_param(),
	]


func _tip(p: Dictionary) -> Vector3:
	return HardwareCommon.arm_dir(p["angle"], 0.0) * Units.to_m(p["length"], "cm")


func _axis(p: Dictionary) -> Vector3:
	return HardwareCommon.tilted_axis(p["tilt"], p["tilt_direction"])


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("top", Socket.CYMBAL_POST, "Tilter", HardwareCommon.tilter_top(_tip(p), _axis(p)), _axis(p))]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CymbalArm"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	root.add_child(MeshKit.tube(Vector3(0, -0.02, 0), Vector3.ZERO, 0.011, hw, 12))
	var knuckle := MeshKit.sphere(0.016, hw, 12)
	root.add_child(knuckle)
	root.add_child(MeshKit.tube(Vector3.ZERO, _tip(p), 0.0085, hw, 12))
	HardwareCommon.add_tilter(root, _tip(p), _axis(p), finish)
	return root


func parts_label(_p: Dictionary, _display: String) -> String:
	return name
