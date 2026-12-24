class_name ClashCymbals
extends PartType
## A matched pair of hand (clash) cymbals with leather pads and strap loops,
## standing on edge in a padded U cradle on their own tripod: faces vertical,
## bells outward, a couple of centimetres apart. A floor piece; origin on the
## floor under the cradle.

const IN := 0.0254
const APART := 0.02
const PAD_D := 3.0 * IN
const SPREAD_CM := 55.0
const TRIPOD_CM := 26.0
const FRAME_R := 0.008
const REST_R := 0.013


func _init() -> void:
	id = "clash_cymbals"
	name = "Clash cymbals"
	category = "cymbals"
	subcategory = "Hand cymbals"
	description = "Pair of hand (crash, marching or concert) cymbals with straps, standing in a padded cradle."
	mounts_on = PackedStringArray(["floor"])
	default_holder = ""
	params = [
		ParamDef.number("size", "Size", "in", 14, 22, 18, 1.0),
		ParamDef.choice("weight", "Weight", Cymbal.WEIGHTS, "medium"),
		ParamDef.number("cradle_height", "Cradle height", "cm", 70, 100, 85),
		ParamDef.choice("finish", "Finish", Materials.CYMBAL_FINISHES, "traditional").in_group("Finish"),
	]


func _cradle_y(p: Dictionary) -> float:
	return Units.to_m(p["cradle_height"], "cm")


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "ClashCymbals"
	var big_r := Units.to_m(p["size"], "in") * 0.5
	var cy := _cradle_y(p)
	var centre_y := cy + big_r
	var prof := CymbalMesh.profile("clash", p["size"], p["weight"])
	var under := CymbalMesh.edge_y(prof).y
	var leather := Materials.plastic(Color(0.24, 0.13, 0.06), 0.75)
	for side in [1.0, -1.0]:
		var holder := Node3D.new()
		holder.name = "Side"
		# Bell axis (local +Y) outward along ±X; the rim's inner face APART/2 from the middle.
		holder.transform = Transform3D(Basis(Vector3.BACK, -side * PI * 0.5), Vector3(side * (APART * 0.5 - under), centre_y, 0))
		root.add_child(holder)
		holder.add_child(CymbalMesh.build("clash", p["size"], p["weight"], p["finish"], {"topper": false}))
		var top := CymbalMesh.top_y(prof)
		var pad := MeshKit.cylinder(PAD_D * 0.5, 0.005, leather, 24)
		pad.position = Vector3(0, top + 0.0025, 0)
		pad.name = "Pad"
		holder.add_child(pad)
		var loop := PackedVector3Array()
		for i in 13:
			var a := PI * i / 12.0
			loop.append(Vector3(0, top + 0.005 + 0.035 * sin(a), 0.03 * cos(a)))
		var strap := MeshKit.instance(MeshKit.tube_path(loop, 0.005, 8), leather)
		strap.name = "Strap"
		holder.add_child(strap)
	_cradle(root, p, cy, big_r)
	return root


## A tripod, a column, and a U frame in the cymbals' plane whose two padded
## rests touch the pair's bottom edge either side of its lowest point.
func _cradle(root: Node3D, p: Dictionary, cy: float, big_r: float) -> void:
	var finish := "chrome"
	var mat := Materials.hardware(finish)
	var foam := Materials.plastic(Color(0.06, 0.06, 0.06), 0.9)
	root.add_child(StandKit.tripod(SPREAD_CM, TRIPOD_CM, finish))
	var bottom := cy - 0.03
	var tubes := StandKit.telescoping((bottom - FRAME_R) * 100.0 - TRIPOD_CM, finish, 2)
	tubes.position = Vector3(0, Units.to_m(TRIPOD_CM, "cm"), 0)
	root.add_child(tubes)
	var centre := Vector2(0.0, cy + big_r)  # (z, y) of the cymbals' centre
	var zc := minf(0.075, big_r * 0.45)
	var rests: Array[Vector2] = []
	for s in [-1.0, 1.0]:
		var touch := Vector2(s * zc, cy + big_r - sqrt(big_r * big_r - zc * zc))
		rests.append(touch - (centre - touch).normalized() * REST_R)
	var pts := PackedVector3Array([
		Vector3(0, rests[0].y + 0.04, rests[0].x - 0.012), Vector3(0, rests[0].y, rests[0].x),
		Vector3(0, bottom, 0),
		Vector3(0, rests[1].y, rests[1].x), Vector3(0, rests[1].y + 0.04, rests[1].x + 0.012)])
	var frame := MeshKit.instance(MeshKit.tube_path(MeshKit.spline(pts, 6), FRAME_R, 10), mat)
	frame.name = "Cradle"
	root.add_child(frame)
	for r in rests:
		var rest := MeshKit.tube(Vector3(-0.07, r.y, r.x), Vector3(0.07, r.y, r.x), REST_R, foam, 16)
		rest.name = "CradlePad"
		root.add_child(rest)


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var top := _cradle_y(p) + Units.to_m(p["size"], "in")
	return [{"id": "pair", "label": "Pair", "limb": "hand", "pos": Vector3(0, top, 0), "normal": Vector3.UP, "ring": 0.02, "radius": Units.to_m(p["size"], "in") * 0.5}]


func parts_label(p: Dictionary, display: String) -> String:
	return "Clash cymbals %s (pair)" % Units.format_param(p["size"], "in", display)
