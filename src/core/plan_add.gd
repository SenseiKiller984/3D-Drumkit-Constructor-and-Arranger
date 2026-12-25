class_name PlanAdd
## Works out what to create when the user adds a part from the catalog.
## With a stand, rack or other tube selected, pieces that need an arm get one
## on a clamp: the clamp turns upright on a level tube, the arm turns toward
## the drummer, and each new clamp goes to a free stretch of tube.
## With a bass drum selected, a tom goes on the shell mount (switching it on)
## or on a hoop clamp; routes() lists the choices so the user can pick.

## The arm a piece needs when its own mount kind isn't on the selection.
const ARM_FOR := {
	Socket.TOM_POST: "tom_arm",
	Socket.CYMBAL_POST: "cymbal_arm",
	Socket.PERCUSSION_POST: "percussion_arm",
	Socket.HIHAT: "closed_hihat_arm",
}
## Pieces that take an arm of their own on a clamp, though their mount kind
## has none in ARM_FOR (a side snare gets a holder; a snare drum doesn't).
const ARM_FOR_TYPE := {"side_snare": "side_snare_holder"}
## Arms whose piece hangs back toward their +Z (the drummer); the others reach
## toward their -Z, so they turn their -Z toward the drummer.
const ARMS_FACING_DRUMMER := ["tom_arm"]
## Arms whose clamp turns its out side toward the drummer on an upright tube,
## so a wide piece on them hangs clear of the tube.
const CLAMPS_FACING_DRUMMER := ["side_snare_holder"]
## A side snare's holder goes where the snare's head comes level with the
## kit's snare (SIDE_SPOTS nearest spots tried), turned off the drummer line
## (degrees) and lengthened (cm) only as far as it takes to clear the kit.
const SIDE_SPOTS := 3
const SIDE_TURNS := [0.0, 45.0, -45.0, 90.0, -90.0]
const SIDE_LENGTHS := [15.0, 22.0, 30.0]
const ALONG_CHOICES := [0.6, 0.3, 0.85, 0.45, 0.15, 0.75, 0.95, 0.05]
const LEVEL_TUBE := 0.7  # |axis · up| below this counts as a level tube
## Bass drum types and the param that switches on their shell tom mount.
const SHELL_MOUNT_PARAM := {"kick_drum": "tom_mount"}
## What goes on an empty shell mount to hold toms.
const SHELL_HOLDER := "double_tom_holder"
## Spots on a bass drum hoop (0 = top, 1 = side): near the top first.
const HOOP_ALONG := [0.45, 0.25, 0.65]
const HOOP_SOCKETS := ["hoop_left", "hoop_right"]
## How far (cm) a tom arm on a hoop clamp rises per try to clear the drum.
const HOOP_LIFT_STEP := 5.0
## Metres up a catalog click hangs a wall panel's middle when no tip
## suggests a spot.
const PANEL_V := 1.5
## The walls a catalog click tries for a wall panel when no tip suggests a
## spot: those the default front view sees first.
const PANEL_WALLS := ["back", "left", "right", "front"]
const EVERY_CORNER := "Every corner already has a bass trap."
const ROUTE_LABELS := {
	"shell": "On the bass drum's shell mount",
	"hoop": "On a clamp on the bass drum hoop",
}


## The ways a piece can go on the selection when there is a choice to make:
## [{id, label}], or [] when there is one way or none.
static func routes(doc: Dictionary, type_id: String, selected_id: String) -> Array:
	var t := PartRegistry.get_type(type_id)
	var sel := KitDoc.find_item(doc, selected_id) if selected_id != "" else {}
	if t == null or sel.is_empty() or not _needs_kick_route(t, sel):
		return []
	var out := []
	if not _shell_plan(doc, t, sel).is_empty():
		out.append({"id": "shell", "label": ROUTE_LABELS["shell"]})
	if not _hoop_plan(doc, t, sel).is_empty():
		out.append({"id": "hoop", "label": ROUTE_LABELS["hoop"]})
	return out


## A piece that sits on a tom post, added with a bass drum selected.
static func _needs_kick_route(t: PartType, sel: Dictionary) -> bool:
	return SHELL_MOUNT_PARAM.has(sel["type"]) and t.mounts_on.has(Socket.TOM_POST) and not t.is_floor()


## Returns {"specs": [new item spec, ...], "updates": {id: param patch}} or
## {"error": reason}. `route` picks one of routes(); "" takes the first.
## A room piece ignores the selection and goes where room_placement() says,
## from `room_hit` (RoomGeometry.ray_hit) or, without one, a catalog click,
## which avoids the surfaces `faded` ({surface: true}) out of the camera's way.
static func plan(doc: Dictionary, type_id: String, selected_id: String, at: Vector2, clamp_type: String = "multi_clamp", route: String = "", room_hit: Dictionary = {}, faded: Dictionary = {}) -> Dictionary:
	var t := PartRegistry.get_type(type_id)
	if t == null:
		return {"error": "Unknown part."}
	if RoomPieces.is_room_type(type_id):
		var r := room_placement(doc, type_id, room_hit, faded)
		if r.has("error"):
			return r
		return {"specs": [{"ref": "r0", "type": r["type"], "params": r.get("params", {}), "placement": r["placement"]}], "updates": {}}
	if t.is_floor():
		var spec := _floor_spec("r0", type_id, at)
		spec["params"] = _from_kit(doc, t)
		return {"specs": [spec]}
	var sel := KitDoc.find_item(doc, selected_id) if selected_id != "" else {}
	if not sel.is_empty():
		var stype := PartRegistry.get_type(sel["type"])
		if stype != null:
			for s in stype.sockets(sel["params"]):
				if t.mounts_on.has(s.kind) and MountRules.can_mount(doc, type_id, "", selected_id, s.id) == "":
					return {"specs": [{"ref": "r0", "type": type_id, "params": {}, "placement": KitDoc.mount_placement(selected_id, s.id, 0.5, 0.0)}]}
			if _needs_kick_route(t, sel):
				var shell := _shell_plan(doc, t, sel) if route != "hoop" else {}
				if not shell.is_empty():
					return shell
				var hoop := _hoop_plan(doc, t, sel) if route != "shell" else []
				if not hoop.is_empty():
					return {"specs": hoop}
				if route == "hoop":
					return {"error": "There's no room on the bass drum hoop for the %s." % t.name.to_lower()}
			elif SHELL_MOUNT_PARAM.has(sel["type"]):
				var on_hoop := _hoop_plan(doc, t, sel)
				if not on_hoop.is_empty():
					return {"specs": on_hoop}
			var via_clamp := _via_clamp(doc, t, sel, stype, clamp_type)
			if not via_clamp.is_empty():
				return {"specs": via_clamp}
	if t.default_holder != "":
		var holder := PartRegistry.get_type(t.default_holder)
		if holder != null:
			for s in holder.sockets(holder.defaults()):
				if t.mounts_on.has(s.kind):
					var holder_spec := _floor_spec("r0", t.default_holder, at)
					holder_spec["params"] = t.holder_params.duplicate()
					return {"specs": [holder_spec, {"ref": "r1", "type": type_id, "params": {}, "placement": _mount_ref("r0", s.id)}]}
	return {"error": "Select a stand or mount for the %s first." % t.name.to_lower()}


## Where a new room piece goes: {"type", "placement"} (and "params" when a
## tip says which panel) or {"error"}.
## - On a ray hit: a panel on the hit surface, centred at the hit but inside
##   the surface (RoomRules.clamp_panel), its type following the surface; a
##   trap in the corner nearest the hit.
## - Without one (a catalog click): the first suggested spot of its kind
##   (RoomAnalysis tips). Else a panel goes to the free spot nearest the
##   middle of the first surface with room: for a wall panel PANEL_V up on
##   the PANEL_WALLS in turn, those not `faded` out of the camera's way
##   first; for a ceiling panel, the ceiling. With no room anywhere it is
##   refused. A trap goes in the first free corner, back corners first.
static func room_placement(doc: Dictionary, type_id: String, room_hit: Dictionary, faded: Dictionary = {}) -> Dictionary:
	var env: Dictionary = doc["environment"]
	if not RoomGeometry.enabled(env):
		return {"error": RoomPieces.WALLS_OFF}
	var t := PartRegistry.get_type(type_id)
	if t == null:
		return {"error": "Unknown part."}
	if t.mounts_on.has("corner"):
		if RoomPieces.free_corner(doc) == "":
			return {"error": EVERY_CORNER}
		var corner := RoomGeometry.nearest_corner(env, room_hit["point"]) if not room_hit.is_empty() else RoomPieces.free_corner(doc)
		return {"type": type_id, "placement": KitDoc.corner_placement(corner)}
	var size := AcousticPanel.panel_size(t.defaults())
	if not room_hit.is_empty():
		var surface: String = room_hit["surface"]
		if not RoomGeometry.WALLS.has(surface) and surface != "ceiling":
			return {"error": "A %s can't go there." % t.name.to_lower()}
		var uv := RoomRules.clamp_panel(env, surface, size, Vector2(room_hit["u"], room_hit["v"]))
		return {"type": RoomPieces.type_for_surface(type_id, surface), "placement": KitDoc.surface_placement(surface, uv.x, uv.y)}
	var world := KitWorld.compute(doc)
	for tip in RoomAnalysis.compute(doc, world)["tips"]:
		var add: Dictionary = tip["add"]
		if add.get("type", "") == type_id:
			return {"type": type_id, "params": add.get("params", {}).duplicate(), "placement": add["placement"].duplicate()}
	var surfaces := ["ceiling"]
	if t.mounts_on.has("wall"):
		surfaces = PANEL_WALLS.filter(func(w: String) -> bool: return not faded.has(w))
		surfaces.append_array(PANEL_WALLS.filter(func(w: String) -> bool: return faded.has(w)))
	var spot := RoomAnalysis.free_panel_spot(doc, world, surfaces, t.defaults()["size"], PANEL_V)
	if spot.is_empty():
		return {"error": "There's no free space left for a %s." % t.name.to_lower()}
	return {"type": type_id, "placement": KitDoc.surface_placement(spot["surface"], spot["u"], spot["v"])}


## The spin (degrees) that turns a piece mounted on a socket with world pose
## `socket_world` so its local +Z points as near `target` as it can.
static func spin_toward(socket_world: Transform3D, target: Vector3) -> float:
	var u := socket_world.basis.orthonormalized().inverse() * target
	if Vector2(u.x, u.z).length() < 1e-4:
		return 0.0
	return rad_to_deg(atan2(u.x, u.z))


## A piece on a bass drum's shell mount: on a free post of the holder already
## there, or on a new holder (switching the mount on if it is off). {} if full.
static func _shell_plan(doc: Dictionary, t: PartType, sel: Dictionary) -> Dictionary:
	var stype := PartRegistry.get_type(sel["type"])
	var key: String = SHELL_MOUNT_PARAM[sel["type"]]
	var params: Dictionary = sel["params"].duplicate()
	params[key] = true
	var world := KitWorld.compute(doc)
	if not world["xforms"].has(sel["id"]):
		return {}
	var facing := _kick_facing(world, sel["id"])
	for s in stype.sockets(params):
		if s.kind != Socket.BASS_DRUM_MOUNT:
			continue
		var holder := _child_on(doc, sel["id"], s.id)
		if not holder.is_empty():
			var ht := PartRegistry.get_type(holder["type"])
			if ht == null or not world["xforms"].has(holder["id"]):
				return {}
			for hs in ht.sockets(holder["params"]):
				if t.mounts_on.has(hs.kind) and MountRules.can_mount(doc, t.id, "", holder["id"], hs.id) == "":
					var post: Transform3D = world["xforms"][holder["id"]] * hs.pose(0.5)
					var spin := spin_toward(post, facing)
					return {"specs": [{"ref": "r0", "type": t.id, "params": {}, "placement": KitDoc.mount_placement(holder["id"], hs.id, 0.5, spin)}]}
			return {}
		var nt := PartRegistry.get_type(SHELL_HOLDER)
		if nt == null:
			return {}
		var mount: Transform3D = world["xforms"][sel["id"]] * s.pose(0.5)
		var hspin := spin_toward(mount, facing)
		var hp := nt.defaults()
		var hworld := mount * Transform3D(Basis(Vector3.UP, deg_to_rad(hspin))) * nt.mount_offset(hp)
		for hs in nt.sockets(hp):
			if t.mounts_on.has(hs.kind):
				var post := hworld * hs.pose(0.5)
				var tspin := spin_toward(post, facing)
				var updates := {} if sel["params"].get(key, false) else {sel["id"]: {key: true}}
				return {"specs": [
					{"ref": "r0", "type": SHELL_HOLDER, "params": {}, "placement": KitDoc.mount_placement(sel["id"], s.id, 0.5, hspin)},
					{"ref": "r1", "type": t.id, "params": {}, "placement": _mount_ref("r0", hs.id, tspin)},
				], "updates": updates}
	return {}


## A hoop clamp (+ arm) (+ piece) near the top of a bass drum hoop, on the
## side with fewer pieces (left first), at the first free spot where the new
## pieces clear the kit; a tom arm rises as far as it must for that.
## [] if no spot is clear.
static func _hoop_plan(doc: Dictionary, t: PartType, sel: Dictionary) -> Array:
	var stype := PartRegistry.get_type(sel["type"])
	var sides := []
	for sid in HOOP_SOCKETS:
		var s := stype.socket(sel["params"], sid)
		if s != null:
			sides.append({"socket": s, "used": _used_along(doc, sel["id"], sid)})
	if sides.size() == 2 and (sides[1]["used"] as Array).size() < (sides[0]["used"] as Array).size():
		sides.reverse()
	var facing := _kick_facing(KitWorld.compute(doc), sel["id"])
	for side in sides:
		var used: Array[float] = side["used"]
		for a in HOOP_ALONG:
			if not used.all(func(u: float) -> bool: return absf(u - a) >= 0.12):
				continue
			var specs := _via_clamp(doc, t, sel, stype, "hoop_clamp", {"socket": side["socket"], "along": a}, facing)
			if specs.is_empty():
				return []
			specs = _lifted_clear(doc, specs)
			if not specs.is_empty():
				return specs
	return []


## `specs` if the pieces they add go through nothing in `doc`; otherwise with
## their tom arm raised a step at a time until they don't. [] if they never do.
static func _lifted_clear(doc: Dictionary, specs: Array) -> Array:
	if _clear(doc, specs):
		return specs
	for spec in specs:
		if spec["type"] != "tom_arm":
			continue
		var h := PartRegistry.get_type("tom_arm").param("height")
		var height: float = float(spec["params"].get("height", h.default_value)) + HOOP_LIFT_STEP
		while height <= h.max_value:
			spec["params"] = (spec["params"] as Dictionary).merged({"height": height}, true)
			if _clear(doc, specs):
				return specs
			height += HOOP_LIFT_STEP
	return []


## Whether the pieces `specs` mount (on `doc` and each other) go through
## nothing.
static func _clear(doc: Dictionary, specs: Array) -> bool:
	var work: Dictionary = doc.duplicate(true)
	var ids := {}
	for spec in specs:
		var t := PartRegistry.get_type(spec["type"])
		var src: Dictionary = spec["placement"]
		var parent: String = ids.get(src["parent_ref"], "") if src.has("parent_ref") else src.get("parent", "")
		var id := "plan_" + str(spec["ref"])
		work["items"].append({"id": id, "type": spec["type"], "params": ParamDef.sanitize(t.params, spec.get("params", {}), work.get("free_mode", false)), "placement": KitDoc.mount_placement(parent, src["socket"], src.get("along", 0.5), src.get("spin", 0.0)), "locked": false})
		ids[spec["ref"]] = id
	var only := {}
	for ref in ids:
		only[ids[ref]] = true
	return Overlap.pairs(work, KitWorld.compute(work), only).is_empty()


## Level direction a bass drum's batter head faces (toward its drummer):
## toms on it hang straight back that way, side by side.
static func _kick_facing(world: Dictionary, kick_id: String) -> Vector3:
	var z: Vector3 = (world["xforms"].get(kick_id, Transform3D.IDENTITY) as Transform3D).basis.z
	z.y = 0.0
	return z.normalized() if z.length() > 1e-4 else Vector3(0, 0, 1)


static func _child_on(doc: Dictionary, parent_id: String, socket_id: String) -> Dictionary:
	for it in doc["items"]:
		var p: Dictionary = it["placement"]
		if p["kind"] == "mount" and p["parent"] == parent_id and p["socket"] == socket_id:
			return it
	return {}


static func _used_along(doc: Dictionary, parent_id: String, socket_id: String) -> Array[float]:
	var used: Array[float] = []
	for it in doc["items"]:
		var p: Dictionary = it["placement"]
		if p["kind"] == "mount" and p["parent"] == parent_id and p["socket"] == socket_id:
			used.append(float(p["along"]))
	return used


## Clamp (+ arm) (+ piece) on a free stretch of one of the selection's tubes,
## or on `spot` ({socket, along}) when given. The arm faces the drummer, or
## `facing` (a level direction) when given.
## The specs that put `type_id` on tube `socket_id` of `parent_id` at
## `along` the way the app does: a clamp (turned so its arm stands up on a
## level tube), then an arm if the piece needs one, facing `facing` (a world
## direction; zero = toward the drummer). Empty if it cannot go there.
static func clamp_chain(doc: Dictionary, type_id: String, parent_id: String, socket_id: String, along: float, facing: Vector3 = Vector3.ZERO, clamp_type: String = "multi_clamp") -> Array:
	var t := PartRegistry.get_type(type_id)
	var sel := KitDoc.find_item(doc, parent_id)
	var stype := PartRegistry.get_type(sel.get("type", ""))
	if t == null or stype == null:
		return []
	var s := stype.socket(sel["params"], socket_id)
	if s == null or s.kind != Socket.TUBE:  # clamps go on tubes, not on drum hoops
		return []
	return _via_clamp(doc, t, sel, stype, clamp_type, {"socket": s, "along": along}, facing)


## The arm `t` needs on a clamp: its own (ARM_FOR_TYPE) first, then the one
## for its mount kind (ARM_FOR); "" for none.
static func arm_for(t: PartType) -> String:
	var own: String = ARM_FOR_TYPE.get(t.id, "")
	if own != "" and PartRegistry.get_type(own) != null:
		return own
	for k in t.mounts_on:
		if ARM_FOR.has(k) and PartRegistry.get_type(ARM_FOR[k]) != null:
			return ARM_FOR[k]
	return ""


static func _via_clamp(doc: Dictionary, t: PartType, sel: Dictionary, stype: PartType, clamp_type: String, spot: Dictionary = {}, facing: Vector3 = Vector3.ZERO, world: Dictionary = {}) -> Array:
	var ct := PartRegistry.get_type(clamp_type)
	if ct == null:
		return []
	var arm_type := ""
	if not t.mounts_on.has(Socket.CLAMP_OUT):
		arm_type = arm_for(t)
		if arm_type == "":
			return []
	# What goes on the clamp's out side: the arm, or the piece itself.
	var on_clamp := arm_type if arm_type != "" else t.id
	if spot.is_empty() and CLAMPS_FACING_DRUMMER.has(on_clamp):
		return _side_snare_chain(doc, t, sel, stype, clamp_type, facing)
	if spot.is_empty():
		spot = _free_spot(doc, sel, stype)
	if spot.is_empty():
		return []
	if world.is_empty():
		world = KitWorld.compute(doc)
	var base: Transform3D = world["xforms"].get(sel["id"], Transform3D.IDENTITY)
	var s: Socket = spot["socket"]
	var along: float = spot["along"]
	var pose := base * s.pose(along)
	var clamp_params := {}
	var clamp_spin := 0.0
	var tube_up := pose.basis.y.normalized().dot(Vector3.UP)
	var angle_def := ct.param("out_angle")
	if absf(tube_up) < LEVEL_TUBE and angle_def != null:
		# Turn the clamp so its out side faces up, then angle the arm off the
		# tube until it stands straight up (as far as the clamp allows).
		clamp_params = {"out_angle": clampf(rad_to_deg(acos(clampf(tube_up, -1.0, 1.0))), angle_def.min_value, angle_def.max_value)}
		clamp_spin = spin_toward(pose, Vector3.UP)
	elif CLAMPS_FACING_DRUMMER.has(on_clamp):
		clamp_spin = spin_toward(pose, facing if facing != Vector3.ZERO else _toward_drummer(doc, world, pose.origin))
	var specs := [{"ref": "r0", "type": clamp_type, "params": clamp_params, "placement": KitDoc.mount_placement(sel["id"], s.id, along, clamp_spin)}]
	var cp := ParamDef.sanitize(ct.params, clamp_params, false)
	var clamp_world := pose * Transform3D(Basis(Vector3.UP, deg_to_rad(clamp_spin))) * ct.mount_offset(cp)
	var out_socket := ct.socket(cp, "out")
	var out_pose := clamp_world * (out_socket.pose(0.0) if out_socket != null else Transform3D.IDENTITY)
	var to_drummer := facing if facing != Vector3.ZERO else _toward_drummer(doc, world, out_pose.origin)
	var target := to_drummer if ARMS_FACING_DRUMMER.has(on_clamp) else -to_drummer
	var arm_spin := spin_toward(out_pose, target) if ARM_FOR.values().has(on_clamp) or ARM_FOR_TYPE.values().has(on_clamp) else 0.0
	specs.append({"ref": "r1", "type": on_clamp, "params": {}, "placement": _mount_ref("r0", "out", arm_spin)})
	if arm_type != "":
		var at := PartRegistry.get_type(arm_type)
		for a in at.sockets(at.defaults()):
			if t.mounts_on.has(a.kind):
				specs.append({"ref": "r2", "type": t.id, "params": {}, "placement": _mount_ref("r1", a.id)})
				break
	return specs


## A side snare's holder (+ the side snare) on a clamp on one of the
## selection's tubes: at the spot that brings the snare's head nearest the
## height of the kit's snare (or of a side snare on its own stand), turned
## off the drummer line and lengthened only as far as it takes to go through
## nothing. When nothing is clear, the nearest spot as it is, for the overlap
## guard to name what is in the way. [] if there is no free stretch of tube.
static func _side_snare_chain(doc: Dictionary, t: PartType, sel: Dictionary, stype: PartType, clamp_type: String, facing: Vector3) -> Array:
	var world := KitWorld.compute(doc)
	var want := _snare_head_y(doc, world)
	var above := _head_above_basket()
	var spots := []
	for s in stype.sockets(sel["params"]):
		if s.kind != Socket.TUBE:
			continue
		var used := _used_along(doc, sel["id"], s.id)
		for i in range(1, 20):
			var a := i * 0.05
			if not used.all(func(u: float) -> bool: return absf(u - a) >= 0.12):
				continue
			var specs := _via_clamp(doc, t, sel, stype, clamp_type, {"socket": s, "along": a}, facing, world)
			if specs.size() < 2:
				continue
			var holder: Transform3D = _spec_poses(doc, world, specs)["r1"]
			var basket := PartRegistry.get_type(specs[1]["type"]).socket(_spec_params(doc, specs[1]), "basket")
			var y := (holder * basket.pose(0.0)).origin.y + above
			spots.append({"socket": s, "along": a, "miss": absf(y - want), "used": used.size()})
	if spots.is_empty():
		return []
	spots.sort_custom(func(x: Dictionary, z: Dictionary) -> bool:
		return x["miss"] < z["miss"] - 0.005 or (absf(x["miss"] - z["miss"]) <= 0.005 and x["used"] < z["used"]))
	var first := []
	for spot in spots.slice(0, SIDE_SPOTS):
		var s: Socket = spot["socket"]
		var at := ((world["xforms"].get(sel["id"], Transform3D.IDENTITY) as Transform3D) * s.pose(spot["along"])).origin
		var ahead := facing if facing != Vector3.ZERO else _toward_drummer(doc, world, at)
		for turn in SIDE_TURNS:
			var dir := facing if turn == 0.0 else ahead.rotated(Vector3.UP, deg_to_rad(turn))
			for length in SIDE_LENGTHS:
				var specs := _via_clamp(doc, t, sel, stype, clamp_type, spot, dir, world)
				if specs.size() < 2:
					continue
				if length != SIDE_LENGTHS[0]:
					specs[1]["params"] = (specs[1]["params"] as Dictionary).merged({"length": length}, true)
				if first.is_empty():
					first = specs
				if _clear(doc, specs):
					return specs
	return first


## Height of the kit's first snare's head, or else of a side snare's head on
## its own snare stand.
static func _snare_head_y(doc: Dictionary, world: Dictionary) -> float:
	for it in doc["items"]:
		if it["type"] == "snare_drum" and world["xforms"].has(it["id"]):
			var t := PartRegistry.get_type("snare_drum")
			var p := ParamDef.sanitize(t.params, it["params"], doc.get("free_mode", false))
			return ((world["xforms"][it["id"]] as Transform3D) * (t.strike_points(p)[0]["pos"] as Vector3)).y
	var side := PartRegistry.get_type("side_snare")
	var stand := PartRegistry.get_type(side.default_holder)
	var sp := ParamDef.sanitize(stand.params, side.holder_params, false)
	return stand.socket(sp, "basket").pose(0.0).origin.y + _head_above_basket()


## How far a side snare's head (at its defaults) sits above its basket.
static func _head_above_basket() -> float:
	var side := PartRegistry.get_type("side_snare")
	var p := side.defaults()
	return (side.mount_offset(p) * (side.strike_points(p)[0]["pos"] as Vector3)).y


## A spec's params as the kit will hold them.
static func _spec_params(doc: Dictionary, spec: Dictionary) -> Dictionary:
	var t := PartRegistry.get_type(spec["type"])
	return ParamDef.sanitize(t.params, spec.get("params", {}), doc.get("free_mode", false))


## World poses, by ref, of the pieces `specs` add to `doc` (whose poses are
## `world`), composed the way KitWorld places mounted pieces.
static func _spec_poses(doc: Dictionary, world: Dictionary, specs: Array) -> Dictionary:
	var poses := {}
	var by_ref := {}
	for spec in specs:
		var src: Dictionary = spec["placement"]
		var parent_xf: Transform3D
		var parent_t: PartType
		var parent_p: Dictionary
		if src.has("parent_ref"):
			var ps: Dictionary = by_ref[src["parent_ref"]]
			parent_xf = poses[src["parent_ref"]]
			parent_t = PartRegistry.get_type(ps["type"])
			parent_p = _spec_params(doc, ps)
		else:
			var parent := KitDoc.find_item(doc, src["parent"])
			parent_xf = world["xforms"].get(src["parent"], Transform3D.IDENTITY)
			parent_t = PartRegistry.get_type(parent["type"])
			parent_p = parent["params"]
		var socket := parent_t.socket(parent_p, src["socket"])
		var t := PartRegistry.get_type(spec["type"])
		poses[spec["ref"]] = parent_xf * socket.pose(float(src.get("along", 0.5))) * Transform3D(Basis(Vector3.UP, deg_to_rad(float(src.get("spin", 0.0)))), Vector3.ZERO) * t.mount_offset(_spec_params(doc, spec))
		by_ref[spec["ref"]] = spec
	return poses


## The tube socket and `along` with the most room: the tube with the fewest
## pieces on it, at the first preset spot at least 12 % from the others.
static func _free_spot(doc: Dictionary, sel: Dictionary, stype: PartType) -> Dictionary:
	var best := {}
	var best_count := 1 << 30
	for s in stype.sockets(sel["params"]):
		if s.kind != Socket.TUBE:
			continue
		var used := _used_along(doc, sel["id"], s.id)
		if used.size() >= best_count:
			continue
		for a in ALONG_CHOICES:
			if used.all(func(u: float) -> bool: return absf(u - a) >= 0.12):
				best = {"socket": s, "along": a}
				best_count = used.size()
				break
	return best


## Level unit vector from `from` toward the first throne (or +Z without one).
static func _toward_drummer(doc: Dictionary, world: Dictionary, from: Vector3) -> Vector3:
	var throne := KitDoc.first_throne(doc)
	if not throne.is_empty() and world["xforms"].has(throne["id"]):
		var d: Vector3 = (world["xforms"][throne["id"]] as Transform3D).origin - from
		d.y = 0.0
		if d.length() > 0.05:
			return d.normalized()
	return Vector3(0, 0, 1)


## The settings a new piece takes from the kit (PartType.defaults_in) where
## they differ from its own defaults, which the store fills in: a deck takes
## the kit's deck set. Only those, so a piece that gets plugged in when it
## comes in without a "plug" still does.
static func _from_kit(doc: Dictionary, t: PartType) -> Dictionary:
	var own := t.defaults()
	var kit := t.defaults_in(doc)
	var out := {}
	for k in kit:
		if not own.has(k) or kit[k] != own[k]:
			out[k] = kit[k]
	return out


static func _floor_spec(ref: String, type_id: String, at: Vector2) -> Dictionary:
	return {"ref": ref, "type": type_id, "params": {}, "placement": KitDoc.floor_placement(at.x, at.y)}


static func _mount_ref(parent_ref: String, socket: String, spin: float = 0.0) -> Dictionary:
	return {"kind": "mount", "parent_ref": parent_ref, "socket": socket, "along": 0.5, "spin": spin}
