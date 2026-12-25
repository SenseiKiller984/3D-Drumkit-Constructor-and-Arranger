class_name Pbr
## High detail surfaces: each material takes its look from what the part is
## made of (spec §8.4): metals are fully metallic, everything else not at all,
## roughness follows published reference values, and generated maps
## (SurfaceMaps) add grooves, grain, flakes and bumps. Materials are cached
## and shared: duplicate() one before changing it.

const CHROME := Color8(196, 199, 199)
const STEEL := Color8(200, 202, 205)
const POWDER_BLACK := Color8(24, 24, 26)
const BRASS := Color8(228, 192, 124)
const COPPER := Color8(232, 160, 120)
## Bronze per cymbal finish: [colour, roughness, normal map, normal strength, anisotropy, patina].
const CYMBALS := {
	"brilliant": [Color8(234, 192, 124), 0.06, "lathe_normal", 0.25, -0.5, false],
	"traditional": [Color8(214, 168, 104), 0.25, "lathe_normal", 0.6, -0.6, false],
	"raw": [Color8(168, 134, 92), 0.5, "hammer_normal", 0.8, -0.2, true],
	"dark": [Color8(118, 90, 60), 0.42, "hammer_normal", 1.3, -0.2, true],
}
## Repeats per metre for surfaces mapped by position (triplanar).
const PEEL_SCALE := 40.0
const COATING_SCALE := 30.0
const WEAVE_SCALE := 80.0
const FELT_SCALE := 60.0
const CARPET_SCALE := 40.0
const HEXA_SCALE := 16.0  # seven hexagons per repeat: 9 mm hexagons
const CLOTH_SCALE := 200.0
const DECK_SCALE := 0.9
const GONG_DENT_SCALE := 5.0
const GRIP_SCALE := 40.0  # four diamonds per repeat: 6 mm diamonds
const VINYL_SCALE := 120.0
const PAD_RUBBER_SCALE := 160.0
const ROPE_SCALE := 400.0
const GRID_SCALE := 100.0  # two holes each way per repeat: 5 mm holes
const PLEAT_SCALE := 6.7  # one pleat per repeat: 15 cm pleats
const GRASS_SCALE := 0.5  # a 2 m repeat: patches of 30-40 cm, tufts of 4 cm
const TARMAC_SCALE := 4.0  # a 25 cm repeat: 4 mm grit

## Most materials kept at once: every colour tried makes one, so the cache is
## emptied when it fills (pieces built keep theirs).
const CACHE_MAX := 256

static var _cache: Dictionary = {}


static func _put(key: String, m: StandardMaterial3D) -> StandardMaterial3D:
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	_cache[key] = m
	return m


static func drum(finish: String, color: Color) -> StandardMaterial3D:
	var key := "drum:%s:%s" % [finish, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var m := _new(key, color, 0.35)
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.03
	match finish:
		"sparkle":
			m.roughness = 0.3
			m.metallic = 1.0
			m.metallic_texture = SurfaceMaps.get_map("flake_metal")
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.uv1_scale = Vector3(8, 2, 1)
		"wood_natural", "wood_dark", "wood_red":
			var tone := {"wood_natural": Color(0.86, 0.66, 0.42), "wood_dark": Color(0.42, 0.26, 0.15), "wood_red": Color(0.62, 0.25, 0.16)}
			m.albedo_color = tone[finish]
			m.albedo_texture = SurfaceMaps.get_map("wood_albedo")
			_normal(m, "wood_normal", 0.3)
			m.roughness = 0.45 if finish == "wood_dark" else 0.38
		"satin_fade":
			m.albedo_texture = Materials.satin_texture()
			m.roughness = 0.55
			m.clearcoat_enabled = false
		"pearl_white", "pearl_black":
			m.albedo_color = Color(0.95, 0.94, 0.9) if finish == "pearl_white" else Color(0.22, 0.22, 0.24)
			m.albedo_texture = SurfaceMaps.get_map("pearl_albedo")
			m.roughness = 0.2
			m.clearcoat_enabled = false
	_put(key, m)
	return m


static func hardware(finish: String) -> StandardMaterial3D:
	var key := "hardware:" + finish
	if _cache.has(key):
		return _cache[key]
	var m: StandardMaterial3D
	match finish:
		"black":
			# Powder coat is paint, not metal.
			m = _new(key, POWDER_BLACK, 0.45)
			_normal(m, "orange_peel_normal", 0.4)
			_triplanar(m, PEEL_SCALE)
		"brushed":
			m = _brushed(key)
		_:
			m = _new(key, CHROME, 0.05)
			m.metallic = 1.0
	_put(key, m)
	return m


## Threaded steel (tension rods, spindles, coiled snare wires) in a hardware
## finish. Its threads run across v, so use it on MeshKit.rod_mesh parts.
static func threaded(finish: String) -> StandardMaterial3D:
	var key := "threaded:" + finish
	if _cache.has(key):
		return _cache[key]
	var m: StandardMaterial3D
	match finish:
		"black":
			m = _new(key, POWDER_BLACK, 0.45)
		"brushed":
			m = _new(key, STEEL, 0.3)
			m.metallic = 1.0
		_:
			m = _new(key, CHROME, 0.12)
			m.metallic = 1.0
	_normal(m, "thread_normal", 1.0)
	_put(key, m)
	return m


static func cymbal(finish: String, lathed := true) -> StandardMaterial3D:
	var key := "cymbal:" + finish + ("" if lathed else ":unlathed")
	if _cache.has(key):
		return _cache[key]
	var v: Array = CYMBALS.get(finish, CYMBALS["traditional"])
	var m := _new(key, v[0], v[1])
	m.metallic = 1.0
	if not lathed:
		# Hammered only, as the raw finish is, without its brushed shine.
		_normal(m, "hammer_normal", CYMBALS["raw"][3])
		if v[5]:
			m.roughness_texture = SurfaceMaps.get_map("patina_roughness")
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		_put(key, m)
		return m
	_normal(m, v[2], v[3])
	# The lathe tangent runs around the cymbal: a negative anisotropy stretches
	# the shine across the grooves, from bell to edge.
	m.anisotropy_enabled = true
	m.anisotropy = v[4]
	if v[2] == "lathe_normal":
		# The lathe map is 128 × 512 for a 10 cm repeat across the grooves;
		# around ("metres" UVs, 10 cm a repeat) it repeats 4× to keep texels square.
		m.uv1_scale = Vector3(4, 1, 1)
	if v[5]:
		m.roughness_texture = SurfaceMaps.get_map("patina_roughness")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	_put(key, m)
	return m


## A hammered gong in a cymbal finish's bronze: dents mapped by position, so
## they are the same size on every gong.
static func gong(finish: String) -> StandardMaterial3D:
	var key := "gong:" + finish
	if _cache.has(key):
		return _cache[key]
	var v: Array = CYMBALS.get(finish, CYMBALS["traditional"])
	var m := _new(key, v[0], v[1])
	m.metallic = 1.0
	_normal(m, "hammer_normal", 0.9)
	_triplanar(m, GONG_DENT_SCALE)
	if v[5]:
		m.roughness_texture = SurfaceMaps.get_map("patina_roughness")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	_put(key, m)
	return m


static func head(kind: String) -> StandardMaterial3D:
	var key := "head:" + kind
	if _cache.has(key):
		return _cache[key]
	var m: StandardMaterial3D
	match kind:
		"clear":
			m = _new(key, Color(0.82, 0.82, 0.78, 0.5), 0.08)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"black":
			m = _new(key, Color8(16, 16, 17), 0.6)
			_normal(m, "coating_normal", 0.5)
			_triplanar(m, COATING_SCALE)
		"mesh":
			m = _new(key, Color(0.2, 0.2, 0.22), 0.9)
			_normal(m, "weave_normal", 1.0)
			_triplanar(m, WEAVE_SCALE)
		"kevlar":
			# White Kevlar: the woven fibre shows through the coating.
			m = _new(key, Color8(240, 238, 230), 0.75)
			_normal(m, "weave_normal", 0.6)
			_triplanar(m, WEAVE_SCALE)
		"skin":
			# Natural skin: the coating's fine grain, stronger, on a warm hide.
			m = _new(key, Color8(222, 200, 160), 0.8)
			_normal(m, "coating_normal", 0.9)
			_triplanar(m, COATING_SCALE)
		_:
			m = _new(key, Color8(238, 236, 226), 0.8)
			_normal(m, "coating_normal", 0.5)
			_triplanar(m, COATING_SCALE)
	_put(key, m)
	return m


static func plastic(color: Color, roughness: float = 0.5) -> StandardMaterial3D:
	var key := "plastic:%s:%.3f" % [color.to_html(), roughness]
	if not _cache.has(key):
		_put(key, _new(key, color, roughness))
	return _cache[key]


## Felt, red by default (cymbal felts); beaters use a cream one.
static func felt(color := Color(0.55, 0.12, 0.1)) -> StandardMaterial3D:
	var key := "felt" if color == Color(0.55, 0.12, 0.1) else "felt:" + color.to_html()
	if not _cache.has(key):
		var m := _new(key, color, 1.0)
		_normal(m, "felt_normal", 1.0)
		_triplanar(m, FELT_SCALE)
		_put(key, m)
	return _cache[key]


static func rubber() -> StandardMaterial3D:
	if not _cache.has("rubber"):
		_put("rubber", _new("rubber", Color8(8, 8, 8), 0.85))
	return _cache["rubber"]


## Other surfaces: "shell_interior", "brass", "copper", "aluminium", "acrylic",
## "carpet", "deck", "cloth", "grip" (a pedal footboard's raised diamonds on
## cast aluminium), "vinyl" (seat covers), "wood" (varnished), "pad_rubber"
## (an electronic pad's stippled playing rubber), "rope" (braided cord),
## "screen" (a lit display behind glass), "led" (a lit indicator),
## "binding" (a rug's edge tape), "phenolic" (a deck's dark film top with
## its raised hexagon pattern), "black_paint" (a deck's matte, gritty paint),
## "windwall" (a scrim's see-through knitted mesh), "drape" (heavy cloth
## hanging in pleats), "grass" (a mown field), "tarmac" (the pad under an
## outdoor stage), "painted". `color` tints acrylic, carpet, vinyl, wood,
## rope, binding, LEDs, windwall, drapes and paint.
static func surface(kind: String, color := Color.WHITE) -> StandardMaterial3D:
	var key := "surface:%s:%s" % [kind, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var m: StandardMaterial3D
	match kind:
		"shell_interior":
			m = _new(key, Color8(214, 180, 140), 0.7)
			m.albedo_texture = SurfaceMaps.get_map("wood_albedo")
			_normal(m, "wood_normal", 0.5)
		"brass":
			m = _new(key, BRASS, 0.2)
			m.metallic = 1.0
		"copper":
			m = _new(key, COPPER, 0.25)
			m.metallic = 1.0
		"aluminium":
			m = _brushed(key)
		"acrylic":
			m = _new(key, Color(color.r, color.g, color.b, 0.45), 0.05)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"carpet":
			m = _new(key, color, 1.0)
			_normal(m, "carpet_normal", 1.0)
			_triplanar(m, CARPET_SCALE)
		"deck":
			m = _new(key, Color8(82, 64, 51), 0.5)
			m.albedo_texture = SurfaceMaps.get_map("wood_albedo")
			_normal(m, "plank_normal", 1.0)
			_triplanar(m, DECK_SCALE)
		"cloth":
			m = _new(key, Color8(5, 5, 6), 0.95)
			_normal(m, "cloth_normal", 0.6)
			_triplanar(m, CLOTH_SCALE)
		"grip":
			m = _new(key, STEEL, 0.35)
			m.metallic = 1.0
			_normal(m, "grip_normal", 1.0)
			_triplanar(m, GRIP_SCALE)
		"vinyl":
			# Seat vinyl: a fine pebbled grain on a semi-matte black.
			m = _new(key, color, 0.55)
			_normal(m, "orange_peel_normal", 0.5)
			_triplanar(m, VINYL_SCALE)
		"wood":
			m = _new(key, color, 0.45)
			m.albedo_texture = SurfaceMaps.get_map("wood_albedo")
			_normal(m, "wood_normal", 0.4)
		"pad_rubber":
			m = _new(key, Color8(34, 34, 36), 0.9)
			_normal(m, "orange_peel_normal", 0.8)
			_triplanar(m, PAD_RUBBER_SCALE)
		"rope":
			m = _new(key, color, 0.95)
			_normal(m, "cloth_normal", 1.0)
			_triplanar(m, ROPE_SCALE)
		"screen":
			# Glossy glass over a dim lit panel.
			m = _new(key, Color8(6, 10, 14), 0.06)
			m.emission_enabled = true
			m.emission = Color(0.12, 0.42, 0.62)
			m.emission_energy_multiplier = 0.7
		"led":
			m = _new(key, color, 0.3)
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = 1.5
		"binding":
			m = _new(key, color, 0.92)
			_normal(m, "cloth_normal", 0.8)
			_triplanar(m, CLOTH_SCALE)
		"phenolic":
			# Phenolic film on birch: dark brown, a little glossy, with raised
			# hexagons for grip.
			m = _new(key, Color8(64, 44, 33), 0.5)
			_normal(m, "hexa_normal", 1.0)
			_triplanar(m, HEXA_SCALE)
		"black_paint":
			# Stage paint: matte black with a fine grit in it.
			m = _new(key, Color8(20, 20, 21), 0.75)
			_normal(m, "orange_peel_normal", 0.7)
			_triplanar(m, PEEL_SCALE)
		"windwall":
			# A scrim's knitted mesh: see-through, in a fine square grid.
			m = _new(key, Color(color, 0.55), 0.8)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_normal(m, "grid_normal", 0.8)
			_triplanar(m, GRID_SCALE)
		"drape":
			# Heavy stage cloth: matte, hanging in deep pleats.
			m = _new(key, color, 0.95)
			_normal(m, "pleat_normal", 1.0)
			_triplanar(m, PLEAT_SCALE)
		"grass":
			# Mown grass: matte, in mottled patches of green, with fine tufts.
			m = _new(key, Color8(52, 80, 30), 0.95)
			m.albedo_texture = SurfaceMaps.get_map("patina_roughness")
			_normal(m, "felt_normal", 1.0)
			_triplanar(m, GRASS_SCALE)
		"tarmac":
			# Asphalt: dark and rough, with a fine grit and worn patches.
			m = _new(key, Color8(46, 46, 48), 0.85)
			m.albedo_texture = SurfaceMaps.get_map("patina_roughness")
			_normal(m, "coating_normal", 1.0)
			_triplanar(m, TARMAC_SCALE)
		_:  # "painted"
			m = _new(key, color, 0.45)
	_put(key, m)
	return m


static func _new(key: String, color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = key
	m.albedo_color = color
	m.metallic = 0.0
	m.roughness = roughness
	return m


## Brushed steel or aluminium: streaks along the part, shine stretched around it.
static func _brushed(key: String) -> StandardMaterial3D:
	var m := _new(key, STEEL, 0.3)
	m.metallic = 1.0
	_normal(m, "brushed_normal", 0.6)
	m.anisotropy_enabled = true
	m.anisotropy = 0.7
	return m


static func _normal(m: StandardMaterial3D, map_name: String, strength: float) -> void:
	m.normal_enabled = true
	m.normal_texture = SurfaceMaps.get_map(map_name)
	m.normal_scale = strength


## Maps the textures by position (repeats per metre), so a bump has the same
## size on every part whatever its UVs.
static func _triplanar(m: StandardMaterial3D, per_metre: float) -> void:
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * per_metre
