class_name MarchingSnare
extends SnareDrum
## A drumline snare: high-tension, with tall reinforced hoops top and bottom,
## separate tube lugs on each side, a cable snare unit under the bottom head
## and a white Kevlar batter. Centred on its origin with the batter up, it sits
## in a snare stand's basket by its tall bottom hoop.

const MARCHING_HEADS := [["kevlar", "White Kevlar"], ["coated", "Coated"], ["clear", "Clear"], ["black", "Black"]]
const HOOP_RISE := 0.02  # how far each tall hoop's edge stands past its head plane
const HOOP_IN := 0.006  # how far a tall hoop reaches back inside its head plane
const HOOP_OUT := 0.007  # a tall hoop's outer radius past the shell
const BEAD_R := 0.003  # the rolled bead along a tall hoop's edge
const CLIP_RISE := 0.009  # where a clip grips a tall hoop, past the head plane
const LUG_AXIS := 0.011  # tube lugs and rods run this far out from the shell
const LUG_R := 0.005
const LUG_LEN := 0.05
const CABLE_BAND := 0.07  # width of the cable snares across the head


func _init() -> void:
	super()
	id = "marching_snare"
	name = "Marching snare"
	subcategory = "Marching"
	description = "High-tension drumline snare: tall reinforced hoops, separate tube lugs, cable snares and a white Kevlar head. Sizes 13–14 in, 9–12 in deep."
	holder_params = {"height": 45.0}
	params = [
		ParamDef.number("diameter", "Diameter", "in", 13, 14, 14).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 9, 12, 12).in_group("Size"),
		ParamDef.choice("shell", "Shell", DrumCommon.SHELL_MATERIALS, "wood"),
		ParamDef.choice("finish", "Finish", Materials.DRUM_FINISHES, "lacquer").in_group("Finish"),
		ParamDef.color("color", "Colour", "#1c1c1c").in_group("Finish"),
		ParamDef.choice("hardware", "Hardware", Materials.HARDWARE_FINISHES, "chrome").in_group("Finish"),
		ParamDef.choice("top_head", "Batter head", MARCHING_HEADS, "kevlar").in_group("Heads"),
		ParamDef.choice("bottom_head", "Snare-side head", DrumCommon.HEAD_OPTIONS, "clear").in_group("Heads"),
	]


## Tension rods per side: 10 on a 13 in drum, 12 on a 14 in one.
static func lug_count(diameter_in: float) -> int:
	return 10 if diameter_in < 13.5 else 12


## The basket grips the tall bottom hoop 3 mm above its edge, as it does a snare's.
func mount_offset(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(), Vector3(0, Units.to_m(p["depth"], "in") * 0.5 + HOOP_RISE - 0.003, 0))


func sockets(p: Dictionary) -> Array[Socket]:
	return DrumCommon.hoop_sockets(strike_points(p), false, CLIP_RISE, HOOP_OUT)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "MarchingSnare"
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var h := Units.to_m(p["depth"], "in")
	var opts := DrumCommon.shell_opts(p)
	opts["lugs"] = false
	opts["vent"] = false
	var mat := DrumCommon.shell_material(str(p.get("shell", "wood")), p)
	if mat != null:
		opts["shell_material"] = mat
	root.add_child(DrumShell.build(p["diameter"], p["depth"], opts))
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var count := lug_count(float(p["diameter"]))
	for side in [1.0, -1.0]:
		root.add_child(tall_hoop(side, r, h, count, hw))
	root.add_child(_tube_lugs(r, h, count, hw, finish))
	# The strainer sits in the lug gap just left of the player, the butt opposite.
	var ang := -TAU / float(count)
	var dir := Vector3(sin(ang), 0, cos(ang))
	if has_snares():
		root.add_child(_cable_snares(r, h, dir, hw))
		root.add_child(_strainer(r, h, dir, hw))
	return root


## Whether the drum has its cable snares and strainer (a repinique has none).
func has_snares() -> bool:
	return true


## A tall hoop on `side` (+1 top, −1 bottom): from HOOP_IN inside its head plane
## to HOOP_RISE past it, with a rolled bead along the edge. High gives it an
## inner flange where it seats on the head and an ear at every rod.
static func tall_hoop(side: float, r: float, h: float, count: int, hw: Material) -> Node3D:
	var n := Node3D.new()
	n.name = "TallHoopTop" if side > 0 else "TallHoopBottom"
	var o := r + HOOP_OUT
	var i := r + 0.0015
	var c := HOOP_RISE - BEAD_R  # bead centre, out from the head plane
	if not Detail.high():
		var hi := maxf(side * (h * 0.5 - HOOP_IN), side * (h * 0.5 + c))
		var lo := minf(side * (h * 0.5 - HOOP_IN), side * (h * 0.5 + c))
		n.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(o, hi), Vector2(o, lo), Vector2(i, lo), Vector2(i, hi), Vector2(o, hi)]), hw, 56))
		var bead := MeshKit.ring(r + 0.0045, BEAD_R, hw, 56)
		bead.position = Vector3(0, side * (h * 0.5 + c), 0)
		n.add_child(bead)
		return n
	# (radius, u) with u out from the head plane, clockwise for the top hoop.
	var prof := PackedVector2Array([Vector2(o, c), Vector2(o, -HOOP_IN), Vector2(r + 0.0005, -HOOP_IN),
		Vector2(r + 0.0005, -HOOP_IN + 0.004), Vector2(i, -HOOP_IN + 0.004), Vector2(i, c)])
	for k in range(1, 8):
		var a := PI - PI * k / 8.0
		prof.append(Vector2(r + 0.0045 + cos(a) * BEAD_R, c + sin(a) * BEAD_R))
	prof.append(Vector2(r + 0.0045 + BEAD_R, c))
	prof.append(Vector2(o, c))
	n.add_child(MeshKit.lathe_instance(DrumShellHigh._at(prof, side * h * 0.5, side), hw, 72))
	var ear_mesh := BoxMesh.new()
	ear_mesh.size = Vector3(0.012, 0.004, 0.009)
	for k in count:
		var a := TAU * (float(k) + 0.5) / float(count)
		var dir := Vector3(sin(a), 0, cos(a))
		var ear := MeshKit.instance(ear_mesh, hw, Transform3D(Basis(Vector3.UP, a), dir * (r + 0.0105) + Vector3(0, side * (h * 0.5 - HOOP_IN + 0.002), 0)))
		n.add_child(Detail.tag(ear, "hoop_ear"))
	return n


## Separate top and bottom tube lugs at every rod, each on posts off the shell
## with its tension rod coming down from the hoop's ear into its end.
func _tube_lugs(r: float, h: float, count: int, hw: Material, finish: String) -> Node3D:
	var lugs := Node3D.new()
	lugs.name = "TubeLugs"
	var high := Detail.high()
	var rod_mat: Material = Pbr.threaded(finish) if high else hw
	var tube_mesh := CylinderMesh.new()
	tube_mesh.top_radius = LUG_R
	tube_mesh.bottom_radius = LUG_R
	tube_mesh.height = LUG_LEN
	tube_mesh.radial_segments = 16 if high else 8
	tube_mesh.rings = 1
	var rod_len := 0.004 + 0.016  # from the ear's top into the lug
	var rod_mesh := MeshKit.rod_mesh(rod_len, 0.0022, 10 if high else 6)
	var post_mesh: Mesh
	var cap_mesh: Mesh
	var key_mesh: Mesh
	var washer_mesh: Mesh
	if high:
		var pc := CylinderMesh.new()
		pc.top_radius = 0.0035
		pc.bottom_radius = 0.0035
		pc.height = LUG_AXIS - LUG_R + 0.002
		pc.radial_segments = 10
		post_mesh = pc
		var cc := CylinderMesh.new()
		cc.top_radius = LUG_R + 0.0008
		cc.bottom_radius = LUG_R + 0.0008
		cc.height = 0.004
		cc.radial_segments = 16
		cap_mesh = cc
		var kb := BoxMesh.new()
		kb.size = Vector3(0.0055, 0.006, 0.0055)
		key_mesh = kb
		var wc := CylinderMesh.new()
		wc.top_radius = 0.0045
		wc.bottom_radius = 0.0045
		wc.height = 0.0012
		wc.radial_segments = 12
		washer_mesh = wc
	else:
		var pb := BoxMesh.new()
		pb.size = Vector3(0.008, LUG_LEN * 0.7, LUG_AXIS - LUG_R + 0.002)
		post_mesh = pb
	for k in count:
		var a := TAU * (float(k) + 0.5) / float(count)
		var dir := Vector3(sin(a), 0, cos(a))
		var face := Basis(Vector3.UP, a)  # local +Z out along dir
		var axis := dir * (r + LUG_AXIS)
		for side in [1.0, -1.0]:
			var lug := Node3D.new()
			var near: float = side * (h * 0.5 - HOOP_IN - 0.006)
			var mid: float = near - side * LUG_LEN * 0.5
			lug.add_child(MeshKit.instance(tube_mesh, hw, Transform3D(Basis(), axis + Vector3(0, mid, 0))))
			var ear_top: float = side * (h * 0.5 - HOOP_IN + 0.004)
			var rod_mid: float = ear_top - side * rod_len * 0.5
			lug.add_child(MeshKit.instance(rod_mesh, rod_mat, Transform3D(Basis(), axis + Vector3(0, rod_mid, 0))))
			var post_r := r - 0.0015 + (LUG_AXIS - LUG_R + 0.0015) * 0.5
			if high:
				for end in [1.0, -1.0]:
					var y: float = mid + end * (LUG_LEN * 0.5 - 0.008)
					lug.add_child(MeshKit.instance(post_mesh, hw, Transform3D(face * Basis(Vector3.RIGHT, PI * 0.5), dir * post_r + Vector3(0, y, 0))))
					lug.add_child(Detail.tag(MeshKit.instance(cap_mesh, hw, Transform3D(Basis(), axis + Vector3(0, mid + end * (LUG_LEN * 0.5 - 0.0015), 0))), "lug_cap"))
				lug.add_child(Detail.tag(MeshKit.instance(washer_mesh, hw, Transform3D(Basis(), axis + Vector3(0, ear_top + side * 0.0006, 0))), "rod_washer"))
				lug.add_child(Detail.tag(MeshKit.instance(key_mesh, hw, Transform3D(face, axis + Vector3(0, ear_top + side * 0.0042, 0))), "rod_key"))
			else:
				lug.add_child(MeshKit.instance(post_mesh, hw, Transform3D(face, dir * post_r + Vector3(0, mid, 0))))
			lugs.add_child(lug)
	return lugs


## Steel cables across a band under the bottom head, between two end bridges,
## running along `dir` from the strainer to the butt. High twists them and
## gives each an adjusting knob at the butt end.
func _cable_snares(r: float, h: float, dir: Vector3, hw: Material) -> Node3D:
	var n := Node3D.new()
	n.name = "CableSnares"
	var high := Detail.high()
	var face := Basis(Vector3.UP, atan2(dir.x, dir.z))
	var across := face * Vector3.RIGHT
	var y := -h * 0.5 - 0.004
	var length := r * 1.5
	var cables := 12 if high else 8
	var cable_mat: Material = Pbr.threaded("brushed") if high else Materials.hardware("brushed")
	var cable_mesh := MeshKit.rod_mesh(length, 0.0008, 6)
	var basis := Socket.frame(Vector3.ZERO, dir).basis
	for k in cables:
		var x := -CABLE_BAND * 0.5 + (k + 0.5) * CABLE_BAND / cables
		var cable := MeshKit.instance(cable_mesh, cable_mat, Transform3D(basis, across * x + Vector3(0, y, 0)))
		n.add_child(Detail.tiny(Detail.tag(cable, "snare_cable")))
	var bridge := BoxMesh.new()
	bridge.size = Vector3(CABLE_BAND + 0.006, 0.006, 0.012)
	for end in [1.0, -1.0]:
		var at: Vector3 = dir * end * (length * 0.5 + 0.006) + Vector3(0, -h * 0.5 - 0.006, 0)
		n.add_child(Detail.tag(MeshKit.instance(bridge, hw, Transform3D(face, at)), "snare_bridge"))
	if high:
		var knob := CylinderMesh.new()
		knob.top_radius = 0.0028
		knob.bottom_radius = 0.0028
		knob.height = 0.005
		knob.radial_segments = 10
		for k in cables:
			var x := -CABLE_BAND * 0.5 + (k + 0.5) * CABLE_BAND / cables
			var at := -dir * (length * 0.5 + 0.006) + across * x + Vector3(0, -h * 0.5 - 0.0115, 0)
			n.add_child(Detail.tiny(Detail.tag(MeshKit.instance(knob, hw, Transform3D(Basis(), at)), "cable_knob")))
	return n


## The throw-off (lever and tension knob) on the shell at `dir`, the butt plate
## opposite, and the links from each down through the hoop's gate to a bridge.
func _strainer(r: float, h: float, dir: Vector3, hw: Material) -> Node3D:
	var n := Node3D.new()
	n.name = "Strainer"
	var face := Basis(Vector3.UP, atan2(dir.x, dir.z))
	var low := -h * 0.5 + 0.008  # just above the bottom hoop
	var tall := 0.04
	var body := MeshKit.box(Vector3(0.024, tall, 0.012), hw)
	body.transform = Transform3D(face, dir * (r + 0.0055) + Vector3(0, low + tall * 0.5, 0))
	n.add_child(body)
	var lever := MeshKit.box(Vector3(0.0055, tall * 0.9, 0.004), hw)
	lever.transform = Transform3D(face * Basis(Vector3.RIGHT, -0.12), dir * (r + 0.0145) + Vector3(0, low + tall * 0.5, 0))
	n.add_child(Detail.tag(lever, "strainer_lever"))
	var knob := MeshKit.cylinder(0.0065, 0.009, hw, 20)
	knob.position = dir * (r + 0.0055) + Vector3(0, low + tall + 0.0045, 0)
	n.add_child(Detail.tag(knob, "tension_knob"))
	var butt_tall := 0.026
	var butt := MeshKit.box(Vector3(0.022, butt_tall, 0.009), hw)
	butt.transform = Transform3D(face, -dir * (r + 0.004) + Vector3(0, low + butt_tall * 0.5, 0))
	n.add_child(Detail.tag(butt, "butt_plate"))
	var length := r * 1.5
	var link_y := -h * 0.5 - 0.006
	for end in [1.0, -1.0]:
		var d: Vector3 = dir * end
		var out := d * (r + (0.0055 if end > 0 else 0.004))
		n.add_child(MeshKit.tube(d * (length * 0.5 + 0.012) + Vector3(0, link_y, 0), out + Vector3(0, link_y, 0), 0.002, hw, 8))
		n.add_child(MeshKit.tube(out + Vector3(0, link_y, 0), out + Vector3(0, low, 0), 0.002, hw, 8))
	return n


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Marching snare", p, display)
