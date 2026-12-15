class_name HoopClamp
extends PartType
## Clamp for a bass drum hoop (or any tube): local +Y along the hoop, holding
## an arm 4 cm out along local +Z, parallel to the hoop at out_angle 0 and
## pointing back along it at 180, so it can stand upright anywhere on the hoop.


func _init() -> void:
	id = "hoop_clamp"
	name = "Bass drum hoop clamp"
	category = "hardware"
	subcategory = "Clamps & arms"
	description = "Clamps onto the bass drum hoop to hold a cymbal or percussion arm."
	mounts_on = PackedStringArray([Socket.TUBE])
	params = [
		ParamDef.number("out_angle", "Arm angle (0 = along the hoop)", "deg", 0, 180, 0),
		HardwareCommon.finish_param(),
	]


func _axis(p: Dictionary) -> Vector3:
	var a := deg_to_rad(float(p["out_angle"]))
	return Vector3(0, cos(a), sin(a))


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("out", Socket.CLAMP_OUT, "Clamp", Vector3(0, 0, 0.04), _axis(p))]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "HoopClamp"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var jaw := MeshKit.box(Vector3(0.03, 0.04, 0.03), hw)
	root.add_child(jaw)
	var plate := MeshKit.box(Vector3(0.02, 0.03, 0.03), hw)
	plate.position = Vector3(0, 0, 0.022)
	root.add_child(plate)
	var outer := MeshKit.cylinder(0.015, 0.04, hw, 16)
	HardwareCommon.put_along(root, outer, Vector3(0, 0, 0.04), _axis(p))
	root.add_child(StandKit.wing_bolt(finish, Vector3(0, -0.026, 0), Vector3(0, -1, 0)))
	root.add_child(StandKit.wing_bolt(finish, Vector3(0.015, 0, 0.04), Vector3(1, 0, 0)))
	return root
