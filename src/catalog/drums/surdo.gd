class_name Surdo
extends PartType
## The surdo: a deep samba bass drum standing on three floor-tom legs, with
## tall hoops top and bottom and long tension rods from hoop to hoop. A floor
## piece: the origin is on the floor under the drum, the batter up.

const SHELLS := [["aluminium", "Aluminium"], ["steel", "Steel"], ["wood", "Wood"]]
const ROD_R := 0.003


func _init() -> void:
	id = "surdo"
	name = "Surdo"
	category = "drums"
	subcategory = "World drums"
	description = "Deep samba (batucada) bass drum on three legs: metal or wood shell, tall hoops and long tension rods from hoop to hoop. Sizes 14–24 in, 16–24 in deep."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Diameter", "in", 14, 24, 18).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 16, 24, 20).in_group("Size"),
		ParamDef.number("head_height", "Head height", "cm", 55, 90, 70),
		ParamDef.choice("shell", "Shell", SHELLS, "aluminium"),
	]
	params.append_array(DrumCommon.finish_params("coated", "coated"))


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func _h(p: Dictionary) -> float:
	return Units.to_m(p["depth"], "in")


## The batter head's height: as set, but never so low that the bottom hoop
## comes within 3 cm of the floor.
func batter_height(p: Dictionary) -> float:
	return maxf(Units.to_m(p["head_height"], "cm"), _h(p) + MarchingSnare.HOOP_RISE + 0.03)


## Tension rods: 8 below 17 in, 10 below 21 in, else 12.
static func rod_count(diameter_in: float) -> int:
	if diameter_in < 17.0:
		return 8
	return 10 if diameter_in < 21.0 else 12


func sockets(p: Dictionary) -> Array[Socket]:
	return DrumCommon.hoop_sockets(strike_points(p), false, MarchingSnare.CLIP_RISE, MarchingSnare.HOOP_OUT)


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [DrumCommon.batter_strike(Vector3(0, batter_height(p), 0), _r(p))]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Surdo", p, display)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Surdo"
	var r := _r(p)
	var h := _h(p)
	var cy := batter_height(p) - h * 0.5
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var opts := DrumCommon.shell_opts(p)
	opts["lugs"] = false
	opts["vent"] = false
	var mat := DrumCommon.shell_material(str(p.get("shell", "aluminium")), p)
	if mat != null:
		opts["shell_material"] = mat
	var shell := DrumShell.build(p["diameter"], p["depth"], opts)
	shell.position = Vector3(0, cy, 0)
	root.add_child(shell)
	var count := rod_count(float(p["diameter"]))
	for side in [1.0, -1.0]:
		var hoop := MarchingSnare.tall_hoop(side, r, h, count, hw)
		hoop.position = Vector3(0, cy, 0)
		root.add_child(hoop)
	root.add_child(_rods(r, h, cy, count, hw, finish))
	# Three legs, each in the gap between two rods nearest a third of the way round.
	var step := TAU / float(count)
	for k in 3:
		var ang := roundf((PI + TAU * float(k) / 3.0) / step) * step
		FloorTom.add_leg(root, r, ang, cy + h * 0.25, hw)
	return root


## `count` rods from the bottom hoop's ears to the top's, MarchingSnare.LUG_AXIS
## out from the shell. High threads their ends and puts a washer and nut on
## each beyond its ear.
func _rods(r: float, h: float, cy: float, count: int, hw: Material, finish: String) -> Node3D:
	var rods := Node3D.new()
	rods.name = "Rods"
	var high := Detail.high()
	var end_y := h * 0.5 - MarchingSnare.HOOP_IN + 0.004  # an ear's outer face
	var thread := 0.03
	var thread_mesh: Mesh = MeshKit.rod_mesh(thread + 0.008, ROD_R, 10) if high else null
	var threaded: Material = Pbr.threaded(finish) if high else null
	for k in count:
		var a := TAU * (float(k) + 0.5) / float(count)
		var at := Vector3(sin(a), 0, cos(a)) * (r + MarchingSnare.LUG_AXIS)
		if not high:
			rods.add_child(MeshKit.tube(at + Vector3(0, cy - end_y, 0), at + Vector3(0, cy + end_y, 0), ROD_R, hw, 8))
			continue
		var rod := Node3D.new()
		rod.name = "Rod"
		rod.add_child(MeshKit.tube(at + Vector3(0, cy - end_y + thread, 0), at + Vector3(0, cy + end_y - thread, 0), ROD_R, hw, 10))
		for side in [1.0, -1.0]:
			var mid: float = cy + side * (end_y - thread + (thread + 0.008) * 0.5)
			rod.add_child(MeshKit.instance(thread_mesh, threaded, MeshKit.at(at + Vector3(0, mid, 0))))
			var washer := MeshKit.cylinder(0.0042, 0.0012, hw, 16)
			washer.position = at + Vector3(0, cy + side * (end_y + 0.0006), 0)
			rod.add_child(Detail.tiny(washer))
			var nut := MeshKit.cylinder(0.0038, 0.005, hw, 6)
			nut.position = at + Vector3(0, cy + side * (end_y + 0.0012 + 0.0025), 0)
			rod.add_child(Detail.tiny(nut))
		rods.add_child(rod)
	return rods
