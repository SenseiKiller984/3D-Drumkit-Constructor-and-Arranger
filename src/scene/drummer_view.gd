class_name DrummerView
extends Node3D
## A seated mannequin on the first throne, sized from the drummer height
## setting: rounded segments, with legs and arms placed by two-bone IK. One
## foot rests on the bass drum pedal and the other on the hi-hat pedal (or a
## double pedal's slave), each on the side it sits on; the hands hold sticks
## above the snare. Translucent spheres show the hands' comfortable reach.

const BODY_COLOR := Color(0.70, 0.73, 0.78)
const REACH_COLOR := Color(0.35, 0.65, 1.0)
## Upper-body segments hidden while the camera looks out of the figure's eyes.
const HEAD_PARTS := ["head", "neck", "torso", "shoulders", "pelvis"]
const FIRST_PERSON_DISTANCE := 0.35
const REACH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform vec3 tint : source_color;
void fragment() {
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = tint;
	ALPHA = 0.025 + 0.4 * pow(rim, 4.0);
}
"""
## Ankle above and behind the middle of the footboard, in the pedal's frame.
const ANKLE_OFFSET := Vector3(0, 0.085, 0.075)

## World positions each limb aims for ("foot_l", "foot_r", "hand_l", "hand_r").
var targets := {}
## Where each limb actually ends after IK (equal to the target when it reaches).
var ends := {}

var _mat: StandardMaterial3D
var _reach_mat: ShaderMaterial
var _head_centre := Vector3.INF
var _segs := {}
var _reach: Array[MeshInstance3D] = []


func _init() -> void:
	name = "Drummer"
	visible = false
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = BODY_COLOR
	_mat.roughness = 0.85
	var shader := Shader.new()
	shader.code = REACH_SHADER
	_reach_mat = ShaderMaterial.new()
	_reach_mat.shader = shader
	_reach_mat.set_shader_parameter("tint", REACH_COLOR)
	for i in 2:
		var s := MeshInstance3D.new()
		s.name = "Reach%d" % i
		var m := SphereMesh.new()
		m.radial_segments = 48
		m.rings = 24
		s.mesh = m
		s.material_override = _reach_mat
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.visible = false
		add_child(s)
		_reach.append(s)


func reach_visible() -> bool:
	return visible and _reach[0].visible


## Hides the head and torso while a camera sits at the figure's eyes, so the
## drummer's view looks out past the arms and sticks.
func _process(_delta: float) -> void:
	if not visible or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	set_first_person(cam != null and cam.global_position.distance_to(global_transform * _head_centre) < FIRST_PERSON_DISTANCE)


func set_first_person(on: bool) -> void:
	for key in HEAD_PARTS:
		if _segs.has(key):
			(_segs[key] as Node3D).visible = not on


func is_first_person() -> bool:
	return _segs.has("head") and not (_segs["head"] as Node3D).visible


func update_from(doc: Dictionary, world: Dictionary) -> void:
	var body := BodyDims.for_kit(doc, world)
	var settings: Dictionary = doc.get("drummer", {})
	visible = bool(settings.get("visible", false)) and not body.is_empty()
	if not visible:
		return
	var xf: Transform3D = body["xform"]
	var s: float = float(body["height_cm"]) / 175.0
	_place_feet(doc, world, body, xf)
	_place_hands(doc, world, body, xf)
	_draw_body(body, xf, s)
	var show_reach := bool(settings.get("show_reach", false))
	for i in 2:
		var sphere := _reach[i]
		sphere.visible = show_reach
		(sphere.mesh as SphereMesh).radius = body["hand_reach"]
		(sphere.mesh as SphereMesh).height = float(body["hand_reach"]) * 2.0
		sphere.position = body["shoulder_l" if i == 0 else "shoulder_r"]


# --- limbs -----------------------------------------------------------------

## Pedal footboards: the bass drum pedal's main board, and the hi-hat's (a
## hi-hat stand, else a remote hi-hat pedal, else a double pedal's slave).
## Each foot takes the board on its own side of the throne.
func _place_feet(doc: Dictionary, world: Dictionary, body: Dictionary, xf: Transform3D) -> void:
	var kick := _strike_of(doc, world, ["kick_pedal"], "foot")
	var hat := _strike_of(doc, world, ["hihat_stand", "remote_hihat_pedal"], "foot")
	if hat.is_empty():
		hat = _strike_of(doc, world, ["kick_pedal"], "slave_foot")
	var inv := xf.affine_inverse()
	var right := kick
	var left := hat
	if not kick.is_empty() and not hat.is_empty() and (inv * (kick["pos"] as Vector3)).x < (inv * (hat["pos"] as Vector3)).x:
		right = hat
		left = kick
	for side in ["l", "r"]:
		var board: Dictionary = left if side == "l" else right
		var sign := -1.0 if side == "l" else 1.0
		var target: Vector3
		var pedal_basis: Basis = xf.basis
		if board.is_empty():
			target = xf * Vector3(sign * 0.17, 0.02, -0.42)
		else:
			target = board["pos"]
			pedal_basis = board["basis"]
		var back := _flat(pedal_basis * Vector3(0, 0, 1))
		var ankle_goal: Vector3 = target + back * ANKLE_OFFSET.z + Vector3.UP * ANKLE_OFFSET.y
		var hip: Vector3 = body["hip_" + side]
		var pole := xf.basis * Vector3(sign * 0.25, 0.4, -1.0)
		var leg := two_bone(hip, ankle_goal, body["thigh"], body["shank"], pole)
		targets["foot_" + side] = target
		ends["foot_" + side] = (leg[1] as Vector3) - (ankle_goal - target)
		_segs_for("knee_" + side, leg[0])
		_segs_for("ankle_" + side, leg[1])
		_segs_for("heel_" + side, (leg[1] as Vector3) + Vector3.DOWN * 0.06)
		_segs_for("toe_" + side, (leg[1] as Vector3) - (ankle_goal - target) - back * 0.13 + Vector3.UP * 0.015)


## Hands hold their sticks just above and behind the snare's batter head.
func _place_hands(doc: Dictionary, world: Dictionary, body: Dictionary, xf: Transform3D) -> void:
	var snare := _strike_of(doc, world, ["snare_drum"], "batter")
	var centre: Vector3 = xf * Vector3(0, float(body["seat_y"]) - xf.origin.y + 0.2, -0.4) if snare.is_empty() else snare["pos"]
	for side in ["l", "r"]:
		var sign := -1.0 if side == "l" else 1.0
		var hand := centre + xf.basis * Vector3(sign * 0.085, 0.11, 0.13)
		var shoulder: Vector3 = body["shoulder_" + side]
		var pole := xf.basis * Vector3(sign * 0.9, -1.0, 0.5)
		var arm := two_bone(shoulder, hand, body["upper_arm"], body["forearm"], pole)
		targets["hand_" + side] = hand
		ends["hand_" + side] = arm[1]
		_segs_for("elbow_" + side, arm[0])
		_segs_for("wrist_" + side, arm[1])
		# The stick runs from the hand to just past the middle of the head.
		var tip := centre + xf.basis * Vector3(sign * -0.03, 0.015, -0.04)
		_segs_for("tip_" + side, (arm[1] as Vector3) + ((tip - (arm[1] as Vector3)).normalized() * 0.41))


## Two-bone IK in the plane of root, target and pole: returns [joint, end].
## Out of reach, the chain points straight at the target.
static func two_bone(root: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Array[Vector3]:
	var to := target - root
	var dist := to.length()
	var dir := to / dist if dist > 1e-6 else Vector3.DOWN
	var d := clampf(dist, absf(l1 - l2) + 1e-4, l1 + l2 - 1e-4)
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var bend := pole - dir * pole.dot(dir)
	if bend.length() < 1e-6:
		bend = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD)
	bend = bend.normalized()
	return [root + dir * a + bend * h, root + dir * d]


func _strike_of(doc: Dictionary, world: Dictionary, types: Array, strike_id: String) -> Dictionary:
	var xforms: Dictionary = world["xforms"]
	for type_id in types:
		for it in doc["items"]:
			if it["type"] != type_id or not xforms.has(it["id"]):
				continue
			var t := PartRegistry.get_type(type_id)
			for sp in t.strike_points(it["params"]):
				if sp["id"] == strike_id:
					var ixf: Transform3D = xforms[it["id"]]
					return {"pos": ixf * (sp["pos"] as Vector3), "basis": ixf.basis}
	return {}


static func _flat(v: Vector3) -> Vector3:
	var f := Vector3(v.x, 0, v.z)
	return f.normalized() if f.length() > 1e-6 else Vector3.BACK


# --- drawing ---------------------------------------------------------------

var _joints := {}


func _segs_for(key: String, p: Vector3) -> void:
	_joints[key] = p


func _draw_body(body: Dictionary, xf: Transform3D, s: float) -> void:
	var up := xf.basis.y
	var hip_l: Vector3 = body["hip_l"]
	var hip_r: Vector3 = body["hip_r"]
	var sh_l: Vector3 = body["shoulder_l"]
	var sh_r: Vector3 = body["shoulder_r"]
	var pelvis := (hip_l + hip_r) * 0.5
	var neck := (sh_l + sh_r) * 0.5 + up * 0.03 * s
	var eye: Vector3 = body["eye"]
	var back := xf.basis.z
	var head := eye + back * 0.075 * s + up * 0.01 * s
	_head_centre = head
	_seg("pelvis", hip_l, hip_r, 0.085 * s)
	_seg("torso", pelvis + up * 0.06 * s, neck - up * 0.07 * s, 0.13 * s, Vector3(1.3, 1, 0.8))
	_seg("shoulders", sh_l, sh_r, 0.055 * s)
	_seg("neck", neck, head - up * 0.08 * s, 0.045 * s)
	_seg("head", head, head, 0.105 * s, Vector3(0.9, 1.15, 1.0))
	for side in ["l", "r"]:
		_seg("upper_arm_" + side, body["shoulder_" + side], _joints["elbow_" + side], 0.045 * s)
		_seg("forearm_" + side, _joints["elbow_" + side], _joints["wrist_" + side], 0.036 * s)
		_seg("hand_" + side, _joints["wrist_" + side], _joints["wrist_" + side], 0.042 * s)
		_seg("stick_" + side, _joints["wrist_" + side], _joints["tip_" + side], 0.007)
		_seg("thigh_" + side, body["hip_" + side], _joints["knee_" + side], 0.075 * s)
		_seg("shank_" + side, _joints["knee_" + side], _joints["ankle_" + side], 0.052 * s)
		_seg("foot_" + side, _joints["heel_" + side], _joints["toe_" + side], 0.038 * s)


## A rounded segment from a to b (a sphere when a == b), made once and moved.
func _seg(key: String, a: Vector3, b: Vector3, radius: float, squash := Vector3.ONE) -> void:
	var n: MeshInstance3D = _segs.get(key, null)
	if n == null:
		n = MeshInstance3D.new()
		n.name = key.to_pascal_case()
		n.mesh = CapsuleMesh.new()
		(n.mesh as CapsuleMesh).radial_segments = 16
		(n.mesh as CapsuleMesh).rings = 6
		n.material_override = _mat
		add_child(n)
		_segs[key] = n
	var length := a.distance_to(b)
	var cap := n.mesh as CapsuleMesh
	cap.radius = radius
	cap.height = length + radius * 2.0
	var y := (b - a) / length if length > 1e-6 else Vector3.UP
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	n.transform = Transform3D(Basis(x * squash.x, y * squash.y, z * squash.z), (a + b) * 0.5)
