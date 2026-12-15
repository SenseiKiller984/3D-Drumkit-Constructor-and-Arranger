class_name DrumRug
extends PartType
## A drum rug under the kit: a flat mat with a darker border. It is left out
## of the footprint, has no collision and is a background piece, so a drag on
## it orbits the view until it is selected.


func _init() -> void:
	id = "drum_rug"
	name = "Drum rug"
	category = "hardware"
	subcategory = "Rugs"
	description = "Mat under the kit that stops it creeping. Any size and colour."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	background = true
	params = [
		ParamDef.number("width", "Width", "cm", 100, 300, 200).in_group("Size"),
		ParamDef.number("depth", "Depth", "cm", 100, 300, 160).in_group("Size"),
		ParamDef.color("color", "Colour", "#5a2b2b").in_group("Finish"),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "DrumRug"
	var w := Units.to_m(p["width"], "cm")
	var d := Units.to_m(p["depth"], "cm")
	var c := DrumCommon.color_of(p)
	var mat: StandardMaterial3D
	var mat_dark: StandardMaterial3D
	if Detail.high():
		mat = Pbr.surface("carpet", c)
		mat_dark = Pbr.surface("carpet", c.darkened(0.35))
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_color = c
		mat.roughness = 1.0
		mat_dark = StandardMaterial3D.new()
		mat_dark.albedo_color = c.darkened(0.35)
		mat_dark.roughness = 1.0
	var body := MeshKit.box(Vector3(w - 0.08, 0.006, d - 0.08), mat)
	body.position = Vector3(0, 0.003, 0)
	root.add_child(body)
	for side in [1.0, -1.0]:
		var long := MeshKit.box(Vector3(w, 0.007, 0.04), mat_dark)
		long.position = Vector3(0, 0.0035, side * (d * 0.5 - 0.02))
		root.add_child(long)
		var short := MeshKit.box(Vector3(0.04, 0.007, d - 0.08), mat_dark)
		short.position = Vector3(side * (w * 0.5 - 0.02), 0.0035, 0)
		root.add_child(short)
	return root


func parts_label(p: Dictionary, display: String) -> String:
	return "Drum rug %s × %s" % [Units.format_param(p["width"], "cm", display), Units.format_param(p["depth"], "cm", display)]
