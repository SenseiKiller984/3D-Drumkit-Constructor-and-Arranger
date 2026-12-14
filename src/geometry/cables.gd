class_name Cables
## Cables between linked pieces (remote hi-hat, electronics): the length a
## run needs, and the sagging curve drawn for it.

const RADIUS := 0.004
const SEGMENTS := 18


## Cable needed between two anchors: straight distance plus 15 % slack and
## 20 cm for routing.
static func required_length(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * 1.15 + 0.2


## Every cable in a kit: one per `ref` parameter that names an existing piece,
## when both pieces have a cable anchor and are placed. Each entry has
## `from` and `to` (item ids, `from` holds the ref), `a` and `b` (world
## anchors), `required` (metres), `length` (a `cable_length` parameter on
## either piece, or `required`) and `owner` (the id holding `cable_length`, or "").
static func links(doc: Dictionary, xforms: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null or not xforms.has(it["id"]):
			continue
		for d in t.params:
			if d.kind != "ref":
				continue
			var other_id: String = str(it["params"].get(d.key, ""))
			var other := KitDoc.find_item(doc, other_id) if other_id != "" else {}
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


## A black cable along `points`.
static func build(points: PackedVector3Array) -> Node3D:
	var root := Node3D.new()
	root.name = "Cable"
	var mat := Materials.rubber()
	for i in range(1, points.size()):
		root.add_child(MeshKit.tube(points[i - 1], points[i], RADIUS, mat, 6))
	return root
