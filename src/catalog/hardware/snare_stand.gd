class_name SnareStand
extends PartType
## Snare stand: a low tripod, a tilting basket whose arms hold the bottom hoop
## at `height`.

const BASE_CM := 20.0
const BASKET_RISE := 0.065  # from the tilt joint up to the basket's hoop plane


func _init() -> void:
	id = "snare_stand"
	name = "Snare stand"
	category = "hardware"
	subcategory = "Snare stands"
	description = "Basket stand for a snare, 45–70 cm high, tilting."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("height", "Basket height", "cm", 45, 70, 58),
		ParamDef.number("tilt", "Tilt", "deg", 0, 30, 8),
		ParamDef.number("tilt_direction", "Tilt direction", "deg", -180, 180, 0).mirrored("negate"),
		ParamDef.number("basket", "Basket size", "in", 8, 15, 14),
	]
	params.append_array(HardwareCommon.leg_params(35, 55, 45))
	params.append(HardwareCommon.finish_param())


func _axis(p: Dictionary) -> Vector3:
	return HardwareCommon.tilted_axis(p["tilt"], p["tilt_direction"])


func sockets(p: Dictionary) -> Array[Socket]:
	var h := Units.to_m(p["height"], "cm")
	return [
		Socket.at("basket", Socket.SNARE_BASKET, "Basket", Vector3(0, h, 0), _axis(p)),
		HardwareCommon.main_tube(Units.to_m(BASE_CM, "cm"), h - 0.07),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "SnareStand"
	var finish: String = p.get("hardware", "chrome")
	var h := Units.to_m(p["height"], "cm")
	HardwareCommon.base_and_tubes(root, p, BASE_CM, h - 0.07, 2)
	add_basket(root, Vector3(0, h - BASKET_RISE, 0), _axis(p), float(p["basket"]), finish)
	return root


## The tilt joint at `joint` (a ratchet in High, a ball in Normal) with its
## wing bolt, the rod up to the hub, and a basket for `basket_in` (in) drums
## whose hoop plane is centred BASKET_RISE above the joint, tilted to `axis`.
static func add_basket(root: Node3D, joint: Vector3, axis: Vector3, basket_in: float, finish: String) -> void:
	var hw := Materials.hardware(finish)
	var top := joint + Vector3(0, BASKET_RISE, 0)
	if Detail.high():
		# The basket tilts on a ratchet: two toothed halves across X.
		for sx in [-1.0, 1.0]:
			var half := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.012), Vector2(0.0165, 0.012), Vector2(0.018, 0.0105),
				Vector2(0.018, 0.0012), Vector2(0, 0.0012)]), hw, 40)
			half.transform = Socket.frame(joint, Vector3(sx, 0, 0))
			root.add_child(half)
		var teeth := StandKit.ratchet_teeth(0.018, hw, 24)
		teeth.transform = Socket.frame(joint, Vector3.RIGHT)
		root.add_child(teeth)
	else:
		var ball := MeshKit.sphere(0.018, hw, 12)
		ball.position = joint
		root.add_child(ball)
	root.add_child(StandKit.wing_bolt(finish, joint + Vector3(0.012 if Detail.high() else 0.018, 0, 0), Vector3(1, 0, 0)))
	# Basket, built in its own tilted frame: hub below, three arms up to the hoop plane.
	var basket := Node3D.new()
	basket.transform = Socket.frame(top, axis)
	root.add_child(basket)
	root.add_child(MeshKit.tube(joint, top - axis * 0.04, 0.008, hw, 10))
	var rb := Units.to_m(basket_in, "in") * 0.5
	var hub := Vector3(0, -0.04, 0)
	for i in 3:
		var ang := TAU * i / 3.0 + PI / 3.0
		var dir := Vector3(sin(ang), 0, cos(ang))
		var bend := dir * rb * 0.55 + Vector3(0, -0.03, 0)
		var tip := dir * rb + Vector3(0, -0.012, 0)
		basket.add_child(MeshKit.tube(hub, bend, 0.006, hw, 8))
		basket.add_child(MeshKit.tube(bend, tip, 0.006, hw, 8))
		if Detail.high():
			basket.add_child(_cradle(tip))
			continue
		var cup := MeshKit.cylinder(0.009, 0.014, Materials.rubber(), 10)
		cup.position = tip + Vector3(0, 0.005, 0)
		basket.add_child(cup)
	if Detail.high():
		# The basket hub and the knob that opens and closes the arms.
		var hub_body := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.012), Vector2(0.011, 0.012), Vector2(0.013, 0.008),
			Vector2(0.013, -0.008), Vector2(0.011, -0.012), Vector2(0, -0.012)]), hw, 32)
		hub_body.position = hub
		basket.add_child(hub_body)
		var knob := Node3D.new()
		knob.name = "BasketKnob"
		var body := MeshKit.cylinder(0.0145, 0.012, hw, 40)
		body.position = hub + Vector3(0, -0.019, 0)
		knob.add_child(body)
		for k in 16:
			var a := TAU * k / 16.0
			var ridge := MeshKit.box(Vector3(0.0018, 0.012, 0.0018), hw)
			ridge.position = hub + Vector3(sin(a) * 0.0145, -0.019, cos(a) * 0.0145)
			knob.add_child(Detail.tiny(ridge))
		basket.add_child(Detail.tag(knob, "basket_knob"))


## A rubber cradle on a basket arm's tip: a boot with a raised lip the
## drum's bottom hoop sits against.
static func _cradle(tip: Vector3) -> Node3D:
	var c := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.0125), Vector2(0.0045, 0.0125), Vector2(0.0058, 0.0145),
		Vector2(0.0078, 0.016), Vector2(0.0092, 0.0148), Vector2(0.0095, 0.012), Vector2(0.0095, 0.0025), Vector2(0.0088, 0.0),
		Vector2(0, 0.0)]), Materials.rubber(), 28)
	c.position = tip + Vector3(0, -0.002, 0)
	c.name = "Cradle"
	return Detail.tag(c, "cradle_tip")


func parts_label(_p: Dictionary, _display: String) -> String:
	return name
