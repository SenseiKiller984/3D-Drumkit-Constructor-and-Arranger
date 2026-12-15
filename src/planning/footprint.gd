class_name Footprint
## The floor area a kit covers: the union of each counted piece's built bounds
## seen from above (XZ, metres). Pieces with `in_footprint = false` (the rug)
## are left out. Bounds are cached by type and parameters.

static var _boxes := {}


static func compute(doc: Dictionary, world: Dictionary) -> Rect2:
	var xforms: Dictionary = world.get("xforms", {})
	var out := Rect2()
	var has := false
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null or not t.in_footprint or not xforms.has(it["id"]):
			continue
		var box := local_box(t, it["params"])
		if box.size == Vector3.ZERO:
			continue
		var w: AABB = (xforms[it["id"]] as Transform3D) * box
		var r := Rect2(w.position.x, w.position.z, w.size.x, w.size.z)
		out = out.merge(r) if has else r
		has = true
	return out


## A piece's built bounds in its own space.
static func local_box(t: PartType, params: Dictionary) -> AABB:
	var key := (t.id + JSON.stringify(params, "", true)).hash()
	if not _boxes.has(key):
		# Planning ignores the detail level: always measure the Normal model.
		var n := Detail.build_normal(t, params)
		_boxes[key] = MeshKit.aabb_of(n)
		n.free()
	return _boxes[key]


## "182 × 156 cm" or "72 × 61 in" (width × depth), or "—" for an empty kit.
static func label(r: Rect2, display: String) -> String:
	if r.size.x <= 0.0 and r.size.y <= 0.0:
		return "—"
	var unit := Units.CM if display == Units.CM else Units.IN
	return "%s × %s %s" % [
		Units.trim(Units.from_m(r.size.x, unit), 0),
		Units.trim(Units.from_m(r.size.y, unit), 0),
		unit,
	]
