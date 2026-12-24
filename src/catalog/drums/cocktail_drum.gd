class_name CocktailDrum
extends PartType
## The drum of a cocktail kit, played standing: a tall drum on three short
## legs, origin on the floor under its centre. Hands play the top head; a
## built-in pedal toward the drummer (+Z) swings a beater up into the bottom
## head. Snare wires lie under the top head, and a holder on the shell's far
## side can carry a cymbal.

const LEG_ROOM := 0.16  # the lowest the bottom head goes: room for the pedal under it
const HOLDER_OUT := 0.03  # how far out from the shell the cymbal holder's rod rises
const LEG_ANGLES := [PI, PI / 3.0, -PI / 3.0]  # one leg away from the drummer, two toward
const BEATER_GAP := 0.01  # between the beater at rest and the bottom head
const BEATER_R := 0.022


func _init() -> void:
	id = "cocktail_drum"
	name = "Cocktail drum"
	category = "drums"
	subcategory = "Specialty"
	description = "The drum of a cocktail kit, played standing: hands on the top head, a built-in pedal beating the bottom head from below, snare wires under the top head. 12–16 in across, 18–28 in tall."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Diameter", "in", 12, 16, 14).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 18, 28, 22).in_group("Size"),
		ParamDef.number("top_height", "Top head height", "cm", 65, 90, 75),
		ParamDef.boolean("snares", "Snare wires under the top head", true),
		ParamDef.boolean("cymbal_holder", "Cymbal holder", false).in_group("Cymbal holder"),
		ParamDef.number("cymbal_height", "Cymbal height above the top head", "cm", 15, 45, 30).in_group("Cymbal holder"),
	]
	params.append_array(DrumCommon.finish_params("coated", "clear"))


func _radius(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


## Top head height in metres, raised when the drum is too tall to leave room
## for the pedal under it.
func top_y(p: Dictionary) -> float:
	return maxf(Units.to_m(p["top_height"], "cm"), Units.to_m(p["depth"], "in") + LEG_ROOM)


func bottom_y(p: Dictionary) -> float:
	return top_y(p) - Units.to_m(p["depth"], "in")


## Where the foot presses the pedal's footboard.
func pedal_point(p: Dictionary) -> Vector3:
	return Vector3(0, 0.045, _radius(p) + 0.11)


func _knuckle(p: Dictionary) -> Vector3:
	return Vector3(0, top_y(p) + Units.to_m(p["cymbal_height"], "cm"), -(_radius(p) + HOLDER_OUT))


func sockets(p: Dictionary) -> Array[Socket]:
	var out := DrumCommon.hoop_sockets(strike_points(p))
	if p.get("cymbal_holder", false):
		out.append(Socket.at("cymbal", Socket.CYMBAL_POST, "Cymbal holder", HardwareCommon.tilter_top(_knuckle(p), Vector3.UP), Vector3.UP))
	return out


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CocktailDrum"
	var r := _radius(p)
	var h := Units.to_m(p["depth"], "in")
	var top := top_y(p)
	var bottom := top - h
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var shell := DrumShell.build(p["diameter"], p["depth"], DrumCommon.shell_opts(p))
	shell.position = Vector3(0, top - h * 0.5, 0)
	root.add_child(shell)
	for ang in LEG_ANGLES:
		FloorTom.add_leg(root, r, ang, bottom + 0.09, hw)
	_pedal(root, r, bottom, finish, hw)
	if p.get("snares", true):
		_snares(root, r, top, hw)
	if p.get("cymbal_holder", false):
		_holder(root, p, r, top, finish, hw)
	return root


## The built-in pedal: a base plate, a footboard rising toward its toe under
## the drum's front, a frame post to the axle (braced to the bottom hoop), a
## pull rod from the toe, and the beater pointing up at the bottom head.
func _pedal(root: Node3D, r: float, bottom: float, finish: String, hw: Material) -> void:
	var post_z := r * 0.5
	var toe := Vector3(0, 0.065, post_z + 0.03)
	var heel := Vector3(0, 0.025, r + 0.2)
	var axle := Vector3(0, bottom - 0.1, post_z)
	var plate := MeshKit.box(Vector3(0.11, 0.006, heel.z - post_z + 0.06), hw)
	plate.position = Vector3(0, 0.003, (heel.z + post_z - 0.04) * 0.5 + 0.01)
	root.add_child(plate)
	var along := (heel - toe).normalized()
	var board_xf := Transform3D(Basis(Vector3.RIGHT, along.cross(Vector3.RIGHT), along), (toe + heel) * 0.5)
	if Detail.high():
		root.add_child(PedalKit.footboard(board_xf, Vector2(0.085, toe.distance_to(heel)), finish))
		root.add_child(PedalKit.heel_hinge(heel + Vector3(0, -0.006, 0.004), 0.085, finish))
		root.add_child(PedalKit.spring(Vector3(0.04, 0.012, post_z), Vector3(0.04, axle.y, post_z), finish))
	else:
		var board := MeshKit.box(Vector3(0.085, 0.008, toe.distance_to(heel)), Materials.plastic(Color(0.08, 0.08, 0.09), 0.6))
		board.transform = board_xf
		root.add_child(board)
	root.add_child(MeshKit.tube(Vector3(0, 0.006, post_z), axle, 0.009, hw, 12))
	root.add_child(MeshKit.tube(axle, Vector3(0, bottom - 0.012, r + 0.002), 0.006, hw, 10))
	root.add_child(MeshKit.tube(axle - Vector3(0.03, 0, 0), axle + Vector3(0.03, 0, 0), 0.008, hw, 12))
	root.add_child(MeshKit.tube(toe, axle + Vector3(0, -0.015, 0.02), 0.003, hw, 8))
	var beater := Node3D.new()
	beater.name = "Beater"
	var head_top := Vector3(0, bottom - BEATER_GAP, r * 0.3)
	if Detail.high():
		var base := head_top - Vector3(0, 0.04, 0)
		beater.add_child(MeshKit.tube(axle - Vector3(0.012, 0, 0), axle + Vector3(0.012, 0, 0), 0.0105, hw, 20))
		beater.add_child(StandKit.key_bolt(axle + Vector3(0, 0, 0.0105), Vector3(0, 0, 1), finish))
		beater.add_child(MeshKit.tube(axle, base - Vector3(0, 0.007, 0), 0.004, hw, 12))
		beater.add_child(MeshKit.tube(base - Vector3(0, 0.007, 0), base, 0.0065, hw, 16))
		var head := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.04), Vector2(0.02, 0.04), Vector2(0.0236, 0.039),
			Vector2(0.0248, 0.0365), Vector2(0.025, 0.033), Vector2(0.025, 0.007), Vector2(0.0248, 0.0035), Vector2(0.0236, 0.001),
			Vector2(0.02, 0.0), Vector2(0, 0.0)]), Pbr.felt(PedalKit.BEATER_COLOURS["felt"]), 40)
		head.position = base
		head.name = "BeaterHead"
		beater.add_child(Detail.tag(head, "beater_head"))
	else:
		var centre := head_top - Vector3(0, BEATER_R, 0)
		beater.add_child(MeshKit.tube(axle, centre, 0.004, hw, 8))
		var head := MeshKit.sphere(BEATER_R, Materials.felt(), 14)
		head.position = centre
		beater.add_child(head)
	root.add_child(beater)


## The throw-off on the shell at +X and the wires just under the top head.
func _snares(root: Node3D, r: float, top: float, hw: Material) -> void:
	var dir := Vector3(1, 0, 0)
	var face := Basis(Vector3.UP, atan2(dir.x, dir.z))
	var at := top - 0.07
	var strainer := Node3D.new()
	strainer.name = "Strainer"
	var wires := Node3D.new()
	wires.name = "SnareWires"
	if Detail.high():
		var body := MeshKit.box(Vector3(0.024, 0.04, 0.012), hw)
		body.transform = Transform3D(face, dir * (r + 0.0055) + Vector3(0, at, 0))
		strainer.add_child(body)
		var lever := MeshKit.box(Vector3(0.0055, 0.036, 0.004), hw)
		lever.transform = Transform3D(face * Basis(Vector3.RIGHT, -0.12), dir * (r + 0.0145) + Vector3(0, at, 0))
		strainer.add_child(Detail.tag(lever, "strainer_lever"))
		var knob := MeshKit.cylinder(0.0065, 0.009, hw, 20)
		knob.position = dir * (r + 0.0055) + Vector3(0, at + 0.0245, 0)
		strainer.add_child(Detail.tag(knob, "tension_knob"))
		var length := r * 1.45
		var wire_mesh := MeshKit.rod_mesh(length, 0.0006, 8)
		var coil := Pbr.threaded("brushed")
		for k in 20:
			var mid := Vector3(0, top - 0.0035, -0.035 + (k + 0.5) * 0.0035)
			var wire := MeshKit.along(wire_mesh, mid - dir * length * 0.5, mid + dir * length * 0.5, coil)
			wires.add_child(Detail.tiny(Detail.tag(wire, "snare_wire")))
	else:
		var body := MeshKit.box(Vector3(0.03, 0.05, 0.02), hw)
		body.transform = Transform3D(face, dir * (r + 0.012) + Vector3(0, at, 0))
		strainer.add_child(body)
		var band := MeshKit.box(Vector3(r * 1.7, 0.0015, 0.075), Materials.hardware("brushed"))
		band.position = Vector3(0, top - 0.004, 0)
		wires.add_child(band)
	root.add_child(strainer)
	root.add_child(wires)


## The cymbal holder on the shell's far side (-Z): a bracket, a rod out and up
## to the knuckle, and a tilter there.
func _holder(root: Node3D, p: Dictionary, r: float, top: float, finish: String, hw: Material) -> void:
	var holder := Node3D.new()
	holder.name = "CymbalHolder"
	var at := top - 0.1
	var bracket := MeshKit.box(Vector3(0.04, 0.05, 0.02), hw)
	bracket.position = Vector3(0, at, -(r + 0.01))
	holder.add_child(bracket)
	var elbow := Vector3(0, at, -(r + HOLDER_OUT))
	holder.add_child(MeshKit.tube(Vector3(0, at, -(r + 0.02)), elbow, 0.0085, hw, 10))
	holder.add_child(MeshKit.tube(elbow, _knuckle(p), 0.0085, hw, 10))
	if Detail.high():
		holder.add_child(StandKit.memory_lock(elbow + Vector3(0, 0.03, 0), Vector3.UP, 0.0085, finish))
	HardwareCommon.add_tilter(holder, _knuckle(p), Vector3.UP, finish)
	root.add_child(holder)


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [
		DrumCommon.strike("top", "Top head", Vector3(0, top_y(p), 0), Vector3.UP, _radius(p) * 0.3, "hand", _radius(p)),
		DrumCommon.strike("pedal", "Pedal", pedal_point(p), Vector3.UP, 0.0, "foot"),
	]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Cocktail drum", p, display)
