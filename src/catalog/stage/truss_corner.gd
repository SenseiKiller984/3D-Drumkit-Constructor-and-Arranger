class_name TrussCorner
extends PartType
## A truss corner, true to scale: a 29 cm cube of the box truss's chords
## (TrussCommon), joining truss two, three or four ways. Its faces with chord
## stubs (TrussCommon.CORNER_FACES: -X and +Z for 2-way, then +X, then -Z)
## are open for truss to meet; each of its other faces is braced across.
## Like a box truss, its bottom is at its trim and its faces snap (StageSnap).
## Local space: its centre on the ground.


func _init() -> void:
	id = "truss_corner"
	name = "Truss corner"
	category = "stage"
	subcategory = "Truss & rigging"
	description = "A 29 cm corner block joining box truss two, three or four ways."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	on_ground = true
	overlap_inset = TrussCommon.INSET
	params = [
		ParamDef.choice("ways", "Ways", TrussCommon.WAYS, "2").in_group("Size"),
		ParamDef.number("trim", "Trim height", "m", 1.0, 15.0, 5.0).in_group("Rigging"),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "TrussCorner"
	var c := TrussCommon.CHORD_AT
	var y := float(p["trim"]) + TrussCommon.SIZE * 0.5
	var mid := Vector3(0, y, 0)
	# The cube's twelve edges, each a chord the cube's size long.
	var edges: Array[Transform3D] = []
	var spin := [Basis(Vector3.BACK, -PI * 0.5), Basis.IDENTITY, Basis(Vector3.RIGHT, PI * 0.5)]
	for axis in 3:
		for u in [-c, c]:
			for v in [-c, c]:
				var at := Vector3.ZERO
				at[(axis + 1) % 3] = u
				at[(axis + 2) % 3] = v
				edges.append(Transform3D(spin[axis], mid + at))
	var mat := TrussCommon.aluminium()
	TrussCommon.put(root, "Edges", TrussCommon.rod(TrussCommon.SIZE, TrussCommon.CHORD_R), edges, mat)
	# A brace corner to corner across each closed side, the top and the bottom.
	var open: Array = TrussCommon.CORNER_FACES.get(p["ways"], [])
	var braces: Array[Transform3D] = []
	for n: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.UP, Vector3.DOWN]:
		if open.has(Vector2(n.x, n.z)) and n.y == 0.0:
			continue
		var a := Vector3(-c, -c, -c)
		var b := Vector3(c, c, c)
		for i in 3:
			if n[i] != 0.0:
				a[i] = c * n[i]
				b[i] = c * n[i]
		braces.append(TrussCommon.between(mid + a, mid + b))
	TrussCommon.put(root, "Braces", TrussCommon.rod(c * 2.0 * sqrt(2.0), TrussCommon.LACE_R), braces, mat)
	return root


## A 2-way corner is an L, its faces -X and +Z: mirrored across X, its
## image has them where it is turned 90 - rot_y (its -X face goes where the
## +Z face's image is, and back). 3-way and 4-way corners are the same
## either side of their own X.
func mirror_turn(p: Dictionary, rot_y: float) -> float:
	if p.get("ways", "2") != "2":
		return -rot_y
	return -wrapf(rot_y - 90.0, -180.0, 180.0)


func parts_label(p: Dictionary, _display: String) -> String:
	return "Truss corner, %s-way" % p["ways"]
