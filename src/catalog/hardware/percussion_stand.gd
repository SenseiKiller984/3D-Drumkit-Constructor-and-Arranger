class_name PercussionStand
extends PartType
## Tripod stand with an upright post on top for cowbells, blocks,
## tambourines or a small percussion tray.

const BASE_CM := 28.0


func _init() -> void:
	id = "percussion_stand"
	name = "Percussion stand"
	category = "hardware"
	subcategory = "Special stands"
	description = "Tripod stand with a post on top for cowbells, blocks and other percussion."
	mounts_on = PackedStringArray(["floor"])
	params = [ParamDef.number("height", "Height", "cm", 70, 150, 100)]
	params.append_array(HardwareCommon.leg_params(35, 60, 45))
	params.append(HardwareCommon.finish_param())


func _top(p: Dictionary) -> float:
	return Units.to_m(p["height"], "cm")


func sockets(p: Dictionary) -> Array[Socket]:
	return [
		Socket.at("post", Socket.PERCUSSION_POST, "Post", Vector3(0, _top(p), 0), Vector3.UP),
		HardwareCommon.main_tube(Units.to_m(BASE_CM, "cm"), _top(p) - 0.04),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "PercussionStand"
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	HardwareCommon.base_and_tubes(root, p, BASE_CM, _top(p) - 0.04, 2)
	var collar := MeshKit.cylinder(0.016, 0.03, hw, 14)
	collar.position = Vector3(0, _top(p) - 0.04, 0)
	root.add_child(collar)
	root.add_child(MeshKit.tube(Vector3(0, _top(p) - 0.05, 0), Vector3(0, _top(p), 0), 0.006, hw, 8))
	return root


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	return [{"type": "capsule", "a": Vector3(0, Units.to_m(BASE_CM, "cm"), 0), "b": Vector3(0, _top(p), 0), "radius": 0.02}]
