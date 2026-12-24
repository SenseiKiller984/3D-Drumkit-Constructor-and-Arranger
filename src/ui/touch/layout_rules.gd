class_name LayoutRules
## Which interface layout a window gets, and the sizes the touch layouts use.
## Sizes are logical pixels (dp): touch mode scales the window's content by
## the screen's density, so 48 here is 48 dp on any phone.

const DESKTOP := "desktop"
const TABLET := "tablet"
const PHONE := "phone"
const LAYOUTS := [DESKTOP, TABLET, PHONE]

## A touch window at least this big gets the tablet layout.
const TABLET_MIN := Vector2(900, 560)
## Smallest side of anything a finger presses.
const TOUCH_TARGET := 48.0
## A tap this close to a piece, marker or ring still hits it.
const FINGER_RADIUS := 24.0
## A finger held still this long is a long-press.
const HOLD_MS := 500
## A finger that moves less than this is still a tap.
const SLOP := 10.0
## A half-open phone panel's share of the screen height.
const PANEL_HALF := 0.45
const SIDE_PANEL_WIDTH := 360.0
const CATALOG_WIDTH := 300.0
const RIGHT_PANEL_WIDTH := 340.0
## The 3D view never renders at more than twice its logical size.
const MAX_RENDER_SCALE := 2.0

const PHONE_TABS := [
	{"id": "parts", "label": "Parts"},
	{"id": "edit", "label": "Edit"},
	{"id": "kit", "label": "Kit"},
	{"id": "tools", "label": "Tools"},
	{"id": "room", "label": "Room"},
	{"id": "tips", "label": "Tips"},
]
const TABLET_TABS := [
	{"id": "edit", "label": "Edit"},
	{"id": "kit", "label": "Kit"},
	{"id": "tools", "label": "Tools"},
	{"id": "room", "label": "Room"},
	{"id": "mics", "label": "Mics"},
	{"id": "tips", "label": "Tips"},
]


## `size` is the window in logical pixels. A known `forced` layout wins.
static func choose(size: Vector2, touch: bool, forced: String = "") -> String:
	if forced in LAYOUTS:
		return forced
	if not touch:
		return DESKTOP
	if size.x >= TABLET_MIN.x and size.y >= TABLET_MIN.y:
		return TABLET
	return PHONE


static func portrait(size: Vector2) -> bool:
	return size.y > size.x


## Physical pixels per logical pixel: the OS's own scale when it gives one,
## else the screen's dpi over 160 (Android's baseline), within [1, 4].
## On Android (`dpi_first`) the dpi comes first: Godot's screen scale there is
## a rounded density bucket, capped so a 760 x 570 window fits (1.894 on a
## 420 dpi phone that needs 2.625), while the dpi is Android's own density.
static func ui_scale(os_scale: float, dpi: int, forced: float = 0.0, dpi_first: bool = false) -> float:
	var s := 1.0
	if forced > 0.0:
		s = forced
	elif dpi_first and dpi > 0:
		s = dpi / 160.0
	elif os_scale > 1.0:
		s = os_scale
	elif dpi > 0:
		s = dpi / 160.0
	return clampf(s, 1.0, 4.0)


## How far the safe area (clear of notches, rounded corners and the gesture
## bar) sits in from each edge of the window, in logical pixels.
static func safe_margins(window: Rect2i, safe: Rect2i, scale: float) -> Dictionary:
	if safe.size.x <= 0 or safe.size.y <= 0:
		return {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var k := maxf(scale, 0.001)
	return {
		"left": maxf(0.0, safe.position.x - window.position.x) / k,
		"top": maxf(0.0, safe.position.y - window.position.y) / k,
		"right": maxf(0.0, window.end.x - safe.end.x) / k,
		"bottom": maxf(0.0, window.end.y - safe.end.y) / k,
	}


## The 3D render scale that makes a viewport of `viewport_px` fill
## `physical_px` screen pixels, within [1, MAX_RENDER_SCALE].
static func render_scale(viewport_px: Vector2i, physical_px: Vector2) -> float:
	return clampf(physical_px.x / maxf(1.0, viewport_px.x), 1.0, MAX_RENDER_SCALE)
