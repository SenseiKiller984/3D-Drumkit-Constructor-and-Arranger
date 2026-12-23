class_name CameraRig
extends Node3D
## Orbit camera around a target. Presets: "drummer" (from the throne, looking
## -Z), "front" (audience), "side" (from the drummer's right) and "top"
## (orthographic floor plan). Presets tween over 0.35 s.

const TWEEN_TIME := 0.35
const PRESETS := ["drummer", "front", "side", "top"]
## How far up orbiting can tilt the view (degrees; it always looks down a
## little).
const MAX_PITCH := -2.0

var target := Vector3(0, 0.7, -0.3)
var yaw := 200.0  # degrees about +Y; 0 = camera behind the target on +Z, looking -Z
var pitch := -20.0  # degrees; negative looks down
var distance := 3.2
var ortho := false
var ortho_size := 3.0
var fov := 40.0
## The last preset applied ("" before the first).
var preset := ""
## Pixels of the view covered by a panel: x from the right edge, y from the
## bottom. The target shows in the middle of the rest, and presets fit there.
var inset := Vector2.ZERO
## Where inset is heading (it slides there).
var inset_goal := Vector2.ZERO
var _cam: Camera3D
var _tween: Tween
var _inset_tween: Tween


func _init() -> void:
	name = "CameraRig"
	_cam = Camera3D.new()
	_cam.name = "Camera"
	_cam.near = 0.02
	_cam.far = 200.0
	# Surroundings only reflections see.
	_cam.set_cull_mask_value(ReflectionRig.PROBE_LAYER, false)
	add_child(_cam)
	_apply()


func camera() -> Camera3D:
	return _cam


func _basis() -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))


func _apply() -> void:
	var b := _basis()
	_cam.transform = Transform3D(b, target + b * Vector3(0, 0, distance))
	if ortho:
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = ortho_size
	else:
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.fov = fov
	# Slide the image (not the view direction) so the target sits in the
	# middle of the uncovered part.
	var per := _world_per_px()
	_cam.h_offset = inset.x * 0.5 * per
	_cam.v_offset = -inset.y * 0.5 * per


## World units per view pixel at the target.
func _world_per_px() -> float:
	var vh := 720.0
	if _cam.get_viewport() != null:
		vh = maxf(_cam.get_viewport().get_visible_rect().size.y, 1.0)
	return (ortho_size / vh) if ortho else (2.0 * distance * tan(deg_to_rad(fov) * 0.5) / vh)


## Keeps the target clear of a panel covering `px` of the view (see inset).
func set_inset(px: Vector2, instant: bool = false) -> void:
	inset_goal = px
	if _inset_tween != null and _inset_tween.is_valid():
		_inset_tween.kill()
	_inset_tween = null
	if instant or not is_inside_tree() or inset.is_equal_approx(px):
		inset = px
		_apply()
		return
	_inset_tween = create_tween()
	_inset_tween.tween_method(func(v: Vector2) -> void:
		inset = v
		_apply(), inset, px, 0.15)


func _stop_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func orbit(delta: Vector2) -> void:
	_stop_tween()
	if ortho:
		ortho = false
		distance = maxf(ortho_size * 1.4, 1.0)
	yaw = fposmod(yaw - delta.x * 0.3, 360.0)
	# Looking up or level (after look_at_spot), it carries on from there
	# rather than snapping down into the range, and never goes further up.
	pitch = clampf(pitch - delta.y * 0.3, -89.5, maxf(MAX_PITCH, pitch))
	_apply()


func pan(delta: Vector2) -> void:
	_stop_tween()
	var per_px := _world_per_px()
	var b := _basis()
	target += (-b.x * delta.x + b.y * delta.y) * per_px
	_apply()


func zoom(factor: float) -> void:
	_stop_tween()
	if ortho:
		ortho_size = clampf(ortho_size * factor, 0.3, 40.0)
	else:
		distance = clampf(distance * factor, 0.25, 40.0)
	_apply()


## Moves to a named preset. `kit_box` frames the outside views; `eye` is the
## drummer's eye position for "drummer".
func apply_preset(name_: String, kit_box: AABB, eye: Vector3, instant: bool = false) -> void:
	preset = name_
	var box := kit_box
	if box.size.length() < 0.1:
		box = AABB(Vector3(-1, 0, -1.2), Vector3(2, 1.5, 2))
	var centre := box.get_center()
	var to := {"ortho": false, "fov": 40.0, "ortho_size": ortho_size}
	match preset:
		"drummer":
			to["fov"] = 62.0
			to["yaw"] = 0.0
			to["pitch"] = -24.0
			to["distance"] = 1.2
			to["target"] = eye + Basis.from_euler(Vector3(deg_to_rad(-24.0), 0, 0)) * Vector3(0, 0, -1.2)
		"side":
			to["yaw"] = 90.0
			to["pitch"] = -12.0
			to["target"] = centre
			to["distance"] = _fit_distance(box.size.z, box.size.y, box.size.x)
		"top":
			to["ortho"] = true
			to["yaw"] = 0.0
			to["pitch"] = -89.9
			to["target"] = Vector3(centre.x, 0.0, centre.z)
			to["distance"] = box.size.y + 4.0
			var aspect := 16.0 / 9.0
			if _cam.get_viewport() != null:
				var vs := _cam.get_viewport().get_visible_rect().size
				aspect = vs.x / maxf(vs.y, 1.0)
			to["ortho_size"] = maxf(box.size.z, box.size.x / aspect) * 1.2
		_:
			to["yaw"] = 180.0
			to["pitch"] = -16.0
			to["target"] = centre
			to["distance"] = _fit_distance(box.size.x, box.size.y, box.size.z)
	_move_to(to, instant)


## Turns the camera to a spot: it sits `distance_` along `normal` from
## `point`, looking at it. For a ceiling spot it looks straight up, past
## where orbiting goes; the next orbit carries on from there.
func look_at_spot(point: Vector3, normal: Vector3, distance_: float, instant: bool = false) -> void:
	var n := normal.normalized()
	# The camera sits at target + basis.z × distance (see _apply).
	var to := {"ortho": false, "fov": 40.0, "ortho_size": ortho_size, "target": point, "distance": distance_,
		"pitch": rad_to_deg(-asin(clampf(n.y, -1.0, 1.0))), "yaw": rad_to_deg(atan2(n.x, n.z))}
	_move_to(to, instant)


## Goes to state `to` (target, yaw, pitch, distance, fov, ortho, ortho_size):
## at once, or in a TWEEN_TIME tween the short way round.
func _move_to(to: Dictionary, instant: bool) -> void:
	_stop_tween()
	if instant or not is_inside_tree():
		_set_state(to)
		return
	var from := {"target": target, "yaw": yaw, "pitch": pitch, "distance": distance, "fov": fov, "ortho_size": ortho_size}
	if not to["ortho"]:
		ortho = false
	# Turn the short way round.
	var dy: float = wrapf(float(to["yaw"]) - yaw, -180.0, 180.0)
	to["yaw"] = yaw + dy
	_tween = create_tween()
	_tween.tween_method(func(t: float) -> void:
		var e := ease(t, -2.0)
		target = (from["target"] as Vector3).lerp(to["target"], e)
		yaw = lerpf(from["yaw"], to["yaw"], e)
		pitch = lerpf(from["pitch"], to["pitch"], e)
		distance = lerpf(from["distance"], to["distance"], e)
		fov = lerpf(from["fov"], to["fov"], e)
		ortho_size = lerpf(from["ortho_size"], to["ortho_size"], e)
		_apply(), 0.0, 1.0, TWEEN_TIME)
	_tween.finished.connect(func() -> void: _set_state(to))


## Distance at which a box `width` × `height` (seen face on, `depth` deep) fills
## the view with 20 % to spare, at the default 40° vertical field of view.
func _fit_distance(width: float, height: float, depth: float) -> float:
	var aspect := 16.0 / 9.0
	# The share of the view a panel leaves free, across and down.
	var free_x := 1.0
	var free_y := 1.0
	if _cam.get_viewport() != null:
		var vs := _cam.get_viewport().get_visible_rect().size
		aspect = vs.x / maxf(vs.y, 1.0)
		free_x = clampf(1.0 - inset.x / maxf(vs.x, 1.0), 0.2, 1.0)
		free_y = clampf(1.0 - inset.y / maxf(vs.y, 1.0), 0.2, 1.0)
	var half_v := tan(deg_to_rad(40.0) * 0.5)
	var dv := height * 0.6 / (half_v * free_y)
	var dh := width * 0.6 / (half_v * aspect * free_x)
	return maxf(dv, dh) + depth * 0.5


func _set_state(s: Dictionary) -> void:
	target = s["target"]
	yaw = fposmod(float(s["yaw"]), 360.0)
	pitch = s["pitch"]
	distance = s["distance"]
	fov = s["fov"]
	ortho = s["ortho"]
	ortho_size = s["ortho_size"]
	_apply()
