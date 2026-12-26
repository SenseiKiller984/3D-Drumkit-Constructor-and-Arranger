class_name MicUp
## The "Mic up the kit" button: what to mic, in input order, and a mic and its
## holder for each, placed one after another on one copy of the kit through
## the store's checks, so that the whole change lands as one undo step.
##
## Each rule (standard drum-miking practice) says where a mic's front goes
## and where it aims; MicAim solves the stand or the clip that puts it there.
## A rim clip starts on the hoop's far side from the drummer, a stand at the
## rule's spot, and each goes round in 15° steps both ways until a spot passes
## every check a change by hand must pass: the store's overlaps, walls and
## mounts, then no new stick-zone, cymbal-swing or room warning, and on a
## stage no stand newly half off its top or on two levels. The mic must
## also pick up what it is for, so that pressing the button again adds none.
##
## After the mics come a stereo DI box for each drum module and multi-pad,
## the drummer's vocal mic when asked for, then the stage box and console
## (MicUpGear), and everything new is plugged in, in input order.

const EVERY := "every"
const BASICS := "basics"

## The groups Basics mics; of the snares, only the one nearest the throne.
## The DI boxes too, and the vocal mic when it is asked for.
const _BASICS := ["kick", "snare", "overhead_l", "overhead_r", "di", "vocal"]
## Input order, by group: a group is a rule, but side snares come after the
## snares, though they share theirs. A sub-kick is plugged in after the kicks.
const _ORDER := ["kick", "snare", "side_snare", "hihat", "tom", "overhead_l", "overhead_r", "hand", "di", "vocal"]
const _SNARES := ["snare_drum", "side_snare"]
const _TOMS := ["rack_tom", "floor_tom", "tube_toms", "roto_tom", "timbales", "cocktail_drum", "gong_drum"]
## The rules with no piece of their own: "label", what their mic picks up,
## and "name", what the message calls one with no clean spot.
const _PIECELESS := {
	"overhead_l": {"label": "Overhead L", "name": "Overhead L"},
	"overhead_r": {"label": "Overhead R", "name": "Overhead R"},
	"vocal": {"label": "Vocal", "name": "Vocal mic"},
}
## A hi-hat held closed on one of these (an X-hat) is a cymbal like the rest:
## the overheads cover it. The hi-hat mic is for those played with a pedal.
const _X_HAT_HOLDERS := ["closed_hihat_arm"]

const _STEP := 15.0  # degrees from one spot to the next
const _KICK_OUT := 0.05  # the kick mic's front off the front head
const _SNARE_UP := 0.04  # the snare mic's front above the head
## Of the radius out from the snare's centre: the wider two are tried only
## when the sticks would come down on the mic.
const _SNARE_OUT := [0.9, 0.95, 1.0]
const _HIHAT_UP := 0.12
const _HIHAT_OUT := 0.6  # of the top cymbal's radius
const _OVERHEAD_UP := 0.70  # above the highest cymbal
const _HAND_OUT := 0.10  # along the head's normal
const _TALL_HEAD := 0.9  # a head this high gets a full-size boom stand
const _SAME_WAY := 0.7  # heads whose normals agree this well are miked as one
const _OFF_MIDDLE := 0.01  # a clip-on aimed this far off its hoop's middle starts in line
const _DI_OUT := 0.3  # a DI box's middle from what its source stands on
const _VOCAL_OUT := 0.05  # the vocal mic's front in front of the mouth
## A vocal stand's turns (degrees) from straight out at the drummer's side
## toward the front. From behind the side its mic couldn't turn back to face
## the mouth; further to the front its boom would come in over the kit.
const _SIDE_TURNS: Array[float] = [0.0, 15.0, 30.0, 45.0]


## The pieces to mic, in input order, as {"piece": id ("" for an overhead or
## the vocal mic), "rule"} and, for a tube of tube toms, "tube" (its strike
## point's id): pieces and tubes no mic picks up yet, drum modules and
## multi-pads no DI box takes a line from, each overhead the kit hasn't got,
## and with `vocal` a vocal mic if it hasn't one. `choice` is EVERY or BASICS
## (the kicks, the main snare, the overheads and the DI boxes).
static func targets(doc: Dictionary, world: Dictionary, choice: String, vocal := false) -> Array[Dictionary]:
	var heard := {}
	var picks := InputList.pickups(doc, world, _sources(doc))
	for id in picks:
		heard[picks[id]["piece"]] = true
		heard[picks[id]["label"]] = true
	var labels := InputList.labels(doc, world)
	var grouped := _grouped(doc, world)
	var groups: Dictionary = grouped["groups"]
	var miked: bool = grouped["miked"]
	var out: Array[Dictionary] = []
	for key in _ORDER:
		if choice == BASICS and not _BASICS.has(key):
			continue
		if _PIECELESS.has(key):
			var wanted := vocal if key == "vocal" else miked
			if wanted and not heard.has(_PIECELESS[key]["label"]):
				out.append({"piece": "", "rule": key})
			continue
		var group := _in_order(doc, world, key, groups[key])
		if choice == BASICS and key == "snare":
			group = group.slice(0, 1)  # the main snare, by the throne
		for target in group:
			var tube: String = target.get("tube", "")
			if not heard.has(target["piece"] if tube == "" else labels[InputList.tube_key(target["piece"], tube)]):
				out.append(target)
	return out


## Mics up a copy of `store`'s kit (`world` is its world) without changing the
## store: {"work": the copy, "placed": how many mics, "skipped": the parts
## labels of the pieces with no clean spot ("Overhead L", "Vocal mic", "Stage
## box", "Mixing console" for those), "ids": the new pieces}. `vocal` adds a
## vocal mic for the drummer.
static func plan(store: KitStore, world: Dictionary, choice: String, vocal: bool) -> Dictionary:
	var ctx := _context(store, world)
	var skipped := PackedStringArray()
	var missed := {}  # pieces (or piece-less rules) in skipped, named once
	for target in targets(store.doc, world, choice, vocal):
		var key: String = target["piece"] if target["piece"] != "" else target["rule"]
		if not _place(ctx, target) and not missed.has(key):
			missed[key] = true
			skipped.append(_name_of(store.doc, target))
	ctx["for"] = ""  # the stage box and the console pick nothing up
	skipped.append_array(MicUpGear.fit(ctx, _to_plug(ctx["work"]), func(specs: Array) -> bool: return _try(ctx, specs) == ""))
	return {"work": ctx["work"], "placed": ctx["placed"], "skipped": skipped, "ids": PackedStringArray(ctx["ids"])}


## plan(), made the kit as one undo step, with "message" (message()) added.
static func run(store: KitStore, world: Dictionary, choice: String, vocal: bool) -> Dictionary:
	var r := plan(store, world, choice, vocal)
	store.commit(r["work"])
	r["message"] = message(r)
	return r


## "Placed 11 mics. No clean spot for: Floor tom 18 × 16 in.", "Placed 1
## mic." or, with nothing to place, "Every piece already has a mic.".
static func message(r: Dictionary) -> String:
	var placed: int = r["placed"]
	var skipped: PackedStringArray = r["skipped"]
	if placed == 0 and skipped.is_empty():
		return "Every piece already has a mic."
	var out := "Placed 1 mic." if placed == 1 else "Placed %d mics." % placed
	if not skipped.is_empty():
		out += " No clean spot for: %s." % ", ".join(skipped)
	return out


## The smallest stage boxes and console that take `inputs` (MicUpGear's).
static func gear_sizes(inputs: int, stage: bool) -> Dictionary:
	return MicUpGear.gear_sizes(inputs, stage)


## Where a new console may stand, in order (MicUpGear's).
static func console_spot(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	return MicUpGear.console_spot(doc, world)


## Where a new stage box may stand, in order (MicUpGear's).
static func box_spot(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	return MicUpGear.box_spot(doc, world)


# --- what to mic ---------------------------------------------------------

## The mics and DI boxes, whose pickups say what is miked already.
static func _sources(doc: Dictionary) -> Array:
	var out := []
	for it in doc["items"]:
		if Microphone.is_mic(it["type"]) or it["type"] == "di_box":
			out.append(it["id"])
	return out


## The input-order group of piece `it`, or "" for one with no mic or DI box
## of its own.
static func _group_of(doc: Dictionary, it: Dictionary) -> String:
	var type: String = it["type"]
	match type:
		"kick_drum":
			return "kick"
		"snare_drum", "side_snare":
			return type.trim_suffix("_drum")
		"hihat_cymbals":
			var holder := KitDoc.find_item(doc, it["placement"].get("parent", ""))
			return "" if _X_HAT_HOLDERS.has(holder.get("type", "")) else "hihat"
		"sub_kick":
			return ""
	if _TOMS.has(type):
		return "tom"
	if (PartRegistry.get_type("di_box").param("source").ref_types as PackedStringArray).has(type):
		return "di"
	var t := PartRegistry.get_type(type)
	if t != null and t.category == "drums" and not _discs_of(t, it["params"]).is_empty():
		return "hand"
	return ""


## Group `key`'s pieces `ids` (in kit order) as targets, in input order: toms
## high to low as InputList numbers them, a target for each tube of tube toms,
## then the rest in kit order; hand drums in kit order; the others nearest the
## throne first, as InputList numbers pieces that share a short name.
static func _in_order(doc: Dictionary, world: Dictionary, key: String, ids: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if key == "tom":
		var by_key := {}  # InputList.labels' key -> its target
		for id: String in ids:
			var it := KitDoc.find_item(doc, id)
			if it["type"] != "tube_toms":
				by_key[id] = {"piece": id, "rule": key}
				continue
			for sp in _discs_of(PartRegistry.get_type(it["type"]), it["params"]):
				by_key[InputList.tube_key(id, sp["id"])] = {"piece": id, "rule": key, "tube": sp["id"]}
		for k in InputList.toms_high_to_low(doc, world) + by_key.keys():
			if by_key.has(k):
				out.append(by_key[k])
				by_key.erase(k)
		return out
	if key != "hand":
		ids = InputList.nearest_throne_first(doc, world, ids)
	for id: String in ids:
		out.append({"piece": id, "rule": "snare" if key == "side_snare" else key})
	return out


## The kit's placed pieces by input-order group: {"groups": group -> its
## pieces, in kit order, "miked": whether there is a drum or cymbal for the
## overheads to hear}.
static func _grouped(doc: Dictionary, world: Dictionary) -> Dictionary:
	var placed := MicCables.placed_ids(doc, world)
	var groups := {}
	for key in _ORDER:
		groups[key] = []
	var miked := false
	for it in doc["items"]:
		if not placed.has(it["id"]):
			continue
		var t := PartRegistry.get_type(it["type"])
		miked = miked or t.category == "drums" or t.category == "cymbals"
		var group := _group_of(doc, it)
		if group != "":
			groups[group].append(it["id"])
	return {"groups": groups, "miked": miked}


## What Mic up plugs in, in input order: every placed mic, DI box and
## sub-kick in `doc` that isn't plugged into anything, old or new, but for
## locked ones. Each goes where what it picks up comes in targets()' order;
## a sub-kick after the kicks; one that picks up nothing with a place there
## (the room, a cymbal), last, in kit order.
static func _to_plug(doc: Dictionary) -> Array:
	var world := KitWorld.compute(doc)
	var placed := MicCables.placed_ids(doc, world)
	var labels := InputList.labels(doc, world)
	var groups: Dictionary = _grouped(doc, world)["groups"]
	var place := {}  # a piece's id, or a tube's or piece-less rule's label -> [rank, place in its group]
	for rank in _ORDER.size():
		var key: String = _ORDER[rank]
		if _PIECELESS.has(key):
			place[_PIECELESS[key]["label"]] = [rank, 0]
			continue
		var group := _in_order(doc, world, key, groups[key])
		for i in group.size():
			var tube: String = group[i].get("tube", "")
			place[group[i]["piece"] if tube == "" else labels[InputList.tube_key(group[i]["piece"], tube)]] = [rank, i]
	var ids := []
	for src in Patch.sources(doc):
		var it := KitDoc.find_item(doc, src["id"])
		if src["to"] == "" and not it.get("locked", false) and placed.has(it["id"]):
			ids.append(it["id"])
	var picks := InputList.pickups(doc, world, ids, placed)
	var keyed := []  # [rank, after the kicks, place in its group, place in the kit, id]
	for id: String in ids:
		var heard: Dictionary = picks[id]
		var at: Array = place.get(heard["label"], place.get(heard["piece"], [_ORDER.size(), 0]))
		var sub_kick: bool = KitDoc.find_item(doc, id)["type"] == "sub_kick"
		if sub_kick:
			at = [_ORDER.find("kick"), 0]
		keyed.append([at[0], 1 if sub_kick else 0, at[1], KitDoc.index_of(doc, id), id])
	keyed.sort()
	return keyed.map(func(k: Array) -> String: return k[4])


static func _name_of(doc: Dictionary, target: Dictionary) -> String:
	if target["piece"] == "":
		return _PIECELESS[target["rule"]]["name"]
	var it := KitDoc.find_item(doc, target["piece"])
	return PartRegistry.get_type(it["type"]).parts_label(it["params"], doc.get("units", "in"))


# --- the rules -----------------------------------------------------------

## What every rule works from: {"store", "doc", "world" (the kit as it was),
## "work" (the copy so far), "warnings" (its stick, swing, room and stage
## level warnings),
## "body" (BodyDims.for_kit's, empty with no throne), "frame" (the drummer's,
## world), "away" (from the drummer, level), "footprint" (before Mic up),
## "labels" (InputList's), "for" (the piece, or the tube's, overhead's or
## vocal's label, the mic or DI box being placed must pick up; "" for none),
## "placed" (mics so far), "ids" (new pieces)}.
static func _context(store: KitStore, world: Dictionary) -> Dictionary:
	var body := BodyDims.for_kit(store.doc, world)
	var frame: Transform3D = Transform3D.IDENTITY if body.is_empty() else body["xform"]
	var away := frame.basis * Vector3.FORWARD
	away = Vector3(away.x, 0, away.z).normalized()
	return {"store": store, "doc": store.doc, "world": world, "work": store.doc,
		"warnings": _warnings(store.doc, world), "body": body, "frame": frame, "away": away,
		"footprint": Footprint.compute(store.doc, world), "labels": InputList.labels(store.doc, world),
		"for": "", "placed": 0, "ids": []}


static func _place(ctx: Dictionary, target: Dictionary) -> bool:
	var id: String = target["piece"]
	var tube: String = target.get("tube", "")
	if _PIECELESS.has(target["rule"]):
		ctx["for"] = _PIECELESS[target["rule"]]["label"]
	else:
		ctx["for"] = id if tube == "" else ctx["labels"][InputList.tube_key(id, tube)]
	match target["rule"]:
		"kick":
			return _kick(ctx, id)
		"snare":
			return _snare(ctx, id)
		"tom":
			return _tom(ctx, id, tube)
		"hihat":
			return _hihat(ctx, id)
		"overhead_l":
			return _overhead(ctx, -1.0)
		"overhead_r":
			return _overhead(ctx, 1.0)
		"hand":
			return _hand(ctx, id)
		"di":
			return _di(ctx, id)
		"vocal":
			return _vocal(ctx)
	return false


## A kick drum mic on a short boom stand out in front, its front 5 cm off the
## front head's centre on the drum's axis, aimed back at it.
static func _kick(ctx: Dictionary, id: String) -> bool:
	var it := KitDoc.find_item(ctx["doc"], id)
	var xform: Transform3D = ctx["world"]["xforms"][id]
	var batter := (PartRegistry.get_type(it["type"]) as KickDrum).batter_centre(it["params"])
	var head := xform * Vector3(batter.x, batter.y, -batter.z)
	var back := (xform.basis * Vector3.BACK).normalized()  # toward the batter head
	var front := head - back * _KICK_OUT
	return _on_stand(ctx, "short_boom_mic_stand", "kick_mic", _flat(xform.origin), _flat(-back),
		func(_toward: Vector2) -> Array: return [front, back])


## An instrument mic on a rim clip, its front 4 cm above the head at 0.9 of its
## radius, aimed at the centre.
static func _snare(ctx: Dictionary, id: String) -> bool:
	var heads := _heads(ctx, id)
	var hoops := _hoops(ctx, id)
	if heads.is_empty() or hoops.is_empty():
		return false
	var head: Dictionary = heads[0]
	var socket: String = hoops[0]
	return _on_hoop(ctx, id, socket, ctx["away"], func(along: float) -> bool:
		var out := KitWorld.socket_world(ctx["doc"], ctx["world"], id, socket, along).basis.z.normalized()
		for share: float in _SNARE_OUT:
			var front: Vector3 = head["pos"] + out * (share * float(head["radius"])) + head["normal"] * _SNARE_UP
			var r := MicAim.on_rim(ctx["doc"], ctx["world"], id, socket, along, "instrument_mic", head["pos"], front)
			if r.is_empty():
				return false
			var refused := _try(ctx, _clip_specs("instrument_mic", r))
			if refused != "stick_zone":
				return refused == ""
		return false)


## A clip-on drum mic on the hoop, aimed at the head's centre: for `tube` (a
## tube of tube toms, its strike point's id) on that tube's, and for timbales
## on the first hoop, aimed at the midpoint of their heads.
static func _tom(ctx: Dictionary, id: String, tube: String) -> bool:
	var heads := _heads(ctx, id)
	var hoops := _hoops(ctx, id)
	if heads.is_empty() or hoops.size() < heads.size():
		return false
	if tube != "":
		for i in heads.size():
			if heads[i]["point"] == tube:
				return _clip_on(ctx, id, hoops[i], heads[i]["pos"])
		return false
	return _clip_on(ctx, id, hoops[0], _middle(heads))


## A clip-on drum mic on drum `id`'s hoop `socket`, aimed at `aim_at`, from the
## hoop's far side from the drummer round. A clip-on aims only across its own
## drum, so for a point off the middle of its hoop (timbales' midpoint) it
## starts instead where that point is in line, on the side away from it, and
## aims across its head toward the other.
static func _clip_on(ctx: Dictionary, id: String, socket: String, aim_at: Vector3) -> bool:
	var at := KitWorld.socket_world(ctx["doc"], ctx["world"], id, socket, 0.0)
	var up := at.basis.y.normalized()
	var off := aim_at - (at.origin + KitWorld.socket_world(ctx["doc"], ctx["world"], id, socket, 0.5).origin) * 0.5
	var start: Vector3 = ctx["away"]
	if (off - up * off.dot(up)).length() > _OFF_MIDDLE:
		start = -off
	return _on_hoop(ctx, id, socket, start, func(along: float) -> bool:
		var r := MicAim.on_rim(ctx["doc"], ctx["world"], id, socket, along, "clip_on_drum_mic", aim_at)
		return not r.is_empty() and _try(ctx, [_mic_spec("clip_on_drum_mic", r["mic"]["params"], r["mic"]["placement"])]) == "")


## A pencil condenser on a boom stand, its front 12 cm above the top cymbal at
## 0.6 of its radius on the half away from the drummer, aimed straight down.
static func _hihat(ctx: Dictionary, id: String) -> bool:
	var heads := _heads(ctx, id)
	if heads.is_empty():
		return false
	var top: Dictionary = heads[0]
	var normal: Vector3 = top["normal"]
	var away: Vector3 = ctx["away"]
	var out := (away - normal * away.dot(normal)).normalized()
	var front: Vector3 = top["pos"] + out * (_HIHAT_OUT * float(top["radius"])) + normal * _HIHAT_UP
	return _on_stand(ctx, "boom_mic_stand", "pencil_condenser", _flat(top["pos"]), _flat(away),
		func(_toward: Vector2) -> Array: return [front, Vector3.DOWN])


## A pencil condenser on an overhead boom stand, `side` -1 over the drummer's
## left half of the kit, 1 over the right, 70 cm above the highest cymbal and
## aimed straight down. The two are mirror images about the snare's centre in
## the drummer's frame, so they are the same distance from it: a quarter of
## the width of what the kit plays either side of it (and past the drummer's
## middle), halfway along its depth. The stand goes round the spot under the
## mic, outside the kit as it was, on a boom out to its full length if it must.
static func _overhead(ctx: Dictionary, side: float) -> bool:
	var frame: Transform3D = ctx["frame"]
	var played := _played_extent(ctx)
	var snare := frame.affine_inverse() * _overhead_centre(ctx, played)
	var spread := maxf(played["size"].x * 0.25, absf(snare.x) + 0.15)
	var front := frame * Vector3(snare.x + side * spread, 0, played["middle"].y)
	front.y = float(played["top"]) + _OVERHEAD_UP
	var rect: Rect2 = ctx["footprint"]
	var boom := PartRegistry.get_type("overhead_boom_stand").param("boom_length")
	return _on_stand(ctx, "overhead_boom_stand", "pencil_condenser", _flat(front), _flat(frame.basis * Vector3(side, 0, 0)),
		func(_toward: Vector2) -> Array: return [front, Vector3.DOWN],
		func(foot: Vector2) -> bool: return not rect.has_point(foot),
		[Units.to_m(float(boom.default_value), "cm"), Units.to_m(boom.max_value, "cm")])


## Where the kit's drums and cymbals are played, in the drummer's frame:
## {"middle" (x, z), "size" (x, z), "top" (the highest cymbal's strike point,
## world y, or with no cymbals the highest of any)}.
static func _played_extent(ctx: Dictionary) -> Dictionary:
	var to_frame := (ctx["frame"] as Transform3D).affine_inverse()
	var placed := MicCables.placed_ids(ctx["doc"], ctx["world"])
	var lo := Vector2(INF, INF)
	var hi := -lo
	var top := -INF
	var cymbal_top := -INF
	for it in ctx["doc"]["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null or not placed.has(it["id"]) or (t.category != "drums" and t.category != "cymbals"):
			continue
		for sp in t.strike_points(it["params"]):
			var pos := (ctx["world"]["xforms"][it["id"]] as Transform3D) * (sp["pos"] as Vector3)
			var local := to_frame * pos
			lo = lo.min(Vector2(local.x, local.z))
			hi = hi.max(Vector2(local.x, local.z))
			top = maxf(top, pos.y)
			if t.category == "cymbals":
				cymbal_top = maxf(cymbal_top, pos.y)
	if lo.x == INF:
		lo = Vector2.ZERO
		hi = Vector2.ZERO
	return {"middle": (lo + hi) * 0.5, "size": hi - lo, "top": cymbal_top if cymbal_top > -INF else maxf(top, 0.0)}


## The centre of the snare the overheads are measured from, the one nearest
## the throne; without a snare, the middle of what the kit plays (`played`,
## _played_extent's).
static func _overhead_centre(ctx: Dictionary, played: Dictionary) -> Vector3:
	for type in _SNARES:
		var ids := []
		for it in ctx["doc"]["items"]:
			if it["type"] == type and ctx["world"]["xforms"].has(it["id"]):
				ids.append(it["id"])
		for id: String in InputList.nearest_throne_first(ctx["doc"], ctx["world"], ids):
			var heads := _heads(ctx, id)
			if not heads.is_empty():
				return heads[0]["pos"]
	var middle: Vector2 = played["middle"]
	return (ctx["frame"] as Transform3D) * Vector3(middle.x, 0, middle.y)


## An instrument mic on a short boom stand (a boom stand for a head 0.9 m or
## more above the floor under it, or one a short boom can't reach), aimed at
## the head's centre from its rim on the stand's side and 10 cm out along its
## normal. Heads facing the same way
## (bongos, tenors) get one mic, 10 cm out from the middle of them, aimed
## there; of heads facing apart (a marching bass drum's), the first is miked.
static func _hand(ctx: Dictionary, id: String) -> bool:
	var heads := _heads(ctx, id)
	if heads.is_empty():
		return false
	var first: Vector3 = heads[0]["normal"]
	heads = heads.filter(func(h: Dictionary) -> bool: return first.dot(h["normal"]) >= _SAME_WAY)
	var centre := _middle(heads)
	var high := centre.y - KitWorld.surface_height(ctx["doc"]["environment"], centre.x, centre.z)
	# A short boom reaches a front only so high: a head that it can't, a boom
	# stand does.
	var stands := ["short_boom_mic_stand", "boom_mic_stand"] if high < _TALL_HEAD else ["boom_mic_stand"]
	var aim: Callable
	if heads.size() > 1:
		var normal := Vector3.ZERO
		for h in heads:
			normal += h["normal"]
		normal = normal.normalized()
		aim = func(_toward: Vector2) -> Array: return [centre + normal * _HAND_OUT, -normal]
	else:
		var head: Dictionary = heads[0]
		aim = func(toward: Vector2) -> Array:
			var n: Vector3 = head["normal"]
			var side := Vector3(toward.x, 0, toward.y)
			side -= n * side.dot(n)
			if side.length() < 0.1:
				return []
			var front: Vector3 = head["pos"] + side.normalized() * float(head["radius"]) + n * _HAND_OUT
			return [front, (centre - front).normalized()]
	for stand: String in stands:
		# Level from the boom's default reach, or tilted up 45° at its longest.
		var boom := PartRegistry.get_type(stand).param("boom_length")
		var reaches := [Units.to_m(float(boom.default_value), "cm"), Units.to_m(boom.max_value, "cm") * sin(PI / 4.0)]
		if _on_stand(ctx, stand, "instrument_mic", _flat(centre), _flat(ctx["away"]), aim, Callable(), reaches):
			return true
	return false


## A stereo DI box on the floor 0.3 m from what piece `id` (a drum module or
## multi-pad) stands on, its jacks toward it and its source set: first on the
## side away from the drummer, then round in 15° steps both ways.
static func _di(ctx: Dictionary, id: String) -> bool:
	var at := _flat((ctx["world"]["xforms"][_root_of(ctx["doc"], id)] as Transform3D).origin)
	var out: Vector2 = _flat(ctx["away"])
	var drummer := _flat((ctx["frame"] as Transform3D).origin)
	if not (ctx["body"] as Dictionary).is_empty() and at.distance_to(drummer) > 1e-3:
		out = at - drummer
	for turn in _turns():
		var toward := out.normalized().rotated(deg_to_rad(turn))
		var spot := at + toward * _DI_OUT
		# Its front (+Z), where the source plugs in, faces back along `toward`.
		var placement := KitDoc.floor_placement(spot.x, spot.y, rad_to_deg(atan2(-toward.x, -toward.y)))
		if _try(ctx, [{"type": "di_box", "params": {"style": "stereo", "source": id, "plug": ""}, "placement": placement}]) == "":
			return true
	return false


## A vocal mic on a boom stand, its front 5 cm in front of the drummer's mouth
## and aimed back at it, the boom coming in from the drummer's left, then from
## the right: the stand straight out at the side, then turned toward the
## front in 15° steps, its boom at its default length, then its longest. None
## with no throne, as there is no drummer to sing.
static func _vocal(ctx: Dictionary) -> bool:
	var body: Dictionary = ctx["body"]
	if body.is_empty():
		return false
	var frame: Transform3D = ctx["frame"]
	var back := (frame.basis * Vector3.BACK).normalized()
	var front: Vector3 = body["mouth"] - back * _VOCAL_OUT
	var clip := _flat(front - back * _front_distance("vocal_mic"))
	var boom := PartRegistry.get_type("boom_mic_stand").param("boom_length")
	var reaches := [Units.to_m(float(boom.default_value), "cm"), Units.to_m(boom.max_value, "cm")]
	for side: float in [-1.0, 1.0]:
		var out := _flat(frame.basis * Vector3(side, 0, 0)).normalized()
		for turn in _SIDE_TURNS:
			# Turned toward the front: the other way round on the right.
			var toward := out.rotated(deg_to_rad(-side * turn))
			for reach: float in reaches:
				if _on_stand_at(ctx, "boom_mic_stand", "vocal_mic", clip + toward * reach, [front, back], Callable()):
					return true
	return false


# --- spots ---------------------------------------------------------------

## Places a `mic_type` on a `stand_type`. `aim` takes the level direction (x, z)
## from `around` that the stand stands in and gives [front, dir] there, or []
## to pass. The stand goes first toward `start`, then round `around` in 15°
## steps both ways up to 180°, its foot as far out as the boom's default
## reaches from the clip, or each of `reaches` (metres) in turn. `foot_ok`,
## if given, may turn a foot down.
static func _on_stand(ctx: Dictionary, stand_type: String, mic_type: String, around: Vector2, start: Vector2, aim: Callable, foot_ok := Callable(), reaches: Array = []) -> bool:
	if reaches.is_empty():
		reaches = [Units.to_m(float(PartRegistry.get_type(stand_type).param("boom_length").default_value), "cm")]
	var held := _front_distance(mic_type)
	for turn in _turns():
		var toward := start.rotated(deg_to_rad(turn))
		var spot: Array = aim.call(toward)
		if spot.is_empty():
			continue
		for reach: float in reaches:
			if _on_stand_at(ctx, stand_type, mic_type, _foot(around, toward, _flat(spot[0] - spot[1] * held), reach), spot, foot_ok):
				return true
	return false


## _on_stand's try of one foot (x, z) for the mic's [front, dir] `spot`.
static func _on_stand_at(ctx: Dictionary, stand_type: String, mic_type: String, foot: Vector2, spot: Array, foot_ok: Callable) -> bool:
	if not foot.is_finite() or (foot_ok.is_valid() and not foot_ok.call(foot)):
		return false
	var r := MicAim.on_boom(stand_type, foot, mic_type, spot[0], spot[1], ctx["doc"]["environment"])
	if r.is_empty():
		return false
	var mount := {"kind": "mount", "parent_ref": "holder", "socket": "clip", "spin": r["mic"]["spin"]}
	return _try(ctx, [{"ref": "holder", "type": stand_type, "params": r["stand"]["params"], "placement": r["stand"]["placement"]},
		_mic_spec(mic_type, r["mic"]["params"], mount)]) == ""


## The spot on the ray from `around` along `toward` that is `reach` from `clip`
## (the far one), or Vector2.INF when there is none.
static func _foot(around: Vector2, toward: Vector2, clip: Vector2, reach: float) -> Vector2:
	var u := toward.normalized()
	var d := around - clip
	var b := u.dot(d)
	var room := b * b - d.length_squared() + reach * reach
	if room < 0.0:
		return Vector2.INF
	var s := -b + sqrt(room)
	return around + u * s if s > 0.0 else Vector2.INF


## Calls `tried` with each `along` of drum `id`'s hoop `socket`, from the
## side `toward` (world; for most, away from the drummer) round in 15° steps
## both ways, until it takes one.
static func _on_hoop(ctx: Dictionary, id: String, socket: String, toward: Vector3, tried: Callable) -> bool:
	var at := KitWorld.socket_world(ctx["doc"], ctx["world"], id, socket, 0.0).basis.orthonormalized()
	var flat := toward - at.y * toward.dot(at.y)
	# Along 0 points along the ring's Z, a quarter turn along its X.
	var start := 0.0 if flat.length() < 1e-3 else atan2(flat.dot(at.x), flat.dot(at.z)) / TAU
	for turn in _turns():
		if tried.call(fposmod(start + turn / 360.0, 1.0)):
			return true
	return false


## 0, 15, -15, 30, -30 … 165, -165, 180 (degrees).
static func _turns() -> Array[float]:
	var out: Array[float] = [0.0]
	var steps := int(180.0 / _STEP)
	for i in range(1, steps):
		out.append_array([i * _STEP, -i * _STEP])
	out.append(180.0)
	return out


## "" and the new pieces kept in `ctx` when `specs` (the mic or DI box last)
## pass: the store adds them to the copy, the copy has no stick-zone,
## cymbal-swing, room or stage level warning it didn't have, and the last
## picks up ctx's "for", if that isn't "". Else what refused them: "store",
## the new warning's kind, or "pickup".
static func _try(ctx: Dictionary, specs: Array) -> String:
	var r: Dictionary = (ctx["store"] as KitStore).try_add(specs, {}, false, ctx["work"])
	if r["reason"] != "":
		return "store"
	var world := KitWorld.compute(r["work"])
	var warnings := _warnings(r["work"], world)
	for key in warnings:
		if not ctx["warnings"].has(key):
			return warnings[key]
	if ctx["for"] != "":
		var heard := InputList.pickup(r["work"], world, r["ids"][-1])
		if heard["piece"] != ctx["for"] and heard["label"] != ctx["for"]:
			return "pickup"
	ctx["work"] = r["work"]
	ctx["warnings"] = warnings
	if Microphone.is_mic(specs[-1]["type"]):
		ctx["placed"] += 1
	ctx["ids"].append_array(r["ids"])
	return ""


## The kit's mic, room and stage level warnings (StageChecks.levels: a
## stand half off the riser or on two levels) as {"kind:ids": kind}
## (StageChecks.key_of).
static func _warnings(doc: Dictionary, world: Dictionary) -> Dictionary:
	var out := {}
	for w in MicChecks.check(doc, world) + RoomFit.warnings(doc, world) + StageChecks.levels(doc, world):
		out[StageChecks.key_of(w)] = w["kind"]
	return out


## A mic's spec, left unplugged by the store: plan plugs the new ones in, in
## input order, once the stage box and console are in.
static func _mic_spec(mic_type: String, params: Dictionary, placement: Dictionary) -> Dictionary:
	var p := params.duplicate()
	p["plug"] = ""
	return {"type": mic_type, "params": p, "placement": placement}


## A rim clip and its mic from MicAim.on_rim's answer.
static func _clip_specs(mic_type: String, r: Dictionary) -> Array:
	return [{"ref": "holder", "type": "drum_rim_clip", "params": r["clip"]["params"], "placement": r["clip"]["placement"]},
		_mic_spec(mic_type, r["mic"]["params"], {"kind": "mount", "parent_ref": "holder", "socket": "clip", "spin": r["mic"]["spin"]})]


# --- geometry ------------------------------------------------------------

## The floor piece at the bottom of what piece `id` is mounted on.
static func _root_of(doc: Dictionary, id: String) -> String:
	var it := KitDoc.find_item(doc, id)
	while it["placement"]["kind"] == "mount":
		it = KitDoc.find_item(doc, it["placement"]["parent"])
	return it["id"]


## Piece `id`'s heads (its hand strike points with a radius) in the world, in
## order: {"pos", "normal", "radius", "point" (the strike point's id)}.
static func _heads(ctx: Dictionary, id: String) -> Array[Dictionary]:
	var it := KitDoc.find_item(ctx["doc"], id)
	var xform: Transform3D = ctx["world"]["xforms"][id]
	var out: Array[Dictionary] = []
	for sp in _discs_of(PartRegistry.get_type(it["type"]), it["params"]):
		out.append({"pos": xform * (sp["pos"] as Vector3), "radius": float(sp["radius"]), "point": sp["id"],
			"normal": (xform.basis * (sp.get("normal", Vector3.UP) as Vector3)).normalized()})
	return out


static func _discs_of(t: PartType, params: Dictionary) -> Array[Dictionary]:
	return t.strike_points(params).filter(func(sp: Dictionary) -> bool:
		return sp["limb"] == "hand" and float(sp.get("radius", 0.0)) > 0.0)


## The ids of drum `id`'s hoop sockets, in the order of its heads.
static func _hoops(ctx: Dictionary, id: String) -> Array[String]:
	var it := KitDoc.find_item(ctx["doc"], id)
	var out: Array[String] = []
	for s in PartRegistry.get_type(it["type"]).sockets(it["params"]):
		if s.kind == Socket.HOOP:
			out.append(s.id)
	return out


static func _middle(heads: Array) -> Vector3:
	var sum := Vector3.ZERO
	for h in heads:
		sum += h["pos"]
	return sum / float(heads.size())


## A mic's front's distance from its clip point, at its default settings.
static func _front_distance(mic_type: String) -> float:
	var mic := PartRegistry.get_type(mic_type)
	return (mic.front(mic.defaults())["pos"] as Vector3).length()


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
