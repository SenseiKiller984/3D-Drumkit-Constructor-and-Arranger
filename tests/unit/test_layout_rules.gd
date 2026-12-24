extends TestCase

func test_choose_layout() -> void:
	assert_eq(LayoutRules.choose(Vector2(412, 915), true), "phone")
	assert_eq(LayoutRules.choose(Vector2(915, 412), true), "phone")
	assert_eq(LayoutRules.choose(Vector2(800, 1280), true), "phone", "tablet upright")
	assert_eq(LayoutRules.choose(Vector2(1280, 800), true), "tablet")
	assert_eq(LayoutRules.choose(Vector2(900, 560), true), "tablet")
	assert_eq(LayoutRules.choose(Vector2(899, 560), true), "phone")
	assert_eq(LayoutRules.choose(Vector2(900, 559), true), "phone")
	assert_eq(LayoutRules.choose(Vector2(1600, 900), false), "desktop")
	assert_eq(LayoutRules.choose(Vector2(640, 480), false), "desktop")
	assert_eq(LayoutRules.choose(Vector2(1600, 900), false, "phone"), "phone")
	assert_eq(LayoutRules.choose(Vector2(412, 915), true, "desktop"), "desktop")
	assert_eq(LayoutRules.choose(Vector2(412, 915), true, "bogus"), "phone", "unknown forced value ignored")

func test_portrait() -> void:
	assert_true(LayoutRules.portrait(Vector2(412, 915)))
	assert_false(LayoutRules.portrait(Vector2(915, 412)))
	assert_false(LayoutRules.portrait(Vector2(500, 500)))

func test_ui_scale() -> void:
	assert_near(LayoutRules.ui_scale(2.625, 420), 2.625)
	assert_near(LayoutRules.ui_scale(1.0, 420), 2.625, 1e-4, "density from dpi when the OS gives 1")
	assert_near(LayoutRules.ui_scale(1.0, 0), 1.0)
	assert_near(LayoutRules.ui_scale(1.0, 96), 1.0, 1e-4, "never below 1")
	assert_near(LayoutRules.ui_scale(6.0, 960), 4.0, 1e-4, "never above 4")
	assert_near(LayoutRules.ui_scale(2.625, 420, 1.5), 1.5, 1e-4, "forced wins")

## Godot's Android screen scale is a rounded density bucket, then capped so a
## 760 x 570 window fits: 1.894 on a 1080 x 2400, 420 dpi phone. The dpi is
## Android's own density, unrounded.
func test_ui_scale_on_android_uses_the_dpi() -> void:
	assert_near(LayoutRules.ui_scale(1.894, 420, 0.0, true), 2.625)
	assert_near(LayoutRules.ui_scale(2.0, 320, 0.0, true), 2.0)
	assert_near(LayoutRules.ui_scale(1.5, 280, 0.0, true), 1.75)
	assert_near(LayoutRules.ui_scale(1.894, 0, 0.0, true), 1.894, 1e-4, "no dpi: the OS scale")
	assert_near(LayoutRules.ui_scale(1.894, 420, 1.5, true), 1.5, 1e-4, "forced wins")

func test_safe_margins() -> void:
	var m := LayoutRules.safe_margins(Rect2i(0, 0, 1080, 2400), Rect2i(0, 120, 1080, 2190), 3.0)
	assert_near(m["top"], 40.0)
	assert_near(m["bottom"], 30.0)
	assert_near(m["left"], 0.0)
	assert_near(m["right"], 0.0)
	var none := LayoutRules.safe_margins(Rect2i(0, 0, 1080, 2400), Rect2i(), 3.0)
	assert_eq([none["left"], none["top"], none["right"], none["bottom"]], [0.0, 0.0, 0.0, 0.0], "no safe area reported")

func test_render_scale() -> void:
	assert_near(LayoutRules.render_scale(Vector2i(400, 800), Vector2(1050, 2100)), 2.0, 1e-4, "capped at 2")
	assert_near(LayoutRules.render_scale(Vector2i(1050, 2100), Vector2(1050, 2100)), 1.0)
	assert_near(LayoutRules.render_scale(Vector2i(700, 1400), Vector2(1050, 2100)), 1.5)

func test_touch_mode_detect_on_desktop() -> void:
	assert_false(TouchMode.detect({}))
	assert_true(TouchMode.detect({"touch": true}))

func test_the_view_renders_at_the_screen_pixel_count() -> void:
	var was := TouchMode.scale
	TouchMode.scale = 1.0
	var c := SubViewportContainer.new()
	c.stretch = true
	var v := SubViewport.new()
	c.add_child(v)
	Engine.get_main_loop().root.add_child(c)
	TouchMode.keep_render_scale(c, v)
	c.size = Vector2(412, 799)
	assert_eq(v.size, Vector2i(412, 799))
	assert_near(v.scaling_3d_scale, 1.0, 1e-6, "one screen pixel per logical pixel: no extra 3D pixels")
	TouchMode.scale = 1.5
	c.size = Vector2(800, 600)
	assert_near(v.scaling_3d_scale, 1.5, 1e-6, "a 1.5x screen renders the 3D at 1.5x")
	TouchMode.scale = was
	c.free()


func test_tablet_has_a_mics_tab_and_phone_keeps_six() -> void:
	assert_eq(LayoutRules.PHONE_TABS.size(), 6)
	var tablet: Array = LayoutRules.TABLET_TABS.map(func(t: Dictionary) -> String: return t["id"])
	assert_has(tablet, "mics")
	assert_eq(tablet.find("mics"), tablet.find("room") + 1, "after Room")
