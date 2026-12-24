class_name Cuica
extends PartType
## The cuíca: a Brazilian friction drum, a metal body with one head toward the
## player and a thin bamboo stick inside, fixed to the head's centre. It lies
## in a cradle on a percussion post.

const STICK_R := 0.003
const STICK_SHARE := 0.7  # of the depth


func _init() -> void:
	id = "cuica"
	name = "Cuíca"
	category = "drums"
	subcategory = "World drums"
	description = "Brazilian friction drum (cuica): a metal body with one head toward the player and a thin stick inside, fixed to the head's centre. Heads 6–10 in, 9–12 in deep."
	mounts_on = PackedStringArray([Socket.PERCUSSION_POST])
	default_holder = "percussion_stand"
	holder_params = {"height": 80.0}
	params = [
		ParamDef.number("diameter", "Diameter", "in", 6, 10, 8).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 9, 12, 10).in_group("Size"),
		ParamDef.choice("hardware", "Body", Materials.HARDWARE_FINISHES, "brushed").in_group("Finish"),
		ParamDef.choice("top_head", "Head", WorldCommon.SKIN_HEADS, "skin").in_group("Heads"),
	]


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func _h(p: Dictionary) -> float:
	return Units.to_m(p["depth"], "in")


func centre_y(p: Dictionary) -> float:
	return WorldCommon.cradle_centre_y(_r(p))


func sockets(p: Dictionary) -> Array[Socket]:
	return DrumCommon.hoop_sockets(strike_points(p))


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [DrumCommon.strike("head", "Head", Vector3(0, centre_y(p), _h(p) * 0.5), Vector3.BACK, _r(p) * 0.3, "hand", _r(p))]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Cuíca", p, display)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Cuica"
	var h := _h(p)
	var finish: String = p.get("hardware", "brushed")
	var shell := DrumShell.build(p["diameter"], p["depth"], {
		"single": true, "vent": false, "hardware": finish,
		"shell_material": Materials.hardware(finish), "top_head": p.get("top_head", "skin")})
	shell.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, centre_y(p), 0))
	root.add_child(shell)
	root.add_child(_stick(h, centre_y(p)))
	WorldCommon.add_cradle(root, _r(p), Vector3.BACK, finish)
	return root


## The bamboo stick from the head's centre back along the axis for 0.7 of the
## depth. High ties it to the head with a knot and shows bamboo's nodes.
static func _stick(h: float, cy: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Stick"
	var bamboo := Materials.drum("wood_natural", Color8(205, 180, 120))
	var front := h * 0.5
	var back := front - STICK_SHARE * h
	n.add_child(MeshKit.tube(Vector3(0, cy, front), Vector3(0, cy, back), STICK_R, bamboo, 8))
	if Detail.high():
		var knot := MeshKit.ring(0.0045, 0.002, WorldCommon.rope(), 16)
		knot.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, cy, front - 0.004))
		n.add_child(Detail.tiny(knot))
		var z := front - 0.05
		while z > back + 0.02:
			var node := MeshKit.ring(STICK_R, 0.0006, bamboo, 12)
			node.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, cy, z))
			n.add_child(Detail.tiny(node))
			z -= 0.05
	return n
