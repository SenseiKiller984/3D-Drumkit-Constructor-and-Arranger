class_name KickDrum
extends PartType
## Bass drum on its side: shell axis along Z, batter head at +Z (toward the
## drummer), resting on its bottom hoops at y = 0 with spurs at the front sides.


func _init() -> void:
	id = "kick_drum"
	name = "Bass drum"
	category = "drums"
	subcategory = "Bass drums"
	description = "Kick drum played with a pedal. Sizes 16–28 in."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Diameter", "in", 16, 28, 22).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 12, 26, 18).in_group("Size"),
		ParamDef.boolean("port", "Port hole in front head", true).in_group("Heads"),
		ParamDef.boolean("tom_mount", "Tom mount on shell", false),
		ParamDef.choice("hoops", "Hoops", [["wood", "Wood"], ["metal", "Metal"]], "wood"),
		ParamDef.number("spur_angle", "Spur angle", "deg", 0, 60, 35),
	]
	params.append_array(DrumCommon.finish_params("coated", "black", "Batter head", "Front head"))


func _radius(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func _depth(p: Dictionary) -> float:
	return Units.to_m(p["depth"], "in")


## How far the hoops stand proud of the shell, which lifts the shell off the floor.
func _hoop_extra(p: Dictionary) -> float:
	return 0.008 if p.get("hoops", "wood") == "wood" else 0.0035


func _centre_y(p: Dictionary) -> float:
	return _radius(p) + _hoop_extra(p)


func sockets(p: Dictionary) -> Array[Socket]:
	var r := _radius(p)
	var h := _depth(p)
	var out: Array[Socket] = [Socket.at("pedal", Socket.PEDAL_HOOP, "Batter hoop", Vector3(0, 0, h * 0.5 + 0.01), Vector3.UP)]
	if p.get("tom_mount", false):
		out.append(Socket.at("mount", Socket.BASS_DRUM_MOUNT, "Shell mount", Vector3(0, 2.0 * r + 0.01, 0), Vector3.UP))
	var cy := _centre_y(p)
	var hoop_r := r + _hoop_extra(p) * 0.5
	var z := h * 0.5 - 0.0035
	for side in [1.0, -1.0]:
		var pts := PackedVector3Array()
		for i in 9:
			var a := deg_to_rad(90.0 * i / 8.0)
			pts.append(Vector3(side * sin(a) * hoop_r, cy + cos(a) * hoop_r, z))
		var sid := "hoop_right" if side > 0 else "hoop_left"
		var label := "Batter hoop (right)" if side > 0 else "Batter hoop (left)"
		out.append(Socket.tube(sid, label, pts, 0.01).with_mirror("hoop_left" if side > 0 else "hoop_right"))
	return out


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "KickDrum"
	var r := _radius(p)
	var h := _depth(p)
	var cy := _centre_y(p)
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var opts := DrumCommon.shell_opts(p)
	opts["hoops"] = p.get("hoops", "wood")
	opts["vent"] = false
	var shell := DrumShell.build(p["diameter"], p["depth"], opts)
	shell.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, cy, 0))
	root.add_child(shell)
	if p.get("port", true):
		var hole := MeshKit.cylinder(minf(0.05, r * 0.3), 0.002, Materials.plastic(Color(0.01, 0.01, 0.01), 1.0), 24)
		var ring := MeshKit.ring(minf(0.05, r * 0.3), 0.003, hw, 24)
		var pos := Vector3(r * 0.42, cy - r * 0.3, -h * 0.5 - 0.0025)
		for n: MeshInstance3D in [hole, ring]:
			n.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), pos)
			root.add_child(n)
	_spurs(root, p, r, h, cy, hw)
	if p.get("tom_mount", false):
		var plate := MeshKit.box(Vector3(0.07, 0.012, 0.05), hw)
		plate.position = Vector3(0, cy + r + 0.002, 0)
		root.add_child(plate)
		root.add_child(MeshKit.tube(Vector3(0, cy + r, 0), Vector3(0, 2.0 * r + 0.01, 0), 0.012, hw, 12))
	return root


func _spurs(root: Node3D, p: Dictionary, r: float, h: float, cy: float, hw: Material) -> void:
	var angle := deg_to_rad(clampf(float(p.get("spur_angle", 35.0)), -80.0, 80.0))
	var z := -h * 0.5 + minf(0.08, h * 0.3)
	for side in [1.0, -1.0]:
		var bracket := Vector3(side * (r + 0.02), cy, z)
		var block := MeshKit.box(Vector3(0.03, 0.06, 0.04), hw)
		block.position = Vector3(side * (r + 0.012), cy, z)
		root.add_child(block)
		var foot := Vector3(side * (r + 0.02 + tan(angle) * (cy - 0.012)), 0.012, z - 0.04)
		root.add_child(MeshKit.tube(bracket, foot, 0.0065, hw, 10))
		var tip := MeshKit.sphere(0.012, Materials.rubber(), 10)
		tip.position = foot
		root.add_child(tip)


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var r := _radius(p)
	return [{"type": "cylinder", "center": Vector3(0, _centre_y(p), 0), "axis": Vector3(0, 0, 1), "radius": r + _hoop_extra(p), "half_height": _depth(p) * 0.5 + 0.005}]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Bass drum", p, display)
