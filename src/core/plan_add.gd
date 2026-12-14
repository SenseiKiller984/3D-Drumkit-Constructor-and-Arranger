class_name PlanAdd
## Works out what to create when the user adds a part from the catalog.
## With a stand, rack or other tube selected, pieces that need an arm get one
## on a clamp: the clamp turns upright on a level tube, the arm turns toward
## the drummer, and each new clamp goes to a free stretch of tube.

## The arm a piece needs when its own mount kind isn't on the selection.
const ARM_FOR := {
	Socket.TOM_POST: "tom_arm",
	Socket.CYMBAL_POST: "cymbal_arm",
	Socket.PERCUSSION_POST: "percussion_arm",
	Socket.HIHAT: "closed_hihat_arm",
}
## Arms whose piece hangs back toward their +Z (the drummer); the others reach
## toward their -Z, so they turn their -Z toward the drummer.
const ARMS_FACING_DRUMMER := ["tom_arm"]
const ALONG_CHOICES := [0.6, 0.3, 0.85, 0.45, 0.15, 0.75, 0.95, 0.05]
const LEVEL_TUBE := 0.7  # |axis · up| below this counts as a level tube


## Returns {"specs": [new item spec, ...]} or {"error": reason}.
static func plan(doc: Dictionary, type_id: String, selected_id: String, at: Vector2, clamp_type: String = "multi_clamp") -> Dictionary:
	var t := PartRegistry.get_type(type_id)
	if t == null:
		return {"error": "Unknown part."}
	if t.is_floor():
		return {"specs": [_floor_spec("r0", type_id, at)]}
	var sel := KitDoc.find_item(doc, selected_id) if selected_id != "" else {}
	if not sel.is_empty():
		var stype := PartRegistry.get_type(sel["type"])
		if stype != null:
			for s in stype.sockets(sel["params"]):
				if t.mounts_on.has(s.kind) and MountRules.can_mount(doc, type_id, "", selected_id, s.id) == "":
					return {"specs": [{"ref": "r0", "type": type_id, "params": {}, "placement": KitDoc.mount_placement(selected_id, s.id, 0.5, 0.0)}]}
			var via_clamp := _via_clamp(doc, t, sel, stype, clamp_type)
			if not via_clamp.is_empty():
				return {"specs": via_clamp}
	if t.default_holder != "":
		var holder := PartRegistry.get_type(t.default_holder)
		if holder != null:
			for s in holder.sockets(holder.defaults()):
				if t.mounts_on.has(s.kind):
					return {"specs": [_floor_spec("r0", t.default_holder, at), {"ref": "r1", "type": type_id, "params": {}, "placement": _mount_ref("r0", s.id)}]}
	return {"error": "Select a stand or mount for the %s first." % t.name.to_lower()}


## The spin (degrees) that turns a piece mounted on a socket with world pose
## `socket_world` so its local +Z points as near `target` as it can.
static func spin_toward(socket_world: Transform3D, target: Vector3) -> float:
	var u := socket_world.basis.orthonormalized().inverse() * target
	if Vector2(u.x, u.z).length() < 1e-4:
		return 0.0
	return rad_to_deg(atan2(u.x, u.z))


## Clamp (+ arm) (+ piece) on a free stretch of one of the selection's tubes.
static func _via_clamp(doc: Dictionary, t: PartType, sel: Dictionary, stype: PartType, clamp_type: String) -> Array:
	var ct := PartRegistry.get_type(clamp_type)
	if ct == null:
		return []
	var arm_type := ""
	if not t.mounts_on.has(Socket.CLAMP_OUT):
		for k in t.mounts_on:
			if ARM_FOR.has(k) and PartRegistry.get_type(ARM_FOR[k]) != null:
				arm_type = ARM_FOR[k]
				break
		if arm_type == "":
			return []
	var spot := _free_spot(doc, sel, stype)
	if spot.is_empty():
		return []
	var world := KitWorld.compute(doc)
	var base: Transform3D = world["xforms"].get(sel["id"], Transform3D.IDENTITY)
	var s: Socket = spot["socket"]
	var along: float = spot["along"]
	var pose := base * s.pose(along)
	var clamp_params := {}
	var clamp_spin := 0.0
	if absf(pose.basis.y.normalized().dot(Vector3.UP)) < LEVEL_TUBE and ct.param("out_angle") != null:
		clamp_params = {"out_angle": 90.0}
		clamp_spin = spin_toward(pose, Vector3.UP)
	var specs := [{"ref": "r0", "type": clamp_type, "params": clamp_params, "placement": KitDoc.mount_placement(sel["id"], s.id, along, clamp_spin)}]
	var cp := ParamDef.sanitize(ct.params, clamp_params, false)
	var clamp_world := pose * Transform3D(Basis(Vector3.UP, deg_to_rad(clamp_spin))) * ct.mount_offset(cp)
	var out_socket := ct.socket(cp, "out")
	var out_pose := clamp_world * (out_socket.pose(0.0) if out_socket != null else Transform3D.IDENTITY)
	var to_drummer := _toward_drummer(doc, world, out_pose.origin)
	var first_type := t.id if arm_type == "" else arm_type
	var target := to_drummer if ARMS_FACING_DRUMMER.has(first_type) else -to_drummer
	var arm_spin := spin_toward(out_pose, target) if ARM_FOR.values().has(first_type) else 0.0
	specs.append({"ref": "r1", "type": first_type, "params": {}, "placement": _mount_ref("r0", "out", arm_spin)})
	if arm_type != "":
		var at := PartRegistry.get_type(arm_type)
		for a in at.sockets(at.defaults()):
			if t.mounts_on.has(a.kind):
				specs.append({"ref": "r2", "type": t.id, "params": {}, "placement": _mount_ref("r1", a.id)})
				break
	return specs


## The tube socket and `along` with the most room: the tube with the fewest
## pieces on it, at the first preset spot at least 12 % from the others.
static func _free_spot(doc: Dictionary, sel: Dictionary, stype: PartType) -> Dictionary:
	var best := {}
	var best_count := 1 << 30
	for s in stype.sockets(sel["params"]):
		if not s.is_tube():
			continue
		var used: Array[float] = []
		for it in doc["items"]:
			var p: Dictionary = it["placement"]
			if p["kind"] == "mount" and p["parent"] == sel["id"] and p["socket"] == s.id:
				used.append(float(p["along"]))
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


static func _floor_spec(ref: String, type_id: String, at: Vector2) -> Dictionary:
	return {"ref": ref, "type": type_id, "params": {}, "placement": KitDoc.floor_placement(at.x, at.y)}


static func _mount_ref(parent_ref: String, socket: String, spin: float = 0.0) -> Dictionary:
	return {"kind": "mount", "parent_ref": parent_ref, "socket": socket, "along": 0.5, "spin": spin}
