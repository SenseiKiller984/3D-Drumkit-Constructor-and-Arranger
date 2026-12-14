class_name CymbalStacker
extends PartType
## Rod that screws onto a tilter so a second cymbal sits `length` above the
## first. `lower` keeps the tilter's own place for the bottom cymbal.


func _init() -> void:
	id = "cymbal_stacker"
	name = "Cymbal stacker"
	category = "hardware"
	subcategory = "Clamps & arms"
	description = "Threaded rod on a tilter that holds a second cymbal above the first."
	mounts_on = PackedStringArray([Socket.CYMBAL_POST])
	params = [
		ParamDef.number("length", "Length", "cm", 10, 30, 15),
		HardwareCommon.finish_param(),
	]


func sockets(p: Dictionary) -> Array[Socket]:
	var l := Units.to_m(p["length"], "cm")
	return [
		Socket.at("lower", Socket.CYMBAL_POST, "Lower cymbal", Vector3.ZERO, Vector3.UP),
		Socket.at("top", Socket.CYMBAL_POST, "Upper cymbal", Vector3(0, l, 0), Vector3.UP),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CymbalStacker"
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var l := Units.to_m(p["length"], "cm")
	root.add_child(MeshKit.tube(Vector3(0, -0.01, 0), Vector3(0, l, 0), 0.004, hw, 10))
	var nut := MeshKit.cylinder(0.009, 0.012, hw, 6)
	nut.position = Vector3(0, l - 0.01, 0)
	root.add_child(nut)
	return root
