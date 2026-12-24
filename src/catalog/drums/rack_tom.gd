class_name RackTom
extends PartType
## Rack tom, centred on its origin with the batter head up. Its bracket is on
## the -Z side; the tom arm's rod runs up from just below the bottom hoop into
## the bracket, so the mount point (the arm's elbow end) is under the bracket.


const ROD_GAP := 0.03  # how far below the bottom hoop the tom arm's elbow sits
const BRACKET_CLEAR := 0.009  # the hoops reach 8 mm past the shell's edge; the bracket stays inside that


func _init() -> void:
	id = "rack_tom"
	name = "Rack tom"
	category = "drums"
	subcategory = "Toms"
	description = "Mounted tom on a tom post. Sizes 6–18 in, 2–16 in deep (2–5 in deep is a pancake tom); single-headed makes a concert tom."
	mounts_on = PackedStringArray([Socket.TOM_POST])
	default_holder = "tom_stand"
	params = [
		ParamDef.number("diameter", "Diameter", "in", 6, 18, 12).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 2, 16, 9).in_group("Size"),
		ParamDef.boolean("single_headed", "Single-headed (concert tom)", false),
	]
	params.append_array(DrumCommon.finish_params("coated", "clear"))


func _radius(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


## How much the heights of a bracket whose tallest piece is `tallest_m` tall
## shrink so it stays between the hoops of a shell `depth_m` deep: 1 from
## about 3.6 in deep, so every tom 5 in deep or more keeps today's bracket.
static func bracket_scale(depth_m: float, tallest_m: float) -> float:
	return clampf((depth_m - 2.0 * BRACKET_CLEAR) / tallest_m, 0.0, 1.0)


## Where the arm's rod ends, below the bracket, in the tom's own space.
func rod_end(p: Dictionary) -> Vector3:
	return Vector3(0, -(Units.to_m(p["depth"], "in") * 0.5 + ROD_GAP), -(_radius(p) + 0.03))


func mount_offset(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(), -rod_end(p))


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "RackTom"
	var r := _radius(p)
	var opts := DrumCommon.shell_opts(p)
	opts["single"] = p.get("single_headed", false)
	root.add_child(DrumShell.build(p["diameter"], p["depth"], opts))
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var h := Units.to_m(p["depth"], "in")
	if Detail.high():
		_high_bracket(root, r, hw, bracket_scale(h, 0.074))
		add_rod(root, rod_end(p), 0.03, hw)
		return root
	var bracket := MeshKit.box(Vector3(0.045, 0.06 * bracket_scale(h, 0.06), 0.02), hw)
	bracket.name = "Bracket"
	bracket.position = Vector3(0, 0, -(r + 0.012))
	root.add_child(bracket)
	var receiver := MeshKit.cylinder(0.011, 0.06, hw, 16)
	receiver.position = Vector3(0, 0, -(r + 0.03))
	root.add_child(receiver)
	root.add_child(MeshKit.tube(Vector3(0, 0, -(r + 0.02)), Vector3(0, 0, -(r + 0.03)), 0.008, hw, 10))
	add_rod(root, rod_end(p), 0.03, hw)
	return root


## The tom arm's rod from `end` up into a receiver whose centre is `end`
## raised to y = 0, with a memory lock under the receiver.
static func add_rod(root: Node3D, end: Vector3, receiver_half: float, hw: Material) -> void:
	var top := Vector3(end.x, 0.0, end.z)
	root.add_child(MeshKit.tube(end, top, 0.0085, hw, 10))
	var lock := MeshKit.cylinder(0.014, 0.012, hw, 14)
	lock.position = top - Vector3(0, receiver_half + 0.008, 0)
	root.add_child(lock)
	if Detail.high():
		Detail.tag(lock, "memory_lock")
		var key := MeshKit.box(Vector3(0.006, 0.006, 0.006), hw)  # the lock's key bolt
		key.position = lock.position + Vector3(0, 0, -0.017)
		root.add_child(key)


## High detail bracket: a plate on a gasket, a cast body and neck, and the
## receiver with a T-handle screw. `s` shrinks the bracket's heights to fit a
## shallow shell.
func _high_bracket(root: Node3D, r: float, hw: Material, s: float) -> void:
	var bracket := Node3D.new()
	bracket.name = "Bracket"
	var plate := MeshKit.box(Vector3(0.05, 0.07 * s, 0.004), hw)
	plate.position = Vector3(0, 0, -(r + 0.0005))
	bracket.add_child(plate)
	var gasket := MeshKit.box(Vector3(0.054, 0.074 * s, 0.0008), Materials.rubber())
	gasket.position = Vector3(0, 0, -(r - 0.0011))
	bracket.add_child(gasket)
	var body := MeshKit.box(Vector3(0.036, 0.05 * s, 0.016), hw)
	body.position = Vector3(0, 0, -(r + 0.0105))
	bracket.add_child(body)
	root.add_child(bracket)
	root.add_child(MeshKit.tube(Vector3(0, 0, -(r + 0.018)), Vector3(0, 0, -(r + 0.03)), 0.008, hw, 12))
	var receiver := MeshKit.cylinder(0.011, 0.06, hw, 20)
	receiver.position = Vector3(0, 0, -(r + 0.03))
	root.add_child(receiver)
	var stem_end := Vector3(0, 0.015, -(r + 0.052))
	root.add_child(MeshKit.tube(Vector3(0, 0.015, -(r + 0.04)), stem_end, 0.0028, hw, 10))
	root.add_child(MeshKit.tube(stem_end + Vector3(-0.012, 0, 0), stem_end + Vector3(0.012, 0, 0), 0.0025, hw, 10))


func sockets(p: Dictionary) -> Array[Socket]:
	return DrumCommon.hoop_sockets(strike_points(p))


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [DrumCommon.batter_strike(Vector3(0, Units.to_m(p["depth"], "in") * 0.5, 0), _radius(p))]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Concert tom" if p.get("single_headed", false) else "Rack tom", p, display)
