class_name Reach
## Reach warnings for the drummer on the first throne. Hand strike points (the
## nearest part of their playing ring) must be within `hand_reach` of the
## nearer shoulder and no lower than `min_hand_y`; foot strike points within
## `foot_reach` of the nearer hip and at least 0.15 × height in front of it.
## A piece played "rarely" may sit a stretch further from the shoulder.
## Runs whether or not the figure is shown; no throne, no warnings.

const RARELY_STRETCH := 1.15


static func check(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var body := BodyDims.for_kit(doc, world)
	if body.is_empty():
		return out
	var xforms: Dictionary = world["xforms"]
	var display: String = doc.get("units", "in")
	var who := Units.format_length(body["height_cm"] / 100.0, display)
	for it in doc["items"]:
		var id: String = it["id"]
		var t := PartRegistry.get_type(it["type"])
		if t == null or not xforms.has(id) or it["type"] == "throne":
			continue
		var xf: Transform3D = xforms[id]
		var reach: float = body["hand_reach"]
		if Importance.of(doc, it) == "rarely":
			reach *= RARELY_STRETCH
		var bad := false
		for sp in t.strike_points(it["params"]):
			var pos: Vector3 = xf * (sp["pos"] as Vector3)
			var normal: Vector3 = (xf.basis * (sp["normal"] as Vector3)).normalized()
			if sp["limb"] == "foot":
				bad = bad or not _foot_ok(body, pos)
			else:
				bad = bad or not _hand_ok(body, reach, pos, normal, float(sp["ring"]))
		if bad:
			out.append({
				"kind": "reach",
				"ids": PackedStringArray([id]),
				"message": "%s is out of comfortable reach for a %s drummer." % [t.parts_label(it["params"], display), who],
			})
	return out


static func _hand_ok(body: Dictionary, reach: float, centre: Vector3, normal: Vector3, ring: float) -> bool:
	var best := INF
	for key in ["shoulder_l", "shoulder_r"]:
		best = minf(best, nearest_on_disc(centre, normal, ring, body[key]).distance_to(body[key]))
	# The highest point of the playing area must clear the lowest a hand goes.
	var top := centre.y + ring * sqrt(maxf(0.0, 1.0 - normal.y * normal.y))
	return best <= reach + 1e-6 and top >= float(body["min_hand_y"]) - 1e-6


static func _foot_ok(body: Dictionary, pos: Vector3) -> bool:
	var hip: Vector3 = body["hip_l"]
	if pos.distance_to(body["hip_r"]) < pos.distance_to(hip):
		hip = body["hip_r"]
	var flat := Vector2(pos.x - hip.x, pos.z - hip.z).length()
	var min_flat := 0.15 * float(body["height_cm"]) / 100.0
	return pos.distance_to(hip) <= float(body["foot_reach"]) + 1e-6 and flat >= min_flat - 1e-6


## The point of the disc (centre, normal, radius) nearest to `p`.
static func nearest_on_disc(centre: Vector3, normal: Vector3, radius: float, p: Vector3) -> Vector3:
	var d := p - centre
	var in_plane := d - normal * d.dot(normal)
	var dist := in_plane.length()
	if dist <= radius or dist < 1e-9:
		return centre + in_plane
	return centre + in_plane * (radius / dist)
