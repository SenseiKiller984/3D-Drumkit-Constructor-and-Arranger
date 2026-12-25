class_name StageView
extends Node3D
## Lighting and surroundings. Floor: a neutral studio with a 10 cm / 1 m grid
## and a 1 m scale marker, and the riser as a carpeted box. Stage and Outdoor:
## the stage and the riser are decks, pieces KitView draws; StageView hangs
## black cloth (the skirt, with its switch on) down their exposed edges and
## the gold marker along the stage's front edge (toward -Z), both worked out
## from environment.surface, and three spotlights. Stage: a dark hall; in
## High detail metal reflects it instead of the daytime sky. Outdoor: a grass
## field with a tarmac pad under the stage, under a night sky with a little
## moonlight or today's day sky and sun; metal reflects that sky. With the
## room's walls on (set_walls), RoomView draws the room's floor: the open
## floor lies under it, darker. There are no walls outdoors.

const GRID_SHADER := """
shader_type spatial;
uniform vec3 base_color : source_color = vec3(0.37, 0.36, 0.35);
uniform vec3 minor_color : source_color = vec3(0.30, 0.295, 0.29);
uniform vec3 major_color : source_color = vec3(0.20, 0.20, 0.20);
uniform float fade_distance = 14.0;
uniform bool show_grid = true;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float line(vec2 p, float spacing, float width) {
	vec2 q = p / spacing;
	vec2 w = fwidth(q);
	vec2 g = abs(fract(q - 0.5) - 0.5) / max(w, vec2(1e-5));
	return 1.0 - clamp(min(g.x, g.y) / width, 0.0, 1.0);
}
void fragment() {
	vec2 p = world_pos.xz;
	vec3 c = base_color;
	if (show_grid) {
		float fade = clamp(1.0 - length(p) / fade_distance, 0.0, 1.0);
		float minor_fade = clamp(1.0 - length(fwidth(p)) / 0.025, 0.0, 1.0);
		c = mix(c, minor_color, line(p, 0.1, 1.0) * minor_fade * fade);
		c = mix(c, major_color, line(p, 1.0, 1.4) * fade);
	}
	ALBEDO = c;
	ROUGHNESS = 0.88;
}
"""

## With the walls on: metres the open floor lies under the room's floor, and
## how much darker it is.
const WALLS_FLOOR_DROP := 0.002
const WALLS_FLOOR_DARKEN := 0.5
## A practice room's own ambient light, and the fill left beside its lights.
const ROOM_AMBIENT := Color(0.95, 0.92, 0.86)
const ROOM_AMBIENT_ENERGY := 0.45
const ROOM_FILL := 0.2
## Today's day sun, and today's fog: the light's colour and its density.
const SUN_ROTATION := Vector3(-52, 32, 0)
const SUN_ENERGY := 1.35
const DAY_FOG := Color(0.6, 0.6, 0.62)
const FOG_DENSITY := 0.012
## Night outdoors: a cool moonlight, high in front of the stage; low, cool
## ambient light and fill.
const MOON := Color(0.62, 0.72, 1.0)
const MOON_ENERGY := 0.08
const MOON_ROTATION := Vector3(-48, -150, 0)
const NIGHT_AMBIENT := Color(0.3, 0.36, 0.52)
const NIGHT_AMBIENT_ENERGY := 0.28
const NIGHT_FILL := 0.03
const NIGHT_HORIZON := Color(0.05, 0.065, 0.1)
## Outdoors the fog takes the sky's own colour (aerial perspective) and is
## whole by FIELD_FOG_END metres, short of the camera's far plane: the far
## grass melts into the sky, so the field's clipped edge never shows. Nearer
## than FIELD_FOG_BEGIN there is none.
const FIELD_FOG_BEGIN := 40.0
const FIELD_FOG_END := 190.0
## Outdoors: metres on a side of the grass field (its edge lies past the
## camera's far plane), how far the grass lies under the tarmac pad (a hair,
## so the two never flicker), how far the pad reaches past every stage top,
## and their plain colours (Normal detail).
const FIELD_SIZE := 400.0
const GRASS_DROP := 0.005
const PAD_MARGIN := 2.0
const GRASS := Color(0.16, 0.24, 0.09)
const TARMAC := Color(0.14, 0.14, 0.145)
## The skirt: black cloth hung this far outside a top's edge. Two tops whose
## heights differ by FLUSH at most are one level, and edges FLUSH apart meet.
const SKIRT := Color(0.02, 0.02, 0.022)
const SKIRT_GAP := 0.003
const FLUSH := 0.001
## The front edge's gold marker, as today's: 12 mm high, standing 8 mm proud
## of the top, 30 mm deep from 5 mm inside the edge.
const MARKER := Color(0.85, 0.75, 0.3)
const MARKER_BELOW := 0.004
const MARKER_ABOVE := 0.008
const MARKER_IN := 0.005
const MARKER_DEPTH := 0.03
## The sides of a top's rectangle: [the axis across the edge (0 = x, 1 = z),
## the way it faces along it].
const _SIDES := [[0, -1.0], [0, 1.0], [1, -1.0], [1, 1.0]]
## Metres on a side of a cell of the index exposed_edges looks in, and where
## the cells start (off the deck grids, as StageSurface's).
const _CELL := 2.0
const _CELL_AT := 0.37

var _env_node: WorldEnvironment
var _env: Environment
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _floor: MeshInstance3D
var _floor_mat: ShaderMaterial
var _marker: Node3D
var _stage_root: Node3D
var _spots: Array[SpotLight3D] = []
## Set by apply_effects for the reflection rig: re-render reflections every frame.
var live_reflections := false
var _shadows := {}
var _mode := "floor"
var _walls := false
var _riser: MeshInstance3D
var _riser_height := 0.0
var _day_sky: ProceduralSkyMaterial
var _hall_sky: ProceduralSkyMaterial
var _night_sky: ProceduralSkyMaterial
## Outdoors: "night" or "day" (environment.outdoor.time).
var _time := "night"
var _ground: MeshInstance3D
var _pad: MeshInstance3D
var _pad_plane: PlaneMesh
var _pad_on := false
var _skirt: MeshInstance3D
var _front_edge: MeshInstance3D
## The runs the skirt and the front edge's marker were drawn along, and what
## they were made for: the surface, and [stage, skirt on, outdoors, High].
var _skirt_runs: Array = []
var _front_runs: Array = []
var _edges_surface: Array = []
var _edges_key: Array = []


## `renderer` is the rendering method the default effects are first set up
## for; empty means the one running, so no unsupported effect is ever on.
func _init(renderer: String = "") -> void:
	name = "StageView"
	_env_node = WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.39, 0.45)
	sm.sky_horizon_color = Color(0.66, 0.66, 0.68)
	sm.ground_horizon_color = Color(0.6, 0.59, 0.58)
	sm.ground_bottom_color = Color(0.42, 0.41, 0.4)
	sm.sun_angle_max = 30.0
	_day_sky = sm
	_hall_sky = ProceduralSkyMaterial.new()
	_hall_sky.sky_top_color = Color(0.012, 0.012, 0.016)
	_hall_sky.sky_horizon_color = Color(0.03, 0.028, 0.03)
	_hall_sky.ground_horizon_color = Color(0.02, 0.02, 0.02)
	_hall_sky.ground_bottom_color = Color(0.01, 0.01, 0.01)
	_hall_sky.sun_angle_max = 0.0
	_night_sky = ProceduralSkyMaterial.new()
	_night_sky.sky_top_color = Color(0.008, 0.012, 0.03)
	_night_sky.sky_horizon_color = NIGHT_HORIZON
	_night_sky.ground_horizon_color = Color(0.035, 0.042, 0.055)
	_night_sky.ground_bottom_color = Color(0.006, 0.007, 0.009)
	_night_sky.sun_angle_max = 1.0
	sky.sky_material = sm
	_env.sky = sky
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.fog_light_color = DAY_FOG
	_env.fog_density = FOG_DENSITY
	_env.fog_sky_affect = 0.0
	_env.glow_hdr_threshold = 1.6
	_env_node.environment = _env
	add_child(_env_node)
	_sun = DirectionalLight3D.new()
	_sun.name = "Key"
	_sun.rotation_degrees = SUN_ROTATION
	_sun.light_energy = SUN_ENERGY
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 12.0
	add_child(_sun)
	_fill = DirectionalLight3D.new()
	_fill.name = "Fill"
	_fill.rotation_degrees = Vector3(-30, -140, 0)
	_fill.light_energy = 0.35
	add_child(_fill)
	_floor = MeshInstance3D.new()
	_floor.name = "Floor"
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	_floor.mesh = pm
	_floor_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GRID_SHADER
	_floor_mat.shader = sh
	_floor.material_override = _floor_mat
	add_child(_floor)
	_marker = _scale_marker()
	add_child(_marker)
	_ground = MeshInstance3D.new()
	_ground.name = "OutdoorGround"
	var field := PlaneMesh.new()
	field.size = Vector2(FIELD_SIZE, FIELD_SIZE)
	_ground.mesh = field
	_ground.position.y = -GRASS_DROP
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground.visible = false
	add_child(_ground)
	_pad = MeshInstance3D.new()
	_pad.name = "OutdoorPad"
	_pad_plane = PlaneMesh.new()
	_pad.mesh = _pad_plane
	_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pad.visible = false
	add_child(_pad)
	_stage_root = Node3D.new()
	_stage_root.name = "Stage"
	add_child(_stage_root)
	_skirt = MeshInstance3D.new()
	_skirt.name = "StageSkirt"
	_skirt.visible = false
	add_child(_skirt)
	_front_edge = MeshInstance3D.new()
	_front_edge.name = "StageFrontEdge"
	_front_edge.visible = false
	add_child(_front_edge)
	for i in 3:
		var s := SpotLight3D.new()
		s.name = "Spot%d" % i
		s.shadow_enabled = true
		s.spot_range = 16.0
		s.spot_angle = 30.0
		s.spot_angle_attenuation = 0.6
		s.light_energy = 6.0
		s.visible = false
		add_child(s)
		_spots.append(s)
	apply_effects(AppSettings.DEFAULTS, renderer if renderer != "" else RenderingServer.get_current_rendering_method())


func mode() -> String:
	return _mode


## Shows `env`'s setting: its lights and sky, the riser box in Floor, and
## on a stage its skirt, front edge and spotlights (outdoors its field too).
func apply(env: Dictionary) -> void:
	_mode = str(env.get("mode", "floor"))
	_time = str(env.get("outdoor", {}).get("time", "night"))
	for c in _stage_root.get_children():
		c.free()
	_riser = null
	follow_surface(env)
	_light()
	if Setting.has_stage(env):
		_place_spots(env)
	else:
		_build_riser(env)


## Makes the skirt, the front edge's marker and the outdoor pad again for
## `env`'s surface when it, the setting, the skirt switch or the detail level
## changed since they were made; else leaves them be (a drum dragged keeps
## the surface). The app calls it after a change to the kit's pieces (a deck
## moved Deck by deck), and apply after a change to the setting.
func follow_surface(env: Dictionary) -> void:
	var surface: Array = env.get("surface", [])
	var stage := Setting.has_stage(env)
	var outdoor := Setting.is_outdoor(env)
	var key := [stage, stage and bool(env.get("stage", {}).get("skirt", false)), outdoor, Detail.high()]
	if key == _edges_key and (is_same(surface, _edges_surface) or surface == _edges_surface):
		return
	_edges_key = key
	_edges_surface = surface
	var edges := exposed_edges(surface) if stage else []
	_skirt_runs = merged(edges) if key[1] else []
	_front_runs = merged(front_edges(surface, edges)) if stage else []
	_draw_skirt()
	_draw_front_edge()
	var high := Detail.high()
	_ground.material_override = Pbr.surface("grass") if high else Materials.plastic(GRASS, 0.95)
	_pad.material_override = Pbr.surface("tarmac") if high else Materials.plastic(TARMAC, 0.9)
	_pad_on = outdoor and not surface.is_empty()
	if _pad_on:
		var box := StageSurface.outline({"surface": surface})
		_pad_plane.size = Vector2(box.size.x, box.size.z) + Vector2.ONE * PAD_MARGIN * 2.0
		_pad.position = Vector3(box.get_center().x, 0.0, box.get_center().z)
	_ground.visible = outdoor
	_pad.visible = _pad_on


## The runs the skirt is drawn along (merged; [] when none is drawn).
func skirt_runs() -> Array:
	return _skirt_runs


## The runs the front edge's marker is drawn along (merged).
func front_edge_runs() -> Array:
	return _front_runs


## With the walls on, the open floor drops WALLS_FLOOR_DROP under the room's
## floor and darkens, and its grid and scale marker go (the room's floor has
## its own grid). In a practice room the sun is out and the ambient light is
## the room's; a stage is as without walls. `mode` is the kit's setting:
## outdoors there are no walls, so the switch changes nothing there.
func set_walls(on: bool, mode: String) -> void:
	_walls = on
	_mode = mode
	_light()


## The lights, sky and ground for the setting, the time of day and the walls.
func _light() -> void:
	var outdoor := _mode == "outdoor"
	var stage_on := _mode == "stage"
	var walls := _walls and not outdoor
	var room_on := walls and not stage_on
	var night := outdoor and _time != "day"
	if outdoor:
		_env.sky.sky_material = _night_sky if night else _day_sky
	else:
		_env.sky.sky_material = _hall_sky if stage_on and Detail.high() else _day_sky
	_floor.visible = not outdoor
	_floor_mat.set_shader_parameter("show_grid", not stage_on and not walls)
	_marker.visible = not stage_on and not outdoor and not walls
	_sun.visible = not stage_on and not room_on
	_sun.light_color = MOON if night else Color.WHITE
	_sun.light_energy = MOON_ENERGY if night else SUN_ENERGY
	_sun.rotation_degrees = MOON_ROTATION if night else SUN_ROTATION
	_fill.light_energy = 0.12 if stage_on else (ROOM_FILL if room_on else (NIGHT_FILL if night else 0.35))
	var floor_colour := Color(0.37, 0.36, 0.35)
	if stage_on:
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Color(0.015, 0.015, 0.02)
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(0.32, 0.34, 0.4)
		_env.ambient_light_energy = 0.22
		# The hall stays dark, but metal still picks up soft reflections.
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		floor_colour = Color(0.06, 0.06, 0.065)
	elif night:
		# The stage's lights carry the picture; metal reflects the night sky.
		_env.background_mode = Environment.BG_SKY
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = NIGHT_AMBIENT
		_env.ambient_light_energy = NIGHT_AMBIENT_ENERGY
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	else:
		_env.background_mode = Environment.BG_SKY
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		_env.ambient_light_energy = 1.0
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		if room_on:
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_color = ROOM_AMBIENT
			_env.ambient_light_energy = ROOM_AMBIENT_ENERGY
	_env.fog_enabled = not stage_on
	_env.fog_light_color = NIGHT_HORIZON if night else DAY_FOG
	_env.fog_mode = Environment.FOG_MODE_DEPTH if outdoor else Environment.FOG_MODE_EXPONENTIAL
	_env.fog_density = 1.0 if outdoor else FOG_DENSITY
	_env.fog_aerial_perspective = 1.0 if outdoor else 0.0
	_env.fog_depth_begin = FIELD_FOG_BEGIN
	_env.fog_depth_end = FIELD_FOG_END
	if walls:
		floor_colour = floor_colour.darkened(WALLS_FLOOR_DARKEN)
	_floor_mat.set_shader_parameter("base_color", floor_colour)
	_floor.position.y = -WALLS_FLOOR_DROP if walls else 0.0
	_ground.visible = outdoor
	_pad.visible = outdoor and _pad_on
	for s in _spots:
		s.visible = stage_on or outdoor


## Top of the drawn riser in metres, or -1 when no riser is drawn.
func riser_top() -> float:
	if _riser == null or not is_instance_valid(_riser):
		return -1.0
	return _riser.position.y + _riser_height * 0.5


## The riser box, in Floor (on a stage the riser is decks), on the base
## pieces use (KitWorld.riser_base), so what stands on it sits on its top.
func _build_riser(env: Dictionary) -> void:
	_riser = null
	var r: Dictionary = env.get("riser", {})
	if not r.get("enabled", false):
		return
	var rw := float(r.get("width", 2.4))
	var rd := float(r.get("depth", 2.4))
	_riser_height = float(r.get("height", 0.4))
	var colour := Color(0.12, 0.12, 0.13)
	var mat: Material = Pbr.surface("carpet", colour) if Detail.high() else Materials.plastic(colour, 0.9)
	_riser = MeshKit.box(Vector3(rw, _riser_height, rd), mat)
	_riser.position = Vector3(float(r.get("x", 0.0)), KitWorld.riser_base(env) + _riser_height * 0.5, float(r.get("z", 0.0)))
	_stage_root.add_child(_riser)
	if Detail.high():
		# Edging round the carpeted top, flush with it so nothing stands higher.
		var trim := Materials.hardware("black")
		var t := 0.02
		for sz in [1.0, -1.0]:
			var e := MeshKit.box(Vector3(rw + 2.0 * t, t, t), trim)
			e.position = Vector3(0, _riser_height * 0.5 - t * 0.5, sz * (rd * 0.5 + t * 0.5))
			_riser.add_child(e)
		for sx in [1.0, -1.0]:
			var e := MeshKit.box(Vector3(t, t, rd), trim)
			e.position = Vector3(sx * (rw * 0.5 + t * 0.5), _riser_height * 0.5 - t * 0.5, 0)
			_riser.add_child(e)


## Applies the Quality effect switches (AppSettings keys). Effects the renderer
## can't do stay off. `viewport` takes the anti-aliasing and positional shadow
## settings; the directional shadow settings are global to the renderer.
func apply_effects(fx: Dictionary, renderer: String, viewport: Viewport = null) -> void:
	var on := func(key: String) -> bool:
		return bool(fx.get(key, AppSettings.DEFAULTS[key])) and QualityRules.renderer_supports(key, renderer)
	var soft: bool = on.call("soft_shadows")
	_sun.light_angular_distance = 0.6 if soft else 0.0
	_sun.shadow_blur = 1.5 if soft else 1.0
	for s in _spots:
		s.light_size = 0.25 if soft else 0.0
	_env.ssao_enabled = on.call("ambient_occlusion")
	_env.ssil_enabled = on.call("ambient_occlusion")
	_env.ssr_enabled = on.call("screen_reflections")
	_env.glow_enabled = on.call("glow")
	_env.glow_intensity = 0.25
	_env.glow_bloom = 0.0
	_env.sdfgi_enabled = on.call("bounced_light")
	_env.sdfgi_min_cell_size = 0.05
	_env.sdfgi_cascades = 4
	_env.sdfgi_use_occlusion = true
	var sharp: bool = on.call("sharper_shadows")
	_shadows = {
		"directional_atlas": 8192 if sharp else 4096,
		"soft_quality": 5 if sharp else 4,
		"positional_atlas": 8192 if sharp else 2048,
		"sun_max_distance": 8.0 if sharp else 12.0,
	}
	RenderingServer.directional_shadow_atlas_set_size(_shadows["directional_atlas"], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(_shadows["soft_quality"])
	RenderingServer.positional_soft_shadow_filter_set_quality(_shadows["soft_quality"])
	_sun.directional_shadow_max_distance = _shadows["sun_max_distance"]
	live_reflections = on.call("live_reflections")
	if viewport != null:
		var smooth: bool = on.call("smooth_edges")
		viewport.msaa_3d = Viewport.MSAA_8X if smooth else Viewport.MSAA_4X
		var smaa_ok := renderer == "forward_plus" or renderer == "mobile"
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if smooth and smaa_ok else Viewport.SCREEN_SPACE_AA_DISABLED
		viewport.positional_shadow_atlas_size = _shadows["positional_atlas"]


## The shadow settings last applied (the renderer's global values can't be read back).
func shadow_settings() -> Dictionary:
	return _shadows.duplicate()


func environment() -> Environment:
	return _env


func sun() -> DirectionalLight3D:
	return _sun


func spots() -> Array[SpotLight3D]:
	return _spots


## Where the stage spotlights hang.
func spot_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s in _spots:
		out.append(s.position)
	return out


## The spotlights, aimed at the kit over the stage's height. The stage
## itself is its decks, pieces in the kit that KitView draws.
func _place_spots(env: Dictionary) -> void:
	var h := float(env.get("stage", {}).get("height", 0.6))
	var target := Vector3(0, h + 0.8, 0)
	var spots := [Vector3(-3.2, h + 4.5, -4.0), Vector3(3.2, h + 4.5, -4.0), Vector3(0.6, h + 5.0, 3.5)]
	var colours := [Color(1.0, 0.92, 0.82), Color(0.86, 0.9, 1.0), Color(1.0, 0.78, 0.6)]
	for i in 3:
		_spots[i].light_color = colours[i]
		_place_spot(_spots[i], spots[i], target)


## Black cloth down each of _skirt_runs, SKIRT_GAP outside the edge and
## reaching SKIRT_GAP past its ends, so neighbouring runs meet at a corner:
## one mesh.
func _draw_skirt() -> void:
	_skirt.visible = not _skirt_runs.is_empty()
	if _skirt_runs.is_empty():
		_skirt.mesh = null
		return
	var quads := []
	for r: Dictionary in _skirt_runs:
		var out := Vector3(r["out"].x, 0.0, r["out"].y)
		var a := Vector3(r["a"].x, 0.0, r["a"].y)
		var b := Vector3(r["b"].x, 0.0, r["b"].y)
		var along := (b - a).normalized()
		a += (out - along) * SKIRT_GAP
		b += (out + along) * SKIRT_GAP
		var lo := Vector3.UP * float(r["y0"])
		var hi := Vector3.UP * float(r["y1"])
		quads.append([a + lo, b + lo, b + hi, a + hi, out, out, out, out])
	_skirt.mesh = MeshKit.quads_mesh(quads)
	_skirt.material_override = Pbr.surface("cloth") if Detail.high() else Materials.plastic(SKIRT, 0.95)


## The gold marker along each of _front_runs: one mesh.
func _draw_front_edge() -> void:
	_front_edge.visible = not _front_runs.is_empty()
	if _front_runs.is_empty():
		_front_edge.mesh = null
		return
	var quads := []
	for r: Dictionary in _front_runs:
		var y := float(r["y1"])
		var z := float(r["a"].y)
		quads.append_array(_box_quads(Vector3(r["a"].x, y - MARKER_BELOW, z + MARKER_IN),
			Vector3(r["b"].x, y + MARKER_ABOVE, z + MARKER_IN + MARKER_DEPTH)))
	_front_edge.mesh = MeshKit.quads_mesh(quads)
	_front_edge.material_override = Materials.plastic(MARKER, 0.6)


## The six faces of the box from `lo` to `hi`, as MeshKit.quads_mesh quads.
static func _box_quads(lo: Vector3, hi: Vector3) -> Array:
	var c := [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
		Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)]
	var faces := [[[4, 5, 6, 7], Vector3.UP], [[0, 1, 2, 3], Vector3.DOWN], [[0, 1, 5, 4], Vector3.FORWARD],
		[[3, 2, 6, 7], Vector3.BACK], [[0, 3, 7, 4], Vector3.LEFT], [[1, 2, 6, 5], Vector3.RIGHT]]
	var out := []
	for f: Array in faces:
		var n: Vector3 = f[1]
		out.append([c[f[0][0]], c[f[0][1]], c[f[0][2]], c[f[0][3]], n, n, n, n])
	return out


## The exposed edges of `surface`'s standing tops: a run for each stretch of
## a top's edge that no other standing top at its level (FLUSH) is flush
## against or runs under. A run is {"a", "b": its ends (x, z), lower first,
## "y0": the top's base, "y1": its height, "out": the way it faces (x, z),
## "name": the top's}.
static func exposed_edges(surface: Array) -> Array:
	var tops: Array = surface.filter(func(t: Dictionary) -> bool: return t["stand"])
	# Each top's [x0, z0, x1, z1, y], and the cells its rectangle covers,
	# FLUSH round it.
	var rects: Array[PackedFloat64Array] = []
	var cells := {}
	for i in tops.size():
		var t: Dictionary = tops[i]
		var r := PackedFloat64Array([t["x0"], t["z0"], t["x1"], t["z1"], t["y"]])
		rects.append(r)
		for cx in range(_cell(r[0] - FLUSH), _cell(r[2] + FLUSH) + 1):
			for cz in range(_cell(r[1] - FLUSH), _cell(r[3] + FLUSH) + 1):
				(cells.get_or_add(Vector2i(cx, cz), []) as Array).append(i)
	var out := []
	for i in tops.size():
		var r := rects[i]
		for side: Array in _SIDES:
			# Across the edge k, along it j; the edge at c, facing s.
			var k: int = side[0]
			var s: float = side[1]
			var j := 1 - k
			var c: float = r[k] if s < 0.0 else r[2 + k]
			var ck := _cell(c)
			var covered := []
			var seen := {i: true}
			for cj in range(_cell(r[j]), _cell(r[2 + j]) + 1):
				for u: int in cells.get(Vector2i(ck, cj) if k == 0 else Vector2i(cj, ck), []):
					if seen.has(u):
						continue
					seen[u] = true
					var o := rects[u]
					if absf(o[4] - r[4]) > FLUSH:
						continue
					# It lies against the edge or runs under it, on the edge's outside.
					var beyond: bool = (o[k] < c - FLUSH and o[2 + k] >= c - FLUSH) if s < 0.0 \
						else (o[2 + k] > c + FLUSH and o[k] <= c + FLUSH)
					var from := maxf(r[j], o[j])
					var to := minf(r[2 + j], o[2 + j])
					# A top that only meets the edge's end, corner to corner, covers none of it.
					if beyond and to - from > FLUSH:
						covered.append([from, to])
			var faces := Vector2(s, 0.0) if k == 0 else Vector2(0.0, s)
			for piece: Array in _uncovered(r[j], r[2 + j], covered):
				out.append({
					"a": Vector2(c, piece[0]) if k == 0 else Vector2(piece[0], c),
					"b": Vector2(c, piece[1]) if k == 0 else Vector2(piece[1], c),
					"y0": float(tops[i]["base"]), "y1": r[4], "out": faces, "name": tops[i]["name"],
				})
	return out


## Of `edges` (exposed_edges), those along the stage's front: the -Z edges
## of "the stage" tops whose z0 is the front of their outline.
static func front_edges(surface: Array, edges: Array) -> Array:
	var front := StageSurface.outline({"surface": surface}, ["the stage"]).position.z
	return edges.filter(func(r: Dictionary) -> bool:
		return r["name"] == "the stage" and r["out"] == Vector2(0.0, -1.0) and absf(float(r["a"].y) - front) <= FLUSH)


## `runs` with the stretches that touch along one line, at one base and one
## height, joined into one run each; without their tops' names.
static func merged(runs: Array) -> Array:
	var lines := {}
	for r: Dictionary in runs:
		var faces: Vector2 = r["out"]
		var c: float = r["a"].y if absf(faces.y) > 0.5 else r["a"].x
		var key := "%d|%d|%d|%d|%d" % [roundi(faces.x), roundi(faces.y), roundi(c * 1e4), roundi(float(r["y0"]) * 1e4), roundi(float(r["y1"]) * 1e4)]
		(lines.get_or_add(key, []) as Array).append(r)
	var keys := lines.keys()
	keys.sort()
	var out := []
	for key: String in keys:
		var line: Array = lines[key]
		line.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return _from(p) < _from(q))
		var cur: Dictionary = {}
		for r: Dictionary in line:
			if not cur.is_empty() and _from(r) <= _to(cur) + FLUSH:
				if _to(r) > _to(cur):
					cur["b"] = r["b"]
				continue
			if not cur.is_empty():
				out.append(cur)
			cur = r.duplicate()
			cur.erase("name")
		out.append(cur)
	return out


## Where run `r` starts and ends along its line.
static func _from(r: Dictionary) -> float:
	return r["a"].x if absf(r["out"].y) > 0.5 else r["a"].y


static func _to(r: Dictionary) -> float:
	return r["b"].x if absf(r["out"].y) > 0.5 else r["b"].y


## The stretches of `from`..`to` that none of `covered` ([start, end]) covers,
## longer than FLUSH.
static func _uncovered(from: float, to: float, covered: Array) -> Array:
	covered.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var out := []
	var at := from
	for c: Array in covered:
		if minf(c[0], to) - at > FLUSH:
			out.append([at, minf(c[0], to)])
		at = maxf(at, c[1])
	if to - at > FLUSH:
		out.append([at, to])
	return out


static func _cell(v: float) -> int:
	return floori((v - _CELL_AT) / _CELL)


func _place_spot(s: SpotLight3D, from: Vector3, target: Vector3) -> void:
	s.transform = Transform3D(Basis.looking_at(target - from, Vector3.UP), from)


func _scale_marker() -> Node3D:
	var root := Node3D.new()
	root.name = "ScaleMarker"
	var mat := Materials.plastic(Color(0.92, 0.9, 0.85), 0.6)
	var bar := MeshKit.box(Vector3(1.0, 0.004, 0.018), mat)
	bar.position = Vector3(0.5, 0.002, 0)
	root.add_child(bar)
	for x in [0.0, 1.0]:
		var tick := MeshKit.box(Vector3(0.008, 0.004, 0.08), mat)
		tick.position = Vector3(x, 0.002, 0)
		root.add_child(tick)
	var label := Label3D.new()
	label.text = "1 m"
	label.font_size = 64
	label.pixel_size = 0.002
	label.modulate = Color(0.95, 0.93, 0.88)
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.position = Vector3(0.5, 0.06, 0)
	root.add_child(label)
	root.position = Vector3(1.3, 0, 1.2)
	return root
