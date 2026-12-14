class_name GongDrum
extends PartType
## Gong bass drum: a big single-headed drum in a cradle on three legs, head
## up and tipped toward the drummer by `tilt`. Origin on the floor under the
## centre of the head.


func _init() -> void:
	id = "gong_drum"
	name = "Gong bass drum"
	category = "drums"
	subcategory = "Bass drums"
	description = "Large single-headed drum on its own cradle stand, played with sticks or mallets. 18–26 in."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Diameter", "in", 18, 26, 20).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 8, 16, 14).in_group("Size"),
		ParamDef.number("batter_height", "Head height", "cm", 45, 80, 60),
		ParamDef.number("tilt", "Tilt toward the drummer", "deg", 0, 30, 10),
	]
	params.append_array(DrumCommon.single_head_params())


func _radius(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func _axis(p: Dictionary) -> Vector3:
	var t := deg_to_rad(float(p["tilt"]))
	return Vector3(0, cos(t), sin(t))


## Head height in metres, raised if needed so the open end stays off the floor.
func head_height(p: Dictionary) -> float:
	var t := deg_to_rad(float(p["tilt"]))
	var need := Units.to_m(p["depth"], "in") * cos(t) + _radius(p) * sin(t) + 0.05
	return maxf(Units.to_m(p["batter_height"], "cm"), need)


func _centre(p: Dictionary) -> Vector3:
	return Vector3(0, head_height(p), 0) - _axis(p) * Units.to_m(p["depth"], "in") * 0.5


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "GongDrum"
	var r := _radius(p)
	var h := Units.to_m(p["depth"], "in")
	var b := Basis(Vector3.RIGHT, deg_to_rad(float(p["tilt"])))
	var c := _centre(p)
	var shell := DrumShell.build(p["diameter"], p["depth"], DrumCommon.single_opts(p))
	shell.transform = Transform3D(b, c)
	root.add_child(shell)
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var ring_c := c - _axis(p) * h * 0.2
	var ring := MeshKit.ring(r + 0.03, 0.009, hw, 48)
	ring.transform = Transform3D(b, ring_c)
	root.add_child(ring)
	for i in 3:
		var a := PI + TAU * i / 3.0
		var on_ring := ring_c + b * Vector3(sin(a) * (r + 0.03), 0, cos(a) * (r + 0.03))
		var foot := Vector3(sin(a) * (r + 0.14), 0.012, cos(a) * (r + 0.14))
		root.add_child(MeshKit.tube(on_ring, foot, 0.009, hw, 10))
		var pad := MeshKit.sphere(0.015, Materials.rubber(), 10)
		pad.position = foot
		root.add_child(pad)
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [DrumCommon.strike("batter", "Batter head", Vector3(0, head_height(p), 0), _axis(p), _radius(p) * 0.3)]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	return [{"type": "cylinder", "center": _centre(p), "axis": _axis(p), "radius": _radius(p) + 0.02, "half_height": Units.to_m(p["depth"], "in") * 0.5}]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Gong bass drum", p, display)
