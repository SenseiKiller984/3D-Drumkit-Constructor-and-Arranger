class_name MicAim
## Solves a mic stand or a rim clip so that a mic's front sits where it is
## wanted and points the way it should. The answers are placements and the
## settings that differ from the types' defaults, ready for try_add specs.

## Boom angles tried, level first.
const BOOM_ANGLES: Array[float] = [90.0, 75.0, 105.0, 60.0, 120.0, 45.0, 135.0]
const _EPS := 1e-4  # rounding let past a range's end
const _SIDEWAYS := 0.005  # how far off a rim clip's plane its point may be


## Vector2(spin°, tilt°) that turns a clip socket's mic along `dir`:
## socket_basis * Basis(UP, spin) * Basis(RIGHT, tilt) * UP == dir.
## Vector2(NAN, NAN) when that takes a tilt past 90°.
static func spin_tilt(socket_basis: Basis, dir: Vector3) -> Vector2:
	var d := socket_basis.transposed() * dir.normalized()
	var tilt := rad_to_deg(acos(clampf(d.y, -1.0, 1.0)))
	if tilt > 90.0 + _EPS:
		return Vector2(NAN, NAN)
	return Vector2(rad_to_deg(atan2(d.x, d.z)), minf(tilt, 90.0))


## {"stand": {"placement", "params"}, "mic": {"params", "spin"}} for a boom
## stand at `foot` (x, z) holding an end-address mic with its front at `target`
## aiming along `dir`, or {} when no setting in range does it.
static func on_boom(stand_type: String, foot: Vector2, mic_type: String, target: Vector3, dir: Vector3, env: Dictionary) -> Dictionary:
	var stand := PartRegistry.get_type(stand_type)
	var reach := stand.param("boom_length")
	if reach == null:
		return {}
	var aim := dir.normalized()
	var clip := target - aim * _front_distance(mic_type)
	var across := Vector2(clip.x, clip.z) - foot
	var direction := rad_to_deg(atan2(-across.x, -across.y))
	var floor_y := KitWorld.surface_height(env, foot.x, foot.y)
	for angle in BOOM_ANGLES:
		var length := across.length() / sin(deg_to_rad(angle))
		var height := clip.y - length * cos(deg_to_rad(angle)) - floor_y
		var cm := Vector2(Units.from_m(length, "cm"), Units.from_m(height, "cm"))
		if not _in_range(reach, cm.x) or not _in_range(stand.param("height"), cm.y):
			continue
		var socket_basis := Socket.frame(Vector3.ZERO, HardwareCommon.arm_dir(angle, direction)).basis
		var st := spin_tilt(socket_basis, aim)
		if is_nan(st.x):
			continue
		return {
			"stand": {"placement": KitDoc.floor_placement(foot.x, foot.y), "params": {
				"height": cm.y, "boom_length": cm.x, "boom_angle": angle, "boom_direction": direction}},
			"mic": {"params": {"tilt": st.y}, "spin": st.x},
		}
	return {}


## A mic on drum `drum_id`'s hoop at `along`, aimed at `aim_at`. The clip-on
## goes straight on the hoop: {"mic": {"placement", "params"}}, its Tilt as
## near to aiming there as it goes. Any other mic gets a rim clip that puts its
## front at `front_at`: {"clip": {"placement", "params"}, "mic": {"params",
## "spin"}}, or {} when no setting in range does it.
static func on_rim(doc: Dictionary, world: Dictionary, drum_id: String, socket_id: String, along: float, mic_type: String, aim_at: Vector3, front_at := Vector3.INF) -> Dictionary:
	var hoop := KitWorld.socket_world(doc, world, drum_id, socket_id, along)
	var placement := KitDoc.mount_placement(drum_id, socket_id, along)
	if mic_type == "clip_on_drum_mic":
		# Its front turns about the head's centre, out in front of the hoop (-Z).
		var to := hoop.affine_inverse() * aim_at - Microphone.CLIP_ON_HEAD
		var def := PartRegistry.get_type(mic_type).param("tilt")
		var tilt := clampf(rad_to_deg(atan2(-to.y, -to.z)), def.min_value, def.max_value)
		return {"mic": {"placement": placement, "params": {"tilt": tilt}}}
	if not front_at.is_finite():
		return {}
	var aim := (aim_at - front_at).normalized()
	var at := hoop.affine_inverse() * (front_at - aim * _front_distance(mic_type)) - RimClip.ARM_FOOT
	if absf(at.x) > _SIDEWAYS:
		return {}
	var clip := PartRegistry.get_type("drum_rim_clip")
	var length := Units.from_m(Vector2(at.z, at.y).length(), "cm")
	var lean := rad_to_deg(atan2(at.z, at.y))
	if not _in_range(clip.param("arm_length"), length) or not _in_range(clip.param("arm_lean"), lean):
		return {}
	var params := {"arm_length": length, "arm_lean": lean}
	var st := spin_tilt(hoop.basis * clip.sockets(params)[0].pose(0.5).basis, aim)
	if is_nan(st.x):
		return {}
	return {"clip": {"placement": placement, "params": params}, "mic": {"params": {"tilt": st.y}, "spin": st.x}}


## A mic's front's distance from its clip point, at its default settings.
static func _front_distance(mic_type: String) -> float:
	var mic := PartRegistry.get_type(mic_type)
	return (mic.front(mic.defaults())["pos"] as Vector3).length()


static func _in_range(def: ParamDef, v: float) -> bool:
	return v >= def.min_value - _EPS and v <= def.max_value + _EPS
