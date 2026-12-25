class_name SurfaceMaps
## Texture maps the app generates for High detail surfaces: bumps (as normal
## maps), grain and flake colours, patina roughness. Each is made once per
## session, with the engine's own noise and normal-map conversion, and shared.
## Patterns that only change one way (lathe grooves, brushing, threads) are
## narrow images that repeat along the other way.

const NAMES := ["lathe_normal", "hammer_normal", "brushed_normal", "orange_peel_normal", "coating_normal", "felt_normal", "carpet_normal", "wood_albedo", "wood_normal", "pearl_albedo", "flake_metal", "patina_roughness", "grip_normal", "weave_normal", "thread_normal", "plank_normal", "cloth_normal", "brick_albedo", "brick_normal", "tiles_albedo", "tiles_normal", "hexa_normal", "grid_normal", "pleat_normal"]
const MAX_SIZE := 512
## Metres (across, up) one brick map covers: four 225 × 75 mm bricks with
## their mortar across, eight courses up, in running bond.
const BRICK_REPEAT := Vector2(0.9, 0.6)
## Metres one tile map covers each way: two 30 cm tiles.
const TILES_REPEAT := 0.6

static var _maps: Dictionary = {}


## The named map, made the first time it is asked for.
static func get_map(map_name: String) -> Texture2D:
	if not _maps.has(map_name):
		var img := _make(map_name)
		if img == null:
			return null
		img.generate_mipmaps()
		_maps[map_name] = ImageTexture.create_from_image(img)
	return _maps[map_name]


static func generate_all() -> void:
	for n in NAMES:
		get_map(n)


static func is_ready() -> bool:
	for n in NAMES:
		if not _maps.has(n):
			return false
	return true


static func clear_cache() -> void:
	_maps.clear()


static func _make(map_name: String) -> Image:
	match map_name:
		"lathe_normal":
			# Fine turning grooves across v (one 10 cm repeat holds ~170) over
			# faint hammer dents: a lathed, hammered cymbal.
			var grooves := _stripes(128, 512, 170.0, 0.35, 23, false)
			return _to_normal(_mix(grooves, _noise(FastNoiseLite.TYPE_CELLULAR, 128, 512, 0.03, 1, 5), 0.25), 3.0)
		"hammer_normal":
			return _to_normal(_noise(FastNoiseLite.TYPE_CELLULAR, 256, 256, 0.035, 1, 5), 4.0)
		"brushed_normal":
			return _to_normal(_stripes(512, 4, 0.0, 1.0, 31, true), 1.5)
		"orange_peel_normal":
			return _to_normal(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 256, 256, 0.06, 2, 9), 1.2)
		"coating_normal":
			return _to_normal(_noise(FastNoiseLite.TYPE_VALUE_CUBIC, 256, 256, 0.25, 2, 13), 1.0)
		"felt_normal":
			return _to_normal(_noise(FastNoiseLite.TYPE_SIMPLEX, 256, 256, 0.18, 4, 17), 2.5)
		"carpet_normal":
			return _to_normal(_noise(FastNoiseLite.TYPE_CELLULAR, 256, 256, 0.2, 1, 19), 3.0)
		"wood_albedo":
			return _levels(_wood_height(), 0.55, 1.0)
		"wood_normal":
			return _to_normal(_wood_height(), 1.5)
		"pearl_albedo":
			var n := FastNoiseLite.new()
			n.noise_type = FastNoiseLite.TYPE_PERLIN
			n.frequency = 0.012
			n.seed = 7
			n.domain_warp_enabled = true
			n.domain_warp_amplitude = 40.0
			return _levels(n.get_seamless_image(256, 256), 0.72, 1.0)
		"flake_metal":
			var f := FastNoiseLite.new()
			f.noise_type = FastNoiseLite.TYPE_CELLULAR
			f.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
			f.frequency = 0.3
			f.seed = 29
			var img := f.get_seamless_image(256, 256)
			img.adjust_bcs(0.75, 4.0, 1.0)  # most cells clip to 0 (binder), some to 1 (flakes)
			return img
		"patina_roughness":
			# Multiplies the finish's roughness: patches of slightly smoother wear.
			return _levels(_noise(FastNoiseLite.TYPE_PERLIN, 256, 256, 0.02, 3, 37), 0.7, 1.0)
		"grip_normal":
			return _to_normal(_pattern(64, 64, func(x: int, y: int) -> float:
				var a := absf(fposmod(x + y, 16.0) - 8.0) / 8.0
				var b := absf(fposmod(x - y, 16.0) - 8.0) / 8.0
				return minf(a, b)), 2.0)
		"weave_normal":
			return _to_normal(_pattern(64, 64, func(x: int, y: int) -> float:
				var over := ((x / 8) + (y / 8)) % 2 == 0
				var t := float(y % 8) / 8.0 if over else float(x % 8) / 8.0
				return 0.5 + 0.5 * sin(t * PI)), 2.0)
		"thread_normal":
			# Eight threads per repeat along v: a sawtooth ridge profile.
			return _to_normal(_pattern(4, 64, func(_x: int, y: int) -> float:
				return absf(fposmod(float(y), 8.0) - 4.0) / 4.0), 2.5)
		"plank_normal":
			return _to_normal(_planks(), 2.0)
		"cloth_normal":
			return _to_normal(_pattern(64, 64, func(x: int, y: int) -> float:
				return 0.5 + 0.25 * sin(x * PI * 0.5) + 0.25 * sin(y * PI * 0.5)), 1.0)
		"brick_albedo":
			# Each brick its own tone of the brick colour, in pale mortar, with
			# a faint speckle across both.
			var rng := RandomNumberGenerator.new()
			rng.seed = 41
			var tones := []
			for i in 32:
				var k := rng.randf_range(0.8, 1.12)
				tones.append(Color(0.55 * k * rng.randf_range(0.95, 1.05), 0.3 * k, 0.22 * k * rng.randf_range(0.9, 1.1)))
			return _speckle(_faces(_bricks(), Color(0.62, 0.6, 0.56), tones), _noise(FastNoiseLite.TYPE_SIMPLEX, 256, 256, 0.12, 3, 43), 0.25)
		"brick_normal":
			# Brick faces stand out of the mortar, a little rough.
			return _to_normal(_mix(_faces(_bricks(), Color.BLACK, [Color.WHITE], Image.FORMAT_L8), _noise(FastNoiseLite.TYPE_SIMPLEX, 256, 256, 0.12, 3, 43), 0.15), 2.0)
		"tiles_albedo":
			var rng := RandomNumberGenerator.new()
			rng.seed = 47
			var tones := []
			for i in 4:
				var k := rng.randf_range(0.97, 1.03)
				tones.append(Color(0.8 * k, 0.8 * k, 0.78 * k))
			return _speckle(_faces(_tiles(), Color(0.55, 0.55, 0.53), tones), _noise(FastNoiseLite.TYPE_SIMPLEX, 256, 256, 0.05, 2, 53), 0.06)
		"tiles_normal":
			# Glazed tiles flat, the grout lines sunk between them.
			return _to_normal(_faces(_tiles(), Color.BLACK, [Color.WHITE], Image.FORMAT_L8), 1.5)
		"hexa_normal":
			# A phenolic deck top's grip: raised hexagons with fine grooves between.
			return _to_normal(_hexagons(), 2.0)
		"grid_normal":
			# A windwall's knitted mesh: raised threads in a square grid, two
			# holes each way per repeat.
			return _to_normal(_pattern(16, 16, func(x: int, y: int) -> float:
				return 1.0 if x % 8 < 2 or y % 8 < 2 else 0.0), 1.5)
		"pleat_normal":
			# A drape's pleats: one soft fold per repeat across x, hanging
			# straight down.
			return _to_normal(_pattern(64, 4, func(x: int, _y: int) -> float:
				return 0.5 + 0.5 * sin(TAU * x / 64.0)), 4.0)
	return null


## Seamless noise heights, 0…1.
static func _noise(type: int, w: int, h: int, freq: float, octaves: int, seed_: int) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.frequency = freq
	n.fractal_octaves = octaves
	if octaves <= 1:
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.seed = seed_
	return n.get_seamless_image(w, h)


## Parallel ridges: `count` sine ridges per repeat plus random depth (`jitter`).
## `across_x` makes them vary along x (streaks run along y).
static func _stripes(w: int, h: int, count: float, jitter: float, seed_: int, across_x: bool) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var length := w if across_x else h
	var line := PackedFloat32Array()
	line.resize(length)
	var walk := 0.5
	for i in length:
		walk = lerpf(walk, rng.randf(), 0.35)
		var ridge := 0.5 + 0.5 * sin(TAU * count * float(i) / length) if count > 0.0 else 0.5
		line[i] = clampf(lerpf(ridge, walk, jitter), 0.0, 1.0)
	var img := Image.create(w if across_x else 1, 1 if across_x else h, false, Image.FORMAT_L8)
	for i in length:
		var c := Color(line[i], line[i], line[i])
		if across_x:
			img.set_pixel(i, 0, c)
		else:
			img.set_pixel(0, i, c)
	img.resize(w, h, Image.INTERPOLATE_NEAREST)
	return img


## Heights of `a` and `b` (same size, L8) mixed, with weight `wb` on `b`.
static func _mix(a: Image, b: Image, wb: float) -> Image:
	var da := a.get_data()
	var db := b.get_data()
	var k := int(wb * 256.0)
	for i in da.size():
		da[i] = (da[i] * (256 - k) + db[i] * k) >> 8
	return Image.create_from_data(a.get_width(), a.get_height(), false, Image.FORMAT_L8, da)


## Small hand-made patterns (≤ 64 px), heights from `f(x, y)`.
static func _pattern(w: int, h: int, f: Callable) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_L8)
	for y in h:
		for x in w:
			var v: float = f.call(x, y)
			img.set_pixel(x, y, Color(v, v, v))
	return img


## Grain stretched along y (vertical veneer grain on a shell).
static func _wood_height() -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_PERLIN
	n.frequency = 0.09
	n.fractal_octaves = 3
	n.seed = 3
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 6.0
	var img := n.get_seamless_image(256, 32)
	img.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	return img


## Deck planks running along y (with the grain): seams every 32 px across x,
## staggered end joints, faint grain.
static func _planks() -> Image:
	var img := _levels(_wood_height(), 0.4, 0.6)
	for col in 8:
		img.fill_rect(Rect2i(col * 32, 0, 2, 256), Color(0, 0, 0))
		img.fill_rect(Rect2i(col * 32, (col * 97) % 256, 32, 2), Color(0, 0, 0))
	return img


## Hexagons seven across and eight rows up a 64 px map, the rows staggered
## half a hexagon (1 % taller than regular, so the map repeats): each pixel's
## height rises from 0 where two lattice points are equally near (a groove
## between hexagons) to 1 two pixels in.
static func _hexagons() -> Image:
	var dx := 64.0 / 7.0
	var dy := 64.0 / 8.0
	return _pattern(64, 64, func(x: int, y: int) -> float:
		var p := Vector2(x + 0.5, y + 0.5)
		var d1 := INF
		var d2 := INF
		var r0 := floori(p.y / dy)
		for r in range(r0 - 1, r0 + 2):
			var shift := dx * 0.5 if posmod(r, 2) == 1 else 0.0
			var c0 := floori((p.x - shift) / dx)
			for c in range(c0 - 1, c0 + 2):
				var d := p.distance_to(Vector2(c * dx + shift, r * dy))
				if d < d1:
					d2 = d1
					d1 = d
				elif d < d2:
					d2 = d
		return clampf((d2 - d1) * 0.5, 0.0, 1.0))


## The brick faces of a 256 px brick map (BRICK_REPEAT), each [rect, brick].
## A brick split by the map's edge has the same number on both sides, so the
## map repeats seamlessly. Mortar: 3 px between bricks, 4 px between courses.
static func _bricks() -> Array:
	var out := []
	for row in 8:
		var shift := 32 if row % 2 == 1 else 0
		for col in 5:
			var x0 := col * 64 - shift
			out.append([Rect2i(x0 + 2, row * 32 + 2, 61, 28), row * 4 + col % 4])
	return out


## The tile faces of a 256 px tile map (TILES_REPEAT), each [rect, tile],
## with 2 px of grout between them.
static func _tiles() -> Array:
	var out := []
	for row in 2:
		for col in 2:
			out.append([Rect2i(col * 128 + 1, row * 128 + 1, 126, 126), row * 2 + col])
	return out


## A 256 px map of `faces` ([rect, n]) in colour n of `colours` (taken
## round), on `ground`: RGB, or heights in L8.
static func _faces(faces: Array, ground: Color, colours: Array, format := Image.FORMAT_RGB8) -> Image:
	var img := Image.create(256, 256, false, format)
	img.fill(ground)
	for f in faces:
		img.fill_rect(f[0], colours[f[1] % colours.size()])
	return img


## `img` (RGB8) darkened where `noise` (L8, the same size) is low, by up to
## `depth`.
static func _speckle(img: Image, noise: Image, depth: float) -> Image:
	var d := img.get_data()
	var n := noise.get_data()
	var lo := int((1.0 - depth) * 256.0)
	var span := 256 - lo
	for i in n.size():
		var k := lo + ((n[i] * span) >> 8)
		var j := i * 3
		d[j] = (d[j] * k) >> 8
		d[j + 1] = (d[j + 1] * k) >> 8
		d[j + 2] = (d[j + 2] * k) >> 8
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, d)


## Values remapped from 0…1 to lo…hi (lo < 0.5 or hi > 0.5), in place.
## Image.adjust_bcs computes 0.5 + (v·b − 0.5)·c with no clamp in between,
## so a negative contrast lifts the floor above mid-grey.
static func _levels(img: Image, lo: float, hi: float) -> Image:
	var c := 1.0 - 2.0 * lo
	if absf(c) < 1e-3:
		c = 1e-3
	img.adjust_bcs((hi - lo) / c, c, 1.0)
	return img


## Heights (red channel, 0…1) to a tangent-space normal map; wraps at the edges.
static func _to_normal(height: Image, strength: float) -> Image:
	var img := height.duplicate() as Image
	img.bump_map_to_normal_map(strength)
	return img
