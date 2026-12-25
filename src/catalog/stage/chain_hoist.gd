class_name ChainHoist
extends PartType
## A chain hoist, true to scale: its BODY standing upright on a box truss's
## top (its pick line, Socket.TRUSS_PICK), and its chain rising `chain`
## from the body's top to what it hangs from. Indoors that is the hall's
## ceiling, the Stage setting's own room height whether the walls show or
## not. The app keeps `chain` (StageRules.sync). Local space: the body's foot
## on the truss's top, +Y up.

## Metres: the body, across (X), tall (Y) and deep (Z), and the chain's
## radius as drawn.
const BODY := Vector3(0.25, 0.40, 0.35)
const CHAIN_R := 0.005
const RATINGS := [["500", "500 kg"], ["1000", "1 t"]]


func _init() -> void:
	id = "chain_hoist"
	name = "Chain hoist"
	category = "stage"
	subcategory = "Truss & rigging"
	description = "A chain hoist on the truss it lifts, its chain rising to the hall's ceiling."
	mounts_on = PackedStringArray([Socket.TRUSS_PICK])
	default_holder = "box_truss"
	in_footprint = false
	overlap_inset = TrussCommon.INSET
	params = [
		ParamDef.choice("rating", "Rating", RATINGS, "500").in_group("Rigging"),
		# From the body's top to what it hangs from: the app's.
		ParamDef.number("chain", "Chain", "m", 0.0, 30.0, 0.0).hidden_from_ui(),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "ChainHoist"
	var body := MeshKit.box(BODY, Materials.hardware("black"))
	body.name = "Body"
	body.position = Vector3(0, BODY.y * 0.5, 0)
	root.add_child(body)
	var chain := float(p["chain"])
	if chain > 0.001:
		var c := MeshKit.tube(Vector3(0, BODY.y, 0), Vector3(0, BODY.y + chain, 0), CHAIN_R, Materials.hardware("brushed"), 8)
		c.name = "Chain"
		root.add_child(c)
	return root


func parts_label(p: Dictionary, _display: String) -> String:
	for o in RATINGS:
		if o[0] == p["rating"]:
			return "Chain hoist, %s" % o[1]
	return name


## Its chain, bought by the whole metre: the length rounded up.
func parts_extras(p: Dictionary, display: String) -> PackedStringArray:
	var chain := float(p["chain"])
	if chain <= 1e-6:
		return PackedStringArray()
	return PackedStringArray(["Hoist chain, %s" % Units.format_short(ceilf(chain - 1e-6), display)])
