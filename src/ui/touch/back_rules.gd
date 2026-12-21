class_name BackRules
## What Android's Back button or gesture does: the first of these that
## applies.

static func action(state: Dictionary) -> String:
	if state.get("popup_open", false):
		return "close_popup"
	if state.get("dragging", false):
		return "cancel_drag"
	if state.get("measuring", false):
		return "stop_measuring"
	if state.get("panel_open", false):
		return "close_panel"
	return "quit"
