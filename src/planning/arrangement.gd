class_name Arrangement
## Measures every playable piece against the zone its importance asks for,
## around the drummer on the first throne. Distances, sides and angles are
## taken in the throne's frame (facing -Z, left is -X), so turning or moving
## the whole kit changes nothing. Orphans, pieces that aren't playable and a
## kit with no throne are left out.

## Zones, weights (Importance.WEIGHTS) and limits are the spec's starting
## values: my call, tuned against the starter kits.
## Hand zones as a fraction of hand_reach; feet use foot_reach for every value.
const HAND_ZONE := {"every_bar": 0.75, "often": 0.90, "sometimes": 1.0, "rarely": Reach.RARELY_STRETCH}
## A stick-played head sits from elbow - BAND_BELOW to elbow + BAND_ABOVE.
const BAND_BELOW := 0.15
const BAND_ABOVE := 0.10
const CYMBAL_ABOVE_SHOULDER := 0.25
const MAX_AWAY_DEG := 25.0
## Effort per degree past MAX_AWAY_DEG, in the same units as 1 cm.
const CM_PER_DEG := 0.5
## Within this of the side line a piece is in the middle.
const MIDDLE_M := 0.10
const STICK_DRUMS := ["snare_drum", "side_snare", "rack_tom", "floor_tom", "mesh_pad", "roto_tom", "timbales", "tube_toms"]
const ANGLED := ["snare_drum", "side_snare", "rack_tom", "floor_tom", "mesh_pad", "roto_tom", "timbales", "tube_toms", "ride_cymbal", "crash_ride_cymbal", "ride_pad", "hihat_cymbals", "hihat_pad"]
## Capped above the shoulder, like every type in the "cymbals" category.
const _CAPPED_PADS := ["cymbal_pad", "ride_pad", "hihat_pad"]
const _SIDE_ORDER := {"left": 0, "middle": 1, "right": 2}


## {} with no throne, else {"body", "line_x", "pieces"}: one entry per playable
## item that has a place. An entry's "dist", "zone", "over" and "limb" are its
## worst strike point's; "centre" is the mean of them all.
static func measure(doc: Dictionary, world: Dictionary) -> Dictionary:
	var body := BodyDims.for_kit(doc, world)
	if body.is_empty():
		return {}
	var xforms: Dictionary = world["xforms"]
	var orphans: PackedStringArray = world["orphans"]
	var display: String = doc.get("units", "in")
	var pieces: Array[Dictionary] = []
	for it in doc["items"]:
		var id: String = it["id"]
		if not xforms.has(id) or orphans.has(id) or not Importance.playable(it["type"]):
			continue
		pieces.append(_measure_piece(doc, it, xforms[id], body, display))
	var line_x := _line_x(pieces)
	for e in pieces:
		e["dx"] = e["local"].x - line_x
		e["side"] = "middle" if absf(e["dx"]) <= MIDDLE_M else ("left" if e["dx"] < 0.0 else "right")
	return {"body": body, "line_x": line_x, "pieces": pieces}


static func effort(measured: Dictionary) -> float:
	var total := 0.0
	for e in measured.get("pieces", []):
		total += float(e["effort"])
	return total


static func entry(measured: Dictionary, id: String) -> Dictionary:
	for e in measured.get("pieces", []):
		if e["id"] == id:
			return e
	return {}


## {"id", "label", "importance"} for every entry: left, then middle, then
## right, nearest first within each.
static func pieces_in_order(measured: Dictionary) -> Array[Dictionary]:
	var sorted: Array = measured.get("pieces", []).duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["side"] != b["side"]:
			return _SIDE_ORDER[a["side"]] < _SIDE_ORDER[b["side"]]
		return a["dist"] < b["dist"])
	var out: Array[Dictionary] = []
	for e in sorted:
		out.append({"id": e["id"], "label": e["label"], "importance": e["importance"]})
	return out


static func _measure_piece(doc: Dictionary, it: Dictionary, xf: Transform3D, body: Dictionary, display: String) -> Dictionary:
	var type_id: String = it["type"]
	var t := PartRegistry.get_type(type_id)
	var importance := Importance.of(doc, it)
	var reach: float = body["hand_reach"]
	var sum := Vector3.ZERO
	var points := t.strike_points(it["params"])
	var worst := {}
	for sp in points:
		var pos: Vector3 = xf * (sp["pos"] as Vector3)
		var normal: Vector3 = (xf.basis * (sp["normal"] as Vector3)).normalized()
		sum += pos
		var foot: bool = sp["limb"] == "foot"
		var zone: float = body["foot_reach"] if foot else HAND_ZONE[importance] * reach
		var left: Vector3 = body["hip_l" if foot else "shoulder_l"]
		var right: Vector3 = body["hip_r" if foot else "shoulder_r"]
		var dist: float
		if foot:
			dist = minf(pos.distance_to(left), pos.distance_to(right))
		else:
			var ring := float(sp["ring"])
			dist = minf(Reach.nearest_on_disc(pos, normal, ring, left).distance_to(left),
				Reach.nearest_on_disc(pos, normal, ring, right).distance_to(right))
		if worst.is_empty() or dist / zone > worst["dist"] / worst["zone"]:
			worst = {"limb": "foot" if foot else "hand", "dist": dist, "zone": zone, "normal": normal}

	var centre := sum / points.size()
	var to_local := (body["xform"] as Transform3D).affine_inverse()
	var over := maxf(0.0, worst["dist"] - worst["zone"])
	var close := importance == "every_bar" or importance == "often"
	var height_off := _height_off(t, centre.y, body) if close else 0.0

	var mid: Vector3 = (body["shoulder_l"] + body["shoulder_r"]) * 0.5
	var n: Vector3 = to_local.basis * (worst["normal"] as Vector3)
	var a: Vector3 = to_local.basis * (centre - mid)
	var angle_away := rad_to_deg(atan2(Vector2(n.x, n.z).dot(Vector2(a.x, a.z).normalized()), n.y))
	var angle_off := maxf(0.0, angle_away - MAX_AWAY_DEG) if close and ANGLED.has(type_id) else 0.0

	return {
		"id": it["id"],
		"type": type_id,
		"label": t.parts_label(it["params"], display),
		"importance": importance,
		"limb": worst["limb"],
		"centre": centre,
		"local": to_local * centre,
		"dist": worst["dist"],
		"zone": worst["zone"],
		"over": over,
		"height_off": height_off,
		"angle_away": angle_away,
		"angle_off": angle_off,
		"effort": Importance.WEIGHTS[importance] * (over * 100.0 + absf(height_off) * 100.0 + angle_off * CM_PER_DEG),
	}


## How far `y` is above (+) or below (-) where this type should sit; 0 inside
## its band or for a type no rule names.
static func _height_off(t: PartType, y: float, body: Dictionary) -> float:
	var shoulder: float = body["shoulder_l"].y
	if STICK_DRUMS.has(t.id):
		var elbow: float = shoulder - float(body["upper_arm"])
		return y - clampf(y, elbow - BAND_BELOW, elbow + BAND_ABOVE)
	if t.category == "cymbals" or _CAPPED_PADS.has(t.id):
		return maxf(0.0, y - (shoulder + CYMBAL_ABOVE_SHOULDER))
	return 0.0


## The local x of the side line: the Every bar hand drum (or mesh pad) nearest
## the throne's centre line, else the centre line itself.
static func _line_x(pieces: Array[Dictionary]) -> float:
	var best := INF
	for e in pieces:
		if e["importance"] != "every_bar" or e["limb"] != "hand":
			continue
		if e["type"] != "mesh_pad" and PartRegistry.get_type(e["type"]).category != "drums":
			continue
		if absf(e["local"].x) < absf(best):
			best = e["local"].x
	return 0.0 if best == INF else best
