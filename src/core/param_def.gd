class_name ParamDef
extends RefCounted
## One adjustable parameter of a part type, with its real-world range.

var key: String = ""
var label: String = ""
var kind: String = "number"  # "number" | "enum" | "bool" | "color" | "ref"
var unit: String = ""  # "in" | "cm" | "m" (shown as ft or m) | "deg" | "count" | ""
var min_value: float = 0.0
var max_value: float = 0.0
var step: float = 0.0
var default_value: Variant = null
var options: Array = []  # [[value, label], ...] for enum
var ref_types: PackedStringArray = PackedStringArray()
var group: String = ""
var mirror: String = ""  # "" | "negate" | "swap_enum" | "pair:<other key>"
## Kept by the app, never shown to the user (a bass trap's height, which
## follows the room). Sanitized like any other.
var hidden := false

const _DEFAULT_STEPS := {"in": 0.25, "cm": 0.5, "m": 0.01, "deg": 1.0, "count": 1.0}
const _COLOR_RE := "^#[0-9a-fA-F]{6}$"


static func number(p_key: String, p_label: String, p_unit: String, min_v: float, max_v: float, default_v: float, p_step: float = 0.0) -> ParamDef:
	var d := ParamDef.new()
	d.key = p_key
	d.label = p_label
	d.kind = "number"
	d.unit = p_unit
	d.min_value = min_v
	d.max_value = max_v
	d.default_value = float(default_v)
	d.step = p_step if p_step > 0.0 else _DEFAULT_STEPS.get(p_unit, 0.01)
	return d


static func choice(p_key: String, p_label: String, p_options: Array, default_v: String) -> ParamDef:
	var d := ParamDef.new()
	d.key = p_key
	d.label = p_label
	d.kind = "enum"
	d.options = p_options
	d.default_value = default_v
	return d


static func boolean(p_key: String, p_label: String, default_v: bool) -> ParamDef:
	var d := ParamDef.new()
	d.key = p_key
	d.label = p_label
	d.kind = "bool"
	d.default_value = default_v
	return d


static func color(p_key: String, p_label: String, default_hex: String) -> ParamDef:
	var d := ParamDef.new()
	d.key = p_key
	d.label = p_label
	d.kind = "color"
	d.default_value = default_hex
	return d


static func ref(p_key: String, p_label: String, p_ref_types: PackedStringArray) -> ParamDef:
	var d := ParamDef.new()
	d.key = p_key
	d.label = p_label
	d.kind = "ref"
	d.ref_types = p_ref_types
	d.default_value = ""
	return d


func in_group(g: String) -> ParamDef:
	group = g
	return self


func mirrored(m: String) -> ParamDef:
	mirror = m
	return self


func hidden_from_ui() -> ParamDef:
	hidden = true
	return self


func option_values() -> Array:
	return options.map(func(o): return o[0])


## The widest range free mode allows.
func free_limits() -> Vector2:
	match unit:
		"in", "cm":
			return Vector2(0.0, max_value * 3.0)
		"deg":
			return Vector2(-180.0, 180.0)
		"count":
			return Vector2(1.0, max_value * 2.0)
		_:
			return Vector2(min_value, max_value)


func in_range(v: Variant) -> bool:
	if kind != "number":
		return true
	return float(v) >= min_value - 1e-9 and float(v) <= max_value + 1e-9


func clamp_value(v: Variant, free_mode: bool) -> Variant:
	if kind != "number":
		return v
	var lo := min_value
	var hi := max_value
	if free_mode:
		var lim := free_limits()
		lo = lim.x
		hi = lim.y
	var x := clampf(float(v), lo, hi)
	if unit == "count":
		x = roundf(x)
	return x


## Converts one raw value to this parameter's type, or returns the default.
func coerce(v: Variant) -> Variant:
	match kind:
		"number":
			if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
				return float(v)
			if typeof(v) == TYPE_STRING and (v as String).is_valid_float():
				return (v as String).to_float()
			return default_value
		"enum":
			return v if typeof(v) == TYPE_STRING and option_values().has(v) else default_value
		"bool":
			if typeof(v) == TYPE_BOOL:
				return v
			if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
				return v != 0
			return default_value
		"color":
			if typeof(v) == TYPE_STRING:
				var re := RegEx.create_from_string(_COLOR_RE)
				if re.search(v) != null:
					return v
			return default_value
		"ref":
			return v if typeof(v) == TYPE_STRING else ""
	return default_value


static func defaults(defs: Array) -> Dictionary:
	var out := {}
	for d in defs:
		out[d.key] = d.default_value
	return out


## Fills missing keys with defaults, drops unknown keys, coerces types and clamps.
static func sanitize(defs: Array, params: Dictionary, free_mode: bool) -> Dictionary:
	var out := {}
	for d in defs:
		var v: Variant = d.coerce(params[d.key]) if params.has(d.key) else d.default_value
		out[d.key] = d.clamp_value(v, free_mode)
	return out
