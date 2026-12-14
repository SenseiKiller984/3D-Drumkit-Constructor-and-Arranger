class_name Timbales
extends PartType
## A pair of single-headed metal timbales side by side on a stand, heads level
## at `height`, with a post between them for a cowbell. Origin on the floor
## under the stand. `small_side` says which side the smaller drum is on.

const DEPTH_IN := 6.5


func _init() -> void:
	id = "timbales"
	name = "Timbales"
	category = "drums"
	subcategory = "Hand & Latin drums"
	description = "Pair of metal-shelled timbales (13/14 or 14/15 in) on a stand, with a post for a cowbell."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("small", "Small drum", "in", 12, 14, 13).in_group("Size"),
		ParamDef.number("large", "Large drum", "in", 13, 15, 14).in_group("Size"),
		ParamDef.number("height", "Head height", "cm", 75, 110, 92),
		ParamDef.choice("small_side", "Small drum on the", [["left", "Left"], ["right", "Right"]], "left").mirrored("swap_enum"),
		ParamDef.choice("shell", "Shell", [["steel", "Steel"], ["brass", "Brass"]], "steel").in_group("Finish"),
		HardwareCommon.finish_param(),
	]


## [[x, radius, diameter in], ...] for the small then the large drum.
func _drums(p: Dictionary) -> Array:
	var s := -1.0 if p.get("small_side", "left") == "left" else 1.0
	var rs := Units.to_m(p["small"], "in") * 0.5
	var rl := Units.to_m(p["large"], "in") * 0.5
	return [[s * (rs + 0.025), rs, float(p["small"])], [-s * (rl + 0.025), rl, float(p["large"])]]


func _top(p: Dictionary) -> float:
	return Units.to_m(p["height"], "cm")


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("post", Socket.PERCUSSION_POST, "Cowbell post", Vector3(0, _top(p) + 0.12, 0), Vector3.UP)]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Timbales"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var top := _top(p)
	var depth := Units.to_m(DEPTH_IN, "in")
	var yoke_y := top - depth - 0.03
	var opts := {"single": true, "vent": false, "top_head": "clear", "hardware": finish,
		"shell_material": DrumCommon.shell_material(p.get("shell", "steel"), p)}
	var drums := _drums(p)
	for d in drums:
		var shell := DrumShell.build(d[2], DEPTH_IN, opts)
		shell.position = Vector3(d[0], top - depth * 0.5, 0)
		root.add_child(shell)
		root.add_child(MeshKit.tube(Vector3(d[0], yoke_y, 0), Vector3(d[0] + signf(d[0]) * (d[1] + 0.01), top - depth * 0.5, 0), 0.007, hw, 8))
		root.add_child(MeshKit.tube(Vector3(d[0], yoke_y, 0), Vector3(d[0] - signf(d[0]) * (d[1] + 0.01), top - depth * 0.5, 0), 0.007, hw, 8))
	root.add_child(MeshKit.tube(Vector3(drums[0][0], yoke_y, 0), Vector3(drums[1][0], yoke_y, 0), 0.01, hw, 10))
	DrumCommon.add_stand(root, yoke_y, finish, 55.0)
	root.add_child(MeshKit.tube(Vector3(0, yoke_y, 0), Vector3(0, top + 0.12, 0), 0.007, hw, 8))
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var d := _drums(p)
	return [
		DrumCommon.strike("small", "Small timbale", Vector3(d[0][0], _top(p), 0), Vector3.UP, d[0][1] * 0.3),
		DrumCommon.strike("large", "Large timbale", Vector3(d[1][0], _top(p), 0), Vector3.UP, d[1][1] * 0.3),
	]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var depth := Units.to_m(DEPTH_IN, "in")
	var out: Array[Dictionary] = []
	for d in _drums(p):
		out.append(DrumCommon.upright_cylinder(Vector3(d[0], _top(p) - depth * 0.5, 0), d[1] + 0.015, depth * 0.5))
	out.append({"type": "capsule", "a": Vector3(0, 0.3, 0), "b": Vector3(0, _top(p) - depth, 0), "radius": 0.02})
	return out


func parts_label(p: Dictionary, display: String) -> String:
	return "Timbales %s + %s" % [Units.format_param(p["small"], "in", display), Units.format_param(p["large"], "in", display)]
