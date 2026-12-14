class_name KickPedal
extends PartType
## Bass drum pedal clamped to the batter hoop: origin at the hoop clamp on the
## floor, footboard toward +Z. A double pedal adds a free-standing slave pedal
## joined by a drive shaft on the left or right.

const FOOTBOARD := Vector3(0, 0.04, 0.17)
const SHAFT_START := Vector3(0, 0.1, 0.04)


func _init() -> void:
	id = "kick_pedal"
	name = "Bass drum pedal"
	category = "hardware"
	subcategory = "Pedals"
	description = "Single or double bass drum pedal with chain, belt or direct drive."
	mounts_on = PackedStringArray([Socket.PEDAL_HOOP])
	default_holder = "kick_drum"
	params = [
		ParamDef.choice("style", "Style", [["single", "Single"], ["double", "Double"]], "single"),
		ParamDef.choice("drive", "Drive", [["chain", "Chain"], ["belt", "Belt"], ["direct", "Direct"]], "chain"),
		ParamDef.choice("beater", "Beater", [["felt", "Felt"], ["plastic", "Plastic"], ["wood", "Wood"]], "felt"),
		ParamDef.number("shaft_length", "Drive shaft length", "cm", 25, 60, 40).in_group("Double pedal"),
		ParamDef.number("shaft_angle", "Drive shaft angle", "deg", -60, 60, 25).in_group("Double pedal"),
		ParamDef.choice("slave_side", "Slave pedal side", [["left", "Left"], ["right", "Right"]], "left").in_group("Double pedal").mirrored("swap_enum"),
		ParamDef.number("slave_rotation", "Slave pedal toe-out", "deg", -45, 45, 0).in_group("Double pedal"),
		HardwareCommon.finish_param(),
	]


func _side(p: Dictionary) -> float:
	return 1.0 if p.get("slave_side", "left") == "right" else -1.0


## The slave pedal's placement: on the floor, its shaft joint at the end of the drive shaft.
func slave_frame(p: Dictionary) -> Transform3D:
	var s := _side(p)
	var a := deg_to_rad(float(p.get("shaft_angle", 25.0)))
	var dir := Vector3(s * cos(a), 0, sin(a))
	var end := SHAFT_START + dir * Units.to_m(p.get("shaft_length", 40.0), "cm")
	var b := Basis(Vector3.UP, s * deg_to_rad(float(p.get("slave_rotation", 0.0))))
	return Transform3D(b, end - b * SHAFT_START)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "KickPedal"
	var finish: String = p.get("hardware", "chrome")
	root.add_child(_pedal(p, finish, true))
	if p.get("style", "single") == "double":
		var slave := _pedal(p, finish, false)
		slave.transform = slave_frame(p)
		root.add_child(slave)
		var hw := Materials.hardware(finish)
		var end := slave_frame(p) * SHAFT_START
		root.add_child(MeshKit.tube(SHAFT_START, end, 0.007, hw, 10))
		for joint in [SHAFT_START, end]:
			var u := MeshKit.sphere(0.012, hw, 10)
			u.position = joint
			root.add_child(u)
	return root


func _pedal(p: Dictionary, finish: String, primary: bool) -> Node3D:
	var root := Node3D.new()
	var hw := Materials.hardware(finish)
	var dark := Materials.hardware("black")
	var base := MeshKit.box(Vector3(0.1, 0.008, 0.3), dark)
	base.position = Vector3(0, 0.004, 0.13)
	root.add_child(base)
	var heel := MeshKit.box(Vector3(0.07, 0.03, 0.05), hw)
	heel.position = Vector3(0, 0.02, 0.27)
	root.add_child(heel)
	var board := MeshKit.box(Vector3(0.085, 0.008, 0.22), Materials.hardware("brushed"))
	board.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(18)), Vector3(0, 0.055, 0.17))
	root.add_child(board)
	for sx in [-1.0, 1.0]:
		root.add_child(MeshKit.tube(Vector3(sx * 0.05, 0.008, 0.03), Vector3(sx * 0.05, 0.14, 0.03), 0.008, dark, 10))
	root.add_child(MeshKit.tube(Vector3(-0.055, 0.13, 0.03), Vector3(0.055, 0.13, 0.03), 0.006, hw, 10))
	var drive_color := Color(0.1, 0.1, 0.1) if p.get("drive", "chain") != "direct" else Color(0.6, 0.6, 0.62)
	var drive := MeshKit.box(Vector3(0.012, 0.075, 0.012), Materials.plastic(drive_color, 0.4))
	drive.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-20)), Vector3(0.035, 0.1, 0.06))
	root.add_child(drive)
	var spring := MeshKit.cylinder(0.008, 0.09, hw, 10)
	spring.position = Vector3(-0.055, 0.09, 0.03)
	root.add_child(spring)
	if not primary:
		return root
	# Beater: rod from the axle up to a head that rests just off the batter head.
	var head_pos := Vector3(0, 0.33, -0.005)
	root.add_child(MeshKit.tube(Vector3(0, 0.13, 0.03), head_pos, 0.004, hw, 8))
	var colours := {"felt": Color(0.88, 0.86, 0.8), "plastic": Color(0.08, 0.08, 0.09), "wood": Color(0.55, 0.36, 0.18)}
	var head := MeshKit.cylinder(0.025, 0.04, Materials.plastic(colours.get(p.get("beater", "felt"), Color.WHITE), 0.85), 16)
	head.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), head_pos + Vector3(0, 0, 0.02))
	root.add_child(head)
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"id": "foot", "label": "Footboard", "limb": "foot", "pos": FOOTBOARD, "normal": Vector3.UP, "ring": 0.0}]
	if p.get("style", "single") == "double":
		out.append({"id": "slave_foot", "label": "Slave footboard", "limb": "foot", "pos": slave_frame(p) * FOOTBOARD, "normal": Vector3.UP, "ring": 0.0})
	return out


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"type": "capsule", "a": Vector3(0, 0.03, 0.02), "b": Vector3(0, 0.03, 0.28), "radius": 0.05}]
	if p.get("style", "single") == "double":
		var f := slave_frame(p)
		out.append({"type": "capsule", "a": f * Vector3(0, 0.03, 0.02), "b": f * Vector3(0, 0.03, 0.28), "radius": 0.05})
	return out


func parts_label(p: Dictionary, _display: String) -> String:
	var style := "Double" if p.get("style", "single") == "double" else "Single"
	return "%s bass drum pedal, %s drive" % [style, p.get("drive", "chain")]
