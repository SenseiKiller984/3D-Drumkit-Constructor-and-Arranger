class_name DrumCommon
## Shared parameters and helpers for every drum part type.

const HEAD_OPTIONS := [["coated", "Coated"], ["clear", "Clear"], ["black", "Black"]]
const SHELL_MATERIALS := [["wood", "Wood"], ["brass", "Brass"], ["steel", "Steel"], ["aluminium", "Aluminium"], ["acrylic", "Acrylic"]]


## finish, color, hardware (group "Finish") and top_head / bottom_head (group "Heads").
static func finish_params(top_default := "coated", bottom_default := "clear", top_label := "Top head", bottom_label := "Bottom head") -> Array[ParamDef]:
	return [
		ParamDef.choice("finish", "Finish", Materials.DRUM_FINISHES, "lacquer").in_group("Finish"),
		ParamDef.color("color", "Colour", "#8c1c1c").in_group("Finish"),
		ParamDef.choice("hardware", "Hardware", Materials.HARDWARE_FINISHES, "chrome").in_group("Finish"),
		ParamDef.choice("top_head", top_label, HEAD_OPTIONS, top_default).in_group("Heads"),
		ParamDef.choice("bottom_head", bottom_label, HEAD_OPTIONS, bottom_default).in_group("Heads"),
	]


static func color_of(p: Dictionary) -> Color:
	var hex := str(p.get("color", "#8c1c1c"))
	return Color.html(hex) if Color.html_is_valid(hex) else Color(0.55, 0.11, 0.11)


## Options for DrumShell.build from a drum's params.
static func shell_opts(p: Dictionary) -> Dictionary:
	return {
		"finish": p.get("finish", "lacquer"),
		"color": color_of(p),
		"hardware": p.get("hardware", "chrome"),
		"top_head": p.get("top_head", "coated"),
		"bottom_head": p.get("bottom_head", "clear"),
	}


## Material for a non-wood shell (snares), or null for a wood shell.
static func shell_material(shell: String, p: Dictionary) -> Material:
	match shell:
		"brass":
			if Detail.high():
				return Pbr.surface("brass")
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.80, 0.64, 0.34)
			m.metallic = 1.0
			m.roughness = 0.22
			return m
		"steel":
			return Materials.hardware("chrome")
		"aluminium":
			return Materials.hardware("brushed")
		"acrylic":
			var c := color_of(p)
			if Detail.high():
				return Pbr.surface("acrylic", c)
			var a := StandardMaterial3D.new()
			a.albedo_color = Color(c.r, c.g, c.b, 0.45)
			a.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			a.roughness = 0.05
			a.metallic_specular = 0.8
			return a
	return null


static func label(prefix: String, p: Dictionary, display: String) -> String:
	return "%s %s" % [prefix, Units.size_label(float(p.get("diameter", 0.0)), float(p.get("depth", 0.0)), display)]


## A hand strike point at the centre of a batter head facing +Y.
static func batter_strike(pos: Vector3, radius: float) -> Dictionary:
	return {"id": "batter", "label": "Batter head", "limb": "hand", "pos": pos, "normal": Vector3.UP, "ring": radius * 0.3, "radius": radius}


## The counter-hoop sockets of the heads at `points`' hand strike points, in
## their order: "hoop" for a single head, else "hoop_1", "hoop_2"… (`numbered`
## keeps the numbers for a type whose count of heads can come down to one).
## Each ring stands `rise` past its head and `out` beyond the head's radius.
static func hoop_sockets(points: Array[Dictionary], numbered := false, rise := DrumShell.HOOP_LIP, out := 0.0035) -> Array[Socket]:
	var heads := points.filter(func(sp: Dictionary) -> bool: return sp["limb"] == "hand")
	var sockets: Array[Socket] = []
	for i in heads.size():
		var sp: Dictionary = heads[i]
		var single := heads.size() == 1 and not numbered
		var normal: Vector3 = sp["normal"]
		sockets.append(Socket.hoop("hoop" if single else "hoop_%d" % (i + 1), "Hoop" if single else "%s hoop" % sp["label"],
			(sp["pos"] as Vector3) + normal * rise, float(sp["radius"]) + out, normal))
	return sockets


## For heads off the centre line that a setting moves to the other side in a
## mirrored kit (the small drum's side, the layout): each hoop mirrors to
## itself, so what is on it stays with its drum.
static func own_mirrors(sockets: Array[Socket]) -> Array[Socket]:
	for s in sockets:
		s.with_mirror(s.id)
	return sockets


## Where a tom arm's rod ends for a drum hung by a side bracket: under the
## bracket on the drum's -Z side, just below its bottom edge. The drum's
## mount_offset is the negation of this point.
static func side_rod_end(radius: float, depth: float) -> Vector3:
	return Vector3(0, -(depth * 0.5 + RackTom.ROD_GAP), -(radius + 0.03))


## Side bracket, receiver and the arm's rod for a drum of `radius` (m) whose
## bracket sits at y = 0 on its -Z side, rod down to `rod_end`.
static func add_side_mount(root: Node3D, radius: float, rod_end: Vector3, hw: Material) -> void:
	var bracket := MeshKit.box(Vector3(0.045, 0.06, 0.02), hw)
	bracket.position = Vector3(0, 0, -(radius + 0.012))
	root.add_child(bracket)
	var receiver := MeshKit.cylinder(0.011, 0.06, hw, 16)
	receiver.position = Vector3(0, 0, -(radius + 0.03))
	root.add_child(receiver)
	RackTom.add_rod(root, rod_end, 0.03, hw)


## A centre receiver under a pad or module whose underside is at y = 0: the
## arm's rod (or a stand's post) comes up into it from below.
static func add_centre_receiver(root: Node3D, hw: Material, plate := Vector2(0.08, 0.06)) -> void:
	var p := MeshKit.box(Vector3(plate.x, 0.008, plate.y), hw)
	p.position = Vector3(0, -0.004, 0)
	root.add_child(p)
	var receiver := MeshKit.cylinder(0.013, 0.045, hw, 16)
	receiver.position = Vector3(0, -0.03, 0)
	root.add_child(receiver)


## A free-standing percussion stand: tripod and tubes up to `top_m`.
static func add_stand(root: Node3D, top_m: float, finish: String, spread_cm := 50.0) -> void:
	root.add_child(StandKit.tripod(spread_cm, 28.0, finish))
	var tubes := StandKit.telescoping(maxf(top_m - 0.12, 0.05) * 100.0, finish, 2)
	tubes.position = Vector3(0, 0.12, 0)
	root.add_child(tubes)


## A drum's batter strike point facing `normal`.
static func strike(id: String, label: String, pos: Vector3, normal: Vector3, ring: float, limb := "hand", radius := 0.0) -> Dictionary:
	return {"id": id, "label": label, "limb": limb, "pos": pos, "normal": normal.normalized(), "ring": ring, "radius": radius}


## finish, colour, hardware (group "Finish") and one head (group "Heads").
static func single_head_params(finish_default := "lacquer", head_default := "coated", color_default := "#8c1c1c") -> Array[ParamDef]:
	return [
		ParamDef.choice("finish", "Finish", Materials.DRUM_FINISHES, finish_default).in_group("Finish"),
		ParamDef.color("color", "Colour", color_default).in_group("Finish"),
		ParamDef.choice("hardware", "Hardware", Materials.HARDWARE_FINISHES, "chrome").in_group("Finish"),
		ParamDef.choice("top_head", "Head", HEAD_OPTIONS, head_default).in_group("Heads"),
	]


## High detail rubber foot on a leg running from `from` to `foot`: a sleeve
## over the leg's end and a rounded tip resting where Normal's ball rests.
static func rubber_foot(from: Vector3, foot: Vector3, leg_r: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Foot"
	var d := (foot - from).normalized()
	n.add_child(MeshKit.tube(foot - d * 0.035, foot, leg_r + 0.0028, Materials.rubber(), 14))
	var tip := MeshKit.sphere(0.012, Materials.rubber(), 14)
	tip.position = foot
	n.add_child(tip)
	return n


## Options for a single-headed DrumShell from a drum's params.
static func single_opts(p: Dictionary) -> Dictionary:
	var o := shell_opts(p)
	o["single"] = true
	o["vent"] = false
	return o
