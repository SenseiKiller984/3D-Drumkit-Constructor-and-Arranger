class_name MarchingBass
extends PartType
## A drumline bass drum on its own cradle stand: shell axis along X, so its
## heads face left and right, centred `centre_height` up. Origin on the floor
## under the stand.

const ARM_IN := 0.07  # the cradle's arms stand this far in from each head, past the lugs
const ARM_GAP := 0.012  # the arms' arc runs this far outside the shell
const ARM_SPAN := 40.0  # degrees either side of the shell's lowest point
const BAR_DROP := 0.03  # the cradle's bar runs this far under the shell


func _init() -> void:
	id = "marching_bass"
	name = "Marching bass drum"
	category = "drums"
	subcategory = "Marching"
	description = "Drumline bass drum on its own cradle stand, heads facing left and right. Sizes 14–32 in, 12–16 in deep."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Diameter", "in", 14, 32, 22).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 12, 16, 14).in_group("Size"),
		ParamDef.number("centre_height", "Centre height", "cm", 70, 100, 85),
	]
	var finish := DrumCommon.single_head_params("lacquer", "coated", "#1c1c1c")
	finish[-1].label = "Heads"  # one choice for both heads
	params.append_array(finish)


## Height of the shell's axis above the floor (m).
func centre_y(p: Dictionary) -> float:
	return Units.to_m(p["centre_height"], "cm")


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "MarchingBass"
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var h := Units.to_m(p["depth"], "in")
	var cy := centre_y(p)
	var opts := DrumCommon.shell_opts(p)
	opts["bottom_head"] = opts["top_head"]
	opts["hoops"] = "metal"
	opts["vent"] = false
	var shell := DrumShell.build(p["diameter"], p["depth"], opts)
	# The shell's +Y axis turned to +X: its top head faces right.
	shell.transform = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0, cy, 0))
	root.add_child(shell)
	var finish: String = p.get("hardware", "chrome")
	var bar_y := cy - r - BAR_DROP
	root.add_child(_cradle(r, h, cy, bar_y, finish))
	root.add_child(_stand(bar_y, finish))
	return root


## A bar under the shell with a U-arm inside each head, cupping the shell's
## lower part on rubber pads.
func _cradle(r: float, h: float, cy: float, bar_y: float, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Cradle"
	var hw := Materials.hardware(finish)
	var high := Detail.high()
	n.add_child(MeshKit.tube(Vector3(-h * 0.5, bar_y, 0), Vector3(h * 0.5, bar_y, 0), 0.01, hw, 16 if high else 10))
	var clamp := MeshKit.cylinder(0.016, 0.035, hw, 20 if high else 12)
	clamp.position = Vector3(0, bar_y - 0.006, 0)
	n.add_child(clamp)
	var arc_r := r + ARM_GAP
	var pad_size := Vector3(0.03, 0.01, 0.03)
	for sx in [1.0, -1.0]:
		var x: float = sx * (h * 0.5 - ARM_IN)
		var pts := PackedVector3Array()
		var steps := 12 if high else 6
		for k in steps + 1:
			var phi := deg_to_rad(-ARM_SPAN + 2.0 * ARM_SPAN * k / steps)
			pts.append(Vector3(x, cy - arc_r * cos(phi), arc_r * sin(phi)))
		n.add_child(MeshKit.instance(MeshKit.tube_path(pts, 0.007, 12 if high else 8), hw))
		n.add_child(MeshKit.tube(Vector3(x, bar_y, 0), Vector3(x, cy - arc_r, 0), 0.008, hw, 12 if high else 8))
		for phi_deg in [-ARM_SPAN, ARM_SPAN]:
			var phi := deg_to_rad(phi_deg)
			var out := Vector3(0, -cos(phi), sin(phi))  # from the axis toward the pad
			var pad := MeshKit.box(pad_size, Materials.rubber())
			pad.transform = Transform3D(Socket.frame(Vector3.ZERO, out).basis, Vector3(x, cy, 0) + out * (r + 0.0045))
			n.add_child(Detail.tag(pad, "cradle_pad"))
		if high:
			n.add_child(StandKit.wing_bolt(finish, Vector3(x, bar_y + 0.006, -0.012), Vector3(0, 0, -1)))
	if high:
		n.add_child(StandKit.wing_bolt(finish, Vector3(0, bar_y - 0.006, -0.018), Vector3(0, 0, -1)))
	return n


## A tripod and tubes up to the cradle's bar. The tripod sits lower under a
## big drum set low, so it never rises into the shell.
func _stand(bar_y: float, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Stand"
	var base_cm := minf(28.0, bar_y * 100.0 - 8.0)
	n.add_child(StandKit.tripod(70.0, base_cm, finish))
	var start := base_cm * 0.01 * 0.42
	var tubes := StandKit.telescoping(maxf(bar_y - start, 0.05) * 100.0, finish, 2)
	tubes.position = Vector3(0, start, 0)
	n.add_child(tubes)
	return n


func sockets(p: Dictionary) -> Array[Socket]:
	var hoops := DrumCommon.hoop_sockets(strike_points(p))
	hoops[0].with_mirror(hoops[1].id)
	hoops[1].with_mirror(hoops[0].id)
	return hoops


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var h := Units.to_m(p["depth"], "in")
	var cy := centre_y(p)
	return [
		DrumCommon.strike("right_head", "Right head", Vector3(h * 0.5, cy, 0), Vector3.RIGHT, r * 0.3, "hand", r),
		DrumCommon.strike("left_head", "Left head", Vector3(-h * 0.5, cy, 0), Vector3.LEFT, r * 0.3, "hand", r),
	]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Marching bass drum", p, display)
