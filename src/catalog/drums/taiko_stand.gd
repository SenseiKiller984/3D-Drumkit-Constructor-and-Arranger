class_name TaikoStand
## Wooden taiko stands: the slanted stand (naname), which holds the barrel's
## axis 30° up toward the player, and the low flat stand (beta), which holds
## it level with the head upright. The barrel rests on two crossbars along X;
## posts go straight down from their ends to two skids along Z on the floor.

const TILT := 30.0  # the slanted stand's axis elevation, degrees
const NANAME_LOW := 0.15  # the barrel's lowest point above the floor, slanted stand
const BETA_LOW := 0.10  # the same on the low flat stand
const BEAM := 0.05  # square beam size
const CRADLE_AT := 0.3  # crossbars under axis positions ±0.3 × the barrel's length
const SPAN := 0.8  # crossbars reach ±0.8 × the barrel's radius there
const CHOCK_W := 0.04
const WOOD := Color8(90, 60, 35)


## The barrel's axis, toward its played head: up 30° to the player (+Z) on
## the slanted stand, level toward the player on the low flat one.
static func axis(stand: String) -> Vector3:
	if stand == "beta":
		return Vector3(0, 0, 1)
	var a := deg_to_rad(TILT)
	return Vector3(0, sin(a), cos(a))


## The unit vector at right angles to the axis in the YZ plane, pointing up.
static func up_of(stand: String) -> Vector3:
	var ax := axis(stand)
	return Vector3(0, ax.z, -ax.y)


## The axis elevation, degrees.
static func elevation(stand: String) -> float:
	return 0.0 if stand == "beta" else TILT


## The barrel's lowest point above the floor on this stand.
static func low(stand: String) -> float:
	return BETA_LOW if stand == "beta" else NANAME_LOW


## Turns a barrel built along +Y to lie along axis(stand); its +X stays +X.
static func basis(stand: String) -> Basis:
	return Basis(Vector3.RIGHT, PI * 0.5 - deg_to_rad(elevation(stand)))


## Where the barrel rests on the two crossbars, at axis positions −0.3 L and
## +0.3 L, for a barrel of `length` centred at `centre` whose outside radius
## there is `contact_r`.
static func cradle_points(stand: String, length: float, contact_r: Array[float], centre: Vector3) -> Array[Vector3]:
	var ax := axis(stand)
	var up := up_of(stand)
	var out: Array[Vector3] = []
	for i in 2:
		var s := (-CRADLE_AT if i == 0 else CRADLE_AT) * length
		out.append(centre + ax * s - up * contact_r[i])
	return out


## How far a crossbar's top sits below its cradle point: the barrel's
## underside slopes across the bar's depth (30° on the slanted stand, plus
## the barrel's own swell, `slope` = dR/ds), so the bar's top goes down to
## where it is lowest and the barrel rests on that edge, never in the bar.
static func bar_drop(stand: String, slope: float) -> float:
	var g := axis(stand) - up_of(stand) * slope
	if absf(g.z) < 1e-6:
		return 0.0
	return absf(g.y / g.z) * BEAM * 0.5


## The stand under a barrel (see cradle_points). `slope` is the barrel's
## dR/ds at each crossbar (0 for a straight barrel): the bars' tops and the
## wedge chocks follow it.
static func build(stand: String, length: float, contact_r: Array[float], centre: Vector3, slope: Array[float] = []) -> Node3D:
	var root := Node3D.new()
	root.name = "Stand"
	var high := Detail.high()
	var wood := Materials.drum("wood_dark", WOOD)
	var iron := WorldCommon.iron()
	var pts := cradle_points(stand, length, contact_r, centre)
	var reach := SPAN * maxf(contact_r[0], contact_r[1])
	var post_x := reach - BEAM * 0.5
	for i in 2:
		var p := pts[i]
		var s: float = slope[i] if i < slope.size() else 0.0
		var top := p.y - bar_drop(stand, s)
		var size := Vector3(2.0 * SPAN * contact_r[i], BEAM, BEAM)
		var bar := _beam(size, wood, high)
		bar.position = Vector3(0, top - BEAM * 0.5, p.z)
		bar.name = "Cradle%d" % (i + 1)
		root.add_child(bar)
		var post_h := top - BEAM - BEAM
		for side in [-1.0, 1.0]:
			if post_h > 0.001:
				var post := _beam(Vector3(BEAM, post_h, BEAM), wood, high)
				post.position = Vector3(side * post_x, BEAM + post_h * 0.5, p.z)
				root.add_child(post)
			if high:
				for y in [top - BEAM * 0.5, BEAM * 0.5]:
					root.add_child(_bolt(Vector3(side * (reach + 0.003), y, p.z), side, iron))
		var chock := _chock(stand, p, s, top, wood)
		if chock != null:
			chock.name = "Chock%d" % (i + 1)
			root.add_child(chock)
	var z0 := minf(pts[0].z, pts[1].z) - BEAM
	var z1 := maxf(pts[0].z, pts[1].z) + BEAM
	for side in [-1.0, 1.0]:
		var skid := _beam(Vector3(BEAM, BEAM, z1 - z0), wood, high)
		skid.position = Vector3(side * post_x, BEAM * 0.5, (z0 + z1) * 0.5)
		root.add_child(skid)
	return root


static func _beam(size: Vector3, wood: Material, high: bool) -> MeshInstance3D:
	if high:
		return MeshKit.instance(MeshKit.rounded_box(size, minf(0.006, minf(size.x, minf(size.y, size.z)) * 0.3)), wood)
	return MeshKit.box(size, wood)


## A square bolt head on a beam's end face at `at`, facing ±X.
static func _bolt(at: Vector3, side: float, iron: Material) -> Node3D:
	var b := MeshKit.cylinder(0.009, 0.006, iron, 6)
	b.transform = Transform3D(Basis(Vector3.BACK, -side * PI * 0.5), at)
	return Detail.tiny(b)


## A wedge across a crossbar's top, at `bar_top`, filling the gap to the barrel
## from the bar's downhill edge, where the barrel rests, to its uphill edge,
## or null where the barrel lies flat on the bar.
static func _chock(stand: String, p: Vector3, slope: float, bar_top: float, wood: Material) -> MeshInstance3D:
	var g := axis(stand) - up_of(stand) * slope
	if absf(g.z) < 1e-6:
		return null
	var k := g.y / g.z  # the underside's rise per metre toward +Z
	var half := BEAM * 0.5
	if absf(k) * BEAM < 0.002:
		return null
	var a := Vector3(0, bar_top, p.z - signf(k) * half)
	var b := Vector3(0, p.y + absf(k) * half, p.z + signf(k) * half)
	var c := Vector3(0, bar_top, b.z)
	var top := Vector3.RIGHT.cross(b - a).normalized()
	if top.y < 0.0:
		top = -top
	var back := Vector3(0, 0, signf(b.z - a.z))
	var quads := []
	var w := CHOCK_W * 0.5
	var lx := Vector3(-w, 0, 0)
	var rx := Vector3(w, 0, 0)
	quads.append([a + lx, a + rx, b + rx, b + lx, top, top, top, top])
	quads.append([b + lx, b + rx, c + rx, c + lx, back, back, back, back])
	quads.append([a + lx, c + lx, c + rx, a + rx, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	quads.append([a + lx, b + lx, c + lx, c + lx, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT])
	quads.append([a + rx, c + rx, b + rx, b + rx, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT])
	return MeshKit.instance(MeshKit.quads_mesh(quads), wood)
