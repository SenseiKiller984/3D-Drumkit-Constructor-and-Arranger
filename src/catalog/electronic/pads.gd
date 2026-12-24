class_name ElectronicPad
extends PartType
## Electronic kit parts, one class with a per-type config: mesh pad, cymbal
## pad, ride pad, hi-hat pad, kick trigger pad, multi-pad and drum module. Pads and the module sit on
## a centre receiver: their underside is RECEIVER_LIFT above the mount point,
## so an arm's rod (or a basket's hub) comes up into it from below.

const CONFIGS := {
	"mesh_pad": {"name": "Mesh pad", "sub": "Pads", "description": "Mesh-headed drum pad, 6–14 in, on a tom post or in a snare basket.", "mounts": [Socket.TOM_POST, Socket.SNARE_BASKET], "holder": "tom_stand"},
	"cymbal_pad": {"name": "Cymbal pad", "sub": "Pads", "description": "Rubber cymbal pad, 12–18 in, with an optional choke strip.", "mounts": [Socket.CYMBAL_POST], "holder": "boom_cymbal_stand"},
	"ride_pad": {"name": "Ride pad", "sub": "Pads", "description": "Rubber ride cymbal pad, 13–20 in, with a raised bell zone and an edge zone.", "mounts": [Socket.CYMBAL_POST], "holder": "boom_cymbal_stand"},
	"hihat_pad": {"name": "Hi-hat pad", "sub": "Pads", "description": "Electronic hi-hat, 12–14 in: a rubber top pad on the clutch over a motion sensor on the stand's seat.", "mounts": [Socket.HIHAT], "holder": "hihat_stand"},
	"kick_trigger_pad": {"name": "Kick trigger pad", "sub": "Pads", "description": "Upright pad a bass drum pedal clamps to.", "mounts": ["floor"], "holder": ""},
	"multi_pad": {"name": "Multi-pad", "sub": "Pads", "description": "Sample pad with a grid of pads, in a snare basket or on a tom post.", "mounts": [Socket.SNARE_BASKET, Socket.TOM_POST], "holder": "snare_stand"},
	"drum_module": {"name": "Drum module", "sub": "Modules", "description": "Electronic drum sound module on a holder plate.", "mounts": [Socket.TOM_POST], "holder": "tom_stand"},
}
const RECEIVER_LIFT := 0.05
const MESH_PAD_DEPTH := 0.07
const SLAB := 0.055
const MODULE_TILT := 0.35
## Hi-hat pad: the motion sensor on the seat, and the target under the top pad.
const SENSOR_D := 4.0 * 0.0254
const SENSOR_H := 0.03
const FELT_T := 0.005
const TARGET_R := 0.018
const TARGET_T := 0.004
## Ride pad: the bell zone's and the edge zone's start, as fractions of R.
const RIDE_BELL := 0.3
const RIDE_EDGE := 0.86


func _init(type_id: String = "mesh_pad") -> void:
	var c: Dictionary = CONFIGS[type_id]
	id = type_id
	name = c["name"]
	category = "electronic"
	subcategory = c["sub"]
	description = c["description"]
	mounts_on = PackedStringArray(c["mounts"])
	default_holder = c["holder"]
	match id:
		"mesh_pad":
			params = [
				ParamDef.number("diameter", "Diameter", "in", 6, 14, 10).in_group("Size"),
				ParamDef.boolean("rim", "Rim trigger", true),
			]
		"cymbal_pad":
			params = [
				ParamDef.number("size", "Size", "in", 12, 18, 14).in_group("Size"),
				ParamDef.boolean("choke", "Choke strip", true),
			]
		"ride_pad":
			params = [ParamDef.number("size", "Size", "in", 13, 20, 18).in_group("Size")]
		"hihat_pad":
			params = [
				ParamDef.number("size", "Size", "in", 12, 14, 12).in_group("Size"),
				ParamDef.number("gap", "Open gap", "cm", 0, 3, 1.0, 0.1),
			]
		"kick_trigger_pad":
			params = [
				ParamDef.number("width", "Width", "cm", 15, 30, 20).in_group("Size"),
				ParamDef.number("height", "Height", "cm", 30, 45, 36).in_group("Size"),
			]
		"multi_pad":
			params = [
				ParamDef.number("pads", "Pads", "count", 4, 12, 9).in_group("Size"),
				ParamDef.number("width", "Width", "cm", 30, 40, 33).in_group("Size"),
				ParamDef.number("depth", "Depth", "cm", 25, 33, 28).in_group("Size"),
			]
		"drum_module":
			params = [
				ParamDef.number("width", "Width", "cm", 15, 35, 25).in_group("Size"),
				ParamDef.number("height", "Height", "cm", 10, 20, 15).in_group("Size"),
			]
	params.append(HardwareCommon.finish_param())


func _black() -> Material:
	return Materials.plastic(Color(0.06, 0.06, 0.07), 0.6)


func mount_offset(_p: Dictionary) -> Transform3D:
	match id:
		"mesh_pad", "multi_pad", "drum_module":
			return Transform3D(Basis(), Vector3(0, RECEIVER_LIFT, 0))
	return Transform3D.IDENTITY


## The middle of the back panel, for the pieces that send their sound on.
func cable_anchor(p: Dictionary) -> Variant:
	match id:
		"multi_pad":
			return Vector3(0, SLAB * 0.5, -Units.to_m(p["depth"], "cm") * 0.5)
		"drum_module":
			var tilt := Transform3D(Basis(Vector3.RIGHT, -MODULE_TILT), Vector3(0, 0.02, 0))
			return tilt * Vector3(0, Units.to_m(p["height"], "cm") * 0.5, -0.035)
	return null


func sockets(_p: Dictionary) -> Array[Socket]:
	if id == "kick_trigger_pad":
		return [Socket.at("pedal", Socket.PEDAL_HOOP, "Pedal clamp", Vector3(0, 0, 0.015), Vector3.UP)]
	return []


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = id.capitalize().replace(" ", "")
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	match id:
		"ride_pad":
			_ride_pad(root, p)
			return root
		"hihat_pad":
			_hihat_pad(root, p, hw)
			return root
	if Detail.high():
		match id:
			"mesh_pad":
				_high_mesh_pad(root, p, hw)
			"cymbal_pad":
				_high_cymbal_pad(root, p, hw)
			"kick_trigger_pad":
				_high_kick_pad(root, p, hw)
			"multi_pad":
				_high_multi_pad(root, p, hw)
			"drum_module":
				_high_module(root, p, hw)
		return root
	match id:
		"mesh_pad":
			var opts := {"single": true, "vent": false, "top_head": "mesh", "finish": "lacquer", "color": Color(0.07, 0.07, 0.08), "hardware": p.get("hardware", "chrome")}
			var shell := DrumShell.build(p["diameter"], Units.from_m(MESH_PAD_DEPTH, "in"), opts)
			shell.position = Vector3(0, MESH_PAD_DEPTH * 0.5, 0)
			root.add_child(shell)
			if p.get("rim", true):
				var rim := MeshKit.ring(Units.to_m(p["diameter"], "in") * 0.5 + 0.004, 0.007, Materials.rubber(), 40)
				rim.position = Vector3(0, MESH_PAD_DEPTH + 0.004, 0)
				root.add_child(rim)
			var base := MeshKit.cylinder(0.05, 0.012, _black(), 20)
			base.position = Vector3(0, 0.006, 0)
			root.add_child(base)
			DrumCommon.add_centre_receiver(root, hw)
		"cymbal_pad":
			var r := Units.to_m(p["size"], "in") * 0.5
			root.add_child(MeshKit.lathe_instance(_cymbal_pad_profile(r), Materials.rubber(), 48))
			if p.get("choke", true):
				var strip := MeshKit.box(Vector3(0.12, 0.006, 0.02), _black())
				strip.position = Vector3(0, -0.006, r - 0.03)
				root.add_child(strip)
			var cable := MeshKit.cylinder(0.006, 0.02, _black(), 10)
			cable.position = Vector3(0, -0.012, r * 0.5)
			root.add_child(cable)
		"kick_trigger_pad":
			var w := Units.to_m(p["width"], "cm")
			var h := Units.to_m(p["height"], "cm")
			var plate := MeshKit.box(Vector3(w + 0.06, 0.02, 0.3), hw)
			plate.position = Vector3(0, 0.01, -0.12)
			root.add_child(plate)
			var face := MeshKit.box(Vector3(w, h, 0.05), _black())
			face.position = Vector3(0, 0.02 + h * 0.5, -0.025)
			root.add_child(face)
			var target := MeshKit.cylinder(w * 0.38, 0.004, Materials.head("mesh"), 32)
			target.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.02 + h * 0.45, 0.002))
			root.add_child(target)
			for side in [1.0, -1.0]:
				root.add_child(MeshKit.tube(Vector3(side * (w * 0.5 - 0.02), 0.02 + h * 0.8, -0.05), Vector3(side * (w * 0.5 - 0.02), 0.02, -0.25), 0.008, hw, 8))
		"multi_pad":
			var w := Units.to_m(p["width"], "cm")
			var d := Units.to_m(p["depth"], "cm")
			var body := MeshKit.box(Vector3(w, SLAB, d), _black())
			body.position = Vector3(0, SLAB * 0.5, 0)
			root.add_child(body)
			var grid := _grid(p)
			var pad_mat := Materials.plastic(Color(0.22, 0.22, 0.25), 0.8)
			for cell in grid["cells"]:
				var pad := MeshKit.box(Vector3(grid["cw"] - 0.01, 0.006, grid["ch"] - 0.01), pad_mat)
				pad.position = Vector3(cell.x, SLAB + 0.003, cell.y)
				root.add_child(pad)
			var screen := MeshKit.box(Vector3(w * 0.4, 0.004, d * 0.12), Materials.plastic(Color(0.1, 0.3, 0.45), 0.2))
			screen.position = Vector3(0, SLAB + 0.002, -d * 0.43)
			root.add_child(screen)
			DrumCommon.add_centre_receiver(root, hw, Vector2(0.12, 0.1))
		"drum_module":
			var w := Units.to_m(p["width"], "cm")
			var h := Units.to_m(p["height"], "cm")
			var tilt := Transform3D(Basis(Vector3.RIGHT, -MODULE_TILT), Vector3(0, 0.02, 0))
			var box := MeshKit.box(Vector3(w, h, 0.07), _black())
			box.transform = tilt * Transform3D(Basis(), Vector3(0, h * 0.5, 0))
			root.add_child(box)
			var screen := MeshKit.box(Vector3(w * 0.45, h * 0.3, 0.004), Materials.plastic(Color(0.1, 0.3, 0.45), 0.2))
			screen.transform = tilt * Transform3D(Basis(), Vector3(0, h * 0.68, 0.036))
			root.add_child(screen)
			for i in 4:
				var knob := MeshKit.cylinder(0.008, 0.012, hw, 12)
				knob.transform = tilt * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-w * 0.3 + i * w * 0.2, h * 0.25, 0.04))
				root.add_child(knob)
			var holder := MeshKit.box(Vector3(w * 0.6, 0.02, 0.09), hw)
			holder.position = Vector3(0, 0.01, 0)
			root.add_child(holder)
			DrumCommon.add_centre_receiver(root, hw)
	return root


## The cymbal pad's (radius, y) outline: bell, bow and edge over its underside.
static func _cymbal_pad_profile(r: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.008, 0.028), Vector2(r * 0.16, 0.026), Vector2(r * 0.2, 0.014), Vector2(r, 0.0), Vector2(r, -0.008),
		Vector2(r * 0.2, 0.004), Vector2(r * 0.16, 0.016), Vector2(0.008, 0.018)])


## The ride pad's body outline, to where the edge zone starts: a raised bell
## zone RIDE_BELL of R across, then the bow. Placement reads this.
static func _ride_profile(r: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.008, 0.036), Vector2(r * 0.25, 0.034), Vector2(r * RIDE_BELL, 0.016), Vector2(r * RIDE_EDGE, 0.0045),
		Vector2(r * RIDE_EDGE, -0.006), Vector2(r * RIDE_BELL, 0.005), Vector2(r * 0.25, 0.024), Vector2(0.008, 0.026), Vector2(0.008, 0.036)])


## The edge zone: a rubber band with a raised lip round the rim.
static func _ride_edge_profile(r: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(r * RIDE_EDGE, 0.0045), Vector2(r * 0.9, 0.0065), Vector2(r * 0.95, 0.005), Vector2(r, 0.002),
		Vector2(r, -0.008), Vector2(r * RIDE_EDGE, -0.006), Vector2(r * RIDE_EDGE, 0.0045)])


## A ride pad: the body with its raised bell zone, the edge zone round it, and
## the output jack underneath. High: smooth curves in pad rubber over a
## moulded underside.
func _ride_pad(root: Node3D, p: Dictionary) -> void:
	var r := Units.to_m(p["size"], "in") * 0.5
	if not Detail.high():
		root.add_child(MeshKit.lathe_instance(_ride_profile(r), Materials.rubber(), 48))
		var edge := MeshKit.lathe_instance(_ride_edge_profile(r), Materials.rubber(), 48)
		edge.name = "EdgeZone"
		root.add_child(edge)
		var cable := MeshKit.cylinder(0.006, 0.02, _black(), 10)
		cable.position = Vector3(0, -0.012, r * 0.5)
		root.add_child(cable)
		return
	var rubber := Pbr.surface("pad_rubber")
	var top := MeshKit.spline_2d(PackedVector2Array([Vector2(0.008, 0.036), Vector2(r * 0.18, 0.0355), Vector2(r * 0.25, 0.032),
		Vector2(r * RIDE_BELL, 0.0175), Vector2(r * 0.36, 0.0145), Vector2(r * RIDE_EDGE, 0.0045)]), 5)
	# On under the edge zone's lip: the two lathes' rings differ, so a shared
	# seam would show pinholes.
	top.append(Vector2(r * RIDE_EDGE + 0.004, 0.003))
	var surface := MeshKit.lathe_instance(top, rubber, 48)
	surface.name = "Rubber"
	root.add_child(Detail.tag(surface, "pad_surface"))
	var lip := MeshKit.spline_2d(PackedVector2Array([Vector2(r * RIDE_EDGE, 0.0045), Vector2(r * 0.9, 0.0066), Vector2(r * 0.95, 0.005),
		Vector2(r, 0.002)]), 4)
	lip.append_array(PackedVector2Array([Vector2(r + 0.0012, -0.0025), Vector2(r, -0.006), Vector2(r - 0.004, -0.0072)]))
	var edge := MeshKit.lathe_instance(lip, rubber, 48)
	edge.name = "EdgeZone"
	root.add_child(Detail.tag(edge, "edge_zone"))
	var under := MeshKit.spline_2d(PackedVector2Array([Vector2(r - 0.004, -0.0072), Vector2(r * 0.6, -0.001),
		Vector2(r * RIDE_BELL, 0.005), Vector2(r * 0.25, 0.024), Vector2(0.008, 0.026)]), 4)
	root.add_child(MeshKit.lathe_instance(under, _body(), 48))
	root.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0.008, 0.026), Vector2(0.008, 0.036)]), _body(), 16))
	var housing := MeshKit.instance(MeshKit.rounded_box(Vector3(0.018, 0.009, 0.024), 0.002), _body(), MeshKit.at(Vector3(0, -0.0015, r * 0.5)))
	root.add_child(housing)
	root.add_child(_jack(Vector3(0, -0.006, r * 0.5), Vector3.DOWN))


## Height of the hi-hat pad's top pad origin: the underside of the target
## under its bell, which rests on the sensor's felt when closed.
static func hihat_pad_y(p: Dictionary) -> float:
	return SENSOR_H + Units.to_m(p["gap"], "cm")


## The hi-hat top pad's (radius, y) outline from its origin: flatter than a
## cymbal pad, a low bell over a flat underside the target sits under.
static func _hihat_profile(r: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.008, 0.022), Vector2(r * 0.13, 0.021), Vector2(r * 0.17, 0.015), Vector2(r, 0.005),
		Vector2(r, -0.002), Vector2(r * 0.17, TARGET_T), Vector2(0.008, TARGET_T), Vector2(0.008, 0.022)])


## A hi-hat pad: the motion sensor on the stand's seat with a felt on top, and
## a rubber top pad on the clutch `gap` above it, a target under its bell.
func _hihat_pad(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := Units.to_m(p["size"], "in") * 0.5
	var high := Detail.high()
	var sensor := Node3D.new()
	sensor.name = "Sensor"
	root.add_child(sensor)
	var sr := SENSOR_D * 0.5
	var felt_y := SENSOR_H - FELT_T
	if high:
		sensor.add_child(MeshKit.lathe_instance(MeshKit.rounded_outline(0.006, sr, 0.0, felt_y, 0.004), _body(), 40))
		sensor.add_child(_jack(Vector3(0, felt_y * 0.5, -sr), Vector3.FORWARD))
	else:
		var puck := MeshKit.cylinder(sr, felt_y, _black(), 24)
		puck.position = Vector3(0, felt_y * 0.5, 0)
		sensor.add_child(puck)
	var felt := MeshKit.cylinder(TARGET_R + 0.002, FELT_T, Materials.felt(), 20)
	felt.position = Vector3(0, felt_y + FELT_T * 0.5, 0)
	sensor.add_child(Detail.tag(felt, "sensor_felt"))
	var y := hihat_pad_y(p)
	var pad := Node3D.new()
	pad.name = "TopPad"
	pad.position = Vector3(0, y, 0)
	root.add_child(pad)
	if high:
		var top := MeshKit.spline_2d(PackedVector2Array([Vector2(0.008, 0.022), Vector2(r * 0.1, 0.0215), Vector2(r * 0.13, 0.0195),
			Vector2(r * 0.17, 0.015), Vector2(r * 0.3, 0.0128), Vector2(r * 0.9, 0.0062), Vector2(r, 0.005)]), 5)
		top.append_array(PackedVector2Array([Vector2(r + 0.0012, 0.0018), Vector2(r, -0.0012), Vector2(r - 0.004, -0.0018)]))
		var surface := MeshKit.lathe_instance(top, Pbr.surface("pad_rubber"), 48)
		surface.name = "Rubber"
		pad.add_child(Detail.tag(surface, "pad_surface"))
		var under := MeshKit.spline_2d(PackedVector2Array([Vector2(r - 0.004, -0.0018), Vector2(r * 0.6, 0.0015),
			Vector2(r * 0.17, TARGET_T), Vector2(0.008, TARGET_T)]), 4)
		pad.add_child(MeshKit.lathe_instance(under, _body(), 48))
		pad.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0.008, TARGET_T), Vector2(0.008, 0.022)]), _body(), 16))
		pad.add_child(_jack(Vector3(0, 0.0, r * 0.5), Vector3.DOWN))
	else:
		pad.add_child(MeshKit.lathe_instance(_hihat_profile(r), Materials.rubber(), 48))
	var target := MeshKit.lathe_instance(PackedVector2Array([Vector2(0.008, 0.0), Vector2(TARGET_R, 0.0), Vector2(TARGET_R, TARGET_T)]), hw, 24)
	target.name = "Target"
	pad.add_child(target)
	# The pull rod up through both, and the clutch over the top pad.
	var cap := y + 0.022
	root.add_child(MeshKit.tube(Vector3(0, 0, 0), Vector3(0, cap + 0.034, 0), 0.0035, hw, 10))
	var clutch := MeshKit.cylinder(0.011, 0.026, hw, 20 if high else 16)
	clutch.position = Vector3(0, cap + 0.017, 0)
	root.add_child(Detail.tag(clutch, "clutch"))


# --- High detail (spec §8.3 "Electronic pads") ------------------------------------

## Matte black moulded plastic, the body of every pad and the module.
func _body() -> Material:
	return Pbr.plastic(Color(0.06, 0.06, 0.07), 0.6)


## A 1/4" output jack set in a face at `at`, its mouth facing `out`: a hex nut
## round a threaded bush, and the dark socket.
func _jack(at: Vector3, out: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Jack"
	n.transform = Socket.frame(at, out)
	var nut := MeshKit.shared("jack_nut", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0.0042, 0.0025), Vector2(0.0072, 0.0025), Vector2(0.0072, 0.0), Vector2(0.0042, 0.0)]), 6))
	n.add_child(MeshKit.instance(nut, Materials.hardware("chrome")))
	var bush := MeshKit.shared("jack_bush", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0.0034, 0.004), Vector2(0.0048, 0.004), Vector2(0.0048, 0.0), Vector2(0.0034, 0.0),
			Vector2(0.0034, 0.004)]), 16))
	n.add_child(MeshKit.instance(bush, Materials.hardware("chrome")))
	var mouth := MeshKit.shared("jack_mouth", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.002), Vector2(0.0034, 0.002), Vector2(0.0034, 0.0)]), 16))
	n.add_child(MeshKit.instance(mouth, Pbr.plastic(Color(0.01, 0.01, 0.01), 0.9)))
	return Detail.tiny(Detail.tag(n, "jack"))


## A drum shell of matte plastic under a woven mesh head, its rubber rim cover
## rounded over the hoop, and an output jack on its side.
func _high_mesh_pad(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var opts := {"single": true, "vent": false, "top_head": "mesh", "finish": "lacquer", "color": Color(0.07, 0.07, 0.08),
		"hardware": p.get("hardware", "chrome"), "shell_material": Pbr.plastic(Color(0.07, 0.07, 0.08), 0.55)}
	var shell := DrumShell.build(p["diameter"], Units.from_m(MESH_PAD_DEPTH, "in"), opts)
	shell.position = Vector3(0, MESH_PAD_DEPTH * 0.5, 0)
	root.add_child(shell)
	var head := shell.find_child("TopHead", true, false) as Node3D
	if head != null:
		Detail.tag(head, "pad_surface")
	if p.get("rim", true):
		var rim := MeshKit.lathe_instance(MeshKit.rounded_outline(r - 0.003, r + 0.011, MESH_PAD_DEPTH - 0.003, MESH_PAD_DEPTH + 0.0105, 0.004), Materials.rubber(), 40)
		rim.name = "RimCover"
		root.add_child(Detail.tag(rim, "rim_cover"))
	var base := MeshKit.lathe_instance(MeshKit.rounded_outline(0.0, 0.05, 0.0, 0.012, 0.003), _body(), 24)
	root.add_child(base)
	# At the back, between two lugs (lug counts are even, lugs sit half a step off).
	root.add_child(_jack(Vector3(0, MESH_PAD_DEPTH * 0.35, -(r - 0.0016)), Vector3.FORWARD))
	DrumCommon.add_centre_receiver(root, hw)


## A rubber playing surface over the bell, bow and edge, a plastic underside,
## a choke strip under the edge facing the player and the output jack below.
func _high_cymbal_pad(root: Node3D, p: Dictionary, _hw: Material) -> void:
	var r := Units.to_m(p["size"], "in") * 0.5
	var top := MeshKit.spline_2d(PackedVector2Array([Vector2(0.008, 0.028), Vector2(r * 0.12, 0.0275), Vector2(r * 0.165, 0.024),
		Vector2(r * 0.2, 0.0145), Vector2(r * 0.3, 0.0115), Vector2(r * 0.9, 0.0018), Vector2(r, 0.0)]), 5)
	top.append_array(PackedVector2Array([Vector2(r + 0.0012, -0.0025), Vector2(r, -0.006), Vector2(r - 0.004, -0.0072)]))
	var surface := MeshKit.lathe_instance(top, Pbr.surface("pad_rubber"), 48)
	surface.name = "Rubber"
	root.add_child(Detail.tag(surface, "pad_surface"))
	var under := MeshKit.spline_2d(PackedVector2Array([Vector2(r - 0.004, -0.0072), Vector2(r * 0.6, -0.001),
		Vector2(r * 0.2, 0.004), Vector2(r * 0.16, 0.016), Vector2(0.008, 0.018)]), 4)
	root.add_child(MeshKit.lathe_instance(under, _body(), 48))
	# The bell's hole, lined.
	root.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0.008, 0.018), Vector2(0.008, 0.028)]), _body(), 16))
	if p.get("choke", true):
		var span := 0.12 / (r - 0.03)
		var strip := MeshKit.instance(MeshKit.arc_block(r - 0.04, r - 0.02, -0.009, -0.003, -span * 0.5, span * 0.5, 10), Materials.rubber())
		root.add_child(Detail.tag(strip, "choke_strip"))
	# The output jack's housing hangs under the bow, a plug in it.
	var housing := MeshKit.instance(MeshKit.rounded_box(Vector3(0.018, 0.009, 0.024), 0.002), _body(), MeshKit.at(Vector3(0, -0.0015, r * 0.5)))
	root.add_child(housing)
	root.add_child(_jack(Vector3(0, -0.006, r * 0.5), Vector3.DOWN))
	var plug := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.0), Vector2(0.0055, 0.0), Vector2(0.0058, -0.004),
		Vector2(0.0058, -0.011), Vector2(0.004, -0.016), Vector2(0.0035, -0.016)]), Materials.rubber(), 16)
	plug.position = Vector3(0, -0.006, r * 0.5)
	root.add_child(Detail.tag(plug, "cable_plug"))


## A rounded tower with a round mesh target in a hoop, on a base plate the
## pedal clamps to, braced from behind.
func _high_kick_pad(root: Node3D, p: Dictionary, hw: Material) -> void:
	var w := Units.to_m(p["width"], "cm")
	var h := Units.to_m(p["height"], "cm")
	var finish: String = p.get("hardware", "chrome")
	root.add_child(MeshKit.instance(MeshKit.rounded_box(Vector3(w + 0.06, 0.02, 0.3), 0.004), hw, MeshKit.at(Vector3(0, 0.01, -0.12))))
	var tower := MeshKit.instance(MeshKit.rounded_box(Vector3(w, h, 0.05), 0.01), _body(), MeshKit.at(Vector3(0, 0.02 + h * 0.5, -0.025)))
	tower.name = "Tower"
	root.add_child(tower)
	var tr := w * 0.38
	var face := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.02 + h * 0.45, 0.0))
	var target := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.0035), Vector2(tr - 0.003, 0.0035)]), Materials.head("mesh"), 48)
	target.transform = face
	target.name = "Target"
	root.add_child(Detail.tag(target, "pad_surface"))
	var hoop := MeshKit.lathe_instance(MeshKit.rounded_outline(tr - 0.004, tr + 0.003, 0.0, 0.006, 0.0018), hw, 48)
	hoop.transform = face
	root.add_child(hoop)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		# An ear on the hoop; its bolt's head out front, the bolt going back
		# into the tower.
		var dir := Vector3(sin(a), 0, cos(a))
		var ear := MeshKit.instance(MeshKit.shared("target_ear", func() -> Mesh:
			return MeshKit.rounded_box(Vector3(0.01, 0.004, 0.012), 0.0015, 2)), hw,
			face * Transform3D(Basis(Vector3.UP, a), dir * (tr + 0.007) + Vector3(0, 0.002, 0)))
		root.add_child(ear)
		root.add_child(StandKit.key_bolt(face * (dir * (tr + 0.009) + Vector3(0, 0.004, 0)), Vector3.FORWARD, finish))
	for side in [1.0, -1.0]:
		var hi := Vector3(side * (w * 0.5 - 0.02), 0.02 + h * 0.8, -0.05)
		var lo := Vector3(side * (w * 0.5 - 0.02), 0.02, -0.25)
		root.add_child(MeshKit.tube(hi, lo, 0.008, hw, 10))
		var cap := MeshKit.instance(MeshKit.rounded_box(Vector3(0.026, 0.012, 0.03), 0.002), hw, MeshKit.at(lo + Vector3(0, 0.006, 0)))
		root.add_child(cap)
	root.add_child(_jack(Vector3(w * 0.5, 0.02 + h * 0.2, -0.025), Vector3.RIGHT))


## A rounded case with rubber pads in a grid, a lit screen behind glass in a
## bezel, buttons and knobs between screen and pads, and its jacks at the back.
func _high_multi_pad(root: Node3D, p: Dictionary, hw: Material) -> void:
	var w := Units.to_m(p["width"], "cm")
	var d := Units.to_m(p["depth"], "cm")
	var body := MeshKit.instance(MeshKit.rounded_box(Vector3(w, SLAB, d), 0.008), _body(), MeshKit.at(Vector3(0, SLAB * 0.5, 0)))
	body.name = "Case"
	root.add_child(body)
	var grid := _grid(p)
	var cw: float = grid["cw"]
	var ch: float = grid["ch"]
	var pad_mesh := MeshKit.rounded_box(Vector3(cw - 0.01, 0.006, ch - 0.01), 0.0025, 2)
	for cell in grid["cells"]:
		var pad := MeshKit.instance(pad_mesh, Pbr.surface("pad_rubber"), MeshKit.at(Vector3(cell.x, SLAB + 0.003, cell.y)))
		root.add_child(Detail.tag(pad, "pad_surface"))
	_screen(root, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, SLAB, -d * 0.43)), Vector2(w * 0.4, d * 0.12), "pad_display")
	var top := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
	for i in 6:
		var x := (i - 2.5) * w * 0.07
		_button(root, Transform3D(top.basis, Vector3(x, SLAB, -d * 0.3)), i % 3 == 0)
	for side in [-1.0, 1.0]:
		_knob(root, Transform3D(top.basis, Vector3(side * (w * 0.2 + 0.035), SLAB, -d * 0.43)), hw)
	for i in 2:
		root.add_child(_jack(Vector3((i - 0.5) * 0.03, SLAB * 0.5, -d * 0.5), Vector3.FORWARD))
	DrumCommon.add_centre_receiver(root, hw, Vector2(0.12, 0.1))


## A sound module: a rounded case, a satin front panel, the lit display behind
## glass in a bezel, knobs, two rows of buttons (some lit), jacks on its side,
## on a holder plate screwed to its back.
func _high_module(root: Node3D, p: Dictionary, hw: Material) -> void:
	var w := Units.to_m(p["width"], "cm")
	var h := Units.to_m(p["height"], "cm")
	var tilt := Transform3D(Basis(Vector3.RIGHT, -MODULE_TILT), Vector3(0, 0.02, 0))
	var case := MeshKit.instance(MeshKit.rounded_box(Vector3(w, h, 0.07), 0.01), _body(), tilt * MeshKit.at(Vector3(0, h * 0.5, 0)))
	case.name = "Case"
	root.add_child(case)
	var panel := MeshKit.instance(MeshKit.rounded_box(Vector3(w - 0.012, h - 0.012, 0.003), 0.004, 2), Pbr.plastic(Color(0.13, 0.13, 0.14), 0.35),
		tilt * MeshKit.at(Vector3(0, h * 0.5, 0.0345)))
	panel.name = "FrontPanel"
	root.add_child(panel)
	var front := 0.036
	_screen(root, tilt * MeshKit.at(Vector3(0, h * 0.68, front)), Vector2(w * 0.45, h * 0.3), "module_display")
	for i in 4:
		_knob(root, tilt * MeshKit.at(Vector3(-w * 0.3 + i * w * 0.2, h * 0.25, front)), hw)
	for i in 8:
		_button(root, tilt * MeshKit.at(Vector3(-w * 0.35 + i * w * 0.1, h * 0.45, front)), i % 3 == 1)
	for side in [-1.0, 1.0]:
		for k in 2:
			_button(root, tilt * MeshKit.at(Vector3(side * w * 0.33, h * (0.62 + k * 0.12), front)), false)
	for i in 3:
		root.add_child(_jack(tilt * Vector3(w * 0.5, h * (0.25 + i * 0.2), 0.0), tilt.basis * Vector3.RIGHT))
	var holder := MeshKit.instance(MeshKit.rounded_box(Vector3(w * 0.6, 0.02, 0.09), 0.003), hw, MeshKit.at(Vector3(0, 0.01, 0)))
	holder.name = "Holder"
	root.add_child(holder)
	var screw := MeshKit.shared("holder_screw", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.002), Vector2(0.0022, 0.0016), Vector2(0.0028, 0.0), Vector2(0, 0.0)]), 12))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			root.add_child(Detail.tiny(MeshKit.instance(screw, hw, MeshKit.at(Vector3(sx * w * 0.25, 0.02, sz * 0.032)))))
	DrumCommon.add_centre_receiver(root, hw)


## A display of `size` on a face: frame `xf` puts the face's outward normal
## along its +Z. A glossy bezel round a lit panel behind glass.
func _screen(root: Node3D, xf: Transform3D, size: Vector2, tag: String) -> void:
	var bezel := MeshKit.instance(MeshKit.rounded_box(Vector3(size.x + 0.008, size.y + 0.008, 0.002), 0.002, 2),
		Pbr.plastic(Color(0.02, 0.02, 0.022), 0.15), xf * MeshKit.at(Vector3(0, 0, 0.001)))
	root.add_child(bezel)
	var glass := MeshKit.instance(MeshKit.rounded_box(Vector3(size.x, size.y, 0.001), 0.0008, 1), Pbr.surface("screen"),
		xf * MeshKit.at(Vector3(0, 0, 0.0021)))
	glass.name = "Display"
	root.add_child(Detail.tag(glass, tag))


## A rubber button standing out of a face (frame as for _screen); `lit` adds
## its LED above it.
func _button(root: Node3D, xf: Transform3D, lit: bool) -> void:
	var mesh := MeshKit.shared("module_button", func() -> Mesh: return MeshKit.rounded_box(Vector3(0.011, 0.007, 0.004), 0.0015, 2))
	root.add_child(Detail.tiny(Detail.tag(MeshKit.instance(mesh, Pbr.plastic(Color(0.22, 0.22, 0.24), 0.7), xf * MeshKit.at(Vector3(0, 0, 0.0015))), "module_button")))
	if lit:
		var led := MeshKit.shared("module_led", func() -> Mesh: return MeshKit.rounded_box(Vector3(0.003, 0.0015, 0.001), 0.0005, 1))
		root.add_child(Detail.tiny(MeshKit.instance(led, Pbr.surface("led", Color(1.0, 0.25, 0.12)), xf * MeshKit.at(Vector3(0, 0.0065, 0.0005)))))


## A knob on a face (frame as for _screen): a fluted skirt, a metal cap and a
## white pointer line.
func _knob(root: Node3D, xf: Transform3D, hw: Material) -> void:
	var n := Node3D.new()
	n.name = "Knob"
	n.transform = xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	var skirt := MeshKit.shared("knob_skirt", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0.0058, 0.012), Vector2(0.0066, 0.0115), Vector2(0.0072, 0.004),
			Vector2(0.0088, 0.0032), Vector2(0.0088, 0.0), Vector2(0.0, 0.0)]), 20))
	n.add_child(MeshKit.instance(skirt, Pbr.plastic(Color(0.05, 0.05, 0.055), 0.45)))
	var cap := MeshKit.shared("knob_cap", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.0122), Vector2(0.0058, 0.0122), Vector2(0.0058, 0.0115)]), 20))
	n.add_child(MeshKit.instance(cap, hw))
	var line := MeshKit.shared("knob_line", func() -> Mesh:
		var b := BoxMesh.new()
		b.size = Vector3(0.0008, 0.0004, 0.0045)
		return b)
	n.add_child(Detail.tiny(MeshKit.instance(line, Pbr.plastic(Color(0.95, 0.95, 0.95), 0.5), MeshKit.at(Vector3(0, 0.0124, 0.0028)))))
	root.add_child(Detail.tag(n, "module_knob"))


## Pad centres (x, z) on the multi-pad's top, in a grid of near-square cells.
func _grid(p: Dictionary) -> Dictionary:
	var n := clampi(int(round(float(p["pads"]))), 1, 12)
	var w := Units.to_m(p["width"], "cm")
	var d := Units.to_m(p["depth"], "cm")
	var cols := int(ceil(sqrt(float(n))))
	var rows := int(ceil(float(n) / cols))
	var cw := (w - 0.03) / cols
	var ch := (d * 0.72) / rows
	var cells: Array[Vector2] = []
	for i in n:
		var col := i % cols
		var row := i / cols
		var in_row := mini(cols, n - row * cols)
		cells.append(Vector2((col - (in_row - 1) * 0.5) * cw, -d * 0.2 + (row + 0.5) * ch))
	return {"cells": cells, "cw": cw, "ch": ch}


func strike_points(p: Dictionary) -> Array[Dictionary]:
	match id:
		"mesh_pad":
			var r := Units.to_m(p["diameter"], "in") * 0.5
			return [DrumCommon.strike("head", "Head", Vector3(0, MESH_PAD_DEPTH, 0), Vector3.UP, r * 0.3)]
		"cymbal_pad":
			var r := Units.to_m(p["size"], "in") * 0.5
			return [DrumCommon.strike("bow", "Bow", Vector3(0, 0.008, 0), Vector3.UP, r * 0.75)]
		"ride_pad":
			var r := Units.to_m(p["size"], "in") * 0.5
			var prof := _ride_profile(r)
			return [DrumCommon.strike("bow", "Bow", Vector3(0, CymbalMesh.surface_y(prof, r * 0.7), 0), Vector3.UP, r * 0.7),
				DrumCommon.strike("bell", "Bell", Vector3(0, CymbalMesh.surface_y(prof, r * 0.15), 0), Vector3.UP, r * 0.15)]
		"hihat_pad":
			var r := Units.to_m(p["size"], "in") * 0.5
			var y := hihat_pad_y(p) + CymbalMesh.surface_y(_hihat_profile(r), r * 0.7)
			return [DrumCommon.strike("top", "Top pad", Vector3(0, y, 0), Vector3.UP, r * 0.7)]
		"multi_pad":
			return [DrumCommon.strike("pads", "Pads", Vector3(0, SLAB + 0.006, 0.0), Vector3.UP, minf(Units.to_m(p["width"], "cm"), Units.to_m(p["depth"], "cm")) * 0.3)]
	return []


func parts_label(p: Dictionary, display: String) -> String:
	match id:
		"mesh_pad":
			return "Mesh pad %s" % Units.format_param(p["diameter"], "in", display)
		"cymbal_pad":
			return "Cymbal pad %s" % Units.format_param(p["size"], "in", display)
		"ride_pad":
			return "Ride pad %s" % Units.format_param(p["size"], "in", display)
		"hihat_pad":
			return "Hi-hat pad %s" % Units.format_param(p["size"], "in", display)
		"multi_pad":
			return "Multi-pad (%d pads)" % int(round(float(p["pads"])))
	return name
