# Arrangement Tips Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every playable piece gets a "how often you play it" setting. A new Tips page uses it to say which pieces sit too far, too high, too low or turned away, and which should swap places. Each tip has Show and a one-press Fix that never makes anything collide or leave the room.

**Architecture:**
- **Pure planning code, no nodes,** so it all tests headless.
  - `Importance` (`src/core/`) holds the four values, their weights and each type's starting value.
  - `Arrangement` (`src/planning/`) measures every playable piece against the zones built from `BodyDims`, works out the effort number and writes the tips.
  - `ArrangementFix` finds each tip's fix as a list of changes.
  - `ArrangementRoom` writes the room-position tip and its fix.
- **The store.** `KitStore` gains `set_importance`, plus `check_changes` and `apply_changes`, so a fix runs through the same overlap and wall checks as a hand edit and takes one undo step.
- **UI.**
  - `TipsPanel` is the Tips page: the third page of `RightPanel` on desktop, and a sixth tab on touch.
  - `PropertiesPanel` gains a "How often you play it" row.
  - `KitView` gains a "tip" highlight for Show.
  - `main.gd` works the tips out once a frame while the page is shown, and the fixes after the warnings' pause, one tip per frame.

**Tech Stack:** Godot 4.8, GDScript (tabs), the repo's test runner (`tools/test.sh`), smoke run (`tools/smoke.sh`) and screenshot tool (`tools/shot.sh`).

**Spec:** `docs/superpowers/specs/2026-12-23-arrangement-tips-design.md` (approved). Read all of it; this plan argues from it.

## Global Constraints

- **The importance values,** with these labels and weights:
  - `every_bar` is "Every bar", weight 4.
  - `often` is "Often", weight 2.
  - `sometimes` is "Sometimes", weight 1.
  - `rarely` is "Rarely", weight 0.25.
- **Hand zones,** as a fraction of `BodyDims` `hand_reach`: Every bar 0.75, Often 0.90, Sometimes 1.00, Rarely 1.15. Feet use today's foot rule for every value.
- **Height band.** It applies to Every bar and Often pieces only.
  - A stick-played drum head sits from elbow − 0.15 m to elbow + 0.10 m.
  - A cymbal sits no higher than shoulder + 0.25 m.
- **Elbow height** is the shoulder height minus `upper_arm`.
- **Angle.** It applies to Every bar and Often pieces only. A head, pad, ride or hi-hat tilted away from the drummer by more than 25° gets a tip.
- **Effort.** It is Σ weight × (cm past the zone + cm outside the band + degrees past 25 ÷ 2). It is shown as a whole number.
- **Not worth a tip.** A change under 3 cm or 3° gets no tip. A swap must lower the effort by at least 3. At most 8 tips are shown.
- **Sides.** A piece within 0.10 m of the side line is in the middle. A fix never moves a piece across the line. Swaps happen only between two pieces on the same side, never in the middle.
- **Kit file version 4.**
  - A version 3 file opens with starting values.
  - A version 5 file gets "This kit was made by a newer version of the app."
  - No new load notes.
- **Exact copy** (from the spec, used verbatim; `{…}` is filled in):
  - "{piece}: you play it {importance in lower case}, and it's {distance} past easy reach."
  - "{piece}: you {importance in lower case} play it, but it has a better spot than the {other piece}. Swap them."
  - "{piece}: {distance} lower would put it at elbow height." and "{piece}: {distance} higher would put it at elbow height."
  - "{piece}: {distance} lower would save lifting your arm."
  - "{piece}: tilt it {angle} toward you so the stick meets it flat."
  - "Move the kit {distance} {direction}: in the middle of the room the low notes build up." and "Move the kit {distance} {direction}: right against a wall the low notes boom."
  - The room tip's directions are "toward the back wall", "toward the front wall", "to the left" and "to the right".
  - "Your kit suits how you play it."
  - "Add a throne so the tips know where you sit."
  - "That no longer fits; the tips have been updated."
  - "It's locked." (under a locked tip's text, in place of Fix)
  - "How often you play it" (the Edit row) and "How often you play each piece" (the Tips section).
  - "Effort: N", "→ N after all fixes", and "…" while the fixes are pending.
- **Distances in tips** are in whole cm in a cm kit. In an inch kit they are in whole inches, as feet and inches past 12 in (`Units.format_short`, Task 3). **Angles** are in whole degrees with "°".
- **Speed.** Both are measured with `KitStats.timed`, best of up to 7 runs as in `test_room_analysis.gd`.
  - `Arrangement.measure` plus `Arrangement.tips` on "Metal double-kick" takes under 2 ms at the reference speed.
  - One tip's `ArrangementFix.find` takes under 20 ms, with overlap shapes already built.
- **Directions.** The drummer faces −Z, and left is −X as the drummer sees it. Every zone, side and angle is measured in the first throne's frame (`BodyDims.for_kit`'s `xform`).
- **Touch.** Touch targets are at least 48 dp. The phone tab bar fits its six labels at 360 dp.
- **Walls off is today's app, plus tips.** `tests/unit/test_normal_unchanged.gd` passes without edits. Every existing smoke section passes.
- **Running the checks.**
  - Tests: `GODOT=/opt/godot/godot tools/test.sh [filename-filter]`, which ends "ALL TESTS PASSED (n)".
  - Smoke: `GODOT=/opt/godot/godot tools/smoke.sh`, which ends "SMOKE OK". It takes about 12 minutes, so run it in the background.
  - `tools/test.sh` imports first, so new `class_name` files register.
- **Commits** are made by path (`git add -- <paths> && git commit -m "…" -- <paths>`) and end with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01MTu58tPireLiEUGFAhAtYm
  ```
  A subagent keeps its own harness's Co-Authored-By line. No model names go anywhere else.

## Review Focus

1. **A kit with no snare** (congas, cowbell and a throne). The side line is the throne's centre line. Tips and fixes work, and nothing errors. Task 3: `test_no_snare_uses_the_throne_line`.
2. **A throne turned and moved,** or standing on a riser. Every measure is taken in the throne's frame, so turning the whole kit gives the same tips. Task 2: `test_turning_the_whole_kit_changes_nothing`.
3. **Pieces with several strike points or limbs** (tube toms, a double pedal, the cocktail drum's hand and foot). The worst point counts, and the piece gets one tip at most. Task 2: `test_worst_strike_point_counts` and Task 3: `test_one_tip_per_piece`.
4. **Items without a place.** Orphans, unknown types, room panels and bass traps are skipped without errors. Task 2: `test_orphans_and_room_pieces_are_skipped`.
5. **A stale fix.** The kit changes after a fix was worked out so that the fix would now collide. Pressing Fix changes nothing and returns a refusal. Task 4: `test_stale_fix_is_refused`.

---

### Task 1: Importance in the kit and kit file version 4

**Files:**
- Create: `src/core/importance.gd`
- Modify: `src/core/kit_store.gd`, `src/core/kit_doc.gd`, `src/core/kit_file.gd`
- Test: `tests/unit/test_importance.gd` (new), `tests/unit/test_kit_file.gd`

**Interfaces:**
- Produces, in `class_name Importance`:
  - `const VALUES := ["every_bar", "often", "sometimes", "rarely"]`
  - `const LABELS := {"every_bar": "Every bar", "often": "Often", "sometimes": "Sometimes", "rarely": "Rarely"}`
  - `const WEIGHTS := {"every_bar": 4.0, "often": 2.0, "sometimes": 1.0, "rarely": 0.25}`
  - `const STARTING: Dictionary`: type id → value, with an entry for every playable type.
  - `static func playable(type_id: String) -> bool`: true when the type's `strike_points(defaults())` is not empty.
  - `static func starting(doc: Dictionary, it: Dictionary) -> String`
  - `static func of(doc: Dictionary, it: Dictionary) -> String`: the item's own valid `"importance"`, else `starting`. "" for a non-playable item.
  - `static func clean(v: Variant) -> String`: the value when it is one of VALUES, else "".
- Produces, in `KitStore`: `func set_importance(ids: PackedStringArray, value: String) -> void`. It makes one undo step, emits `changed("importance")`, skips non-playable ids, does nothing for an invalid value, and does nothing when nothing changes.
- The item key is `"importance"`, next to `"locked"`. Absent means the starting value. `duplicate_items` and `KitMirror.mirrored` already copy the whole item, so they keep it.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_importance.gd`:

```gdscript
func test_every_playable_type_has_a_starting_value() -> void:
	for t in Catalog._types():
		if not t.strike_points(t.defaults()).is_empty():
			assert_true(Importance.STARTING.has(t.id), "%s has a starting value" % t.id)
			assert_has(Importance.VALUES, Importance.STARTING[t.id])

func test_starting_values_follow_the_spec() -> void:
	var cases := {"kick_pedal": "every_bar", "hihat_stand": "every_bar", "hihat_pad": "every_bar",
		"ride_cymbal": "often", "crash_ride_cymbal": "often", "ride_pad": "often", "conga": "often", "nagado_daiko": "often",
		"rack_tom": "sometimes", "floor_tom": "sometimes", "crash_cymbal": "sometimes", "side_snare": "sometimes",
		"remote_hihat_pedal": "sometimes", "cymbal_pad": "sometimes",
		"splash_cymbal": "rarely", "china_cymbal": "rarely", "cowbell": "rarely", "gong": "rarely", "multi_pad": "rarely"}
	for id in cases:
		assert_eq(Importance.STARTING[id], cases[id], id)

func test_only_the_first_snare_and_hihat_start_at_every_bar() -> void:
	var doc := StarterKits.build("Fusion")   # two snare drums, two hi-hat cymbals
	var seen := {}
	for it in doc["items"]:
		if it["type"] in ["snare_drum", "hihat_cymbals"]:
			assert_eq(Importance.of(doc, it), "sometimes" if seen.has(it["type"]) else "every_bar", it["type"])
			seen[it["type"]] = true

func test_mesh_pad_on_a_snare_stand_starts_at_every_bar() -> void:
	# A mesh pad in a snare stand's basket: every_bar; on any other holder: sometimes.

func test_stands_and_the_throne_have_none() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	for it in doc["items"]:
		if it["type"] in ["throne", "snare_stand", "boom_cymbal_stand", "kick_drum", "double_tom_holder"]:
			assert_eq(Importance.of(doc, it), "", it["type"])

func test_set_importance_is_one_undo_step() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var ride := _first(store.doc, "ride_cymbal")
	store.set_importance(PackedStringArray([ride]), "every_bar")
	assert_eq(Importance.of(store.doc, KitDoc.find_item(store.doc, ride)), "every_bar")
	assert_true(store.undo())
	assert_eq(Importance.of(store.doc, KitDoc.find_item(store.doc, ride)), "often")

func test_set_importance_ignores_bad_values_and_stands() -> void:
	# "loud" changes nothing and leaves can_undo() false; a stand id gains no key.

func test_locked_pieces_can_change_importance() -> void:

func test_copies_and_mirror_keep_importance() -> void:
	# set the ride to rarely; duplicate_items([ride]) → the copy is rarely; mirror_kit() → the ride is still rarely.
```

Add to `tests/unit/test_kit_file.gd`:

```gdscript
func test_version_3_opens_with_starting_values() -> void:
	# A v3 file (no "importance" keys) loads with no notes; the ride is "often", the snare "every_bar".

func test_version_4_keeps_importance() -> void:
	# The snare saved as "rarely" loads as "rarely"; serialize() then parse() round-trips it.

func test_save_writes_importance_for_every_playable_item() -> void:
	var text := KitFile.serialize(StarterKits.build("Rock 5-piece"))
	var raw: Dictionary = JSON.parse_string(text)
	for it in raw["items"]:
		assert_eq(it.has("importance"), Importance.playable(it["type"]), it["type"])

func test_unknown_importance_and_keys_on_stands_are_dropped() -> void:
	# "importance": "loud" on the snare → starting value; "importance": "often" on a stand → no key. notes is empty.
```

Change the existing "newer version" test from version 4 to version 5. The spec moves the file to version 4, so that test changes with it; it is not skipped.

- [ ] **Step 2: Run them and see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh importance` and `GODOT=/opt/godot/godot tools/test.sh kit_file`
Expected: FAIL. "Importance" is not declared, and the version tests fail.

- [ ] **Step 3: Implement `Importance` in `src/core/importance.gd`**

`STARTING` holds every one of the 59 playable types:
- **every_bar:** snare_drum, hihat_cymbals, hihat_stand, kick_pedal, hihat_pad.
- **often:** ride_cymbal, crash_ride_cymbal, ride_pad, and every world, hand, marching and orchestral drum: marching_snare, marching_tenors, marching_bass, nagado_daiko, shime_daiko, okedo_daiko, surdo, repinique, caixa, bodhran, talking_drum, cuica, tabor, bongos, conga, djembe, cajon, frame_drum, darbuka, timpani, concert_bass_drum.
- **sometimes:** rack_tom, floor_tom, crash_cymbal, side_snare, gong_drum, tube_toms, roto_tom, timbales, cocktail_drum, remote_hihat_pedal, cymbal_pad, mesh_pad.
- **rarely:** every other cymbal type (splash, china, pang, swish, effect, bell, cup_chimes, crotales, cymbal_stack, spiral_stacker, clash_cymbals), gong, cowbell, jam_block, tambourine, bar_chimes, triangle, multi_pad.

`starting()` applies two context rules, with a comment citing the spec and this plan:
- Only the first `snare_drum` and the first `hihat_cymbals` in `doc["items"]` start at every_bar; later ones start at sometimes.
- A `mesh_pad` whose placement parent is a `snare_stand` starts at every_bar.

The kick trigger pad has no strike points: its pedal carries the importance, as the kick drum's does. Cache `playable()` per type id.

- [ ] **Step 4: Implement the store and file changes**
- `KitStore.set_importance`: see Interfaces.
- `KitDoc.VERSION := 4`.
- `KitFile.serialize` writes `Importance.of` for every playable item.
- `KitFile.parse` keeps `Importance.clean(r.get("importance"))` only on playable items. A 3→4 step needs no `MIGRATIONS` entry.

- [ ] **Step 5: Run the tests and see them pass**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED, and `test_normal_unchanged.gd` is untouched.

- [ ] **Step 6: Commit** `src/core/importance.gd src/core/kit_store.gd src/core/kit_doc.gd src/core/kit_file.gd tests/unit/test_importance.gd tests/unit/test_kit_file.gd`, with the message "Importance on every playable piece; kit files version 4".

---

### Task 2: Zones, measuring and effort; the reach warning for Rarely

**Files:**
- Create: `src/planning/arrangement.gd`
- Modify: `src/planning/reach.gd`
- Test: `tests/unit/test_arrangement.gd` (new), `tests/unit/test_planning.gd`

**Interfaces:**
- Consumes: `Importance.of`, `Importance.WEIGHTS`, `BodyDims.for_kit`, `Reach.nearest_on_disc`.
- Produces, in `class_name Arrangement`:
  - Constants:
    - `const HAND_ZONE := {"every_bar": 0.75, "often": 0.90, "sometimes": 1.0, "rarely": Reach.RARELY_STRETCH}`
    - `const BAND_BELOW := 0.15`, `const BAND_ABOVE := 0.10`, `const CYMBAL_ABOVE_SHOULDER := 0.25`
    - `const MAX_AWAY_DEG := 25.0`, `const CM_PER_DEG := 0.5`, `const MIDDLE_M := 0.10`
    - `const STICK_DRUMS := ["snare_drum", "side_snare", "rack_tom", "floor_tom", "mesh_pad", "roto_tom", "timbales", "tube_toms"]`
    - `const ANGLED := ["snare_drum", "side_snare", "rack_tom", "floor_tom", "mesh_pad", "roto_tom", "timbales", "tube_toms", "ride_cymbal", "crash_ride_cymbal", "ride_pad", "hihat_cymbals", "hihat_pad"]`
  - `static func measure(doc: Dictionary, world: Dictionary) -> Dictionary`. It returns `{}` with no throne. Otherwise it returns `{"body": Dictionary, "line_x": float, "pieces": Array[Dictionary]}`, one entry per playable item that has a transform. Each entry holds:
    - `"id"`, `"type"`, `"label"` (`parts_label` in the kit's units) and `"importance"`;
    - `"limb"`: "hand" or "foot";
    - `"centre"`: a Vector3 in the world, the mean of the strike points;
    - `"local"`: the centre as a Vector3 in the throne's frame;
    - `"dx"`: local x minus `line_x`;
    - `"side"`: "left", "middle" or "right";
    - `"dist"`, `"zone"` and `"over"`, in metres, where `over = max(0, dist - zone)`;
    - `"height_off"`: metres, signed, + is too high, 0 inside the band or when the band doesn't apply;
    - `"angle_away"`: degrees, + is tilted away;
    - `"angle_off"`: degrees past 25, 0 when it doesn't apply;
    - `"effort"`: this piece's weighted share.
  - `static func effort(measured: Dictionary) -> float`: the sum of the entries' `"effort"`, 0 for `{}`.
  - `static func entry(measured: Dictionary, id: String) -> Dictionary`
  - `static func pieces_in_order(measured: Dictionary) -> Array[Dictionary]`: `{"id", "label", "importance"}` for every entry. Left comes first, then middle, then right, and within each side the nearest (`dist`) first. This is the Tips page's importance list.
- Produces, in `Reach`: `const RARELY_STRETCH := 1.15`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_arrangement.gd`. Use a helper `_stand_of(doc, type_id)` for the floor item that carries the first piece of that type, and `_m(doc)` for `Arrangement.measure(doc, KitWorld.compute(doc))`.

```gdscript
func test_zones_follow_importance() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var m := _m(doc)
	var reach: float = m["body"]["hand_reach"]
	var ride := _entry_of(m, "ride_cymbal")
	assert_near(ride["zone"], 0.90 * reach, 1e-6)
	assert_near(_entry_of(m, "snare_drum")["zone"], 0.75 * reach, 1e-6)

func test_starter_kits_cost_little_effort() -> void:
	for name in StarterKits.names():
		assert_true(Arrangement.effort(_m(StarterKits.build(name))) < 10.0, name)

func test_far_ride_costs_weight_times_cm() -> void:
	# Move the ride's stand 40 cm further from the drummer: effort rises by about 2 × the ride's over in cm.

func test_sides_from_the_snare() -> void:
	# Rock: the hi-hat is "left", the floor tom "right", the snare "middle"; line_x is the snare's local x.

func test_height_band_only_for_every_bar_and_often() -> void:
	# Snare stand height to its minimum: the snare's height_off < 0. Set it to sometimes: height_off is 0.

func test_angle_away_sign() -> void:
	# Rock rack toms tilt toward the drummer: angle_away < 0 and angle_off == 0.
	# Snare stand tilt_direction turned to face away with tilt 40: angle_off > 0 while every_bar.

func test_feet_use_the_foot_rule() -> void:
	# Kick pedal: limb "foot", zone == foot_reach for every importance.

func test_no_throne_no_measure() -> void:

func test_pieces_in_order() -> void:
	# Rock: the hi-hat (left) comes before the snare (middle), which comes before the ride (right); on the right the floor tom (nearer) comes before the ride.

func test_turning_the_whole_kit_changes_nothing() -> void:
	# Rotate every floor item 90° about the throne and move all 2 m: each entry's over, height_off, angle_off and side are unchanged (within 1e-4).

func test_worst_strike_point_counts() -> void:
	# Metal tube_toms: dist is the largest of its four points' distances.

func test_orphans_and_room_pieces_are_skipped() -> void:
	# Add an orphan mount (missing parent), an unknown-type item and, with walls on, a wall panel: measure() has no entries for them and no errors.
```

Add to `tests/unit/test_planning.gd`:

```gdscript
func test_rarely_pieces_warn_only_past_a_stretch() -> void:
	# A splash moved to 1.10 × hand_reach from the nearer shoulder: no reach warning while rarely, one while sometimes.
	# At 1.20 × hand_reach: a warning while rarely too.
```

- [ ] **Step 2: Run them and see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh arrangement` and `GODOT=/opt/godot/godot tools/test.sh planning`
Expected: FAIL. "Arrangement" is not declared, and the rarely test gets a warning.

- [ ] **Step 3: Implement `Arrangement.measure` and `effort`**

**Distance:**
- Hands: for each strike point, the nearest point on its disc (`Reach.nearest_on_disc`) to the nearer shoulder. Feet: to the nearer hip.
- The entry keeps the strike point with the largest `dist / zone`, and its limb.

**Height** applies only to Every bar and Often pieces:
- `STICK_DRUMS` use the band elbow − 0.15 to elbow + 0.10 on the centre's world y.
- Category "cymbals", `cymbal_pad`, `ride_pad` and `hihat_pad` use the cap shoulder y + 0.25.

**Angle** applies only to Every bar and Often `ANGLED` pieces, in the throne's frame. `n` is the strike point's normal, and `a` is the horizontal unit vector from the shoulders' midpoint to the centre. Then `angle_away = rad_to_deg(atan2(Vector2(n.x, n.z).dot(Vector2(a.x, a.z)), n.y))`.

**The line:** `line_x` is the local x of the Every bar hand-limb piece in category "drums" (or a `mesh_pad`) with the smallest |local x|. With none, it is 0.

**Effort:** `WEIGHTS[imp] * (over*100 + abs(height_off)*100 + angle_off*CM_PER_DEG)`.

Comment the zone and weight values as the spec's starting values: "my call, tuned against the starter kits".

- [ ] **Step 4: In `Reach._hand_ok`,** multiply `hand_reach` by `RARELY_STRETCH` when `Importance.of(doc, it) == "rarely"`. Thread `doc` and `it` through.

- [ ] **Step 5: Run the tests and see them pass**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED.

- [ ] **Step 6: Commit** `src/planning/arrangement.gd src/planning/reach.gd tests/unit/test_arrangement.gd tests/unit/test_planning.gd`, with the message "Measure every playable piece against its importance's zone".

---

### Task 3: The tips

**Files:**
- Modify: `src/planning/arrangement.gd`, `src/core/units.gd`
- Test: `tests/unit/test_arrangement_tips.gd` (new), `tests/unit/test_units.gd` (or wherever `format_distance` is tested)

**Interfaces:**
- Consumes: `Arrangement.measure` and its entries (Task 2).
- Produces, in `Units`: `static func format_short(metres: float, display: String) -> String`.
  - cm kit: "18 cm".
  - inch kit: "7 in" below 12 in, "1 ft 2 in" from 12 in.
- Produces, in `Arrangement`:
  - Constants: `const MIN_CHANGE_M := 0.03`, `const MIN_CHANGE_DEG := 3.0`, `const MIN_SWAP_GAIN := 3.0`, `const MAX_TIPS := 8`.
  - Copy constants: `const NO_TIPS := "Your kit suits how you play it."`, `const NO_THRONE := "Add a throne so the tips know where you sit."`, `const STALE_FIX := "That no longer fits; the tips have been updated."`, `const LOCKED := "It's locked."`.
  - `static func tips(doc: Dictionary, world: Dictionary, measured: Dictionary = {}) -> Array[Dictionary]`. Each tip is `{"kind": "too_far"|"swap"|"height"|"angle", "ids": PackedStringArray, "text": String, "rank": float, "locked": bool, "fix": []}`.
    - `locked` is true when any of the tip's pieces, or any item up their mount chains, is locked. A locked tip never gets a fix.
    - `ids[0]` is the piece the tip is about. A swap's ids are `[less played, more played]`.
    - `rank` is the effort the tip accounts for. It orders the list, so the order is known at once and doesn't jump when fixes arrive. This is my reading of the spec's "order of benefit".
    - `fix` is filled by Task 7.
  - `static func swap_group(type_id: String) -> String`

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_arrangement_tips.gd`:

```gdscript
func test_starter_kits_need_few_tips() -> void:
	for name in StarterKits.names():
		var doc := StarterKits.build(name)
		var list := Arrangement.tips(doc, KitWorld.compute(doc))
		assert_true(list.size() <= 1, "%s: %d tips" % [name, list.size()])
		for tip in list:
			assert_false(tip["kind"] == "too_far" and Importance.of(doc, KitDoc.find_item(doc, tip["ids"][0])) == "every_bar", name)

func test_too_far_copy() -> void:
	# Rock, ride stand moved 40 cm further: one too_far tip, text ==
	# "%s: you play it often, and it's %s past easy reach." % [label, Units.format_short(entry["over"], doc["units"])]
	# The same in a cm kit (set units "cm") uses "cm".

func test_small_changes_get_no_tip() -> void:
	# Move the ride so over is 0.02 m: no tip.

func test_swap_copy_and_rules() -> void:
	# Rock plus a splash (rarely) on its own stand left of the snare and close; the left crash set to every_bar
	# and its stand moved 30 cm further out: one swap tip, ids == [splash, crash], text ==
	# "%s: you rarely play it, but it has a better spot than the %s. Swap them." % [splash_label, crash_label]

func test_no_swap_across_sides_or_kinds() -> void:
	# The same with the splash moved to the right side: no swap. A cowbell (percussion) and a crash: no swap.

func test_height_copy() -> void:
	# Snare stand at its minimum height: "%s: %s higher would put it at elbow height." with the band edge distance.
	# Ride every_bar with its stand at maximum height: "%s: %s lower would save lifting your arm."

func test_angle_copy() -> void:
	# Ride every_bar tilted 40° away: "%s: tilt it %d° toward you so the stick meets it flat." % [label, roundi(angle_off)]

func test_locked_tips_are_marked() -> void:
	# Lock the far ride's stand: its tip has locked == true; unlock it: false.

func test_one_tip_per_piece() -> void:
	# A ride that is too far and too high gets only its too_far tip; a piece in a swap gets no too_far tip of its own.

func test_order_and_cap() -> void:
	# Ten pieces pushed out: 8 tips, sorted by rank, highest first.

func test_no_snare_uses_the_throne_line() -> void:
	# Throne, two congas left and right, a cowbell far right: line_x == 0, tips() works and errors nothing.

func test_no_throne_gives_no_tips() -> void:

func test_tips_are_fast() -> void:
	# Metal double-kick: measure + tips under 2 ms at the reference speed (KitStats.timed, best of up to 7).
```

Add `format_short` tests: 0.18 m cm → "18 cm"; 0.178 m in → "7 in"; 0.36 m in → "1 ft 2 in".

- [ ] **Step 2: Run them and see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh arrangement_tips`
Expected: FAIL. `tips` is not declared.

- [ ] **Step 3: Implement `Units.format_short`, `swap_group` and `tips`**

**`swap_group`:**
- drums → the type id itself (rack_tom with rack_tom, floor_tom with floor_tom);
- category "cymbals" except hihat_cymbals and clash_cymbals → "cymbal";
- category "percussion" → "percussion";
- mesh_pad → "mesh_pad"; cymbal_pad and ride_pad → "cymbal_pad";
- everything else, and every foot piece → "" (never swaps).

**Swap detection:**
- Two pieces must be in the same non-empty group, on the same side (not middle), with different importance.
- The less played one has the smaller `dist`.
- The gain, judged as if the two traded centres, must be at least `MIN_SWAP_GAIN`.

**Kinds and order:**
- One tip per piece, by priority: swap, then too_far, then height, then angle.
- Thresholds: too_far needs `over >= MIN_CHANGE_M`; height needs `|height_off| >= MIN_CHANGE_M`; angle needs `angle_off >= MIN_CHANGE_DEG`.
- Sort by `rank` and cut to `MAX_TIPS`.

**Text:** use the Global Constraints' copy exactly, importance in lower case from `LABELS[v].to_lower()`.

**Tuning:** if a starter kit fails `test_starter_kits_need_few_tips`, tune the zone fractions or the thresholds. Comment why in the code. Do not change the starter kits.

- [ ] **Step 4: Run the tests and see them pass**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED.

- [ ] **Step 5: Commit** `src/planning/arrangement.gd src/core/units.gd tests/unit/test_arrangement_tips.gd` and the units test, with the message "Arrangement tips: too far, swap, height and angle".

---

### Task 4: Fixes through the store

**Files:**
- Create: `src/planning/arrangement_fix.gd`
- Modify: `src/core/kit_store.gd`, `src/core/kit_world.gd`
- Test: `tests/unit/test_arrangement_fix.gd` (new), `tests/unit/test_kit_world.gd` (or the existing world test file)

**Interfaces:**
- Consumes: `Arrangement.measure`, `entry`, `tips` and the constants (Tasks 2–3).
- **The change format.** A fix is an `Array` of changes, each one of:
  - `{"id": String, "params": Dictionary}`: a patch, sanitized like `update_params`;
  - `{"id": String, "placement": Dictionary}`;
  - `{"setting": String, "value": Variant}`: coerced like `set_setting`, with `RoomRules.after_setting`.
- Produces, in `KitStore`:
  - `static func with_changes(base: Dictionary, changes: Array) -> Dictionary`: a changed copy, with no checks.
  - `func check_changes(changes: Array, base: Dictionary = {}) -> String`. It returns "" when the changes are clean against `base` (default `doc`); otherwise the refusal. The checks:
    - the overlap check, like `_new_overlap`, with "before" taken from `base`;
    - the walls check;
    - for settings, no item outside the walls that wasn't before (`RoomFit.outside_ids`);
    - every mount placement must pass `MountRules.can_mount` on the changed copy.
  - `func apply_changes(changes: Array) -> String`. It runs `check_changes`. When clean, it makes one snapshot, replaces `doc` and emits `changed("settings")` if any setting changed, otherwise `changed("items")`.
- Produces, in `KitWorld`: `static func compute_subtree(doc: Dictionary, world: Dictionary, root_id: String) -> Dictionary`. It gives `world` with only `root_id` and its descendants recomputed from `doc`.
- Produces, in `class_name ArrangementFix`:
  - `const REACH_KEYS := ["height", "boom_length", "boom_angle", "boom_direction", "length", "angle", "reach", "out_angle"]`
  - `const MAX_SLIDE_M := 0.60`, `const MAX_STEPS := 40`, `const MAX_CHECKS := 3`
  - `static func find(store: KitStore, world: Dictionary, measured: Dictionary, tip: Dictionary) -> Array`: the changes, or [] when no clean fix exists.
  - `static func effort_after(store: KitStore, tips: Array) -> float`: every tip's `fix`, in order, on a copy, skipping any that `check_changes` refuses on that copy; then `Arrangement.effort` of the result.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_arrangement_fix.gd`:

```gdscript
func test_far_ride_fix_brings_it_into_its_zone() -> void:
	var store := KitStore.new(_rock_with_far_ride())
	var world := KitWorld.compute(store.doc)
	var m := Arrangement.measure(store.doc, world)
	var tip := Arrangement.tips(store.doc, world, m)[0]
	var fix := ArrangementFix.find(store, world, m, tip)
	assert_false(fix.is_empty())
	assert_eq(store.apply_changes(fix), "")
	var after := Arrangement.measure(store.doc, KitWorld.compute(store.doc))
	assert_near(Arrangement.entry(after, tip["ids"][0])["over"], 0.0, 1e-6)
	assert_true(Overlap.check(store.doc, KitWorld.compute(store.doc)).is_empty())

func test_fix_is_one_undo_step() -> void:
	# apply_changes(fix) then one undo(): store.doc == the doc before, exactly.

func test_fix_keeps_sides() -> void:
	# For every moved playable piece, side before == side after; a middle piece stays within MIDDLE_M.

func test_fix_never_slides_the_kick_or_the_throne() -> void:
	# A rack tom on the kick, set to every_bar and pushed out: the fix changes only the tom's holder params.

func test_locked_gives_no_fix() -> void:
	# Lock the ride's stand: find() == [].

func test_swap_fix_exchanges_places() -> void:
	# The swap kit from Task 3: after the fix the splash sits where the crash was (same parent and socket) and vice versa.

func test_height_and_angle_fixes_use_the_holder() -> void:
	# Snare stand at minimum height: the fix patches only the snare stand's "height"; the result is in the band.

func test_fix_stays_inside_the_walls() -> void:
	# Walls on, a small practice room with the ride's stand against the side wall: the fix leaves nothing outside (RoomFit.outside_ids empty).

func test_stale_fix_is_refused() -> void:
	# Work out the ride's fix, then add a floor tom (by add_item) exactly where the fix moves the stand: apply_changes(fix) != "" and doc is unchanged.

func test_no_chasing() -> void:
	# For each starter kit and the three test kits above: up to 10 times, apply the first tip that has a fix.
	# It ends with no tip that has a fix, within 10 steps, and no doc state repeats (compare KitFile.serialize).

func test_effort_after_is_lower() -> void:
	# Rock with ride and both crashes every_bar: effort_after < effort.

func test_one_fix_is_fast() -> void:
	# Metal, ride every_bar and pushed out; Overlap.check once first to build shapes; find() under 20 ms at the reference speed.

func test_extreme_drummers_stay_in_range() -> void:
	# Drummer height 100 cm and 220 cm, Rock with every crash every_bar: every params patch in every fix is within the type's ParamDef ranges.
```

Add to the world tests: `test_compute_subtree_matches_compute`. After changing a cymbal stand's height, `compute_subtree(doc, old_world, stand)` equals `compute(doc)`'s xforms for every id.

- [ ] **Step 2: Run them and see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh arrangement_fix`
Expected: FAIL. "ArrangementFix" is not declared.

- [ ] **Step 3: Implement `KitWorld.compute_subtree` and the three `KitStore` changes**

Share the work-doc building between `with_changes` and `check_changes`.

- [ ] **Step 4: Implement `ArrangementFix.find`**

The search below is the plan's design within the spec's rules under Fixes:

1. **Levers for piece P** (its mount chain runs from P up to the floor root):
   - too_far for a hand: every chain holder's number params named in `REACH_KEYS`, plus a slide of the floor root.
   - too_far for a foot: the floor root's slide only.
   - height: the nearest chain holder with "height".
   - angle: the nearest of P or its holders with "tilt", and then its "tilt_direction".
   - swap: exchange P's and Q's placements. For a mount, that is parent, socket, along and spin. For a floor piece, it is x and z, and each keeps its rot_y.
2. **The smallest change per lever.**
   - **A number setting:** step outward from its value both ways, by its `ParamDef` step (or range ÷ 40), up to `MAX_STEPS` each way. Measure P with `compute_subtree` for each step. Stop at the first value that brings P to 1 cm (or 1°) inside its zone or band, so a rounded tip can't come straight back.
   - **A slide:** move the root in 1 cm steps up to `MAX_SLIDE_M`, along the horizontal direction from P's centre toward the nearer shoulder (the hip for a foot). Everything on the root moves by the same vector, so measure by moving the centres directly.
   - **A swap that fails:** try each of the two pieces' nearest "height" lever once.
3. **Cost** is the cm moved by P's centre plus 5 per setting changed. A slide counts as 2 settings. Sort the candidates by cost.
4. **The first candidate that passes all of these wins.** Only `MAX_CHECKS` candidates may reach the store check, which is the slow step.
   - No changed item and no descendant of one is locked.
   - A slide's root is not the throne, and carries no Every bar piece other than P.
   - Every playable piece in the moved subtree keeps its side, and its effort doesn't rise.
   - For a swap, the pair's effort falls by at least `MIN_SWAP_GAIN`.
   - `store.check_changes(changes) == ""`.

- [ ] **Step 5: Implement `effort_after`,** then run the tests and see them pass

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED.

- [ ] **Step 6: Commit** `src/planning/arrangement_fix.gd src/core/kit_store.gd src/core/kit_world.gd tests/unit/test_arrangement_fix.gd` and the world test, with the message "One-press fixes through the store's checks".

---

### Task 5: Where the kit stands in the room

**Files:**
- Create: `src/planning/arrangement_room.gd`
- Test: `tests/unit/test_arrangement_room.gd` (new)

**Interfaces:**
- Consumes: `RoomGeometry.bounds`, `DRUMMER_SPOT`; `Arrangement.measure`'s body; `KitStore.check_changes`; `Units.format_short`.
- Produces, in `class_name ArrangementRoom`:
  - Constants: `const MIDDLE := Vector2(0.45, 0.55)`, `const WALL_GAP := 0.5`, `const PREFERRED := 0.38`, `const WIDTH_OUT := Vector2(0.44, 0.56)`.
  - `static func tip(doc: Dictionary, world: Dictionary, measured: Dictionary) -> Dictionary`. It returns `{}` unless the walls are on, the setting is "floor" (the practice room), there is a body, and the kit breaks a rule and a spot exists that meets both. Otherwise it returns `{"kind": "room", "ids": PackedStringArray(), "text": String, "rank": 0.0, "fix": Array}`.
  - `fix` holds the settings changes for `environment.room.from_back` and `environment.room.from_left`.
  - `static func kit_extent(doc: Dictionary, world: Dictionary) -> Rect2`: the floor outline (x, z) of every non-room, non-background item, from its world shapes' bounding spheres (`ModelShapes.of`, `Overlap.to_world`, `Overlap.bounds`).

- [ ] **Step 1: Write the failing tests:**

```gdscript
func test_kit_in_the_middle_gets_the_low_notes_tip() -> void:
	# Practice room 6 × 4 m with the head at 50 % of the length and width: one tip, text begins "Move the kit " and ends
	# ": in the middle of the room the low notes build up."; applying fix puts the head at 38 % or 62 % of the length (±1 cm) and outside the middle tenth of the width.

func test_kit_against_a_wall_gets_the_boom_tip() -> void:
	# from_back so the kit's outline is 0.2 m from the back wall: text ends ": right against a wall the low notes boom."; after the fix every side of kit_extent is ≥ 0.5 m from its wall.

func test_direction_words() -> void:
	# Lowering from_back by d is "toward the back wall"; raising from_left by d is "to the right". Both moves ≥ 3 cm: "Move the kit 40 cm toward the back wall and 10 cm to the right: …".

func test_no_tip_with_walls_off_or_on_a_stage() -> void:

func test_no_tip_when_the_room_is_too_small() -> void:
	# A 2 × 2 m room the kit nearly fills: {}.

func test_good_spot_gets_no_tip() -> void:

func test_room_fix_is_one_undo_step() -> void:
	# apply_changes(tip["fix"]) then undo(): from_back and from_left are back.
```

- [ ] **Step 2: Run them and see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh arrangement_room`
Expected: FAIL. "ArrangementRoom" is not declared.

- [ ] **Step 3: Implement `ArrangementRoom`.**
- The head is the body's `eye`, (x, z).
- The length fraction is measured from the front wall. In the middle tenth, the target is the nearer of `PREFERRED` and `1 - PREFERRED`. Across the width, the target is the nearer of `WIDTH_OUT`'s two.
- Then move the target the least distance that gives `WALL_GAP` round `kit_extent`. If none does, there is no tip.
- `from_back` is the drummer spot's distance to the back wall, so moving the kit d toward the back wall lowers `from_back` by d. `from_left` works the same way for the left wall.
- The text names the length move first. It names each move of 3 cm or more, joined by " and ". The reason clause comes from the rule the current spot breaks; when it breaks both, the middle wins.
- Cite the common room-setup advice in a comment, as the spec does.

- [ ] **Step 4: Run the tests and see them pass**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED.

- [ ] **Step 5: Commit** `src/planning/arrangement_room.gd tests/unit/test_arrangement_room.gd`, with the message "Room tip: where the kit stands in a practice room".

---

### Task 6: The Tips page, the Edit row and the tip highlight

**Files:**
- Create: `src/ui/tips_panel.gd`
- Modify: `src/ui/properties_panel.gd`, `src/scene/kit_view.gd`
- Test: `tests/unit/test_tips_panel.gd` (new), `tests/unit/test_properties_panel.gd` (or where the single-piece panel is tested), and the kit view test

**Interfaces:**
- Consumes: `Importance`, `KitStore.set_importance`, the tip dictionaries (Tasks 3 and 5), `Arrangement.NO_TIPS`, `NO_THRONE` and `LOCKED`.
- Produces, in `class_name TipsPanel`, built the way `RoomPanel` is (scroll container, `_section`, `_text`, `_button` style, touch-sized in touch mode):
  - Signals: `signal show_requested(index: int)`, `signal fix_requested(index: int)`
  - `func build(p_store: KitStore) -> void`
  - `func show_tips(r: Dictionary) -> void`. `r` is `{"has_body": bool, "effort": float, "after": float, "tips": Array, "pieces": Array}`.
    - `after` is −1.0 while the fixes are pending.
    - Each entry of `pieces` is `{"id", "label", "importance"}`, already in display order.
  - `static func effort_line(effort: float, after: float) -> String`:
    - pending: "Effort: 62 → …";
    - after < effort: "Effort: 62 → 48 after all fixes";
    - otherwise: "Effort: 62".
  - `const CAPTION := "Lower is easier; 0 means every piece is in its zone."`
  - `const PIECES_TITLE := "How often you play each piece"`
  - `func scroll_container() -> ScrollContainer`, `func effort_text() -> String`, `func tip_row(i: int) -> Dictionary` (`{"label", "show", "fix"}`) and `func importance_choice(id: String) -> OptionButton`
- Produces, in `PropertiesPanel`: `var importance_choice: OptionButton`. It is null for a non-playable piece. It holds the four `LABELS` in `VALUES` order under the label "How often you play it". It sits after the warnings, before the first settings section. Choosing calls `store.set_importance`.
- Produces, in `KitView`: the highlight kind `"tip"` in `KINDS`, drawn as a teal tint, `Color(0.2, 0.85, 0.75, 0.35)`, under the selection outline.

- [ ] **Step 1: Write the failing tests:**

```gdscript
func test_effort_lines() -> void:
	assert_eq(TipsPanel.effort_line(62.4, -1.0), "Effort: 62 → …")
	assert_eq(TipsPanel.effort_line(62.4, 47.6), "Effort: 62 → 48 after all fixes")
	assert_eq(TipsPanel.effort_line(0.0, 0.0), "Effort: 0")

func test_tip_rows_show_and_fix() -> void:
	# Two tips, the first with a fix: row 0 shows Fix, row 1 hides it; Show emits show_requested(1); Fix emits fix_requested(0).

func test_locked_tip_says_so() -> void:
	# A tip with locked == true: no Fix button, and a line Arrangement.LOCKED under its text.

func test_empty_and_no_throne_lines() -> void:
	# tips [] → one label Arrangement.NO_TIPS; has_body false → Arrangement.NO_THRONE and no effort line.

func test_importance_list_sets_the_store() -> void:
	# importance_choice(ride).select(index of "rarely") + item_selected → Importance.of(ride) == "rarely", one undo step.

func test_buttons_are_finger_sized_on_touch() -> void:
	# Touch theme: Show, Fix and each OptionButton are ≥ LayoutRules.TOUCH_TARGET tall.

func test_edit_panel_has_the_row_for_playable_pieces_only() -> void:
	# Selecting the ride: importance_choice shows "Often"; selecting its stand: importance_choice == null.

func test_tip_highlight() -> void:
	# kit_view.set_highlight([ride], "tip") → highlighted("tip") == [ride] and the ride's meshes have a material_overlay.
```

- [ ] **Step 2: Run them and see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh tips_panel`
Expected: FAIL. "TipsPanel" is not declared.

- [ ] **Step 3: Implement `TipsPanel`, the Edit row and the highlight,** as the Interfaces say.

- [ ] **Step 4: Run the tests and see them pass**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED, and `test_normal_unchanged.gd` is untouched.

- [ ] **Step 5: Commit** `src/ui/tips_panel.gd src/ui/properties_panel.gd src/scene/kit_view.gd` and the tests, with the message "Tips page, importance row and tip highlight".

---

### Task 7: Wiring, smoke runs, pictures and README

**Files:**
- Modify:
  - `src/main.gd`, `src/ui/right_panel.gd`;
  - `src/ui/touch/touch_shell.gd`, `src/ui/touch/layout_rules.gd`;
  - `tests/smoke/smoke_runner.gd`, `tests/smoke/touch_smoke.gd`;
  - `tests/unit/test_touch_shell.gd`;
  - `tools/shot.sh` (the usage line), `README.md`, `docs/android-checklist.md`.

**Interfaces:**
- Consumes: everything above.
- Produces, in `main.gd`:
  - `var tips_panel: TipsPanel`, `var tips_result: Dictionary`, `var tips_refreshes: int`, `var fix_rounds: int`
  - `func tips_shown() -> bool`
  - `func refresh_tips() -> void`
  - `func show_tip_piece(index: int) -> void`
  - `func apply_tip_fix(index: int) -> void`
  - The command-line option `--tips`, which opens the Tips page.
- Produces, in `RightPanel`: `PAGES := [["edit", "Edit"], ["room", "Room"], ["tips", "Tips"]]`.
- Produces, in `LayoutRules`: `PHONE_TABS` and `TABLET_TABS` end with `{"id": "tips", "label": "Tips"}`. The touch shell maps `"tips": "tips_tab"` and lists "tips" in `RIGHT_PAGES`.

- [ ] **Step 1: Write the failing tests**

In `tests/unit/test_touch_shell.gd`:
- Change `test_six_tab_labels_fit_a_small_phone` to `strip.set_tabs(LayoutRules.PHONE_TABS)`. Its six ids are now the real tabs. This keeps the test's intent; it is not skipped.
- Add `test_tips_tab_on_phone_and_tablet`: both layouts have a "tips" tab showing the Tips panel.

In `tests/smoke/smoke_runner.gd`, add a `_tips(main)` section run with the others, following the spec's "Smoke run" steps:
1. Open Tips. Set the ride to Every bar from the list. A tip names the ride.
2. Wait for the fixes (`fix_rounds` rises). Press its Fix. The effort text's number drops, `Overlap.check` is empty, and one undo restores the doc exactly.
3. Set the left crash to Rarely and a splash beside the snare to Every bar. If a swap tip shows, Fix swaps their parents.
4. Walls on, in a practice room with the head in the middle. The room tip shows, and its Fix changes `from_back`.

Also check that editing a piece while Tips is shown bumps `tips_refreshes` once a frame, not once per edit, and that Show sets the "tip" highlight.

In `tests/smoke/touch_smoke.gd`, add the same steps 1 and 2 on the phone layout through the "tips" tab.

- [ ] **Step 2: Run them and see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh touch_shell`
Expected: FAIL. There is no "tips" tab.

- [ ] **Step 3: Wire `main.gd`**
- **Building.** Build `tips_panel` with the store. Desktop: `right_panel.setup({"edit": …, "room": …, "tips": tips_panel})`. Touch: hand it to the shell as `"tips_tab"`, with `TouchScroll` on its scroll container.
- **Refreshing.** `refresh_tips` runs once a frame, coalesced like `_queue_room`, on store changes and on page or tab changes. It does work only while `tips_shown()`.
  - It measures, calls `Arrangement.tips` and appends `ArrangementRoom.tip` last (it doesn't count toward the 8).
  - Its importance list is `Arrangement.pieces_in_order`.
  - It shows the tips with `after = -1` and every `fix` empty, then starts a one-shot `_fix_timer` of `WARNING_DELAY`.
  - When the page isn't shown, it clears the "tip" highlight.
- **Working out fixes.** When the timer fires, `ArrangementFix.find` runs for one tip per frame, chained with `call_deferred`. Locked tips are skipped. After the last, `effort_after` runs and the panel is shown again with the fixes. `fix_rounds` goes up by one.
  - A store change in between drops the queue.
  - The room tip's fix is already there.
- **Show:** `camera_rig.look_at_spot(centre, toward the eye flattened with y 0.6 and normalized, 1.6)`, and `kit_view.set_highlight([id], "tip")`. For a swap, the highlight covers both ids, and the camera goes to the more played piece.
- **Fix:** `store.apply_changes(tip["fix"])`. If that returns a refusal, show the toast `Arrangement.STALE_FIX` and refresh the tips.
- **`--tips`** opens the Tips page, as `--walls=tips` opens Room.

- [ ] **Step 4: Run the tests and the smoke run**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED.

Run: `GODOT=/opt/godot/godot tools/smoke.sh` (in the background)
Expected: SMOKE OK, with no "fail" lines.

- [ ] **Step 5: Take the pictures and check them by eye** (they stay in build/shots and are not committed):
  - `tools/shot.sh build/shots/tips-desktop.png --kit="Rock 5-piece" --tips`
  - `tools/shot.sh build/shots/tips-touch.png --touch-layouts --tab=tips`
  - After setting the ride far in a probe kit, one picture with a tip showing.

- [ ] **Step 6: Write the docs**
- **README:** an "Arrangement tips" section after "Room acoustics", covering the importance values and where to set them, the Tips page, Show and Fix, the effort number, and the room tip.
- **`docs/android-checklist.md`:** two lines. The Tips tab scrolls and its buttons are finger-sized. Fix doesn't stall the frame.
- **`tools/shot.sh`:** add `--tips` to the usage line.

- [ ] **Step 7: Commit** every file above, with the message "Tips page wired on desktop and touch; smoke runs, README".

---

## Self-review notes (for the plan's author; not steps)

- **Spec coverage.** Each part of the spec maps to a task:
  - importance and file v4: Task 1;
  - zones, effort and the reach warning: Task 2;
  - tips and their copy: Task 3;
  - fixes, undo, locks and stale fixes: Task 4;
  - the room tip: Task 5;
  - the page, the Edit row and Show's highlight: Task 6;
  - wiring, the fix pause, the toast, smoke, pictures and docs: Task 7.
- **Plan decisions beyond the spec,** to be named to the user:
  - Only the first snare and hi-hat start at Every bar.
  - Height and angle tips cover the stick-played kit pieces only (`STICK_DRUMS`, `ANGLED`), so cajons and congas get none.
  - Tips rank by the effort they account for.
  - The room tip comes last, outside the cap of 8.
  - Fixes are worked out one tip per frame.
  - Distances use a new whole-cm `Units.format_short`, because `format_distance` shows metres in a cm kit.
  - With no spot meeting both room rules, there is no room tip.
