class_name TrussCommon
## What the truss pieces share: the 29 cm aluminium box truss's sizes, a
## straight length of it as a model (four 48 mm chords with 25 mm lacing
## zigzagging between them on each side and a rung across each side at each
## end), and where pieces meet: the end faces of box truss and corners, which
## snap flush (StageSnap) and rest in a tower's sleeve (TrussTower), and the
## spot on a truss's top where a hoist stands. A truss piece's `trim` is its
## bottom: it stands at y 0 (PartType.on_ground) and its model spans y trim
## to trim + SIZE. Local space: its centre on the ground, a box truss's
## length along X. Only the models make nodes: the rest tests headless.

## Metres: the truss's square section, and its chords' and lacing's tube
## radii (48 mm and 25 mm tube).
const SIZE := 0.29
const CHORD_R := 0.024
const LACE_R := 0.0125
## Metres from the truss's centre line to each chord's, across each side.
const CHORD_AT := SIZE * 0.5 - CHORD_R
## Metres the lacing's zigzag steps along the truss, about: diagonals at
## about 45° between chords 2 × CHORD_AT apart.
const BAY := 0.25
## Metres a truss piece, a tower or a hoist is taken in all round when
## checked for overlaps (PartType.overlap_inset).
const INSET := 0.01
## A box truss's lengths, [id, label], the id in metres.
const LENGTHS := [["0.5", "0.5 m"], ["1", "1 m"], ["2", "2 m"], ["3", "3 m"]]
## A corner's ways, and the faces each has chord stubs on: outward normals
## on (X, Z), unturned.
const WAYS := [["2", "2-way"], ["3", "3-way"], ["4", "4-way"]]
const CORNER_FACES := {
	"2": [Vector2(-1, 0), Vector2(0, 1)],
	"3": [Vector2(-1, 0), Vector2(0, 1), Vector2(1, 0)],
	"4": [Vector2(-1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, -1)],
}
## The pieces whose end faces meet: box truss and corners.
const PIECES := ["box_truss", "truss_corner"]
## Metres apart two faces may be and still meet (on X, Z).
const MEET := 0.005


## The truss's aluminium, as the stage's frames and legs.
static func aluminium() -> StandardMaterial3D:
	return StageCommon.aluminium()


## Metres: a box truss's length.
static func length_of(p: Dictionary) -> float:
	return float(p["length"])


## A box truss's or a corner's size on the ground: along its own X × Z.
static func size_of(it: Dictionary) -> Vector2:
	if it["type"] == "box_truss":
		return Vector2(length_of(it["params"]), SIZE)
	return Vector2(SIZE, SIZE)


## `v` (on its piece's own X, Z) as it lies with the piece turned `rot_y`
## degrees (local +X goes to (cos, -sin), +Z to (sin, cos)).
static func turn(v: Vector2, rot_y: float) -> Vector2:
	var a := deg_to_rad(rot_y)
	return Vector2(v.x * cos(a) + v.y * sin(a), -v.x * sin(a) + v.y * cos(a))


## Degrees a piece turns for its own +X to point along `v` (on X, Z).
static func heading(v: Vector2) -> float:
	return rad_to_deg(atan2(-v.y, v.x))


## The corners on (X, Z), in order round it, of a `size` (along its own X ×
## Z) rectangle centred on floor piece `it`'s spot, turned with it.
static func corners(it: Dictionary, size: Vector2) -> PackedVector2Array:
	var p: Dictionary = it["placement"]
	var c := Vector2(float(p["x"]), float(p["z"]))
	var h := size * 0.5
	var out := PackedVector2Array()
	for v in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
		out.append(c + turn(v, float(p["rot_y"])))
	return out


## The rectangle on (X, Z) round `pts`.
static func bounds(pts: PackedVector2Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		r = r.expand(q)
	return r


## Whether the convex polygon `pts` (on X, Z, in order round it) and `r`
## overlap by more than `slack` across every way they could be apart.
static func reaches_over(pts: PackedVector2Array, r: Rect2, slack: float) -> bool:
	return overlaps(pts, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), slack)


## Whether the convex polygons `a` and `b` (on X, Z, each in order round
## it) overlap by more than `slack` across every way they could be apart.
static func overlaps(a: PackedVector2Array, b: PackedVector2Array, slack: float) -> bool:
	var axes: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1)]
	for pts in [a, b]:
		for i in pts.size():
			var e: Vector2 = pts[(i + 1) % pts.size()] - pts[i]
			if e.length() > 1e-9:
				axes.append(Vector2(-e.y, e.x).normalized())
	for ax in axes:
		var sa := _span(a, ax)
		var sb := _span(b, ax)
		if minf(sa.y, sb.y) - maxf(sa.x, sb.x) <= slack:
			return false
	return true


static func _span(pts: PackedVector2Array, ax: Vector2) -> Vector2:
	var lo := INF
	var hi := -INF
	for q in pts:
		lo = minf(lo, q.dot(ax))
		hi = maxf(hi, q.dot(ax))
	return Vector2(lo, hi)


## The end faces of truss piece `it` (PIECES), on the floor, where it meets
## other pieces: a box truss's two ends along its X, a corner's faces with
## chord stubs (CORNER_FACES). Each a face (faces_at).
static func faces(it: Dictionary) -> Array[Dictionary]:
	var ends: Array = []
	if it["type"] == "box_truss":
		var h := length_of(it["params"]) * 0.5
		ends = [[Vector2(-h, 0), Vector2(-1, 0)], [Vector2(h, 0), Vector2(1, 0)]]
	else:
		for n: Vector2 in CORNER_FACES.get(it["params"].get("ways", "2"), []):
			ends.append([n * SIZE * 0.5, n])
	return faces_at(it, ends)


## Faces of floor piece `it`, from `ends` ([centre, outward normal], each on
## its own X, Z, unturned): each {"at": its centre on (X, Z), "out": its
## outward normal, "offset": its centre from the piece's, unturned, "normal":
## its normal unturned, "item": `it`}.
static func faces_at(it: Dictionary, ends: Array) -> Array[Dictionary]:
	var p: Dictionary = it["placement"]
	var c := Vector2(float(p["x"]), float(p["z"]))
	var rot := float(p["rot_y"])
	var out: Array[Dictionary] = []
	for e: Array in ends:
		out.append({"at": c + turn(e[0], rot), "out": turn(e[1], rot), "offset": e[0], "normal": e[1], "item": it})
	return out


## Whether faces `a` and `b` meet: face to face, their centres within MEET.
static func meet(a: Dictionary, b: Dictionary) -> bool:
	return (a["at"] as Vector2).distance_to(b["at"]) <= MEET and (a["out"] as Vector2).dot(b["out"]) < -0.99


## Whether any of `faces` meets any of `others`.
static func meets(faces: Array, others: Array) -> bool:
	for a: Dictionary in faces:
		for b: Dictionary in others:
			if meet(a, b):
				return true
	return false


## The faces another truss piece can go flush against, of `doc`'s pieces on
## the floor but `own_id`: the end faces of truss pieces and the sleeve faces
## of towers (TrussTower.sleeve_faces, with "sleeve": true), each that no
## other of them meets.
static func free_faces(doc: Dictionary, own_id: String) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for it: Dictionary in doc["items"]:
		if it["placement"]["kind"] != "floor" or (own_id != "" and it["id"] == own_id):
			continue
		if PIECES.has(it["type"]):
			all.append_array(faces(it))
		elif it["type"] == "truss_tower":
			for f in TrussTower.sleeve_faces(it):
				f["sleeve"] = true
				all.append(f)
	# A piece's own faces never meet: they face apart, or are a length apart.
	var out: Array[Dictionary] = []
	for i in all.size():
		var taken := false
		for j in all.size():
			if i != j and meet(all[i], all[j]):
				taken = true
				break
		if not taken:
			out.append(all[i])
	return out


## Where on its truss a hoist at `along` on socket `socket_id` of box truss
## `truss` (on the floor) stands, worked out from the truss's placement
## alone; null when the truss has no such socket.
static func pick_spot(truss: Dictionary, socket_id: String, along: float) -> Variant:
	var t := PartRegistry.get_type(truss["type"])
	var s := t.socket(truss["params"], socket_id) if t != null else null
	if s == null:
		return null
	var p: Dictionary = truss["placement"]
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(p["rot_y"]))), Vector3(float(p["x"]), 0.0, float(p["z"])))
	return xf * s.pose(along).origin


## A box truss `length` long along local +Y of `xf` (centred on its origin):
## four chords, a rung across each side at each end, and lacing zigzagging
## along each side between the rungs. Each kind of tube is one mesh (one
## tube repeated), so a truss draws in three, all within its SIZE section.
static func add_truss(root: Node3D, xf: Transform3D, length: float, mat: Material, name: String = "Truss") -> void:
	var tubes := _tubes(length, xf)
	put(root, name + "Chords", rod(length, CHORD_R), tubes["chords"], mat)
	put(root, name + "Rungs", rod(CHORD_AT * 2.0, LACE_R), tubes["rungs"], mat)
	put(root, name + "Lacing", rod(tubes["lace"], LACE_R), tubes["lacing"], mat)


## A box truss `length` long along +Y, centred, as add_truss draws it, as
## one mesh with tangents of its own, for long runs of it (RoofCanopy): put
## together natively, with the rungs' and lacing's tubes 6-sided and open,
## so a 24 m run builds in milliseconds. Share it between runs as long.
static func run_mesh(length: float) -> ArrayMesh:
	var tubes := _tubes(length, Transform3D.IDENTITY)
	var st := SurfaceTool.new()
	var chord := rod(length, CHORD_R)
	for xf: Transform3D in tubes["chords"]:
		st.append_from(chord, 0, xf)
	for kind in [["rungs", CHORD_AT * 2.0], ["lacing", tubes["lace"]]]:
		var tube := _open_tube(kind[1], LACE_R)
		for xf: Transform3D in tubes[kind[0]]:
			st.append_from(tube, 0, xf)
	var out := st.commit()
	out.set_meta("tangents", true)
	return out


## Where a `length` truss's tubes go, along local +Y of `xf`: "chords",
## "rungs" and "lacing" (each rod's transforms), and "lace", a lacing
## tube's length.
static func _tubes(length: float, xf: Transform3D) -> Dictionary:
	var c := CHORD_AT
	var chords: Array[Transform3D] = []
	for corner: Vector2 in [Vector2(-c, -c), Vector2(c, -c), Vector2(c, c), Vector2(-c, c)]:
		chords.append(xf * Transform3D(Basis.IDENTITY, Vector3(corner.x, 0.0, corner.y)))
	# Each side lies across one axis (x or z) at ±c, its two chords at ±c on
	# the other.
	var end := length * 0.5 - CHORD_R
	var rungs: Array[Transform3D] = []
	var lacing: Array[Transform3D] = []
	var bays := maxi(1, roundi(end * 2.0 / BAY))
	var step := end * 2.0 / bays
	var k := 0
	for side: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var across := Vector3(side.z, 0.0, side.x).abs()
		var face := side * c
		for y in [-end, end]:
			rungs.append(xf * between(face + Vector3(0, y, 0) - across * c, face + Vector3(0, y, 0) + across * c))
		for i in bays:
			var flip := 1.0 if (i + k) % 2 == 0 else -1.0
			var a := face + Vector3(0, -end + step * i, 0) - across * c * flip
			var b := face + Vector3(0, -end + step * (i + 1), 0) + across * c * flip
			lacing.append(xf * between(a, b))
		k += 1
	return {"chords": chords, "rungs": rungs, "lacing": lacing, "lace": sqrt(step * step + c * c * 4.0)}


## A 6-sided open tube `length` long along +Y, centred.
static func _open_tube(length: float, radius: float) -> Mesh:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 6
	cm.rings = 0
	cm.cap_top = false
	cm.cap_bottom = false
	return cm


## A rod's transform from `a` to `b`: a mesh along +Y, centred, placed to
## run between them.
static func between(a: Vector3, b: Vector3) -> Transform3D:
	return Transform3D(Socket.frame(Vector3.ZERO, b - a).basis, (a + b) * 0.5)


## A solid tube `length` long along +Y, centred.
static func rod(length: float, radius: float) -> Mesh:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = Detail.segments(12, radius, false)
	cm.rings = 1
	return cm


## `mesh` at each of `xforms`, as one mesh instance under `root`.
static func put(root: Node3D, name: String, mesh: Mesh, xforms: Array[Transform3D], mat: Material) -> void:
	var mi := MeshKit.instance(MeshKit.repeated(mesh, xforms), mat)
	mi.name = name
	root.add_child(mi)
