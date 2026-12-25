class_name StageStairs
extends PartType
## Stage stairs, true to scale: as many treads as the height needs, so each
## rise is at most RISE, each tread TREAD deep, on aluminium stringers, with
## a handrail each side HANDRAIL above the tread nosings. Its `height` is the
## deck top it climbs to, one rise over its top tread. It stands on the
## ground, and nothing stands on it. Local space: the run's centre on the
## ground, the end that meets the deck at +Z, the run going toward -Z, its
## width along X.

## Metres: the highest a rise may be, a tread's depth, and a handrail's top
## over the nosings.
const RISE := 0.20
const TREAD := 0.28
const HANDRAIL := 0.9
## Metres: a tread board's thickness, a stringer's width, and a handrail
## tube's radius (a 42.4 mm tube).
const BOARD := 0.03
const STRINGER := 0.04
const RAIL_R := 0.0212


func _init() -> void:
	id = "stage_stairs"
	name = "Stage stairs"
	category = "stage"
	subcategory = "Steps & ramps"
	description = "Aluminium stairs with handrails, as many steps as the deck's height needs: each rise at most 20 cm."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	background = true
	on_ground = true
	params = [
		ParamDef.number("width", "Width", "m", 1.0, 2.0, 1.0).in_group("Size"),
		ParamDef.number("height", "Height", "m", 0.2, 2.0, 0.6).in_group("Size"),
		ParamDef.boolean("handrails", "Handrails", true).in_group("Extras"),
	]


## The treads up to a deck top at `height`: one fewer than the rises, each
## rise at most RISE (a micrometre's slack, so 0.2 + 0.4 is two treads).
static func treads(height: float) -> int:
	return maxi(1, ceili(height / RISE - 1e-6) - 1)


## Metres from the stairs' foot to the deck: its treads' depths.
static func run(height: float) -> float:
	return treads(height) * TREAD


## Stairs from the catalog climb to the stage's height.
func defaults_in(doc: Dictionary) -> Dictionary:
	return StageCommon.stage_defaults(self, doc, ["height"])


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "StageStairs"
	var h := float(p["height"])
	var w := float(p["width"])
	var n := treads(h)
	var rise := h / (n + 1)
	var foot := -run(h) * 0.5
	var frame := StageCommon.aluminium()
	var top := StageCommon.top("phenolic")
	for i in n:
		var y := rise * (i + 1)
		var z := foot + TREAD * (i + 0.5)
		var tread := MeshKit.box(Vector3(w - STRINGER * 2.0, BOARD, TREAD), top)
		tread.name = "Tread%d" % i
		tread.position = Vector3(0, y - BOARD * 0.5, z)
		root.add_child(tread)
		# Each stringer steps up with the treads, from the ground to the tread's top.
		for k in 2:
			var side := -1.0 if k == 0 else 1.0
			var step := MeshKit.box(Vector3(STRINGER, y, TREAD), frame)
			step.name = "Stringer%d_%d" % [k, i]
			step.position = Vector3(side * (w - STRINGER) * 0.5, y * 0.5, z)
			root.add_child(step)
	if p["handrails"]:
		_handrails(root, w, n, rise, foot, frame)
	return root


## A handrail each side over the stringers: a post at the bottom tread and
## one at the top nosing, and the rail between them, its top HANDRAIL over
## the line through the nosings (level over a single tread).
func _handrails(root: Node3D, w: float, n: int, rise: float, foot: float, mat: Material) -> void:
	var slope := rise / TREAD if n > 1 else 0.0
	var nosing := func(z: float) -> float: return rise + (z - foot) * slope
	var z0 := foot + RAIL_R
	var z1 := foot + TREAD * (n - 1) if n > 1 else foot + TREAD - RAIL_R
	# The rail's axis lies under its top by its radius measured upright.
	var drop := RAIL_R * sqrt(1.0 + slope * slope)
	for k in 2:
		var x := (-1.0 if k == 0 else 1.0) * (w * 0.5 - RAIL_R)
		# Each post stands on its tread and reaches the rail's top.
		for j in 2:
			var z := z0 if j == 0 else z1
			var post := MeshKit.tube(Vector3(x, rise if j == 0 else rise * n, z), Vector3(x, nosing.call(z) + HANDRAIL, z), RAIL_R, mat)
			post.name = "Post%d_%d" % [k, j]
			root.add_child(post)
		var a := Vector3(x, nosing.call(z0) + HANDRAIL - drop, z0)
		var b := Vector3(x, nosing.call(z1) + HANDRAIL - drop, z1)
		var rail := MeshKit.tube(a, b, RAIL_R, mat)
		rail.name = "Handrail%d" % k
		root.add_child(rail)


func parts_label(p: Dictionary, display: String) -> String:
	var n := treads(float(p["height"]))
	return "Stage stairs, %d %s, %s wide" % [n, "step" if n == 1 else "steps", Units.format_short(float(p["width"]), display)]
