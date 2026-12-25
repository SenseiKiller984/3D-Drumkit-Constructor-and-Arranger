class_name ReflectionRig
extends Node3D
## High detail reflections. A reflection probe around the kit lets chrome and
## bronze show the drums and floor beside them; it re-renders REFRESH_DELAY
## after the kit stops changing (every frame with Live reflections on).
## Surroundings that only the probe sees give metal something to reflect:
## studio light panels on the floor, a glare disc at each stage spot, indoors
## and out (outdoors metal reflects the sky, as on the floor). With the
## room's walls on, the probe sees the whole room, faded or not, and a glare
## disc at each of a practice room's ceiling lights.

const PROBE_LAYER := 20
const REFRESH_DELAY := 0.3
const MARGIN := 1.0
const MIN_SIZE := Vector3(4, 2.5, 4)
const PANEL_ENERGY := 3.0
const SPOT_ENERGY := 12.0
const LAMP_ENERGY := 8.0
const LAMP_GLARE_RADIUS := 0.2

var probe: ReflectionProbe
var _surround: Node3D
var _live := false
var _pending := false
var _wait := 0.0
var _pulse := false


func _init() -> void:
	name = "ReflectionRig"
	probe = ReflectionProbe.new()
	probe.name = "Probe"
	probe.box_projection = true
	probe.max_distance = 30.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
	_surround = Node3D.new()
	_surround.name = "Surroundings"
	add_child(_surround)
	fit(AABB())
	set_enabled(false)


## On only in High detail.
func set_enabled(on: bool) -> void:
	probe.visible = on
	_surround.visible = on


## Live reflections: re-render every frame.
func set_live(on: bool) -> void:
	_live = on
	probe.update_mode = ReflectionProbe.UPDATE_ALWAYS if on else ReflectionProbe.UPDATE_ONCE


## Centres the probe on the kit's box, MARGIN bigger on every side, at least MIN_SIZE.
func fit(box: AABB) -> void:
	probe.position = box.get_center()
	probe.size = (box.size + Vector3.ONE * 2.0 * MARGIN).max(MIN_SIZE)


## Replaces the surroundings for "floor" (four light panels), or "stage" and
## "outdoor" (a glare disc at each spot, facing the kit). `room` is the kit's
## environment: with its walls on, opaque copies of the room's six surfaces
## are added, and a practice room has a glare disc at each ceiling light
## instead of panels.
func set_surroundings(mode: String, spots: Array[Vector3], room: Dictionary = {}) -> void:
	for c in _surround.get_children():
		_surround.remove_child(c)
		c.free()
	var walls := not room.is_empty() and RoomGeometry.enabled(room)
	if walls:
		for surface in RoomGeometry.SURFACES:
			var mi := RoomView.build_surface(room, surface)
			# Glass too: the probe sees each surface whole.
			var m := mi.material_override as BaseMaterial3D
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			m.albedo_color.a = 1.0
			_surround.add_child(_probe_only(mi))
	if mode == "stage" or mode == "outdoor":
		var disc := CylinderMesh.new()
		disc.top_radius = 0.3
		disc.bottom_radius = 0.3
		disc.height = 0.02
		for p in spots:
			var mi := _glow(disc, Color(1.0, 0.95, 0.88), SPOT_ENERGY)
			# The disc's axis (its local Y) points down at the stage centre.
			var to := (Vector3(0, 0.6, 0) - p).normalized()
			var side := to.cross(Vector3.FORWARD) if absf(to.dot(Vector3.FORWARD)) < 0.99 else to.cross(Vector3.RIGHT)
			mi.transform = Transform3D(Basis(side.normalized(), to, side.normalized().cross(to)).orthonormalized(), p)
			_surround.add_child(mi)
		return
	if walls:
		var lamp := CylinderMesh.new()
		lamp.top_radius = LAMP_GLARE_RADIUS
		lamp.bottom_radius = LAMP_GLARE_RADIUS
		lamp.height = 0.02
		for p in RoomView.light_positions(room):
			# Flat, facing down at the kit.
			var mi := _glow(lamp, Color(1.0, 0.95, 0.88), LAMP_ENERGY)
			mi.position = p
			_surround.add_child(mi)
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 0.8)
	var panels := [
		# Two overhead, facing down.
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.9, 3.2, 0.4)),
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.9, 3.2, 0.4)),
		# One each side, facing the kit.
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-3.0, 1.6, 0.0)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(3.0, 1.6, 0.0)),
	]
	for xf in panels:
		var mi := _glow(quad, Color(1, 1, 1), PANEL_ENERGY)
		mi.transform = xf
		_surround.add_child(mi)


func panel_count() -> int:
	return _surround.get_child_count()


## Re-renders the reflections REFRESH_DELAY after the last call.
func request_refresh() -> void:
	_pending = true
	_wait = REFRESH_DELAY


func is_refresh_pending() -> bool:
	return _pending


func _process(delta: float) -> void:
	if _pulse:
		_pulse = false
		if not _live:
			probe.update_mode = ReflectionProbe.UPDATE_ONCE
	if not _pending:
		return
	_wait -= delta
	if _wait <= 0.0:
		_pending = false
		if not _live:
			# One frame of UPDATE_ALWAYS renders the probe again.
			probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
			_pulse = true


## A light source only the probe sees: glowing, shadowless, both sides lit.
func _glow(mesh: Mesh, color: Color, energy: float) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	return _probe_only(mi)


## `mi` on the probe's layer only, shadowless.
func _probe_only(mi: MeshInstance3D) -> MeshInstance3D:
	mi.layers = 1 << (PROBE_LAYER - 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Seen in reflections only: no bounced light into the room from them.
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi
