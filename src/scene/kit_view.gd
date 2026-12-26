class_name KitView
extends Node3D
## The kit in 3D: one node per item, built from its part type. An item's
## meshes are rebuilt only when its type or params change; every change
## re-places all items from KitWorld. Each item node carries a StaticBody3D
## (collision layer 2) for picking, shaped like the Normal model at either
## detail level: a detail switch keeps the bodies, and in High detail an
## edited piece gets its shapes a moment later (PICK_DELAY) or at the next
## flush_picks(), so dragging a slider stays smooth.
## Stage pieces (Setting.is_stage_type) are drawn merged into one mesh per
## material at either detail level (MeshMerge), so a phone draws a deck in
## a few surfaces, not one per board, leg and brace. A stage is mostly
## pieces alike (decks of one or two sizes at one height), so each one's
## model and pick body is made once for its type and settings and copied
## for every piece like it, sharing its meshes and shapes: a stage slider
## that changes every deck (the height) builds each kind of deck once.

const PICK_LAYER := 2
## Seconds after the last edit before a High piece's picking shapes are built.
const PICK_DELAY := 0.15
const KINDS := ["selected", "warning", "hover", "tip"]

var rebuild_count := 0
var _store: KitStore
var _nodes := {}  # id -> Node3D
var _built_from := {}  # id -> [detail level, type, a copy of the params] its node was built from
var _world := {"xforms": {}, "orphans": PackedStringArray()}
var _highlight := {"selected": PackedStringArray(), "warning": PackedStringArray(), "hover": PackedStringArray(), "tip": PackedStringArray()}
var _overlay_cache := {}
var _pick_keys := {}  # id -> the type and params its pick shapes were made from (_model_key)
var _pick_pending := {}  # id -> true: High pieces whose pick body has no shapes yet
var _pick_timer: Timer
## Room surfaces faded out of the camera's way ({surface: true}, RoomView):
## the panels on them are hidden and can't be picked.
var _faded := {}
## The stage pieces' shared models at this detail level and pick bodies
## (out of the tree, copied for each piece), by _model_key; at most
## SHARED_MAX of each are kept beyond those in use.
var _shared_models := {}
var _shared_picks := {}
const SHARED_MAX := 64


func bind(store: KitStore) -> void:
	if _store != null and _store.changed.is_connected(_on_changed):
		_store.changed.disconnect(_on_changed)
	_store = store
	_store.changed.connect(_on_changed)
	sync()


func node_for(id: String) -> Node3D:
	return _nodes.get(id, null)


func latest_world() -> Dictionary:
	return _world


func item_id_from(collider: Object) -> String:
	if collider == null or not is_instance_valid(collider) or not collider.has_meta("item_id"):
		return ""
	return str(collider.get_meta("item_id"))


## Replaces the set of items shown with `kind` ("selected", "warning", "hover",
## "tip").
## An empty kind clears every highlight.
func set_highlight(ids: PackedStringArray, kind: String) -> void:
	if kind == "":
		for k in KINDS:
			_highlight[k] = PackedStringArray()
	elif _highlight.has(kind):
		_highlight[kind] = ids
	for id in _nodes:
		_apply_overlay(id)


## The ids shown with a highlight kind.
func highlighted(kind: String) -> PackedStringArray:
	return _highlight.get(kind, PackedStringArray())


func _on_changed(_reason: String) -> void:
	sync()


var _cables: Node3D
var _mic_runs := {}  # MicCables run key -> the run drawn for it
var _mic_nodes := {}  # run key -> that run's cable
var _mic_level := ""  # the detail level the mic cables were built at
var drummer: DrummerView


## Bounds of the kit's pieces (not the drummer figure, nor the setting's
## pieces: the room's panels and traps, the stage's decks and what is on
## them), in this node's space.
func items_box() -> AABB:
	var room := Setting.setting_pieces(_store.doc)
	var box := AABB()
	var has := false
	for id in _nodes:
		var n: Node3D = _nodes[id]
		if not n.visible or room.has(id):
			continue
		var b := MeshKit.aabb_of_node(n)
		if b.size == Vector3.ZERO:
			continue
		box = box.merge(b) if has else b
		has = true
	return box


func sync() -> void:
	var doc := _store.doc
	_world = _store.world()
	var xforms: Dictionary = _world["xforms"]
	var seen := {}
	for it in doc["items"]:
		var id: String = it["id"]
		seen[id] = true
		var was: Array = _built_from.get(id, [])
		if not _nodes.has(id) or was.is_empty() or was[0] != Detail.level or was[1] != it["type"] or was[2] != it["params"]:
			_rebuild(id, it)
			_built_from[id] = [Detail.level, it["type"], (it["params"] as Dictionary).duplicate(true)]
		var n: Node3D = _nodes[id]
		# Only those that moved: a piece's every shape follows its node.
		if xforms.has(id) and n.transform != xforms[id]:
			n.transform = xforms[id]
		_show(it)
	for id in _nodes.keys():
		if not seen.has(id):
			_dispose(_nodes[id])
			_nodes.erase(id)
			_built_from.erase(id)
			_pick_keys.erase(id)
			_pick_pending.erase(id)
	_prune_shared()
	_sync_cables(doc)
	if drummer == null:
		drummer = DrummerView.new()
		add_child(drummer)
	drummer.update_from(doc, _world)


## Hides the panels on `surfaces` ({surface: true}), and the traps in a
## corner whose two walls both are: their walls or ceiling have faded out of
## the camera's way, so they go with them, and a click there reaches what is
## behind them. The others show again.
func set_faded_surfaces(surfaces: Dictionary) -> void:
	if surfaces == _faded:
		return
	_faded = surfaces.duplicate()
	for it in _store.doc["items"]:
		if RoomPieces.is_room_piece(it) and _nodes.has(it["id"]):
			_show(it)


## Shows a placed item unless it is a room piece gone with its faded walls
## (_gone); a hidden piece leaves the physics world, so rays miss it.
func _show(it: Dictionary) -> void:
	var n: Node3D = _nodes[it["id"]]
	var faded := _gone(it["placement"])
	n.visible = _world["xforms"].has(it["id"]) and not faded
	var mode := Node.PROCESS_MODE_DISABLED if faded else Node.PROCESS_MODE_INHERIT
	if n.process_mode != mode:
		n.process_mode = mode


## Whether a piece placed at `p` goes with the faded surfaces: a panel on
## one, or a trap in a corner whose two walls are both faded.
func _gone(p: Dictionary) -> bool:
	match p["kind"]:
		"surface":
			return _faded.has(p["surface"])
		"corner":
			return Array(RoomGeometry.corner_walls(p["corner"])).all(func(w: String) -> bool: return _faded.has(w))
	return false


## Rebuilds every piece and cable (after the detail level changes).
func rebuild_all() -> void:
	_built_from.clear()
	_drop_shared(_shared_models)
	_mic_runs.clear()
	_drop_mic_cables()
	sync()


## Number of cables drawn.
func cable_count() -> int:
	return _cables.get_child_count() if _cables != null else 0


## One sagging cable per `ref` parameter that names an existing piece, between
## the two pieces' cable anchors. Its length is a `cable_length` parameter on
## either piece, or what the run needs. Then the mic cables and snakes, which
## follow their stands and the floor (MicCables). Those are worked out and
## built again only where what they depend on changed (their run keys): a drag
## redraws the cables of what moved and keeps the rest.
func _sync_cables(doc: Dictionary) -> void:
	if _cables == null:
		_cables = Node3D.new()
		_cables.name = "Cables"
		add_child(_cables)
	for c in _cables.get_children():
		if not c.has_meta("mic_cable"):
			_cables.remove_child(c)
			c.free()
	for link in Cables.links(doc, _world["xforms"]):
		var a: Vector3 = link["a"]
		var b: Vector3 = link["b"]
		var low := a if a.y < b.y else b
		var floor_y := KitWorld.surface_height(doc["environment"], low.x, low.z) + 0.01
		_cables.add_child(Cables.build(Cables.curve(a, b, link["length"], floor_y)))
	if _mic_level != Detail.level:
		_drop_mic_cables()
		_mic_level = Detail.level
	var runs := {}
	var nodes := {}
	var moved: Array[Dictionary] = []
	for run in MicCables.runs(doc, _world, _mic_runs):
		var key: Array = run["key"]
		runs[key] = run
		if _mic_nodes.has(key):
			nodes[key] = _mic_nodes[key]
			_mic_nodes.erase(key)
		else:
			moved.append(run)
	# A run that runs another way now: its cable laid along the new way
	# (MicCables.restretch), else one built for it. A run's key starts with
	# its kind and ends.
	var spare := {}
	for key: Array in _mic_nodes:
		spare[key.slice(0, 3)] = key
	for run in moved:
		var key: Array = run["key"]
		var was: Variant = spare.get([run["kind"], run["from"], run["to"]])
		if was != null and MicCables.restretch(_mic_nodes[was], run):
			nodes[key] = _mic_nodes[was]
			_mic_nodes.erase(was)
			spare.erase([run["kind"], run["from"], run["to"]])
		else:
			nodes[key] = MicCables.build(run)
			_cables.add_child(nodes[key])
	_drop_mic_cables()  # those whose runs went
	_mic_runs = runs
	_mic_nodes = nodes


func _drop_mic_cables() -> void:
	for n: Node in _mic_nodes.values():
		_cables.remove_child(n)
		n.free()
	_mic_nodes.clear()


func _rebuild(id: String, it: Dictionary) -> void:
	var key := _model_key(it)
	var pick: StaticBody3D = null
	if _nodes.has(id):
		if _pick_keys.get(id) == key and not _pick_pending.has(id):
			pick = (_nodes[id] as Node).get_node_or_null("Pick")
			if pick != null:
				pick.get_parent().remove_child(pick)
		_dispose(_nodes[id])
	_pick_keys.erase(id)
	_pick_pending.erase(id)
	var holder := Node3D.new()
	holder.name = "Item_" + id
	var t := PartRegistry.get_type(it["type"])
	if t != null:
		var mesh_root: Node3D
		if Setting.is_stage_type(t.id):
			mesh_root = _shared_model(t, it["params"], key)
			if pick == null:
				pick = _shared_pick(id, key)
		else:
			mesh_root = t.build(it["params"])
			if pick == null and not Detail.high():
				pick = _pick_body(id, mesh_root)
			if Detail.high():
				var merged := MeshMerge.merge(mesh_root)
				mesh_root.free()
				mesh_root = merged
		if pick == null:
			# In High detail its shapes come a moment later (flush_picks).
			pick = _pick_body(id, null)
			_pick_pending[id] = true
			_schedule_picks()
		mesh_root.name = "Mesh"
		holder.add_child(mesh_root)
		holder.add_child(pick)
		_pick_keys[id] = key
	elif pick != null:
		pick.free()
	add_child(holder)
	_nodes[id] = holder
	rebuild_count += 1
	_apply_overlay(id)


## What an item's model and pick shapes are made from: its type and params.
static func _model_key(it: Dictionary) -> String:
	return str(it["type"]) + JSON.stringify(it["params"], "", true)


## A copy of the shared model of stage piece type `t` with `params` (key
## `key`) at this detail level: built and merged the first time
## (MeshMerge).
func _shared_model(t: PartType, params: Dictionary, key: String) -> Node3D:
	var at := Detail.level + "|" + key
	var model: Node3D = _shared_models.get(at)
	if model == null:
		var built := t.build(params)
		model = MeshMerge.merge(built)
		built.free()
		_shared_models[at] = model
	return model.duplicate() as Node3D


## A copy of the shared pick body for `key` for piece `id`. In Normal
## detail it is made from the shared model the first time; in High, null
## until flush_picks makes it from the Normal model.
func _shared_pick(id: String, key: String) -> StaticBody3D:
	var body: StaticBody3D = _shared_picks.get(key)
	if body == null and not Detail.high() and _shared_models.has(Detail.level + "|" + key):
		body = _pick_body("", _shared_models[Detail.level + "|" + key])
		_shared_picks[key] = body
	if body == null:
		return null
	var copy := body.duplicate() as StaticBody3D
	copy.set_meta("item_id", id)
	return copy


## The shared pick body for stage piece type `t` with `params` (key
## `key`), made from its Normal model, merged as it is drawn there.
func _make_shared_pick(t: PartType, params: Dictionary, key: String) -> void:
	if _shared_picks.has(key):
		return
	var built := Detail.build_normal(t, params)
	var merged := MeshMerge.merge(built)
	built.free()
	_shared_picks[key] = _pick_body("", merged)
	merged.free()


## Drops the shared models and pick bodies no piece uses once there are
## more than SHARED_MAX of either beyond those in use.
func _prune_shared() -> void:
	if _shared_models.size() <= SHARED_MAX and _shared_picks.size() <= SHARED_MAX:
		return
	var used := {}
	for id in _pick_keys:
		used[_pick_keys[id]] = true
		used[Detail.level + "|" + _pick_keys[id]] = true
	for cache: Dictionary in [_shared_models, _shared_picks]:
		for key: String in cache.keys():
			if not used.has(key):
				(cache[key] as Node).free()
				cache.erase(key)


func _drop_shared(cache: Dictionary) -> void:
	for n: Node in cache.values():
		n.free()
	cache.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_drop_shared(_shared_models)
		_drop_shared(_shared_picks)


## Detach a node now (so lookups never see it) and free it safely.
func _dispose(n: Node) -> void:
	if n.get_parent() == self:
		remove_child(n)
	n.free()


## A pick body for an item, with shapes from `mesh_root` (none when null).
func _pick_body(id: String, mesh_root: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Pick"
	body.collision_layer = 1 << (PICK_LAYER - 1)
	body.collision_mask = 0
	body.set_meta("item_id", id)
	if mesh_root != null:
		_add_shapes(body, mesh_root, mesh_root.transform)
	return body


## Gives every High piece still waiting its picking shapes, made from its
## Normal model. Called before any ray is cast at the kit.
func flush_picks() -> void:
	if _pick_timer != null:
		_pick_timer.stop()
	for id in _pick_pending.keys():
		var holder: Node3D = _nodes.get(id, null)
		var it := KitDoc.find_item(_store.doc, id) if _store != null else {}
		var t := PartRegistry.get_type(it["type"]) if not it.is_empty() else null
		if holder == null or t == null:
			continue
		# A body that enters the world with its shapes is hit by rays at once;
		# shapes added to a body already there only count after a physics step.
		var body: StaticBody3D
		if Setting.is_stage_type(t.id):
			_make_shared_pick(t, it["params"], _model_key(it))
			body = _shared_pick(id, _model_key(it))
		else:
			var root := Detail.build_normal(t, it["params"])
			body = _pick_body(id, root)
			root.free()
		var old := holder.get_node_or_null("Pick")
		if old != null:
			holder.remove_child(old)
			old.free()
		holder.add_child(body)
	_pick_pending.clear()


## Number of pieces whose picking shapes are not built yet.
func picks_pending() -> int:
	return _pick_pending.size()


## Restarts the wait before flush_picks() runs by itself.
func _schedule_picks() -> void:
	if not is_inside_tree():
		return
	if _pick_timer == null:
		_pick_timer = Timer.new()
		_pick_timer.name = "PickTimer"
		_pick_timer.one_shot = true
		_pick_timer.wait_time = PICK_DELAY
		_pick_timer.timeout.connect(flush_picks)
		add_child(_pick_timer)
	_pick_timer.start()


func _add_shapes(body: StaticBody3D, n: Node, xf: Transform3D) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and not n.get_meta("detail_tiny", false):
		var mesh: Mesh = (n as MeshInstance3D).mesh
		var shape := CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		shape.transform = xf
		body.add_child(shape)
	for c in n.get_children():
		if c is Node3D:
			_add_shapes(body, c, xf * (c as Node3D).transform)


func _apply_overlay(id: String) -> void:
	var n: Node3D = _nodes.get(id, null)
	if n == null:
		return
	var key := ""
	for k in KINDS:
		if (_highlight[k] as PackedStringArray).has(id):
			key += k + ";"
	_set_overlay(n, key)


func _set_overlay(n: Node, key: String) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var holed := mi.material_override as ShaderMaterial
		if holed != null and not holed.get_meta("cymbal_holes", false):
			holed = null
		mi.material_overlay = _overlay(key, holed)
	for c in n.get_children():
		_set_overlay(c, key)


## A chained overlay for a combination of highlight kinds, cached by key. On a
## cymbal surface with holes (`holed`), the tints and the outline keep its
## holes see-through.
func _overlay(key: String, holed: ShaderMaterial = null) -> Material:
	if key == "":
		return null
	var cache_key := key if holed == null else "%s|%d" % [key, holed.get_instance_id()]
	if _overlay_cache.has(cache_key):
		return _overlay_cache[cache_key]
	var tint := func(c: Color) -> Material: return Highlights.tint(c) if holed == null else CymbalHoles.tint(c, holed)
	var chain: Array[Material] = []
	if key.contains("warning;"):
		chain.append(tint.call(Color(1.0, 0.12, 0.08, 0.38)))
	if key.contains("tip;"):
		chain.append(tint.call(Color(0.2, 0.85, 0.75, 0.35)))
	if key.contains("hover;"):
		chain.append(tint.call(Color(1.0, 0.85, 0.55, 0.16)))
	if key.contains("selected;"):
		var orange := Color(1.0, 0.62, 0.16)
		chain.append(Highlights.outline(orange, 0.004) if holed == null else CymbalHoles.outline(orange, 0.004, holed))
	for i in range(chain.size() - 1):
		chain[i].next_pass = chain[i + 1]
	_overlay_cache[cache_key] = chain[0]
	return chain[0]
