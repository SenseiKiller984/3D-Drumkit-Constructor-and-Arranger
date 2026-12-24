class_name RimClip
extends PartType
## A mic clip on a drum's counter-hoop. In the hoop's frame (Y up, Z out from
## the drum) the arm rises up and leans out from the drum, and the swivel at its
## end faces level back in at the drum's centre: the mic's Tilt and the clip's
## spin aim it down from there.

const ARM_FOOT := Vector3(0, 0.01, 0)  # the arm's start, above the hoop point


func _init() -> void:
	id = "drum_rim_clip"
	name = "Drum rim clip"
	category = "sound"
	subcategory = "Mic stands & clips"
	description = "Clamps a mic to a drum's hoop."
	mounts_on = PackedStringArray([Socket.HOOP])
	params = [
		ParamDef.number("arm_length", "Arm length", "cm", 8, 15, 10),
		ParamDef.number("arm_lean", "Arm lean", "deg", 0, 90, 45),
	]


func _end(p: Dictionary) -> Vector3:
	var lean := deg_to_rad(float(p["arm_lean"]))
	return ARM_FOOT + Vector3(0, cos(lean), sin(lean)) * Units.to_m(p["arm_length"], "cm")


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("clip", Socket.MIC_CLIP, "Mic clip", _end(p), Vector3(0, 0, -1))]


## The way a cable follows the clip: from the swivel down to the clamp.
func cable_path(p: Dictionary) -> PackedVector3Array:
	return PackedVector3Array([_end(p), Vector3.ZERO])


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "RimClip"
	var mat := Materials.hardware("black")
	var jaw := MeshKit.box(Vector3(0.028, 0.022, 0.022), Materials.plastic(Color(0.04, 0.04, 0.045), 0.55))
	root.add_child(jaw)
	var end := _end(p)
	root.add_child(MeshKit.tube(ARM_FOOT, end, 0.0045, mat, 10))
	var swivel := MeshKit.sphere(0.008, mat, 12)
	swivel.position = end
	root.add_child(swivel)
	root.add_child(StandKit.wing_bolt("black", Vector3(0.014, 0, 0), Vector3(1, 0, 0)))
	return root
