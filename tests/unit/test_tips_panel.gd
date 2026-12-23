extends TestCase
## The Tips page: a view of what show_tips was last given. It asks main.gd to
## show or fix a tip and sets importances in the store.

var _made: Array[Node] = []


func _keep(n: Node) -> void:
	Engine.get_main_loop().root.add_child(n)
	_made.append(n)


func _free() -> void:
	for n in _made:
		n.queue_free()
	_made.clear()


func _store() -> KitStore:
	return KitStore.new(StarterKits.build("Rock 5-piece"))


func _panel(store: KitStore = null) -> TipsPanel:
	var p := TipsPanel.new()
	_keep(p)
	p.build(store if store != null else _store())
	return p


func _of_type(doc: Dictionary, type: String) -> String:
	for it in doc["items"]:
		if it["type"] == type:
			return it["id"]
	return ""


func _tip(text: String, ids: Array, fix: bool, locked: bool = false) -> Dictionary:
	return {"kind": "reach", "ids": PackedStringArray(ids), "text": text, "rank": 1.0, "locked": locked,
		"fix": [{"id": "a"}] if fix else []}


## A room tip has no ids and no "locked" key.
func _room_tip() -> Dictionary:
	return {"kind": "room", "ids": PackedStringArray(), "text": "Move the kit.", "rank": 0.0, "fix": [{"spot": true}]}


func _pieces(store: KitStore, ids: Array) -> Array:
	return ids.map(func(id): return {"id": id, "label": "Piece " + id,
		"importance": Importance.of(store.doc, KitDoc.find_item(store.doc, id))})


func _result(tips: Array = [], pieces: Array = [], has_body: bool = true) -> Dictionary:
	return {"has_body": has_body, "effort": 62.4, "after": -1.0, "tips": tips, "pieces": pieces}


## The texts of the labels on show, top to bottom.
func _labels(n: Node) -> Array:
	var out := []
	for l in n.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree():
			out.append((l as Label).text)
	return out


func test_effort_lines() -> void:
	assert_eq(TipsPanel.effort_line(62.4, -1.0), "Effort: 62 → …")
	assert_eq(TipsPanel.effort_line(62.4, 47.6), "Effort: 62 → 48 after all fixes")
	assert_eq(TipsPanel.effort_line(0.0, 0.0), "Effort: 0")
	assert_eq(TipsPanel.effort_line(62.4, 62.4), "Effort: 62")
	# A drop that rounds to nothing says nothing.
	assert_eq(TipsPanel.effort_line(62.3, 61.6), "Effort: 62")
	assert_eq(TipsPanel.effort_line(62.3, 61.4), "Effort: 62 → 61 after all fixes")


func test_the_page_reads_in_order() -> void:
	var s := _store()
	var ride := _of_type(s.doc, "ride_cymbal")
	var p := _panel(s)
	p.show_tips(_result([_tip("One.", [ride], true)], _pieces(s, [ride])))
	assert_eq(p.effort_text(), "Effort: 62 → …")
	assert_eq(_labels(p), ["Effort: 62 → …", TipsPanel.CAPTION, "One.", TipsPanel.PIECES_TITLE, "Piece " + ride])
	var r := _result([], _pieces(s, [ride]))
	r["after"] = 47.6
	p.show_tips(r)
	assert_eq(p.effort_text(), "Effort: 62 → 48 after all fixes")
	_free()


func test_tip_rows_show_and_fix() -> void:
	var p := _panel()
	p.show_tips(_result([_tip("One.", ["a"], true), _tip("Two.", ["b"], false), _room_tip()]))
	var shown := []
	var fixed := []
	p.show_requested.connect(func(i: int) -> void: shown.append(i))
	p.fix_requested.connect(func(i: int) -> void: fixed.append(i))
	assert_eq(p.tip_row(0)["label"].text, "One.")
	assert_true(p.tip_row(0)["fix"].visible, "a fix shows Fix")
	assert_false(p.tip_row(1)["fix"].visible, "no fix, no Fix")
	assert_eq(p.tip_row(2)["show"], null, "the room tip has no piece to show")
	assert_true(p.tip_row(2)["fix"].visible)
	assert_false(_labels(p).has(Arrangement.LOCKED))
	p.tip_row(1)["show"].pressed.emit()
	p.tip_row(0)["fix"].pressed.emit()
	assert_eq(shown, [1])
	assert_eq(fixed, [0])
	_free()


func test_locked_tip_says_so() -> void:
	var p := _panel()
	p.show_tips(_result([_tip("One.", ["a"], true, true)]))
	assert_false(p.tip_row(0)["fix"].visible)
	assert_true(p.tip_row(0)["show"].visible)
	var labels := _labels(p)
	assert_eq(labels[labels.find("One.") + 1], Arrangement.LOCKED)
	_free()


func test_empty_and_no_throne_lines() -> void:
	var s := _store()
	var ride := _of_type(s.doc, "ride_cymbal")
	var p := _panel(s)
	p.show_tips(_result())
	assert_eq(_labels(p), ["Effort: 62 → …", TipsPanel.CAPTION, Arrangement.NO_TIPS])
	p.show_tips(_result([], [], false))
	assert_eq(_labels(p), [Arrangement.NO_THRONE])
	assert_eq(p.effort_text(), "")
	p.show_tips(_result([], _pieces(s, [ride]), false))
	assert_eq(_labels(p), [Arrangement.NO_THRONE, TipsPanel.PIECES_TITLE, "Piece " + ride], "the list is still there")
	_free()


func test_importance_list_sets_the_store() -> void:
	var s := _store()
	var ride := _of_type(s.doc, "ride_cymbal")
	var p := _panel(s)
	p.show_tips(_result([], _pieces(s, [ride])))
	var choice := p.importance_choice(ride)
	assert_true(choice != null)
	assert_eq(choice.item_count, 4)
	for i in 4:
		assert_eq(choice.get_item_text(i), Importance.LABELS[Importance.VALUES[i]])
	assert_eq(choice.get_item_text(choice.selected), "Often", "setup: the ride starts at often")
	assert_false(s.can_undo(), "setup: nothing to undo yet")
	choice.select(Importance.VALUES.find("rarely"))
	choice.item_selected.emit(Importance.VALUES.find("rarely"))
	assert_eq(Importance.of(s.doc, KitDoc.find_item(s.doc, ride)), "rarely")
	s.undo()
	assert_eq(Importance.of(s.doc, KitDoc.find_item(s.doc, ride)), "often")
	assert_false(s.can_undo(), "one undo step")
	assert_eq(p.importance_choice("nothing"), null)
	_free()


## The store change can bring show_tips back while the list's own signal is
## still running, with the same pieces or with the list reordered.
func test_refreshing_from_inside_a_choice_is_safe() -> void:
	var s := _store()
	var ride := _of_type(s.doc, "ride_cymbal")
	var snare := _of_type(s.doc, "snare_drum")
	var p := _panel(s)
	var order := [[ride, snare]]
	var refresh := func(_why: String) -> void: p.show_tips(_result([], _pieces(s, order[0])))
	s.changed.connect(refresh)
	p.show_tips(_result([], _pieces(s, order[0])))
	var first := p.importance_choice(ride)
	first.get_popup().index_pressed.emit(Importance.VALUES.find("rarely"))
	assert_eq(Importance.of(s.doc, KitDoc.find_item(s.doc, ride)), "rarely", "setup: the choice reached the store")
	assert_true(p.importance_choice(ride) == first, "same pieces: updated in place")
	assert_eq(first.selected, Importance.VALUES.find("rarely"))
	order[0] = [snare, ride]
	first.get_popup().index_pressed.emit(Importance.VALUES.find("sometimes"))
	assert_true(p.importance_choice(ride) == first, "reordered: the same choice, moved")
	assert_false(first.get_parent().is_queued_for_deletion(), "kept")
	assert_eq(p.importance_choice(ride).selected, Importance.VALUES.find("sometimes"))
	assert_eq(_labels(p).slice(-2), ["Piece " + snare, "Piece " + ride])
	# Its own piece gone from the list, from inside its own signal: freed
	# later, not under its signal.
	order[0] = [snare]
	first.get_popup().index_pressed.emit(Importance.VALUES.find("often"))
	assert_eq(p.importance_choice(ride), null, "gone from the list")
	assert_true(is_instance_valid(first) and first.get_parent().is_queued_for_deletion(), "freed later, not under its signal")
	assert_eq(_labels(p).slice(-1), ["Piece " + snare])
	s.changed.disconnect(refresh)  # it holds the store that holds it
	_free()


## The list keeps a row for each piece: a reorder moves the rows, a new name
## changes the label where it is, and only a piece added or gone makes or
## frees a row.
func test_importance_rows_are_kept_by_piece() -> void:
	var s := _store()
	var ride := _of_type(s.doc, "ride_cymbal")
	var snare := _of_type(s.doc, "snare_drum")
	var kick := _of_type(s.doc, "kick_drum")
	var p := _panel(s)
	p.show_tips(_result([], _pieces(s, [ride, snare, kick])))
	var choices := {}
	var labels := {}
	for id in [ride, snare, kick]:
		choices[id] = p.importance_choice(id)
		labels[id] = _row_label(p, id)
	p.show_tips(_result([], _pieces(s, [kick, ride, snare])))
	for id in [ride, snare, kick]:
		assert_true(p.importance_choice(id) == choices[id], "reorder: the same choice")
	assert_eq(_labels(p).slice(-3), ["Piece " + kick, "Piece " + ride, "Piece " + snare])

	var renamed := _pieces(s, [kick, ride, snare])
	renamed[1]["label"] = "Ride 22"
	s.set_importance(PackedStringArray([ride]), "rarely")
	renamed[1]["importance"] = "rarely"
	p.show_tips(_result([], renamed))
	assert_true(_row_label(p, ride) == labels[ride], "rename: the same label")
	assert_eq(labels[ride].text, "Ride 22")
	assert_eq(choices[ride].tooltip_text, "Ride 22")
	assert_eq(choices[ride].selected, Importance.VALUES.find("rarely"), "the importance, in place")

	p.show_tips(_result([], _pieces(s, [kick, snare])))
	assert_eq(p.importance_choice(ride), null, "removed: no choice")
	assert_true(choices[ride].get_parent().is_queued_for_deletion(), "removed: its row goes")
	assert_eq(_labels(p).slice(-2), ["Piece " + kick, "Piece " + snare])

	var hihat := _of_type(s.doc, "hihat_cymbals")
	p.show_tips(_result([], _pieces(s, [kick, hihat, snare])))
	assert_true(p.importance_choice(hihat) != null, "added: a choice")
	assert_true(p.importance_choice(kick) == choices[kick] and p.importance_choice(snare) == choices[snare], "the others kept")
	assert_eq(_labels(p).slice(-3), ["Piece " + kick, "Piece " + hihat, "Piece " + snare])
	_free()


## The label in piece `id`'s row of the importance list.
func _row_label(p: TipsPanel, id: String) -> Label:
	var choice := p.importance_choice(id)
	if choice == null:
		return null
	for c in choice.get_parent().get_children():
		if c is Label:
			return c
	return null


func test_buttons_are_finger_sized_on_touch() -> void:
	var was := TouchMode.on
	TouchMode.on = true
	var s := _store()
	var ride := _of_type(s.doc, "ride_cymbal")
	var p := TipsPanel.new()
	p.theme = UiTheme.build_touch()
	_keep(p)
	p.build(s)
	p.show_tips(_result([_tip("One.", [ride], true)], _pieces(s, [ride])))
	for c in [p.tip_row(0)["show"], p.tip_row(0)["fix"], p.importance_choice(ride)]:
		assert_true(c.get_combined_minimum_size().y >= LayoutRules.TOUCH_TARGET, c.get_class())
	TouchMode.on = was
	_free()
