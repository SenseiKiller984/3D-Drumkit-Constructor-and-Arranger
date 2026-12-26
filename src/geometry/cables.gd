class_name Cables
## Cables between linked pieces (remote hi-hat, electronics): the length a
## run needs, and the sagging curve drawn for it.

const RADIUS := 0.004
const SEGMENTS := 18


## Cable needed between two anchors: straight distance plus 15 % slack and
## 20 cm for routing.
static func required_length(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * 1.15 + 0.2


## Every part cable in a kit: one per `ref` parameter that names an existing
## piece (not the sound plugs, Patch.PLUG_KEYS), when both pieces have a cable anchor and are placed. Each entry has
## `from` and `to` (item ids, `from` holds the ref), `a` and `b` (world
## anchors), `required` (metres), `length` (a `cable_length` parameter on
## either piece, or `required`) and `owner` (the id holding `cable_length`, or "").
static func links(doc: Dictionary, xforms: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var by_id := {}
	for it in doc["items"]:
		by_id[it["id"]] = it
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null or not xforms.has(it["id"]):
			continue
		for key: String in _refs_of(t):
			var other_id: String = str(it["params"].get(key, ""))
			var other: Dictionary = by_id.get(other_id, {}) if other_id != "" else {}
			if other.is_empty() or not xforms.has(other_id):
				continue
			var ot := PartRegistry.get_type(other["type"])
			var a_local: Variant = t.cable_anchor(it["params"])
			var b_local: Variant = ot.cable_anchor(other["params"]) if ot != null else null
			if a_local == null or b_local == null:
				continue
			var a: Vector3 = (xforms[it["id"]] as Transform3D) * (a_local as Vector3)
			var b: Vector3 = (xforms[other_id] as Transform3D) * (b_local as Vector3)
			var link := {"from": it["id"], "to": other_id, "a": a, "b": b, "required": required_length(a, b), "owner": ""}
			link["length"] = link["required"]
			for src in [other, it]:
				if src["params"].has("cable_length"):
					link["length"] = Units.to_m(float(src["params"]["cable_length"]), "cm")
					link["owner"] = src["id"]
					break
			out.append(link)
	return out


## The keys of part type `t`'s "ref" parameters that a part cable runs along
## (not the sound plugs, Patch.PLUG_KEYS), worked out once for each type.
static func _refs_of(t: PartType) -> Array:
	var kept: Variant = _refs.get(t.id)
	if kept == null:
		var keys := []
		for d in t.params:
			if d.kind == "ref" and not d.key in Patch.PLUG_KEYS:
				keys.append(d.key)
		_refs[t.id] = keys
		kept = keys
	return kept


static var _refs := {}


## Points of a cable of `length` hanging from a to b: a parabola whose arc
## length roughly matches, never lower than `floor_y`. A cable shorter than
## the gap is drawn taut.
static func curve(a: Vector3, b: Vector3, length: float, floor_y: float = 0.01) -> PackedVector3Array:
	var d := a.distance_to(b)
	var sag := sqrt(3.0 * d * (length - d) / 8.0) if length > d and d > 0.0 else 0.0
	var out := PackedVector3Array()
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		if i > 0 and i < SEGMENTS:
			p.y = maxf(p.y, floor_y)
		out.append(p)
	return out


## A cable along `points`, black unless given a `material`. High detail: one
## smooth run (`per_span` spline steps between points; 1 follows them as they
## are), a moulded plug at each end.
static func build(points: PackedVector3Array, radius: float = RADIUS, material: Material = null, per_span: int = 3) -> Node3D:
	var root := Node3D.new()
	root.name = "Cable"
	var mat: Material = material if material != null else Materials.rubber()
	if Detail.high() and points.size() >= 2:
		var run := MeshKit.instance(MeshKit.tube_path(MeshKit.spline(points, per_span), radius, 8), mat)
		run.name = "Run"
		root.add_child(Detail.tag(run, "cable_run"))
		var n := points.size()
		root.add_child(_plug(points[0], points[1] - points[0]))
		root.add_child(_plug(points[n - 1], points[n - 2] - points[n - 1]))
		return root
	# A tube for each stretch: one cylinder a metre long, shared, stretched to it.
	var unit := _unit(radius)
	for i in range(1, points.size()):
		var mi := MeshInstance3D.new()
		mi.mesh = unit
		mi.material_override = mat
		mi.transform = _stretch(points[i - 1], points[i])
		root.add_child(mi)
	return root


## Lays `node`, a cable build made in Normal detail, along `points` instead:
## its stretches moved and stretched to the new ones, one added or taken
## away for each point more or fewer. False, changing nothing, in High
## detail, or when `node` isn't such a cable of `radius` with a stretch.
static func restretch(node: Node3D, points: PackedVector3Array, radius: float) -> bool:
	if Detail.high() or points.size() < 2 or node.get_child_count() == 0:
		return false
	var unit := _unit(radius)
	var first := node.get_child(0) as MeshInstance3D
	if first == null or first.mesh != unit:
		return false
	var mat := first.material_override
	var n := points.size() - 1
	while node.get_child_count() > n:
		var last := node.get_child(node.get_child_count() - 1)
		node.remove_child(last)
		last.free()
	for i in n:
		var mi: MeshInstance3D
		if i < node.get_child_count():
			mi = node.get_child(i) as MeshInstance3D
		else:
			mi = MeshInstance3D.new()
			mi.mesh = unit
			mi.material_override = mat
			node.add_child(mi)
		mi.transform = _stretch(points[i], points[i + 1])
	return true


## The shared cylinder a metre long of `radius` (_units).
static func _unit(radius: float) -> CylinderMesh:
	var sides := Detail.segments(6, radius, false)
	var key := Vector2(radius, sides)
	var unit: CylinderMesh = _units.get(key)
	if unit == null:
		unit = CylinderMesh.new()
		unit.top_radius = radius
		unit.bottom_radius = radius
		unit.height = 1.0
		unit.radial_segments = sides
		unit.rings = 1
		_units[key] = unit
	return unit


## The transform that lays the cylinder a metre long (_unit) from a to b.
static func _stretch(a: Vector3, b: Vector3) -> Transform3D:
	var length := a.distance_to(b)
	var dir := (b - a) / length if length > 1e-6 else Vector3.UP
	return Transform3D(Socket.frame(Vector3.ZERO, dir).basis.scaled_local(Vector3(1.0, maxf(length, 1e-4), 1.0)), (a + b) * 0.5)


## The cylinders a metre long Normal detail stretches along a cable's
## stretches, by [radius, sides]: a mic cable's or snake's dozen stretches
## share one, so a drag that moves the cables makes no new meshes.
static var _units := {}


## A plug in a jack at `at`, its body and strain relief running out along `out`.
static func _plug(at: Vector3, out: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Plug"
	n.transform = Socket.frame(at, out.normalized() if out.length() > 1e-6 else Vector3.UP)
	var shell := MeshKit.shared("plug_shell", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.0), Vector2(0.0052, 0.0), Vector2(0.0056, 0.0012),
			Vector2(0.0056, 0.019), Vector2(0.005, 0.02), Vector2(0, 0.02)]), 20))
	n.add_child(MeshKit.instance(shell, Materials.hardware("chrome")))
	var relief := MeshKit.shared("plug_relief", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.02), Vector2(0.0048, 0.02), Vector2(0.0046, 0.026),
			Vector2(RADIUS + 0.0006, 0.036), Vector2(RADIUS + 0.0006, 0.038), Vector2(0, 0.038)]), 16))
	n.add_child(MeshKit.instance(relief, Materials.rubber()))
	return Detail.tiny(Detail.tag(n, "cable_plug"))
