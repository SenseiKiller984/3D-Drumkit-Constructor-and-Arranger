class_name BoxTruss
extends PartType
## A straight length of 29 cm aluminium box truss, true to scale
## (TrussCommon): its bottom at the trim height you set, over the ground it
## stands on (on_ground). Its ends snap to other truss (StageSnap). Lights
## clamp on its bottom chords, chain hoists stand on its top, and a scrim
## hangs under it. Local space: its centre on the ground, its length along X.


func _init() -> void:
	id = "box_truss"
	name = "Box truss"
	category = "stage"
	subcategory = "Truss & rigging"
	description = "29 cm square aluminium box truss, hung at the trim height you set."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	on_ground = true
	overlap_inset = TrussCommon.INSET
	params = [
		ParamDef.choice("length", "Length", TrussCommon.LENGTHS, "2").in_group("Size"),
		ParamDef.number("trim", "Trim height", "m", 1.0, 15.0, 5.0).in_group("Rigging"),
	]


## Its bottom chords, for lights' clamps ("bottom_front" toward the
## audience, -Z); its top's centre line, where any number of hoists stand
## upright; and its bottom's, where one scrim hangs. Each runs its length,
## so each is its own mirror image the other way along (a mirror of the kit
## leaves truss where it is: KitMirror).
func sockets(p: Dictionary) -> Array[Socket]:
	var h := TrussCommon.length_of(p) * 0.5
	var trim := float(p["trim"])
	var c := TrussCommon.CHORD_AT
	var low := trim + TrussCommon.CHORD_R
	var along := func(y: float, z: float) -> PackedVector3Array: return PackedVector3Array([Vector3(-h, y, z), Vector3(h, y, z)])
	return [
		Socket.tube("bottom_front", "Bottom front chord", along.call(low, -c), TrussCommon.CHORD_R).with_mirror("bottom_front"),
		Socket.tube("bottom_back", "Bottom back chord", along.call(low, c), TrussCommon.CHORD_R).with_mirror("bottom_back"),
		Socket.line("top_pick", Socket.TRUSS_PICK, "Truss top", along.call(trim + TrussCommon.SIZE, 0.0), Vector3.UP, -1).with_mirror("top_pick"),
		Socket.line("hang", Socket.SCRIM, "Truss bottom", along.call(trim, 0.0), Vector3.UP, 1).with_mirror("hang"),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "BoxTruss"
	var y := float(p["trim"]) + TrussCommon.SIZE * 0.5
	# Its length along X: the truss's own +Y turned down onto +X.
	TrussCommon.add_truss(root, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0, y, 0)), TrussCommon.length_of(p), TrussCommon.aluminium())
	return root


func parts_label(p: Dictionary, _display: String) -> String:
	for o in TrussCommon.LENGTHS:
		if o[0] == p["length"]:
			return "Box truss, %s" % o[1]
	return name
