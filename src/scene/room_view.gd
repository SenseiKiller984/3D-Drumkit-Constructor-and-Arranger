class_name RoomView
extends Node3D
## The room round the kit while its walls are on: the floor, the ceiling and
## the four walls, each a quad in its material's look (RoomLooks), with a
## faint 10 cm grid on the floor. A wall fades as the camera comes within
## FADE of it and is gone once the camera is on or past it, so no wall ever
## stands between the camera and the kit. The ceiling fades the same way; the
## floor never does. A practice room hangs two ceiling lights (a stage keeps
## StageView's spotlights). Suggested spots can be outlined on their surfaces,
## one of them in the accent colour. Nothing here casts a shadow or can be
## picked. With the walls off nothing is drawn.

## Metres inside a surface at which it starts to fade.
const FADE := 0.5
## Metres the ceiling lights hang under the ceiling.
const LIGHT_DROP := 0.3
const LIGHT_ENERGY := 2.2
const LIGHT_COLOUR := Color(1.0, 0.95, 0.88)
## The lamp at each ceiling light: its radius and its cord's, metres.
const LAMP_RADIUS := 0.15
const CORD_RADIUS := 0.004
## Metres an outline stands off its surface, and how wide its line is.
const OUTLINE_LIFT := 0.005
const OUTLINE_WIDTH := 0.015
const SPOT_COLOUR := Color(0.3, 0.72, 1.0)
const GRID_SPACING := 0.1
const GRID_ALPHA := 0.15

## Drawn over the floor's own look (its material's next_pass): thin lines
## every `spacing` in world space, fading where they get too fine to draw.
const GRID_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec3 line_color : source_color = vec3(0.0);
uniform float line_alpha = 0.15;
uniform float spacing = 0.1;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 q = world_pos.xz / spacing;
	vec2 w = fwidth(q);
	vec2 g = abs(fract(q - 0.5) - 0.5) / max(w, vec2(1e-5));
	float fine = clamp(1.0 - max(w.x, w.y) / 0.5, 0.0, 1.0);
	ALBEDO = line_color;
	ALPHA = (1.0 - clamp(min(g.x, g.y), 0.0, 1.0)) * line_alpha * fine;
}
"""

static var _grid_shader: Shader

var _env := {}
## What the room was last drawn from (_drawn_key).
var _drawn := []
## Surface name → its MeshInstance3D, while the walls are on.
var _surfaces := {}
var _opacity := {}
## Surface name → [transparency mode, alpha] of its material unfaded.
var _unfaded := {}
var _lights: Array[Light3D] = []
var _lamps: Array[Node3D] = []
var _spots_root: Node3D
## The spots last shown, as given.
var _spots: Array = []
var _highlight := -1
var _spot_mat: StandardMaterial3D
var _hot_mat: StandardMaterial3D


func _init() -> void:
	name = "RoomView"
	_spots_root = Node3D.new()
	_spots_root.name = "Spots"
	add_child(_spots_root)
	_spot_mat = _outline_material(SPOT_COLOUR)
	_hot_mat = _outline_material(UiTheme.ACCENT)
	visible = false


## Draws the room `env` describes: its six surfaces, and in a practice room
## its ceiling lights. With the walls off nothing is drawn, and the spots go.
func apply(env: Dictionary) -> void:
	_clear()
	_drawn = _drawn_key(env)
	if not RoomGeometry.enabled(env):
		_env = {}
		_spots = []
		_highlight = -1
		visible = false
		return
	_env = env.duplicate(true)
	visible = true
	for s in RoomGeometry.SURFACES:
		var mi := build_surface(_env, s)
		add_child(mi)
		_surfaces[s] = mi
		_opacity[s] = 1.0
		var m := mi.material_override as BaseMaterial3D
		_unfaded[s] = [m.transparency, m.albedo_color.a]
	var floor_mat := _surfaces["floor"].material_override as BaseMaterial3D
	floor_mat.next_pass = _grid(floor_mat.albedo_color)
	for p in light_positions(_env):
		var l := OmniLight3D.new()
		l.name = "Light%d" % _lights.size()
		l.position = p
		l.light_color = LIGHT_COLOUR
		l.light_energy = LIGHT_ENERGY
		l.omni_range = RoomGeometry.size(_env).length()
		l.shadow_enabled = true
		add_child(l)
		_lights.append(l)
		var lamp := _lamp(LIGHT_DROP)
		lamp.position = p
		add_child(lamp)
		_lamps.append(lamp)
	_draw_spots()


## Draws the room again (apply) when `env`'s walls, setting, room or the
## place of its walls changed since it was drawn: a deck moved past a hall's
## wall widens the hall round it (RoomRules.enforce). Else leaves it be, as a
## drum dragged leaves the hall as it was. True when it drew it again. The
## app calls it after a change to the kit's pieces, and apply after a change
## to the setting.
func follow(env: Dictionary) -> bool:
	if _drawn_key(env) == _drawn:
		return false
	apply(env)
	return true


## What the room is drawn from that a change to the kit's pieces can move:
## [] with the walls off.
static func _drawn_key(env: Dictionary) -> Array:
	if not RoomGeometry.enabled(env):
		return []
	return [env["mode"], (env["room"] as Dictionary).duplicate(true), RoomGeometry.bounds(env)]


## A surface in its material's look: a quad of its size on its frame,
## facing into the room, casting no shadow, with a material of its own.
static func build_surface(env: Dictionary, surface: String) -> MeshInstance3D:
	var size := RoomGeometry.surface_size(env, surface)
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.name = surface.capitalize()
	mi.mesh = quad
	mi.material_override = RoomLooks.material(env["room"]["materials"][surface], Detail.high()).duplicate()
	mi.transform = RoomGeometry.surface_frame(env, surface) * Transform3D(Basis.IDENTITY, Vector3(size.x * 0.5, size.y * 0.5, 0.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Where a practice room's ceiling lights hang: LIGHT_DROP under the
## ceiling, across its middle, a third and two thirds along its length. None
## in a hall or with the walls off.
static func light_positions(env: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not RoomGeometry.enabled(env) or env["mode"] == "stage":
		return out
	var size := RoomGeometry.surface_size(env, "ceiling")
	for k in [1.0, 2.0]:
		out.append(RoomGeometry.surface_point(env, "ceiling", size.x * 0.5, size.y * k / 3.0) + Vector3.DOWN * LIGHT_DROP)
	return out


func surface_node(surface: String) -> MeshInstance3D:
	return _surfaces.get(surface)


## 1 drawn in full, 0 gone (and with the walls off).
func opacity(surface: String) -> float:
	return _opacity.get(surface, 0.0)


func lights() -> Array[Light3D]:
	return _lights


## {surface: true} for each surface faded away: the panels on them go too
## (KitView.set_faded_surfaces).
func faded_surfaces() -> Dictionary:
	var out := {}
	for s in _opacity:
		if _opacity[s] <= 0.0:
			out[s] = true
	return out


## Fades each wall and the ceiling for a camera at `camera_pos`: fully there
## FADE or more inside it, gone on or past its plane.
func update_fade(camera_pos: Vector3) -> void:
	for s in _surfaces:
		if s != "floor":
			_set_opacity(s, 1.0 - smoothstep(-FADE, 0.0, RoomGeometry.outside_distance(_env, s, camera_pos)))


func _set_opacity(surface: String, o: float) -> void:
	if o == _opacity[surface]:
		return
	_opacity[surface] = o
	var mi: MeshInstance3D = _surfaces[surface]
	mi.visible = o > 0.0
	var m := mi.material_override as BaseMaterial3D
	var unfaded: Array = _unfaded[surface]
	m.transparency = unfaded[0] if o >= 1.0 else BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = unfaded[1] * o
	for n in _spots_root.get_children():
		if n.get_meta("surface", "") == surface:
			n.visible = mi.visible
	if surface == "ceiling":
		# Lamps hang over the kit: they go with the ceiling, so the top view is clear.
		for lamp in _lamps:
			lamp.visible = mi.visible


## Outlines `spots` (RoomAnalysis spots and tips' spots): a panel's rectangle
## on its surface, or a trap's footprint on what it stands on in its corner.
## Any highlight goes.
func show_spots(spots: Array) -> void:
	_spots = spots.duplicate(true)
	_highlight = -1
	_draw_spots()


## Draws spot `index` (of those shown) in the accent colour; -1 for none.
func highlight_spot(index: int) -> void:
	_highlight = index
	for n in _spots_root.get_children():
		(n as MeshInstance3D).material_override = _hot_mat if n.get_meta("index", -1) == index else _spot_mat


func spot_count() -> int:
	return _spots_root.get_child_count()


func _draw_spots() -> void:
	for c in _spots_root.get_children():
		_spots_root.remove_child(c)
		c.free()
	if _surfaces.is_empty():
		return
	for i in _spots.size():
		var spot: Dictionary = _spots[i]
		var mi: MeshInstance3D
		if spot.has("corner") and RoomGeometry.CORNERS.has(spot["corner"]):
			mi = _trap_outline(spot["corner"])
		elif spot.has("surface") and _surfaces.has(spot["surface"]):
			mi = _panel_outline(spot)
			mi.set_meta("surface", spot["surface"])
			mi.visible = _surfaces[spot["surface"]].visible
		else:
			continue
		mi.name = "Spot%d" % i
		mi.set_meta("index", i)
		mi.material_override = _hot_mat if i == _highlight else _spot_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spots_root.add_child(mi)


## The rectangle a panel spot's panel would cover, OUTLINE_LIFT off its surface.
func _panel_outline(spot: Dictionary) -> MeshInstance3D:
	var half := AcousticPanel.panel_size(spot) * 0.5
	var t := OUTLINE_WIDTH
	var a := Vector3(-half.x, -half.y, 0)
	var b := Vector3(half.x, half.y, 0)
	var quads := [
		_strip(a, Vector3(b.x, a.y + t, 0), Vector3.BACK),
		_strip(Vector3(a.x, b.y - t, 0), b, Vector3.BACK),
		_strip(Vector3(a.x, a.y + t, 0), Vector3(a.x + t, b.y - t, 0), Vector3.BACK),
		_strip(Vector3(b.x - t, a.y + t, 0), Vector3(b.x, b.y - t, 0), Vector3.BACK),
	]
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.quads_mesh(quads)
	mi.transform = RoomGeometry.surface_frame(_env, spot["surface"]) * Transform3D(Basis.IDENTITY, Vector3(float(spot["u"]), float(spot["v"]), OUTLINE_LIFT))
	return mi


## A trap's footprint in `corner`: BassTrap.LEG along each wall, OUTLINE_LIFT
## above the floor, stage or riser it stands on.
func _trap_outline(corner: String) -> MeshInstance3D:
	var leg := BassTrap.LEG
	var t := OUTLINE_WIDTH
	var up := Vector3.UP
	# The front's line, x + z = leg, and its inner edge, t in from it.
	var d := t * sqrt(2.0)
	var quads := [
		[Vector3.ZERO, Vector3(leg, 0, 0), Vector3(leg - t, 0, t), Vector3(0, 0, t), up, up, up, up],
		[Vector3(0, 0, t), Vector3(t, 0, t), Vector3(t, 0, leg - t), Vector3(0, 0, leg), up, up, up, up],
		[Vector3(leg, 0, 0), Vector3(0, 0, leg), Vector3(0, 0, leg - d), Vector3(leg - d, 0, 0), up, up, up, up],
	]
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.quads_mesh(quads)
	var f := RoomGeometry.corner_frame(_env, corner)
	f.origin.y = RoomPieces.base_height(_env, corner) + OUTLINE_LIFT
	mi.transform = f
	return mi


## A quad from corner `lo` to corner `hi` in a plane facing `n`.
func _strip(lo: Vector3, hi: Vector3, n: Vector3) -> Array:
	return [lo, Vector3(hi.x, lo.y, lo.z), hi, Vector3(lo.x, hi.y, hi.z), n, n, n, n]


func _outline_material(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour
	return m


## The floor's grid: dark lines on a light floor, light ones on a dark floor.
func _grid(floor_colour: Color) -> ShaderMaterial:
	if _grid_shader == null:
		_grid_shader = Shader.new()
		_grid_shader.code = GRID_SHADER
	var g := ShaderMaterial.new()
	g.shader = _grid_shader
	g.set_shader_parameter("line_color", Color.WHITE if floor_colour.get_luminance() < 0.35 else Color.BLACK)
	g.set_shader_parameter("line_alpha", GRID_ALPHA)
	g.set_shader_parameter("spacing", GRID_SPACING)
	return g


## A round flat lamp on a cord `cord` metres up to the ceiling, glowing.
func _lamp(cord: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Lamp"
	var glow := StandardMaterial3D.new()
	glow.albedo_color = LIGHT_COLOUR
	glow.emission_enabled = true
	glow.emission = LIGHT_COLOUR
	glow.emission_energy_multiplier = 2.0
	var shade: Material = Pbr.surface("aluminium") if Detail.high() else Materials.plastic(Color(0.85, 0.85, 0.83), 0.5)
	var disc := MeshKit.cylinder(LAMP_RADIUS, 0.02, glow, 48 if Detail.high() else 24)
	root.add_child(disc)
	var rim := MeshKit.cylinder(LAMP_RADIUS + 0.01, 0.04, shade, 48 if Detail.high() else 24)
	rim.position = Vector3(0, 0.02, 0)
	root.add_child(rim)
	var c := MeshKit.cylinder(CORD_RADIUS, cord, shade, 8)
	c.position = Vector3(0, cord * 0.5, 0)
	root.add_child(c)
	for mi in root.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _clear() -> void:
	for c in get_children():
		if c != _spots_root:
			remove_child(c)
			c.free()
	for c in _spots_root.get_children():
		_spots_root.remove_child(c)
		c.free()
	_surfaces.clear()
	_opacity.clear()
	_unfaded.clear()
	_lights.clear()
	_lamps.clear()
