class_name SnareStand
extends PartType
## Snare stand: a low tripod, a tilting basket whose arms hold the bottom hoop
## at `height`.

const BASE_CM := 20.0


func _init() -> void:
	id = "snare_stand"
	name = "Snare stand"
	category = "hardware"
	subcategory = "Snare stands"
	description = "Basket stand for a snare, 45–70 cm high, tilting."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("height", "Basket height", "cm", 45, 70, 58),
		ParamDef.number("tilt", "Tilt", "deg", 0, 30, 8),
		ParamDef.number("tilt_direction", "Tilt direction", "deg", -180, 180, 0).mirrored("negate"),
		ParamDef.number("basket", "Basket size", "in", 10, 15, 14),
	]
	params.append_array(HardwareCommon.leg_params(35, 55, 45))
	params.append(HardwareCommon.finish_param())


func _axis(p: Dictionary) -> Vector3:
	return HardwareCommon.tilted_axis(p["tilt"], p["tilt_direction"])


func sockets(p: Dictionary) -> Array[Socket]:
	var h := Units.to_m(p["height"], "cm")
	return [
		Socket.at("basket", Socket.SNARE_BASKET, "Basket", Vector3(0, h, 0), _axis(p)),
		HardwareCommon.main_tube(Units.to_m(BASE_CM, "cm"), h - 0.07),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "SnareStand"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var h := Units.to_m(p["height"], "cm")
	HardwareCommon.base_and_tubes(root, p, BASE_CM, h - 0.07, 2)
	var joint := MeshKit.sphere(0.018, hw, 12)
	joint.position = Vector3(0, h - 0.065, 0)
	root.add_child(joint)
	root.add_child(StandKit.wing_bolt(finish, Vector3(0.018, h - 0.065, 0), Vector3(1, 0, 0)))
	# Basket, built in its own tilted frame: hub below, three arms up to the hoop plane.
	var basket := Node3D.new()
	basket.transform = Socket.frame(Vector3(0, h, 0), _axis(p))
	root.add_child(basket)
	root.add_child(MeshKit.tube(Vector3(0, h - 0.065, 0), Vector3(0, h, 0) - _axis(p) * 0.04, 0.008, hw, 10))
	var rb := Units.to_m(p["basket"], "in") * 0.5
	var hub := Vector3(0, -0.04, 0)
	for i in 3:
		var ang := TAU * i / 3.0 + PI / 3.0
		var dir := Vector3(sin(ang), 0, cos(ang))
		var bend := dir * rb * 0.55 + Vector3(0, -0.03, 0)
		var tip := dir * rb + Vector3(0, -0.012, 0)
		basket.add_child(MeshKit.tube(hub, bend, 0.006, hw, 8))
		basket.add_child(MeshKit.tube(bend, tip, 0.006, hw, 8))
		var cup := MeshKit.cylinder(0.009, 0.014, Materials.rubber(), 10)
		cup.position = tip + Vector3(0, 0.005, 0)
		basket.add_child(cup)
	return root


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	return [{"type": "capsule", "a": Vector3(0, 0.25, 0), "b": Vector3(0, Units.to_m(p["height"], "cm") - 0.05, 0), "radius": 0.02}]


func parts_label(_p: Dictionary, _display: String) -> String:
	return name
