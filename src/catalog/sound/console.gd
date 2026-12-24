class_name MixingConsole
extends PartType
## A mixing console at working height, one fader strip per channel. Up to 16
## channels it is an analog desk on an X-stand; from 24 it is a digital one
## with a screen, on a desk top over a road case. The engineer stands on its
## +Z side facing -Z, so the cables leave from its -Z edge.
##
## "Desk" is the console itself, its top at the working height.

const CHANNELS := [6, 8, 12, 16, 24, 32, 48, 64]
## Channels -> the console's (width, depth).
const SIZES := {
	6: Vector2(0.25, 0.30), 8: Vector2(0.30, 0.35), 12: Vector2(0.40, 0.45), 16: Vector2(0.55, 0.45),
	24: Vector2(0.70, 0.55), 32: Vector2(0.90, 0.60), 48: Vector2(1.20, 0.70), 64: Vector2(1.50, 0.80),
}
const DIGITAL_FROM := 24
const ANALOG_T := 0.07
const DIGITAL_T := 0.1
const TABLE_T := 0.035  # the desk top under a digital console
const MARGIN := 0.015  # round the channel strips
const SCREEN_H := 0.18


func _init() -> void:
	id = "mixing_console"
	name = "Mixing console"
	category = "sound"
	subcategory = "Consoles, stage boxes & DI"
	description = "Where the mics are mixed. Choose its channels (tracks): analog on an X-stand up to 16, digital with a screen from 24."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	var options := CHANNELS.map(func(c: int) -> Array: return [str(c), "%d channels" % c])
	params = [
		ParamDef.choice("channels", "Channels", options, "16"),
		ParamDef.number("height", "Height", "cm", 70, 100, 80).in_group("Size"),
	]


static func channels(p: Dictionary) -> int:
	return int(p["channels"])


func parts_label(p: Dictionary, _display: String) -> String:
	return "%s, %d channels" % [name, channels(p)]


func cable_anchor(p: Dictionary) -> Variant:
	return Vector3(0, Units.to_m(p["height"], "cm"), -(SIZES[channels(p)] as Vector2).y * 0.5)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "MixingConsole"
	var n := channels(p)
	var size: Vector2 = SIZES[n]
	var h := Units.to_m(p["height"], "cm")
	var digital := n >= DIGITAL_FROM
	var t := DIGITAL_T if digital else ANALOG_T
	var desk := Node3D.new()
	desk.name = "Desk"
	root.add_child(desk)
	var body := Vector3(size.x, t, size.y)
	var case := Materials.plastic(Color(0.09, 0.09, 0.1), 0.5)
	var at := Vector3(0, h - t * 0.5, 0)
	if Detail.high():
		desk.add_child(MeshKit.instance(MeshKit.rounded_box(body, 0.008), case, MeshKit.at(at)))
	else:
		var slab := MeshKit.box(body, case)
		slab.position = at
		desk.add_child(slab)
	_strips(root, n, size, h)
	if digital:
		_screen_bridge(root, size, h)
		_road_case(root, size, h - t)
	else:
		_x_stand(root, size, h - t)
	return root


## The channel strips on the desk's top, the faders toward the engineer (+Z).
## High detail adds each channel's fader cap and its column of knobs.
func _strips(root: Node3D, n: int, size: Vector2, h: float) -> void:
	var pitch := (size.x - MARGIN * 2.0) / n
	var slot_mat := Materials.plastic(Color(0.02, 0.02, 0.022), 0.6)
	var run := size.y * 0.34
	var slot_z := size.y * 0.24
	var high := Detail.high()
	var cap_mat := Materials.plastic(Color(0.75, 0.75, 0.77), 0.4)
	var knob_mat := Materials.plastic(Color(0.2, 0.35, 0.55), 0.4)
	var knob_r := minf(pitch * 0.32, 0.008)
	# Rows of knobs as fractions of the depth; a digital desk has fewer, clear of its screen.
	var knob_rows := [-0.02, -0.11, -0.2] if n >= DIGITAL_FROM else [-0.04, -0.13, -0.22, -0.31]
	for i in n:
		var x := (i - (n - 1) * 0.5) * pitch
		var slot := MeshKit.box(Vector3(pitch * 0.18, 0.002, run), slot_mat)
		slot.position = Vector3(x, h + 0.001, slot_z)
		root.add_child(slot)
		if not high:
			continue
		var cap := MeshKit.instance(MeshKit.rounded_box(Vector3(pitch * 0.55, 0.011, 0.022), 0.002, 1), cap_mat,
			MeshKit.at(Vector3(x, h + 0.0075, slot_z + run * 0.15)))
		root.add_child(Detail.tag(cap, "fader"))
		var column := Node3D.new()
		column.name = "Knobs"
		root.add_child(Detail.tiny(Detail.tag(column, "console_knob")))
		for row in knob_rows:
			var knob := MeshKit.cylinder(knob_r, 0.012, knob_mat, 12)
			knob.position = Vector3(x, h + 0.006, size.y * float(row))
			column.add_child(knob)


## A digital console's screen, standing along its back edge.
func _screen_bridge(root: Node3D, size: Vector2, h: float) -> void:
	var w := size.x * 0.6
	var z := -size.y * 0.5 + 0.035
	var housing := MeshKit.box(Vector3(w, SCREEN_H, 0.03), Materials.plastic(Color(0.06, 0.06, 0.07), 0.5))
	housing.name = "Screen"
	housing.position = Vector3(0, h + SCREEN_H * 0.5, z)
	root.add_child(housing)
	if Detail.high():
		var glass := MeshKit.instance(MeshKit.rounded_box(Vector3(w - 0.025, SCREEN_H - 0.025, 0.002), 0.001, 1),
			Pbr.surface("screen"), MeshKit.at(Vector3(0, h + SCREEN_H * 0.5, z + 0.016)))
		root.add_child(Detail.tag(glass, "console_screen"))


## Two crossed frames under an analog console, `top` being its underside.
func _x_stand(root: Node3D, size: Vector2, top: float) -> void:
	var stand := Node3D.new()
	stand.name = "XStand"
	root.add_child(stand)
	var mat := Materials.hardware("black")
	var x := size.x * 0.32
	var z := size.y * 0.4
	const R := 0.0125
	for side in [-x, x]:
		for dir in [-1.0, 1.0]:
			stand.add_child(MeshKit.tube(Vector3(side, R, z * dir), Vector3(side, top - R, -z * dir), R, mat, 10))
			stand.add_child(MeshKit.tube(Vector3(side - 0.02, R, z * dir), Vector3(side + 0.02, R, z * dir), R, mat, 10))
		stand.add_child(MeshKit.tube(Vector3(side, top - R, -z), Vector3(side, top - R, z), R, mat, 10))
	stand.add_child(MeshKit.tube(Vector3(-x, top * 0.5, 0), Vector3(x, top * 0.5, 0), R, mat, 10))


## The desk top under a digital console and the road case that holds it up,
## `top` being the console's underside.
func _road_case(root: Node3D, size: Vector2, top: float) -> void:
	var table := MeshKit.box(Vector3(size.x, TABLE_T, size.y), Materials.plastic(Color(0.12, 0.1, 0.08), 0.6))
	table.name = "Table"
	table.position = Vector3(0, top - TABLE_T * 0.5, 0)
	root.add_child(table)
	var case := Node3D.new()
	case.name = "RoadCase"
	root.add_child(case)
	var body := Vector3(size.x * 0.85, top - TABLE_T, size.y * 0.8)
	var box := MeshKit.box(body, Materials.plastic(Color(0.04, 0.04, 0.045), 0.7))
	box.position = Vector3(0, body.y * 0.5, 0)
	case.add_child(box)
	# The aluminium edging up its corners and round its foot.
	var edge := Materials.hardware("brushed")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := MeshKit.box(Vector3(0.022, body.y, 0.022), edge)
			post.position = Vector3(sx * (body.x * 0.5 - 0.008), body.y * 0.5, sz * (body.z * 0.5 - 0.008))
			case.add_child(post)
	for s in [-1.0, 1.0]:
		var long := MeshKit.box(Vector3(body.x, 0.022, 0.022), edge)
		long.position = Vector3(0, 0.011, s * (body.z * 0.5 - 0.008))
		case.add_child(long)
		var short := MeshKit.box(Vector3(0.022, 0.022, body.z), edge)
		short.position = Vector3(s * (body.x * 0.5 - 0.008), 0.011, 0)
		case.add_child(short)
