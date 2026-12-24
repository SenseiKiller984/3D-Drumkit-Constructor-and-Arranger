class_name NagadoDaiko
extends PartType
## The nagado-daiko (chu daiko): a Japanese taiko carved from one log, a
## bulging barrel with skin heads tacked on at both ends and two iron ring
## handles, on a slanted (naname) or low flat (beta) wooden stand. A floor
## piece: the origin is on the floor under the barrel's middle; the played
## head faces the player (+Z).

const LENGTH := 1.15  # the barrel's length, × the head diameter
const BELLY := 1.22  # the barrel's widest diameter, × the head diameter
const WALL := 0.025
const HEAD_OUT := 0.002  # the head and its skirt stand this far off the wood
const SKIRT := 0.03  # the head's skirt down the barrel (one row of tacks)
const EDGE := 0.004  # the head's rounded edge over the barrel's rim in High
const TACK_IN := 0.025  # the first row of tacks, from the barrel's end
const TACK_HEAD := 0.006
const TWO_ROWS_FROM := 24.0  # heads this size (in) and up get two rows of tacks
const HANDLE_R := 0.035
const HANDLE_TUBE := 0.006
const STANDS := [["naname", "Slanted (naname)"], ["beta", "Low flat (beta)"]]


func _init() -> void:
	id = "nagado_daiko"
	name = "Nagado-daiko"
	category = "drums"
	subcategory = "World drums"
	description = "Japanese taiko (chu daiko) carved from one log: a bulging barrel, cowhide heads tacked on with rows of tacks and two iron ring handles, on a slanted (naname) or low flat (beta) stand. Heads 12–36 in."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Head diameter", "in", 12, 36, 18).in_group("Size"),
		ParamDef.choice("stand", "Stand", STANDS, "naname"),
	]
	params.append_array(WorldCommon.skin_heads(DrumCommon.single_head_params("wood_natural", "coated", "#a0703c")))


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func _stand(p: Dictionary) -> String:
	return str(p.get("stand", "naname"))


## The barrel's length, metres.
func length_m(p: Dictionary) -> float:
	return LENGTH * 2.0 * _r(p)


## The barrel's widest radius, at its middle.
func belly_r(p: Dictionary) -> float:
	return BELLY * _r(p)


## The barrel's outside radius at axis position s (0 = middle, ±L/2 = heads).
func radius_at(p: Dictionary, s: float) -> float:
	var r := _r(p)
	var u := 2.0 * s / length_m(p)
	return r + (belly_r(p) - r) * (1.0 - u * u)


## dR/ds: how fast the barrel swells or narrows at axis position s.
func slope_at(p: Dictionary, s: float) -> float:
	var length := length_m(p)
	return (belly_r(p) - _r(p)) * (-8.0 * s / (length * length))


## The barrel's middle, on the axis: x = z = 0, high enough that its lowest
## point sits at the stand's NANAME_LOW or BETA_LOW.
func centre(p: Dictionary) -> Vector3:
	var stand := _stand(p)
	var e := deg_to_rad(TaikoStand.elevation(stand))
	var length := length_m(p)
	var lowest := INF
	for k in 33:
		var s := -length * 0.5 + float(k) * length / 32.0
		lowest = minf(lowest, s * sin(e) - radius_at(p, s) * cos(e))
	return Vector3(0, TaikoStand.low(stand) - lowest, 0)


## Rows of tacks round each head.
func rows(p: Dictionary) -> int:
	return 2 if float(p["diameter"]) >= TWO_ROWS_FROM else 1


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var axis := TaikoStand.axis(_stand(p))
	return [DrumCommon.strike("head", "Head", centre(p) + axis * length_m(p) * 0.5, axis, _r(p) * 0.3, "hand", _r(p))]


func parts_label(p: Dictionary, display: String) -> String:
	var on := "a low flat stand" if _stand(p) == "beta" else "a slanted stand"
	return "Nagado-daiko %s on %s" % [Units.format_param(float(p["diameter"]), "in", display), on]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "NagadoDaiko"
	var stand := _stand(p)
	var length := length_m(p)
	var c := centre(p)
	var high := Detail.high()
	var drum := Node3D.new()
	drum.name = "Drum"
	drum.transform = Transform3D(TaikoStand.basis(stand), c)
	root.add_child(drum)
	_barrel(drum, p, length, high)
	var skin := Materials.head(p.get("top_head", "skin"))
	var head_mesh := _head_mesh(p, length, high)
	var ring_y := length * 0.5 - TACK_IN
	var ring_r := radius_at(p, ring_y) + HEAD_OUT
	var flare := radius_at(p, ring_y - TackRing.ROW_GAP) - radius_at(p, ring_y) if rows(p) > 1 else 0.0
	var tacks := TackRing.mesh(ring_r, rows(p), TACK_HEAD, flare)
	for end in [["Front", "FrontHead", Basis()], ["Back", "BackHead", Basis(Vector3.RIGHT, PI)]]:
		var e := Node3D.new()
		e.name = end[0]
		e.transform = Transform3D(end[2], Vector3.ZERO)
		var h := MeshKit.instance(head_mesh, skin)
		h.name = end[1]
		e.add_child(h)
		var t := MeshKit.instance(tacks, WorldCommon.iron(), MeshKit.at(Vector3(0, ring_y, 0)))
		t.name = "Tacks"
		e.add_child(t)
		drum.add_child(e)
	var down := TaikoStand.basis(stand).inverse() * Vector3.DOWN
	for i in 2:
		drum.add_child(_handle(belly_r(p), 1.0 if i == 0 else -1.0, down, high, "Handle%d" % (i + 1)))
	var contact: Array[float] = [radius_at(p, -TaikoStand.CRADLE_AT * length), radius_at(p, TaikoStand.CRADLE_AT * length)]
	var slope: Array[float] = [slope_at(p, -TaikoStand.CRADLE_AT * length), slope_at(p, TaikoStand.CRADLE_AT * length)]
	root.add_child(TaikoStand.build(stand, length, contact, c, slope))
	return root


## The barrel along +Y, its ends at ±L/2, with a WALL-thick wall.
func _barrel(drum: Node3D, p: Dictionary, length: float, high: bool) -> void:
	var n := 32 if high else 16
	var prof := PackedVector2Array()
	for k in n + 1:
		var s := length * 0.5 - float(k) * length / float(n)
		prof.append(Vector2(radius_at(p, s), s))
	for k in n + 1:
		var s := -length * 0.5 + float(k) * length / float(n)
		prof.append(Vector2(radius_at(p, s) - WALL, s))
	prof.append(prof[0])
	var wood := Materials.drum(p.get("finish", "wood_natural"), DrumCommon.color_of(p))
	var barrel := MeshKit.lathe_instance(prof, wood, 48, "length" if high else "radial")
	barrel.name = "Barrel"
	drum.add_child(barrel)


## A head at +L/2: flat across the end, over the rim (rounded in High) and
## down the barrel as a skirt reaching past the last row of tacks.
func _head_mesh(p: Dictionary, length: float, high: bool) -> Mesh:
	var r := _r(p)
	var top := length * 0.5
	var skirt := SKIRT + float(rows(p) - 1) * TackRing.ROW_GAP
	var prof := PackedVector2Array()
	if high:
		prof.append(Vector2(0, top + HEAD_OUT))
		for i in 4:
			var a := PI * 0.5 * (1.0 - float(i) / 3.0)
			prof.append(Vector2(r - EDGE, top - EDGE) + Vector2(cos(a), sin(a)) * (EDGE + HEAD_OUT))
	else:
		prof.append_array([Vector2(0, top + HEAD_OUT), Vector2(r + HEAD_OUT, top + HEAD_OUT)])
	var from := top - (EDGE if high else 0.0)
	for k in range(1, 7):
		var s := from - (from - (top - skirt)) * float(k) / 6.0
		prof.append(Vector2(radius_at(p, s) + HEAD_OUT, s))
	return MeshKit.lathe(prof, 48, "length")


## An iron ring hanging from a bracket on the belly at x = side × belly.
## `down` is the world's down in the barrel's frame.
func _handle(belly: float, side: float, down: Vector3, high: bool, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	var iron := WorldCommon.iron()
	var plate := MeshKit.box(Vector3(0.006, 0.05, 0.03), iron)
	plate.position = Vector3(side * (belly + 0.002), 0, 0)
	n.add_child(plate)
	var pin := Vector3(side * (belly + 0.005 + HANDLE_TUBE * 2.0), 0, 0)
	n.add_child(MeshKit.tube(Vector3(side * (belly + 0.004), 0, 0), pin, 0.004, iron, 8))
	var ring := MeshKit.ring(HANDLE_R, HANDLE_TUBE, iron, 24)
	ring.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), pin + down * HANDLE_R)
	n.add_child(ring)
	if high:
		for y in [-0.017, 0.017]:
			n.add_child(StandKit.rivet(Vector3(side * (belly + 0.005), y, 0), Vector3(side, 0, 0), iron))
	return n
