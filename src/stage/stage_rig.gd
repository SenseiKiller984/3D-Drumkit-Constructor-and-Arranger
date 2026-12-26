class_name StageRig
## The rig's rules: truss pieces, towers, chain hoists, and outdoors the
## roof canopy over them with its scrims. StageRules.sync keeps them in step
## (sync) and StageRules.refusal asks what is wrong with an edit (refusal).
## Over the rig is the lid: indoors the hall's ceiling, the setting's own
## room height whether the walls show or not; outdoors the grid of each
## roof canopy over it, at its clear height, else open sky. A chain hoist
## hangs from the lid, or outdoors with no canopy over it from the sleeve
## block of a tower its truss's end sits in (hoist_tower). No nodes: it
## tests headless.

## The refusals (refusal).
const CEILING := "The truss would go through the ceiling."
const ROOF := "The truss would go through the roof."
const THROUGH_STAGE := "The truss would go through the stage."
const TOWER_ON_GROUND := "A truss tower stands on the ground, not on the stage."
const NO_ANCHOR := "Outdoors a chain hoist hangs from the roof canopy's grid or a tower's sleeve block."
const OUTDOORS := "The roof canopy is for the Outdoor setting."
const ONE_CANOPY := "The kit already has a roof canopy."
## The rig: truss pieces, towers and hoists, which sync keeps in step with
## each other and refusal checks (_faults).
const RIG := ["box_truss", "truss_corner", "truss_tower", "chain_hoist"]


## Why `after`, an edit of the kit `before`, can't be made, or "":
## - a roof canopy new in a setting not outdoors: OUTDOORS;
## - the first fault (_faults) of a truss piece, tower or hoist of `after`
##   that it didn't have in `before` (a piece new, moved, with a deck
##   raised under it or a roof lowered over it). The faults it already had
##   (a file made elsewhere, a hall lowered over it) don't stop an edit, but
##   every other still does: a tower through a lowered ceiling still can't
##   go onto the stage.
static func refusal(before: Dictionary, after: Dictionary) -> String:
	if not Setting.is_outdoor(after["environment"]):
		var had := {}
		for it: Dictionary in before["items"]:
			had[it["id"]] = it["type"]
		for it: Dictionary in after["items"]:
			if it["type"] == "roof_canopy" and had.get(it["id"], "") != "roof_canopy":
				return OUTDOORS
	var faults := {}
	var lids := canopies(after)
	for it: Dictionary in after["items"]:
		if RIG.has(it["type"]):
			var found := _faults(after, it, lids)
			if not found.is_empty():
				faults[it["id"]] = found
	if faults.is_empty():
		return ""
	var was := {}
	var lids_before := canopies(before)
	for it: Dictionary in before["items"]:
		if faults.has(it["id"]):
			was[it["id"]] = _faults(before, it, lids_before)
	for it: Dictionary in after["items"]:
		for fault: String in faults.get(it["id"], []):
			if not (was.get(it["id"], []) as Array).has(fault):
				return fault
	return ""


## ONE_CANOPY when `after`, an edit of the kit `before`, has more roof
## canopies than it and more than one: a kit has one roof canopy, so a
## second from the catalog or as a copy is refused, while a file with two
## (made elsewhere) can still be edited; else "".
static func second_canopy(before: Dictionary, after: Dictionary) -> String:
	var n := func(doc: Dictionary) -> int:
		return doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "roof_canopy").size()
	var count: int = n.call(after)
	return ONE_CANOPY if count > 1 and count > int(n.call(before)) else ""


## The roof canopies of `doc` on the floor, outdoors (none elsewhere): each
## {"item", "pts": its footprint's corners (RoofCanopy.footprint), "clear":
## its grid's bottom}.
static func canopies(doc: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not Setting.is_outdoor(doc["environment"]):
		return out
	for it: Dictionary in doc["items"]:
		if it["type"] == "roof_canopy" and it["placement"]["kind"] == "floor":
			out.append({"item": it, "pts": RoofCanopy.footprint(it), "clear": float(it["params"]["clear"])})
	return out


## Everything wrong with `it`, a truss piece, tower or hoist of `doc` (with
## roof canopies `lids`, canopies), in this order; none when nothing is:
## - a truss piece whose top is over the lid indoors: CEILING; outdoors over
##   the lowest canopy its footprint reaches under: ROOF (over, as
##   _over_lid has it). A box truss carrying a hoist counts the hoist's body
##   (ChainHoist.BODY) in its top, so the hoist's chain is never less than
##   nothing;
## - one whose trim is under a standing top of the surface its footprint
##   reaches over (TrussCommon.reaches_over, by more than a micrometre):
##   THROUGH_STAGE;
## - a tower taller than the hall indoors: CEILING; outdoors than the
##   lowest canopy over its spot: ROOF;
## - a tower whose base plate reaches over a standing top: TOWER_ON_GROUND;
## - outdoors, a hoist with nothing to hang from (no canopy's grid over it,
##   hoist_anchor, nor a tower's sleeve block, hoist_tower): NO_ANCHOR.
static func _faults(doc: Dictionary, it: Dictionary, lids: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	var env: Dictionary = doc["environment"]
	var p: Dictionary = it["params"]
	var outdoor := Setting.is_outdoor(env)
	if it["type"] == "chain_hoist":
		if outdoor and _hoist_end(doc, it, lids) == null:
			out.append(NO_ANCHOR)
		return out
	if it["placement"]["kind"] != "floor":
		return out
	var low := 0.0
	var top := 0.0
	var pts: PackedVector2Array
	var lid := float(env["room"]["height"])
	if it["type"] == "truss_tower":
		top = float(p["height"])
		pts = TrussTower.plate_corners(it)
		if outdoor:
			lid = _lid(lids, func(c: Dictionary) -> bool:
				return RoofCanopy.covers(c["item"], float(it["placement"]["x"]), float(it["placement"]["z"])))
	else:
		low = float(p["trim"])
		top = low + TrussCommon.SIZE + (ChainHoist.BODY.y if _carries_hoist(doc, it["id"]) else 0.0)
		pts = TrussCommon.corners(it, TrussCommon.size_of(it))
		if outdoor:
			lid = _lid(lids, func(c: Dictionary) -> bool: return TrussCommon.overlaps(pts, c["pts"], StageSurface.EDGE))
	if _over_lid(top, lid):
		out.append(ROOF if outdoor else CEILING)
	for t: Dictionary in env.get("surface", []):
		if t["stand"] and float(t["y"]) > low + StageSurface.EDGE:
			var r := Rect2(t["x0"], t["z0"], float(t["x1"]) - float(t["x0"]), float(t["z1"]) - float(t["z0"]))
			if TrussCommon.reaches_over(pts, r, StageSurface.EDGE):
				out.append(TOWER_ON_GROUND if it["type"] == "truss_tower" else THROUGH_STAGE)
				break
	return out


## Whether a top at `top` is over a lid at `lid`: by more than a micrometre.
static func _over_lid(top: float, lid: float) -> bool:
	return top > lid + StageSurface.EDGE


## Whether `it`, a truss piece, tower or hoist of `doc`, goes through the
## hall's ceiling: indoors (the setting's own room height, whether the walls
## show or not), its own top over it as _faults has it (_over_lid). A truss
## piece's own top is its box's, a tower's its height, a hoist's its body's
## on its truss (ChainHoist.BODY): a truss whose hoist goes through is not
## through itself. Outdoors, or for a hoist on no truss on the floor, false.
static func through_ceiling(doc: Dictionary, it: Dictionary) -> bool:
	var env: Dictionary = doc["environment"]
	if Setting.is_outdoor(env):
		return false
	var top := NAN
	if it["type"] == "chain_hoist":
		var spot: Variant = _hoist_spot(doc, it)
		if spot != null:
			top = (spot as Vector3).y + ChainHoist.BODY.y
	elif it["placement"]["kind"] == "floor":
		top = float(it["params"]["height"]) if it["type"] == "truss_tower" else float(it["params"]["trim"]) + TrussCommon.SIZE
	return not is_nan(top) and _over_lid(top, float(env["room"]["height"]))


## The lowest clear height of `lids` (canopies) that `over` (Callable(lid)
## -> bool) says are over something; INF for open sky.
static func _lid(lids: Array[Dictionary], over: Callable) -> float:
	var out := INF
	for c in lids:
		if float(c["clear"]) < out and over.call(c):
			out = float(c["clear"])
	return out


## Whether a chain hoist of `doc` stands on the truss `truss_id`.
static func _carries_hoist(doc: Dictionary, truss_id: String) -> bool:
	for it: Dictionary in doc["items"]:
		if it["type"] == "chain_hoist" and it["placement"]["kind"] == "mount" and it["placement"]["parent"] == truss_id:
			return true
	return false


## The height chain hoists of `doc` hang from at `spot` (a point on the
## truss they stand on): indoors the hall's ceiling; outdoors the grid of
## the lowest roof canopy of `lids` (canopies) over the spot, else nothing
## (NAN).
static func hoist_anchor(doc: Dictionary, spot: Vector3, lids: Array[Dictionary]) -> float:
	var env: Dictionary = doc["environment"]
	if not Setting.is_outdoor(env):
		return float(env["room"]["height"])
	var top := _lid(lids, func(c: Dictionary) -> bool: return RoofCanopy.covers(c["item"], spot.x, spot.z))
	return NAN if is_inf(top) else top


## The tower whose sleeve block chain hoist `it` of `doc` hangs from:
## outdoors, with no roof canopy of `lids` (canopies) over its spot
## (hoist_anchor), the nearest to it of the towers whose sleeve block holds
## its truss's end (in_sleeve), the first in item order of those as near;
## else {}. Part 2's load check counts the hoist's load on it.
static func hoist_tower(doc: Dictionary, it: Dictionary) -> Dictionary:
	return _hoist_tower(doc, it, canopies(doc))


## hoist_tower, with the roof canopies of `doc` (canopies) given.
static func _hoist_tower(doc: Dictionary, it: Dictionary, lids: Array[Dictionary]) -> Dictionary:
	var spot: Variant = _hoist_spot(doc, it)
	if spot == null or not is_nan(hoist_anchor(doc, spot, lids)) or not Setting.is_outdoor(doc["environment"]):
		return {}
	var truss := KitDoc.find_item(doc, it["placement"]["parent"])
	var at := Vector2((spot as Vector3).x, (spot as Vector3).z)
	var best := {}
	var best_d := INF
	for tower: Dictionary in doc["items"]:
		if tower["type"] == "truss_tower" and tower["placement"]["kind"] == "floor" and in_sleeve(doc, truss, tower):
			var d := at.distance_to(Vector2(float(tower["placement"]["x"]), float(tower["placement"]["z"])))
			if d < best_d - StageSurface.EDGE:
				best = tower
				best_d = d
	return best


## Whether box truss `truss` of `doc` (on the floor) has an end in `tower`'s
## sleeve block, held there: an end face against one of the block's
## (TrussTower.sleeve_faces, TrussCommon.meets), within the sleeve's reach
## (its trim no higher than the tower's height less the block's), and the
## block at its trim (the first truss piece in the sleeve sets it: sync).
static func in_sleeve(doc: Dictionary, truss: Dictionary, tower: Dictionary) -> bool:
	var faces := TrussTower.sleeve_faces(tower)
	if faces.is_empty() or not TrussCommon.meets(TrussCommon.faces(truss), faces):
		return false
	var trim := float(truss["params"]["trim"])
	if trim > float(tower["params"]["height"]) - TrussTower.SLEEVE.y + StageSurface.EDGE:
		return false
	return absf(TrussTower.block_bottom(tower["params"]) - trim) <= StageSurface.EDGE \
		or absf(_sleeve_trim(doc, tower) - trim) <= StageSurface.EDGE


## The trim of the first truss piece of `doc` with an end in `tower`'s
## sleeve, as sync sets its sleeve; 0 with none.
static func _sleeve_trim(doc: Dictionary, tower: Dictionary) -> float:
	var faces := TrussTower.sleeve_faces(tower)
	for it: Dictionary in doc["items"]:
		if TrussCommon.PIECES.has(it["type"]) and it["placement"]["kind"] == "floor" and TrussCommon.meets(TrussCommon.faces(it), faces):
			return float(it["params"]["trim"])
	return 0.0


## Where chain hoist `it` of `doc` (with roof canopies `lids`) hangs from,
## in world space, or null when it hangs from nothing, or stands on no truss
## on the floor: straight over its spot (_hoist_spot) at what hoist_anchor
## finds there; else on the top of its tower's sleeve block (hoist_tower),
## at the point of it nearest the spot.
static func _hoist_end(doc: Dictionary, it: Dictionary, lids: Array[Dictionary]) -> Variant:
	var spot: Variant = _hoist_spot(doc, it)
	if spot == null:
		return null
	var at: Vector3 = spot
	var top := hoist_anchor(doc, at, lids)
	if not is_nan(top):
		return Vector3(at.x, top, at.z)
	var tower := _hoist_tower(doc, it, lids)
	if tower.is_empty():
		return null
	var p: Dictionary = tower["placement"]
	var c := Vector2(float(p["x"]), float(p["z"]))
	# The spot in the tower's own frame, brought onto its block's top.
	var local := TrussCommon.turn(Vector2(at.x, at.z) - c, -float(p["rot_y"]))
	var h := TrussTower.SLEEVE.x * 0.5
	var on := c + TrussCommon.turn(Vector2(clampf(local.x, -h, h), clampf(local.y, -h, h)), float(p["rot_y"]))
	return Vector3(on.x, TrussTower.block_bottom(tower["params"]) + TrussTower.SLEEVE.y, on.y)


## Chain hoist `it`'s transform, mounted on box truss `truss` on the floor,
## as KitWorld works it out.
static func _hoist_xform(truss: Dictionary, it: Dictionary) -> Transform3D:
	var p: Dictionary = it["placement"]
	var s := PartRegistry.get_type(truss["type"]).socket(truss["params"], p["socket"])
	var tp: Dictionary = truss["placement"]
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(tp["rot_y"]))), Vector3(float(tp["x"]), 0.0, float(tp["z"])))
	var ctype := PartRegistry.get_type(it["type"])
	return xf * s.pose(float(p["along"])) * Transform3D(Basis(Vector3.UP, deg_to_rad(float(p.get("spin", 0.0)))), Vector3.ZERO) \
		* ctype.mount_offset(it["params"])


## Where chain hoist `it` of `doc` stands on its truss, or null.
static func _hoist_spot(doc: Dictionary, it: Dictionary) -> Variant:
	var p: Dictionary = it["placement"]
	if p["kind"] != "mount":
		return null
	var truss := KitDoc.find_item(doc, p["parent"])
	if truss.is_empty() or truss["type"] != "box_truss" or truss["placement"]["kind"] != "floor":
		return null
	return TrussCommon.pick_spot(truss, p["socket"], float(p["along"]))


## Keeps the rig in step: each tower's sleeve at the trim of the first truss
## piece with an end face against its sleeve block (TrussTower.sleeve_faces),
## else 0 (the block parks); each hoist's chain from its body's top
## (ChainHoist.BODY, on its truss: _hoist_spot) to what it hangs from
## (_hoist_end), else 0, rounded to a micrometre, as a deck's base: straight
## up to the lid, or to a tower's sleeve block, with where its end is
## (ChainHoist's chain_x, _y, _z, 0 for straight up); each scrim hanging as
## it does from what it is on (ScrimWall.hang).
static func sync(doc: Dictionary) -> void:
	var trusses: Array[Dictionary] = []
	var towers: Array[Dictionary] = []
	var hoists: Array[Dictionary] = []
	var scrims: Array[Dictionary] = []
	var holders := {}
	for it: Dictionary in doc["items"]:
		var on_floor: bool = it["placement"]["kind"] == "floor"
		if TrussCommon.PIECES.has(it["type"]) and on_floor:
			trusses.append(it)
		elif it["type"] == "truss_tower" and on_floor:
			towers.append(it)
		elif it["type"] == "chain_hoist":
			hoists.append(it)
		elif it["type"] == "scrim_wall" and not on_floor:
			scrims.append(it)
		if it["type"] in ["box_truss", "roof_canopy"]:
			holders[it["id"]] = it
	var free: bool = doc.get("free_mode", false)
	if not towers.is_empty():
		var sleeve_def := PartRegistry.get_type("truss_tower").param("sleeve")
		var ends := trusses.map(func(t: Dictionary) -> Array: return TrussCommon.faces(t))
		for tower in towers:
			var sleeve := 0.0
			var faces := TrussTower.sleeve_faces(tower)
			for i in trusses.size():
				if TrussCommon.meets(ends[i], faces):
					sleeve = float(trusses[i]["params"]["trim"])
					break
			tower["params"]["sleeve"] = sleeve_def.clamp_value(sleeve, free)
	if not hoists.is_empty():
		var lids := canopies(doc)
		var hoist_type := PartRegistry.get_type("chain_hoist")
		var chain_def := hoist_type.param("chain")
		for hoist in hoists:
			var chain := 0.0
			var to := Vector3.ZERO
			var spot: Variant = _hoist_spot(doc, hoist)
			var end: Variant = null if spot == null else _hoist_end(doc, hoist, lids)
			if end != null:
				var e: Vector3 = end
				if is_equal_approx(e.x, (spot as Vector3).x) and is_equal_approx(e.z, (spot as Vector3).z):
					chain = roundf((e.y - (spot as Vector3).y - ChainHoist.BODY.y) * 1e6) / 1e6
				else:
					var truss := KitDoc.find_item(doc, hoist["placement"]["parent"])
					to = (_hoist_xform(truss, hoist).affine_inverse() * e - Vector3(0.0, ChainHoist.BODY.y, 0.0))
					to = (to * 1e6).round() / 1e6
					chain = roundf(to.length() * 1e6) / 1e6
			hoist["params"]["chain"] = chain_def.clamp_value(chain, free)
			for k in ["x", "y", "z"]:
				hoist["params"]["chain_" + k] = hoist_type.param("chain_" + k).clamp_value(to[k], free)
	for scrim in scrims:
		var holder: Dictionary = holders.get(scrim["placement"]["parent"], {})
		if not holder.is_empty():
			ScrimWall.hang(scrim, holder, free)
