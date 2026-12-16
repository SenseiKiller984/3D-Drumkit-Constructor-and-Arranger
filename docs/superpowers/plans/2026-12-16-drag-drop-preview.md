# Drag and Drop with a 3D Preview Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** While a catalog part is dragged over the 3D view, a see-through copy of exactly what the drop would add follows the pointer, pale when clear and red when it would go through something, and the drop lands exactly there or is refused.

**Architecture:** `KitStore.try_add` runs today's add checks on a copy of the kit without committing, and `add_items` becomes try_add + commit. `DropPlan.compute` turns (part, piece under the pointer, floor point) into a PlanAdd plan plus a try_add result; the preview and the drop both use it, so they can't disagree. `DragPreview` (a Node3D in the 3D view) shows a result's new pieces as see-through Normal-detail models. `main.gd` wires the catalog drag to them.

**Tech Stack:** Godot 4.8, GDScript. Tests: the project's runner (`tools/test.sh`) and smoke run (`tools/smoke.sh`).

**Spec:** `docs/superpowers/specs/2026-12-16-drag-drop-preview-design.md`

## Global Constraints

- Godot 4.8, GDScript with tabs, typed where the surrounding code is.
- Unit tests: `GODOT=/opt/godot/godot tools/test.sh [filter]` ends with `ALL TESTS PASSED (n)`. Smoke: `GODOT=/opt/godot/godot tools/smoke.sh` prints `SMOKE OK`.
- Preview colours: clear `Color(1, 1, 1, 0.4)`, blocked `Color(1.0, 0.15, 0.1, 0.45)`.
- The preview is always built at Normal detail (`Detail.build_normal`) and casts no shadow.
- Nothing about the kit changes during a drag: no undo step, no `changed` or `notice` signal, no autosave.
- A drop is never moved aside (`find_room` false). Clicking a catalog entry keeps today's behaviour (`add_part`, moved aside).
- Every commit message ends with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01MTu58tPireLiEUGFAhAtYm
  ```

## Review Focus

- The kit changing mid-drag (Ctrl+Z, a toast-triggering edit): the next pointer move must show a fresh preview, never a stale one. Pinned by the smoke step's "changed under the preview" check (Task 4).
- Stage mode: the preview stands on the stage deck, not the hall floor. Pinned by `test_on_stage_the_preview_stands_on_the_deck` (Task 3).
- Arms and clamps (no default stand) dragged over open floor: no preview, and the drop says where to drop them. Pinned by `test_an_arm_over_open_floor_has_nothing_to_go_on` (Task 2).
- The pointer leaving the 3D view or the drag ending anywhere else: preview hidden, nothing added. Pinned by the smoke step (Task 4).
- High detail with pick shapes still pending after an edit: `Interaction.item_at` already flushes them before casting (`Interaction.pick`), so preview and drop see the same piece. No new test; a reviewer should confirm `preview_drop` and `drop_part` both go through `item_at`.

---

### Task 1: KitStore.try_add

**Files:**
- Modify: `src/core/kit_store.gd` (`add_items`, new `try_add`)
- Test: `tests/unit/test_drag_drop.gd` (new)

**Interfaces:**
- Produces: `KitStore.try_add(specs: Array, updates: Dictionary = {}, find_room: bool = false) -> Dictionary` returning `{"work": Dictionary, "ids": PackedStringArray, "reason": String}`. `work` is the kit as it would be; `ids` are the new items' ids in spec order; `reason` is "" when the add would be accepted, else exactly the text `add_items` would send as a notice (unknown type, missing piece, mount rule, overlap). No signals, no undo step, `doc` untouched.
- `add_items` keeps its signature and behaviour: it calls `try_add`, emits `notice(reason)` and returns `PackedStringArray()` on a reason, else snapshots, sets `doc = work`, emits `changed("items")` and returns `ids`.

- [ ] **Step 1: Write the failing tests** in a new `tests/unit/test_drag_drop.gd`

```gdscript
extends TestCase
## Dragging a catalog part: the trial add, the drop plan and the preview.


func _first(doc: Dictionary, type_id: String) -> String:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	return ""


func _floor_spec(type_id: String, x: float, z: float) -> Dictionary:
	return {"ref": "r0", "type": type_id, "params": {}, "placement": KitDoc.floor_placement(x, z)}


func test_try_add_leaves_the_kit_alone() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var before := JSON.stringify(s.doc)
	var events := []
	s.changed.connect(func(r: String) -> void: events.append(r))
	s.notice.connect(func(t: String) -> void: events.append(t))
	var r := s.try_add([_floor_spec("floor_tom", 2.0, 1.0)])
	assert_eq(r["reason"], "")
	assert_eq(r["ids"].size(), 1)
	assert_eq(KitDoc.find_item(r["work"], r["ids"][0])["type"], "floor_tom")
	assert_eq(JSON.stringify(s.doc), before, "kit unchanged")
	assert_false(s.can_undo(), "no undo step")
	assert_eq(events, [], "no signals")


func test_try_add_reports_an_overlap() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var tom := KitDoc.find_item(s.doc, _first(s.doc, "floor_tom"))
	var r := s.try_add([_floor_spec("floor_tom", tom["placement"]["x"], tom["placement"]["z"])])
	assert_true(String(r["reason"]).contains("would go through"), r["reason"])
```

- [ ] **Step 2: Run them to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_drag_drop`
Expected: FAIL, both tests: `try_add` doesn't exist ("Invalid call. Nonexistent function 'try_add'").

- [ ] **Step 3: Implement `try_add` in `src/core/kit_store.gd` and rewrite `add_items` on top of it**

Move the body of `add_items` up to the overlap check into `try_add`, replacing each `notice.emit(x); return PackedStringArray()` with an early return of `{"work": work, "ids": ids, "reason": x}`. The find_room loop stays inside `try_add`.

- [ ] **Step 4: Run the new tests and the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: `ALL TESTS PASSED (396)`. The existing add tests in test_kit_store, test_overlap_guard, test_planning and test_tom_mounts must stay green unchanged.

- [ ] **Step 5: Commit**

```bash
git add src/core/kit_store.gd tests/unit/test_drag_drop.gd
git commit -m "Trial adds that leave the kit alone"
```

---

### Task 2: DropPlan

**Files:**
- Create: `src/core/drop_plan.gd`
- Test: `tests/unit/test_drag_drop.gd`

**Interfaces:**
- Consumes: `KitStore.try_add` (Task 1); `PlanAdd.plan(doc, type_id, selected_id, at, "multi_clamp", route)`.
- Produces: `class_name DropPlan` with `static func compute(store: KitStore, type_id: String, target_id: String, at: Vector2, route: String = "") -> Dictionary` returning:
  - `"error": String`: "" unless there is nothing to show. That happens when PlanAdd returns an error. With no target, the error for a part that needs a mount is `"Drop the %s onto a stand or mount." % t.name.to_lower()`; any other PlanAdd error passes through as it is.
  - `"specs": Array`, `"updates": Dictionary`: the PlanAdd plan (`updates` defaults to `{}`).
  - `"work": Dictionary`, `"ids": PackedStringArray`, `"reason": String`: from `store.try_add(specs, updates, false)`.
  - `"target": String`: the existing piece the plan mounts onto. It's the `parent` of the first spec whose placement names an existing `parent` rather than a `parent_ref`, else "".
  - When `error` is set, `specs`, `ids` and `work` are empty, `updates` is `{}`, and `reason` and `target` are "".
  - `target_id` is the piece under the pointer ("" for none). It plays the role PlanAdd calls `selected_id`. `at` is the floor point (x, z) in metres.

- [ ] **Step 1: Write the failing tests** (append to `tests/unit/test_drag_drop.gd`)

```gdscript
func _types(doc: Dictionary, ids: PackedStringArray) -> Array:
	var out := []
	for id in ids:
		out.append(KitDoc.find_item(doc, id)["type"])
	return out


func test_a_floor_part_drops_where_the_pointer_is() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "floor_tom", "", Vector2(2.0, 1.0))
	assert_eq([r["error"], r["reason"], r["target"]], ["", "", ""])
	var xf: Transform3D = KitWorld.compute(r["work"])["xforms"][r["ids"][0]]
	assert_near(xf.origin.x, 2.0)
	assert_near(xf.origin.z, 1.0)


func test_a_cymbal_over_open_floor_brings_its_stand() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "cymbal", "", Vector2(2.0, 1.0))
	assert_eq(_types(r["work"], r["ids"]), ["boom_cymbal_stand", "cymbal"])
	var stand: Transform3D = KitWorld.compute(r["work"])["xforms"][r["ids"][0]]
	assert_near(stand.origin.x, 2.0)
	assert_near(stand.origin.z, 1.0)


func test_over_a_free_stand_the_part_mounts_on_it() -> void:
	var b := KitBuilder.new()
	var stand := b.on_floor("boom_cymbal_stand", 0, 0)
	var s := KitStore.new(b.doc("Drop"))
	var r := DropPlan.compute(s, "cymbal", stand, Vector2(1.5, 1.5))
	assert_eq(r["target"], stand)
	assert_eq(_types(r["work"], r["ids"]), ["cymbal"])
	assert_eq(KitDoc.find_item(r["work"], r["ids"][0])["placement"]["parent"], stand)


func test_a_drop_into_another_piece_is_red() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var tom := KitDoc.find_item(s.doc, _first(s.doc, "floor_tom"))
	var r := DropPlan.compute(s, "floor_tom", "", Vector2(tom["placement"]["x"], tom["placement"]["z"]))
	assert_eq(r["error"], "")
	assert_true(String(r["reason"]).contains("would go through"), r["reason"])


func test_an_arm_over_open_floor_has_nothing_to_go_on() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "tom_arm", "", Vector2(2.0, 1.0))
	assert_eq(r["error"], "Drop the tom arm onto a stand or mount.")
	assert_eq(r["ids"].size(), 0)


func test_the_drop_lands_where_the_preview_showed() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var r := DropPlan.compute(s, "cymbal", "", Vector2(2.0, 1.0))
	var want: Dictionary = KitWorld.compute(r["work"])["xforms"]
	var ids := s.add_items(r["specs"], r["updates"], false)
	var got: Dictionary = KitWorld.compute(s.doc)["xforms"]
	assert_eq(ids.size(), r["ids"].size())
	for i in ids.size():
		assert_true((got[ids[i]] as Transform3D).is_equal_approx(want[r["ids"][i]]), _types(s.doc, ids)[i])
```

- [ ] **Step 2: Run them to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_drag_drop`
Expected: the six new tests FAIL with "Identifier 'DropPlan' not declared"; the two Task 1 tests pass.

- [ ] **Step 3: Implement `src/core/drop_plan.gd`** with `compute` as specified in Interfaces (`class_name DropPlan`, no `extends`, static only, a `##` header saying the preview and the drop both use it so they can't disagree).

- [ ] **Step 4: Run the suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: `ALL TESTS PASSED (402)`.

- [ ] **Step 5: Commit**

```bash
git add src/core/drop_plan.gd tests/unit/test_drag_drop.gd
git commit -m "One drop plan for the preview and the drop"
```

---

### Task 3: DragPreview

**Files:**
- Create: `src/scene/drag_preview.gd`
- Test: `tests/unit/test_drag_drop.gd`

**Interfaces:**
- Consumes: a `DropPlan.compute` result (Task 2).
- Produces: `class_name DragPreview extends Node3D` with:
  - `const CLEAR_COLOR := Color(1, 1, 1, 0.4)` and `const BLOCKED_COLOR := Color(1.0, 0.15, 0.1, 0.45)`.
  - It starts hidden (`visible = false` in `_init`).
  - `var blocked := false` (true while the shown result has a `reason`).
  - `var build_count := 0`, which counts models built. Models are pooled by type + params JSON and reused across `show_result` calls.
  - `func show_result(r: Dictionary) -> void` hides the preview when `r` is empty or has an `error`. Otherwise it shows one model per id in `r["ids"]`, in order, at `KitWorld.compute(r["work"])["xforms"][id]`. It sets `blocked = r["reason"] != ""` and `visible = true`.
  - `func hide_preview() -> void`.
  - `func piece_count() -> int` and `func piece(i: int) -> Node3D`: the shown models in id order.
  - `func material() -> StandardMaterial3D`: the material in use now, with transparency ALPHA, albedo CLEAR_COLOR or BLOCKED_COLOR, and no shadows.
  - `func geometry() -> Array[GeometryInstance3D]`: every geometry instance under the shown models.
  - Each model is `Detail.build_normal(type, params)`. Every GeometryInstance3D under it gets `material_override = material()` and `cast_shadow = SHADOW_CASTING_SETTING_OFF`.

- [ ] **Step 1: Write the failing tests** (append to `tests/unit/test_drag_drop.gd`)

```gdscript
func _empty_store() -> KitStore:
	return KitStore.new(KitDoc.new_doc("Drop"))


func test_the_preview_shows_each_new_piece_where_it_will_go() -> void:
	var r := DropPlan.compute(_empty_store(), "cymbal", "", Vector2(1.0, 0.5))
	var p := DragPreview.new()
	p.show_result(r)
	assert_true(p.visible)
	assert_eq(p.piece_count(), 2)
	var xf: Dictionary = KitWorld.compute(r["work"])["xforms"]
	for i in p.piece_count():
		assert_true(p.piece(i).transform.is_equal_approx(xf[r["ids"][i]]), "piece %d" % i)
	p.free()


func test_the_preview_is_see_through_and_casts_no_shadow() -> void:
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(_empty_store(), "floor_tom", "", Vector2.ZERO))
	assert_false(p.blocked)
	assert_eq(p.material().transparency, BaseMaterial3D.TRANSPARENCY_ALPHA)
	assert_eq(p.material().albedo_color, DragPreview.CLEAR_COLOR)
	assert_true(p.geometry().size() > 0)
	for g in p.geometry():
		assert_eq(g.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_true(g.material_override == p.material())
	p.free()


func test_the_preview_turns_red_when_the_drop_would_be_refused() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	var tom := KitDoc.find_item(s.doc, _first(s.doc, "floor_tom"))
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(s, "floor_tom", "", Vector2(tom["placement"]["x"], tom["placement"]["z"])))
	assert_true(p.blocked)
	assert_eq(p.material().albedo_color, DragPreview.BLOCKED_COLOR)
	for g in p.geometry():
		assert_true(g.material_override == p.material())
	p.free()


func test_the_preview_reuses_its_models() -> void:
	var s := _empty_store()
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(s, "cymbal", "", Vector2(1.0, 0.5)))
	var built := p.build_count
	p.show_result(DropPlan.compute(s, "cymbal", "", Vector2(-1.0, 0.2)))
	assert_eq(p.build_count, built)
	p.free()


func test_nothing_to_show_hides_the_preview() -> void:
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(_empty_store(), "cymbal", "", Vector2.ZERO))
	p.show_result(DropPlan.compute(_empty_store(), "tom_arm", "", Vector2.ZERO))
	assert_false(p.visible)
	p.show_result(DropPlan.compute(_empty_store(), "cymbal", "", Vector2.ZERO))
	p.hide_preview()
	assert_false(p.visible)
	p.free()


func test_on_stage_the_preview_stands_on_the_deck() -> void:
	var s := _empty_store()
	s.doc["environment"]["mode"] = "stage"
	var h := float(s.doc["environment"]["stage"]["height"])
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(s, "floor_tom", "", Vector2.ZERO))
	assert_near(p.piece(0).transform.origin.y, h, 1e-6)
	p.free()


func _mesh_count(n: Node) -> int:
	var c := 1 if n is MeshInstance3D else 0
	for ch in n.get_children():
		c += _mesh_count(ch)
	return c


func test_the_preview_is_built_at_normal_detail() -> void:
	var was := Detail.level
	Detail.set_level(Detail.HIGH)
	var p := DragPreview.new()
	p.show_result(DropPlan.compute(_empty_store(), "floor_tom", "", Vector2.ZERO))
	var t := PartRegistry.get_type("floor_tom")
	var normal := Detail.build_normal(t, t.defaults())
	assert_eq(_mesh_count(p.piece(0)), _mesh_count(normal))
	normal.free()
	p.free()
	Detail.set_level(was)
```

- [ ] **Step 2: Run them to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_drag_drop`
Expected: the seven new tests FAIL with "Identifier 'DragPreview' not declared"; Tasks 1–2 pass.

- [ ] **Step 3: Implement `src/scene/drag_preview.gd`** as specified in Interfaces. There are two materials, made once (clear and blocked). `show_result` points every shown geometry's `material_override` at the current one. Pooled models that aren't used this time are hidden, not freed.

- [ ] **Step 4: Run the suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: `ALL TESTS PASSED (409)`.

- [ ] **Step 5: Commit**

```bash
git add src/scene/drag_preview.gd tests/unit/test_drag_drop.gd
git commit -m "A see-through preview of what a drop would add"
```

---

### Task 4: Wire the catalog drag to the preview

**Files:**
- Modify: `src/main.gd`
- Modify: `tests/smoke/smoke_runner.gd` (new `_drag_and_drop` step, called from `run` after `_hands_on`)
- Modify: `README.md` (controls table)

**Interfaces:**
- Consumes: `DropPlan.compute` (Task 2), `DragPreview` (Task 3).
- Produces, on main.gd:
  - `var drag_preview: DragPreview`, added to `viewport` in `_build_view` with the name "DragPreview".
  - `func preview_drop(type_id: String, at: Vector2) -> Dictionary`. `at` is a view point. It sets `target = interaction.item_at(at)` and `p = floor_point(at)`. When the key `"%s|%s|%.4f|%.4f" % [type_id, target, p.x, p.y]` differs from the last one, it recomputes `DropPlan.compute(store, type_id, target, p)`, shows it on `drag_preview`, and sets the `"hover"` highlight to `[result.target]` (or none). It returns the result. `store.changed` clears the key, so a kit change shows a fresh preview on the next pointer move.
  - `func end_drag_preview() -> void` hides the preview, clears the `"hover"` highlight and forgets the key.
  - `func drop_part(type_id: String, at: Vector2, route: String = "") -> void`. With no `route`, it looks at `PlanAdd.routes(store.doc, type_id, target)`. If that has more than one choice, the route menu asks first, remembering the target and floor point. Otherwise it runs `DropPlan.compute(store, type_id, target, p, route)`. An `error` shows as a toast. Otherwise it calls `store.add_items(specs, updates, false)` (a refusal reaches the toast through the store's `notice`) and selects the last new id.
  - `_can_drop` calls `preview_drop` for catalog data and returns true. Red spots still return true, so the drop can explain the refusal.
  - `_drop` calls `end_drag_preview()`, then `drop_part`. It no longer changes the selection first.
  - `_ask_route(type_id, at, choices, target: Variant = null)`: a non-null target marks a drop. `choose_route` sends a drop through the DropPlan path with that target and floor point, and a click through `add_part` as now.
  - `_process` calls `end_drag_preview()` while the preview is visible and either `not get_viewport().gui_is_dragging()` or the mouse isn't inside `view_container.get_global_rect()`.
  - `_notification(what)` calls `end_drag_preview()` on `NOTIFICATION_DRAG_END`.
  - `_input(event)`: Esc pressed while `get_viewport().gui_is_dragging()` calls `get_viewport().gui_cancel_drag()` and marks the input handled. Godot 4.8 doesn't cancel a drag on Esc by itself (checked).

- [ ] **Step 1: Write the failing smoke step** `_drag_and_drop(main)` in `tests/smoke/smoke_runner.gd`, called in `run` after `await _hands_on(main)`. It drives real input with the existing `_mouse` / `_move_to` helpers (window coordinates; view points are `origin + cam.unproject_position(world)` with `origin = main.view_container.get_global_rect().position`). Checks, each a `check(...)`:
  1. **Setup:** `main.apply_starter("Rock 5-piece")`, `main.set_view("front", true)`, `main.catalog.set_query("Floor tom")`. Press on `main.catalog.entry_for("floor_tom")`'s centre, then move 30 px right. Check `main.get_viewport().gui_is_dragging()`.
  2. **A clear spot:** move to the view point over the floor at (1.4, 0, 0.5) m. Check `main.drag_preview.visible` and `not main.drag_preview.blocked`. Also check that `JSON.stringify(store.doc)` is the same as before the drag started, so the hover changed nothing.
  3. **Leaving the view:** move back over the catalog entry. After one frame, check `not main.drag_preview.visible`.
  4. **The drop:** move to the clear spot again and release. Check:
     - there is one more floor tom, and it is selected;
     - its placement x/z is within 1 mm of `main.floor_point(clear - origin)`;
     - the preview is hidden;
     - one `store.undo()` removes it.
  5. **A blocked spot:** start a new drag to the existing floor tom's own spot (the view point of its world x, 0, z). Check `main.drag_preview.blocked`. Release, then check the floor tom count is unchanged and `main.last_toast.contains("would go through")`.
  6. **The kit changes under the preview:** start a drag to the clear spot. Check it isn't blocked. Then `store.add_items([{"ref": "r0", "type": "floor_tom", "params": {}, "placement": KitDoc.floor_placement(1.4, 0.5)}], {}, false)`. Call `main.preview_drop("floor_tom", clear - origin)` and check it comes back with a non-empty reason and `main.drag_preview.blocked`. Then undo.
  7. **Esc:** while still dragging, `Input.parse_input_event` an Esc key press and flush. After a frame, check `not main.get_viewport().gui_is_dragging()`, `not main.drag_preview.visible` and that the item count is unchanged.
  8. **Route menu and highlight:** build a kit with `KitBuilder` holding one `kick_drum` on the floor, and `store.replace_doc` it. Call `main.set_view("front", true)` and `main.catalog.set_query("Rack tom")`. Drag `rack_tom` to `_point_on(main, kick)`. Check `main.kit_view.highlighted("hover") == PackedStringArray([kick])`. Release, then check `main.route_menu.visible`. Call `main.choose_route(1)`, then check there is one `rack_tom` and one `hoop_clamp`.

  At the end: `main.catalog.set_query("")`, and restore the Rock kit with `main.apply_starter("Rock 5-piece")` so later steps see what they saw before.

- [ ] **Step 2: Run the smoke run to see it fail**

Run: `GODOT=/opt/godot/godot tools/smoke.sh`
Expected: `SMOKE FAILED` with `SMOKE FAIL:` lines from `_drag_and_drop`. They should include the missing `drag_preview` (a script error on `main.drag_preview`) and the drop checks.

- [ ] **Step 3: Implement the main.gd wiring** as specified in Interfaces. Update the `add_part` doc comment to say a drag-and-drop goes through `drop_part` instead.

- [ ] **Step 4: Update README.md's controls table**: the "Add a part" row becomes `Click it in the catalog, or drag it into the 3D view: a see-through preview shows where it will go, red where it would go through something`; add a row `Cancel a drag from the catalog | Esc`.

- [ ] **Step 5: Run the unit suite and the smoke run**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: `ALL TESTS PASSED (409)`.
Run: `GODOT=/opt/godot/godot tools/smoke.sh`
Expected: `SMOKE OK`.

- [ ] **Step 6: Measure the preview on the biggest starter kit** with a scratch script (not committed). On "Metal double kick", run `DropPlan.compute(store, "cymbal", "", p)` for 20 floor points across the kit, plus `DragPreview.show_result`.
Expected: the median is under 30 ms per pointer move. Record the numbers in the ledger. If it's over, find the slow part before going on.

- [ ] **Step 7: Commit**

```bash
git add src/main.gd tests/smoke/smoke_runner.gd README.md
git commit -m "Drag a part from the catalog with a 3D preview of where it goes"
```
