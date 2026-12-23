class_name Arrangement
## Measures every playable piece against the zone its importance asks for,
## around the drummer on the first throne. Distances, sides and angles are
## taken in the throne's frame (facing -Z, left is -X), so turning or moving
## the whole kit changes nothing. Orphans, pieces that aren't playable and a
## kit with no throne are left out. tips() says what is worth changing, from
## those entries.

## Zones, weights (Importance.WEIGHTS) and limits are the spec's starting
## values: my call, tuned against the starter kits. Every strike point is
## measured with Reach's own rule (Reach.point), so a piece the reach warning
## names always gets a tip, however small.
## Hand zones as a fraction of hand_reach; feet use foot_reach for every value,
## and must be in front of the hip as Reach asks.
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
## Smaller changes than these get no tip.
const MIN_CHANGE_M := 0.03
const MIN_CHANGE_DEG := 3.0
## A swap must lower the effort by at least this much.
const MIN_SWAP_GAIN := 3.0
const MAX_TIPS := 8
const NO_TIPS := "Your kit suits how you play it."
const NO_THRONE := "Add a throne so the tips know where you sit."
const STALE_FIX := "That no longer fits; the tips have been updated."
const LOCKED := "It's locked."


## {} with no throne, else {"body", "line_x", "pieces"}: one entry per playable
## item that has a place. An entry's "dist", "zone", "over" and "limb" are its
## worst strike point's; "centre" is the mean of them all. "behind" is how far
## its feet fall short of being in front of the hip and "low" how far its
## hands' playing area is below the lowest a hand goes (Reach's rules; 0 when
## met, "behind_by" and "low_by" the same below 0). "past_reach" says Reach
## finds it too far away, "warned" that Reach warns about it for any reason.
static func measure(doc: Dictionary, world: Dictionary) -> Dictionary:
	var body := BodyDims.for_kit(doc, world)
	if body.is_empty():
		return {}
	var display: String = doc.get("units", "in")
	var pieces: Array[Dictionary] = []
	for it in doc["items"]:
		var e := _entry_of(doc, world, it, body, display)
		if not e.is_empty():
			pieces.append(e)
	var line_x := side_line(pieces)
	for e in pieces:
		_set_side(e, line_x)
	return {"body": body, "line_x": line_x, "pieces": pieces}


## Piece `id`'s entry as measure() gives it, for `doc` and `world` with the
## body and side line of `measured`: for a change that moves a few pieces
## and not the throne. {} when the piece has no place or isn't playable.
static func measure_piece(doc: Dictionary, world: Dictionary, measured: Dictionary, id: String) -> Dictionary:
	var e := _entry_of(doc, world, KitDoc.find_item(doc, id), measured["body"], doc.get("units", "in"))
	if not e.is_empty():
		_set_side(e, measured["line_x"])
	return e


## How far a piece of `type_id` with its centre at height `y` is above (+) or
## below (-) where it should sit for `body`; 0 inside its band or for a type
## no height rule names. The rule is the one an Every bar or Often entry's
## "height_off" uses.
static func height_off(type_id: String, y: float, body: Dictionary) -> float:
	var t := PartRegistry.get_type(type_id)
	return _height_off(t, y, body) if t != null else 0.0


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


## The tips, biggest first, at most MAX_TIPS (those about pieces the reach
## warning names kept first) and at most one per piece: swaps, then in_front,
## too_far, height and angle. Each is {"kind", "ids", "text",
## "rank", "locked", "fix"}: ids[0] is the piece it is about (a swap's ids are
## [less played, more played]), rank is the effort it accounts for, and fix
## starts empty. [] with no throne. Pass `measured` when measure() has already
## run.
static func tips(doc: Dictionary, world: Dictionary, measured: Dictionary = {}) -> Array[Dictionary]:
	if measured.is_empty():
		measured = measure(doc, world)
	var out: Array[Dictionary] = []
	if measured.is_empty():
		return out
	var display: String = doc.get("units", "in")
	var swapped := {}
	for s in _swaps(measured["pieces"]):
		var less: Dictionary = s["less"]
		var more: Dictionary = s["more"]
		swapped[less["id"]] = true
		swapped[more["id"]] = true
		out.append(_tip(doc, "swap", [less["id"], more["id"]],
			"%s: you %s play it, but it has a better spot than the %s. Swap them." % [less["label"], _how_often(less), more["label"]],
			s["gain"]))
	for e in measured["pieces"]:
		if not swapped.has(e["id"]):
			var tip := _piece_tip(doc, e, display)
			if not tip.is_empty():
				out.append(tip)
	var by_rank := func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] > b["rank"]
	out.sort_custom(by_rank)
	if out.size() > MAX_TIPS:
		# Tips about pieces the reach warning names are kept first, so the
		# page never leaves one out for a smaller tip.
		var warned := {}
		for e in measured["pieces"]:
			if e["warned"]:
				warned[e["id"]] = true
		var kept: Array[Dictionary] = []
		for first in [true, false]:
			for tip in out:
				var about := false
				for id in tip["ids"]:
					about = about or warned.has(id)
				if about == first and kept.size() < MAX_TIPS:
					kept.append(tip)
		kept.sort_custom(by_rank)
		out = kept
	return out


## Pieces of one group can trade places; "" never swaps.
static func swap_group(type_id: String) -> String:
	var t := PartRegistry.get_type(type_id)
	if t == null:
		return ""
	match t.category:
		"drums":
			return type_id
		"cymbals":
			return "" if type_id == "hihat_cymbals" or type_id == "clash_cymbals" else "cymbal"
		"percussion":
			return "percussion"
	match type_id:
		"mesh_pad":
			return "mesh_pad"
		"cymbal_pad", "ride_pad":
			return "cymbal_pad"
	return ""


## [{"less", "more", "gain"}]: pairs on the same side where the less played
## piece is nearer and the more played one is past its zone, biggest gain
## first, each piece in one pair at most. The gain counts reach only, as if the
## two traded centres.
static func _swaps(pieces: Array) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for more in pieces:
		var group := swap_group(more["type"])
		if group == "" or more["side"] == "middle" or more["limb"] == "foot" or more["over"] <= 0.0:
			continue
		var w_more: float = Importance.WEIGHTS[more["importance"]]
		for less in pieces:
			var w_less: float = Importance.WEIGHTS[less["importance"]]
			if w_less >= w_more or less["side"] != more["side"] or less["limb"] == "foot" \
					or less["dist"] >= more["dist"] or swap_group(less["type"]) != group:
				continue
			var before: float = w_more * more["over"] + w_less * less["over"]
			var after: float = w_more * maxf(0.0, less["dist"] - more["zone"]) \
				+ w_less * maxf(0.0, more["dist"] - less["zone"])
			var gain := (before - after) * 100.0
			if gain >= MIN_SWAP_GAIN:
				found.append({"less": less, "more": more, "gain": gain})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["gain"] > b["gain"])
	var taken := {}
	var out: Array[Dictionary] = []
	for s in found:
		var a: String = s["less"]["id"]
		var b: String = s["more"]["id"]
		if not taken.has(a) and not taken.has(b):
			taken[a] = true
			taken[b] = true
			out.append(s)
	return out


## The one tip about a piece on its own, {} when nothing is worth changing.
## Whatever Reach warns about always gets one, under the 3 cm too: a foot not
## in front of the hip (that tip wins), a piece past reach, and a playing area
## below the lowest a hand goes, which is out of easy reach as well.
static func _piece_tip(doc: Dictionary, e: Dictionary, display: String) -> Dictionary:
	var weight: float = Importance.WEIGHTS[e["importance"]]
	var behind: float = e["behind"]
	if behind > Reach.EPS:
		return _tip(doc, "in_front", [e["id"]], "%s: %s further forward would put it in front of your hip."
			% [e["label"], _short(behind, display)], weight * behind * 100.0)
	var over: float = e["over"]
	if over >= MIN_CHANGE_M or e["past_reach"]:
		return _too_far(doc, e, over, display)
	var off: float = e["height_off"]
	if absf(off) >= MIN_CHANGE_M:
		# Only stick drums have a floor to their band; the rest are only capped.
		var text := "%s: %s %s would put it at elbow height." if STICK_DRUMS.has(e["type"]) \
			else "%s: %s %s would save lifting your arm."
		return _tip(doc, "height", [e["id"]], text
			% [e["label"], _short(absf(off), display), "lower" if off > 0.0 else "higher"],
			weight * absf(off) * 100.0)
	if e["low"] > Reach.EPS:
		return _too_far(doc, e, maxf(over, e["low"]), display)
	var angle: float = e["angle_off"]
	if angle >= MIN_CHANGE_DEG:
		return _tip(doc, "angle", [e["id"]], "%s: tilt it %d° toward you so the stick meets it flat."
			% [e["label"], roundi(angle)], weight * angle * CM_PER_DEG)
	return {}


## The too_far tip about entry `e`, `distance` out of easy reach.
static func _too_far(doc: Dictionary, e: Dictionary, distance: float, display: String) -> Dictionary:
	return _tip(doc, "too_far", [e["id"]], "%s: you play it %s, and it's %s past easy reach."
		% [e["label"], _how_often(e), _short(distance, display)], Importance.WEIGHTS[e["importance"]] * distance * 100.0)


## A distance in the kit's units, at least 1 cm or 1 in, so a piece the reach
## warning names is never "0 cm" out.
static func _short(metres: float, display: String) -> String:
	return Units.format_short(maxf(metres, Units.to_m(1.0, display)), display)


static func _how_often(e: Dictionary) -> String:
	return String(Importance.LABELS[e["importance"]]).to_lower()


static func _tip(doc: Dictionary, kind: String, ids: Array, text: String, rank: float) -> Dictionary:
	var locked := false
	for id in ids:
		locked = locked or _locked(doc, id)
	return {"kind": kind, "ids": PackedStringArray(ids), "text": text, "rank": rank, "locked": locked, "fix": []}


## Whether item `id`, or anything it is mounted on, is locked.
static func _locked(doc: Dictionary, id: String) -> bool:
	var it := KitDoc.find_item(doc, id)
	while not it.is_empty():
		if it.get("locked", false):
			return true
		if it["placement"]["kind"] != "mount":
			return false
		it = KitDoc.find_item(doc, it["placement"]["parent"])
	return false


## Item `it`'s entry without its side, {} when it has no place in `world` or
## isn't playable.
static func _entry_of(doc: Dictionary, world: Dictionary, it: Dictionary, body: Dictionary, display: String) -> Dictionary:
	if it.is_empty():
		return {}
	var id: String = it["id"]
	var xforms: Dictionary = world["xforms"]
	if not xforms.has(id) or (world["orphans"] as PackedStringArray).has(id) or not Importance.playable(it["type"]):
		return {}
	return _measure_piece(doc, it, xforms[id], body, display)


static func _set_side(e: Dictionary, line_x: float) -> void:
	e["dx"] = e["local"].x - line_x
	e["side"] = "middle" if absf(e["dx"]) <= MIDDLE_M else ("left" if e["dx"] < 0.0 else "right")


static func _measure_piece(doc: Dictionary, it: Dictionary, xf: Transform3D, body: Dictionary, display: String) -> Dictionary:
	var type_id: String = it["type"]
	var t := PartRegistry.get_type(type_id)
	var importance := Importance.of(doc, it)
	var reach: float = body["hand_reach"]
	var warn_reach := Reach.hand_reach(body, importance)
	var sum := Vector3.ZERO
	var points := t.strike_points(it["params"])
	var worst := {}
	var low := -INF
	var behind := -INF
	var past := false
	var warned := false
	for sp in points:
		var p := Reach.point(body, xf, sp)
		sum += p["pos"] as Vector3
		var foot: bool = p["limb"] == "foot"
		var zone: float = body["foot_reach"] if foot else HAND_ZONE[importance] * reach
		var dist: float = p["dist"]
		if worst.is_empty() or dist / zone > worst["dist"] / worst["zone"]:
			worst = {"limb": p["limb"], "dist": dist, "zone": zone, "normal": p["normal"]}
		low = maxf(low, p["low"])
		behind = maxf(behind, p["behind"])
		past = past or Reach.past_reach(p, body, warn_reach)
		warned = warned or Reach.out_of_reach(p, body, warn_reach)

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
		"behind": maxf(0.0, behind),
		"behind_by": behind,
		"low": maxf(0.0, low),
		"low_by": low,
		"past_reach": past,
		"warned": warned,
		"height_off": height_off,
		"angle_away": angle_away,
		"angle_off": angle_off,
		# Too low to reach and outside the height band are one problem: a
		# stick drum below the lowest a hand goes is further below its band.
		"effort": Importance.WEIGHTS[importance] * ((over + maxf(absf(height_off), maxf(0.0, low)) + maxf(0.0, behind)) * 100.0
			+ angle_off * CM_PER_DEG),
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


## The local x of the side line among measured entries `pieces`: the Every
## bar hand drum (or mesh pad) nearest the throne's centre line, else the
## centre line itself.
static func side_line(pieces: Array) -> float:
	var best := INF
	for e in pieces:
		if e["importance"] != "every_bar" or e["limb"] != "hand":
			continue
		if e["type"] != "mesh_pad" and PartRegistry.get_type(e["type"]).category != "drums":
			continue
		if absf(e["local"].x) < absf(best):
			best = e["local"].x
	return 0.0 if best == INF else best
