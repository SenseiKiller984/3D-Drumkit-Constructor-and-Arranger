class_name SubKick
extends PartType
## A sub-kick: a low-frequency speaker used as a microphone, in a short drum
## shell hung in a tube cradle on the floor. Origin on the floor under its
## centre. Like the bass drum it lies along Z: its grille (+Z) faces the
## kick's front head when it is set in front of a kick at the same turn, and
## its one head (-Z) faces out toward the audience.

const CRADLE_GAP := 0.025  # cradle ring outside the shell
const FOOT_ROOM := 0.045  # the least room under the shell for the cradle's feet
const TUBE_R := 0.0035  # the cradle's 7 mm tube
const BAR_R := 0.006  # the foot bars
const BAR_HALF := 0.1  # foot bars run from z = -0.1 to +0.1
const FOOT_TIP := 0.009  # rubber tips on the foot bars' ends
const UPRIGHT_ANGLE := 50.0  # degrees either side of the ring's lowest point
const MOUNT_ANGLES := [45.0, 135.0, 225.0, 315.0]


func _init() -> void:
	id = "sub_kick"
	name = "Sub-kick"
	category = "drums"
	subcategory = "Specialty"
	description = "Low-frequency mic: a speaker in a drum shell on its own low stand, set in front of the bass drum with its grille toward it. 16–22 in across."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Diameter", "in", 16, 22, 20).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 6, 8, 7).in_group("Size"),
		ParamDef.number("centre_height", "Centre height", "cm", 20, 45, 30),
	]
	params.append_array(DrumCommon.single_head_params("lacquer", "coated", "#1c1c1c"))
	params.append_array(SoundCommon.plug_params())


func _radius(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


## Height of the shell's axis in metres, raised when the drum is too big to
## leave room for the cradle's feet under it.
func centre_y(p: Dictionary) -> float:
	return maxf(Units.to_m(p["centre_height"], "cm"), _radius(p) + FOOT_ROOM)


## The back of the shell, on the head's side.
func cable_anchor(p: Dictionary) -> Variant:
	return Vector3(0, centre_y(p), -Units.to_m(p["depth"], "in") * 0.5)


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Sub-kick", p, display)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "SubKick"
	var r := _radius(p)
	var h := Units.to_m(p["depth"], "in")
	var cy := centre_y(p)
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var opts := DrumCommon.shell_opts(p)
	opts["bottom_head"] = "none"
	opts["vent"] = false
	var shell := DrumShell.build(p["diameter"], p["depth"], opts)
	# The shell's top head (+Y) turned to face -Z, its open side to +Z.
	shell.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, cy, 0))
	root.add_child(shell)
	_grille(root, r, h, cy, hw)
	_cradle(root, p, r, cy, hw)
	if Detail.high():
		_badge(root, r, h, cy)
	return root


## The speaker's dark grille, filling the open (+Z) hoop.
func _grille(root: Node3D, r: float, h: float, cy: float, hw: Material) -> void:
	var g := Node3D.new()
	g.name = "Grille"
	g.position = Vector3(0, cy, h * 0.5)
	var face := Basis(Vector3.RIGHT, PI * 0.5)  # a cylinder's axis along Z
	var disc := MeshKit.cylinder(r - 0.002, 0.0016, Materials.head("mesh"), 48)
	disc.transform = Transform3D(face, Vector3(0, 0, 0.0012))
	g.add_child(disc)
	if Detail.high():
		var rim := MeshKit.ring(r - 0.004, 0.0016, Materials.plastic(Color(0.04, 0.04, 0.045), 0.6), 64)
		rim.transform = Transform3D(face, Vector3(0, 0, 0.0024))
		g.add_child(rim)
	root.add_child(g)


## Where angle `deg` (0 up, 90 toward +X) points in the XY plane.
static func _dir(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(sin(a), cos(a), 0)


## The lug gap nearest `deg` on a shell with `count` lugs, in the shell's
## turned frame (gaps sit at whole multiples of 360 / count from the top).
static func _gap_near(deg: float, count: int) -> float:
	var step := 360.0 / float(count)
	return roundf(deg / step) * step


## The tube cradle: a ring round the shell's middle on four isolation mounts,
## two uprights down to two foot bars along Z with rubber tips.
func _cradle(root: Node3D, p: Dictionary, r: float, cy: float, hw: Material) -> void:
	var c := Node3D.new()
	c.name = "Cradle"
	root.add_child(c)
	var ring_r := r + CRADLE_GAP
	var centre := Vector3(0, cy, 0)
	var ring := MeshKit.ring(ring_r, TUBE_R, hw, 72)
	ring.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), centre)
	c.add_child(ring)
	var count := DrumShell.lug_count(float(p["diameter"]))
	var rubber := Materials.rubber()
	for deg in MOUNT_ANGLES:
		var d := _dir(_gap_near(deg, count))
		c.add_child(MeshKit.tube(centre + d * (r - 0.001), centre + d * (ring_r - TUBE_R), 0.007, rubber, 12))
		c.add_child(MeshKit.tube(centre + d * (r + 0.002), centre + d * (ring_r + TUBE_R + 0.002), 0.0025, hw, 8))
		if Detail.high():
			_wing_bolt(c, centre + d * (ring_r + TUBE_R + 0.002), d, hw)
	var bar_y := FOOT_TIP
	for side in [1.0, -1.0]:
		var d := _dir(side * (180.0 - UPRIGHT_ANGLE))
		var top := centre + d * ring_r
		var x := top.x
		c.add_child(MeshKit.tube(top, Vector3(x, bar_y, 0), TUBE_R, hw, 12))
		c.add_child(MeshKit.tube(Vector3(x, bar_y, -BAR_HALF), Vector3(x, bar_y, BAR_HALF), BAR_R, hw, 12))
		for end in [-BAR_HALF, BAR_HALF]:
			var foot := Vector3(x, bar_y, end)
			if Detail.high():
				c.add_child(_foot_sleeve(foot, Vector3(0, 0, signf(end))))
			else:
				var tip := MeshKit.sphere(FOOT_TIP, rubber, 12)
				tip.position = foot
				c.add_child(tip)


## High detail: a wing nut on an isolation mount's bolt, outside the ring.
static func _wing_bolt(c: Node3D, at: Vector3, d: Vector3, hw: Material) -> void:
	var nut := MeshKit.tube(at, at + d * 0.006, 0.0045, hw, 12)
	c.add_child(nut)
	var t := Vector3(d.y, -d.x, 0)  # along the ring
	var wing := MeshKit.box(Vector3(0.022, 0.007, 0.0022), hw)
	wing.transform = Transform3D(Basis(t, d, Vector3.BACK), at + d * 0.0095)
	c.add_child(wing)


## High detail: a rubber sleeve over a foot bar's end, ending in a rounded tip
## where Normal's ball tip sits.
static func _foot_sleeve(foot: Vector3, along: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Foot"
	n.add_child(MeshKit.tube(foot - along * 0.03, foot, FOOT_TIP, Materials.rubber(), 16))
	var tip := MeshKit.sphere(FOOT_TIP, Materials.rubber(), 16)
	tip.position = foot
	n.add_child(tip)
	return n


## High detail: a maker's badge on top of the shell, between the cradle ring
## and the head.
static func _badge(root: Node3D, r: float, h: float, cy: float) -> void:
	var badge := MeshKit.oval_disc(0.022, 0.011, 0.0012, Materials.hardware("brushed"), 32)
	badge.position = Vector3(0, cy + r - 0.0008, -h * 0.25)
	root.add_child(Detail.tag(badge, "badge"))
