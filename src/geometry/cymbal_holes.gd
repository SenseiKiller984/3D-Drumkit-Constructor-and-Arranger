class_name CymbalHoles
## Holes in cymbals. Layouts follow real cymbals (O-Zone, trash, perforated,
## and the dense perforation of a low-volume cymbal), in the cymbal's own
## space: (x, z, radius) in metres, angle 0 on +Z, as the cymbal's own parts.
## High detail cuts them with a shader that discards every fragment inside a
## hole, found from the vertex's own (x, z) carried in UV2 (which merging
## keeps), so they are see-through and their shadows have holes too. Normal
## detail paints them.

const IN := 0.0254
const MAX_HOLES := 64
## Holes at least this wide (metres) show the metal's edge in High.
const WALL_MIN_D := 1.0 * IN
## Low-volume perforation: hole diameter and centre-to-centre pitch.
const LOW_VOLUME_HOLE_D := 0.004
const LOW_VOLUME_PITCH := 0.009
const LOW_VOLUME_LOOK := {"albedo": Color(0.42, 0.42, 0.43), "metallic": 0.6, "roughness": 0.55}
const SPOT_COLOR := Color(0.03, 0.03, 0.03)
const CACHE_MAX := 64

static var _materials := {}
static var _shaders := {}
static var _low_volume_edge: StandardMaterial3D


## Hole centres and radii for `pattern` ("none", "o_zone", "trash",
## "perforated") on a cymbal `size_in` across: (x, z, radius), metres.
static func layout(pattern: String, size_in: float) -> Array[Vector3]:
	match pattern:
		"o_zone":
			return _o_zone(size_in)
		"trash":
			return _trash(size_in)
		"perforated":
			return _perforated(size_in)
	return []


## Sabian's O-Zone: 1.5 in holes in a ring on the bow, 6 under 17 in and 8 from
## 17 in up; smaller cymbals get proportionally smaller holes.
static func _o_zone(size_in: float) -> Array[Vector3]:
	var big_r := size_in * IN * 0.5
	var hole_r := minf(1.5, 0.085 * size_in) * IN * 0.5
	var n := 6 if size_in < 17.0 else 8
	var ring := 0.6 * big_r
	var out: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		out.append(Vector3(sin(a) * ring, cos(a) * ring, hole_r))
	return out


## Holes of four sizes scattered over the bow, the same every time for a size.
static func _trash(size_in: float) -> Array[Vector3]:
	var big_r := size_in * IN * 0.5
	var fracs := [0.03, 0.045, 0.06, 0.08]
	var want := clampi(roundi(size_in * 1.4), 8, 32)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(size_in * 2.0)
	var lo := 0.33 * big_r
	var hi := 0.9 * big_r
	var out: Array[Vector3] = []
	for i in want:
		var hr: float = fracs[i % fracs.size()] * size_in * IN * 0.5
		for attempt in 200:
			var r_in := lo + hr
			var r_out := hi - hr
			if r_out <= r_in:
				break
			var c := sqrt(rng.randf_range(r_in * r_in, r_out * r_out))
			var a := rng.randf() * TAU
			var p := Vector2(sin(a) * c, cos(a) * c)
			var clear := true
			for o in out:
				if p.distance_to(Vector2(o.x, o.y)) <= hr + o.z + maxf(hr, o.z):
					clear = false
					break
			if clear:
				out.append(Vector3(p.x, p.y, hr))
				break
	return out


## Two rings of small holes across the bow, the outer turned half a pitch.
static func _perforated(size_in: float) -> Array[Vector3]:
	var big_r := size_in * IN * 0.5
	var d := minf(0.5, 0.035 * size_in) * IN
	var out: Array[Vector3] = []
	for k in 2:
		var ring := big_r * (0.5 if k == 0 else 0.75)
		var n := mini(28, floori(TAU * ring / (2.4 * d)))
		for j in n:
			var a := TAU * (j + 0.5 * k) / n
			out.append(Vector3(sin(a) * ring, cos(a) * ring, d * 0.5))
	return out


## A low-volume cymbal's perforation: rings of holes from just outside the
## centre hole (the bell included) to near the edge, each ring as full as the
## pitch allows, odd rings turned half a pitch. {inner, outer, pitch, radius}.
static func lattice(size_in: float) -> Dictionary:
	return {
		"inner": CymbalMesh.HOLE_R + 0.006,
		"outer": size_in * IN * 0.5 - 0.007,
		"pitch": LOW_VOLUME_PITCH,
		"radius": LOW_VOLUME_HOLE_D * 0.5,
	}


## True inside a hole of `lat` (the shader's own test, for checks).
static func in_lattice(xz: Vector2, lat: Dictionary) -> bool:
	var pitch: float = lat["pitch"]
	var r := xz.length()
	var k := roundi((r - lat["inner"]) / pitch)
	if k < 0:
		return false
	var rk: float = lat["inner"] + k * pitch
	if rk > lat["outer"] + 1e-9:
		return false
	var n := floori(TAU * rk / pitch)
	if n < 1:
		return false
	var off := 0.5 * (k % 2)
	var j := roundf(atan2(xz.x, xz.y) / TAU * n - off)
	var ac := TAU * (j + off) / n
	return xz.distance_to(Vector2(sin(ac), cos(ac)) * rk) < lat["radius"]


## The look of a standard material, as the holes shader takes it.
static func look_of(m: StandardMaterial3D) -> Dictionary:
	return {
		"albedo": m.albedo_color,
		"metallic": m.metallic,
		"roughness": m.roughness,
		"specular": m.metallic_specular,
		"normal_tex": m.normal_texture if m.normal_enabled else null,
		"normal_scale": m.normal_scale,
		"roughness_tex": m.roughness_texture,
		"anisotropy": m.anisotropy if m.anisotropy_enabled else 0.0,
		"uv1_scale": m.uv1_scale,
	}


## A cymbal surface with `holes` (and the low-volume `lat`, if not empty) cut
## out (`cut`) or painted dark, shaded with `look`. Its mesh needs UV2 = (x, z).
static func material(look: Dictionary, holes: Array[Vector3], lat: Dictionary, cut: bool) -> ShaderMaterial:
	var full: bool = look.get("normal_tex") != null or look.get("roughness_tex") != null or absf(look.get("anisotropy", 0.0)) > 0.0
	var key := "%s|%s|%s|%s|%s" % [_look_key(look), str(holes), str(lat), cut, full]
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	m.shader = _shader(_surface_code(full))
	m.resource_name = "cymbal_holes"
	m.set_meta("cymbal_holes", true)
	m.set_shader_parameter("albedo", look.get("albedo", Color.WHITE))
	m.set_shader_parameter("metallic", look.get("metallic", 1.0))
	m.set_shader_parameter("roughness", look.get("roughness", 0.5))
	m.set_shader_parameter("specular", look.get("specular", 0.5))
	if full:
		var nt: Variant = look.get("normal_tex")
		m.set_shader_parameter("use_normal", nt != null)
		if nt != null:
			m.set_shader_parameter("normal_tex", nt)
		m.set_shader_parameter("normal_scale", look.get("normal_scale", 1.0))
		var rt: Variant = look.get("roughness_tex")
		m.set_shader_parameter("use_roughness_tex", rt != null)
		if rt != null:
			m.set_shader_parameter("roughness_tex", rt)
		m.set_shader_parameter("anisotropy", look.get("anisotropy", 0.0))
	m.set_shader_parameter("uv1_scale", look.get("uv1_scale", Vector3.ONE))
	m.set_shader_parameter("cut", cut)
	m.set_shader_parameter("spot_color", SPOT_COLOR)
	_set_holes(m, holes, lat)
	if _materials.size() >= CACHE_MAX:
		_materials.clear()
	_materials[key] = m
	return m


## A hover or warning tint for a surface made by material(): the same holes
## stay see-through under it.
static func tint(color: Color, holed: ShaderMaterial) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(_TINT)
	m.set_shader_parameter("color", color)
	_copy_holes(m, holed)
	return m


## Highlights.outline for a holed surface: the grown hull keeps the vertex's
## own (x, z) in UV2, so it cuts the holes where they are and doesn't fill them.
static func outline(color: Color, grow: float, holed: ShaderMaterial) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(_OUTLINE)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("grow", grow)
	_copy_holes(m, holed)
	return m


static func _copy_holes(m: ShaderMaterial, holed: ShaderMaterial) -> void:
	for k in ["cut", "holes", "hole_count", "lattice", "use_lattice"]:
		m.set_shader_parameter(k, holed.get_shader_parameter(k))


## Normal detail's painted holes: one dark disc per hole on the top surface
## of `prof` and one under it on the underside, all in one mesh.
static func spots_mesh(prof: PackedVector2Array, holes: Array[Vector3]) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var seg := 16
	# A disc on the top face seen from above, and one on the underside seen
	# from below (Godot's front faces wind clockwise as seen).
	for side in [1.0, -1.0]:
		for h in holes:
			var c := Vector2(h.x, h.y)
			var base := verts.size()
			verts.append(_on_face(prof, c, side))
			norms.append(Vector3.UP * side)
			for k in seg:
				var a := TAU * k / seg
				verts.append(_on_face(prof, c + Vector2(sin(a), cos(a)) * h.z, side))
				norms.append(Vector3.UP * side)
			for k in seg:
				var b := base + 1 + k
				var e := base + 1 + (k + 1) % seg
				idx.append_array([base, e, b] if side > 0.0 else [base, b, e])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	if verts.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## High detail's hole edges: for each hole WALL_MIN_D across or wider, a band
## from the top surface to the underside of `prof`, facing into the hole.
static func walls_mesh(prof: PackedVector2Array, holes: Array[Vector3]) -> ArrayMesh:
	var quads: Array = []
	for h in holes:
		if h.z * 2.0 < WALL_MIN_D - 1e-9:
			continue
		var c := Vector2(h.x, h.y)
		var seg := Detail.segments(24, h.z)
		var tops: Array[Vector3] = []
		var bots: Array[Vector3] = []
		var ins: Array[Vector3] = []
		for k in seg + 1:
			var a := TAU * k / seg
			var dir := Vector2(sin(a), cos(a))
			var p := c + dir * h.z
			var r := p.length()
			tops.append(Vector3(p.x, CymbalMesh.surface_y(prof, r), p.y))
			bots.append(Vector3(p.x, CymbalMesh.underside_y(prof, r), p.y))
			ins.append(Vector3(-dir.x, 0.0, -dir.y))
		for k in seg:
			quads.append([tops[k], tops[k + 1], bots[k + 1], bots[k], ins[k], ins[k + 1], ins[k + 1], ins[k]])
	if quads.is_empty():
		return ArrayMesh.new()
	return MeshKit.quads_mesh(quads)


## The bare low-volume metal, for the edges of its big holes.
static func low_volume_edge() -> StandardMaterial3D:
	if _low_volume_edge == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = LOW_VOLUME_LOOK["albedo"]
		m.metallic = LOW_VOLUME_LOOK["metallic"]
		m.roughness = LOW_VOLUME_LOOK["roughness"]
		_low_volume_edge = m
	return _low_volume_edge


## True when some hole is wide enough to get a wall in High.
static func has_walls(holes: Array[Vector3]) -> bool:
	for h in holes:
		if h.z * 2.0 >= WALL_MIN_D - 1e-9:
			return true
	return false


## A point just off the top face (side 1) or the underside (side -1).
static func _on_face(prof: PackedVector2Array, p: Vector2, side: float) -> Vector3:
	var y := CymbalMesh.surface_y(prof, p.length()) if side > 0.0 else CymbalMesh.underside_y(prof, p.length())
	return Vector3(p.x, y + 0.0005 * side, p.y)


static func _set_holes(m: ShaderMaterial, holes: Array[Vector3], lat: Dictionary) -> void:
	var arr: Array = []
	for h in holes.slice(0, MAX_HOLES):
		arr.append(Vector4(h.x, h.y, h.z, 0.0))
	if arr.is_empty():
		arr.append(Vector4.ZERO)
	m.set_shader_parameter("holes", arr)
	m.set_shader_parameter("hole_count", mini(holes.size(), MAX_HOLES))
	m.set_shader_parameter("use_lattice", not lat.is_empty())
	if not lat.is_empty():
		m.set_shader_parameter("lattice", Vector4(lat["inner"], lat["outer"], lat["pitch"], lat["radius"]))


static func _look_key(look: Dictionary) -> String:
	var parts: Array = []
	for k in ["albedo", "metallic", "roughness", "specular", "normal_tex", "normal_scale", "roughness_tex", "anisotropy", "uv1_scale"]:
		var v: Variant = look.get(k)
		parts.append(str(v.get_instance_id()) if v is Object else str(v))
	return ",".join(parts)


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


## The hole test shared by both shaders: UV2 is the fragment's (x, z) on the cymbal.
const _HOLE_TEST := """
uniform vec4 holes[64];
uniform int hole_count = 0;
uniform vec4 lattice = vec4(0.0);
uniform bool use_lattice = false;
uniform bool cut = true;

bool in_hole(vec2 p) {
	for (int i = 0; i < hole_count; i++) {
		if (distance(p, holes[i].xy) < holes[i].z) {
			return true;
		}
	}
	if (use_lattice) {
		float r = length(p);
		float k = round((r - lattice.x) / lattice.z);
		if (k >= 0.0) {
			float rk = lattice.x + k * lattice.z;
			float n = floor(TAU * rk / lattice.z);
			if (rk <= lattice.y + 1e-6 && n >= 1.0) {
				float off = 0.5 * mod(k, 2.0);
				float j = round(atan(p.x, p.y) / TAU * n - off);
				float ac = TAU * (j + off) / n;
				if (distance(p, rk * vec2(sin(ac), cos(ac))) < lattice.w) {
					return true;
				}
			}
		}
	}
	return false;
}
"""


## A surface shaded like StandardMaterial3D (`full`: with a normal map,
## roughness map and anisotropy, which need the mesh's tangents).
static func _surface_code(full: bool) -> String:
	var code := "shader_type spatial;\n"
	code += "uniform vec4 albedo : source_color = vec4(1.0);\n"
	code += "uniform float metallic = 1.0;\nuniform float roughness = 0.5;\nuniform float specular = 0.5;\n"
	code += "uniform vec3 uv1_scale = vec3(1.0);\nuniform vec4 spot_color : source_color = vec4(0.03, 0.03, 0.03, 1.0);\n"
	if full:
		code += "uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;\n"
		code += "uniform float normal_scale = 1.0;\nuniform bool use_normal = false;\n"
		code += "uniform sampler2D roughness_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;\n"
		code += "uniform bool use_roughness_tex = false;\nuniform float anisotropy = 0.0;\n"
	code += _HOLE_TEST
	code += "void vertex() {\n\tUV = UV * uv1_scale.xy;\n}\n"
	code += "void fragment() {\n"
	code += "\tbool hole = in_hole(UV2);\n"
	code += "\tif (hole && cut) {\n\t\tdiscard;\n\t}\n"
	code += "\tALBEDO = hole ? spot_color.rgb : albedo.rgb;\n"
	code += "\tMETALLIC = hole ? 0.0 : metallic;\n"
	code += "\tSPECULAR = specular;\n"
	if full:
		code += "\tfloat rough = use_roughness_tex ? texture(roughness_tex, UV).r * roughness : roughness;\n"
		code += "\tROUGHNESS = hole ? 0.8 : rough;\n"
		code += "\tif (use_normal) {\n\t\tNORMAL_MAP = texture(normal_tex, UV).rgb;\n\t\tNORMAL_MAP_DEPTH = normal_scale;\n\t}\n"
		code += "\tANISOTROPY = hole ? 0.0 : anisotropy;\n\tANISOTROPY_FLOW = vec2(1.0, 0.0);\n"
	else:
		code += "\tROUGHNESS = hole ? 0.8 : roughness;\n"
	code += "}\n"
	return code


const _OUTLINE := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;
uniform vec4 color : source_color = vec4(1.0, 0.6, 0.15, 1.0);
uniform float grow = 0.004;
""" + _HOLE_TEST + """
void vertex() {
	VERTEX += NORMAL * grow;
}
void fragment() {
	if (cut && in_hole(UV2)) {
		discard;
	}
	ALBEDO = color.rgb;
}
"""


const _TINT := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform vec4 color : source_color = vec4(1.0, 0.1, 0.1, 0.35);
""" + _HOLE_TEST + """
void fragment() {
	if (cut && in_hole(UV2)) {
		discard;
	}
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
"""
