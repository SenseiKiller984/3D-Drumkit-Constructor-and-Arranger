class_name Overlap
## Pieces that pass through each other. Each piece's shapes come from its
## model (ModelShapes: cylinders, capsules and boxes), so every bar, leg and
## bracket counts. Bounding spheres rule out far pairs; tubes against tubes
## use the distance between their axes, and every other pair is tested
## exactly with GJK on the two convex shapes. Shapes must sink more than
## SLACK into each other, so pieces resting against each other do not count.
## A piece never overlaps the piece it hangs on or the pieces hung directly
## on it, since those meet at the mount; anything further up or down the
## chain must stay clear (a module's bracket through the stand it is clamped
## to is an overlap). A Sound piece is the exception: it also never overlaps
## anything it is mounted on further down the chain (a mic on a rim clip sits
## over its drum's rim by design). Background pieces (the rug) never overlap
## anything, but for stairs and a loading ramp (StageRules.STEPS): solid to
## the kit, each one box (steps_shape), checked against every piece that
## isn't the stage's (PartType category "stage"). A piece with an overlap
## inset (PartType.overlap_inset: truss, towers, hoists) is checked with its
## shapes taken in that much all round, so truss pieces meeting face to face
## don't count.

const SLACK := 0.001
const GJK_STEPS := 64
const WORLD_CACHE_MAX := 2048

## Each piece's shapes in world space from the last check, by item id:
## {"local": ModelShapes' array, "xform", "shapes"}. A drag checks the same
## kit over and over with only the moved pieces changed.
static var _world_cache := {}


## Overlap warnings. With `only` ({id: true}), just the pairs that involve
## one of those pieces.
static func check(doc: Dictionary, world: Dictionary, only: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var display: String = doc.get("units", "in")
	for pair in pairs(doc, world, only):
		var a: Dictionary = pair[0]
		var b: Dictionary = pair[1]
		out.append({
			"kind": "overlap",
			"ids": PackedStringArray([a["id"], b["id"]]),
			"message": "%s overlaps %s." % [
				(a["type"] as PartType).parts_label(a["item"]["params"], display),
				(b["type"] as PartType).parts_label(b["item"]["params"], display),
			],
		})
	return out


## The overlapping pairs as [entry, entry] (each {id, item, type, ...}). When
## `doc` holds only some of a kit's pieces, `parents` is the whole kit's
## (parents_of), so that a mount through a piece left out still counts.
static func pairs(doc: Dictionary, world: Dictionary, only: Dictionary = {}, parents: Dictionary = {}) -> Array:
	var out: Array = []
	var entries := _entries(doc, world, parents if not parents.is_empty() else parents_of(doc))
	# With `only`, the pairs with one of them in: [i, j] in the same order.
	var picked: Array[int] = []
	if not only.is_empty():
		for i in entries.size():
			if only.has(entries[i]["id"]):
				picked.append(i)
	var next := 0  # the first of `picked` past i
	for i in entries.size():
		while next < picked.size() and picked[next] <= i:
			next += 1
		var all := only.is_empty() or only.has(entries[i]["id"])
		for j in (range(i + 1, entries.size()) if all else picked.slice(next)):
			var a: Dictionary = entries[i]
			var b: Dictionary = entries[j]
			if a["parent"] == b["id"] or b["parent"] == a["id"]:
				continue
			if (a["carriers"] as Dictionary).has(b["id"]) or (b["carriers"] as Dictionary).has(a["id"]):
				continue
			if (a.has("steps") or b.has("steps")) and not _steps_meet(a, b):
				continue
			if (a["center"] as Vector3).distance_to(b["center"]) > float(a["radius"]) + float(b["radius"]):
				continue
			if _items_overlap(_near(_world_shapes(a), b), _near(_world_shapes(b), a)):
				out.append([a, b])
	return out


## Whether stairs or a ramp `it` (StageRules.STEPS) on the ground at its own
## placement is clear of the pieces of `doc` (at `world`'s transforms) it is
## checked against: those that aren't the stage's (pairs).
static func steps_clear(doc: Dictionary, world: Dictionary, it: Dictionary) -> bool:
	var p: Dictionary = it["placement"]
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(p["rot_y"]))), Vector3(float(p["x"]), 0.0, float(p["z"])))
	var e := _steps_entry(it, PartRegistry.get_type(it["type"]), xf)
	for other in _entries(doc, world, parents_of(doc)):
		if other["id"] == it["id"] or not _steps_meet(e, other):
			continue
		if (e["center"] as Vector3).distance_to(other["center"]) > float(e["radius"]) + float(other["radius"]):
			continue
		if _items_overlap(_near(e["shapes"], other), _near(_world_shapes(other), e)):
			return false
	return true


## The one shape stairs or a ramp `it` (StageRules.STEPS) at `xf` is checked
## by: a box over its footprint (its width × its run) from the ground up to
## its top (its height), its handrails and side rails left out, in world
## space with its bounds (as _world_shapes has them).
static func steps_shape(it: Dictionary, xf: Transform3D) -> Dictionary:
	var h := float(it["params"]["height"])
	var half := Vector3(float(it["params"]["width"]) * 0.5, h * 0.5, StageRules.steps_run(it["type"], it["params"]) * 0.5)
	var w := to_world({"type": "box", "center": Vector3(0.0, h * 0.5, 0.0), "half": half, "axes": [Vector3.RIGHT, Vector3.UP, Vector3.BACK]}, xf)
	var bd := bounds(w)
	w["bc"] = bd["center"]
	w["br"] = bd["radius"]
	w["box"] = box_of(w)
	return w


## Stairs or a ramp's entry (steps_shape at `xf`): marked "steps".
static func _steps_entry(it: Dictionary, t: PartType, xf: Transform3D) -> Dictionary:
	var shape := steps_shape(it, xf)
	return {
		"id": it["id"], "item": it, "type": t, "xform": xf, "center": shape["bc"], "radius": shape["br"],
		"parent": "", "carriers": {}, "shapes": [shape], "steps": true,
	}


## Whether entries `a` and `b`, one of them stairs or a ramp, are checked
## against each other: the other is no stairs, ramp or other stage piece.
static func _steps_meet(a: Dictionary, b: Dictionary) -> bool:
	var other: Dictionary = b if a.has("steps") else a
	return not other.has("steps") and (other["type"] as PartType).category != "stage"


## "a|b" keys (ids sorted) of the overlapping pairs.
static func pair_keys(doc: Dictionary, world: Dictionary, only: Dictionary = {}) -> Dictionary:
	var out := {}
	for pair in pairs(doc, world, only):
		out[key_of(pair[0]["id"], pair[1]["id"])] = true
	return out


static func key_of(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]


## id -> the id it is mounted on, for every mounted piece.
static func parents_of(doc: Dictionary) -> Dictionary:
	var out := {}
	for it in doc["items"]:
		if it["placement"].get("kind", "") == "mount":
			out[it["id"]] = it["placement"].get("parent", "")
	return out


static func _entries(doc: Dictionary, world: Dictionary, parents: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var xforms: Dictionary = world["xforms"]
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null or not xforms.has(it["id"]):
			continue
		if t.background:
			if StageRules.STEPS.has(t.id):
				out.append(_steps_entry(it, t, xforms[it["id"]]))
			continue
		var local := ModelShapes.bounds_of(t, it["params"])
		if local.is_empty():
			continue
		var xf: Transform3D = xforms[it["id"]]
		out.append({
			"id": it["id"], "item": it, "type": t, "xform": xf,
			"center": xf * (local["center"] as Vector3), "radius": local["radius"],
			"parent": parents.get(it["id"], ""),
			"carriers": _carriers(it["id"], parents) if t.category == "sound" else {},
		})
	return out


## Every piece `id` is mounted on, through any chain of mounts, as {id: true}.
static func _carriers(id: String, parents: Dictionary) -> Dictionary:
	var out := {}
	var cur: String = parents.get(id, "")
	while cur != "" and not out.has(cur):
		out[cur] = true
		cur = parents.get(cur, "")
	return out


## The world shapes of piece `item` (of type `t`, at `xform`), each with its
## bounding sphere ("bc", "br") and box ("box": an AABB), kept with those of
## the last check.
static func shapes_of(item: Dictionary, t: PartType, xform: Transform3D) -> Array:
	return _world_shapes({"id": item["id"], "item": item, "type": t, "xform": xform})


static func _world_shapes(e: Dictionary) -> Array:
	if e.has("shapes"):
		return e["shapes"]
	var xf: Transform3D = e["xform"]
	var local := ModelShapes.of(e["type"], e["item"]["params"])
	var kept: Dictionary = _world_cache.get(e["id"], {})
	if not kept.is_empty() and is_same(kept["local"], local) and kept["xform"] == xf:
		e["shapes"] = kept["shapes"]
		return e["shapes"]
	var shapes: Array = []
	var inset: float = (e["type"] as PartType).overlap_inset
	for s in local:
		var w := to_world(shrunk(s, inset) if inset > 0.0 else s, xf)
		var bd := bounds(w)
		w["bc"] = bd["center"]
		w["br"] = bd["radius"]
		w["box"] = box_of(w)
		shapes.append(w)
	if _world_cache.size() >= WORLD_CACHE_MAX:
		_world_cache.clear()
	_world_cache[e["id"]] = {"local": local, "xform": xf, "shapes": shapes}
	e["shapes"] = shapes
	return shapes


## The shapes that reach into the sphere around entry `other`, and into the
## box round that sphere: only those can touch any of its shapes. (A long
## box's sphere is wide: a canopy's roof or a scrim's sphere reaches the
## kit under it, its box doesn't.)
static func _near(shapes: Array, other: Dictionary) -> Array:
	var c: Vector3 = other["center"]
	var r: float = other["radius"]
	var round := AABB(c - Vector3.ONE * r, Vector3.ONE * r * 2.0)
	return shapes.filter(func(sh: Dictionary) -> bool:
		return (sh["bc"] as Vector3).distance_to(c) <= float(sh["br"]) + r and (sh["box"] as AABB).intersects(round))


static func _items_overlap(a: Array, b: Array) -> bool:
	for sa in a:
		for sb in b:
			if (sa["bc"] as Vector3).distance_to(sb["bc"]) > float(sa["br"]) + float(sb["br"]):
				continue
			if not (sa["box"] as AABB).intersects(sb["box"]):
				continue
			if shapes_overlap(sa, sb):
				return true
	return false


## The box round world shape `s` (to_world), its faces touching it.
static func box_of(s: Dictionary) -> AABB:
	var reach: Vector3
	var c: Vector3
	match s["type"]:
		"capsule":
			var a: Vector3 = s["a"]
			var b: Vector3 = s["b"]
			var r := Vector3.ONE * float(s["radius"])
			return AABB(a.min(b) - r, (a.max(b) - a.min(b)) + r * 2.0)
		"box":
			c = s["center"]
			var h: Vector3 = s["half"]
			var ax: Array = s["axes"]
			reach = ((ax[0] as Vector3) * h.x).abs() + ((ax[1] as Vector3) * h.y).abs() + ((ax[2] as Vector3) * h.z).abs()
		_:
			c = s["center"]
			var axis: Vector3 = s["axis"]
			var r := float(s["radius"])
			# A disc of radius r across the axis reaches r·sqrt(1 - axis²) along each world axis.
			var across := Vector3(sqrt(maxf(0.0, 1.0 - axis.x * axis.x)), sqrt(maxf(0.0, 1.0 - axis.y * axis.y)), sqrt(maxf(0.0, 1.0 - axis.z * axis.z)))
			reach = (axis * float(s["half_height"])).abs() + across * r
	return AABB(c - reach, reach * 2.0)


static func shapes_overlap(a: Dictionary, b: Dictionary) -> bool:
	var ba := bounds(a)
	var bb := bounds(b)
	if (ba["center"] as Vector3).distance_to(bb["center"]) > float(ba["radius"]) + float(bb["radius"]):
		return false
	if a["type"] == "capsule" and b["type"] == "capsule":
		return segment_distance(a["a"], a["b"], b["a"], b["b"]) < float(a["radius"]) + float(b["radius"]) - SLACK
	return gjk(shrunk(a, SLACK * 0.5), shrunk(b, SLACK * 0.5))


## A local shape moved into world space (rigid `xf`).
static func to_world(s: Dictionary, xf: Transform3D) -> Dictionary:
	match s["type"]:
		"capsule":
			return {"type": "capsule", "a": xf * (s["a"] as Vector3), "b": xf * (s["b"] as Vector3), "radius": s["radius"]}
		"box":
			return {
				"type": "box", "center": xf * (s["center"] as Vector3), "half": s["half"],
				"axes": [(xf.basis * (s["axes"][0] as Vector3)).normalized(), (xf.basis * (s["axes"][1] as Vector3)).normalized(), (xf.basis * (s["axes"][2] as Vector3)).normalized()],
			}
	return {
		"type": "cylinder", "center": xf * (s["center"] as Vector3),
		"axis": (xf.basis * (s["axis"] as Vector3)).normalized(),
		"radius": s["radius"], "half_height": s["half_height"],
	}


static func bounds(s: Dictionary) -> Dictionary:
	match s["type"]:
		"capsule":
			var a: Vector3 = s["a"]
			var b: Vector3 = s["b"]
			return {"center": (a + b) * 0.5, "radius": a.distance_to(b) * 0.5 + float(s["radius"])}
		"box":
			return {"center": s["center"], "radius": (s["half"] as Vector3).length()}
	var r: float = s["radius"]
	var h: float = s["half_height"]
	return {"center": s["center"], "radius": sqrt(r * r + h * h)}


static func contains(s: Dictionary, p: Vector3) -> bool:
	match s["type"]:
		"capsule":
			var a: Vector3 = s["a"]
			var ab: Vector3 = (s["b"] as Vector3) - a
			var t := 0.0 if ab.length_squared() < 1e-12 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			return p.distance_to(a + ab * t) <= float(s["radius"])
		"box":
			var v: Vector3 = p - (s["center"] as Vector3)
			var h: Vector3 = s["half"]
			for i in 3:
				if absf(v.dot(s["axes"][i])) > h[i] + 1e-9:
					return false
			return true
	var d: Vector3 = p - (s["center"] as Vector3)
	var ax: Vector3 = s["axis"]
	var along := d.dot(ax)
	if absf(along) > float(s["half_height"]) + 1e-9:
		return false
	return (d - ax * along).length() <= float(s["radius"]) + 1e-9


## The shape made `m` smaller all round.
static func shrunk(s: Dictionary, m: float) -> Dictionary:
	var o := s.duplicate()
	match s["type"]:
		"capsule":
			o["radius"] = maxf(float(s["radius"]) - m, 0.0)
		"box":
			var h: Vector3 = s["half"]
			o["half"] = Vector3(maxf(h.x - m, 0.0), maxf(h.y - m, 0.0), maxf(h.z - m, 0.0))
		_:
			o["radius"] = maxf(float(s["radius"]) - m, 0.0)
			o["half_height"] = maxf(float(s["half_height"]) - m, 0.0)
	return o


## The point of a shape furthest along `d`.
static func support(s: Dictionary, d: Vector3) -> Vector3:
	match s["type"]:
		"capsule":
			var a: Vector3 = s["a"]
			var b: Vector3 = s["b"]
			var p := a if a.dot(d) >= b.dot(d) else b
			var len := d.length()
			return p + d * (float(s["radius"]) / len) if len > 1e-12 else p
		"box":
			var p: Vector3 = s["center"]
			var h: Vector3 = s["half"]
			for i in 3:
				var ax: Vector3 = s["axes"][i]
				p += ax * (h[i] if ax.dot(d) >= 0.0 else -h[i])
			return p
	var ax: Vector3 = s["axis"]
	var along := d.dot(ax)
	var p: Vector3 = (s["center"] as Vector3) + ax * (float(s["half_height"]) if along >= 0.0 else -float(s["half_height"]))
	var side := d - ax * along
	var sl := side.length()
	if sl > 1e-12:
		p += side * (float(s["radius"]) / sl)
	return p


## True when two convex shapes share a point (GJK).
static func gjk(a: Dictionary, b: Dictionary) -> bool:
	var d: Vector3 = (bounds(a)["center"] as Vector3) - (bounds(b)["center"] as Vector3)
	if d.length_squared() < 1e-18:
		d = Vector3.RIGHT
	var p := support(a, d) - support(b, -d)
	var simplex: Array[Vector3] = [p]
	d = -p
	for i in GJK_STEPS:
		if d.length_squared() < 1e-24:
			return true
		p = support(a, d) - support(b, -d)
		if p.dot(d) <= 0.0:
			return false
		simplex.append(p)
		d = _next(simplex)
		if d == Vector3.ZERO:
			return true
	return false


## Moves the simplex to the part nearest the origin and returns the next
## search direction, or zero when the simplex holds the origin.
static func _next(s: Array[Vector3]) -> Vector3:
	match s.size():
		2:
			return _line(s)
		3:
			return _triangle(s)
	return _tetra(s)


static func _line(s: Array[Vector3]) -> Vector3:
	var a := s[1]
	var b := s[0]
	var ab := b - a
	var ao := -a
	if ab.dot(ao) > 0.0:
		var d := ab.cross(ao).cross(ab)
		return d if d.length_squared() > 1e-24 else Vector3.ZERO
	s.assign([a])
	return ao


static func _triangle(s: Array[Vector3]) -> Vector3:
	var a := s[2]
	var b := s[1]
	var c := s[0]
	var ab := b - a
	var ac := c - a
	var ao := -a
	var abc := ab.cross(ac)
	if abc.cross(ac).dot(ao) > 0.0:
		if ac.dot(ao) > 0.0:
			s.assign([c, a])
			var d := ac.cross(ao).cross(ac)
			return d if d.length_squared() > 1e-24 else Vector3.ZERO
		s.assign([b, a])
		return _line(s)
	if ab.cross(abc).dot(ao) > 0.0:
		s.assign([b, a])
		return _line(s)
	var side := abc.dot(ao)
	if side > 0.0:
		s.assign([c, b, a])
		return abc
	if side < 0.0:
		s.assign([b, c, a])
		return -abc
	return Vector3.ZERO


static func _tetra(s: Array[Vector3]) -> Vector3:
	var a := s[3]
	var b := s[2]
	var c := s[1]
	var d := s[0]
	var ab := b - a
	var ac := c - a
	var ad := d - a
	var ao := -a
	if ab.cross(ac).dot(ao) > 0.0:
		s.assign([c, b, a])
		return _triangle(s)
	if ac.cross(ad).dot(ao) > 0.0:
		s.assign([d, c, a])
		return _triangle(s)
	if ad.cross(ab).dot(ao) > 0.0:
		s.assign([b, d, a])
		return _triangle(s)
	return Vector3.ZERO


## Shortest distance between segments p1-q1 and p2-q2.
static func segment_distance(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var r := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 1e-12 and e <= 1e-12:
		return p1.distance_to(p2)
	if a <= 1e-12:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 1e-12:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var bb := d1.dot(d2)
			var denom := a * e - bb * bb
			s = clampf((bb * f - c * e) / denom, 0.0, 1.0) if denom > 1e-12 else 0.0
			t = (bb * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((bb - c) / a, 0.0, 1.0)
	return (p1 + d1 * s).distance_to(p2 + d2 * t)


## Two unit vectors at right angles to `axis` and to each other.
static func perpendicular(axis: Vector3) -> Array[Vector3]:
	var other := Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD
	var u := axis.cross(other).normalized()
	return [u, axis.cross(u).normalized()]
