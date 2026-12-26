class_name ParamField
extends HBoxContainer
## One editable parameter: its label and the control for its kind.
## Numbers show a box and a slider in display units. An edit is converted back
## to the stored unit once, then emitted; showing a value (set_value) never
## emits, so the stored value only changes when the user edits it.

signal edit_started
signal value_changed(value: Variant)
signal edit_finished

const BOX_WIDTH := 70
const CONTROL_WIDTH := 140
const _DECIMALS := {"in": 2, "ft": 2, "cm": 1, "m": 2, "deg": 1, "count": 0, "%": 0}
const _STEPS := {"in": 0.25, "ft": 0.25, "cm": 0.5, "m": 0.05, "deg": 1.0, "count": 1.0, "%": 1.0}
const _SUFFIX := {"deg": "°", "count": "", "": ""}

var def: ParamDef
var display := "in"
var free_mode := false
## The value in its stored unit, as last shown or emitted.
var value: Variant
var label: Label
var slider: HSlider
var box: LineEdit
var option: OptionButton
var check: CheckButton
var picker: ColorPickerButton
var _unit: Label
var _choices: Array = []
var _syncing := false
var _flagged := false
var _in_gesture := false
## The text set_value last put in the box: leaving the box with it unchanged
## is not an edit (it is rounded, so writing it back would move the value).
var _shown_text := ""
## True while the box is leaving the tree (a panel rebuild); its focus loss
## then never writes back.
var _leaving := false


static func create(p_def: ParamDef, p_value: Variant, p_display: String, p_free_mode: bool) -> ParamField:
	var f := ParamField.new()
	f.def = p_def
	f.display = p_display
	f.free_mode = p_free_mode
	f.name = "Field_" + p_def.key
	f._build()
	f.set_value(p_value)
	return f


## The unit a stored unit is shown in: lengths follow the in/cm toggle,
## environment metres show as feet or metres, everything else as stored.
static func display_unit_for(unit: String, p_display: String) -> String:
	match unit:
		"in", "cm":
			return p_display
		"m":
			return "ft" if p_display == "in" else "m"
	return unit


func display_unit() -> String:
	return display_unit_for(def.unit, display)


func unit_text() -> String:
	var u := display_unit()
	return _SUFFIX.get(u, u)


func step() -> float:
	var u := display_unit()
	if u == def.unit and def.step > 0.0:
		return def.step
	return _STEPS.get(u, def.step if def.step > 0.0 else 0.01)


func to_display(v: float) -> float:
	var u := display_unit()
	if u == def.unit or not _is_length(u):
		return v
	return Units.from_m(Units.to_m(v, def.unit), u)


func from_display(v: float) -> float:
	var u := display_unit()
	if u == def.unit or not _is_length(u):
		return v
	return snappedf(Units.from_m(Units.to_m(v, u), def.unit), 1e-6)


## The shown value in display units (numbers only).
func display_value() -> float:
	return to_display(float(value))


func is_flagged() -> bool:
	return _flagged


## Shows a stored value without emitting anything.
func set_value(v: Variant) -> void:
	value = v
	_syncing = true
	match def.kind:
		"number":
			var dv := to_display(float(v))
			slider.set_value_no_signal(dv)
			if not box.has_focus():
				box.text = Units.trim(dv, _DECIMALS.get(display_unit(), 2))
				_shown_text = box.text
			_flagged = not def.in_range(v)
			box.theme_type_variation = "FlaggedEdit" if _flagged else ""
			box.tooltip_text = "Outside the usual range (%s)" % _range_text() if _flagged else ""
		"enum", "ref":
			var i := _choices.find(v)
			option.select(i)
		"bool":
			check.set_pressed_no_signal(bool(v))
		"color":
			picker.color = Color.html(String(v))
	_syncing = false


## Stops a number's slider at `v` (in the stored unit), short of its own
## maximum, without emitting anything; the box still takes any value.
func set_slider_max(v: float) -> void:
	_syncing = true
	slider.max_value = to_display(v)
	slider.set_value_no_signal(display_value())
	_syncing = false


## Moves a number's slider in steps of `v` (in the stored unit) up from its
## minimum, such as a deck set's whole decks, without emitting anything; the
## box still takes any value.
func set_slider_step(v: float) -> void:
	_syncing = true
	slider.step = to_display(v)
	slider.set_value_no_signal(display_value())
	_syncing = false


## Applies a value entered in display units (or an option, bool or colour) as
## if the user had entered it: clamps, converts once, emits when it changed.
func set_display_value(v: Variant) -> void:
	var stored: Variant
	match def.kind:
		"number":
			stored = def.clamp_value(from_display(float(v)), free_mode)
			if is_equal_approx(float(stored), float(value)):
				set_value(value)
				return
		"color":
			stored = (v as Color).to_html(false) if typeof(v) == TYPE_COLOR else String(v)
			if not String(stored).begins_with("#"):
				stored = "#" + String(stored)
			if String(stored).to_lower() == String(value).to_lower():
				return
		_:
			stored = v
			if stored == value:
				return
	set_value(stored)
	value_changed.emit(stored)


## Routes this field's edits into the store: a slider drag or colour pick is
## one gesture (one undo step), closed even if the field goes away mid-drag.
func bind_to(store: KitStore, apply: Callable) -> void:
	edit_started.connect(func() -> void:
		if not _in_gesture:
			_in_gesture = true
			store.begin_gesture())
	edit_finished.connect(func() -> void:
		if _in_gesture:
			_in_gesture = false
			store.end_gesture())
	tree_exiting.connect(func() -> void:
		if _in_gesture:
			_in_gesture = false
			store.end_gesture())
	value_changed.connect(apply)


## Choices for an enum or ref field: [[value, label], ...].
func set_choices(pairs: Array) -> void:
	_choices.clear()
	option.clear()
	for p in pairs:
		_choices.append(p[0])
		option.add_item(String(p[1]))
	set_value(value)


func set_editable(on: bool) -> void:
	if slider != null:
		slider.editable = on
		box.editable = on
	if option != null:
		option.disabled = not on
	if check != null:
		check.disabled = not on
	if picker != null:
		picker.disabled = not on


# --- building ------------------------------------------------------------

func _build() -> void:
	add_theme_constant_override("separation", 8)
	label = Label.new()
	label.text = def.label
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 60
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.tooltip_text = def.label + (" (%s)" % _range_text() if def.kind == "number" else "")
	match def.kind:
		"number":
			_build_number()
		"enum", "ref":
			_build_option()
		"bool":
			_build_bool()
		"color":
			_build_color()


func _build_number() -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	row.add_child(label)
	box = LineEdit.new()
	box.custom_minimum_size.x = BOX_WIDTH
	box.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.select_all_on_focus = true
	box.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.text_submitted.connect(func(t: String) -> void:
		_apply_text(t)
		if box.is_inside_tree():
			box.release_focus())
	box.focus_exited.connect(func() -> void:
		if not _leaving:
			_apply_text(box.text))
	# Children leave the tree before their parent, so watch the box itself.
	box.tree_exiting.connect(func() -> void: _leaving = true)
	box.tree_entered.connect(func() -> void: _leaving = false)
	row.add_child(box)
	_unit = Label.new()
	_unit.text = unit_text()
	_unit.theme_type_variation = "DimLabel"
	_unit.custom_minimum_size.x = 20
	_unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_unit)
	slider = HSlider.new()
	slider.scrollable = false
	slider.focus_mode = Control.FOCUS_NONE
	var lim := def.free_limits() if free_mode else Vector2(def.min_value, def.max_value)
	slider.min_value = to_display(lim.x)
	slider.max_value = to_display(lim.y)
	slider.step = step()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if TouchMode.on:
		slider.custom_minimum_size.y = LayoutRules.TOUCH_TARGET
	slider.value_changed.connect(func(sv: float) -> void:
		if not _syncing:
			set_display_value(snappedf(sv, step())))
	slider.drag_started.connect(func() -> void: edit_started.emit())
	slider.drag_ended.connect(func(_changed: bool) -> void: edit_finished.emit())
	col.add_child(slider)


func _apply_text(t: String) -> void:
	if t.strip_edges() == _shown_text:
		return
	var s := t.strip_edges().trim_suffix(unit_text()).strip_edges()
	if s.is_valid_float():
		set_display_value(s.to_float())
	else:
		set_value(value)


func _build_option() -> void:
	add_child(label)
	option = OptionButton.new()
	option.custom_minimum_size.x = CONTROL_WIDTH
	option.clip_text = true
	option.fit_to_longest_item = false
	add_child(option)
	option.item_selected.connect(func(i: int) -> void:
		if not _syncing and i >= 0 and i < _choices.size():
			set_display_value(_choices[i]))
	if def.kind == "enum":
		set_choices(def.options)
	else:
		set_choices([["", "None"]])


func _build_bool() -> void:
	add_child(label)
	check = CheckButton.new()
	if TouchMode.on:
		check.custom_minimum_size.y = LayoutRules.TOUCH_TARGET
	add_child(check)
	check.toggled.connect(func(on: bool) -> void:
		if not _syncing:
			set_display_value(on))


func _build_color() -> void:
	add_child(label)
	picker = ColorPickerButton.new()
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(CONTROL_WIDTH, 28)
	add_child(picker)
	picker.pressed.connect(func() -> void: edit_started.emit())
	picker.color_changed.connect(func(c: Color) -> void:
		if not _syncing:
			set_display_value(c))
	picker.popup_closed.connect(func() -> void: edit_finished.emit())


func _range_text() -> String:
	var d: int = _DECIMALS.get(display_unit(), 2)
	var u := unit_text()
	return "%s–%s%s%s" % [Units.trim(to_display(def.min_value), d), Units.trim(to_display(def.max_value), d),
		"" if u == "" or u == "°" else " ", u]


static func _is_length(u: String) -> bool:
	return u in ["in", "cm", "m", "ft"]
