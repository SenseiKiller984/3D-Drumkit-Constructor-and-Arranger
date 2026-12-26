class_name MicUpGear
## Mic up's stage boxes, console and plugs. On a stage, indoors or out, the
## mics plug into a stage box at the stage's side, and a snake runs from it to
## a console at front of house; on the Floor they plug straight into a console
## beside the kit. Boxes and consoles already in the kit are used where they
## stand, grown to take every input unless they are locked. New ones go
## through the same checks as Mic up's mics. The stage is its decks: "the
## stage" tops of environment.surface, whatever their layout.

const _BOX := "stage_box"
const _DESK := "mixing_console"
## How far a console's middle stands out from the kit's footprint: the first
## and, where that is through a wall, the nearer.
const _CONSOLE_OUT: Array[float] = [1.0, 0.5]
const _FOH_SHARE := 2.0 / 3.0  # of the way from the stage's front edge to the front wall
const _FOH_OUT := 15.0  # from the stage's front edge, with the walls off
const _BOX_IN := 0.4  # a stage box's middle in from the stage's side edge
## The tops the stage's edges are those of (StageSurface).
const _STAGE := ["the stage"]


## The stage boxes (only on a `stage`) and the console that take `inputs`:
## {"boxes": each box's inputs, "console": its channels}. A box is the
## smallest of StageBox.INPUTS that takes the rest: past 48, boxes of 48 and
## the smallest for what is left. The console is the smallest of
## MixingConsole.CHANNELS that takes them all, else the biggest.
static func gear_sizes(inputs: int, stage: bool) -> Dictionary:
	var boxes: Array[int] = []
	var rest := inputs if stage else 0
	while rest > 0:
		var size := _smallest(StageBox.INPUTS, rest)
		boxes.append(size)
		rest -= size
	return {"boxes": boxes, "console": _smallest(MixingConsole.CHANNELS, inputs)}


## Floor placements for a new console, in the order to try them. On a stage:
## front of house, at x 0, on the audience floor and facing the stage, out
## from the stage's front edge (the front-most edge of its decks): indoors
## two-thirds of the way to the front wall (15 m out with the walls off),
## outdoors in the middle of the crowd, half Crowd reaches out. On the Floor,
## facing the kit: 1 m out from the side of the kit's footprint, beside the
## throne, on the drummer's left, then the right, then 1 m behind the kit; the
## same three 0.5 m out; then in front of the kit, centred on it, 1 m out and
## then 0.5 m out, where a practice room has its open floor. Sides are the
## drummer's.
static func console_spot(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var env: Dictionary = doc["environment"]
	var out: Array[Dictionary] = []
	if Setting.has_stage(env):
		var edge := StageSurface.outline(env, _STAGE).position.z
		var z := edge - _FOH_OUT
		if Setting.is_outdoor(env):
			z = edge - float(env["outdoor"]["crowd"]) * 0.5
		elif RoomGeometry.enabled(env):
			z = edge + (RoomGeometry.bounds(env).position.z - edge) * _FOH_SHARE
		# The engineer, at its +Z edge, faces -Z: turned round, toward the stage.
		out.append(KitDoc.floor_placement(0.0, z, 180.0))
		return out
	var body := BodyDims.for_kit(doc, world)
	var frame: Transform3D = Transform3D.IDENTITY if body.is_empty() else body["xform"]
	var kit := _in_frame(Footprint.compute(doc, world), frame.affine_inverse())
	# Beside the throne, or with none the kit's +Z edge, where the drummer is.
	var beside := Vector2.ZERO if not body.is_empty() else Vector2(kit.get_center().x, kit.end.y)
	var spots := []  # [(x, z) in the drummer's frame, the way to face]
	for d in _CONSOLE_OUT:
		spots.append_array([
			[Vector2(kit.position.x - d, beside.y), Vector2.RIGHT],
			[Vector2(kit.end.x + d, beside.y), Vector2.LEFT],
			[Vector2(beside.x, kit.end.y + d), Vector2.UP],
		])
	for d in _CONSOLE_OUT:
		spots.append([Vector2(kit.get_center().x, kit.position.y - d), Vector2.DOWN])
	for spot in spots:
		var at := frame * Vector3(spot[0].x, 0, spot[0].y)
		var facing := frame.basis * Vector3(spot[1].x, 0, spot[1].y)
		out.append(KitDoc.floor_placement(at.x, at.z, rad_to_deg(atan2(-facing.x, -facing.z))))
	return out


## Floor placements for a new stage box on the stage top, in the order to try
## them: 0.4 m in from the side edge of the stage's outline (its decks')
## nearest the kit, halfway along the third of it furthest from the audience,
## its inputs toward the kit; then the same by the other side. None off a
## stage, or on one with no decks.
static func box_spot(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var env: Dictionary = doc["environment"]
	var out: Array[Dictionary] = []
	if not Setting.has_stage(env):
		return out
	var stage := StageSurface.outline(env, _STAGE)
	if stage == AABB():
		return out
	var mid := stage.get_center().x
	var half := stage.size.x * 0.5
	var z := stage.end.z - stage.size.z / 6.0
	var first := -1.0 if Footprint.compute(doc, world).get_center().x <= mid else 1.0
	for side in [first, -first]:
		# Its inputs, on its +Z face, turned in toward the middle.
		out.append(KitDoc.floor_placement(mid + side * (half - _BOX_IN), z, -side * 90.0))
	return out


## Fits the stage boxes and the console to the kit Mic up is building, in
## `ctx` (MicUp's), and plugs `sources` in (ids, in input order). `take` adds
## specs to ctx's copy of the kit the way MicUp adds a mic, and says whether
## it did. Gear already there is grown as an edit by hand would be checked,
## and on a stage new boxes take the inputs those can't. ctx's "work" is the
## copy after and its "ids" have the new pieces. Gives the names of the
## pieces that had no clean spot.
static func fit(ctx: Dictionary, sources: Array, take: Callable) -> PackedStringArray:
	var skipped := PackedStringArray()
	var store: KitStore = ctx["store"]
	var work: Dictionary = ctx["work"]
	var world := KitWorld.compute(work)
	var inputs := _inputs(work, world)
	if inputs == 0:
		return skipped
	var stage := Setting.has_stage(work["environment"])
	var sizes := gear_sizes(inputs, stage)
	var boxes := _ids_of(work, _BOX)
	var desks := _ids_of(work, _DESK)
	var grow := []  # [id, param, size]
	for i in mini(boxes.size(), sizes["boxes"].size()):
		grow.append([boxes[i], "inputs", sizes["boxes"][i]])
	if not desks.is_empty():
		grow.append([desks[0], "channels", sizes["console"]])
	for g in grow:
		var it := KitDoc.find_item(work, g[0])
		var change := [{"id": g[0], "params": {g[1]: str(g[2])}}]
		if not it.get("locked", false) and int(it["params"][g[1]]) < g[2] and store.check_changes(change, work) == "":
			work = KitStore.with_changes(work, change)
	ctx["work"] = work
	if stage:
		var rest := inputs
		for id in boxes:
			rest -= Patch.size_of(work, id)
		var spots := box_spot(work, world)
		for size in gear_sizes(maxi(rest, 0), true)["boxes"]:
			var took := false
			while not took and not spots.is_empty():
				took = take.call([{"type": _BOX, "params": {"inputs": str(size)}, "placement": spots.pop_front()}])
			if took:
				boxes.append(ctx["ids"][-1])
			elif not skipped.has(_name(_BOX)):
				skipped.append(_name(_BOX))
	if desks.is_empty():
		for spot in console_spot(ctx["work"], world):
			if take.call([{"type": _DESK, "params": {"channels": str(sizes["console"])}, "placement": spot}]):
				desks.append(ctx["ids"][-1])
				break
		if desks.is_empty():
			skipped.append(_name(_DESK))
	var desk: String = desks[0] if not desks.is_empty() else ""
	var changes := _plugs(ctx["work"], sources, boxes, desk) + _links(ctx["work"], boxes, desk)
	if not changes.is_empty():
		ctx["work"] = KitStore.with_changes(ctx["work"], changes)
	return skipped


## The plug settings for `ids` (in input order), as changes: each takes the
## first free inputs of `boxes`, in kit order, then of `console` ("" for
## none). Where none has room, it goes on past the end of the console (or
## the last box), where the input warnings say so.
static func _plugs(doc: Dictionary, ids: Array, boxes: Array, console: String) -> Array:
	var out := []
	var into: Array = boxes + ([console] if console != "" else [])
	if into.is_empty():
		return out
	var used := {}  # target -> {input: true}
	var width := {}
	for src in Patch.sources(doc):
		width[src["id"]] = src["width"]
		if src["to"] != "":
			for i in int(src["width"]):
				(used.get_or_add(src["to"], {}) as Dictionary)[int(src["input"]) + i] = true
	var last := int(SoundCommon.plug_params()[1].max_value)
	for id in ids:
		var w: int = width[id]
		var to := ""
		var n := 0
		for target in into:
			n = _first_free(used.get_or_add(target, {}), w, Patch.size_of(doc, target))
			if n > 0:
				to = target
				break
		if n == 0:
			to = into[-1]
			n = _first_free(used[to], w, last)
			if n == 0:
				continue
		for i in w:
			used[to][n + i] = true
		out.append({"id": id, "params": {"plug": to, "input": float(n)}})
	return out


## Each of `boxes` that runs to no console in the kit runs to `console`, but
## for locked ones, as changes.
static func _links(doc: Dictionary, boxes: Array, console: String) -> Array:
	var out := []
	if console == "":
		return out
	for id in boxes:
		var it := KitDoc.find_item(doc, id)
		if not it.get("locked", false) and KitDoc.find_item(doc, it["params"]["console"]).get("type", "") != _DESK:
			out.append({"id": id, "params": {"console": console}})
	return out


## The first input from which `width` in a row are free of `used` ({input:
## true}), up to input `last`, or 0.
static func _first_free(used: Dictionary, width: int, last: int) -> int:
	var run := 0
	for n in range(1, last + 1):
		run = 0 if used.has(n) else run + 1
		if run == width:
			return n - width + 1
	return 0


## The inputs every placed mic, DI box and sub-kick takes, plugged in or not.
static func _inputs(doc: Dictionary, world: Dictionary) -> int:
	var placed := MicCables.placed_ids(doc, world)
	var n := 0
	for src in Patch.sources(doc):
		if placed.has(src["id"]):
			n += int(src["width"])
	return n


## The ids of the kit's pieces of `type`, in kit order.
static func _ids_of(doc: Dictionary, type: String) -> Array:
	return doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type).map(
		func(it: Dictionary) -> String: return it["id"])


static func _smallest(sizes: Array, n: int) -> int:
	for size: int in sizes:
		if size >= n:
			return size
	return sizes[-1]


## `rect` (x, z) seen through `to_frame`: the rect round its corners there.
static func _in_frame(rect: Rect2, to_frame: Transform3D) -> Rect2:
	var out := Rect2()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in corners.size():
		var p := to_frame * Vector3(corners[i].x, 0, corners[i].y)
		out = Rect2(p.x, p.z, 0, 0) if i == 0 else out.expand(Vector2(p.x, p.z))
	return out


static func _name(type: String) -> String:
	return PartRegistry.get_type(type).name
