# New cymbals (batch 1 of 4) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One catalog entry per cymbal type, the new cymbals on the user's list (pang, mega-bell ride, Zil-Bel, ice bell, cup chimes, crotales, spiral stacker, clash cymbals, ride and hi-hat pads), real see-through holes in High detail, and old kits opening as before.

**Architecture:** The single `Cymbal` part type becomes a per-type config class (like `HandDrum`), registered once per cymbal type; all keep drawing through `CymbalMesh`. Holes are cut in High by a spatial shader that discards fragments inside holes, found from each vertex's own (x, z) carried in UV2 (UV2 survives `MeshMerge`; a discard also cuts the shadow — both checked in a spike); Normal paints them as one merged mesh of dark spots. Kit files move to version 2 with a migration that turns old "cymbal" items into the new entries.

**Tech Stack:** Godot 4.8, GDScript (tabs), the repo's own test runner (`tools/test.sh`) and smoke run (`tools/smoke.sh`).

**Spec:** `docs/superpowers/specs/2026-12-16-new-instruments-design.md` (batch 1 section, plus Goals, Anti-goals, Constraints).

## Global Constraints

- Every part is drawn by code; one builder per part type draws both detail levels, reading `Detail.high()` while building.
- What places a piece — sockets, strike points, mount offsets, `CymbalMesh.profile` — never reads the detail level.
- A High model's bounds stay within 2 cm of its Normal model's (`test_high_bounds_within_2cm_of_normal`).
- One High piece rebuilds within 50 ms at its defaults, its minimum and its maximum param set (`test_high_piece_rebuild_is_fast`; the maximum set switches every boolean on and takes each choice's last option).
- The starter kits' Normal output stays exactly as today (`test_normal_unchanged.gd` GOLDEN, `test_detail_budget.gd` NORMAL_MESHES), and switching a starter kit to High stays within 3000 ms.
- Kits saved before this change open with every piece, at the same place, with the same settings — except: holes switched on become O-Zone holes, and (outside free mode) a size outside its new entry's range is brought into range with a note.
- Run tests with `GODOT=/opt/godot/godot tools/test.sh [filter]` (ends "ALL TESTS PASSED (n)") and `GODOT=/opt/godot/godot tools/smoke.sh` (ends "SMOKE OK").
- Commits end with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01MTu58tPireLiEUGFAhAtYm
  ```

## Review Focus

1. A holed cymbal turned upside down, stacked, or rebuilt after a detail switch: its holes stay where its painted spots were (Task 1, `test_inverted_holed_cymbal_keeps_its_holes`).
2. Hovering a holed High cymbal, or a warning on it: the tint covers the metal but the holes stay see-through (Task 1, `test_tint_on_a_holed_cymbal_keeps_its_holes`).
3. Odd old kits: a cymbal with no kind, an unknown kind, holes and rivets on a bell, a 30 in crash in free mode (Task 3 tests).
4. Every switch on at once (perforated + low volume + rivets + jingles + chain + upside down): it builds, labels as one readable sentence, and stays in budget (Task 4, `test_label_with_every_extra`; the budget test's maximum set).
5. A new entry dropped onto a rack or stand finds its arm exactly as the old Cymbal did (Task 2, `test_new_cymbal_entries_route_like_the_old_one`).

---

### Task 1: Real holes

**Files:**
- Create: `src/geometry/cymbal_holes.gd`
- Modify: `src/geometry/mesh_kit.gd`, `src/geometry/cymbal_mesh.gd`, `src/scene/kit_view.gd`
- Test: `tests/unit/test_cymbal_holes.gd`

**Interfaces:**
- Produces `class_name CymbalHoles`:
  - `static func layout(pattern: String, size_in: float) -> Array[Vector3]` — hole centres and radii in the cymbal's own space: (x, z, radius), metres. Patterns `"none"`, `"o_zone"`, `"trash"`, `"perforated"`; at most 64 holes.
  - `static func lattice(size_in: float) -> Dictionary` — the low-volume perforation `{"inner", "outer", "pitch", "radius"}` (metres) and `static func in_lattice(xz: Vector2, lat: Dictionary) -> bool`, the GDScript twin of the shader's lattice test.
  - `static func look_of(m: StandardMaterial3D) -> Dictionary` and `static func material(look: Dictionary, holes: Array[Vector3], lat: Dictionary, cut: bool) -> ShaderMaterial` (meta `"cymbal_holes"` = true; cached by its inputs; `cut` false paints the holes `spot_color` instead of discarding).
  - `static func tint(color: Color, holed: ShaderMaterial) -> ShaderMaterial` — a hover/warning tint that discards the same holes.
  - `static func spots_mesh(prof: PackedVector2Array, holes: Array[Vector3]) -> ArrayMesh` — Normal's painted spots, all in one mesh.
  - `static func walls_mesh(prof: PackedVector2Array, holes: Array[Vector3]) -> ArrayMesh` — High's hole edges (metal thickness), for holes 1 in across or more.
- Produces `MeshKit.lathe(profile, segments, uv_mode, xz_uv2 := false)` and the same last argument on `lathe_instance`: UV2 = each vertex's (x, z).
- Produces `CymbalMesh.underside_y(prof, r) -> float`; `CymbalMesh.build` opts `"holes"` takes a pattern String (a bool `true` still means `"o_zone"`) and `"low_volume"` (bool).

Layout values:
- **O-Zone:** hole diameter `min(1.5 in, 0.085 × size)`; 6 holes under 17 in, 8 from 17 in; centres on a ring at 0.6 R, the first at angle 0 (+Z), evenly spaced.
- **Trash:** a fixed pseudo-random layout seeded by `int(size × 2)`; diameters cycle through 0.03, 0.045, 0.06, 0.08 × size; `clampi(roundi(size × 1.4), 8, 32)` holes, each wholly between 0.33 R and 0.9 R, with at least the larger radius of metal between any two.
- **Perforated:** hole diameter `min(0.5 in, 0.035 × size)`; rings at 0.5 R and 0.75 R, `mini(28, floori(TAU × r / (2.4 × d)))` holes per ring, the outer ring turned half a pitch.
- **Low volume (lattice):** 4 mm holes on a 9 mm pitch, from `CymbalMesh.HOLE_R + 6 mm` (the bell included) to R − 7 mm; ring k at `inner + k × pitch` holds `floori(TAU × r_k / pitch)` holes, odd rings turned half a pitch.

The shader (code string in `CymbalHoles`, like `Highlights`): spatial; uniforms for the look (`albedo`, `metallic`, `roughness`, `specular` 0.5, `normal_tex`/`normal_scale`/`use_normal`, `roughness_tex`/`use_roughness_tex` read from the red channel, `anisotropy`, `uv1_scale`), `holes` (vec4[64]: x, z, radius) with `hole_count`, `lattice` (vec4: inner, outer, pitch, radius) with `use_lattice`, `cut`, `spot_color`. The vertex stage scales UV by `uv1_scale`; the fragment stage tests UV2 against the holes and the lattice, then either discards (`cut`) or paints `spot_color`, else shades like `StandardMaterial3D` (`ANISOTROPY_FLOW = vec2(1, 0)`).

Which material where: High bronze with holes → `material(look_of(Pbr.cymbal(finish)), layout, {}, true)` plus `walls_mesh` in `Pbr.cymbal(finish)`; Normal bronze with holes → today's material plus `spots_mesh` (in a dark `Materials.plastic`, as today's spots); low volume (either level) → `material({albedo Color(0.42, 0.42, 0.43), metallic 0.6, roughness 0.55}, layout, lattice(size), Detail.high())`. Holes and low volume can both be on. Today's five individual spot cylinders go away.

KitView: `_set_overlay` gives a mesh whose `material_override` has meta `"cymbal_holes"` the same overlay chain, but with each tint made by `CymbalHoles.tint(color, that_material)` (cached by key and material); the selection outline stays as is.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_cymbal_holes.gd`:
  - `test_o_zone_follows_sabian`: `layout("o_zone", 16).size() == 6`, `layout("o_zone", 18).size() == 8`; at 18 every radius is 0.75 × 0.0254 (±1e-6) and every centre is 0.6 × 9 × 0.0254 from the axis (±1e-6).
  - `test_small_o_zone_holes_shrink`: at 4 in each radius is 0.085 × 4 × 0.0254 / 2.
  - `test_layouts_stay_on_the_bow_and_apart`: for each pattern and sizes 4, 8, 14, 18, 24, 26: count ≤ 64, every hole wholly within [0.3 R, 0.92 R], no two holes overlap.
  - `test_trash_layout_is_the_same_every_time`: two calls at 16 are equal; 16 and 18 differ.
  - `test_low_volume_lattice_covers_the_bell`: `lattice(18)["inner"]` < the crash bell radius; `in_lattice` true at ring 0's first hole centre, false half a pitch beside it, false beyond `outer`.
  - `test_lathe_can_carry_its_xz_as_uv2`: a Normal and a High `MeshKit.lathe(..., true)`: every UV2 equals its vertex's (x, z).
  - `test_normal_holes_are_one_painted_mesh`: a Normal 18 in crash with holes `"o_zone"` has exactly one mesh more than without holes, named `"HoleSpots"`, and its material is not a ShaderMaterial.
  - `test_high_holes_are_cut_by_the_shader`: a High 18 in crash with `"o_zone"`: its body's material is a ShaderMaterial with meta `"cymbal_holes"`, `cut` true, `hole_count` 8, `holes[i]` equal to `layout("o_zone", 18)[i]`; `albedo`, `roughness`, `normal_tex`, `anisotropy` and `uv1_scale` equal `Pbr.cymbal("traditional")`'s.
  - `test_big_holes_show_their_edge_in_high`: High `"o_zone"` at 18 has a `"HoleWalls"` mesh; `"perforated"` at 18 has none; Normal never has one.
  - `test_low_volume_paints_in_normal_and_cuts_in_high`: body material has `use_lattice` true, `cut` false in Normal and true in High.
  - `test_inverted_holed_cymbal_keeps_its_holes`: High crash `"o_zone"`, inverted: the body mesh's UV2 equals its vertices' (x, z) in the body's own space (holes follow the flip).
  - `test_tint_on_a_holed_cymbal_keeps_its_holes`: a KitView bound to a store holding one High crash with `"o_zone"`, `set_highlight([id], "hover")`: the body's `material_overlay` is a ShaderMaterial whose `holes` and `hole_count` equal the body material's.
  - `test_placement_ignores_holes`: `profile`, strike points and the Normal AABB of a crash are the same with and without holes.
- [ ] **Step 2: Run them and see them fail.** Run: `GODOT=/opt/godot/godot tools/test.sh test_cymbal_holes` — Expected: FAIL (parse error: `CymbalHoles` not declared).
- [ ] **Step 3: Implement** `CymbalHoles`, the lathe's `xz_uv2`, `CymbalMesh.underside_y` and the new `CymbalMesh.build` opts, and the KitView overlay, as above.
- [ ] **Step 4: Run them and see them pass.** Run: `GODOT=/opt/godot/godot tools/test.sh test_cymbal_holes` — Expected: all pass.
- [ ] **Step 5: Run the whole suite.** Run: `GODOT=/opt/godot/godot tools/test.sh` — Expected: "ALL TESTS PASSED".
- [ ] **Step 6: Commit** `src/geometry/cymbal_holes.gd`, `src/geometry/mesh_kit.gd`, `src/geometry/cymbal_mesh.gd`, `src/scene/kit_view.gd`, `tests/unit/test_cymbal_holes.gd` (+ `.uid` files): "Real cymbal holes in High, painted spots in Normal".

### Task 2: One catalog entry per cymbal type

**Files:**
- Modify: `src/catalog/cymbals/cymbal.gd`, `src/catalog/catalog.gd`, `src/geometry/cymbal_mesh.gd`, `src/presets/starter_kits.gd`
- Modify (tests that name `"cymbal"`): `tests/unit/test_cymbals.gd`, `test_high_cymbals.gd`, `test_planning.gd`, `test_overlap_guard.gd`, `test_tom_mounts.gd`, `test_drag_drop.gd`, `test_extended_hardware.gd`, `test_starter_kits.gd`, `test_core_hardware.gd`, `tests/smoke/smoke_runner.gd`
- Test: `tests/unit/test_cymbal_entries.gd`

**Interfaces:**
- Consumes `CymbalMesh.build` opts `"holes"` (String) and `"low_volume"` from Task 1.
- Produces `Cymbal.new(type_id := "crash_cymbal")` for the type ids in `Cymbal.SINGLES` order: `crash_cymbal`, `splash_cymbal`, `crash_ride_cymbal`, `ride_cymbal`, `china_cymbal`, `pang_cymbal`, `swish_cymbal`, `effect_cymbal`, `bell_cymbal`. `Cymbal.WEIGHTS` and `Cymbal.surface_height` stay.
- Produces `static func Cymbal.mesh_kind(type_id: String, p: Dictionary) -> String` (the `CymbalMesh` shape), `static func Cymbal.is_single(type_id: String) -> bool`, and `const Cymbal.FROM_KIND` — old kind → `[type_id, params]`: crash → `crash_cymbal`; splash → `splash_cymbal`; crash_ride → `crash_ride_cymbal`; ride → `ride_cymbal` `{kind: standard}`; flat_ride → `ride_cymbal` `{kind: flat}`; china → `china_cymbal`; swish → `swish_cymbal`; bell → `bell_cymbal` `{kind: bell}`; effect → `effect_cymbal`.

| Type id | Name | Subcategory | Size range (default) | Type setting (`kind`) | Holes default | Low volume |
|---|---|---|---|---|---|---|
| crash_cymbal | Crash cymbal | Crashes & splashes | 8–24 (18) | | none | yes |
| splash_cymbal | Splash cymbal | Crashes & splashes | 4–14 (10) | | none | yes |
| crash_ride_cymbal | Crash/ride cymbal | Crashes & splashes | 16–24 (20) | | none | yes |
| ride_cymbal | Ride cymbal | Rides | 16–26 (20) | standard, flat, mega_bell | none | yes |
| china_cymbal | China cymbal | Chinas & effects | 6–26 (18) | | none | yes |
| pang_cymbal | Pang cymbal | Chinas & effects | 12–22 (18) | | none | |
| swish_cymbal | Swish cymbal | Chinas & effects | 14–24 (20) | | none | |
| effect_cymbal | Effect cymbal | Chinas & effects | 6–22 (16) | | trash | |
| bell_cymbal | Bell cymbal | Bells & chimes | 4–12 (8) | bell, zil_bel, ice_bell | none | |

Every entry: `size` (step 1.0), `weight` (medium), the `kind` choice where listed (label "Type"), `finish` (group Finish), and in group Extras: `holes` (None, O-Zone, Trash, Perforated), `low_volume` where listed, `rivets` ("Rivets (sizzle)"; default true only on Swish), `inverted`. Descriptions carry the usual names so search finds them: Ride mentions "flat", "mega-bell" and "sizzle (rivets)"; Effect mentions "O-Zone", "trash" and "perforated"; Bell mentions "Zil-Bel" and "ice bell"; Pang says "china-like". Mounts and holder as today (cymbal post, `boom_cymbal_stand`); strike point as today.

New `CymbalMesh.SHAPES`: `mega_ride` (bell about 0.40 of the diameter, taller than `ride`'s), `pang` (an upturn smaller and lower than `china`'s, rounder bell), `zil_bel` (bell over about 0.6 of the diameter, very thick), `ice_bell` (bell about 0.5 of the diameter, small lip). Exact numbers are the implementer's, held by the tests below.

Labels: name, size, then `", low volume"` when on, then `" with "` and the features joined with commas and a final "and": `"O-Zone holes"` / `"trash holes"` / `"perforations"`, `"rivets"`. Ride and Bell put the type first: "Flat ride cymbal", "Mega-bell ride cymbal", "Zil-Bel", "Ice bell"; standard ride and plain bell use the entry name. Task 4 adds jingles and the chain to the same list.

The catalog shows the cymbal subcategories in this order: Crashes & splashes, Rides, Chinas & effects, Bells & chimes, Hi-hats, Stacks, Hand cymbals, Gongs (registration order in `Catalog._types`).

Starter kits use `Cymbal.FROM_KIND` in place of `"cymbal"` + kind, so they look exactly as before.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_cymbal_entries.gd`:
  - `test_every_cymbal_type_has_its_own_entry`: all nine ids registered in category cymbals with the subcategories above; `PartRegistry.get_type("cymbal") == null`.
  - `test_sizes_and_defaults_match_the_table`.
  - `test_each_entry_builds_to_its_size`: Normal AABB width = size ± 4 mm at min and max, every kind option.
  - `test_mega_bell_is_bigger_than_a_standard_bell`: at 21 in, `top_y` of `mega_ride`'s profile > `ride`'s, and its bell reaches farther out.
  - `test_pang_turns_up_less_than_china`: at 18 in, the edge rise above the lowest bow point is smaller for pang than china, but above zero.
  - `test_labels`: "Crash cymbal 18 in"; "Flat ride cymbal 20 in"; "Mega-bell ride cymbal 21 in"; "Zil-Bel 7 in"; "Swish cymbal 20 in with rivets"; "Effect cymbal 16 in with trash holes"; "Crash cymbal 18 in, low volume, with O-Zone holes and rivets".
  - `test_search_finds_them_by_their_usual_names`: `CatalogPanel.matches` — "o-zone" and "trash" find effect_cymbal; "sizzle" and "mega" find ride_cymbal; "zil" finds bell_cymbal; "pang" finds pang_cymbal.
  - `test_new_cymbal_entries_route_like_the_old_one`: `PlanAdd.plan` with the rack selected gives `["multi_clamp", "cymbal_arm", "pang_cymbal"]`; with nothing selected, `["boom_cymbal_stand", "ride_cymbal"]`.
- [ ] **Step 2: Run them and see them fail.** Run: `GODOT=/opt/godot/godot tools/test.sh test_cymbal_entries` — Expected: FAIL (no `crash_cymbal`).
- [ ] **Step 3: Implement** the config class, the shapes, the catalog order and the starter kits. Move the old tests from `"cymbal"` + kind to the new ids (`Cymbal.FROM_KIND` / `Cymbal.mesh_kind` where a test reads a kind), keeping what each asserts.
- [ ] **Step 4: Run them and see them pass.** Run: `GODOT=/opt/godot/godot tools/test.sh test_cymbal` — Expected: all pass.
- [ ] **Step 5: Run the whole suite.** Run: `GODOT=/opt/godot/godot tools/test.sh` — Expected: "ALL TESTS PASSED", with `test_normal_unchanged` and `test_detail_budget` unchanged.
- [ ] **Step 6: Commit** "One catalog entry per cymbal type".

### Task 3: Kit files version 2

**Files:**
- Modify: `src/core/kit_doc.gd` (`VERSION := 2`), `src/core/kit_file.gd`
- Test: `tests/unit/test_kit_file.gd`

**Interfaces:**
- Consumes `Cymbal.FROM_KIND` (Task 2).
- Produces a version 1 → 2 migration in `KitFile.MIGRATIONS` (make it a `static var` if a const can't hold the Callable).

Migration of each raw item with type `"cymbal"`: kind = its `kind` param, `"crash"` when missing or unknown; type and extra params from `FROM_KIND`; `holes`: true → `"o_zone"`, anything else → `"none"`; `rivets` and `inverted`: the saved value, false when missing (not the new entry's default); `size`, `weight`, `finish` kept; the old `kind` key dropped unless the new entry has its own `kind`. After the items are sanitised, count the migrated cymbals whose size changed and add the note "Adjusted 1 cymbal size to fit its new catalog entry." or "Adjusted %d cymbal sizes to fit their new catalog entries." Free mode keeps sizes as sanitising already does.

- [ ] **Step 1: Write the failing tests** (version 1 kit text written inline in each test):
  - `test_version_1_cymbals_open_as_their_new_entries`: one of each old kind: type, `kind`, size, weight and finish as mapped; ids and placements unchanged.
  - `test_old_holes_become_o_zone_and_rivets_stay`: an old bell with holes and rivets → `bell_cymbal`, holes `"o_zone"`, rivets true.
  - `test_old_swish_without_rivets_stays_without`: no `rivets` key → `swish_cymbal` with rivets false.
  - `test_old_effect_keeps_no_holes`: → `effect_cymbal`, holes `"none"`.
  - `test_out_of_range_sizes_come_into_range_with_a_note`: a 26 in crash → 24, the note text exact; two such → the plural note.
  - `test_free_mode_keeps_sizes_past_the_ranges`: a free-mode kit's 30 in crash stays 30, no note.
  - `test_missing_or_unknown_kind_opens_as_a_crash`.
  - `test_a_kit_saved_now_says_version_2_and_reopens_the_same`.
- [ ] **Step 2: Run them and see them fail.** Run: `GODOT=/opt/godot/godot tools/test.sh test_kit_file` — Expected: FAIL (old cymbals skipped as unknown parts).
- [ ] **Step 3: Implement** the migration and the note.
- [ ] **Step 4: Run them and see them pass**, then the whole suite. Run: `GODOT=/opt/godot/godot tools/test.sh test_kit_file`, then `GODOT=/opt/godot/godot tools/test.sh` — Expected: all pass; "ALL TESTS PASSED".
- [ ] **Step 5: Commit** "Kit files version 2: old cymbals open as the new entries".

### Task 4: Jingles, chain sizzler and hi-hat extras

**Files:**
- Modify: `src/catalog/cymbals/cymbal.gd`, `src/geometry/cymbal_mesh.gd`, `src/catalog/cymbals/hihat_cymbals.gd`
- Test: `tests/unit/test_cymbal_extras.gd`

**Interfaces:**
- Consumes Task 1's low-volume material, Task 2's label builder.
- Produces params `jingles` ("Jingles") and `chain` ("Chain sizzler") in Extras on every single cymbal; on Hi-hat cymbals `low_volume` and `jingle_ring` ("Jingle ring"); `CymbalMesh.build` opts `"jingles"`, `"chain"`.

Values: jingle pairs — 3 under 12 in, 4 under 18 in, else 6 — on pins through the bow at 0.84 R, evenly spaced and turned half a step from +Z; each jingle 1.5 in across (Normal: flat discs; High: domed, from a shared mesh as the tambourine's are). Chain — two strands, at 90° and 210°, each lying on the top surface from 0.12 R to the edge and drooping 2 cm past it, starting under the wing nut (Normal: a 2 mm tube; High: 3 mm beads from one shared mesh, tagged tiny). Hi-hat low volume applies to both cymbals; the jingle ring is 6.3 in across with 6 jingle pairs, clamped to the clutch above the top cymbal. None of these move strike points.

- [ ] **Step 1: Write the failing tests:**
  - `test_jingle_pairs_by_size`: High `Detail.count(root, "jingle")` = 6 at 10 in, 8 at 16 in, 12 at 20 in.
  - `test_chain_lies_on_the_bow_and_hangs_past_the_edge`: the chain's points lie no lower than the top surface (−0.5 mm) inside R, and its AABB reaches past R.
  - `test_hihat_low_volume_cuts_both_cymbals_in_high`.
  - `test_jingle_ring_sits_above_the_top_cymbal`.
  - `test_extras_leave_strike_points_alone`.
  - `test_label_with_every_extra`: "Crash cymbal 18 in, low volume, with perforations, rivets, jingles and a chain sizzler"; hi-hats "Hi-hat cymbals 14 in (pair), low volume, with a jingle ring".
- [ ] **Step 2: Run and see them fail.** Run: `GODOT=/opt/godot/godot tools/test.sh test_cymbal_extras` — Expected: FAIL (unknown params).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them, then the whole suite.** Expected: all pass; "ALL TESTS PASSED" (the budget test now builds every extra at once).
- [ ] **Step 5: Commit** "Jingles, chain sizzlers, low-volume and jingle-ring hi-hats".

### Task 5: Cup chimes and crotales

**Files:**
- Create: `src/catalog/cymbals/chime_stack.gd` (`class_name ChimeStack extends PartType`, configs `"cup_chimes"` and `"crotales"`)
- Modify: `src/catalog/catalog.gd`
- Test: `tests/unit/test_bells_chimes.gd`

**Interfaces:**
- Produces part types `cup_chimes` and `crotales`: category cymbals, subcategory Bells & chimes, mounted on a cymbal post, default holder `boom_cymbal_stand`. Params: `count` (unit "count") — cup chimes 1–5 (3), crotales 1–4 (2); `largest` (in) — cup chimes 2.5–7 (6), crotales 3.5–6 (5), step 0.5; `finish`.

Each piece up the threaded rod is smaller: cup chimes by 0.75 in (never below 1.5 in), crotales by 0.5 in (never below 2.5 in). Cup chimes are deep cups, bell up, each on a felt. Crotales are 4.5 mm thick discs with a raised centre boss 1.5 in across and 6 mm high, each on a felt. Strike points `"cup_1"`…/`"disc_1"`…, bottom to top, hand, on each piece's playing surface. Labels: "Cup chimes, 3 (6, 5.25 and 4.5 in)", "Cup chime 6 in"; "Crotales, 2 (5 and 4.5 in)", "Crotale 5 in".

- [ ] **Step 1: Write the failing tests:** `test_stack_has_count_pieces_each_smaller_above` (strike points: count, rising, ring radii shrinking), `test_largest_piece_sets_the_width` (AABB width = largest ± 4 mm), `test_crotales_are_thick_with_a_boss`, `test_more_pieces_make_a_taller_stack`, `test_labels`, `test_they_go_on_a_boom_stand`.
- [ ] **Step 2: Run and see them fail.** Run: `GODOT=/opt/godot/godot tools/test.sh test_bells_chimes` — Expected: FAIL (`ChimeStack` not declared).
- [ ] **Step 3: Implement** (High: finer lathes, felts and a threaded rod with a wing nut on top, as on the cymbals).
- [ ] **Step 4: Run them, then the whole suite.** Expected: all pass; "ALL TESTS PASSED".
- [ ] **Step 5: Commit** "Cup chimes and crotales".

### Task 6: Spiral stacker and clash cymbals

**Files:**
- Create: `src/catalog/cymbals/spiral_stacker.gd` (`class_name SpiralStacker`), `src/catalog/cymbals/clash_cymbals.gd` (`class_name ClashCymbals`)
- Modify: `src/catalog/catalog.gd`, `src/geometry/cymbal_mesh.gd` (shape `clash`)
- Test: `tests/unit/test_spiral_clash.gd`

**Interfaces:**
- Produces `spiral_stacker` (subcategory Stacks; cymbal post; `boom_cymbal_stand`). Params: `spiral_size` 10–12 step 2 (10); `base_kind` china, crash, splash (china); `base_size` 10–24 (14); `finish`. The base is drawn at `max(base_size, spiral_size)`.
- Produces `clash_cymbals` (subcategory Hand cymbals; floor piece). Params: `size` 14–22 (18), `weight` (medium), `finish`, `cradle_height` cm 70–100 (85).

Spiral: a centre plate 1.25 in in radius sits on a felt on the base's bell; from it, a strip three turns long winds out to the spiral's edge (pitch = (R − plate) / 3, strip width = pitch − 0.25 in, 0.9 mm thick), lying on the base cymbal's top surface, lifted by the felt at the plate and resting on the bow at the edge. Strike point on the spiral at 0.7 R. Label: "Spiral stacker 10 in on a 14 in china".

Clash cymbals: a tripod stand with a padded U cradle at `cradle_height`; the pair stands on edge in it, faces vertical, bells outward, about 2 cm apart, each with a 3 in leather pad and a strap loop through the bell. Strike point at the top of the pair. Label: "Clash cymbals 18 in (pair)".

- [ ] **Step 1: Write the failing tests:** `test_spiral_rests_on_the_cymbal_below` (sampled strip points never below the base's top surface, and within 3 mm of it in the outer half), `test_spiral_is_its_size_and_base_never_smaller` (base 10 with spiral 12 draws a 12 in base; the label says so), `test_spiral_label`, `test_clash_pair_stands_in_its_cradle` (two cymbal bodies of the size, lowest point within 2 cm of the cradle height, top at cradle + size), `test_clash_has_two_straps`, `test_clash_is_a_floor_piece`, `test_clash_label`.
- [ ] **Step 2: Run and see them fail.** Run: `GODOT=/opt/godot/godot tools/test.sh test_spiral_clash` — Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them, then the whole suite.** Expected: all pass; "ALL TESTS PASSED".
- [ ] **Step 5: Commit** "Spiral stacker and clash cymbals".

### Task 7: Ride pad and hi-hat pad

**Files:**
- Modify: `src/catalog/electronic/pads.gd`, `src/catalog/catalog.gd`
- Test: `tests/unit/test_cymbal_pads.gd`

**Interfaces:**
- Produces `ElectronicPad.new("ride_pad")` (cymbal post, `boom_cymbal_stand`, `size` 13–20 (18)) and `ElectronicPad.new("hihat_pad")` (hi-hat seat, `hihat_stand`, `size` 12–14 (12), `gap` cm 0–3 (1.0)); subcategory Pads.

Ride pad: like the cymbal pad, with a raised rubber bell zone about 0.3 of the diameter and an edge zone; strike points `"bow"` (0.7 R) and `"bell"`. Hi-hat pad: a motion-sensor unit (4 in across) on the stand's seat and a rubber top pad `gap` above it on the clutch; strike point on the top pad's bow. Labels "Ride pad 18 in", "Hi-hat pad 12 in".

- [ ] **Step 1: Write the failing tests:** `test_ride_pad_has_a_raised_bell`, `test_hihat_pad_top_sits_gap_above_the_sensor`, `test_pads_mount_and_come_with_their_stands`, `test_labels`.
- [ ] **Step 2: Run and see them fail.** Run: `GODOT=/opt/godot/godot tools/test.sh test_cymbal_pads` — Expected: FAIL.
- [ ] **Step 3: Implement** (High as the existing pads do it).
- [ ] **Step 4: Run them, then the whole suite.** Expected: all pass; "ALL TESTS PASSED".
- [ ] **Step 5: Commit** "Ride pad and hi-hat pad".

### Task 8: Whole-app checks, README and pictures

**Files:**
- Modify: `tests/smoke/smoke_runner.gd`, `README.md`

- [ ] **Step 1: Add the smoke checks first:**
  - In High detail, with a top view, add an 18 in crash with O-Zone holes on its own stand at a clear spot. Capture the 3D view. Read the pixel at the screen position of one hole's centre (`camera.unproject_position` of its world point) and at a solid point of the bow. Undo, capture again, and read the same two pixels. Check "you can see through a hole in High": the hole pixel differs by less than 0.08 per channel between captures. Check "the bow hides what's behind it": the solid pixel differs by more than 0.15 in some channel.
  - Add a Pang cymbal from its catalog entry, and drag a Ride cymbal onto the floor with the preview.
- [ ] **Step 2: Run the smoke and read the results.** Run: `GODOT=/opt/godot/godot tools/smoke.sh` — Expected: SMOKE OK. If a check fails, debug it (the holes are already built; a failure means they are not see-through in the app).
- [ ] **Step 3: README:** list the new cymbals, the pads and real holes in High detail.
- [ ] **Step 4: Pictures for the user:** with `tests/visual/catalog_board.gd`, render every new cymbal entry (and a holed crash and a low-volume crash) in Normal and in High into the scratchpad, look at them, and send them to the user.
- [ ] **Step 5: Run the whole suite and the smoke once more.** Expected: "ALL TESTS PASSED"; SMOKE OK.
- [ ] **Step 6: Commit** "Batch 1: smoke checks and README for the new cymbals".
