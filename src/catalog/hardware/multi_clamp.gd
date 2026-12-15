class_name MultiClamp
extends PartType
## Clamp that grips any tube (local +Y along the tube) and holds an arm 6 cm
## out along local +Z, parallel to the tube at out_angle 0.


func _init() -> void:
	id = "multi_clamp"
	name = "Multi-clamp"
	category = "hardware"
	subcategory = "Clamps & arms"
	description = "Clamps onto any stand or rack tube to hold an arm."
	mounts_on = PackedStringArray([Socket.TUBE])
	params = [
		ParamDef.number("out_angle", "Arm angle (0 = along the tube)", "deg", 0, 90, 0),
		HardwareCommon.finish_param(),
	]


func _axis(p: Dictionary) -> Vector3:
	var a := deg_to_rad(float(p["out_angle"]))
	return Vector3(0, cos(a), sin(a))


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("out", Socket.CLAMP_OUT, "Clamp", Vector3(0, 0, 0.06), _axis(p))]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "MultiClamp"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var grip := MeshKit.box(Vector3(0.045, 0.05, 0.04), hw)
	root.add_child(grip)
	var bridge := MeshKit.box(Vector3(0.02, 0.03, 0.04), hw)
	bridge.position = Vector3(0, 0, 0.035)
	root.add_child(bridge)
	var outer := MeshKit.cylinder(0.017, 0.045, hw, 16)
	HardwareCommon.put_along(root, outer, Vector3(0, 0, 0.06), _axis(p))
	root.add_child(StandKit.wing_bolt(finish, Vector3(0.023, 0, 0), Vector3(1, 0, 0)))
	root.add_child(StandKit.wing_bolt(finish, Vector3(0.017, 0, 0.06), Vector3(1, 0, 0)))
	return root


func parts_label(_p: Dictionary, _display: String) -> String:
	return name
