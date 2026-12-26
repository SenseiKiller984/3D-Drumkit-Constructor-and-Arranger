class_name KitWorld
## Computes where every item of a kit document sits in the world.


## Height of what a piece at (x, z) stands on: the highest top of
## environment.surface there (the decks of the stage and the riser, or the
## Floor's riser box), else the ground.
static func surface_height(env: Dictionary, x: float, z: float) -> float:
	return float(StageSurface.top_at(env, x, z).get("y", 0.0))


## Height the riser stands on, as environment.surface has it: its top less
## its height (its decks all have one height; the Floor's box stands on the
## ground). 0 with no riser.
static func riser_base(env: Dictionary) -> float:
	for top: Dictionary in env["surface"]:
		if top["name"] == "the riser":
			return maxf(0.0, float(top["y"]) - float(env["riser"]["height"]))
	return 0.0


## Where a ray first meets what pieces stand on: a standing top of
## environment.surface (its top, or a side, which stands on its top edge),
## or the ground. The point's y is the height a piece there stands at. Null
## when the ray meets none of them.
static func ray_surface_point(env: Dictionary, from: Vector3, dir: Vector3) -> Variant:
	var best: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	var top := 0.0
	for t: Dictionary in env["surface"]:
		if not t["stand"]:
			continue
		var y := float(t["y"])
		var base := minf(float(t["base"]), y)
		var box := AABB(Vector3(t["x0"], base, t["z0"]), Vector3(float(t["x1"]) - float(t["x0"]), y - base, float(t["z1"]) - float(t["z0"])))
		var hit: Variant = box.intersects_ray(from, dir)
		if hit != null and (best == null or from.distance_to(hit) < from.distance_to(best)):
			best = hit
			top = y
	if best == null:
		return null
	var p: Vector3 = best
	return Vector3(p.x, top, p.z)


## {"xforms": {id: Transform3D}, "orphans": PackedStringArray}. Items whose parent
## or socket is missing, or that sit in a mount cycle, are orphans placed at the origin.
static func compute(doc: Dictionary) -> Dictionary:
	var by_id := {}
	for it in doc["items"]:
		by_id[it["id"]] = it
	var socket_cache := {}
	var orphans := _find_orphans(by_id, [], socket_cache)
	var xforms := {}
	var env: Dictionary = doc["environment"]
	for id in by_id:
		_resolve(id, by_id, orphans, socket_cache, xforms, env)
	return {"xforms": xforms, "orphans": PackedStringArray(orphans.keys())}


## `world` (as compute gave it) with only `root_id` and what is mounted on it
## worked out again from `doc`: for an edit to that piece alone, which can't
## move anything else. A piece that makes a top (StageSurface.SOURCES) moves
## what stands on it, so then the whole kit is worked out again. `world`
## itself is left alone.
static func compute_subtree(doc: Dictionary, world: Dictionary, root_id: String) -> Dictionary:
	var root := KitDoc.find_item(doc, root_id)
	if StageSurface.SOURCES.has(root.get("type", "")):
		return compute(doc)
	var by_id := {}
	var children := {}
	for it in doc["items"]:
		by_id[it["id"]] = it
		var p: Dictionary = it["placement"]
		if p["kind"] == "mount":
			(children.get_or_add(p["parent"], []) as Array).append(it["id"])
	var xforms: Dictionary = (world["xforms"] as Dictionary).duplicate()
	if not by_id.has(root_id):
		return {"xforms": xforms, "orphans": world["orphans"]}
	var ids: Array[String] = [root_id]
	var subtree := {root_id: true}
	var i := 0
	while i < ids.size():
		for c in children.get(ids[i], []):
			if not subtree.has(c):
				subtree[c] = true
				ids.append(c)
		i += 1
	# Nothing outside the subtree hangs on it, so only its own orphans can change.
	var orphans := {}
	for id in world["orphans"]:
		if not subtree.has(id):
			orphans[id] = true
	var socket_cache := {}
	orphans.merge(_find_orphans(by_id, ids, socket_cache))
	for id in ids:
		xforms.erase(id)
	var env: Dictionary = doc["environment"]
	for id in ids:
		_resolve(id, by_id, orphans, socket_cache, xforms, env)
	return {"xforms": xforms, "orphans": PackedStringArray(orphans.keys())}


static func socket_world(doc: Dictionary, world: Dictionary, item_id: String, socket_id: String, along: float) -> Transform3D:
	var it := KitDoc.find_item(doc, item_id)
	var t := PartRegistry.get_type(it.get("type", ""))
	var base: Transform3D = world["xforms"].get(item_id, Transform3D.IDENTITY)
	if t == null:
		return base
	var s := t.socket(it["params"], socket_id)
	return base * s.pose(along) if s != null else base


## The orphans among `ids` (default: every item of `by_id`). `socket_cache`
## keeps each parent's sockets (_sockets_of) for _resolve.
static func _find_orphans(by_id: Dictionary, ids: Array = [], socket_cache: Dictionary = {}) -> Dictionary:
	var orphans := {}
	var check: Array = ids if not ids.is_empty() else by_id.keys()
	for id in check:
		var chain := {}
		var cur: String = id
		while true:
			var p: Dictionary = by_id[cur]["placement"]
			if p["kind"] != "mount":
				break
			chain[cur] = true
			var parent: String = p["parent"]
			if not by_id.has(parent):
				orphans[cur] = true
				break
			if chain.has(parent):
				# Walk the loop from parent and mark every member.
				var loop: String = parent
				while true:
					orphans[loop] = true
					loop = by_id[loop]["placement"]["parent"]
					if loop == parent:
						break
				break
			cur = parent
	# Missing sockets.
	for id in check:
		var p: Dictionary = by_id[id]["placement"]
		if p["kind"] == "mount" and not orphans.has(id) and by_id.has(p["parent"]):
			if not _sockets_of(p["parent"], by_id, socket_cache).has(p["socket"]):
				orphans[id] = true
	return orphans


## Piece `id`'s sockets by id ({} for an unknown type), worked out once per
## piece and kept in `socket_cache`: a drum with mics on its hoop is asked for
## each of them. Each type's sockets for each set of settings are kept from
## one compute to the next too (_socket_memo): a drag works the same kit out
## again and again, and a stage's decks are many alike.
static func _sockets_of(id: String, by_id: Dictionary, socket_cache: Dictionary) -> Dictionary:
	if not socket_cache.has(id):
		var it: Dictionary = by_id[id]
		var t := PartRegistry.get_type(it["type"])
		var by_sid := {}
		if t != null:
			var key := [t.get_instance_id(), it["params"]]
			var kept: Variant = _socket_memo.get(key)
			if kept != null:
				by_sid = kept
			else:
				for s in t.sockets(it["params"]):
					by_sid[s.id] = s
				if _socket_memo.size() >= SOCKET_MEMO_MAX:
					_socket_memo.clear()
				_socket_memo[[t.get_instance_id(), (it["params"] as Dictionary).duplicate(true)]] = by_sid
		socket_cache[id] = by_sid
	return socket_cache[id]


## Sockets by id for a part type (by its instance) and a set of its
## settings, as _sockets_of worked them out: {[type id, params]: {id: Socket}}.
## Sockets are never changed once made. Cleared at SOCKET_MEMO_MAX.
static var _socket_memo := {}
const SOCKET_MEMO_MAX := 4096


static func _resolve(id: String, by_id: Dictionary, orphans: Dictionary, socket_cache: Dictionary, xforms: Dictionary, env: Dictionary) -> Transform3D:
	if xforms.has(id):
		return xforms[id]
	var it: Dictionary = by_id[id]
	var p: Dictionary = it["placement"]
	var t := Transform3D.IDENTITY
	if orphans.has(id):
		t = Transform3D(Basis.IDENTITY, Vector3(0, surface_height(env, 0, 0), 0))
	elif p["kind"] == "floor":
		var x := float(p["x"])
		var z := float(p["z"])
		# A piece on the ground (a deck) stands at y 0 over the stage and riser too.
		var ftype := PartRegistry.get_type(it["type"])
		var y := 0.0 if ftype != null and ftype.on_ground else surface_height(env, x, z)
		t = Transform3D(Basis(Vector3.UP, deg_to_rad(float(p["rot_y"]))), Vector3(x, y, z))
	elif RoomPieces.KINDS.has(p["kind"]):
		t = RoomPieces.xform(env, it)
	else:
		var parent_id: String = p["parent"]
		var parent_t := _resolve(parent_id, by_id, orphans, socket_cache, xforms, env)
		var socket: Socket = _sockets_of(parent_id, by_id, socket_cache)[p["socket"]]
		var ctype := PartRegistry.get_type(it["type"])
		var offset := ctype.mount_offset(it["params"]) if ctype != null else Transform3D.IDENTITY
		t = parent_t * socket.pose(float(p["along"])) * Transform3D(Basis(Vector3.UP, deg_to_rad(float(p["spin"]))), Vector3.ZERO) * offset
	xforms[id] = t
	return t
