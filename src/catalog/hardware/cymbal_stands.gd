class_name CymbalStand
extends PartType
## Cymbal stands from one class with a config per type: straight, boom, mini
## boom, low-profile and flat-base (straight or boom by its `style`). Straight:
## tilter on the top tube. Boom: a boom arm pivoting at `height`.

const CONFIGS := {
	"straight_cymbal_stand": {
		"name": "Straight cymbal stand", "boom": false, "height": [75.0, 185.0, 140.0], "base": 30.0,
		"legs": [40.0, 70.0, 55.0], "description": "Tripod cymbal stand with the tilter on top.",
	},
	"boom_cymbal_stand": {
		"name": "Boom cymbal stand", "boom": true, "height": [75.0, 185.0, 120.0], "boom_length": [30.0, 60.0, 45.0],
		"base": 30.0, "legs": [40.0, 70.0, 55.0], "description": "Tripod cymbal stand with an adjustable boom arm.",
	},
	"mini_boom_stand": {
		"name": "Mini boom stand", "boom": true, "height": [50.0, 110.0, 80.0], "boom_length": [15.0, 30.0, 25.0],
		"base": 24.0, "legs": [35.0, 55.0, 45.0], "description": "Short boom stand for splashes and effects cymbals.",
	},
	"low_profile_stand": {
		"name": "Low-profile cymbal stand", "boom": true, "height": [35.0, 70.0, 50.0], "boom_length": [10.0, 25.0, 15.0],
		"base": 16.0, "legs": [30.0, 50.0, 40.0], "description": "Very low boom stand, for a cymbal or stack beside the hi-hat or kick.",
	},
	"flat_base_stand": {
		"name": "Flat-base cymbal stand", "styled": true, "height": [70.0, 160.0, 110.0], "boom_length": [20.0, 45.0, 35.0],
		"base": 26.0, "legs": [40.0, 60.0, 50.0], "flat": true, "description": "Lightweight stand with flat legs, straight or boom.",
	},
}

var _config: Dictionary


func _init(type_id: String = "straight_cymbal_stand") -> void:
	_config = CONFIGS[type_id]
	id = type_id
	name = _config["name"]
	category = "hardware"
	subcategory = "Cymbal stands"
	description = _config["description"]
	mounts_on = PackedStringArray(["floor"])
	var styled: bool = _config.get("styled", false)
	var can_boom: bool = styled or _config["boom"]
	var hr: Array = _config["height"]
	params = []
	if styled:
		params.append(ParamDef.choice("style", "Style", [["straight", "Straight"], ["boom", "Boom"]], "boom"))
	params.append(ParamDef.number("height", "Boom pivot height" if (_config.get("boom", false) and not styled) else "Height", "cm", hr[0], hr[1], hr[2]))
	if can_boom:
		var br: Array = _config["boom_length"]
		params.append_array([
			ParamDef.number("boom_length", "Boom length", "cm", br[0], br[1], br[2]).in_group("Boom"),
			ParamDef.number("boom_angle", "Boom angle (0 = up, 90 = level)", "deg", 0, 135, 60).in_group("Boom"),
			ParamDef.number("boom_direction", "Boom direction", "deg", -180, 180, 0).in_group("Boom").mirrored("negate"),
		])
	params.append_array([
		ParamDef.number("tilt", "Cymbal tilt", "deg", -90, 90, 20).in_group("Tilter"),
		ParamDef.number("tilt_direction", "Tilt direction", "deg", -180, 180, 0).in_group("Tilter").mirrored("negate"),
	])
	var lr: Array = _config["legs"]
	if _config.get("flat", false):
		params.append(ParamDef.number("leg_spread", "Leg spread", "cm", lr[0], lr[1], lr[2]).in_group("Legs"))
	else:
		params.append_array(HardwareCommon.leg_params(lr[0], lr[1], lr[2]))
	if _config.get("boom", false) and not styled:
		params.append(ParamDef.boolean("counterweight", "Counterweight", true).in_group("Boom"))
	params.append(HardwareCommon.finish_param())


func _is_boom(p: Dictionary) -> bool:
	if _config.get("styled", false):
		return p.get("style", "boom") == "boom"
	return _config["boom"]


func _base_cm() -> float:
	return _config["base"]


func _pivot(p: Dictionary) -> Vector3:
	return Vector3(0, Units.to_m(p["height"], "cm"), 0)


func _boom_dir(p: Dictionary) -> Vector3:
	return HardwareCommon.arm_dir(p["boom_angle"], p["boom_direction"])


## The tilter knuckle: boom tip, or the top of the stand.
func _knuckle(p: Dictionary) -> Vector3:
	if _is_boom(p):
		return _pivot(p) + _boom_dir(p) * Units.to_m(p["boom_length"], "cm")
	return _pivot(p)


func _axis(p: Dictionary) -> Vector3:
	var d := float(p["tilt_direction"]) + (float(p["boom_direction"]) if _is_boom(p) else 0.0)
	return HardwareCommon.tilted_axis(p["tilt"], d)


func sockets(p: Dictionary) -> Array[Socket]:
	var boom := _is_boom(p)
	var out: Array[Socket] = [
		Socket.at("top", Socket.CYMBAL_POST, "Tilter", HardwareCommon.tilter_top(_knuckle(p), _axis(p)), _axis(p)),
		HardwareCommon.main_tube(Units.to_m(_base_cm(), "cm"), _pivot(p).y - (0.04 if boom else 0.0)),
	]
	if boom:
		out.append(Socket.tube("boom", "Boom arm", PackedVector3Array([_pivot(p), _knuckle(p)]), 0.0085))
	return out


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CymbalStand"
	var finish: String = p.get("hardware", "chrome")
	var boom := _is_boom(p)
	var sections := 2 if _pivot(p).y < 0.9 else 3
	HardwareCommon.base_and_tubes(root, p, _base_cm(), _pivot(p).y - (0.025 if boom else 0.0), sections, 0.0, _config.get("flat", false))
	if boom:
		var arm := StandKit.boom(p["boom_length"], finish, p.get("counterweight", true))
		HardwareCommon.put_along(root, arm, _pivot(p), _boom_dir(p))
	HardwareCommon.add_tilter(root, _knuckle(p), _axis(p), finish)
	return root


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"type": "capsule", "a": Vector3(0, Units.to_m(_base_cm(), "cm"), 0), "b": _pivot(p), "radius": 0.025}]
	if _is_boom(p):
		out.append({"type": "capsule", "a": _pivot(p), "b": _knuckle(p), "radius": 0.015})
	return out


func parts_label(p: Dictionary, _display: String) -> String:
	if _config.get("styled", false):
		return "%s (%s)" % [name, "boom" if _is_boom(p) else "straight"]
	return name
