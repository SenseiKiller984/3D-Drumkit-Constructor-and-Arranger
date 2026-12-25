class_name RotateRing
extends Node3D
## A ring on the floor around the selected floor pieces. Dragging it turns
## them around `centre` (picked on collision layer 4).

const LAYER := 4
const TUBE := 0.012
const PICK_TUBE := 0.05
const MARGIN := 0.08
## Metres the ring lies above what it lies on.
const LIFT := 0.01

## Floor point (x, z) the selection turns around.
var centre := Vector2.ZERO
var radius := 0.0
var _mesh: MeshInstance3D
var _body: StaticBody3D
var _shape: CollisionShape3D
var _material: StandardMaterial3D


func _ready() -> void:
	name = "RotateRing"
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.no_depth_test = true
	_material.render_priority = 10
	_material.albedo_color = Color(UiTheme.ACCENT, 0.85)
	_mesh = MeshInstance3D.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_body = StaticBody3D.new()
	_body.collision_layer = 1 << (LAYER - 1)
	_body.collision_mask = 0
	_shape = CollisionShape3D.new()
	_body.add_child(_shape)
	add_child(_body)
	visible = false
	_body.process_mode = Node.PROCESS_MODE_DISABLED


## Shows the ring around the unlocked floor pieces among `ids`, or hides it.
func show_for(doc: Dictionary, view: KitView, ids: PackedStringArray) -> void:
	var floor_ids := Interaction.floor_ids(doc, ids, true)
	if floor_ids.is_empty() or view == null:
		_set_shown(false)
		return
	var c: Variant = Interaction.selection_centre(doc, floor_ids)
	centre = c
	var r := 0.3
	for id in floor_ids:
		var group := PackedStringArray([id])
		group.append_array(KitDoc.descendants_of(doc, id))
		for gid in group:
			var n := view.node_for(gid)
			if n == null:
				continue
			var box := MeshKit.aabb_of_node(n)
			for corner in [box.position, box.end, Vector3(box.position.x, 0, box.end.z), Vector3(box.end.x, 0, box.position.z)]:
				r = maxf(r, Vector2(corner.x, corner.z).distance_to(centre))
	r += MARGIN
	position = Vector3(centre.x, height_for(doc, floor_ids, centre), centre.y)
	if not is_equal_approx(r, radius):
		radius = r
		var torus := TorusMesh.new()
		torus.inner_radius = r - TUBE
		torus.outer_radius = r + TUBE
		torus.rings = 96
		torus.ring_segments = 8
		torus.material = _material
		_mesh.mesh = torus
		var pick := TorusMesh.new()
		pick.inner_radius = r - PICK_TUBE
		pick.outer_radius = r + PICK_TUBE
		pick.rings = 48
		pick.ring_segments = 6
		_shape.shape = pick.create_trimesh_shape()
	_set_shown(true)


## The height of the ring round the floor pieces `ids` turning about
## `centre`: just over what stands under the centre; or, when each of them
## has a top to stand on at its own height (StageRules.STANDING: a deck, a
## PA wing, the dock), just over the highest of their tops, so a deck's ring
## is on the deck even under the riser. A truss tower's height is no top:
## its ring stays down by its base.
static func height_for(doc: Dictionary, ids: PackedStringArray, centre: Vector2) -> float:
	var top := -INF
	for id in ids:
		var it := KitDoc.find_item(doc, id)
		if it.is_empty() or not StageRules.STANDING.has(it["type"]) or not it["params"].has("height"):
			top = -INF
			break
		top = maxf(top, float(it["params"]["height"]))
	if top == -INF:
		top = KitWorld.surface_height(doc["environment"], centre.x, centre.y)
	return top + LIFT


func set_active(on: bool) -> void:
	if _material != null:
		_material.albedo_color = Color(UiTheme.ACCENT.lightened(0.25), 1.0) if on else Color(UiTheme.ACCENT, 0.85)


func _set_shown(on: bool) -> void:
	visible = on
	if _body != null:
		_body.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		_shape.disabled = not on
