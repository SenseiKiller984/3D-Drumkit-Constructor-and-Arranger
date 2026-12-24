class_name MicStand
extends PartType
## Mic stands from one class with a config per type: the round base (a tube on a
## cast disc) and three tripod boom stands. Each holds a mic (or a mic clip's
## mic) at its "clip": the top of the tube, or the boom's tip, the mic's axis
## running on along the boom. Heights of boom stands are to the boom's pivot.

## Ranges in cm: [min, max, default]. "base" is the tripod collar's height.
const CONFIGS := {
	"round_base_mic_stand": {
		"name": "Mic stand, round base", "height": [85.0, 160.0, 150.0],
		"description": "Straight mic stand on a heavy 25 cm round base.",
	},
	"boom_mic_stand": {
		"name": "Boom mic stand", "height": [90.0, 170.0, 120.0], "boom_length": [45.0, 80.0, 70.0],
		"legs": [45.0, 75.0, 60.0], "base": 30.0, "description": "Tripod mic stand with an adjustable boom arm.",
	},
	"short_boom_mic_stand": {
		"name": "Short boom mic stand", "height": [25.0, 60.0, 40.0], "boom_length": [30.0, 50.0, 40.0],
		"legs": [30.0, 50.0, 40.0], "base": 16.0, "description": "Low boom stand, for a bass drum, a cajon or an amp.",
	},
	"overhead_boom_stand": {
		"name": "Overhead boom stand", "height": [130.0, 250.0, 200.0], "boom_length": [60.0, 120.0, 100.0],
		"legs": [65.0, 100.0, 80.0], "base": 45.0, "counterweight": true,
		"description": "Tall, wide-based boom stand with a counterweight, for overheads.",
	},
}

const DISC_R := 0.125
const DISC_H := 0.025

var _config: Dictionary


func _init(type_id: String = "boom_mic_stand") -> void:
	_config = CONFIGS[type_id]
	id = type_id
	name = _config["name"]
	category = "sound"
	subcategory = "Mic stands & clips"
	description = _config["description"]
	mounts_on = PackedStringArray(["floor"])
	var hr: Array = _config["height"]
	params = [ParamDef.number("height", "Boom pivot height" if _is_boom() else "Height", "cm", hr[0], hr[1], hr[2])]
	if _is_boom():
		var br: Array = _config["boom_length"]
		var lr: Array = _config["legs"]
		params.append_array([
			ParamDef.number("boom_length", "Boom length", "cm", br[0], br[1], br[2]).in_group("Boom"),
			ParamDef.number("boom_angle", "Boom angle (0 = up, 90 = level)", "deg", 0, 135, 90).in_group("Boom"),
			ParamDef.number("boom_direction", "Boom direction", "deg", -180, 180, 0).in_group("Boom").mirrored("negate"),
		])
		if _config.get("counterweight", false):
			params.append(ParamDef.boolean("counterweight", "Counterweight", true).in_group("Boom"))
		params.append_array(HardwareCommon.leg_params(lr[0], lr[1], lr[2]))
	params.append(HardwareCommon.finish_param())


func _is_boom() -> bool:
	return _config.has("boom_length")


func _pivot(p: Dictionary) -> Vector3:
	return Vector3(0, Units.to_m(p["height"], "cm"), 0)


func _axis(p: Dictionary) -> Vector3:
	return HardwareCommon.arm_dir(p["boom_angle"], p["boom_direction"]) if _is_boom() else Vector3.UP


func _clip_point(p: Dictionary) -> Vector3:
	if _is_boom():
		return _pivot(p) + _axis(p) * Units.to_m(p["boom_length"], "cm")
	return _pivot(p)


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("clip", Socket.MIC_CLIP, "Mic clip", _clip_point(p), _axis(p))]


## The way a cable follows the stand: from the clip down the boom and the tube
## to the floor, in local space.
func cable_path(p: Dictionary) -> PackedVector3Array:
	var path := PackedVector3Array([_clip_point(p)])
	if _is_boom():
		path.append(_pivot(p))
	path.append(Vector3.ZERO)
	return path


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "MicStand"
	var finish: String = p.get("hardware", "chrome")
	var height := _pivot(p).y
	if not _is_boom():
		_round_base(root, height, finish)
		return root
	var sections := 2 if height < 1.4 else 3
	HardwareCommon.base_and_tubes(root, p, _config["base"], height - 0.025, sections)
	var arm := StandKit.boom(p["boom_length"], finish, p.get("counterweight", false))
	HardwareCommon.put_along(root, arm, _pivot(p), _axis(p))
	return root


static func _round_base(root: Node3D, height: float, finish: String) -> void:
	var cast := Materials.hardware("black")
	var disc := MeshKit.cylinder(DISC_R, DISC_H, cast, 40)
	disc.position.y = DISC_H * 0.5
	root.add_child(disc)
	var boss := MeshKit.cylinder(0.022, 0.02, cast, 20)
	boss.position.y = DISC_H + 0.01
	root.add_child(boss)
	var tubes := StandKit.telescoping((height - DISC_H) * 100.0, finish, 2)
	tubes.position.y = DISC_H
	root.add_child(tubes)
