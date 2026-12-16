extends TestCase
## The eight Quality effect switches as the 3D view applies them.


func _all(on: bool) -> Dictionary:
	var fx := {}
	for k in AppSettings.EFFECTS:
		fx[k] = on
	return fx


func _with(key: String) -> Dictionary:
	var fx := _all(false)
	fx[key] = true
	return fx


func test_defaults_match_todays_high_quality_lighting() -> void:
	var sv := StageView.new()
	var vp := SubViewport.new()
	sv.apply_effects(AppSettings.DEFAULTS, "forward_plus", vp)
	var e := sv.environment()
	assert_true(e.ssao_enabled and e.ssil_enabled and e.ssr_enabled and e.glow_enabled, "today's four on")
	assert_false(e.sdfgi_enabled, "no GI by default")
	assert_near(e.glow_intensity, 0.25)
	assert_near(sv.sun().light_angular_distance, 0.6)
	assert_near(sv.sun().shadow_blur, 1.5)
	for s in sv.spots():
		assert_near(s.light_size, 0.25)
	assert_eq(vp.msaa_3d, Viewport.MSAA_4X)
	assert_eq(vp.screen_space_aa, Viewport.SCREEN_SPACE_AA_DISABLED)
	assert_eq(sv.shadow_settings(), {"directional_atlas": 4096, "soft_quality": 4, "positional_atlas": 2048, "sun_max_distance": 12.0})
	assert_eq(vp.positional_shadow_atlas_size, 2048, "today's viewport default")
	assert_false(sv.live_reflections)
	sv.free()
	vp.free()


func test_all_off_matches_todays_low_quality() -> void:
	var sv := StageView.new()
	sv.apply_effects(_all(false), "forward_plus")
	var e := sv.environment()
	assert_false(e.ssao_enabled or e.ssil_enabled or e.ssr_enabled or e.glow_enabled or e.sdfgi_enabled, "all off")
	assert_near(sv.sun().light_angular_distance, 0.0)
	assert_near(sv.sun().shadow_blur, 1.0)
	for s in sv.spots():
		assert_near(s.light_size, 0.0)
	sv.free()


func test_heavy_switches() -> void:
	var sv := StageView.new()
	var vp := SubViewport.new()
	sv.apply_effects(_with("bounced_light"), "forward_plus", vp)
	assert_true(sv.environment().sdfgi_enabled, "bounced light is SDFGI")
	assert_near(sv.environment().sdfgi_min_cell_size, 0.05)
	sv.apply_effects(_with("smooth_edges"), "forward_plus", vp)
	assert_eq(vp.msaa_3d, Viewport.MSAA_8X)
	assert_eq(vp.screen_space_aa, Viewport.SCREEN_SPACE_AA_SMAA)
	sv.apply_effects(_with("sharper_shadows"), "forward_plus", vp)
	assert_eq(sv.shadow_settings(), {"directional_atlas": 8192, "soft_quality": 5, "positional_atlas": 8192, "sun_max_distance": 8.0})
	assert_eq(vp.positional_shadow_atlas_size, 8192)
	assert_near(sv.sun().directional_shadow_max_distance, 8.0)
	sv.apply_effects(_with("live_reflections"), "forward_plus", vp)
	assert_true(sv.live_reflections, "live reflections recorded for the reflection rig")
	assert_eq(vp.msaa_3d, Viewport.MSAA_4X, "switches turn back off")
	sv.free()
	vp.free()


func test_compatibility_renderer_never_enables_unsupported() -> void:
	var sv := StageView.new()
	var vp := SubViewport.new()
	sv.apply_effects(_all(true), "gl_compatibility", vp)
	var e := sv.environment()
	assert_false(e.ssao_enabled or e.ssil_enabled or e.ssr_enabled or e.sdfgi_enabled, "Forward+ only effects stay off")
	assert_true(e.glow_enabled, "glow works there")
	assert_eq(vp.msaa_3d, Viewport.MSAA_8X)
	assert_eq(vp.screen_space_aa, Viewport.SCREEN_SPACE_AA_DISABLED, "no SMAA outside Forward+/Mobile")
	sv.free()
	vp.free()


## The view's own first setup already follows the renderer it is given, so on
## Compatibility the Forward+ only effects are not switched on even before the
## app applies the saved switches.
func test_first_setup_follows_the_renderer() -> void:
	var sv := StageView.new("gl_compatibility")
	var e := sv.environment()
	assert_false(e.ssao_enabled or e.ssil_enabled or e.ssr_enabled or e.sdfgi_enabled, "Forward+ only effects stay off from the start")
	assert_true(e.glow_enabled, "glow, which works there, is on")
	sv.free()
	var plus := StageView.new("forward_plus")
	assert_true(plus.environment().ssr_enabled and plus.environment().ssil_enabled, "Forward+ gets the defaults")
	plus.free()
