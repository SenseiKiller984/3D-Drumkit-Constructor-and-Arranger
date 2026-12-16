extends TestCase
## Footprint, parts list, the measuring tape and the top view's dimension lines.

const IN := 0.0254


# --- footprint -------------------------------------------------------------

func test_empty_kit_footprint() -> void:
	assert_eq(Footprint.label(Footprint.compute(KitDoc.new_doc(), {"xforms": {}, "orphans": []}), "cm"), "—")


func test_single_floor_tom_footprint() -> void:
	var b := KitBuilder.new()
	b.on_floor("floor_tom", 0, 0)
	var d := b.doc("t")
	var r := Footprint.compute(d, KitWorld.compute(d))
	assert_true(r.size.x > 16 * IN and r.size.x < 16 * IN + 0.25, str(r))
	assert_true(r.has_point(Vector2(0, 0)))


func test_footprint_follows_placement() -> void:
	var b := KitBuilder.new()
	b.on_floor("floor_tom", 0, 0)
	var here := b.doc("t")
	b = KitBuilder.new()
	b.on_floor("floor_tom", 100, -50)
	var there := b.doc("t")
	var moved := Footprint.compute(there, KitWorld.compute(there)).get_center() - Footprint.compute(here, KitWorld.compute(here)).get_center()
	assert_near(moved.x, 1.0, 1e-4)
	assert_near(moved.y, -0.5, 1e-4)


func test_rug_is_not_in_the_footprint() -> void:
	var b := KitBuilder.new()
	b.on_floor("drum_rug", 0, 0)
	b.on_floor("floor_tom", 0, 0)
	var d := b.doc("t")
	var r := Footprint.compute(d, KitWorld.compute(d))
	assert_true(r.size.x < 16 * IN + 0.25, "the rug does not widen the footprint: %s" % str(r))


func test_footprint_label_in_both_units() -> void:
	var r := Rect2(-0.91, -1.0, 1.82, 1.56)
	assert_eq(Footprint.label(r, "cm"), "182 × 156 cm")
	assert_eq(Footprint.label(r, "in"), "72 × 61 in")


func test_rock_kit_footprint_is_a_real_kit_size() -> void:
	var d := StarterKits.build("Rock 5-piece")
	var r := Footprint.compute(d, KitWorld.compute(d))
	assert_true(r.size.x > 1.4 and r.size.x < 2.6, "width %s" % r.size.x)
	assert_true(r.size.y > 1.2 and r.size.y < 2.4, "depth %s" % r.size.y)


# --- parts list ------------------------------------------------------------

func test_parts_list_groups_and_counts() -> void:
	var rows := PartsList.rows(StarterKits.build("Rock 5-piece"))
	assert_has(rows, {"category": "Cymbals", "label": "Crash cymbal 16 in", "qty": 1})
	assert_has(rows, {"category": "Hardware", "label": "Boom cymbal stand", "qty": 3})


func test_parts_list_follows_catalog_order_and_merges() -> void:
	var rows := PartsList.rows(StarterKits.build("Rock 5-piece"))
	var order := ["Drums", "Cymbals", "Hardware", "Percussion", "Electronics"]
	var last := -1
	var seen := {}
	for r in rows:
		var i := order.find(r["category"])
		assert_true(i >= last, "%s comes after an earlier category" % r["category"])
		last = i
		var key: String = r["category"] + "|" + r["label"]
		assert_false(seen.has(key), "one row per label: " + key)
		seen[key] = true
	var total := 0
	for r in rows:
		total += int(r["qty"])
	assert_eq(total, StarterKits.build("Rock 5-piece")["items"].size())


func test_parts_list_uses_display_units() -> void:
	var d := StarterKits.build("Rock 5-piece")
	d["units"] = "cm"
	var labels := PartsList.rows(d).map(func(r: Dictionary) -> String: return r["label"])
	assert_has(labels, "Crash cymbal 40.6 cm")


func test_csv_quoting() -> void:
	assert_eq(PartsList.to_csv([{"category": "Drums", "label": "Snare 14 × 5.5 in, deep", "qty": 1}]), "Category,Item,Qty\nDrums,\"Snare 14 × 5.5 in, deep\",1\n")
	assert_eq(PartsList.to_csv([{"category": "Drums", "label": "The \"big\" one", "qty": 2}]), "Category,Item,Qty\nDrums,\"The \"\"big\"\" one\",2\n")


func test_text_list() -> void:
	var t := PartsList.to_text([
		{"category": "Drums", "label": "Floor tom 16 × 16 in", "qty": 1},
		{"category": "Hardware", "label": "Boom cymbal stand", "qty": 3},
	], "My kit")
	assert_true(t.begins_with("My kit — parts list\n"), t)
	assert_true(t.contains("\nDrums\n  1 × Floor tom 16 × 16 in\n"), t)
	assert_true(t.contains("\nHardware\n  3 × Boom cymbal stand\n"), t)


# --- measuring -------------------------------------------------------------

func test_measure_takes_two_points_then_starts_over() -> void:
	var m := MeasureTool.new()
	m.set_units("cm")
	assert_eq(m.point_count(), 0)
	m.click(Vector3(0, 0, 0))
	assert_eq(m.point_count(), 1)
	assert_false(m.label.visible)
	m.click(Vector3(0.3, 0, 0.4))
	assert_eq(m.point_count(), 2)
	assert_near(m.distance(), 0.5, 1e-6)
	assert_true(m.label.visible)
	assert_eq(m.label.text, "50 cm")
	assert_vec_near(m.label.position, Vector3(0.15, 0.0, 0.2) + MeasureTool.LABEL_LIFT, 1e-6)
	m.set_units("in")
	assert_eq(m.label.text, "19.7 in")
	m.click(Vector3(1, 0, 0))
	assert_eq(m.point_count(), 1, "a third click starts a new measurement")
	m.clear()
	assert_eq(m.point_count(), 0)
	assert_false(m.label.visible)
	m.free()


func test_dimension_lines_label_width_and_depth() -> void:
	var dl := DimensionLines.new()
	dl.show_rect(Rect2(-0.91, -1.0, 1.82, 1.56), "cm")
	assert_eq(dl.labels(), PackedStringArray(["182 cm", "156 cm"]))
	dl.show_rect(Rect2(), "cm")
	assert_eq(dl.labels(), PackedStringArray())
	dl.free()


## The lines are an overlay, not a model: High detail draws the same ones.
func test_dimension_lines_are_the_same_at_every_detail_level() -> void:
	var sides := {}
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var dl := DimensionLines.new()
		dl.show_rect(Rect2(-0.91, -1.0, 1.82, 1.56), "cm")
		var got := []
		for c in dl.get_children():
			if c is MeshInstance3D:
				got.append((c.mesh as CylinderMesh).radial_segments)
		sides[level] = got
		dl.free()
	Detail.set_level("normal")
	assert_eq((sides["normal"] as Array).size(), 10, "setup: five rods per line")
	assert_eq(sides["high"], sides["normal"])


## Excel on Windows reads a CSV without a byte-order mark as ANSI and shows
## "×" as "Ã—", so the saved CSV starts with the UTF-8 mark.
func test_saved_csv_opens_as_utf8_in_spreadsheets() -> void:
	var dlg := PartsListDialog.new()
	dlg.fill(StarterKits.build("Rock 5-piece"))
	var p := "user://test_parts.csv"
	assert_eq(dlg.save_csv(p), OK)
	var bytes := FileAccess.get_file_as_bytes(p)
	assert_eq(Array(bytes.slice(0, 3)), [0xEF, 0xBB, 0xBF], "UTF-8 byte-order mark")
	assert_eq(bytes.slice(3).get_string_from_utf8(), PartsList.to_csv(dlg.rows()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	dlg.free()
