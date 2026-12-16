class_name ClosedHihatArm
extends PartType
## Arm for a pair of closed hi-hat cymbals: a level rod toward local -Z with
## a short post at the end. Clamps onto a stand or rack.

const POST := 0.08


func _init() -> void:
	id = "closed_hihat_arm"
	name = "Closed hi-hat arm"
	category = "hardware"
	subcategory = "Clamps & arms"
	description = "Holds a second pair of hi-hat cymbals closed, on a clamp."
	mounts_on = PackedStringArray([Socket.CLAMP_OUT])
	params = [
		ParamDef.number("length", "Length", "cm", 15, 35, 25),
		HardwareCommon.finish_param(),
	]


func _end(p: Dictionary) -> Vector3:
	return Vector3(0, 0, -Units.to_m(p["length"], "cm"))


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("top", Socket.HIHAT, "Hi-hat seat", _end(p) + Vector3(0, POST, 0), Vector3.UP)]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "ClosedHihatArm"
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	root.add_child(MeshKit.tube(Vector3(0, -0.02, 0), Vector3(0, 0.01, 0), 0.009, hw, 10))
	root.add_child(MeshKit.tube(Vector3.ZERO, _end(p), 0.0085, hw, 10))
	var knuckle := MeshKit.box(Vector3(0.025, 0.03, 0.025), hw)
	knuckle.position = _end(p)
	root.add_child(knuckle)
	root.add_child(MeshKit.tube(_end(p), _end(p) + Vector3(0, POST + 0.1, 0), 0.0045, hw, 8))
	var seat := MeshKit.cylinder(0.018, 0.01, hw, 14)
	seat.position = _end(p) + Vector3(0, POST - 0.005, 0)
	root.add_child(seat)
	return root
