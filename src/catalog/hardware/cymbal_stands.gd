class_name CymbalStand
extends PartType
## Straight and boom cymbal stands from one class with a config dictionary.
## Straight: tilter on the top tube. Boom: a boom arm pivoting at `height`.

const CONFIGS := {
	"straight_cymbal_stand": {"name": "Straight cymbal stand", "boom": false, "height": 140.0},
	"boom_cymbal_stand": {"name": "Boom cymbal stand", "boom": true, "height": 120.0},
}
const BASE_CM := 30.0

var _boom := false


func _init(type_id: String = "straight_cymbal_stand") -> void:
	var c: Dictionary = CONFIGS[type_id]
	id = type_id
	name = c["name"]
	category = "hardware"
	subcategory = "Cymbal stands"
	_boom = c["boom"]
	mounts_on = PackedStringArray(["floor"])
	params = [ParamDef.number("height", "Boom pivot height" if _boom else "Height", "cm", 75, 185, c["height"])]
	if _boom:
		description = "Tripod cymbal stand with an adjustable boom arm."
		params.append_array([
			ParamDef.number("boom_length", "Boom length", "cm", 30, 60, 45).in_group("Boom"),
			ParamDef.number("boom_angle", "Boom angle (0 = up, 90 = level)", "deg", 0, 135, 60).in_group("Boom"),
			ParamDef.number("boom_direction", "Boom direction", "deg", -180, 180, 0).in_group("Boom").mirrored("negate"),
		])
	else:
		description = "Tripod cymbal stand with the tilter on top."
	params.append_array([
		ParamDef.number("tilt", "Cymbal tilt", "deg", -90, 90, 20).in_group("Tilter"),
		ParamDef.number("tilt_direction", "Tilt direction", "deg", -180, 180, 0).in_group("Tilter").mirrored("negate"),
	])
	params.append_array(HardwareCommon.leg_params(40, 70, 55))
	if _boom:
		params.append(ParamDef.boolean("counterweight", "Counterweight", true).in_group("Boom"))
	params.append(HardwareCommon.finish_param())


func _pivot(p: Dictionary) -> Vector3:
	return Vector3(0, Units.to_m(p["height"], "cm"), 0)


func _boom_dir(p: Dictionary) -> Vector3:
	return HardwareCommon.arm_dir(p["boom_angle"], p["boom_direction"])


## The tilter knuckle: boom tip, or the top of the stand.
func _knuckle(p: Dictionary) -> Vector3:
	if _boom:
		return _pivot(p) + _boom_dir(p) * Units.to_m(p["boom_length"], "cm")
	return _pivot(p)


func _axis(p: Dictionary) -> Vector3:
	var d := float(p["tilt_direction"]) + (float(p["boom_direction"]) if _boom else 0.0)
	return HardwareCommon.tilted_axis(p["tilt"], d)


func sockets(p: Dictionary) -> Array[Socket]:
	var out: Array[Socket] = [
		Socket.at("top", Socket.CYMBAL_POST, "Tilter", HardwareCommon.tilter_top(_knuckle(p), _axis(p)), _axis(p)),
		HardwareCommon.main_tube(Units.to_m(BASE_CM, "cm"), _pivot(p).y - (0.04 if _boom else 0.0)),
	]
	if _boom:
		out.append(Socket.tube("boom", "Boom arm", PackedVector3Array([_pivot(p), _knuckle(p)]), 0.0085))
	return out


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CymbalStand"
	var finish: String = p.get("hardware", "chrome")
	HardwareCommon.base_and_tubes(root, p, BASE_CM, _pivot(p).y - (0.025 if _boom else 0.0))
	if _boom:
		var boom := StandKit.boom(p["boom_length"], finish, p.get("counterweight", true))
		HardwareCommon.put_along(root, boom, _pivot(p), _boom_dir(p))
	HardwareCommon.add_tilter(root, _knuckle(p), _axis(p), finish)
	return root


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"type": "capsule", "a": Vector3(0, 0.35, 0), "b": _pivot(p), "radius": 0.025}]
	if _boom:
		out.append({"type": "capsule", "a": _pivot(p), "b": _knuckle(p), "radius": 0.015})
	return out


func parts_label(_p: Dictionary, _display: String) -> String:
	return name
