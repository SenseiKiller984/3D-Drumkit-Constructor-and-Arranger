class_name FloorTom
extends PartType
## Floor tom on three legs; origin on the floor under the drum's centre.


func _init() -> void:
	id = "floor_tom"
	name = "Floor tom"
	category = "drums"
	subcategory = "Toms"
	description = "Tom standing on its own legs. Sizes 12–20 in."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Diameter", "in", 12, 20, 16).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 12, 20, 16).in_group("Size"),
		ParamDef.number("batter_height", "Batter head height", "cm", 40, 75, 58),
		ParamDef.boolean("single_headed", "Single-headed (concert tom)", false),
	]
	params.append_array(DrumCommon.finish_params("coated", "clear"))


## Batter head height in metres, raised if needed so the drum never meets the floor.
func batter_height(p: Dictionary) -> float:
	var h := Units.to_m(p["depth"], "in")
	return maxf(Units.to_m(p["batter_height"], "cm"), h + 0.03)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "FloorTom"
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var h := Units.to_m(p["depth"], "in")
	var cy := batter_height(p) - h * 0.5
	var opts := DrumCommon.shell_opts(p)
	opts["single"] = p.get("single_headed", false)
	var shell := DrumShell.build(p["diameter"], p["depth"], opts)
	shell.position = Vector3(0, cy, 0)
	root.add_child(shell)
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	# Legs sit in the gaps between lugs, one away from the drummer and two toward.
	var count := DrumShell.lug_count(p["diameter"])
	for k in 3:
		add_leg(root, r, PI + TAU * k / 3.0 + PI / count, cy + h * 0.25, hw)
	return root


## One leg as a floor tom has it, at the current detail level: a bracket at
## height `at_y` on a shell of radius `r`, facing (sin ang, 0, cos ang), and
## the leg from just above it out and down to a foot on the floor.
static func add_leg(root: Node3D, r: float, ang: float, at_y: float, hw: Material) -> void:
	var dir := Vector3(sin(ang), 0, cos(ang))
	var top := dir * (r + 0.022) + Vector3(0, at_y + 0.03, 0)
	var foot := dir * (r + 0.07) + Vector3(0, 0.012, 0)
	if Detail.high():
		_high_leg(root, r, ang, dir, at_y, top, foot, hw)
		return
	var block := MeshKit.box(Vector3(0.03, 0.05, 0.025), hw)
	block.transform = Transform3D(Basis(Vector3.UP, ang), dir * (r + 0.012) + Vector3(0, at_y, 0))
	root.add_child(block)
	root.add_child(MeshKit.tube(top, foot, 0.0055, hw, 10))
	var pad := MeshKit.sphere(0.012, Materials.rubber(), 10)
	pad.position = foot
	root.add_child(pad)


## High detail leg: a bracket (plate on a gasket, web, and a housing round the
## leg), an eye bolt with a wing screw that clamps the leg, a capped leg, and
## a rubber foot.
static func _high_leg(root: Node3D, r: float, ang: float, dir: Vector3, at_y: float, top: Vector3, foot: Vector3, hw: Material) -> void:
	var face := Basis(Vector3.UP, ang)
	var d := (foot - top).normalized()
	var through := top.lerp(foot, (top.y - at_y) / (top.y - foot.y))  # where the leg passes the bracket
	var bracket := Node3D.new()
	bracket.name = "LegBracket"
	var plate := MeshKit.box(Vector3(0.03, 0.05, 0.004), hw)
	plate.transform = Transform3D(face, dir * (r + 0.0005) + Vector3(0, at_y, 0))
	bracket.add_child(plate)
	var gasket := MeshKit.box(Vector3(0.034, 0.054, 0.0008), Materials.rubber())
	gasket.transform = Transform3D(face, dir * (r - 0.0011) + Vector3(0, at_y, 0))
	bracket.add_child(gasket)
	var web := MeshKit.box(Vector3(0.014, 0.04, 0.016), hw)
	web.transform = Transform3D(face, dir * (r + 0.01) + Vector3(0, at_y, 0))
	bracket.add_child(web)
	bracket.add_child(MeshKit.tube(through - d * 0.0225, through + d * 0.0225, 0.0105, hw, 18))
	root.add_child(Detail.tag(bracket, "leg_bracket"))
	var bolt := Node3D.new()
	bolt.name = "EyeBolt"
	bolt.add_child(MeshKit.tube(through + dir * 0.0095, through + dir * 0.0185, 0.003, hw, 10))
	var wing := MeshKit.box(Vector3(0.022, 0.009, 0.0025), hw)
	wing.transform = Transform3D(face, through + dir * 0.0195)
	bolt.add_child(wing)
	root.add_child(Detail.tag(bolt, "eye_bolt"))
	root.add_child(MeshKit.tube(top, foot - d * 0.03, 0.0055, hw, 10))
	root.add_child(MeshKit.tube(top - d * 0.004, top + d * 0.002, 0.0062, Materials.plastic(Color(0.03, 0.03, 0.03), 0.6), 12))
	root.add_child(Detail.tag(DrumCommon.rubber_foot(top, foot, 0.0055), "leg_foot"))


func sockets(p: Dictionary) -> Array[Socket]:
	return DrumCommon.hoop_sockets(strike_points(p))


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["diameter"], "in") * 0.5
	return [DrumCommon.batter_strike(Vector3(0, batter_height(p), 0), r)]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Concert floor tom" if p.get("single_headed", false) else "Floor tom", p, display)
