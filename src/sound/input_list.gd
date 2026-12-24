class_name InputList
## What each mic and DI box picks up, worked out from where it points, the rows
## of the patch and the summary of what is used.

## Short names for the pieces; others go by their parts label, and toms are
## numbered (see _labels).
const SHORT := {
	"kick_drum": "Kick", "sub_kick": "Sub-kick", "snare_drum": "Snare", "side_snare": "Side snare",
	"hihat_cymbals": "Hi-hat", "ride_cymbal": "Ride",
}

const _TOMS := ["rack_tom", "tube_toms", "roto_tom", "cocktail_drum", "gong_drum"]
const _FLOOR_TOM := "floor_tom"
const _STANDS := {
	"short_boom_mic_stand": "Short boom", "boom_mic_stand": "Boom stand",
	"overhead_boom_stand": "Overhead stand", "round_base_mic_stand": "Round base",
}
const _CONE := 30.0  # degrees off the front's line a mic still hears
const _NEAR := 1.0  # how far a mic picks a piece out
const _ROOM := 1.5  # nothing within this is the room
const _TIE := 1e-4  # metres off the line that count as the same
const _RIM_STEPS := 6  # Newton steps to a disc's nearest rim point
const _MOUTH_NEAR := 0.3
const _OVERHEAD_DOWN := -0.5  # an overhead's front points at least this steeply down
const _OVERHEAD_RISE := 0.3  # and at least this far above the cymbals


## What piece `id` (a mic or DI box) picks up: {"piece": its id or "", "label"}.
static func pickup(doc: Dictionary, world: Dictionary, id: String) -> Dictionary:
	return _pickup(_scene(doc, world), id)


## pickup() for each of `ids`, as {id: its pickup}, working the kit out once.
## A caller that has them already can pass `placed` (MicCables.placed_ids) and
## `strikes` (id -> that piece's strike_points).
static func pickups(doc: Dictionary, world: Dictionary, ids: Array, placed: Dictionary = {}, strikes: Dictionary = {}) -> Dictionary:
	var scene := _scene(doc, world, placed, strikes)
	var out := {}
	for id in ids:
		out[id] = _pickup(scene, id)
	return out


## id -> short name ("Kick", "Tom 1", or else the parts label) for every
## placed piece.
static func labels(doc: Dictionary, world: Dictionary) -> Dictionary:
	return _scene(doc, world)["labels"]


## One row per mic and DI box that is placed: {"id", "input", "picks_up", "mic",
## "held_by", "cable"}. Plugged ones first, by what they are plugged into (in kit
## order) and input; unplugged ones last.
static func rows(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var scene := _scene(doc, world)
	var order := {}
	for i in doc["items"].size():
		order[doc["items"][i]["id"]] = i
	var cables := {}
	for run in MicCables.runs(doc, world):
		if run["kind"] == "xlr":
			cables[run["from"]] = MicCables.length_label(run["standard"], doc.get("units", "in"))
	var sorted: Array = []  # [target's place, input, own place, row]
	for src in Patch.sources(doc):
		var it := KitDoc.find_item(doc, src["id"])
		if not MicCables.is_placed(doc, world, it):
			continue
		var plugged: bool = src["to"] != ""
		var input := "—"
		if plugged:
			input = str(src["input"])
			if src["width"] > 1:
				input += "–%d" % (src["input"] + src["width"] - 1)
		sorted.append([order[src["to"]] if plugged else order.size(), src["input"] if plugged else 0, order[src["id"]], {
			"id": src["id"], "input": input, "picks_up": _pickup(scene, src["id"])["label"],
			"mic": PartRegistry.get_type(it["type"]).name, "held_by": _held_by(doc, it),
			"cable": cables.get(src["id"], "not plugged in"),
		}])
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return a.slice(0, 3) < b.slice(0, 3))
	var out: Array[Dictionary] = []
	for s in sorted:
		out.append(s[3])
	return out


## "12 of 16 console channels · 12 of 16 stage box inputs", either half alone
## when there is only one kind.
static func summary(doc: Dictionary) -> String:
	var channels := 0
	var on_desks := 0
	var box_inputs := 0
	var on_boxes := 0
	var boxes := {}
	for it in doc["items"]:
		if it["type"] == "mixing_console":
			channels += MixingConsole.channels(it["params"])
			on_desks += Patch.console_inputs(doc, it["id"])
		elif it["type"] == "stage_box":
			box_inputs += StageBox.inputs(it["params"])
			boxes[it["id"]] = true
	for src in Patch.sources(doc):
		if boxes.has(src["to"]):
			on_boxes += int(src["width"])
	var parts := PackedStringArray()
	if channels > 0:
		parts.append("%d of %d console channels" % [on_desks, channels])
	if box_inputs > 0:
		parts.append("%d of %d stage box inputs" % [on_boxes, box_inputs])
	return "Nothing to plug into yet." if parts.is_empty() else " · ".join(parts)


## What pickups are worked out against, once for all the mics: {"doc", "world",
## "labels" (id -> short name), "points" (where pieces are played, {"piece", "pos",
## and for a head or cymbal "normal" and "radius"}),
## "overhead_y" (an overhead's front is this high or higher), "frame" (world to the
## drummer's frame), "mouth" (world, or null with no throne)}.
static func _scene(doc: Dictionary, world: Dictionary, placed: Dictionary = {}, strikes: Dictionary = {}) -> Dictionary:
	var body := BodyDims.for_kit(doc, world)
	var frame: Transform3D = Transform3D.IDENTITY if body.is_empty() else (body["xform"] as Transform3D).affine_inverse()
	var points: Array[Dictionary] = []
	var cymbal_top := -INF
	var top := -INF
	if placed.is_empty():
		placed = MicCables.placed_ids(doc, world)
	for it in doc["items"]:
		if not placed.has(it["id"]):
			continue
		var t := PartRegistry.get_type(it["type"])
		var struck: Array = strikes[it["id"]] if strikes.has(it["id"]) else t.strike_points(it["params"])
		var xform: Transform3D = world["xforms"][it["id"]]
		for local in _played(t, it["params"], struck):
			var pos: Vector3 = xform * (local["pos"] as Vector3)
			var point := {"piece": it["id"], "pos": pos}
			if local.has("radius"):
				point["normal"] = (xform.basis * (local["normal"] as Vector3)).normalized()
				point["radius"] = local["radius"]
			points.append(point)
			top = maxf(top, pos.y)
			if t.category == "cymbals":
				cymbal_top = maxf(cymbal_top, pos.y)
	# Above the cymbals, or above everything in a kit that has none.
	var over := cymbal_top if cymbal_top > -INF else top
	var overhead_y := INF if over == -INF else over + _OVERHEAD_RISE
	return {"doc": doc, "world": world, "labels": _labels(doc, world, frame, placed), "points": points,
		"overhead_y": overhead_y, "frame": frame, "mouth": null if body.is_empty() else _mouth(body)}


## Where piece `t` is played, in its own space: its strike points but for the
## footboards, and the bass drum's batter head, as {"pos"}. A head or cymbal
## played by hand is a disc: "normal" and "radius" as well.
static func _played(t: PartType, params: Dictionary, struck: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if t is KickDrum:
		out.append({"pos": (t as KickDrum).batter_centre(params)})
	for sp in struck:
		if sp["limb"] == "foot":
			continue
		if sp["limb"] == "hand" and float(sp.get("radius", 0.0)) > 0.0:
			out.append({"pos": sp["pos"], "normal": sp.get("normal", Vector3.UP), "radius": float(sp["radius"])})
		else:
			out.append({"pos": sp["pos"]})
	return out


## The drummer's mouth in the world, until BodyDims gives it.
static func _mouth(body: Dictionary) -> Vector3:
	var xform: Transform3D = body["xform"]
	var h: float = body["height_cm"] / 100.0
	var seat: float = body["seat_y"] - xform.origin.y
	return xform * Vector3(0, seat + 0.405 * h, -0.07 * h)


static func _pickup(scene: Dictionary, id: String) -> Dictionary:
	var doc: Dictionary = scene["doc"]
	var world: Dictionary = scene["world"]
	var it := KitDoc.find_item(doc, id)
	if not MicCables.is_placed(doc, world, it):
		return _found("", "nothing")
	if it["type"] == "di_box":
		var source: String = it["params"]["source"]
		return _found(source, scene["labels"][source]) if scene["labels"].has(source) else _found("", "nothing")
	if it["type"] == "sub_kick":
		return _found("", SHORT["sub_kick"])
	if not Microphone.is_mic(it["type"]):
		return _found("", "nothing")
	var front: Dictionary = (PartRegistry.get_type(it["type"]) as Microphone).front(it["params"])
	var xform: Transform3D = world["xforms"][id]
	var pos: Vector3 = xform * (front["pos"] as Vector3)
	var dir: Vector3 = (xform.basis * (front["dir"] as Vector3)).normalized()
	if it["type"] == "vocal_mic" and scene["mouth"] != null and _hears(pos, dir, scene["mouth"], _MOUTH_NEAR):
		return _found("", "Vocal")
	if pos.y >= scene["overhead_y"] and dir.y < _OVERHEAD_DOWN:
		return _found("", "Overhead L" if ((scene["frame"] as Transform3D) * pos).x < 0.0 else "Overhead R")
	var best := ""
	var best_off := INF
	var best_far := INF
	var nearest := INF
	for point in scene["points"]:
		# The room is judged by the middles of where pieces are played.
		nearest = minf(nearest, pos.distance_to(point["pos"]))
		var at := _heard_at(pos, dir, point)
		var to := at - pos
		var off := (to - dir * to.dot(dir)).length()
		# Lines through more than one head are a tie: the nearest is heard.
		var nearer := off < best_off - _TIE or (off <= best_off + _TIE and to.length() < best_far)
		if nearer and _hears(pos, dir, at, _NEAR):
			best = point["piece"]
			best_off = off
			best_far = to.length()
	if best != "":
		return _found(best, scene["labels"][best])
	return _found("", "Room" if nearest > _ROOM else "nothing")


static func _found(piece: String, label: String) -> Dictionary:
	return {"piece": piece, "label": label}


## The spot of `point` that a mic at `pos` facing `dir` is measured to. A
## disc's is where the mic's line meets it, if that is in front of the mic,
## else the disc's nearest point to the line; its middle when the line runs
## along its plane.
static func _heard_at(pos: Vector3, dir: Vector3, point: Dictionary) -> Vector3:
	var centre: Vector3 = point["pos"]
	if not point.has("radius"):
		return centre
	var radius: float = point["radius"]
	# Too far, or too far off the line, for any of it to be heard.
	var to := centre - pos
	var far := to.length()
	if far - radius > _NEAR or (far > radius and dir.angle_to(to) - asin(radius / far) > deg_to_rad(_CONE)):
		return centre
	var normal: Vector3 = point["normal"]
	var across := dir.dot(normal)
	if absf(across) < 1e-6:
		return centre
	var t := to.dot(normal) / across
	var hit := pos + dir * t
	if hit.distance_to(centre) <= radius:
		# On the disc: there if in front, else behind the mic, out of the cone.
		return hit
	return _rim_nearest_line(centre, normal, radius, pos, dir, hit)


## The point of the circle (`centre`, `normal`, `radius`) nearest the line
## through `pos` along `dir` (unit). `hit`, where the line meets the circle's
## plane, gives the start: the circle point toward it.
static func _rim_nearest_line(centre: Vector3, normal: Vector3, radius: float, pos: Vector3, dir: Vector3, hit: Vector3) -> Vector3:
	var u := (hit - centre - normal * (hit - centre).dot(normal)).normalized()
	var v := normal.cross(u)
	var w := centre - pos
	var a := w.dot(u)
	var b := w.dot(v)
	var p := w.dot(dir)
	var al := u.dot(dir)
	var be := v.dot(dir)
	# The squared distance from the line at angle f round from u is
	# |w + r(cos f u + sin f v)|^2 - (p + r(cos f al + sin f be))^2: Newton
	# steps on it, from the point toward where the line meets the plane.
	var f := 0.0
	for _i in _RIM_STEPS:
		var c := cos(f)
		var s := sin(f)
		var along := p + radius * (al * c + be * s)
		var d_along := radius * (be * c - al * s)
		var d1 := 2.0 * radius * (b * c - a * s) - 2.0 * along * d_along
		var d2 := -2.0 * radius * (a * c + b * s) - 2.0 * d_along * d_along + 2.0 * along * radius * (al * c + be * s)
		if d2 <= 0.0:
			break
		var step := clampf(d1 / d2, -0.5, 0.5)
		f -= step
		if absf(step) < 1e-5:
			break
	return centre + (u * cos(f) + v * sin(f)) * radius


## Whether a mic at `pos` facing `dir` has `point` within _CONE and `reach`.
static func _hears(pos: Vector3, dir: Vector3, point: Vector3, reach: float) -> bool:
	var to := point - pos
	return to.length() <= reach and dir.dot(to.normalized()) >= cos(deg_to_rad(_CONE))


## id -> short name for every placed piece. Toms are "Tom 1", "Tom 2"... by
## diameter, smallest first, equal ones left to right; floor toms the same way,
## numbered only when there is more than one.
static func _labels(doc: Dictionary, world: Dictionary, frame: Transform3D, placed: Dictionary) -> Dictionary:
	var display: String = doc.get("units", "in")
	var out := {}
	var toms: Array = []  # [diameter, x in the drummer's frame, id]
	var floor_toms: Array = []
	for it in doc["items"]:
		if not placed.has(it["id"]):
			continue
		var type: String = it["type"]
		if _TOMS.has(type) or type == _FLOOR_TOM:
			var x: float = (frame * (world["xforms"][it["id"]] as Transform3D).origin).x
			(floor_toms if type == _FLOOR_TOM else toms).append([float(it["params"]["diameter"]), x, it["id"]])
		else:
			out[it["id"]] = SHORT[type] if SHORT.has(type) else PartRegistry.get_type(type).parts_label(it["params"], display)
	toms.sort()
	floor_toms.sort()
	for i in toms.size():
		out[toms[i][2]] = "Tom %d" % (i + 1)
	for i in floor_toms.size():
		out[floor_toms[i][2]] = "Floor tom" if floor_toms.size() == 1 else "Floor tom %d" % (i + 1)
	return out


static func _held_by(doc: Dictionary, item: Dictionary) -> String:
	if not Microphone.is_mic(item["type"]) or item["placement"]["kind"] != "mount":
		return "—"
	var parent := KitDoc.find_item(doc, item["placement"]["parent"])
	if parent["type"] == "drum_rim_clip":
		return "Rim clip"
	if PartRegistry.get_type(parent["type"]).category == "drums":
		return "On the drum"
	return _STANDS.get(parent["type"], "—")
