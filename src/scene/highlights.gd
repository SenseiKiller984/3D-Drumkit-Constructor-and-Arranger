class_name Highlights
## Overlay materials for selection outlines and hover / warning tints.

const _OUTLINE := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;
uniform vec4 color : source_color = vec4(1.0, 0.6, 0.15, 1.0);
uniform float grow = 0.004;
void vertex() {
	VERTEX += NORMAL * grow;
}
void fragment() {
	ALBEDO = color.rgb;
}
"""

const _TINT := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform vec4 color : source_color = vec4(1.0, 0.1, 0.1, 0.35);
void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
"""

static var _shaders := {}


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


static func outline(color: Color, grow: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(_OUTLINE)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("grow", grow)
	return m


static func tint(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(_TINT)
	m.set_shader_parameter("color", color)
	return m
