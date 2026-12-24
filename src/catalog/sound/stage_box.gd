class_name StageBox
extends PartType
## A stage box on the floor: the mics plug into the round XLR inputs on its
## front (+Z) panel, one snake runs from it to the console.

const INPUTS := [8, 16, 32, 48]
## Inputs -> (width, height, depth).
const SIZES := {
	8: Vector3(0.30, 0.10, 0.20), 16: Vector3(0.48, 0.13, 0.30),
	32: Vector3(0.48, 0.27, 0.35), 48: Vector3(0.48, 0.40, 0.40),
}
const COLUMNS := 8
const SOCKET_R := 0.012
const SOCKET_D := 0.008  # how far the sockets stand out of the case


func _init() -> void:
	id = "stage_box"
	name = "Stage box"
	category = "sound"
	subcategory = "Consoles, stage boxes & DI"
	description = "A box of mic inputs on the floor by the kit, with one cable on to the console."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	var options := INPUTS.map(func(n: int) -> Array: return [str(n), "%d inputs" % n])
	params = [
		ParamDef.choice("inputs", "Inputs", options, "16"),
		ParamDef.ref("console", "Console", PackedStringArray(["mixing_console"])),
	]


static func inputs(p: Dictionary) -> int:
	return int(p["inputs"])


func parts_label(p: Dictionary, _display: String) -> String:
	return "%s, %d inputs" % [name, inputs(p)]


func cable_anchor(p: Dictionary) -> Variant:
	var size: Vector3 = SIZES[inputs(p)]
	return Vector3(0, size.y * 0.5, size.z * 0.5)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "StageBox"
	var n := inputs(p)
	var size: Vector3 = SIZES[n]
	var body := Vector3(size.x, size.y, size.z - SOCKET_D)
	var at := Vector3(0, size.y * 0.5, -SOCKET_D * 0.5)
	var shell := Materials.plastic(Color(0.07, 0.08, 0.1), 0.5)
	if Detail.high():
		root.add_child(MeshKit.instance(MeshKit.rounded_box(body, 0.008), shell, MeshKit.at(at)))
	else:
		var box := MeshKit.box(body, shell)
		box.position = at
		root.add_child(box)
	var rows := n / COLUMNS
	var pitch := Vector2((size.x - 0.03) / COLUMNS, size.y / rows)
	var face := size.z * 0.5 - SOCKET_D
	for i in n:
		var x := (i % COLUMNS - (COLUMNS - 1) * 0.5) * pitch.x
		var y := size.y - (i / COLUMNS + 0.5) * pitch.y
		_socket(root, Vector3(x, y, face))
	return root


## One XLR input on the front panel at `at`, facing +Z.
func _socket(root: Node3D, at: Vector3) -> void:
	var n := Node3D.new()
	n.name = "Input"
	n.transform = Socket.frame(at, Vector3.BACK)
	root.add_child(n)
	var metal := Materials.hardware("brushed")
	if not Detail.high():
		var disc := MeshKit.cylinder(SOCKET_R, SOCKET_D, metal, 12)
		disc.position.y = SOCKET_D * 0.5
		n.add_child(disc)
		return
	Detail.tag(n, "xlr")
	var ring := MeshKit.shared("stage_xlr_ring", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0.008, SOCKET_D), Vector2(SOCKET_R - 0.001, SOCKET_D),
			Vector2(SOCKET_R, SOCKET_D - 0.001), Vector2(SOCKET_R, 0.0)]), 20))
	n.add_child(MeshKit.instance(ring, metal))
	var insert := MeshKit.shared("stage_xlr_insert", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, SOCKET_D - 0.002), Vector2(0.008, SOCKET_D - 0.002),
			Vector2(0.008, SOCKET_D)]), 20))
	n.add_child(MeshKit.instance(insert, Materials.rubber()))
