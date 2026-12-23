class_name RoomLooks
## How each room material (AcousticMaterials.MATERIALS) looks on a wall,
## the ceiling or the floor. Normal: a plain colour. High: Pbr's wood, carpet
## and woven cloth where they fit, generated brick and tile patterns, and a
## noise relief with a matching roughness for the rest. High textures are
## mapped by position in metres, so a brick or a tile is its real size on any
## surface. Materials are cached and shared: duplicate() one before changing it.

## Normal colours; High tints the materials that have no pattern of their own.
const COLOURS := {
	"painted_concrete": Color(0.78, 0.78, 0.76),
	"brick": Color(0.55, 0.3, 0.22),
	"plaster": Color(0.9, 0.88, 0.84),
	"plasterboard": Color(0.9, 0.88, 0.84),
	"wood_panel": Color(0.55, 0.38, 0.22),
	"glass": Color(0.75, 0.87, 0.95, 0.35),
	"curtains": Color(0.3, 0.04, 0.05),
	"acoustic_tiles": Color(0.96, 0.96, 0.94),
	"concrete": Color(0.5, 0.5, 0.5),
	"wood_floor": Color(0.55, 0.38, 0.22),
	"tiles": Color(0.8, 0.8, 0.78),
	"carpet": Color(0.22, 0.22, 0.23),
}
const ROUGHNESS := {
	"painted_concrete": 0.75, "brick": 0.9, "plaster": 0.9, "plasterboard": 0.85,
	"wood_panel": 0.6, "glass": 0.05, "curtains": 1.0, "acoustic_tiles": 1.0,
	"concrete": 0.9, "wood_floor": 0.5, "tiles": 0.25, "carpet": 1.0,
}
## High: [normal map, strength, repeats per metre] of the plain materials.
const RELIEF := {
	"painted_concrete": ["orange_peel_normal", 0.5, 6.0],
	"plaster": ["coating_normal", 0.5, 3.0],
	"plasterboard": ["orange_peel_normal", 0.3, 8.0],
	"glass": ["coating_normal", 0.05, 0.5],
	"acoustic_tiles": ["felt_normal", 1.0, 20.0],
	"concrete": ["coating_normal", 0.7, 4.0],
}
## High wood: grain repeats per metre, the floor's in boards about 14 cm wide.
const WOOD_SCALE := Pbr.DECK_SCALE

static var _cache: Dictionary = {}


static func material(id: String, high: bool) -> Material:
	var key := "%s:%s" % [id, "high" if high else "normal"]
	if not _cache.has(key):
		_cache[key] = _high(id) if high else _new(id, COLOURS.get(id, Color(0.6, 0.6, 0.6)))
	return _cache[key]


static func _high(id: String) -> StandardMaterial3D:
	var colour: Color = COLOURS.get(id, Color(0.6, 0.6, 0.6))
	var m: StandardMaterial3D
	match id:
		"carpet":
			return Pbr.surface("carpet", colour)
		"curtains":
			# Pbr's "cloth" is always the stage's black; "binding" is its weave in a colour.
			return Pbr.surface("binding", colour)
		"wood_panel", "wood_floor":
			m = Pbr.surface("wood", colour).duplicate()
			m.roughness = ROUGHNESS[id]
			if id == "wood_floor":
				m.normal_texture = SurfaceMaps.get_map("plank_normal")
				m.normal_scale = 1.0
			_by_position(m, Vector3(WOOD_SCALE, WOOD_SCALE, WOOD_SCALE))
		"brick", "tiles":
			# The pattern carries the colour.
			m = _new(id, Color.WHITE)
			m.albedo_texture = SurfaceMaps.get_map(id + "_albedo")
			m.normal_enabled = true
			m.normal_texture = SurfaceMaps.get_map(id + "_normal")
			m.normal_scale = 1.0
			var repeat := SurfaceMaps.BRICK_REPEAT if id == "brick" else Vector2.ONE * SurfaceMaps.TILES_REPEAT
			_by_position(m, Vector3(1.0 / repeat.x, 1.0 / repeat.y, 1.0 / repeat.x))
		_:
			m = _new(id, colour)
			var r: Array = RELIEF.get(id, RELIEF["plaster"])
			m.normal_enabled = true
			m.normal_texture = SurfaceMaps.get_map(r[0])
			m.normal_scale = r[1]
			_by_position(m, Vector3.ONE * float(r[2]))
	m.resource_name = "room:%s:high" % id
	return m


static func _new(id: String, colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "room:" + id
	m.albedo_color = colour
	m.metallic = 0.0
	m.roughness = ROUGHNESS.get(id, 0.9)
	if colour.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Textures by position (repeats per metre along x, y and z).
static func _by_position(m: StandardMaterial3D, per_metre: Vector3) -> void:
	m.uv1_triplanar = true
	m.uv1_scale = per_metre
