class_name TouchIcons
## Line icons for the touch layouts' buttons, drawn from SVG so they look the
## same on every device. Symbol characters such as 🗑 or ⟲ need fonts that a
## phone may not have, and then show as empty boxes.

const NAMES := ["turn_left", "turn_right", "duplicate", "delete", "undo", "redo"]
## Rasterised at this many px per icon unit, sharp up to a 4× screen.
const RASTER_SCALE := 4.0
## Logical px the icons are shown at.
const SIZE := 22

const _SVG := {
	# An open circle with an arrowhead, turning anticlockwise.
	"turn_left": '<path d="M3 4v6h6"/><path d="M3.6 14.5a8.5 8.5 0 1 0 2.2-8.6L3 10"/>',
	"turn_right": '<g transform="translate(24,0) scale(-1,1)"><path d="M3 4v6h6"/><path d="M3.6 14.5a8.5 8.5 0 1 0 2.2-8.6L3 10"/></g>',
	# Two overlapping squares.
	"duplicate": '<rect x="8.5" y="8.5" width="12" height="12" rx="2"/><path d="M15.5 8.5V5a1.5 1.5 0 0 0-1.5-1.5H5A1.5 1.5 0 0 0 3.5 5v9A1.5 1.5 0 0 0 5 15.5h3.5"/>',
	# A bin with a lid.
	"delete": '<path d="M3.5 6.5h17"/><path d="M9 6.5V4h6v2.5"/><path d="M5.5 6.5l1 14h11l1-14"/><path d="M10 10.5v6M14 10.5v6"/>',
	# A hooked arrow back, and forward.
	"undo": '<path d="M8.5 14l-5-5 5-5"/><path d="M3.5 9h10.5a6 6 0 0 1 0 12H10"/>',
	"redo": '<g transform="translate(24,0) scale(-1,1)"><path d="M8.5 14l-5-5 5-5"/><path d="M3.5 9h10.5a6 6 0 0 1 0 12H10"/></g>',
}

static var _cache := {}


## The icon, or null for an unknown name.
static func texture(icon_name: String) -> Texture2D:
	if _cache.has(icon_name):
		return _cache[icon_name]
	if not _SVG.has(icon_name):
		return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [UiTheme.TEXT.to_html(false), _SVG[icon_name]]
	var img := Image.new()
	if img.load_svg_from_string(svg, RASTER_SCALE) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_cache[icon_name] = tex
	return tex


## Shows the icon on the button in place of its text.
static func apply(b: Button, icon_name: String) -> void:
	b.text = ""
	b.icon = texture(icon_name)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", SIZE)
