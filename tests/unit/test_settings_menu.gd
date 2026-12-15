extends TestCase
## Settings ▸ Quality: the items, what pressing them does, and greying.


func _menu(renderer := "forward_plus") -> SettingsMenu:
	var s := AppSettings.new()
	s.read_only = true
	var m := SettingsMenu.new()
	m.renderer = renderer
	m.bind(s)
	return m


func test_menu_lists_quality_then_effects() -> void:
	var m := _menu()
	assert_eq(m.text, "Settings")
	var pm := m.get_popup()
	var texts: Array[String] = []
	var seps: Array[String] = []
	for i in pm.item_count:
		if pm.is_item_separator(i):
			seps.append(pm.get_item_text(i))
		else:
			texts.append(pm.get_item_text(i))
	assert_eq(seps, ["Quality", "Effects"] as Array[String])
	assert_eq(texts, ["Normal", "High detail", "Soft shadows", "Ambient occlusion", "Screen reflections", "Glow",
		"Sharper shadows (heavy)", "Live reflections (heavy)", "Bounced light (heavy)", "Extra-smooth edges (heavy)"] as Array[String])
	assert_false(pm.hide_on_checkable_item_selection, "menu stays open while ticking")
	m.free()


func test_pressing_items_updates_settings() -> void:
	var m := _menu()
	assert_true(m.item_state("normal")["checked"])
	m.choose(SettingsMenu.ID_HIGH)
	assert_eq(m.settings.get_value("detail"), "high")
	assert_true(m.item_state("high")["checked"])
	assert_false(m.item_state("normal")["checked"])
	m.choose(10 + AppSettings.EFFECTS.find("bounced_light"))
	assert_eq(m.settings.get_value("bounced_light"), true)
	assert_true(m.item_state("bounced_light")["checked"])
	m.choose(10 + AppSettings.EFFECTS.find("glow"))
	assert_eq(m.settings.get_value("glow"), false)
	assert_false(m.item_state("glow")["checked"])
	m.free()


func test_live_reflections_greyed_in_normal() -> void:
	var m := _menu()
	var st := m.item_state("live_reflections")
	assert_true(st["disabled"])
	assert_eq(st["tooltip"], QualityRules.NEEDS_HIGH_REASON)
	m.choose(SettingsMenu.ID_HIGH)
	assert_false(m.item_state("live_reflections")["disabled"])
	m.free()


func test_compatibility_greys_unsupported() -> void:
	var m := _menu("gl_compatibility")
	for k in ["ambient_occlusion", "screen_reflections", "bounced_light"]:
		assert_true(m.item_state(k)["disabled"], k)
		assert_eq(m.item_state(k)["tooltip"], QualityRules.NO_GPU_REASON, k)
	assert_false(m.item_state("glow")["disabled"])
	m.free()


func test_heavy_tooltips_warn() -> void:
	var m := _menu()
	m.choose(SettingsMenu.ID_HIGH)
	for k in AppSettings.HEAVY:
		assert_true(str(m.item_state(k)["tooltip"]).contains("strong graphics cards"), k)
	m.free()
