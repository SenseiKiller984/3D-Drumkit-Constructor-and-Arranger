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
	var shell := DrumShell.build(p["diameter"], p["depth"], DrumCommon.shell_opts(p))
	shell.position = Vector3(0, cy, 0)
	root.add_child(shell)
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	# Legs sit in the gaps between lugs, one away from the drummer and two toward.
	var count := DrumShell.lug_count(p["diameter"])
	for k in 3:
		var ang := PI + TAU * k / 3.0 + PI / count
		var dir := Vector3(sin(ang), 0, cos(ang))
		var top := dir * (r + 0.022) + Vector3(0, cy + h * 0.25 + 0.03, 0)
		var block := MeshKit.box(Vector3(0.03, 0.05, 0.025), hw)
		block.transform = Transform3D(Basis(Vector3.UP, ang), dir * (r + 0.012) + Vector3(0, cy + h * 0.25, 0))
		root.add_child(block)
		var foot := dir * (r + 0.07) + Vector3(0, 0.012, 0)
		root.add_child(MeshKit.tube(top, foot, 0.0055, hw, 10))
		var pad := MeshKit.sphere(0.012, Materials.rubber(), 10)
		pad.position = foot
		root.add_child(pad)
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["diameter"], "in") * 0.5
	return [DrumCommon.batter_strike(Vector3(0, batter_height(p), 0), r)]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var bh := batter_height(p)
	return [DrumCommon.upright_cylinder(Vector3(0, bh * 0.5, 0), r + 0.02, bh * 0.5)]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Floor tom", p, display)
