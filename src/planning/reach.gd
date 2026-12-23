class_name Reach
## Reach warnings for the drummer on the first throne. Hand strike points (the
## nearest part of their playing ring) must be within `hand_reach` of the
## nearer shoulder and no lower than `min_hand_y`; foot strike points within
## `foot_reach` of the nearer hip and at least FOOT_AHEAD × height in front of
## it. A piece played "rarely" may sit a stretch further from the shoulder.
## Runs whether or not the figure is shown; no throne, no warnings. point(),
## hand_reach() and out_of_reach() are the rule itself: the arrangement tips
## measure with them too, so the two can't disagree.

const RARELY_STRETCH := 1.15
## How far in front of the nearer hip, flat, a foot strike point must be, as
## a fraction of the drummer's height.
const FOOT_AHEAD := 0.15
## Round-off allowed on every rule.
const EPS := 1e-6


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
		var reach := hand_reach(body, Importance.of(doc, it))
		var bad := false
		for sp in t.strike_points(it["params"]):
			bad = bad or out_of_reach(point(body, xf, sp), body, reach)
		if bad:
			out.append({
				"kind": "reach",
				"ids": PackedStringArray([id]),
				"message": "%s is out of comfortable reach for a %s drummer." % [t.parts_label(it["params"], display), who],
			})
	return out


## How far the hands reach for a piece played `importance`: comfortable
## reach, or a stretch more for one played rarely.
static func hand_reach(body: Dictionary, importance: String) -> float:
	var reach: float = body["hand_reach"]
	return reach * RARELY_STRETCH if importance == "rarely" else reach


## Strike point `sp` of a piece placed at `xf`, measured against `body`:
## {"limb", "pos", "normal", "dist", "low", "behind"}, in world space. "dist"
## is from the nearest point of a hand point's playing ring to the nearer
## shoulder, or from a foot point to the nearer hip. "low" is how far the top
## of a hand point's ring is below min_hand_y, "behind" how far a foot point
## falls short of FOOT_AHEAD × height in front of the nearer hip (flat); each
## is below 0 when its rule is met, and -INF for the other limb.
static func point(body: Dictionary, xf: Transform3D, sp: Dictionary) -> Dictionary:
	var pos: Vector3 = xf * (sp["pos"] as Vector3)
	var normal: Vector3 = (xf.basis * (sp["normal"] as Vector3)).normalized()
	if sp["limb"] == "foot":
		var hip: Vector3 = body["hip_l"]
		if pos.distance_to(body["hip_r"]) < pos.distance_to(hip):
			hip = body["hip_r"]
		var flat := Vector2(pos.x - hip.x, pos.z - hip.z).length()
		var min_flat := FOOT_AHEAD * float(body["height_cm"]) / 100.0
		return {"limb": "foot", "pos": pos, "normal": normal, "dist": pos.distance_to(hip),
			"low": -INF, "behind": min_flat - flat}
	var ring := float(sp["ring"])
	var best := INF
	for key in ["shoulder_l", "shoulder_r"]:
		best = minf(best, nearest_on_disc(pos, normal, ring, body[key]).distance_to(body[key]))
	# The highest point of the playing area must clear the lowest a hand goes.
	var top := pos.y + ring * sqrt(maxf(0.0, 1.0 - normal.y * normal.y))
	return {"limb": "hand", "pos": pos, "normal": normal, "dist": best,
		"low": float(body["min_hand_y"]) - top, "behind": -INF}


## Whether point() `p` is out of comfortable reach, the hands reaching
## `reach` (hand_reach()): what the warning says.
static func out_of_reach(p: Dictionary, body: Dictionary, reach: float) -> bool:
	return past_reach(p, body, reach) or float(p["low"]) > EPS or float(p["behind"]) > EPS


## Whether point() `p` is further away than the hands reach (`reach`) or,
## for a foot, than foot_reach.
static func past_reach(p: Dictionary, body: Dictionary, reach: float) -> bool:
	var limit: float = body["foot_reach"] if p["limb"] == "foot" else reach
	return float(p["dist"]) > limit + EPS


## The point of the disc (centre, normal, radius) nearest to `p`.
static func nearest_on_disc(centre: Vector3, normal: Vector3, radius: float, p: Vector3) -> Vector3:
	var d := p - centre
	var in_plane := d - normal * d.dot(normal)
	var dist := in_plane.length()
	if dist <= radius or dist < 1e-9:
		return centre + in_plane
	return centre + in_plane * (radius / dist)
