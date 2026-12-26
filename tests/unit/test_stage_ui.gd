extends TestCase
## The stage's controls: Floor, Stage and Outdoor in the toolbar, the stage's
## settings on the Kit tab, a built deck's Edit page and the catalog's Stage
## entries.

const NOTE := "This deck is built for you from these settings. To move one deck, choose Deck by deck."
const PIECE_NOTE := "This piece is built for you from the stage settings on the Kit tab. To change it by hand, choose Deck by deck."
const RESTART := "Start again from the sliders"
const BY_HAND_TIP := "Choose Deck by deck on the Kit tab to place these by hand."
## What every Kit tab ends with, after the Environment section's rows.
const TAIL := ["Drum riser", "Add rug", "Drummer height", "Free sizes"]
## The Built for you rows on any stage, after Build, Deck set and Deck top.
const SLIDERS := ["Stage width", "Stage depth", "Stage height", "Stairs", "Loading ramp", "PA wings"]

var _made: Array[Node] = []


func before_each() -> void:
	_free()


func _free() -> void:
	for n in _made:
		if is_instance_valid(n):
			n.queue_free()
	_made.clear()


func _keep(n: Node) -> Node:
	Engine.get_main_loop().root.add_child(n)
	_made.append(n)
	return n


## A metric kit on `mode`, built `build` (a first visit's 8 × 6 m stage).
func _store(mode := "floor", build := "auto") -> KitStore:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", mode)
	if mode != "floor":
		s.set_setting("environment.stage.build", build)
	return s


func _panel(s: KitStore) -> KitSettingsPanel:
	var p := KitSettingsPanel.new()
	_keep(p)
	p.build(s)
	return p


## The panel's rows in order: each field's label and each button's text.
func _rows(p: KitSettingsPanel) -> Array:
	var out := []
	for c in p.get_children():
		if c is ParamField:
			out.append((c as ParamField).def.label)
		elif c is Button:
			out.append((c as Button).text)
	return out


func _choices(f: ParamField) -> Array:
	var out := []
	for i in f.option.item_count:
		out.append(f.option.get_item_text(i))
	return out


func _shown(f: ParamField) -> String:
	return f.option.get_item_text(f.option.selected) if f.option.selected >= 0 else ""


func _button(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).text == text:
			return b
	return null


func _labels(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


func _first(s: KitStore, type_id: String, built: String) -> String:
	for it: Dictionary in s.doc["items"]:
		if it["type"] == type_id and it.get("built", "") == built:
			return it["id"]
	return ""


## The setting buttons, in the toolbar's order: those of the Floor button's group.
func _settings_of(tb: Toolbar) -> Array:
	return tb.floor_btn.button_group.get_buttons()


func _lit(tb: Toolbar) -> Array:
	return _settings_of(tb).filter(func(b: Button) -> bool: return b.button_pressed).map(func(b: Button) -> String: return b.text)


## The width a choice like `o` needs, in `theme`, to show its longest item whole.
func _whole_width(o: OptionButton, theme: Theme) -> float:
	var probe := OptionButton.new()
	probe.theme = theme
	probe.clip_text = false
	probe.fit_to_longest_item = true
	for i in o.item_count:
		probe.add_item(o.get_item_text(i))
	_keep(probe)
	return probe.get_combined_minimum_size().x


## Lays a control tree out now, as the next frame would.
func _lay_out(c: Node) -> void:
	if c is Container:
		c.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for k in c.get_children():
		_lay_out(k)


# --- the toolbar ---------------------------------------------------------

func test_toolbar_has_three_settings() -> void:
	var s := _store()
	var tb := Toolbar.new()
	_keep(tb)
	tb.bind(s)
	var buttons := _settings_of(tb)
	assert_eq(buttons.map(func(b: Button) -> String: return b.text), ["Floor", "Stage", "Outdoor"])
	assert_true(tb.outdoor_btn == buttons[2], "the Outdoor button is the toolbar's outdoor_btn")
	assert_eq(buttons[2].get_index(), buttons[1].get_index() + 1, "Outdoor comes straight after Stage")
	assert_eq(tb.walls_btn.get_index(), buttons[2].get_index() + 1, "and Walls straight after Outdoor")
	assert_eq(_lit(tb), ["Floor"])
	assert_true(tb.walls_btn.visible, "Walls on the Floor")
	(buttons[2] as Button).button_pressed = true
	(buttons[2] as Button).pressed.emit()
	assert_eq(s.doc["environment"]["mode"], "outdoor", "the Outdoor button chooses Outdoor")
	tb.refresh()
	assert_eq(_lit(tb), ["Outdoor"], "Outdoor alone is lit")
	assert_false(tb.walls_btn.visible, "no Walls outdoors")
	s.set_setting("environment.mode", "stage")
	tb.refresh()
	assert_eq(_lit(tb), ["Stage"], "Stage alone is lit, chosen from the Kit tab")
	assert_true(tb.walls_btn.visible, "Walls back on the Stage")
	s.undo()
	tb.refresh()
	assert_eq(_lit(tb), ["Outdoor"], "undo lights Outdoor alone again")
	assert_false(tb.walls_btn.visible)
	s.set_setting("environment.mode", "floor")
	s.set_setting("environment.room.enabled", true)
	tb.refresh()
	assert_eq(_lit(tb), ["Practice room"], "with the walls on, Floor reads Practice room")
	assert_true(tb.walls_btn.visible and tb.walls_btn.button_pressed)
	_free()


## The touch Kit tab pairs the toolbar's buttons two to a row: Floor | Stage,
## Outdoor | Walls, in | cm. Outdoors, with Walls hidden, its cell stays empty
## so in and cm still share a row.
func test_the_touch_kit_tab_keeps_its_pairs_outdoors() -> void:
	var s := _store()
	var tb := Toolbar.new()
	_keep(tb)
	tb.bind(s)
	var tab := KitTab.new()
	_keep(tab)
	var toggles: Array[Button] = [tb.floor_btn, tb.stage_btn, tb.outdoor_btn, tb.walls_btn, tb.in_btn, tb.cm_btn, tb.drummer_btn, tb.reach_btn]
	tab.adopt(toggles, null)
	tab.hold_place_of(tb.walls_btn)
	tab.build(s)
	var cell := func(b: Button) -> int:
		var i := 0
		for c in b.get_parent().get_children():
			if c == b:
				return i
			if (c as Control).visible:
				i += 1
		return -1
	assert_eq([cell.call(tb.floor_btn), cell.call(tb.stage_btn)], [0, 1], "Floor | Stage")
	assert_eq(cell.call(tb.in_btn) % 2, 0, "in starts a row with the walls' cell there")
	s.set_setting("environment.mode", "outdoor")
	tb.refresh()
	assert_false(tb.walls_btn.visible)
	assert_eq(cell.call(tb.in_btn) % 2, 0, "and outdoors, with Walls hidden, still starts one")
	assert_eq(cell.call(tb.cm_btn), cell.call(tb.in_btn) + 1, "in | cm")
	_free()


# --- the Kit tab ---------------------------------------------------------

func test_kit_tab_rows_follow_the_setting_and_build() -> void:
	var floor_rows := _rows(_panel(_store()))
	assert_eq(floor_rows, ["Setting"] + TAIL, "the Floor: no Build row")
	var stage := _rows(_panel(_store("stage")))
	assert_eq(stage, ["Setting", "Build", "Deck set", "Deck top"] + SLIDERS + ["Skirt"] + TAIL, "Stage, Built for you: no Roof canopy")
	var outdoor := _rows(_panel(_store("outdoor")))
	assert_eq(outdoor, ["Setting", "Time of day", "Crowd reaches", "Build", "Deck set", "Deck top"] + SLIDERS + ["Roof canopy", "Skirt"] + TAIL,
		"Outdoor, Built for you")
	assert_eq(_rows(_panel(_store("stage", "decks"))), ["Setting", "Build", "Deck set", "Deck top", "Skirt", RESTART] + TAIL,
		"Deck by deck: no sliders, and the button to start again")
	assert_eq(_rows(_panel(_store("outdoor", "decks"))), ["Setting", "Time of day", "Crowd reaches", "Build", "Deck set", "Deck top", "Skirt", RESTART] + TAIL)
	var s := _store("stage")
	s.set_setting("environment.riser.enabled", true)
	var risen := _rows(_panel(s))
	assert_eq(risen.slice(risen.find("Drum riser")), ["Drum riser", "Riser width", "Riser depth", "Riser height", "Riser left/right", "Riser front/back"] + TAIL.slice(1),
		"then the drum riser's rows as before")
	_free()


func test_kit_tab_choices_and_values_read_the_doc() -> void:
	var s := _store("outdoor")
	var p := _panel(s)
	var f: Dictionary = p.fields
	assert_eq(_choices(f["environment.mode"]), ["Floor", "Stage", "Outdoor"])
	assert_eq(_shown(f["environment.mode"]), "Outdoor", "the Setting row reads Outdoor, not blank")
	assert_eq(_choices(f["environment.outdoor.time"]), ["Night", "Day"])
	assert_eq(_shown(f["environment.outdoor.time"]), "Night")
	assert_eq(_choices(f["environment.stage.build"]), ["Built for you", "Deck by deck"])
	assert_eq(_shown(f["environment.stage.build"]), "Built for you")
	assert_eq(_choices(f["environment.deck_set"]), ["Metric, 2 × 1 m", "Imperial, 4 × 8 ft"])
	assert_eq(_shown(f["environment.deck_set"]), "Metric, 2 × 1 m")
	assert_eq(_choices(f["environment.stage.top"]), ["Phenolic hexa", "Black paint", "Carpet"])
	assert_eq(_shown(f["environment.stage.top"]), "Phenolic hexa", "outdoors the decks start phenolic")
	var crowd: ParamField = f["environment.outdoor.crowd"]
	assert_eq([crowd.def.min_value, crowd.def.max_value, crowd.value], [5.0, 150.0, 30.0], "Crowd reaches 5–150 m (30)")
	assert_eq([crowd.def.unit, f["environment.stage.width"].def.unit], ["m", "m"])
	var stage: Dictionary = s.doc["environment"]["stage"]
	for k in ["width", "depth", "height"]:
		assert_eq(f["environment.stage." + k].value, stage[k], k)
	for k in ["stairs", "ramp", "wings", "canopy", "skirt"]:
		assert_eq(f["environment.stage." + k].value, stage[k], k)
	assert_eq([f["environment.stage.stairs"].def.label, f["environment.stage.skirt"].value], ["Stairs", false], "outdoors no skirt")
	# The width and depth sliders run over the deck set's whole steps.
	var w: ParamField = f["environment.stage.width"]
	assert_eq([w.def.min_value, w.def.max_value], [2.0, 20.0], "metric: 2–20 m")
	s.set_setting("environment.deck_set", "imperial")
	p = _panel(s)
	w = p.fields["environment.stage.width"]
	var d: ParamField = p.fields["environment.stage.depth"]
	assert_near(w.def.min_value, 8 * 0.3048, 1e-9, "imperial: 8 ft")
	assert_near(w.def.max_value, 64 * 0.3048, 1e-9, "to 64 ft")
	assert_near(d.def.max_value, 48 * 0.3048, 1e-9, "depth to 48 ft")
	assert_eq(_shown(p.fields["environment.deck_set"]), "Imperial, 4 × 8 ft")
	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.mode", "floor")
	assert_eq(_choices(_panel(s).fields["environment.mode"]), ["Practice room", "Stage", "Outdoor"], "with the walls on, Floor reads Practice room")
	_free()


func test_kit_tab_rows_change_the_settings() -> void:
	var s := _store("outdoor")
	var tab := KitTab.new()
	_keep(tab)
	tab.build(s)
	var field := func(path: String) -> ParamField: return tab.settings_panel().fields.get(path)
	field.call("environment.outdoor.time").set_display_value("day")
	assert_eq(s.doc["environment"]["outdoor"]["time"], "day", "Time of day")
	field.call("environment.outdoor.crowd").set_display_value(field.call("environment.outdoor.crowd").to_display(80.0))
	assert_near(s.doc["environment"]["outdoor"]["crowd"], 80.0, 1e-6, "Crowd reaches")
	field.call("environment.stage.canopy").set_display_value(true)
	assert_true(s.doc["environment"]["stage"]["canopy"], "Roof canopy on")
	assert_eq(s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "roof_canopy").size(), 1, "and the canopy goes up")
	field.call("environment.stage.canopy").set_display_value(false)
	assert_eq(s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "roof_canopy").size(), 0, "and off takes it down")
	s.undo()
	assert_eq(s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "roof_canopy").size(), 1, "one undo puts it back up")
	assert_true(field.call("environment.stage.canopy").value, "and the row reads on again")
	field.call("environment.stage.top").set_display_value("carpet")
	assert_eq(s.doc["environment"]["stage"]["top"], "carpet", "Deck top")
	field.call("environment.deck_set").set_display_value("imperial")
	assert_eq(s.doc["environment"]["deck_set"], "imperial", "Deck set")
	assert_near(field.call("environment.stage.width").def.max_value, 64 * 0.3048, 1e-9, "the sliders laid out again for 4 ft steps")
	assert_near(field.call("environment.stage.width").value, s.doc["environment"]["stage"]["width"], 1e-9, "the width reads the stage laid out again")
	field.call("environment.stage.build").set_display_value("decks")
	assert_eq(s.doc["environment"]["stage"]["build"], "decks", "Build")
	assert_eq(_rows(tab.settings_panel()).has(RESTART), true, "the tab is laid out again for Deck by deck")
	field.call("environment.mode").set_display_value("stage")
	assert_eq(s.doc["environment"]["mode"], "stage", "Setting")
	assert_eq(_shown(field.call("environment.mode")), "Stage")
	_free()


## Deck by deck: the button lays the stage out from the sliders again, in
## place of the custom layout, in one undo step.
func test_start_again_from_the_sliders() -> void:
	var s := _store("stage", "decks")
	var tab := KitTab.new()
	_keep(tab)
	tab.build(s)
	var deck := _first(s, "stage_deck", "")
	assert_true(deck != "", "setup: a deck of the user's own")
	var front: Dictionary = KitDoc.find_item(s.doc, deck)["placement"].duplicate()
	s.remove(PackedStringArray([deck]))
	assert_true(KitDoc.find_item(s.doc, deck).is_empty(), "setup: a deck taken away")
	var custom := s.doc.duplicate(true)
	var b := _button(tab, RESTART)
	assert_true(b != null and b.is_visible_in_tree(), "the button is on the Kit tab")
	if b == null:
		return
	b.pressed.emit()
	var laid: Array = StageLayout.stage_specs(s.doc["environment"]).filter(func(sp: Dictionary) -> bool: return sp["type"] == "stage_deck")
	var decks: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "stage_deck" and it.get("built", "") != "riser")
	assert_eq(decks.size(), laid.size(), "the sliders' decks are back (%d of %d)" % [decks.size(), laid.size()])
	assert_true(decks.any(func(it: Dictionary) -> bool: return it["placement"] == front), "the deck taken away among them")
	assert_true(decks.all(func(it: Dictionary) -> bool: return not it.has("built")), "the user's own to move")
	s.undo()
	assert_eq(s.doc, custom, "one undo brings the custom layout back")
	_free()


## Rows show the doc's value after every change: a stage slider asked past
## what the hall leaves (12 m in a 12 m hall with the stairs on) ends at the
## snapped value, with the notice that says why.
func test_rows_follow_the_doc() -> void:
	var s := _store("stage")
	s.set_setting("environment.room.enabled", true)
	assert_eq(s.doc["environment"]["room"]["width"], 12.0, "setup: a 12 m hall")
	var tab := KitTab.new()
	_keep(tab)
	tab.build(s)
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var w: ParamField = tab.settings_panel().fields["environment.stage.width"]
	w.set_display_value(w.to_display(12.0))
	var width: float = s.doc["environment"]["stage"]["width"]
	assert_eq(width, 10.0, "the stairs need room: 10 m of decks")
	assert_true(tab.settings_panel().fields["environment.stage.width"] == w, "the same row, not a new one")
	assert_eq(w.value, width, "the row reads the doc's width")
	assert_near(w.slider.value, w.to_display(width), 1e-6, "and the handle ends there")
	assert_eq(notices, ["The stage stops at the hall's walls. Widen the hall on the Room tab."], "with the notice that says why")
	# Between two whole steps, the row snaps back too.
	w.set_display_value(w.to_display(8.3))
	assert_eq(s.doc["environment"]["stage"]["width"], 8.0)
	assert_eq(w.value, 8.0, "8.3 m reads 8 m")
	assert_near(w.slider.value, w.to_display(8.0), 1e-6)
	var r: ParamField = null
	s.set_setting("environment.riser.enabled", true)
	r = tab.settings_panel().fields["environment.riser.width"]
	r.set_display_value(r.to_display(2.4))
	assert_eq(s.doc["environment"]["riser"]["width"], 2.0)
	assert_eq(r.value, 2.0, "the riser's width reads its whole step too")
	_free()


## Every row is a full touch target, and nothing is cut short, on the
## tablet's 340 px column and a 360 dp phone.
func test_kit_tab_rows_are_finger_sized_and_fit() -> void:
	var was := TouchMode.on
	TouchMode.on = true
	var s := _store("outdoor")
	s.set_setting("environment.deck_set", "imperial")
	s.set_setting("environment.riser.enabled", true)
	var auto := _panel(s)
	var by_hand := _store("outdoor", "decks")
	by_hand.set_setting("environment.deck_set", "imperial")
	var decks := _panel(by_hand)
	TouchMode.on = was
	var theme := UiTheme.build_touch()
	for p: KitSettingsPanel in [auto, decks]:
		p.theme = theme
		var need := p.get_combined_minimum_size()
		assert_true(need.x <= 320.0, "fits the tablet's column inside its margins (needs %.0f px)" % need.x)
		p.size = Vector2(320.0, need.y)
		_lay_out(p)
		for c in p.get_children():
			if c is ParamField:
				var f := c as ParamField
				var ctl: Control = f.option if f.option != null else (f.check if f.check != null else f.slider)
				assert_true(f.size.y >= LayoutRules.TOUCH_TARGET and ctl.size.y >= LayoutRules.TOUCH_TARGET - 0.5,
					"'%s' is finger-sized (%.0f px)" % [f.def.label, ctl.size.y])
				if f.option != null:
					assert_true(f.option.size.x + 0.5 >= _whole_width(f.option, theme),
						"'%s' shows its longest choice whole (%.0f of %.0f px)" % [f.def.label, f.option.size.x, _whole_width(f.option, theme)])
			elif c is Button:
				assert_true((c as Button).size.y >= LayoutRules.TOUCH_TARGET, "'%s' is finger-sized" % (c as Button).text)
	assert_true(_button(decks, RESTART) != null, "setup: the Deck by deck tab has its button")
	_free()


## On the desktop the Kit settings sit in the 300 px Edit panel, each choice
## whole.
func test_kit_tab_fits_the_desktop_edit_panel() -> void:
	var s := _store("outdoor")
	s.set_setting("environment.deck_set", "imperial")
	var theme := UiTheme.build()
	var p := PropertiesPanel.new()
	p.theme = theme
	_keep(p)
	p.bind(s)
	assert_true(p.settings_panel() != null)
	assert_true(p.get_combined_minimum_size().x <= PropertiesPanel.WIDTH, "the Edit panel needs %.0f px" % p.get_combined_minimum_size().x)
	p.size = Vector2(PropertiesPanel.WIDTH, 900.0)
	_lay_out(p)
	for c in p.settings_panel().get_children():
		if c is ParamField and (c as ParamField).option != null:
			var f := c as ParamField
			assert_true(f.option.size.x + 0.5 >= _whole_width(f.option, theme),
				"'%s' shows its longest choice whole (%.0f of %.0f px)" % [f.def.label, f.option.size.x, _whole_width(f.option, theme)])
	_free()


# --- Edit, for a built deck ----------------------------------------------

func test_selecting_a_built_deck_opens_the_stage_settings() -> void:
	var s := _store("stage")
	s.set_setting("environment.riser.enabled", true)
	var p := PropertiesPanel.new()
	_keep(p)
	p.bind(s)
	var deck := _first(s, "stage_deck", "stage")
	assert_true(deck != "", "setup: a deck built for you")
	p.show_selection(PackedStringArray([deck]))
	assert_true(p.settings_panel() != null, "a built deck shows the Kit settings")
	assert_has(_labels(p), NOTE, "with the note")
	assert_true(p.settings_panel().fields.has("environment.stage.width"), "the stage's sliders among them")
	assert_true(p.field("size") == null, "not the deck's own settings")
	var riser := _first(s, "stage_deck", "riser")
	assert_true(riser != "", "setup: a riser deck")
	p.show_selection(PackedStringArray([riser]))
	assert_true(p.settings_panel() != null, "a riser deck shows the Kit settings, where its rows are")
	assert_false(_labels(p).has(NOTE), "but not the note: Deck by deck doesn't free a riser deck either")
	var stairs := _first(s, "stage_stairs", "stage")
	p.show_selection(PackedStringArray([stairs]))
	assert_true(p.settings_panel() == null and not _labels(p).has(NOTE), "built stairs keep their own page")
	# Deck by deck, the stage's decks are the user's own: their own settings.
	s.set_setting("environment.stage.build", "decks")
	var own := _first(s, "stage_deck", "")
	p.show_selection(PackedStringArray([own]))
	assert_true(p.settings_panel() == null and p.field("size") != null, "a deck of your own shows its own settings")
	assert_false(_labels(p).has(NOTE))
	# The riser's decks follow its settings in either way of building.
	p.show_selection(PackedStringArray([_first(s, "stage_deck", "riser")]))
	assert_true(p.settings_panel() != null, "a riser deck Deck by deck shows the Kit settings")
	assert_false(_labels(p).has(NOTE), "without the note")
	_free()


## Built for you's stairs, ramp and PA wings keep their own Edit page, with
## a note of their own above it: built from the stage settings, freed by
## Deck by deck. Not the deck's note; and Deck by deck, no note.
func test_built_stairs_ramp_and_wings_show_their_note() -> void:
	var s := _store("stage")
	s.set_setting("environment.stage.ramp", true)
	s.set_setting("environment.stage.wings", true)
	var p := PropertiesPanel.new()
	_keep(p)
	p.bind(s)
	for type_id in ["stage_stairs", "loading_ramp", "pa_wing"]:
		var id := _first(s, type_id, "stage")
		assert_true(id != "", "setup: a built %s" % type_id)
		p.show_selection(PackedStringArray([id]))
		assert_has(_labels(p), PIECE_NOTE, "%s: the note" % type_id)
		assert_false(_labels(p).has(NOTE), "%s: not the deck's" % type_id)
		assert_true(p.settings_panel() == null and p.field("height") != null, "%s: its own page" % type_id)
	p.show_selection(PackedStringArray([_first(s, "stage_deck", "stage")]))
	assert_false(_labels(p).has(PIECE_NOTE), "a built deck has the deck's note")
	var stairs := _first(s, "stage_stairs", "stage")
	p.show_selection(PackedStringArray([stairs]))
	s.set_setting("environment.stage.build", "decks")
	p.refresh()
	assert_eq(_first(s, "stage_stairs", ""), stairs, "setup: the same stairs, now your own")
	assert_false(_labels(p).has(PIECE_NOTE), "Deck by deck the note goes")
	_free()


## On touch the Edit tab shows only a hint with nothing selected; a built
## deck selected from there still opens the stage's settings, with the note.
func test_on_touch_a_built_deck_opens_the_stage_settings() -> void:
	var s := _store("stage")
	var p := PropertiesPanel.new()
	p.kit_when_empty = false
	_keep(p)
	p.bind(s)
	assert_true(p.settings_panel() == null and _labels(p).has("Tap a piece to edit it."), "setup: nothing selected, the hint")
	p.show_selection(PackedStringArray([_first(s, "stage_deck", "stage")]))
	assert_true(p.settings_panel() != null, "a built deck opens the Kit settings")
	assert_has(_labels(p), NOTE, "with the note")
	assert_false(_labels(p).has("Tap a piece to edit it."), "in place of the hint")
	_free()


## Main's wiring of the selection, for a panel: Interaction owns it, the
## panel shows it, and every change keeps what it can of it (Interaction.kept),
## then refreshes the panel. Returns the Interaction; _unwire undoes it.
func _wire(s: KitStore, p: PropertiesPanel) -> Interaction:
	var inter := Interaction.new()
	inter.store = s
	inter.selection_changed.connect(p.show_selection)
	var follow := func(reason: String) -> void:
		var kept := inter.kept(reason)
		if kept != inter.selection:
			inter.select(kept)
		p.refresh()
	inter.set_meta("follow", follow)
	s.changed.connect(follow)
	return inter


func _unwire(s: KitStore, inter: Interaction) -> void:
	s.changed.disconnect(inter.get_meta("follow"))
	inter.free()


func _stage_decks(s: KitStore) -> Array:
	return s.doc["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == "stage" and it["type"] == "stage_deck")


## The stage's settings page outlives a stage slider that takes decks away,
## the selected one among them: the selection moves to a deck still there
## (Interaction.kept), so the same page, and the slider on it, stay up. On
## the desktop and on touch; with the deck clicked while Built for you, and
## with one clicked Deck by deck that an undo then builds for you again (also
## after a redo). No redo builds a selected deck for you: the way to Built
## for you lays new decks.
func test_the_stage_page_outlives_a_slider_that_takes_its_deck() -> void:
	for touch in [false, true]:
		for path in ["clicked", "undo", "redo, then undo"]:
			var s := _store("stage")
			var last: String = _stage_decks(s)[-1]["id"]
			if path != "clicked":
				s.set_setting("environment.stage.build", "decks")
			if path == "redo, then undo":
				s.undo()
				s.redo()
			var p := PropertiesPanel.new()
			p.kit_when_empty = not touch
			_keep(p)
			p.bind(s)
			var inter := _wire(s, p)
			var at := "touch %s, %s:" % [touch, path]
			inter.select(PackedStringArray([last]))
			if path != "clicked":
				assert_true(p.field("size") != null, "%s setup: the deck is your own, on its own page" % at)
				s.undo()
				assert_eq(s.doc["environment"]["stage"]["build"], "auto", "%s setup: built for you again" % at)
				assert_eq(p.selection, PackedStringArray([last]), "%s setup: the deck still selected" % at)
			var decks := _stage_decks(s)
			var page := p.settings_panel()
			assert_eq(s.doc["environment"]["stage"]["width"], 8.0, "%s setup: an 8 m stage" % at)
			assert_true(decks[-1]["id"] == last and page != null, "%s setup: the last deck selected, its page the stage's settings" % at)
			if page == null:
				_unwire(s, inter)
				_free()
				continue
			var w: ParamField = page.fields["environment.stage.width"]
			w.edit_started.emit()
			w.set_display_value(w.to_display(6.0))
			var left := _stage_decks(s)
			assert_true(left.size() < decks.size() and KitDoc.index_of(s.doc, last) < 0, "%s setup: 8 → 6 m takes the last deck away (%d → %d)" % [at, decks.size(), left.size()])
			assert_eq(p.selection.size(), 1, "%s still one piece selected" % at)
			var now := KitDoc.find_item(s.doc, p.selection[0]) if p.selection.size() == 1 else {}
			assert_true(now.get("type", "") == "stage_deck" and now.get("built", "") == "stage", "%s a deck that is still there" % at)
			assert_true(p.settings_panel() == page, "%s the same page stays up" % at)
			assert_true(page.fields.get("environment.stage.width") == w and w.is_inside_tree(), "%s and the slider on it" % at)
			assert_eq(w.value, 6.0, "%s reading the new width" % at)
			w.set_display_value(w.to_display(4.0))
			assert_true(p.settings_panel() == page, "%s a second step keeps it too" % at)
			w.edit_finished.emit()
			s.undo()
			assert_eq(s.doc["environment"]["stage"]["width"], 8.0, "%s one undo takes the drag back" % at)
			assert_true(p.settings_panel() == page and KitDoc.index_of(s.doc, p.selection[0]) >= 0, "%s the page still up, on a deck that is there" % at)
			_unwire(s, inter)
			_free()


## A kit opened from a file starts with nothing selected, as a new kit does:
## a built deck selected before doesn't hand its selection to one in the
## kit opened, whether that kit is another or the same one saved.
func test_after_open_nothing_is_selected() -> void:
	var path := OS.get_user_data_dir().path_join("test_stage_ui_open.drumkit.json")
	for same in [false, true]:
		var s := _store("stage")
		var other := _store("outdoor")
		var p := PropertiesPanel.new()
		_keep(p)
		p.bind(s)
		var inter := _wire(s, p)
		var files := FileActions.new()
		files.bind(s)
		assert_eq(KitFile.save(path, s.doc if same else other.doc), OK, "setup: saved")
		inter.select(PackedStringArray([_stage_decks(s)[-1]["id"]]))
		assert_true(p.settings_panel() != null, "setup: a built deck selected")
		assert_eq(files.open_path(path), "", "setup: opened")
		assert_eq(inter.selection, PackedStringArray(), "the %s kit opened: nothing selected" % ("same" if same else "other"))
		assert_true(p.settings_panel() != null and not _labels(p).has(NOTE), "the panel back to the Kit settings")
		files.new_kit()
		assert_eq(inter.selection, PackedStringArray(), "a new kit: nothing selected")
		files.free()
		_unwire(s, inter)
		_free()
	DirAccess.remove_absolute(path)


## A selected piece that an edit leaves in the kit stays selected; one gone
## is dropped, unless Built for you laid it out and a piece of its kind and
## type is left, which takes its place (the last one of them not already
## selected).
func test_the_selection_after_a_re_lay() -> void:
	var s := _store("stage")
	var decks: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == "stage" and it["type"] == "stage_deck")
	var last: String = decks[-1]["id"]
	var first: String = decks[0]["id"]
	var snare := _first(s, "snare_drum", "")
	var ids := PackedStringArray([first, last, snare])
	var built := Interaction.built_of(s.doc, ids)
	assert_eq(built, {first: "stage/stage_deck", last: "stage/stage_deck"}, "only the pieces built for you are noted")
	s.set_setting("environment.stage.width", 6.0)
	var left: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == "stage" and it["type"] == "stage_deck")
	var kept := Interaction.kept_after(s.doc, ids, built)
	assert_eq(kept, PackedStringArray([first, left[-1]["id"], snare]), "the last deck left takes the gone one's place")
	s.remove(PackedStringArray([snare]))
	assert_eq(Interaction.kept_after(s.doc, ids, built), PackedStringArray([first, left[-1]["id"]]), "a piece removed is dropped")
	s.set_setting("environment.mode", "floor")
	assert_eq(Interaction.kept_after(s.doc, ids, built), PackedStringArray(), "no decks left: nothing in their place")


# --- the catalog ---------------------------------------------------------

func test_catalog_stage_entries_off_in_built_for_you() -> void:
	var cat := CatalogPanel.new()
	_keep(cat)
	cat.set_stage_shown(true)
	cat.set_stage_build("auto")
	var deck := cat.entry_for("stage_deck")
	var truss := cat.entry_for("box_truss")
	assert_true(deck.disabled, "Decks are off in Built for you")
	assert_eq(deck.tooltip_text, BY_HAND_TIP)
	assert_false(truss.disabled, "the truss is on in Built for you")
	assert_eq(truss.tooltip_text, PartRegistry.get_type("box_truss").description)
	cat.set_stage_build("decks")
	assert_false(deck.disabled, "Decks are on Deck by deck")
	assert_eq(deck.tooltip_text, PartRegistry.get_type("stage_deck").description)
	assert_false(truss.disabled, "and the truss still")
	_free()


func test_catalog_stage_subsections_in_order() -> void:
	var cat := CatalogPanel.new()
	_keep(cat)
	cat.set_stage_shown(true)
	var headers := []
	for b in cat.find_children("*", "Button", true, false):
		if (b as Button).theme_type_variation == &"HeaderRow":
			headers.append((b as Button).text)
	var at := headers.find("Stage")
	assert_true(at >= 0, "setup: a Stage section")
	assert_eq(headers.slice(at + 1, at + 5), ["Decks", "Steps & ramps", "Truss & rigging", "Canopy & scrim"])
	_free()
