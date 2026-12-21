class_name Bodhran
extends PartType
## The bodhrán: an Irish frame drum, a goatskin head tacked over a deep
## wooden rim with an optional cross-bar inside. Hung on a tom post by a side
## bracket like the frame drum. Centred on the origin, head up (+Y).

const WALL := 0.008  # the rim's wall
const WRAP := 0.02  # the skin wraps this far down the rim's outside
const TACK_DROP := 0.012  # the tacks sit this far below the head
const TACK_HEAD := 0.003
const BAR := Vector3(0.0, 0.018, 0.012)  # the cross-bar's height and width (length from the rim)
const BAR_UP := 0.02  # the cross-bar's centre above the rim's open edge
const BAR_GAP := 0.001  # the cross-bar stops this short of the rim each end
const EDGE := 0.002  # the rim's rounded edge in High


func _init() -> void:
	id = "bodhran"
	name = "Bodhrán"
	category = "drums"
	subcategory = "World drums"
	description = "Irish frame drum (bodhran): goatskin head tacked over a deep wooden rim, with an optional cross-bar inside. Sizes 14–20 in, 3.5–5.5 in deep."
	mounts_on = PackedStringArray([Socket.TOM_POST])
	default_holder = "tom_stand"
	params = [
		ParamDef.number("diameter", "Diameter", "in", 14, 20, 18).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 3.5, 5.5, 4.5).in_group("Size"),
		ParamDef.boolean("cross_bar", "Cross-bar inside", true),
	]
	params.append_array(WorldCommon.skin_heads(DrumCommon.single_head_params("wood_natural", "coated", "#a0703c")))


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func _h(p: Dictionary) -> float:
	return Units.to_m(p["depth"], "in")


func mount_offset(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(), -DrumCommon.side_rod_end(_r(p), _h(p)))


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [DrumCommon.batter_strike(Vector3(0, _h(p) * 0.5, 0), _r(p))]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Bodhrán", p, display)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Bodhran"
	var r := _r(p)
	var h := _h(p)
	var top := h * 0.5
	var high := Detail.high()
	var wood := Materials.drum(p.get("finish", "wood_natural"), DrumCommon.color_of(p))
	var skin := Materials.head(p.get("top_head", "skin"))
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var rim_profile := MeshKit.rounded_outline(r - WALL, r, -top, top, EDGE) if high \
		else PackedVector2Array([Vector2(r, top), Vector2(r, -top), Vector2(r - WALL, -top), Vector2(r - WALL, top), Vector2(r, top)])
	var rim := MeshKit.lathe_instance(rim_profile, wood, 48, "length")
	rim.name = "Rim"
	root.add_child(rim)
	if high:
		var ri := r - WALL - 0.0003
		var inside := MeshKit.lathe_instance(PackedVector2Array([Vector2(ri, -top + EDGE), Vector2(ri, top - EDGE)]), Pbr.surface("shell_interior"), 48, "length")
		inside.name = "RimInside"
		root.add_child(inside)
	# The skin: flat across the top, then over the edge and down the outside.
	var y := top + 0.001
	var head := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, y), Vector2(r - EDGE, y)]), skin, 48)
	head.name = "TopHead"
	root.add_child(head)
	var wrap := PackedVector2Array()
	for i in 4:
		var a := PI * 0.5 * (1.0 - float(i) / 3.0)
		wrap.append(Vector2(r - EDGE, top - EDGE) + Vector2(cos(a), sin(a)) * (EDGE + 0.001))
	wrap.append(Vector2(r + 0.001, top - WRAP))
	var wrapped := MeshKit.lathe_instance(wrap, skin, 48, "length")
	wrapped.name = "HeadWrap"
	root.add_child(wrapped)
	var tacks := MeshKit.instance(TackRing.mesh(r + 0.001, 1, TACK_HEAD), Materials.hardware("brushed"), MeshKit.at(Vector3(0, top - TACK_DROP, 0)))
	tacks.name = "Tacks"
	root.add_child(tacks)
	if p.get("cross_bar", true):
		var size := Vector3(2.0 * (r - WALL - BAR_GAP), BAR.y, BAR.z)
		var bar := MeshKit.instance(MeshKit.rounded_box(size, 0.003), wood) if high else MeshKit.box(size, wood)
		bar.position = Vector3(0, -top + BAR_UP, 0)
		bar.name = "CrossBar"
		root.add_child(bar)
	DrumCommon.add_side_mount(root, r, DrumCommon.side_rod_end(r, h), hw)
	return root
