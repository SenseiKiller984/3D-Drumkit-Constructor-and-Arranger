class_name RoomPanel
extends PanelPage
## The Room tab: the room's size and materials, how hard the kit is played,
## and what RoomAnalysis works out from them — ringing, booms, loudness, the
## mics verdict and the tips. With the walls off, only how to turn them on.
## Outdoors (OutdoorSound) there is no room: how hard the kit is played, how
## loud it is where it's heard, what the stage bounces back, the verdict and
## the tips. It is rebuilt only when its shape changes (walls, setting,
## units); otherwise values refresh in place, so a slider keeps working. The
## results and tips are whatever show_results was last given.

signal show_spot_requested(tip_index: int)
signal add_requested(spec: Dictionary)
signal mics_requested()
## A tip's Fix: its "changes", for KitStore.apply_changes.
signal fix_requested(changes: Array)

const WALLS_OFF := "Turn on Walls to work out the room's acoustics"
## [setting key, label, practice room only]
const SIZES := [
	["length", "Length", false],
	["width", "Width", false],
	["height", "Height", false],
	["from_back", "From back wall", true],
	["from_left", "From left wall", true],
]
## Sizes whose sliders run exponentially, so a room of a few metres gets
## most of their travel.
const EXP_SIZES := ["length", "width", "height"]
## The kit's spot settings and the size each one's slider stops at.
const SPOT_LIMITS := {"from_back": "length", "from_left": "width"}
## [surface, label, kind of material]
const SURFACES := [
	["floor", "Floor", "floor"],
	["ceiling", "Ceiling", "ceiling"],
	["front", "Front wall", "wall"],
	["back", "Back wall", "wall"],
	["left", "Left wall", "wall"],
	["right", "Right wall", "wall"],
]
const PLAYING := [["soft", "Soft"], ["medium", "Medium"], ["loud", "Loud"]]
const AUDIENCE := [["empty", "Empty"], ["half", "Half full"], ["full", "Full"]]
const MAX_BOOM_ROWS := 8
## The most clusters or gaps a line names; a big room has hundreds.
const MAX_PAIRS := 4
## Wide enough for most material names.
const CHOICE_WIDTH := 180
## A spot is seen from this far (m), or from SPOT_ROOM_SHARE of the room's
## size in that direction when that is closer.
const SPOT_DISTANCE := 2.5
const SPOT_ROOM_SHARE := 0.8

var store: KitStore
var fields := {}  # setting path -> ParamField
## Filled by show_results; null with the walls off.
var _results: VBoxContainer
var _tips: VBoxContainer
var _rows: Array[Dictionary] = []
var _shape := ""
## Whether the page is laid out for outdoors.
var _outdoor := false


func _init() -> void:
	super()
	name = "Room"


## The layout depends on these; anything else is a value refresh.
static func shape_of(doc: Dictionary) -> String:
	return "%s|%s|%s" % [Setting.sound(doc["environment"]), doc["environment"]["mode"], doc["units"]]


## The spots of the tips that have one, in tip order, for the 3D view to
## outline: {"spots": Array, "outline_of": {tip index: index in spots}}.
static func outline_spots(tips: Array) -> Dictionary:
	var spots := []
	var outline_of := {}
	for i in tips.size():
		if not tips[i]["spot"].is_empty():
			outline_of[i] = spots.size()
			spots.append(tips[i]["spot"])
	return {"spots": spots, "outline_of": outline_of}


## Where the camera looks at a tip's spot from: {"point", "normal" (into the
## room), "distance"}. A panel's spot is its centre on its surface; a trap's
## is half way up its corner.
static func spot_view(env: Dictionary, spot: Dictionary) -> Dictionary:
	var size := RoomGeometry.size(env)
	var point: Vector3
	var normal: Vector3
	if spot.has("corner"):
		var corner := RoomGeometry.corner_frame(env, spot["corner"])
		point = corner.origin + Vector3.UP * size.y * 0.5
		normal = (corner.basis.x + corner.basis.z).normalized()
	else:
		point = RoomGeometry.surface_point(env, spot["surface"], spot["u"], spot["v"])
		normal = RoomGeometry.surface_frame(env, spot["surface"]).basis.z
	var across := normal.abs().dot(size)
	return {"point": point, "normal": normal, "distance": minf(SPOT_DISTANCE, SPOT_ROOM_SHARE * across)}


func build(p_store: KitStore) -> void:
	store = p_store
	_shape = ""
	refresh()


func refresh() -> void:
	if store == null:
		return
	var shape := shape_of(store.doc)
	if shape != _shape:
		_shape = shape
		_rebuild()
		return
	for path in fields:
		(fields[path] as ParamField).set_value(KitSettingsPanel._read(store.doc, path))
	_cap_spot_sliders()


## The kit's spot sliders stop at the room's length and width (RoomRules
## holds a typed value there too).
func _cap_spot_sliders() -> void:
	var room: Dictionary = store.doc["environment"]["room"]
	for key in SPOT_LIMITS:
		var f: ParamField = fields.get("environment.room." + key)
		if f != null:
			f.set_slider_max(float(room[SPOT_LIMITS[key]]))


## Shows what RoomAnalysis.compute worked out, indoors or out as the page is
## laid out.
func show_results(r: Dictionary) -> void:
	if _results == null or not r.get("enabled", false) or r.get("outdoor", false) != _outdoor:
		return
	_clear(_results)
	_clear(_tips)
	_rows.clear()
	if _outdoor:
		_fill_outdoor(r)
	else:
		_fill_results(r)
	_fill_tips(r)


## {"label", "show", "add", "fix"} of tip `index`.
func tip_row(index: int) -> Dictionary:
	return _rows[index]


func _rebuild() -> void:
	_clear(_body)
	fields.clear()
	_rows.clear()
	_results = null
	_tips = null
	var env: Dictionary = store.doc["environment"]
	_outdoor = Setting.is_outdoor(env)
	if _outdoor:
		_rebuild_outdoor()
		return
	if not RoomGeometry.enabled(env):
		_text(_body, WALLS_OFF)
		var on := _button(_body, "Turn on walls")
		on.pressed.connect(func() -> void: store.set_setting("environment.room.enabled", true))
		return
	var stage: bool = env["mode"] == "stage"
	_section("Room")
	for s in SIZES:
		if not (stage and s[2]):
			var path: String = "environment.room." + s[0]
			var rule: Dictionary = KitStore._SETTINGS[path]
			_field(ParamDef.number(path, s[1], "m", rule["min"], rule["max"], float(env["room"][s[0]])))
			(fields[path] as ParamField).slider.exp_edit = EXP_SIZES.has(s[0])
	_cap_spot_sliders()
	_section("Materials")
	for s in SURFACES:
		var options := AcousticMaterials.options(s[2])
		_field(ParamDef.choice("environment.room.materials." + s[0], s[1], options, options[0][0]))
	_section("How hard you play")
	_field(ParamDef.choice("environment.room.playing", "Playing", PLAYING, "medium"))
	if stage:
		_field(ParamDef.choice("environment.room.audience", "Audience", AUDIENCE, "empty"))
	_section("Results")
	_add_results_and_tips(RoomAnalysis.ESTIMATES)


## Outdoors: no room size, materials or audience (in open air how full the
## crowd is doesn't change the level), only how hard you play, and why
## there is no ringing or booms.
func _rebuild_outdoor() -> void:
	_section("How hard you play")
	_field(ParamDef.choice("environment.room.playing", "Playing", PLAYING, "medium"))
	_section("Results")
	_text(_body, OutdoorSound.NO_WALLS, "DimLabel")
	_add_results_and_tips(OutdoorSound.ESTIMATES)


## The boxes show_results fills, the Tips section and the estimates `note`.
func _add_results_and_tips(note: String) -> void:
	_results = VBoxContainer.new()
	_body.add_child(_results)
	_section("Tips")
	_tips = VBoxContainer.new()
	_tips.add_theme_constant_override("separation", 12)
	_body.add_child(_tips)
	_body.add_child(HSeparator.new())
	_text(_body, note, "DimLabel").add_theme_font_size_override("font_size", 12)


func _fill_results(r: Dictionary) -> void:
	_text(_results, "Ringing", "DimLabel")
	for band in [["low", "Low"], ["mid", "Middle"], ["high", "High"]]:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = band[1]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var value := Label.new()
		value.text = "%.1f s" % r["ringing"][band[0]]
		row.add_child(value)
		_results.add_child(row)
	var aim: Vector2 = r["target"]
	var suits := "up to %.1f s" % aim.y if aim.x == 0.0 else "%.1f–%.1f s" % [aim.x, aim.y]
	_text(_results, "Suits drums: " + suits, "DimLabel")
	if r["too_long"]:
		_text(_results, "Too long", "WarnLabel")
	if r["boomy"]:
		_text(_results, "Boomy", "WarnLabel")
	_results.add_child(HSeparator.new())
	_text(_results, "Booms", "DimLabel")
	var booms: Array = r["booms"]
	for boom in booms.slice(0, MAX_BOOM_ROWS):
		var l := _text(_results, "%d Hz · %s" % [boom["freq"], boom["axis"]])
		if boom["marked"]:
			l.add_theme_color_override("font_color", UiTheme.ACCENT)
	if not r["clusters"].is_empty():
		_text(_results, _pair_line("Clusters", r["clusters"], "%d and %d Hz"), "DimLabel")
	if not r["gaps"].is_empty():
		_text(_results, _pair_line("Gaps", r["gaps"], "%d to %d Hz"), "DimLabel")
	_results.add_child(HSeparator.new())
	_fill_loudness(r)
	_fill_verdict(r)


## Outdoors: how loud the kit is where it's heard, what the stage bounces
## back, and the verdict.
func _fill_outdoor(r: Dictionary) -> void:
	_fill_loudness(r)
	_text(_results, OutdoorSound.BOUNCES, "DimLabel")
	if not r["has_kit"]:
		_text(_results, RoomAnalysis.NO_KIT)
	for b in r["bounces"]:
		_text(_results, b["text"])
	_results.add_child(HSeparator.new())
	_fill_verdict(r)


func _fill_loudness(r: Dictionary) -> void:
	_text(_results, "Loudness", "DimLabel")
	if not r["has_kit"]:
		_text(_results, RoomAnalysis.NO_KIT)
	for level in r["levels"]:
		_text(_results, "%s · %d dB" % [level["name"], level["db"]])
	_results.add_child(HSeparator.new())


func _fill_verdict(r: Dictionary) -> void:
	if not r["has_kit"]:
		_text(_results, RoomAnalysis.NO_KIT)
		return
	_text(_results, r["verdict"]["title"], "TitleLabel")
	for line in r["verdict"]["lines"]:
		_text(_results, line)
	if (r["verdict"]["title"] as String).begins_with("Mics needed"):
		_button(_results, "Mic up the kit").pressed.connect(func() -> void: mics_requested.emit())


func _fill_tips(r: Dictionary) -> void:
	# With no kit there are no panel tips, but a boomy room still gets traps.
	if not r["has_kit"]:
		_text(_tips, RoomAnalysis.NO_KIT)
	var tips: Array = r["tips"]
	for i in tips.size():
		var tip: Dictionary = tips[i]
		var box := VBoxContainer.new()
		_tips.add_child(box)
		var label := _text(box, tip["text"])
		var buttons := HBoxContainer.new()
		box.add_child(buttons)
		var show_btn := _button(buttons, "Show")
		show_btn.visible = not tip["spot"].is_empty()
		show_btn.pressed.connect(func() -> void: show_spot_requested.emit(i))
		var add_btn := _button(buttons, "Add")
		add_btn.visible = not tip["add"].is_empty()
		var spec: Dictionary = tip["add"]
		add_btn.pressed.connect(func() -> void: add_requested.emit(spec))
		var fix_btn := _button(buttons, "Fix")
		var changes: Array = tip.get("changes", [])
		fix_btn.visible = not changes.is_empty()
		fix_btn.pressed.connect(func() -> void: fix_requested.emit(changes))
		_rows.append({"label": label, "show": show_btn, "add": add_btn, "fix": fix_btn})


## "Clusters: 43 and 45 Hz, 86 and 90 Hz and 3 more". Pairs that round to the
## same words are named once.
static func _pair_line(title: String, pairs: Array, each: String) -> String:
	var named := PackedStringArray()
	for p in pairs:
		var words: String = each % p
		if not named.has(words):
			named.append(words)
	var line := "%s: %s" % [title, ", ".join(named.slice(0, MAX_PAIRS))]
	return line + (" and %d more" % (named.size() - MAX_PAIRS) if named.size() > MAX_PAIRS else "")


func _field(d: ParamDef) -> void:
	var f := ParamField.create(d, KitSettingsPanel._read(store.doc, d.key), store.doc["units"], false)
	var path := d.key
	if d.kind == "enum":
		f.option.custom_minimum_size.x = CHOICE_WIDTH
		f.option.tooltip_text = d.label
	f.bind_to(store, func(v: Variant) -> void: store.set_setting(path, v))
	fields[path] = f
	_body.add_child(f)
