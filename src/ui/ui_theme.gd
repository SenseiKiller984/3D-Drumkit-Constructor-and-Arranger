class_name UiTheme
## The app's look: dark graphite panels, one warm accent, 14 px text, clear
## hover and focus states. Everything is built in code (no image assets).

const BG := Color("17191c")
const PANEL := Color("23262a")
const PANEL_2 := Color("2d3136")
const PANEL_3 := Color("3a3f46")
const BORDER := Color("3f444b")
const TEXT := Color("e8e5df")
const TEXT_DIM := Color("9ba1a8")
const ACCENT := Color("e8953a")
const ACCENT_DARK := Color("6e4520")
const WARN := Color("f0645a")
const FONT_SIZE := 14
const RADIUS := 4


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	_panels(t)
	_labels(t)
	_buttons(t)
	_inputs(t)
	_sliders(t)
	_popups(t)
	_scrollbars(t)
	return t


## Font size of the touch theme.
const TOUCH_FONT_SIZE := 16
## Controls a finger presses, whose boxes grow to a full touch target.
const _TOUCH_TYPES := ["Button", "MenuButton", "OptionButton", "ColorPickerButton", "CheckBox", "CheckButton", "LineEdit", "FlaggedEdit", "FlatRow", "WarnButton", "HeaderRow"]


## The desktop theme sized for fingers (Android, or --touch): a larger font,
## and every control a finger presses at least LayoutRules.TOUCH_TARGET tall,
## with menu and list rows to match. Colours and variations are unchanged.
static func build_touch() -> Theme:
	var t := build()
	t.default_font_size = TOUCH_FONT_SIZE
	var line := ceilf(TOUCH_FONT_SIZE * 1.4)
	var pad := ceilf((LayoutRules.TOUCH_TARGET - line) / 2.0)
	var done := {}
	for type in _TOUCH_TYPES:
		for name_ in t.get_stylebox_list(type):
			var sb := t.get_stylebox(name_, type)
			if sb == null or done.has(sb):
				continue
			done[sb] = true
			sb.content_margin_top = maxf(sb.content_margin_top, pad)
			sb.content_margin_bottom = maxf(sb.content_margin_bottom, pad)
			sb.content_margin_left = maxf(sb.content_margin_left, 10.0)
			sb.content_margin_right = maxf(sb.content_margin_right, 10.0)
	# A bottom tab bar shares a phone's width six ways: slim sides, so
	# "Parts" and "Room" fit 360 dp without cutting short.
	t.set_type_variation("TabButton", "Button")
	for name_ in t.get_stylebox_list("Button"):
		var tab := t.get_stylebox(name_, "Button").duplicate() as StyleBox
		tab.content_margin_left = 2.0
		tab.content_margin_right = 2.0
		t.set_stylebox(name_, "TabButton", tab)
	var row := int(LayoutRules.TOUCH_TARGET - TOUCH_FONT_SIZE * 1.2) + 1
	t.set_constant("v_separation", "PopupMenu", row)
	t.set_constant("v_separation", "ItemList", row)
	t.set_constant("separation", "HBoxContainer", 12)
	t.set_font_size("font_size", "SectionLabel", 14)
	t.set_font_size("font_size", "TitleLabel", 19)
	return t


static func _panels(t: Theme) -> void:
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color(0, 0, 0, 0), 0, 8))
	t.set_stylebox("panel", "Panel", box(PANEL, Color(0, 0, 0, 0), 0, 0))
	t.set_type_variation("ToolbarPanel", "PanelContainer")
	t.set_stylebox("panel", "ToolbarPanel", _edged(PANEL, BORDER, false, 6, 5))
	t.set_type_variation("StatusPanel", "PanelContainer")
	t.set_stylebox("panel", "StatusPanel", _edged(PANEL, BORDER, true, 10, 3))
	t.set_type_variation("SidePanel", "PanelContainer")
	t.set_stylebox("panel", "SidePanel", box(PANEL, Color(0, 0, 0, 0), 0, 10))
	t.set_type_variation("ToastPanel", "PanelContainer")
	var toast := box(Color(PANEL_2, 0.96), ACCENT, RADIUS + 2, 10)
	toast.content_margin_top = 7
	toast.content_margin_bottom = 7
	t.set_stylebox("panel", "ToastPanel", toast)
	t.set_stylebox("separator", "VSeparator", _line(true))
	t.set_stylebox("separator", "HSeparator", _line(false))
	t.set_constant("separation", "VSeparator", 12)
	t.set_constant("separation", "HSeparator", 10)
	t.set_constant("separation", "HBoxContainer", 6)
	t.set_constant("separation", "VBoxContainer", 6)


static func _labels(t: Theme) -> void:
	t.set_color("font_color", "Label", TEXT)
	t.set_type_variation("DimLabel", "Label")
	t.set_color("font_color", "DimLabel", TEXT_DIM)
	t.set_type_variation("SectionLabel", "Label")
	t.set_color("font_color", "SectionLabel", ACCENT)
	t.set_font_size("font_size", "SectionLabel", 12)
	t.set_type_variation("TitleLabel", "Label")
	t.set_font_size("font_size", "TitleLabel", 17)
	t.set_color("font_color", "TitleLabel", TEXT)
	t.set_type_variation("WarnLabel", "Label")
	t.set_color("font_color", "WarnLabel", WARN)


static func _buttons(t: Theme) -> void:
	var normal := box(PANEL_2, BORDER)
	var hover := box(PANEL_3, Color("555b63"))
	var pressed := box(ACCENT_DARK, ACCENT)
	var disabled := box(Color(PANEL_2, 0.5), Color(BORDER, 0.5))
	var focus := box(Color(0, 0, 0, 0), ACCENT)
	focus.draw_center = false
	for type in ["Button", "MenuButton", "OptionButton", "ColorPickerButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_hover_pressed_color", type, Color.WHITE)
		t.set_color("font_focus_color", type, TEXT)
		t.set_color("font_disabled_color", type, Color(TEXT_DIM, 0.55))
	t.set_icon("arrow", "OptionButton", arrow_icon(true, TEXT_DIM))
	# Flat rows in the catalog: no box until hovered.
	t.set_type_variation("FlatRow", "Button")
	var row := box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), RADIUS, 8)
	row.content_margin_top = 3
	row.content_margin_bottom = 3
	var row_hover := row.duplicate() as StyleBoxFlat
	row_hover.bg_color = PANEL_3
	var row_pressed := row.duplicate() as StyleBoxFlat
	row_pressed.bg_color = ACCENT_DARK
	t.set_stylebox("normal", "FlatRow", row)
	t.set_stylebox("hover", "FlatRow", row_hover)
	t.set_stylebox("pressed", "FlatRow", row_pressed)
	t.set_stylebox("hover_pressed", "FlatRow", row_pressed)
	t.set_stylebox("focus", "FlatRow", focus)
	t.set_type_variation("WarnButton", "FlatRow")
	t.set_color("font_color", "WarnButton", WARN)
	t.set_color("font_hover_color", "WarnButton", WARN.lightened(0.2))
	t.set_type_variation("HeaderRow", "Button")
	var header := row.duplicate() as StyleBoxFlat
	header.content_margin_left = 4
	header.content_margin_top = 5
	header.content_margin_bottom = 5
	var header_hover := header.duplicate() as StyleBoxFlat
	header_hover.bg_color = PANEL_2
	for s in ["normal", "pressed", "hover_pressed"]:
		t.set_stylebox(s, "HeaderRow", header)
	t.set_stylebox("hover", "HeaderRow", header_hover)
	t.set_stylebox("focus", "HeaderRow", focus)
	t.set_color("font_pressed_color", "HeaderRow", TEXT)
	t.set_color("font_hover_pressed_color", "HeaderRow", Color.WHITE)
	# Check buttons keep a quiet background; the switch carries the state.
	for type in ["CheckButton", "CheckBox"]:
		var quiet := box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), RADIUS, 4)
		var quiet_hover := quiet.duplicate() as StyleBoxFlat
		quiet_hover.bg_color = PANEL_2
		for s in ["normal", "pressed"]:
			t.set_stylebox(s, type, quiet)
		t.set_stylebox("hover", type, quiet_hover)
		t.set_stylebox("hover_pressed", type, quiet_hover)
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_pressed_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_hover_pressed_color", type, Color.WHITE)
	t.set_icon("checked", "CheckButton", switch_icon(true))
	t.set_icon("unchecked", "CheckButton", switch_icon(false))
	t.set_icon("checked", "CheckBox", tick_icon(true))
	t.set_icon("unchecked", "CheckBox", tick_icon(false))


static func _inputs(t: Theme) -> void:
	var normal := box(Color("1c1f23"), BORDER, RADIUS, 6)
	var focus := box(Color(0, 0, 0, 0), ACCENT, RADIUS, 6)
	focus.draw_center = false
	var read_only := box(Color(PANEL_2, 0.4), Color(BORDER, 0.5), RADIUS, 6)
	t.set_stylebox("normal", "LineEdit", normal)
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_stylebox("read_only", "LineEdit", read_only)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(TEXT_DIM, 0.7))
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", Color(ACCENT, 0.35))
	t.set_color("font_uneditable_color", "LineEdit", TEXT_DIM)
	t.set_type_variation("FlaggedEdit", "LineEdit")
	t.set_stylebox("normal", "FlaggedEdit", box(Color("2a1c1c"), WARN, RADIUS, 6))
	t.set_color("font_color", "FlaggedEdit", WARN)


static func _sliders(t: Theme) -> void:
	var track := box(Color("1c1f23"), BORDER, 3, 0)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var fill := box(ACCENT_DARK, Color(0, 0, 0, 0), 3, 0)
	fill.content_margin_top = 2
	fill.content_margin_bottom = 2
	var fill_hi := fill.duplicate() as StyleBoxFlat
	fill_hi.bg_color = Color(ACCENT, 0.7)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	t.set_icon("grabber", "HSlider", dot_icon(14, TEXT))
	t.set_icon("grabber_highlight", "HSlider", dot_icon(14, ACCENT))
	t.set_icon("grabber_disabled", "HSlider", dot_icon(14, TEXT_DIM))


static func _popups(t: Theme) -> void:
	var panel := box(PANEL_2, BORDER, RADIUS, 6)
	t.set_stylebox("panel", "PopupMenu", panel)
	t.set_stylebox("hover", "PopupMenu", box(ACCENT_DARK, Color(0, 0, 0, 0), RADIUS - 1, 6))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_color("font_disabled_color", "PopupMenu", Color(TEXT_DIM, 0.6))
	t.set_color("font_separator_color", "PopupMenu", TEXT_DIM)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_icon("checked", "PopupMenu", tick_icon(true))
	t.set_icon("unchecked", "PopupMenu", tick_icon(false))
	t.set_icon("radio_checked", "PopupMenu", dot_icon(10, ACCENT))
	t.set_icon("radio_unchecked", "PopupMenu", dot_icon(10, PANEL_3))
	t.set_stylebox("panel", "TooltipPanel", box(Color("101214"), BORDER, RADIUS, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("panel", "AcceptDialog", box(PANEL, Color(0, 0, 0, 0), 0, 12))
	var border := box(PANEL, BORDER, RADIUS + 2, 0)
	border.expand_margin_top = 30
	border.expand_margin_left = 6
	border.expand_margin_right = 6
	border.expand_margin_bottom = 6
	border.shadow_color = Color(0, 0, 0, 0.45)
	border.shadow_size = 12
	t.set_stylebox("embedded_border", "Window", border)
	t.set_stylebox("embedded_unfocused_border", "Window", border)
	t.set_color("title_color", "Window", TEXT)


static func _scrollbars(t: Theme) -> void:
	var track := box(Color(0, 0, 0, 0.12), Color(0, 0, 0, 0), 4, 4)
	track.content_margin_top = 0
	track.content_margin_bottom = 0
	var grab := box(Color("4a5058"), Color(0, 0, 0, 0), 4, 0)
	grab.content_margin_left = 4
	grab.content_margin_right = 4
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color("5a616a")
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("scroll_focus", "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab_hi)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab_hi)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())


# --- building blocks -----------------------------------------------------

static func box(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = RADIUS, margin: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	if border.a > 0.0:
		s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	s.anti_aliasing = true
	return s


static func _edged(bg: Color, edge: Color, top: bool, margin_x: int, margin_y: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	if top:
		s.border_width_top = 1
	else:
		s.border_width_bottom = 1
	s.content_margin_left = margin_x
	s.content_margin_right = margin_x
	s.content_margin_top = margin_y
	s.content_margin_bottom = margin_y
	return s


static func _line(vertical: bool) -> StyleBoxLine:
	var s := StyleBoxLine.new()
	s.color = BORDER
	s.vertical = vertical
	s.thickness = 1
	return s


## A filled circle, used for slider grabbers and radio items.
static func dot_icon(size: int, color: Color) -> ImageTexture:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			img.set_pixel(x, y, Color(color, clampf(c + 0.5 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## A small triangle pointing down (open) or right (closed).
static func arrow_icon(down: bool, color: Color = TEXT_DIM) -> ImageTexture:
	var size := 12
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var u := x + 0.5
			var v := y + 0.5
			if not down:
				var tmp := u
				u = v
				v = tmp
			# Triangle: top edge at v=3, apex at v=9, half-width shrinking.
			var half := (9.0 - v) * 0.75
			var a := clampf(minf(minf(v - 3.0, half - absf(u - 6.0)) + 0.5, 1.0), 0.0, 1.0)
			img.set_pixel(x, y, Color(color, a))
	return ImageTexture.create_from_image(img)


## An on/off switch for CheckButton.
static func switch_icon(on: bool) -> ImageTexture:
	var w := 34
	var h := 18
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var track := ACCENT if on else PANEL_3
	var knob_x := w - h / 2.0 if on else h / 2.0
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var cx := clampf(p.x, h / 2.0, w - h / 2.0)
			var d_track := p.distance_to(Vector2(cx, h / 2.0))
			var col := Color(track, clampf(h / 2.0 - d_track, 0.0, 1.0))
			var d_knob := p.distance_to(Vector2(knob_x, h / 2.0))
			var k := clampf(h / 2.0 - 2.5 - d_knob, 0.0, 1.0)
			col = col.lerp(Color(TEXT, maxf(col.a, k)), k)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


## A check box, ticked or empty.
static func tick_icon(on: bool) -> ImageTexture:
	var s := 16
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var edge := mini(mini(x, y), mini(s - 1 - x, s - 1 - y))
			var col := Color(0, 0, 0, 0)
			if edge >= 1:
				col = ACCENT if on else Color("1c1f23")
			if edge == 1 and not on:
				col = Color("5a616a")
			img.set_pixel(x, y, col)
	if on:
		# A tick: two strokes.
		for i in 4:
			_px(img, 4 + i, 8 + i, TEXT)
			_px(img, 4 + i, 7 + i, TEXT)
		for i in 6:
			_px(img, 7 + i, 10 - i, TEXT)
			_px(img, 7 + i, 11 - i, TEXT)
	return ImageTexture.create_from_image(img)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)
