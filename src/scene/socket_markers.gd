class_name SocketMarkers
extends Node3D
## While a mounted piece is dragged: a marker on every free socket it could go
## on (spheres for points, translucent tubes for tubes), pickable on
## collision layer 3. Each marker body carries meta "parent", "socket" and,
## for tubes, "points" (world polyline).

const LAYER := 3
const POINT_RADIUS := 0.035
const PICK_RADIUS := 0.07
const TUBE_RADIUS := 0.022
const TUBE_PICK := 0.05

var _material: StandardMaterial3D
var _hot: StandardMaterial3D
var _hover: StaticBody3D


func _ready() -> void:
	name = "SocketMarkers"
	_material = _mat(Color(0.35, 0.85, 1.0, 0.55))
	_hot = _mat(Color(UiTheme.ACCENT, 0.95))


func count() -> int:
	return get_child_count()


## Shows markers for the free, compatible sockets `item_id` could move to.
func show_for(doc: Dictionary, world: Dictionary, item_id: String) -> void:
	clear()
	var it := KitDoc.find_item(doc, item_id)
	var t := PartRegistry.get_type(it.get("type", ""))
	if t == null:
		return
	var skip := {item_id: true}
	for d in KitDoc.descendants_of(doc, item_id):
		skip[d] = true
	var p: Dictionary = it["placement"]
	for other in doc["items"]:
		if skip.has(other["id"]):
			continue
		var ot := PartRegistry.get_type(other["type"])
		if ot == null or not world["xforms"].has(other["id"]):
			continue
		var base: Transform3D = world["xforms"][other["id"]]
		for s in ot.sockets(other["params"]):
			if not t.mounts_on.has(s.kind):
				continue
			if p["kind"] == "mount" and p["parent"] == other["id"] and p["socket"] == s.id:
				continue
			if MountRules.can_mount(doc, it["type"], item_id, other["id"], s.id) != "":
				continue
			_add(other["id"], s, base)


func clear() -> void:
	_hover = null
	for c in get_children():
		remove_child(c)
		c.queue_free()


## Lights up the marker under the cursor (or none).
func set_hover(body: Object) -> void:
	if body == _hover:
		return
	if _hover != null and is_instance_valid(_hover):
		_paint(_hover, _material)
	_hover = body as StaticBody3D if body != null and body is StaticBody3D and (body as Node).get_parent() == self else null
	if _hover != null:
		_paint(_hover, _hot)


func _add(parent_id: String, s: Socket, base: Transform3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1 << (LAYER - 1)
	body.collision_mask = 0
	body.set_meta("parent", parent_id)
	body.set_meta("socket", s.id)
	add_child(body)
	if s.is_tube():
		var pts := PackedVector3Array()
		for q in s.points():
			pts.append(base * q)
		body.set_meta("points", pts)
		for i in range(1, pts.size()):
			_segment(body, pts[i - 1], pts[i])
	else:
		var at := (base * s.pose(0.0)).origin
		var mi := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = POINT_RADIUS
		sphere.height = POINT_RADIUS * 2.0
		mi.mesh = sphere
		mi.material_override = _material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = at
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = PICK_RADIUS
		cs.shape = shape
		cs.position = at
		body.add_child(cs)


func _segment(body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var seg_len := a.distance_to(b)
	if seg_len < 1e-4:
		return
	var xf := Transform3D(Socket.frame((a + b) / 2.0, b - a).basis, (a + b) / 2.0)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = TUBE_RADIUS
	cyl.bottom_radius = TUBE_RADIUS
	cyl.height = seg_len
	cyl.radial_segments = 12
	mi.mesh = cyl
	mi.material_override = _material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = xf
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = TUBE_PICK
	cap.height = seg_len + TUBE_PICK * 2.0
	cs.shape = cap
	cs.transform = xf
	body.add_child(cs)


func _paint(body: StaticBody3D, m: Material) -> void:
	for c in body.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = m


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = 9
	m.albedo_color = c
	return m
