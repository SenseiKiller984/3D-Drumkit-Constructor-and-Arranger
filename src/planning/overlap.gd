class_name Overlap
## Pieces that pass through each other, from their collision shapes (local
## cylinders and capsules). Bounding spheres rule out far pairs; then sample
## points of each shape are tested inside the other. A piece never overlaps
## the pieces it hangs from or that hang from it, and background pieces (the
## rug) never overlap anything.

const ANGLES := 12
const AXIS_POINTS := 9
const AROUND := 6


static func check(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var xforms: Dictionary = world["xforms"]
	var display: String = doc.get("units", "in")
	var entries: Array[Dictionary] = []
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null or t.background or not xforms.has(it["id"]):
			continue
		var shapes: Array[Dictionary] = []
		for s in t.collision_shapes(it["params"]):
			shapes.append(to_world(s, xforms[it["id"]]))
		if shapes.is_empty():
			continue
		entries.append({"item": it, "type": t, "shapes": shapes, "ancestors": _ancestors(doc, it)})
	for i in entries.size():
		for j in range(i + 1, entries.size()):
			var a: Dictionary = entries[i]
			var b: Dictionary = entries[j]
			var a_id: String = a["item"]["id"]
			var b_id: String = b["item"]["id"]
			if a["ancestors"].has(b_id) or b["ancestors"].has(a_id):
				continue
			if _items_overlap(a["shapes"], b["shapes"]):
				out.append({
					"kind": "overlap",
					"ids": PackedStringArray([a_id, b_id]),
					"message": "%s overlaps %s." % [
						(a["type"] as PartType).parts_label(a["item"]["params"], display),
						(b["type"] as PartType).parts_label(b["item"]["params"], display),
					],
				})
	return out


static func _ancestors(doc: Dictionary, it: Dictionary) -> Dictionary:
	var out := {}
	var cur := it
	while cur["placement"].get("kind", "") == "mount":
		var pid: String = cur["placement"]["parent"]
		if out.has(pid):
			break
		out[pid] = true
		cur = KitDoc.find_item(doc, pid)
		if cur.is_empty():
			break
	return out


static func _items_overlap(a: Array[Dictionary], b: Array[Dictionary]) -> bool:
	for sa in a:
		for sb in b:
			if shapes_overlap(sa, sb):
				return true
	return false


static func shapes_overlap(a: Dictionary, b: Dictionary) -> bool:
	var ba := bounds(a)
	var bb := bounds(b)
	if (ba["center"] as Vector3).distance_to(bb["center"]) > float(ba["radius"]) + float(bb["radius"]):
		return false
	for p in samples(a):
		if contains(b, p):
			return true
	for p in samples(b):
		if contains(a, p):
			return true
	return false


## A local collision shape moved into world space.
static func to_world(s: Dictionary, xf: Transform3D) -> Dictionary:
	if s["type"] == "capsule":
		return {"type": "capsule", "a": xf * (s["a"] as Vector3), "b": xf * (s["b"] as Vector3), "radius": s["radius"]}
	return {
		"type": "cylinder", "center": xf * (s["center"] as Vector3),
		"axis": (xf.basis * (s["axis"] as Vector3)).normalized(),
		"radius": s["radius"], "half_height": s["half_height"],
	}


static func bounds(s: Dictionary) -> Dictionary:
	if s["type"] == "capsule":
		var a: Vector3 = s["a"]
		var b: Vector3 = s["b"]
		return {"center": (a + b) * 0.5, "radius": a.distance_to(b) * 0.5 + float(s["radius"])}
	var r: float = s["radius"]
	var h: float = s["half_height"]
	return {"center": s["center"], "radius": sqrt(r * r + h * h)}


## Sample points of a shape. Cylinder: three slices (centre and ends, kept
## just inside), each with its centre and rings at 0.5 and 0.95 of the
## radius. Capsule: points along its axis and a ring around its middle.
static func samples(s: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	if s["type"] == "capsule":
		var a: Vector3 = s["a"]
		var b: Vector3 = s["b"]
		for i in AXIS_POINTS:
			out.append(a.lerp(b, float(i) / (AXIS_POINTS - 1)))
		var axis := (b - a).normalized() if a.distance_to(b) > 1e-6 else Vector3.UP
		var frame := _perp(axis)
		var mid := (a + b) * 0.5
		var r: float = float(s["radius"]) * 0.95
		for i in AROUND:
			var ang := TAU * i / AROUND
			out.append(mid + (frame[0] * cos(ang) + frame[1] * sin(ang)) * r)
		return out
	var c: Vector3 = s["center"]
	var ax: Vector3 = s["axis"]
	var f := _perp(ax)
	var rad: float = s["radius"]
	var h: float = float(s["half_height"]) * 0.9
	for t in [-h, 0.0, h]:
		var sc: Vector3 = c + ax * float(t)
		out.append(sc)
		for k in [0.5, 0.95]:
			for i in ANGLES:
				var ang := TAU * i / ANGLES
				out.append(sc + (f[0] * cos(ang) + f[1] * sin(ang)) * rad * float(k))
	return out


static func contains(s: Dictionary, p: Vector3) -> bool:
	if s["type"] == "capsule":
		var a: Vector3 = s["a"]
		var b: Vector3 = s["b"]
		var ab := b - a
		var t := 0.0 if ab.length_squared() < 1e-12 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		return p.distance_to(a + ab * t) <= float(s["radius"])
	var d: Vector3 = p - (s["center"] as Vector3)
	var ax: Vector3 = s["axis"]
	var along := d.dot(ax)
	if absf(along) > float(s["half_height"]):
		return false
	return (d - ax * along).length() <= float(s["radius"])


static func _perp(axis: Vector3) -> Array[Vector3]:
	var other := Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD
	var u := axis.cross(other).normalized()
	return [u, axis.cross(u).normalized()]
