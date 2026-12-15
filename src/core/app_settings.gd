class_name AppSettings
extends RefCounted
## App-wide Quality settings, remembered on this computer (never in kit files).
## Every change is saved at once unless the run is read-only (command-line
## overrides, smoke and screenshot runs).

signal changed(key: String)

const PATH := "user://settings.cfg"
const SECTION := "quality"
const DETAIL_LEVELS := ["normal", "high"]
const DEFAULTS := {
	"detail": "normal",
	"soft_shadows": true, "ambient_occlusion": true, "screen_reflections": true, "glow": true,
	"sharper_shadows": false, "live_reflections": false, "bounced_light": false, "smooth_edges": false,
}
## Effect keys in menu order.
const EFFECTS := ["soft_shadows", "ambient_occlusion", "screen_reflections", "glow", "sharper_shadows", "live_reflections", "bounced_light", "smooth_edges"]
const HEAVY := ["sharper_shadows", "live_reflections", "bounced_light", "smooth_edges"]

var path := PATH
var read_only := false
var _values := DEFAULTS.duplicate()


## Reads the file. Missing or unreadable means defaults; each bad value falls
## back to its own default; unknown keys are ignored.
func load_file() -> void:
	_values = DEFAULTS.duplicate()
	if not FileAccess.file_exists(path):
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty() or bytes.has(0) or not _is_utf8(bytes):
		return
	var found := _parse(bytes.get_string_from_utf8())
	for k in DEFAULTS:
		if found.has(k) and valid(k, found[k]):
			_values[k] = found[k]


func save_file() -> int:
	if read_only:
		return OK
	var cf := ConfigFile.new()
	for k in DEFAULTS:
		cf.set_value(SECTION, k, _values[k])
	return cf.save(path)


func get_value(key: String) -> Variant:
	return _values.get(key)


func set_value(key: String, value: Variant) -> void:
	if not valid(key, value) or _values[key] == value:
		return
	_values[key] = value
	save_file()
	changed.emit(key)


## The eight effect switches.
func effects() -> Dictionary:
	var out := {}
	for k in EFFECTS:
		out[k] = _values[k]
	return out


## Command-line overrides for this run only: --quality=low, --detail=,
## --effects=all|none|a,b,c. Any of them makes the run read-only.
func apply_args(args: Dictionary) -> void:
	if not (args.has("quality") or args.has("detail") or args.has("effects")):
		return
	read_only = true
	if str(args.get("quality", "")) == "low":
		for k in EFFECTS:
			_set_quiet(k, false)
	if args.has("detail"):
		_set_quiet("detail", str(args["detail"]))
	if args.has("effects"):
		var spec := str(args["effects"])
		var on := PackedStringArray(EFFECTS) if spec == "all" else (PackedStringArray() if spec == "none" else spec.split(",", false))
		for k in EFFECTS:
			_set_quiet(k, on.has(k))


static func valid(key: String, value: Variant) -> bool:
	if not DEFAULTS.has(key):
		return false
	if key == "detail":
		return value is String and DETAIL_LEVELS.has(value)
	return value is bool


## Reads `key=value` lines of the [quality] section. Only the value forms this
## file uses are understood ("text", true, false); anything else is skipped, so
## a damaged file never raises an engine error (ConfigFile.parse would).
static func _parse(text: String) -> Dictionary:
	var out := {}
	var in_section := false
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("["):
			in_section = line == "[%s]" % SECTION
			continue
		var eq := line.find("=")
		if not in_section or eq <= 0:
			continue
		var key := line.substr(0, eq).strip_edges()
		var val := line.substr(eq + 1).strip_edges()
		if val == "true" or val == "false":
			out[key] = val == "true"
		elif val.length() >= 2 and val.begins_with("\"") and val.ends_with("\""):
			out[key] = val.substr(1, val.length() - 2)
	return out


## A strict UTF-8 check, so a damaged file never reaches the text parser.
static func _is_utf8(b: PackedByteArray) -> bool:
	var i := 0
	while i < b.size():
		var c := b[i]
		var extra := 0
		if c < 0x80:
			extra = 0
		elif c >= 0xC2 and c <= 0xDF:
			extra = 1
		elif c >= 0xE0 and c <= 0xEF:
			extra = 2
		elif c >= 0xF0 and c <= 0xF4:
			extra = 3
		else:
			return false
		for j in extra:
			i += 1
			if i >= b.size() or (b[i] & 0xC0) != 0x80:
				return false
		i += 1
	return true


func _set_quiet(key: String, value: Variant) -> void:
	if valid(key, value) and _values[key] != value:
		_values[key] = value
		changed.emit(key)
