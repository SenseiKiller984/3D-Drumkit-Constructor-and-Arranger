class_name TomStand
extends PartType
## Tom stands with one or two L-arm posts, from one class with a config.
## Arms point away from the drummer (-Z at direction 0°); toms hang back toward +Z.

const CONFIGS := {
	"tom_stand": {"name": "Tom stand", "double": false},
	"double_tom_stand": {"name": "Double tom stand", "double": true},
}
const BASE_CM := 30.0
const POST_RISE := 0.06
## How much a post's tilt turns with its arm: toms lean toward the drummer,
## turned a little inward when their arms spread out sideways.
const TILT_FOLLOWS_ARM := 0.3

var _double := false


func _init(type_id: String = "tom_stand") -> void:
	var c: Dictionary = CONFIGS[type_id]
	id = type_id
	name = c["name"]
	category = "hardware"
	subcategory = "Tom stands"
	_double = c["double"]
	mounts_on = PackedStringArray(["floor"])
	params = [ParamDef.number("height", "Height", "cm", 45, 120, 66)]
	if _double:
		description = "Tripod stand with two tom arms."
		for side in ["left", "right"]:
			var other: String = "right" if side == "left" else "left"
			var cap: String = side.capitalize()
			params.append_array([
				ParamDef.number(side + "_reach", cap + " arm reach", "cm", 10, 35, 20).in_group(cap + " arm").mirrored("pair:%s_reach" % other),
				ParamDef.number(side + "_tilt", cap + " tom tilt", "deg", 0, 60, 15).in_group(cap + " arm").mirrored("pair:%s_tilt" % other),
				ParamDef.number(side + "_out", cap + " arm angle out", "deg", 0, 90, 35).in_group(cap + " arm").mirrored("pair:%s_out" % other),
			])
		params.append_array(HardwareCommon.leg_params(50, 75, 60))
	else:
		description = "Tripod stand with one tom arm."
		params.append_array([
			ParamDef.number("reach", "Arm reach", "cm", 10, 35, 20),
			ParamDef.number("tilt", "Tom tilt", "deg", 0, 60, 15),
			ParamDef.number("direction", "Arm direction", "deg", -180, 180, 0).mirrored("negate"),
		])
		params.append_array(HardwareCommon.leg_params(45, 70, 55))
	params.append(HardwareCommon.finish_param())


func _top(p: Dictionary) -> Vector3:
	return Vector3(0, Units.to_m(p["height"], "cm"), 0)


## [post origin, post axis] for one arm, from its reach (cm), tilt and heading (degrees).
static func post_pose(top: Vector3, reach_cm: float, tilt_deg: float, heading_deg: float) -> Array:
	var origin := top + HardwareCommon.heading(heading_deg) * Units.to_m(reach_cm, "cm") + Vector3(0, POST_RISE, 0)
	return [origin, HardwareCommon.tilted_axis(tilt_deg, heading_deg * TILT_FOLLOWS_ARM)]


func _posts(p: Dictionary) -> Array:
	if _double:
		return [
			["post_left", "Left tom arm", post_pose(_top(p), p["left_reach"], p["left_tilt"], p["left_out"]), "post_right"],
			["post_right", "Right tom arm", post_pose(_top(p), p["right_reach"], p["right_tilt"], -float(p["right_out"])), "post_left"],
		]
	return [["post", "Tom arm", post_pose(_top(p), p["reach"], p["tilt"], p["direction"]), ""]]


func sockets(p: Dictionary) -> Array[Socket]:
	var out: Array[Socket] = []
	for post in _posts(p):
		var s := Socket.at(post[0], Socket.TOM_POST, post[1], post[2][0], post[2][1])
		if post[3] != "":
			s.with_mirror(post[3])
		out.append(s)
	out.append(HardwareCommon.main_tube(Units.to_m(BASE_CM, "cm"), _top(p).y - 0.03))
	return out


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "TomStand"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	HardwareCommon.base_and_tubes(root, p, BASE_CM, _top(p).y - 0.02, 2)
	var clamp := MeshKit.box(Vector3(0.05, 0.05, 0.05), hw)
	clamp.position = _top(p) + Vector3(0, 0.005, 0)
	root.add_child(clamp)
	for post in _posts(p):
		add_l_arm(root, _top(p) + Vector3(0, 0.02, 0), post[2][0], post[2][1], hw)
	return root


## An L-arm from `from` across to the post, then the post rod along `axis`.
static func add_l_arm(root: Node3D, from: Vector3, post: Vector3, axis: Vector3, hw: Material) -> void:
	var elbow := post - axis * 0.035
	var knuckle := MeshKit.sphere(0.014, hw, 10)
	knuckle.position = from
	root.add_child(knuckle)
	root.add_child(MeshKit.tube(from, elbow, 0.0095, hw, 10))
	var elbow_ball := MeshKit.sphere(0.0105, hw, 10)
	elbow_ball.position = elbow
	root.add_child(elbow_ball)
	root.add_child(MeshKit.tube(elbow, post + axis * 0.05, 0.0085, hw, 10))


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	return [{"type": "capsule", "a": Vector3(0, 0.35, 0), "b": _top(p), "radius": 0.025}]


func parts_label(_p: Dictionary, _display: String) -> String:
	return name
