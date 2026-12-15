extends TestCase
## The Quality settings store and the rules for which switches are available.


func _fresh(tag: String) -> AppSettings:
	var s := AppSettings.new()
	s.path = "user://test-settings-%s.cfg" % tag
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.path))
	return s


func test_defaults_when_no_file() -> void:
	var s := _fresh("defaults")
	s.load_file()
	for k in AppSettings.DEFAULTS:
		assert_eq(s.get_value(k), AppSettings.DEFAULTS[k], k)
	assert_eq(s.effects().size(), 8)


func test_round_trip() -> void:
	var s := _fresh("round")
	s.load_file()
	s.set_value("detail", "high")
	s.set_value("bounced_light", true)
	var t := AppSettings.new()
	t.path = s.path
	t.load_file()
	assert_eq(t.get_value("detail"), "high")
	assert_eq(t.get_value("bounced_light"), true)
	assert_eq(t.get_value("glow"), true)


func test_garbled_values_fall_back_per_key() -> void:
	var s := _fresh("garbled")
	var cf := ConfigFile.new()
	cf.set_value("quality", "detail", "ultra")
	cf.set_value("quality", "glow", "yes")
	cf.set_value("quality", "soft_shadows", false)
	cf.set_value("quality", "extra", 1)
	cf.save(s.path)
	s.load_file()
	assert_eq(s.get_value("detail"), "normal")
	assert_eq(s.get_value("glow"), true)
	assert_eq(s.get_value("soft_shadows"), false)
	assert_eq(s.get_value("extra"), null)


func test_unreadable_file_gives_defaults() -> void:
	var s := _fresh("unreadable")
	var f := FileAccess.open(s.path, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0, 0xff, 0x5b]) + "quality\nnot = = ini".to_utf8_buffer())
	f.close()
	s.load_file()
	for k in AppSettings.DEFAULTS:
		assert_eq(s.get_value(k), AppSettings.DEFAULTS[k], k)
	# A truncated text file (cut off mid-write) is just as harmless.
	f = FileAccess.open(s.path, FileAccess.WRITE)
	f.store_string("[quality]\ndetail=\"hi")
	f.close()
	s.load_file()
	assert_eq(s.get_value("detail"), "normal", "truncated file")


func test_set_value_emits_once_and_ignores_unknown() -> void:
	var s := _fresh("emit")
	s.load_file()
	var seen: Array[String] = []
	s.changed.connect(func(k: String) -> void: seen.append(k))
	s.set_value("glow", false)
	s.set_value("glow", false)
	s.set_value("nope", 1)
	s.set_value("detail", "ultra")
	s.set_value("glow", "no")
	assert_eq(seen, ["glow"] as Array[String])
	assert_eq(s.get_value("detail"), "normal")


func test_args_override_without_saving() -> void:
	var s := _fresh("args")
	s.load_file()
	s.apply_args({"quality": "low"})
	assert_true(s.read_only, "overrides make the run read-only")
	for k in AppSettings.EFFECTS:
		assert_eq(s.get_value(k), false, k)
	assert_eq(s.save_file(), OK)
	assert_false(FileAccess.file_exists(s.path), "nothing written")
	var t := _fresh("args2")
	t.apply_args({"detail": "high", "effects": "glow,bounced_light,warp_drive"})
	assert_eq(t.get_value("detail"), "high")
	for k in AppSettings.EFFECTS:
		assert_eq(t.get_value(k), k == "glow" or k == "bounced_light", k)
	t.apply_args({"effects": "all"})
	for k in AppSettings.EFFECTS:
		assert_eq(t.get_value(k), true, k)
	t.apply_args({"effects": "none"})
	for k in AppSettings.EFFECTS:
		assert_eq(t.get_value(k), false, k)
	t.set_value("glow", true)
	assert_false(FileAccess.file_exists(t.path), "menu changes during an override run are not saved")
	var u := _fresh("args3")
	u.apply_args({"view": "front"})
	assert_false(u.read_only, "unrelated arguments change nothing")


func test_unavailable_reasons() -> void:
	assert_eq(QualityRules.unavailable_reason("ambient_occlusion", "gl_compatibility", "high"), QualityRules.NO_GPU_REASON)
	assert_eq(QualityRules.unavailable_reason("bounced_light", "mobile", "normal"), QualityRules.NO_GPU_REASON)
	assert_eq(QualityRules.unavailable_reason("live_reflections", "forward_plus", "normal"), QualityRules.NEEDS_HIGH_REASON)
	assert_eq(QualityRules.unavailable_reason("glow", "gl_compatibility", "normal"), "")
	assert_eq(QualityRules.unavailable_reason("live_reflections", "forward_plus", "high"), "")
	assert_eq(QualityRules.unavailable_reason("screen_reflections", "forward_plus", "normal"), "")
