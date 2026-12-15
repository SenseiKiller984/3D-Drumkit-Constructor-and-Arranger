class_name HihatStand
extends PartType
## Hi-hat stand: footboard toward +Z, legs behind, pull rod up the main tube to
## the cymbal seat at `height`.


func _init() -> void:
	id = "hihat_stand"
	name = "Hi-hat stand"
	category = "hardware"
	subcategory = "Hi-hat stands"
	description = "Pedal-operated hi-hat stand, two or three legs, seat 70–110 cm high."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.choice("legs", "Legs", [["two", "Two legs"], ["three", "Three legs"]], "three"),
		ParamDef.number("height", "Seat height", "cm", 70, 110, 90),
		ParamDef.number("tilt", "Seat tilt", "deg", 0, 15, 0),
		ParamDef.number("leg_rotation", "Leg rotation", "deg", -180, 180, 0).in_group("Legs").mirrored("negate"),
		ParamDef.number("leg_spread", "Leg spread", "cm", 40, 60, 50).in_group("Legs"),
		ParamDef.choice("braced", "Legs", [["single", "Single-braced"], ["double", "Double-braced"]], "double").in_group("Legs"),
		HardwareCommon.finish_param(),
	]


const BASE_CM := 32.0
const FOOTBOARD := Vector3(0, 0.05, 0.25)


func sockets(p: Dictionary) -> Array[Socket]:
	var h := Units.to_m(p["height"], "cm")
	return [
		Socket.at("top", Socket.HIHAT, "Hi-hat seat", Vector3(0, h, 0), HardwareCommon.tilted_axis(p["tilt"], 0.0)),
		HardwareCommon.main_tube(Units.to_m(BASE_CM, "cm"), h - 0.1),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "HihatStand"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var h := Units.to_m(p["height"], "cm")
	var base_m := Units.to_m(BASE_CM, "cm")
	var rot := float(p.get("leg_rotation", 0.0))
	if p.get("legs", "three") == "three":
		# Legs at 180° ± 120°, so the footboard sits between the two front legs.
		HardwareCommon.base_and_tubes(root, p, BASE_CM, h - 0.03, 2, 180.0 + rot)
	else:
		var tubes := StandKit.telescoping((h - 0.03 - 0.05) * 100.0, finish, 2)
		tubes.position = Vector3(0, 0.05, 0)
		root.add_child(tubes)
		var spread := Units.to_m(p.get("leg_spread", 50.0), "cm") * 0.5
		for sx in [-1.0, 1.0]:
			var ang := deg_to_rad(180.0 + rot + sx * 55.0)
			var foot := Vector3(sin(ang), 0, cos(ang)) * spread + Vector3(0, 0.012, 0)
			root.add_child(MeshKit.tube(Vector3(0, base_m, 0), foot, 0.0065, hw, 8))
			if Detail.high():
				root.add_child(StandKit.rubber_foot(foot))
				continue
			var pad := MeshKit.cylinder(0.013, 0.012, Materials.rubber(), 12)
			pad.position = Vector3(foot.x, 0.006, foot.z)
			root.add_child(pad)
	# Seat, tilt screw, and the pull rod above it.
	var seat := MeshKit.cylinder(0.022, 0.012, hw, 16)
	HardwareCommon.put_along(root, seat, Vector3(0, h - 0.006, 0), HardwareCommon.tilted_axis(p["tilt"], 0.0))
	if Detail.high():
		# The seat's tilter post stands on the top tube, its thumb screw to the side.
		var post := MeshKit.tube(Vector3(0, h - 0.031, 0), Vector3(0, h - 0.0115, 0), 0.0095, hw, 24)
		post.name = "SeatPost"
		root.add_child(Detail.tag(post, "seat_post"))
		var screw := MeshKit.tube(Vector3(0.009, h - 0.021, 0), Vector3(0.017, h - 0.021, 0), 0.0022, Pbr.threaded(finish), 10)
		root.add_child(Detail.tiny(screw))
		var thumb := MeshKit.tube(Vector3(0.017, h - 0.021, 0), Vector3(0.022, h - 0.021, 0), 0.0055, hw, 16)
		root.add_child(Detail.tiny(thumb))
		_high_pedal(root, finish, p.get("legs", "three") == "three", base_m, h)
		return root
	root.add_child(MeshKit.tube(Vector3(0, h - 0.03, 0), Vector3(0, h + 0.12, 0), 0.0035, hw, 8))
	# Pedal: base plate, footboard and the linkage up to the tube.
	var dark := Materials.hardware("black")
	var plate := MeshKit.box(Vector3(0.1, 0.008, 0.34), dark)
	plate.position = Vector3(0, 0.004, 0.17)
	root.add_child(plate)
	var board := MeshKit.box(Vector3(0.09, 0.008, 0.24), Materials.hardware("brushed"))
	board.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(14)), Vector3(0, 0.055, 0.22))
	root.add_child(board)
	root.add_child(MeshKit.tube(Vector3(0, 0.07, 0.1), Vector3(0, 0.12, 0.0), 0.004, hw, 8))
	return root


## High detail: a threaded pull rod, the spring housing on the lower tube
## with its tension knob, and the pedal: grip footboard on a heel hinge, its
## chain pulling the rod down from under the tube.
func _high_pedal(root: Node3D, finish: String, three_legs: bool, base_m: float, h: float) -> void:
	var hw := Materials.hardware(finish)
	var dark := Materials.hardware("black")
	var rod := MeshKit.along(MeshKit.rod_mesh(0.15, 0.0035, 10), Vector3(0, h - 0.03, 0), Vector3(0, h + 0.12, 0), Pbr.threaded(finish))
	rod.name = "PullRod"
	root.add_child(Detail.tag(rod, "pull_rod"))
	# Spring housing on the lower tube, its tension knob toward the drummer.
	var tube_bottom := base_m * 0.42 if three_legs else 0.05
	var low := tube_bottom + 0.02
	var housing := Node3D.new()
	housing.name = "SpringHousing"
	housing.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(StandKit.TUBE_R[0], low + 0.07), Vector2(0.016, low + 0.07),
		Vector2(0.0195, low + 0.066), Vector2(0.0205, low + 0.06), Vector2(0.0205, low + 0.01), Vector2(0.0195, low + 0.004),
		Vector2(0.016, low), Vector2(StandKit.TUBE_R[0], low)]), dark, 40))
	var knob := MeshKit.tube(Vector3(0, low + 0.035, 0.019), Vector3(0, low + 0.035, 0.031), 0.009, hw, 24)
	housing.add_child(knob)
	for k in 12:
		var a := TAU * k / 12.0
		var ridge := MeshKit.box(Vector3(0.0016, 0.0016, 0.012), hw)
		ridge.position = Vector3(cos(a) * 0.009, low + 0.035 + sin(a) * 0.009, 0.025)
		housing.add_child(Detail.tiny(ridge))
	root.add_child(Detail.tag(housing, "spring_housing"))
	# Pedal: base plate, heel plate and hinge, footboard.
	var plate := MeshKit.box(Vector3(0.1, 0.008, 0.34), dark)
	plate.position = Vector3(0, 0.004, 0.17)
	root.add_child(plate)
	var heel := MeshKit.box(Vector3(0.08, 0.01, 0.04), dark)
	heel.position = Vector3(0, 0.013, 0.318)
	root.add_child(heel)
	root.add_child(PedalKit.heel_hinge(Vector3(0, 0.022, 0.332), 0.075, finish))
	var board_xf := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(14)), Vector3(0, 0.055, 0.22))
	root.add_child(PedalKit.footboard(board_xf, Vector2(0.09, 0.24), finish))
	# The chain runs from the toe up to the pull rod's foot under the tube.
	var toe := board_xf * Vector3(0, 0.012, -0.105)
	var rod_foot := Vector3(0, minf(0.125, tube_bottom - 0.012), 0.01)
	root.add_child(PedalKit.chain(toe, rod_foot, 0.0, finish))
	var clevis := MeshKit.box(Vector3(0.012, 0.014, 0.01), hw)
	clevis.position = rod_foot + Vector3(0, 0.006, 0)
	root.add_child(clevis)
	root.add_child(MeshKit.tube(rod_foot + Vector3(0, 0.012, 0), Vector3(0, tube_bottom + 0.005, 0), 0.0035, hw, 10))


func strike_points(_p: Dictionary) -> Array[Dictionary]:
	return [{"id": "foot", "label": "Footboard", "limb": "foot", "pos": FOOTBOARD, "normal": Vector3.UP, "ring": 0.0}]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var h := Units.to_m(p["height"], "cm")
	return [
		{"type": "capsule", "a": Vector3(0, 0.35, 0), "b": Vector3(0, h, 0), "radius": 0.03},
		{"type": "capsule", "a": Vector3(0, 0.03, 0.04), "b": Vector3(0, 0.03, 0.3), "radius": 0.05},
	]


func parts_label(p: Dictionary, _display: String) -> String:
	return "Hi-hat stand, %s legs" % ("two" if p.get("legs", "three") == "two" else "three")
