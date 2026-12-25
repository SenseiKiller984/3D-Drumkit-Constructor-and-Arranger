class_name DropPlan
## What dropping a catalog part at a spot in the 3D view would add. The drag
## preview and the drop both use it, so they can't disagree: the preview shows
## `work`'s new pieces, red when `reason` is set, and the drop commits `specs`
## and `updates` with no moving aside. A stage piece goes where StageSnap
## puts it: a deck edge to edge with its neighbours, stairs and the like
## against a deck's edge.


## `target_id`: the piece under the pointer ("" for none), which the part goes
## onto if it can. `at`: the floor point (x, z) under the pointer, in metres.
## Returns {"error": "" unless there is nothing to show, "specs", "updates",
## "work", "ids", "reason": "" when the drop would be accepted, "target": the
## existing piece the part mounts onto, or ""}.
## With no `route`, a part that can go onto a bass drum two ways (shell mount
## or hoop clamp) takes the first way that is clear; red only when every way
## is blocked.
## `room_hit`: where the pointer meets the room (RoomGeometry.ray_hit), which
## a room piece goes on; room pieces ignore `target_id`.
static func compute(store: KitStore, type_id: String, target_id: String, at: Vector2, route: String = "", room_hit: Dictionary = {}) -> Dictionary:
	if RoomPieces.is_room_type(type_id):
		target_id = ""
	if route == "":
		var first := {}
		for c in PlanAdd.routes(store.doc, type_id, target_id):
			var r := _compute(store, type_id, target_id, at, c["id"], room_hit)
			if r["error"] == "" and r["reason"] == "":
				return r
			if first.is_empty():
				first = r
		if not first.is_empty():
			return first
	return _compute(store, type_id, target_id, at, route, room_hit)


## The ways onto the piece (PlanAdd.routes) that a drop could take without
## going through anything, for the menu that asks which way.
static func clear_routes(store: KitStore, type_id: String, target_id: String, at: Vector2, room_hit: Dictionary = {}) -> Array:
	var out := []
	for c in PlanAdd.routes(store.doc, type_id, target_id):
		var r := _compute(store, type_id, target_id, at, c["id"], room_hit)
		if r["error"] == "" and r["reason"] == "":
			out.append(c)
	return out


static func _compute(store: KitStore, type_id: String, target_id: String, at: Vector2, route: String, room_hit: Dictionary = {}) -> Dictionary:
	var plan := PlanAdd.plan(store.doc, type_id, target_id, at, "multi_clamp", route, room_hit)
	if plan.has("error"):
		return _nothing(_drop_error(type_id, target_id, plan["error"]))
	var specs := snap_specs(store.doc, plan["specs"])
	var updates: Dictionary = plan.get("updates", {})
	var trial := store.try_add(specs, updates, false)
	var target := ""
	for spec in specs:
		var placement: Dictionary = spec["placement"]
		if placement.has("parent") and not placement.has("parent_ref"):
			target = placement["parent"]
			break
	return {"error": "", "specs": specs, "updates": updates, "work": trial["work"], "ids": trial["ids"], "reason": trial["reason"], "target": target}


## `specs` with each stage piece on the floor that StageSnap places put
## where it puts it, with any params that come with it (the stairs' height).
## `by_click`: they are added by a catalog click at the view's centre, so
## they go where StageSnap.click puts them.
static func snap_specs(doc: Dictionary, specs: Array, by_click: bool = false) -> Array:
	var out := []
	for spec: Dictionary in specs:
		var p: Dictionary = spec["placement"]
		var t := PartRegistry.get_type(spec["type"])
		if p.get("kind", "") != "floor" or t == null or not StageSnap.snaps(spec["type"]):
			out.append(spec)
			continue
		var params := ParamDef.sanitize(t.params, spec.get("params", {}), doc["free_mode"])
		var item := {"type": spec["type"], "params": params}
		var r := StageSnap.click(doc, item, float(p["x"]), float(p["z"]), float(p["rot_y"])) if by_click \
			else StageSnap.snap(doc, item, float(p["x"]), float(p["z"]), float(p["rot_y"]))
		var own: Dictionary = spec.duplicate(true)
		own["placement"] = KitDoc.floor_placement(r["x"], r["z"], r["rot_y"])
		var given: Dictionary = own.get("params", {})
		for k in r["params"]:
			if r["params"][k] != params[k]:
				given[k] = r["params"][k]
		own["params"] = given
		out.append(own)
	return out


static func _nothing(error: String) -> Dictionary:
	return {"error": error, "specs": [], "updates": {}, "work": {}, "ids": PackedStringArray(), "reason": "", "target": ""}


## PlanAdd asks for a selection; a drag asks for a spot to drop on.
static func _drop_error(type_id: String, target_id: String, error: String) -> String:
	var t := PartRegistry.get_type(type_id)
	if t != null and target_id == "" and error == "Select a stand or mount for the %s first." % t.name.to_lower():
		return "Drop the %s onto a stand or mount." % t.name.to_lower()
	return error
