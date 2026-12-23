class_name StageView
extends Node3D
## Lighting and surroundings. Floor mode: a neutral studio with a 10 cm / 1 m
## grid and a 1 m scale marker. Stage mode: a stage box (front edge toward -Z),
## an optional riser, a dark hall and three spotlights. In High detail the
## stage has plank, carpet and cloth surfaces, and metal reflects a dark hall
## instead of the daytime sky. With the room's walls on (set_walls), RoomView
## draws the room's floor: the open floor lies under it, darker.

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
	sky.sky_material = sm
	_env.sky = sky
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.fog_light_color = Color(0.6, 0.6, 0.62)
	_env.fog_density = 0.012
	_env.fog_sky_affect = 0.0
	_env.glow_hdr_threshold = 1.6
	_env_node.environment = _env
	add_child(_env_node)
	_sun = DirectionalLight3D.new()
	_sun.name = "Key"
	_sun.rotation_degrees = Vector3(-52, 32, 0)
	_sun.light_energy = 1.35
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
	_stage_root = Node3D.new()
	_stage_root.name = "Stage"
	add_child(_stage_root)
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


func apply(env: Dictionary) -> void:
	_mode = str(env.get("mode", "floor"))
	for c in _stage_root.get_children():
		c.free()
	_light()
	if _mode == "stage":
		_build_stage(env)
	_build_riser(env)


## With the walls on, the open floor drops WALLS_FLOOR_DROP under the room's
## floor and darkens, and its grid and scale marker go (the room's floor has
## its own grid). In a practice room the sun is out and the ambient light is
## the room's; a stage is as without walls. `mode` is the kit's setting.
func set_walls(on: bool, mode: String) -> void:
	_walls = on
	_mode = mode
	_light()


## The lights, sky and open floor for the setting and the walls.
func _light() -> void:
	var stage_on := _mode == "stage"
	var room_on := _walls and not stage_on
	_env.sky.sky_material = _hall_sky if stage_on and Detail.high() else _day_sky
	_floor_mat.set_shader_parameter("show_grid", not stage_on and not _walls)
	_marker.visible = not stage_on and not _walls
	_sun.visible = not stage_on and not room_on
	_fill.light_energy = 0.12 if stage_on else (ROOM_FILL if room_on else 0.35)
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
		_env.fog_enabled = false
	else:
		_env.background_mode = Environment.BG_SKY
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		_env.ambient_light_energy = 1.0
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		_env.fog_enabled = true
		if room_on:
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_color = ROOM_AMBIENT
			_env.ambient_light_energy = ROOM_AMBIENT_ENERGY
	if _walls:
		floor_colour = floor_colour.darkened(WALLS_FLOOR_DARKEN)
	_floor_mat.set_shader_parameter("base_color", floor_colour)
	_floor.position.y = -WALLS_FLOOR_DROP if _walls else 0.0
	for s in _spots:
		s.visible = stage_on


## Top of the drawn riser in metres, or -1 when no riser is drawn.
func riser_top() -> float:
	if _riser == null or not is_instance_valid(_riser):
		return -1.0
	return _riser.position.y + _riser_height * 0.5


## The riser, in floor and stage mode alike, on the base pieces use
## (KitWorld.riser_base), so what stands on it sits on its top.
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


func _build_stage(env: Dictionary) -> void:
	var st: Dictionary = env.get("stage", {})
	var w := float(st.get("width", 8.0))
	var d := float(st.get("depth", 6.0))
	var h := float(st.get("height", 0.6))
	var deck: StandardMaterial3D
	var cloth: StandardMaterial3D
	if Detail.high():
		deck = Pbr.surface("deck")
		cloth = Pbr.surface("cloth")
	else:
		deck = Materials.drum("wood_dark", Color(0.3, 0.2, 0.12))
		deck.albedo_color = Color(0.32, 0.25, 0.2)
		deck.roughness = 0.55
		deck.uv1_scale = Vector3(w * 3.0, d * 0.4, 1)
		cloth = Materials.plastic(Color(0.02, 0.02, 0.022), 0.95)
	var top := MeshKit.box(Vector3(w, 0.04, d), deck)
	top.position = Vector3(0, h - 0.02, 0)
	_stage_root.add_child(top)
	var body := MeshKit.box(Vector3(w - 0.02, h - 0.04, d - 0.02), cloth)
	body.position = Vector3(0, (h - 0.04) * 0.5, 0)
	_stage_root.add_child(body)
	# Front edge marker toward the audience (-Z).
	var edge := MeshKit.box(Vector3(w, 0.012, 0.03), Materials.plastic(Color(0.85, 0.75, 0.3), 0.6))
	edge.position = Vector3(0, h + 0.002, -d * 0.5 + 0.02)
	_stage_root.add_child(edge)
	var target := Vector3(0, h + 0.8, 0)
	var spots := [Vector3(-3.2, h + 4.5, -4.0), Vector3(3.2, h + 4.5, -4.0), Vector3(0.6, h + 5.0, 3.5)]
	var colours := [Color(1.0, 0.92, 0.82), Color(0.86, 0.9, 1.0), Color(1.0, 0.78, 0.6)]
	for i in 3:
		_spots[i].light_color = colours[i]
		_place_spot(_spots[i], spots[i], target)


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
