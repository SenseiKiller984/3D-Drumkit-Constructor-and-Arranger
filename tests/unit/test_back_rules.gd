extends TestCase

func test_order() -> void:
	var all := {"popup_open": true, "dragging": true, "measuring": true, "panel_open": true}
	assert_eq(BackRules.action(all), "close_popup")
	all["popup_open"] = false
	assert_eq(BackRules.action(all), "cancel_drag")
	all["dragging"] = false
	assert_eq(BackRules.action(all), "stop_measuring")
	all["measuring"] = false
	assert_eq(BackRules.action(all), "close_panel")
	all["panel_open"] = false
	assert_eq(BackRules.action(all), "quit")
	assert_eq(BackRules.action({}), "quit")
