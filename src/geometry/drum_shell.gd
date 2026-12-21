class_name DrumShell
## A complete drum body: shell, heads, hoops, lugs and tension rods.
## Axis +Y, centred on the origin; the shell is exactly diameter × depth.

const HOOP_LIP := 0.005  # how far hoops rise past the shell edge


static func lug_count(diameter_in: float) -> int:
	if diameter_in <= 10.0:
		return 6
	if diameter_in <= 16.0:
		return 8
	return 10


## opts: finish, color, hardware, top_head, bottom_head ("coated"|"clear"|"black"|"mesh"|"none"),
## hoops ("metal"|"wood"|"none": a drum that draws its own), lugs (bool), vent (bool), single (bool: no bottom head, hoop or
## bottom lugs), shell_material (Material: replaces the finish, e.g. for metal shells),
## claws (bool, High detail: claw hooks and T-handle rods, as on a bass drum),
## shell (bool, default true: false leaves the shell out, for a drum that draws its own).
static func build(diameter_in: float, depth_in: float, opts: Dictionary = {}) -> Node3D:
	if Detail.high():
		return DrumShellHigh.build(diameter_in, depth_in, opts)
	var root := Node3D.new()
	root.name = "DrumShell"
	var r := Units.to_m(diameter_in, "in") * 0.5
	var h := Units.to_m(depth_in, "in")
	var finish: String = opts.get("finish", "lacquer")
	var color: Color = opts.get("color", Color(0.55, 0.1, 0.1))
	var shell_mat: Material = opts.get("shell_material", null)
	if shell_mat == null:
		shell_mat = Materials.drum(finish, color)
	var single: bool = opts.get("single", false)
	var hw_mat := Materials.hardware(opts.get("hardware", "chrome"))
	var wall := clampf(r * 0.04, 0.004, 0.009)
	# Shell with inner wall, so open single-headed drums look right.
	var shell_profile := PackedVector2Array([
		Vector2(r - 0.0015, h * 0.5), Vector2(r - 0.0015, -h * 0.5),
		Vector2(r - wall, -h * 0.5), Vector2(r - wall, h * 0.5), Vector2(r - 0.0015, h * 0.5)])
	if opts.get("shell", true):
		var shell := MeshKit.lathe_instance(shell_profile, shell_mat, 56, "length")
		shell.name = "Shell"
		root.add_child(shell)
	for side in ([1.0] if single else [1.0, -1.0]):
		var head_kind: String = opts.get("top_head" if side > 0 else "bottom_head", "coated")
		var y: float = side * h * 0.5
		if head_kind != "none":
			var head_profile := PackedVector2Array([Vector2(0, y + side * 0.0012), Vector2(r - 0.002, y + side * 0.0012)])
			if side < 0:
				head_profile.reverse()
			var head := MeshKit.lathe_instance(head_profile, Materials.head(head_kind), 48)
			head.name = "TopHead" if side > 0 else "BottomHead"
			root.add_child(head)
		_hoop(root, r, y, side, opts.get("hoops", "metal"), hw_mat, shell_mat)
	if opts.get("lugs", true):
		_lugs(root, diameter_in, r, h, hw_mat, single)
	if opts.get("vent", true):
		var vent := MeshKit.cylinder(0.006, 0.004, hw_mat, 12)
		vent.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, h * 0.15, r))
		root.add_child(vent)
	return root


static func _hoop(root: Node3D, r: float, y: float, side: float, kind: String, hw_mat: Material, shell_mat: Material) -> void:
	if kind == "none":
		return
	var top := y + side * HOOP_LIP
	var bottom := y - side * (0.012 if kind == "wood" else 0.008)
	var outer := r + (0.008 if kind == "wood" else 0.0035)
	var inner := r - 0.0008
	var hi := maxf(top, bottom)
	var lo := minf(top, bottom)
	var p := PackedVector2Array([Vector2(outer, hi), Vector2(outer, lo), Vector2(inner, lo), Vector2(inner, hi), Vector2(outer, hi)])
	var hoop := MeshKit.lathe_instance(p, shell_mat if kind == "wood" else hw_mat, 56)
	hoop.name = "Hoop"
	root.add_child(hoop)
	if kind != "wood":
		var flange := MeshKit.ring(r + 0.0035, 0.0018, hw_mat, 56)
		flange.position = Vector3(0, top - side * 0.0018, 0)
		root.add_child(flange)


static func _lugs(root: Node3D, diameter_in: float, r: float, h: float, hw_mat: Material, single: bool = false) -> void:
	var count := lug_count(diameter_in)
	var rod_r := r + 0.0075
	var lug_r := r + 0.011
	var separate := single or h > Units.to_m(7.5, "in")
	for i in count:
		var ang := TAU * (float(i) + 0.5) / float(count)
		var dir := Vector3(sin(ang), 0, cos(ang))
		if separate:
			for side in ([1.0] if single else [1.0, -1.0]):
				var cy: float = side * (h * 0.5 - 0.032)
				_lug_body(root, dir * lug_r + Vector3(0, cy, 0), 0.034, hw_mat)
				root.add_child(MeshKit.tube(dir * rod_r + Vector3(0, side * (h * 0.5 + HOOP_LIP), 0), dir * rod_r + Vector3(0, cy + side * 0.01, 0), 0.0022, hw_mat, 6))
		else:
			var span := maxf(h - 0.03, 0.02)
			_lug_body(root, dir * lug_r, span, hw_mat)
			for side in [1.0, -1.0]:
				root.add_child(MeshKit.tube(dir * rod_r + Vector3(0, side * (h * 0.5 + HOOP_LIP), 0), dir * rod_r + Vector3(0, side * span * 0.5, 0), 0.0022, hw_mat, 6))


static func _lug_body(root: Node3D, pos: Vector3, length: float, mat: Material) -> void:
	var lug := MeshKit.capsule(0.0055, length, mat)
	lug.position = pos
	root.add_child(lug)
