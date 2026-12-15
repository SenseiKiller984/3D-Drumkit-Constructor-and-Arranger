class_name Throne
extends PartType
## Drum throne: tripod base, threaded spindle, round or saddle seat. The
## drummer sits on it facing -Z; the kit's mirror line runs through it.


func _init() -> void:
	id = "throne"
	name = "Throne"
	category = "hardware"
	subcategory = "Thrones"
	description = "Drummer's seat, round or saddle, 46–74 cm high."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.choice("seat", "Seat", [["round", "Round"], ["saddle", "Saddle"]], "round"),
		ParamDef.number("seat_height", "Seat height", "cm", 46, 74, 56),
		ParamDef.number("seat_diameter", "Seat diameter", "cm", 30, 40, 35),
		ParamDef.boolean("backrest", "Backrest", false),
		HardwareCommon.finish_param(),
	]
	params.append_array(HardwareCommon.leg_params(45, 65, 55))


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Throne"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var seat_h := Units.to_m(p["seat_height"], "cm")
	var r := Units.to_m(p["seat_diameter"], "cm") * 0.5
	var base_cm := 24.0
	var tri := StandKit.tripod(float(p.get("leg_spread", 55.0)), base_cm, finish, p.get("braced", "double"))
	root.add_child(tri)
	var cushion_h := 0.09
	var top_of_tube := seat_h - cushion_h - 0.015
	root.add_child(MeshKit.tube(Vector3(0, 0.1, 0), Vector3(0, top_of_tube, 0), 0.016, hw, 16))
	var spindle := MeshKit.cylinder(0.011, 0.05, Materials.hardware("brushed"), 12)
	spindle.position = Vector3(0, top_of_tube + 0.01, 0)
	root.add_child(spindle)
	var plate := MeshKit.cylinder(r * 0.6, 0.012, Materials.hardware("black"), 24)
	plate.position = Vector3(0, seat_h - cushion_h - 0.006, 0)
	root.add_child(plate)
	var vinyl := Materials.plastic(Color(0.05, 0.05, 0.055), 0.55)
	if p.get("seat", "round") == "saddle":
		# A saddle: wide at the back (+Z), narrow horn at the front, dipped in the middle.
		var prof := PackedVector2Array([Vector2(0, cushion_h), Vector2(r * 0.8, cushion_h - 0.004), Vector2(r, cushion_h * 0.75), Vector2(r, 0.0), Vector2(0, 0.0)])
		var body := MeshKit.lathe_instance(prof, vinyl, 40)
		body.scale = Vector3(1.0, 1.0, 1.15)
		body.position = Vector3(0, seat_h - cushion_h, 0.03)
		root.add_child(body)
		var rim := MeshKit.box(Vector3(r * 2.0, 0.025, 0.05), vinyl)
		rim.position = Vector3(0, seat_h - 0.012, r * 0.9)
		root.add_child(rim)
	else:
		var prof := PackedVector2Array([Vector2(0, cushion_h), Vector2(r * 0.85, cushion_h), Vector2(r, cushion_h * 0.7), Vector2(r, cushion_h * 0.15), Vector2(r * 0.94, 0.0), Vector2(0, 0.0)])
		var cushion := MeshKit.lathe_instance(prof, vinyl, 40)
		cushion.position = Vector3(0, seat_h - cushion_h, 0)
		root.add_child(cushion)
	if p.get("backrest", false):
		root.add_child(MeshKit.tube(Vector3(0, seat_h - cushion_h, r * 0.7), Vector3(0, seat_h + 0.25, r + 0.06), 0.01, hw, 10))
		var pad := MeshKit.box(Vector3(0.24, 0.16, 0.05), vinyl)
		pad.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12)), Vector3(0, seat_h + 0.25, r + 0.07))
		root.add_child(pad)
	return root


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var seat_h := Units.to_m(p["seat_height"], "cm")
	return [{"type": "cylinder", "center": Vector3(0, seat_h - 0.045, 0), "axis": Vector3.UP, "radius": Units.to_m(p["seat_diameter"], "cm") * 0.5, "half_height": 0.045}]


func parts_label(p: Dictionary, _display: String) -> String:
	var s := "Throne, %s seat" % ("saddle" if p.get("seat", "round") == "saddle" else "round")
	return s + (" with backrest" if p.get("backrest", false) else "")
