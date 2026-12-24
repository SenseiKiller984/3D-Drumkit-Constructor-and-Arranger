class_name DiBox
extends PartType
## A DI box on the floor: an electronic sound source goes in at the front
## (+Z) jacks and mic cables leave the back to the stage box or console.
## Stereo is two channels side by side.

const WIDTHS := {"mono": 0.11, "stereo": 0.20}
const HEIGHT := 0.05
const DEPTH := 0.09
const STUD := 0.004  # how far the connectors stand out of the case


func _init() -> void:
	id = "di_box"
	name = "DI box"
	category = "sound"
	subcategory = "Consoles, stage boxes & DI"
	description = "Turns a drum module's or multi-pad's output into a mic-level signal for the stage box or console."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	params = [
		ParamDef.choice("style", "Style", [["mono", "Mono"], ["stereo", "Stereo"]], "mono"),
		ParamDef.ref("source", "Source", PackedStringArray(["drum_module", "multi_pad"])),
	]
	params.append_array(SoundCommon.plug_params())


## Channels it takes: 1 or 2.
static func width(p: Dictionary) -> int:
	return 2 if p["style"] == "stereo" else 1


func parts_label(p: Dictionary, _display: String) -> String:
	return "%s, %s" % [name, p["style"]]


func cable_anchor(_p: Dictionary) -> Variant:
	return Vector3(0, HEIGHT * 0.5, -DEPTH * 0.5)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "DiBox"
	var w: float = WIDTHS[p["style"]]
	var body := Vector3(w, HEIGHT, DEPTH - STUD * 2.0)
	var at := Vector3(0, HEIGHT * 0.5, 0)
	var shell := Materials.plastic(Color(0.12, 0.25, 0.18), 0.45)
	if Detail.high():
		root.add_child(MeshKit.instance(MeshKit.rounded_box(body, 0.004), shell, MeshKit.at(at)))
	else:
		var box := MeshKit.box(body, shell)
		box.position = at
		root.add_child(box)
	var n := width(p)
	for i in n:
		var x := (i - (n - 1) * 0.5) * w / n
		_connector(root, Vector3(x, HEIGHT * 0.5, body.z * 0.5), Vector3.BACK, 0.008, "jack")
		_connector(root, Vector3(x, HEIGHT * 0.5, -body.z * 0.5), Vector3.FORWARD, 0.011, "xlr")
	return root


## A round connector on a face at `at`, facing `out`. High detail: a ring round
## a dark mouth.
func _connector(root: Node3D, at: Vector3, out: Vector3, radius: float, kind: String) -> void:
	var n := Node3D.new()
	n.name = "Connector"
	n.transform = Socket.frame(at, out)
	root.add_child(n)
	var metal := Materials.hardware("chrome")
	if not Detail.high():
		var disc := MeshKit.cylinder(radius, STUD, metal, 12)
		disc.position.y = STUD * 0.5
		n.add_child(disc)
		return
	Detail.tag(n, kind)
	n.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(radius * 0.65, STUD), Vector2(radius - 0.001, STUD),
		Vector2(radius, STUD - 0.001), Vector2(radius, 0.0)]), metal, 20))
	n.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0, STUD * 0.5), Vector2(radius * 0.65, STUD * 0.5),
		Vector2(radius * 0.65, STUD)]), Materials.rubber(), 20))
