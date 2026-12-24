class_name Microphone
extends PartType
## The microphones from one class with a config per type. A mic's origin is the
## point it is held by: its stand or rim clip's point, or for the clip-on the
## spot on the drum's hoop. Clip-held mics lie along +Y, tail below the origin,
## and their Tilt turns them in the clip about local X. The large-diaphragm
## condenser is side-address: its body stands behind the origin, along +Z, and
## hears from that side. The clip-on carries its own arm and Tilt aims its head.
##
## Each mic is a "Body" node (the mic itself, axis along its own +Y) plus
## whatever holds it.

const CONFIGS := {
	"kick_mic": {
		"holder": "short_boom_mic_stand",
		"name": "Kick drum mic", "description": "Large dynamic mic for the bass drum, held in a stand's mic clip.",
	},
	"instrument_mic": {
		"holder": "boom_mic_stand",
		"name": "Instrument mic", "description": "Dynamic mic for snares, toms and amps, in a mic clip or rim clip.",
	},
	"clip_on_drum_mic": {
		"name": "Clip-on drum mic", "description": "Small dynamic mic with its own arm, clipped straight onto a drum's hoop.",
	},
	"vocal_mic": {
		"holder": "round_base_mic_stand",
		"name": "Vocal mic", "description": "Hand-held style dynamic mic with a ball grille, in a mic clip.",
	},
	"pencil_condenser": {
		"holder": "boom_mic_stand",
		"name": "Pencil condenser", "description": "Slim condenser mic for hi-hats, cymbals and overheads, in a mic clip or rim clip.",
	},
	"large_diaphragm_condenser": {
		"holder": "boom_mic_stand",
		"name": "Large-diaphragm condenser", "description": "Side-address condenser mic in a shock mount, for overheads, rooms and vocals.",
	},
}

# Clip-held end-address mics: metres below and above the clip point.
const KICK_TAIL := 0.06
const KICK_TIP := 0.09
const INSTRUMENT_TAIL := 0.06
const INSTRUMENT_TIP := 0.097
const VOCAL_TAIL := 0.065
const VOCAL_TIP := 0.097
const VOCAL_BALL := 0.0255
const PENCIL_R := 0.0105
const PENCIL_HELD := 0.4  # of its length, from the tail to the clip

const LDC_R := 0.028
const LDC_HALF := 0.1
const LDC_OFF := 0.06  # body's axis behind the shock mount's swivel
const MOUNT_R := 0.05

const CLIP_ON_R := 0.0175
const CLIP_ON_HALF := 0.0275
const CLIP_ON_HEAD := Vector3(0, 0.05, 0.03)  # head's centre from the hoop point
const CLIP_ON_ARM := 0.1


func _init(type_id: String = "instrument_mic") -> void:
	var config: Dictionary = CONFIGS[type_id]
	id = type_id
	name = config["name"]
	category = "sound"
	subcategory = "Microphones"
	description = config["description"]
	default_holder = config.get("holder", "")
	mounts_on = PackedStringArray([Socket.HOOP if _clip_on() else Socket.MIC_CLIP])
	params = []
	if _clip_on():
		params.append(ParamDef.number("tilt", "Tilt", "deg", 0, 90, 30))
	else:
		params.append(ParamDef.number("tilt", "Tilt", "deg", -90, 90, 0))
	if id == "pencil_condenser":
		params.append(ParamDef.number("length", "Length", "cm", 12, 21.5, 16).in_group("Size"))
	params.append_array(SoundCommon.plug_params())


static func is_mic(type_id: String) -> bool:
	return CONFIGS.has(type_id) or type_id == "sub_kick"


func _clip_on() -> bool:
	return id == "clip_on_drum_mic"


func _side_address() -> bool:
	return id == "large_diaphragm_condenser"


## Turned about the clip point. The side-address mic takes a quarter turn
## back as well, so that at Tilt 0 its front, too, points along the clip's axis.
func mount_offset(p: Dictionary) -> Transform3D:
	if _clip_on():
		return Transform3D.IDENTITY
	var tilt := float(p["tilt"]) - (90.0 if _side_address() else 0.0)
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tilt)), Vector3.ZERO)


## Where the mic picks up from and which way it faces, in its own space:
## {"pos": Vector3, "dir": Vector3 (unit)}.
func front(p: Dictionary) -> Dictionary:
	if _clip_on():
		var dir := _clip_on_dir(p)
		return {"pos": CLIP_ON_HEAD + dir * CLIP_ON_HALF, "dir": dir}
	if _side_address():
		return {"pos": Vector3(0, 0, LDC_OFF + LDC_R), "dir": Vector3.BACK}
	return {"pos": Vector3(0, _ends(p).y, 0), "dir": Vector3.UP}


func cable_anchor(p: Dictionary) -> Variant:
	if _clip_on():
		return _clip_on_tail(p)
	if _side_address():
		return Vector3(0, -LDC_HALF, LDC_OFF)
	return Vector3(0, -_ends(p).x, 0)


## An end-address mic's (tail below, tip above) the clip point.
func _ends(p: Dictionary) -> Vector2:
	match id:
		"kick_mic":
			return Vector2(KICK_TAIL, KICK_TIP)
		"vocal_mic":
			return Vector2(VOCAL_TAIL, VOCAL_TIP)
		"pencil_condenser":
			var length := maxf(Units.to_m(p["length"], "cm"), 0.06)
			return Vector2(length * PENCIL_HELD, length * (1.0 - PENCIL_HELD))
	return Vector2(INSTRUMENT_TAIL, INSTRUMENT_TIP)


func _clip_on_dir(p: Dictionary) -> Vector3:
	var a := deg_to_rad(float(p["tilt"]))
	return Vector3(0, -sin(a), -cos(a))


func _clip_on_tail(p: Dictionary) -> Vector3:
	return CLIP_ON_HEAD - _clip_on_dir(p) * CLIP_ON_HALF


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Microphone"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	match id:
		"kick_mic":
			_kick(body)
			_clip(root, 0.019)
		"instrument_mic":
			_instrument(body)
			_clip(root, 0.0155)
		"vocal_mic":
			_vocal(body)
			_clip(root, 0.018)
		"pencil_condenser":
			_pencil(body, p)
			_clip(root, 0.0145)
		"large_diaphragm_condenser":
			body.position = Vector3(0, 0, LDC_OFF)
			_large_diaphragm(body)
			_shock_mount(root)
		"clip_on_drum_mic":
			var dir := _clip_on_dir(p)
			body.transform = Socket.frame(CLIP_ON_HEAD, dir)
			_clip_on_body(body)
			_clip_on_arm(root, p)
	return root


## A solid of revolution along +Y from (radius, y) points, top first.
static func _turned(to: Node3D, profile: PackedVector2Array, mat: Material) -> void:
	to.add_child(MeshKit.lathe_instance(profile, mat, 24))


static func _kick(body: Node3D) -> void:
	var shell := Materials.hardware("black")
	# The connector barrel and neck, then the big head.
	_turned(body, PackedVector2Array([Vector2(0, 0.03), Vector2(0.03, 0.03), Vector2(0.015, 0.012),
		Vector2(0.015, -KICK_TAIL), Vector2(0, -KICK_TAIL)]), shell)
	_turned(body, PackedVector2Array([Vector2(0, KICK_TIP), Vector2(0.032, 0.088), Vector2(0.0475, 0.074),
		Vector2(0.0475, 0.042), Vector2(0.03, 0.03), Vector2(0, 0.03)]), shell)
	var face := MeshKit.cylinder(0.031, 0.001, Materials.hardware("brushed"), 24)
	face.position.y = KICK_TIP - 0.0008
	body.add_child(face)
	if Detail.high():
		_grille_rings(body, [[0.0475, 0.048], [0.0475, 0.058], [0.0475, 0.068]])
		_xlr(body, -KICK_TAIL, 0.011)


static func _instrument(body: Node3D) -> void:
	_turned(body, PackedVector2Array([Vector2(0, 0.06), Vector2(0.0125, 0.06), Vector2(0.0115, -0.01),
		Vector2(0.0105, -INSTRUMENT_TAIL), Vector2(0, -INSTRUMENT_TAIL)]), Materials.hardware("black"))
	_turned(body, PackedVector2Array([Vector2(0, INSTRUMENT_TIP), Vector2(0.0145, INSTRUMENT_TIP), Vector2(0.016, 0.0945),
		Vector2(0.016, 0.066), Vector2(0.0125, 0.06), Vector2(0, 0.06)]), Materials.hardware("brushed"))
	if Detail.high():
		_grille_rings(body, [[0.016, 0.07], [0.016, 0.079], [0.016, 0.088]])
		_xlr(body, -INSTRUMENT_TAIL, 0.0095)


static func _vocal(body: Node3D) -> void:
	_turned(body, PackedVector2Array([Vector2(0, 0.05), Vector2(0.018, 0.05), Vector2(0.0115, -VOCAL_TAIL),
		Vector2(0, -VOCAL_TAIL)]), Materials.plastic(Color(0.05, 0.05, 0.055), 0.45))
	var centre := VOCAL_TIP - VOCAL_BALL
	var ball := MeshKit.sphere(VOCAL_BALL, Materials.hardware("brushed"), 24)
	ball.position.y = centre
	body.add_child(ball)
	if Detail.high():
		var rings := []
		for lat in [-40.0, -20.0, 0.0, 20.0, 40.0, 60.0]:
			var a := deg_to_rad(lat)
			rings.append([VOCAL_BALL * cos(a), centre + VOCAL_BALL * sin(a)])
		_grille_rings(body, rings)
		_xlr(body, -VOCAL_TAIL, 0.0095)


func _pencil(body: Node3D, p: Dictionary) -> void:
	var ends := _ends(p)
	var capsule := ends.y - 0.024
	_turned(body, PackedVector2Array([Vector2(0, capsule), Vector2(PENCIL_R, capsule), Vector2(PENCIL_R, -ends.x),
		Vector2(0, -ends.x)]), Materials.hardware("black"))
	_turned(body, PackedVector2Array([Vector2(0, ends.y), Vector2(PENCIL_R - 0.001, ends.y), Vector2(PENCIL_R, ends.y - 0.002),
		Vector2(PENCIL_R, capsule), Vector2(0, capsule)]), Materials.hardware("brushed"))
	if Detail.high():
		_grille_rings(body, [[PENCIL_R, ends.y - 0.018], [PENCIL_R, ends.y - 0.012], [PENCIL_R, ends.y - 0.006]])
		_xlr(body, -ends.x, 0.0085)


static func _large_diaphragm(body: Node3D) -> void:
	_turned(body, PackedVector2Array([Vector2(0, 0.0), Vector2(LDC_R, 0.0), Vector2(LDC_R, -0.092),
		Vector2(0.022, -LDC_HALF), Vector2(0, -LDC_HALF)]), Materials.hardware("black"))
	_turned(body, PackedVector2Array([Vector2(0, LDC_HALF), Vector2(0.018, 0.098), Vector2(LDC_R, 0.082),
		Vector2(LDC_R, 0.0), Vector2(0, 0.0)]), Materials.hardware("brushed"))
	if Detail.high():
		_grille_rings(body, [[LDC_R, 0.016], [LDC_R, 0.033], [LDC_R, 0.05], [LDC_R, 0.067], [LDC_R, 0.081]])
		_xlr(body, -LDC_HALF, 0.012)


## The cradle round the body's lower half, hung on elastics, with a stud back
## to the swivel at the origin.
static func _shock_mount(root: Node3D) -> void:
	var mount := Node3D.new()
	mount.name = "Mount"
	root.add_child(mount)
	var mat := Materials.hardware("black")
	var elastic := Materials.rubber()
	var centre := Vector3(0, 0, LDC_OFF)
	const WIRE := 0.0035
	var ring_r := MOUNT_R - WIRE
	for y in [-0.07, -0.02]:
		var ring := MeshKit.ring(ring_r, WIRE, mat, 40)
		ring.position = centre + Vector3(0, y, 0)
		mount.add_child(ring)
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var d := Vector3(sin(a), 0, cos(a))
		mount.add_child(MeshKit.tube(centre + d * ring_r + Vector3(0, -0.07, 0), centre + d * ring_r + Vector3(0, -0.02, 0), 0.0025, mat, 8))
		for y in [-0.07, -0.02]:
			mount.add_child(MeshKit.tube(centre + d * ring_r + Vector3(0, y, 0), centre + d * LDC_R + Vector3(0, -0.045, 0), 0.0015, elastic, 6))
	var back := centre + Vector3(0, -0.02, -ring_r)
	mount.add_child(MeshKit.tube(Vector3.ZERO, back, 0.005, mat, 10))
	if Detail.high():
		_thumb_screw(mount, Vector3(0.004, 0, 0.002))


## The mic clip's sleeve round a body at the origin.
static func _clip(root: Node3D, radius: float) -> void:
	var mat := Materials.plastic(Color(0.04, 0.04, 0.045), 0.55)
	root.add_child(MeshKit.cylinder(radius, 0.028, mat, 20))
	if Detail.high():
		_thumb_screw(root, Vector3(radius - 0.001, 0, 0))


static func _clip_on_body(body: Node3D) -> void:
	_turned(body, PackedVector2Array([Vector2(0, 0.008), Vector2(CLIP_ON_R - 0.002, 0.008), Vector2(CLIP_ON_R - 0.002, -0.022),
		Vector2(0.01, -CLIP_ON_HALF), Vector2(0, -CLIP_ON_HALF)]), Materials.hardware("black"))
	_turned(body, PackedVector2Array([Vector2(0, CLIP_ON_HALF), Vector2(CLIP_ON_R - 0.002, CLIP_ON_HALF),
		Vector2(CLIP_ON_R, CLIP_ON_HALF - 0.003), Vector2(CLIP_ON_R, 0.008), Vector2(0, 0.008)]), Materials.hardware("brushed"))
	if Detail.high():
		_grille_rings(body, [[CLIP_ON_R, 0.012], [CLIP_ON_R, 0.018], [CLIP_ON_R, 0.023]])
		_xlr(body, -CLIP_ON_HALF, 0.008)


## The jaw on the hoop and the gooseneck from it to the mic's tail, bowed out
## away from the drum so that it is CLIP_ON_ARM long at every Tilt.
func _clip_on_arm(root: Node3D, p: Dictionary) -> void:
	var mat := Materials.hardware("black")
	var jaw := MeshKit.box(Vector3(0.022, 0.022, 0.018), Materials.plastic(Color(0.04, 0.04, 0.045), 0.55))
	jaw.position = Vector3(0, -0.004, 0)
	root.add_child(jaw)
	var tail := _clip_on_tail(p)
	var span := tail.length()
	var to := tail / span
	var bow := sqrt(maxf(pow(CLIP_ON_ARM * 0.5, 2) - pow(span * 0.5, 2), 0.0))
	var elbow := tail * 0.5 + Vector3(0, -to.z, to.y) * bow
	var arm := Node3D.new()
	arm.name = "Arm"
	root.add_child(arm)
	arm.add_child(MeshKit.tube(Vector3.ZERO, elbow, 0.0032, mat, 8))
	arm.add_child(MeshKit.tube(elbow, tail, 0.0032, mat, 8))
	if Detail.high():
		_thumb_screw(root, Vector3(0.01, -0.006, 0))


## High detail: the grille's wires, as rings of [radius, y] round the body.
static func _grille_rings(body: Node3D, rings: Array) -> void:
	var grille := Node3D.new()
	grille.name = "Grille"
	var mat := Materials.hardware("chrome")
	for r in rings:
		var ring := MeshKit.ring(float(r[0]) - 0.0002, 0.0005, mat, 32)
		ring.position.y = r[1]
		grille.add_child(ring)
	body.add_child(Detail.tag(grille, "mic_grille"))


## High detail: the XLR socket's ring and dark insert in the tail at height `y`.
static func _xlr(body: Node3D, y: float, radius: float) -> void:
	var n := Node3D.new()
	n.name = "Socket"
	n.position.y = y
	var ring := MeshKit.ring(radius - 0.0012, 0.0012, Materials.hardware("chrome"), 24)
	ring.position.y = 0.0006
	n.add_child(ring)
	var insert := MeshKit.cylinder(radius - 0.0025, 0.001, Materials.rubber(), 16)
	n.add_child(insert)
	body.add_child(Detail.tag(n, "xlr"))


## High detail: a clip's thumb screw, pointing along +X from `at`.
static func _thumb_screw(to: Node3D, at: Vector3) -> void:
	var n := Node3D.new()
	n.name = "ThumbScrew"
	var mat := Materials.hardware("chrome")
	n.add_child(MeshKit.tube(at, at + Vector3(0.008, 0, 0), 0.0022, mat, 10))
	n.add_child(MeshKit.tube(at + Vector3(0.007, 0, 0), at + Vector3(0.011, 0, 0), 0.0055, mat, 12))
	to.add_child(Detail.tiny(Detail.tag(n, "thumb_screw")))
