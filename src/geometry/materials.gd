class_name Materials
## Material factory. In Normal detail every call returns a new material
## (generated textures are cached); in High detail it hands out the shared,
## physically based materials of Pbr, which callers must duplicate() to change.

const DRUM_FINISHES := [["lacquer", "Lacquer"], ["sparkle", "Sparkle"], ["wood_natural", "Natural wood"], ["wood_dark", "Dark wood"], ["wood_red", "Mahogany"], ["satin_fade", "Satin fade"], ["pearl_white", "White pearl"], ["pearl_black", "Black pearl"]]
const HARDWARE_FINISHES := [["chrome", "Chrome"], ["black", "Black"], ["brushed", "Brushed"]]
const CYMBAL_FINISHES := [["traditional", "Traditional"], ["brilliant", "Brilliant"], ["raw", "Raw"], ["dark", "Dark"]]
const BRONZE := Color(0.80, 0.60, 0.33)

static var _textures: Dictionary = {}


static func drum(finish: String, color: Color) -> StandardMaterial3D:
	if Detail.high():
		return Pbr.drum(finish, color)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.18
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.06
	match finish:
		"sparkle":
			m.albedo_texture = _texture("sparkle")
			m.metallic = 0.65
			m.roughness = 0.32
			m.metallic_texture = _texture("sparkle")
		"wood_natural":
			m.albedo_texture = _texture("wood")
			m.albedo_color = Color(0.86, 0.66, 0.42)
			m.roughness = 0.35
		"wood_dark":
			m.albedo_texture = _texture("wood")
			m.albedo_color = Color(0.42, 0.26, 0.15)
			m.roughness = 0.35
		"wood_red":
			m.albedo_texture = _texture("wood")
			m.albedo_color = Color(0.62, 0.25, 0.16)
			m.roughness = 0.35
		"satin_fade":
			m.albedo_texture = satin_texture()
			m.roughness = 0.55
			m.clearcoat_enabled = false
		"pearl_white":
			m.albedo_texture = _texture("pearl")
			m.albedo_color = Color(0.95, 0.94, 0.9)
			m.roughness = 0.22
		"pearl_black":
			m.albedo_texture = _texture("pearl")
			m.albedo_color = Color(0.22, 0.22, 0.24)
			m.roughness = 0.22
	return m


static func hardware(finish: String) -> StandardMaterial3D:
	if Detail.high():
		return Pbr.hardware(finish)
	var m := StandardMaterial3D.new()
	match finish:
		"black":
			m.albedo_color = Color(0.04, 0.04, 0.045)
			m.metallic = 0.6
			m.roughness = 0.32
		"brushed":
			m.albedo_color = Color(0.72, 0.72, 0.74)
			m.metallic = 1.0
			m.roughness = 0.38
		_:
			m.albedo_color = Color(0.92, 0.92, 0.94)
			m.metallic = 1.0
			m.roughness = 0.08
	return m


## Cymbal bronze in a finish; `lathed` false leaves out the lathe grooves (a
## Zil-Bel's plain, hammered surface).
static func cymbal(finish: String, lathed := true) -> StandardMaterial3D:
	if Detail.high():
		return Pbr.cymbal(finish, lathed)
	var m := StandardMaterial3D.new()
	if lathed:
		m.albedo_texture = _texture("lathe")
	m.metallic = 0.8
	m.albedo_color = BRONZE
	m.roughness = 0.3
	match finish:
		"brilliant":
			m.albedo_color = Color(0.92, 0.72, 0.40)
			m.roughness = 0.1
		"raw":
			m.albedo_color = Color(0.58, 0.47, 0.32)
			m.roughness = 0.55
		"dark":
			m.albedo_color = Color(0.36, 0.27, 0.17)
			m.roughness = 0.48
	return m


static func head(kind: String) -> StandardMaterial3D:
	if Detail.high():
		return Pbr.head(kind)
	var m := StandardMaterial3D.new()
	match kind:
		"clear":
			m.albedo_color = Color(0.82, 0.82, 0.78, 0.55)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.15
		"black":
			m.albedo_color = Color(0.05, 0.05, 0.05)
			m.roughness = 0.45
		"mesh":
			m.albedo_texture = _texture("mesh")
			m.albedo_color = Color(0.2, 0.2, 0.22)
			m.roughness = 0.9
			m.uv1_scale = Vector3(6, 6, 1)
		"kevlar":
			# A marching snare's white Kevlar batter: plain off-white in Normal.
			m.albedo_color = Color8(240, 238, 230)
			m.roughness = 0.7
		"skin":
			# A natural calf or goat skin: warm, matte and opaque.
			m.albedo_color = Color8(222, 200, 160)
			m.roughness = 0.85
		_:
			m.albedo_color = Color(0.93, 0.92, 0.87)
			m.roughness = 0.85
	return m


static func plastic(color: Color, roughness: float = 0.5) -> StandardMaterial3D:
	if Detail.high():
		return Pbr.plastic(color, roughness)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


static func felt() -> StandardMaterial3D:
	if Detail.high():
		return Pbr.felt()
	return plastic(Color(0.55, 0.12, 0.1), 1.0)


static func rubber() -> StandardMaterial3D:
	if Detail.high():
		return Pbr.rubber()
	return plastic(Color(0.03, 0.03, 0.03), 0.9)


## Satin fade: dark at the bottom edge to the colour at the top.
static func satin_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.05, 0.05))
	g.set_color(1, Color.WHITE)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 1)
	gt.fill_to = Vector2(0, 0)
	gt.width = 8
	gt.height = 64
	return gt


static func _texture(kind: String) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var img: Image
	match kind:
		"wood":
			img = _wood_image()
		"sparkle":
			img = _noise_image(FastNoiseLite.TYPE_CELLULAR, 0.35, 128, 0.35, 1.0)
		"pearl":
			img = _noise_image(FastNoiseLite.TYPE_PERLIN, 0.02, 256, 0.75, 1.0, true)
		"lathe":
			img = _lathe_image()
		"mesh":
			img = _mesh_image()
	var tex := ImageTexture.create_from_image(img)
	_textures[kind] = tex
	return tex


static func _noise_image(type: int, freq: float, size: int, lo: float, hi: float, warp: bool = false) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.frequency = freq
	n.seed = 7
	if warp:
		n.domain_warp_enabled = true
		n.domain_warp_amplitude = 40.0
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := lerpf(lo, hi, clampf(n.get_noise_2d(x, y) * 0.5 + 0.5, 0.0, 1.0))
			img.set_pixel(x, y, Color(v, v, v))
	return img


static func _wood_image() -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_PERLIN
	n.frequency = 0.03
	n.fractal_octaves = 3
	n.seed = 3
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var g := n.get_noise_2d(x * 0.4, y * 0.04) * 2.5
			var band := 0.5 + 0.5 * sin((float(x) * 0.09 + g) * PI)
			var v := lerpf(0.62, 1.0, band)
			img.set_pixel(x, y, Color(v, v * 0.97, v * 0.93))
	return img


static func _lathe_image() -> Image:
	var n := FastNoiseLite.new()
	n.frequency = 0.08
	n.seed = 11
	var h := 512
	var img := Image.create(4, h, false, Image.FORMAT_RGB8)
	for y in h:
		var t := float(y) / h
		var v := 0.9 + 0.05 * sin(t * 260.0) + 0.05 * n.get_noise_1d(y)
		for x in 4:
			img.set_pixel(x, y, Color(v, v, v))
	return img


static func _mesh_image() -> Image:
	var img := Image.create(16, 16, false, Image.FORMAT_RGB8)
	for y in 16:
		for x in 16:
			var on := (x % 4 == 0) or (y % 4 == 0)
			var v := 0.55 if on else 1.0
			img.set_pixel(x, y, Color(v, v, v))
	return img
