class_name LoadingRamp
extends PartType
## A loading ramp for rolling cases, true to scale: a plate at a slope of
## 1:4 (its run is SLOPE × its height) between two aluminium side cheeks
## that stand RAIL over it as side rails. Its `height` is the deck top it
## climbs to. It stands on the ground, and nothing stands on it. Local space:
## the run's centre on the ground, the end that meets the deck at +Z, the
## run going toward -Z, its width along X.

## Metres of run per metre of height.
const SLOPE := 4.0
## Metres: the side rails' height over the plate, a side cheek's width and
## the plate's thickness.
const RAIL := 0.10
const SIDE := 0.04
const PLATE := 0.02


func _init() -> void:
	id = "loading_ramp"
	name = "Loading ramp"
	category = "stage"
	subcategory = "Steps & ramps"
	description = "An aluminium ramp for rolling cases at a slope of 1:4, with side rails."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	background = true
	on_ground = true
	params = [
		ParamDef.number("width", "Width", "m", 1.0, 2.0, 1.2).in_group("Size"),
		ParamDef.number("height", "Height", "m", 0.2, 2.0, 0.6).in_group("Size"),
	]


## Metres from the ramp's foot to the deck, up to a deck top at `height`.
static func run(height: float) -> float:
	return SLOPE * height


## A ramp from the catalog climbs to the stage's height.
func defaults_in(doc: Dictionary) -> Dictionary:
	return StageCommon.stage_defaults(self, doc, ["height"])


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "LoadingRamp"
	var h := float(p["height"])
	var w := float(p["width"])
	var z0 := -run(h) * 0.5
	var z1 := -z0
	var frame := StageCommon.aluminium()
	# The plate's top runs from the foot on the ground to the deck's top; its
	# underside lies PLATE under it, so it meets the ground SLOPE × PLATE in.
	var plate := StageCommon.prism(PackedVector2Array([Vector2(z0, 0), Vector2(z1, h), Vector2(z1, h - PLATE), Vector2(z0 + SLOPE * PLATE, 0)]),
		-w * 0.5 + SIDE, w * 0.5 - SIDE, StageCommon.top("phenolic"))
	plate.name = "Plate"
	root.add_child(plate)
	for k in 2:
		var x0 := -w * 0.5 if k == 0 else w * 0.5 - SIDE
		var cheek := StageCommon.prism(PackedVector2Array([Vector2(z0, 0), Vector2(z1, 0), Vector2(z1, h + RAIL), Vector2(z0, RAIL)]), x0, x0 + SIDE, frame)
		cheek.name = "Rail%d" % k
		root.add_child(cheek)
	return root


func parts_label(p: Dictionary, display: String) -> String:
	return "Loading ramp, %s long, %s wide" % [Units.format_short(run(float(p["height"])), display), Units.format_short(float(p["width"]), display)]
