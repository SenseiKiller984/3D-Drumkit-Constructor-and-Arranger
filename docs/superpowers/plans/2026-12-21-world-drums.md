# World drums (batch 4 of 4) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ten stick-played world drums, each in Normal and High detail and working with everything the app already does. Taiko: nagado-daiko, shime-daiko and okedo-daiko. Brazilian: surdo, repinique, caixa and cuíca. Also the bodhrán, the talking drum and the tabor.

**Architecture:**
- Each instrument is its own `PartType`, drawn by code at true size.
- Drums that sit where today's drums sit reuse those mounts:
  - The bodhrán hangs on a tom post like the frame drum.
  - The repinique, caixa and tabor sit in a snare basket by extending `MarchingSnare` or `SnareDrum`.
  - The talking drum and cuíca clamp onto a percussion post like a cowbell.
- The taiko and the surdo bring their own stands or legs.
- Three small geometry helpers carry what several drums share:
  - `TackRing`: rows of tacks round a head.
  - `RopeLacing`: rope or cords zig-zagging between two rings.
  - `TaikoStand`: the wooden slanted and low flat stands.
- One new head kind, natural `"skin"`.

**Tech Stack:** Godot 4.8, GDScript (tabs), the repo's own test runner (`tools/test.sh`) and smoke run (`tools/smoke.sh`).

**Spec:** `docs/superpowers/specs/2026-12-16-new-instruments-design.md`. Read the batch 4 section, plus Goals, Non-goals, Constraints, "Calls made while writing this up" and "Left to the builder".

## Global Constraints

- **Drawn by code.** Every part is drawn by code. One builder per part type draws both detail levels, reading `Detail.high()` while building.
- **Placement never reads the detail level.** That covers sockets, strike points and mount offsets. It also covers `NagadoDaiko.centre`/`radius_at`, `TaikoStand.axis`/`cradle_points`, `ShimeDaiko.head_axis`, `Surdo.batter_height` and `WorldCommon.cradle_centre_y`.
- **High bounds.** A High model's bounds stay within 2 cm of its Normal model's (`test_high_bounds_within_2cm_of_normal`).
- **Rebuild budget.** One High piece rebuilds within 50 ms at its defaults, its minimum and its maximum param set (`test_high_piece_rebuild_is_fast`).
- **Starter kits unchanged.** Their Normal output stays exactly as today (`test_normal_unchanged.gd` GOLDEN, `test_detail_budget.gd` NORMAL_MESHES). Switching a starter kit to High stays within 3000 ms. `SnareDrum` and `MarchingSnare` are refactored here; both must draw exactly as before when given their own params.
- **Saved kits open unchanged.** Kits saved before this change open with every piece, at the same place, with the same settings. No existing part changes its params.
- **Round things look round to the overlap guard** (batch 3's tenor bug). Every mesh drawn round an axis carries `lathe_radius`, so the overlap guard sees a cylinder, not a box. That means custom grids, rope, cords and tack rings. `MeshKit.lathe_instance` already sets it.
- **Shared meshes keep their tangents** (batch 3's lug cache). A merged or repeated mesh that has tangents carries the `"tangents"` meta, so the app's final merge does not rebuild them.
- **On stands, not on the drummer.** World drums stand on stands or legs, never on the drummer figure (spec non-goal).
- **Search finds accented names without the accent.** `CatalogPanel` search does not strip accents, so a description spells the plain form out wherever a name has one.
- **Running the checks.** Run tests with `GODOT=/opt/godot/godot tools/test.sh [filter]`, which ends "ALL TESTS PASSED (n)". Run the smoke check with `GODOT=/opt/godot/godot tools/smoke.sh`, which ends "SMOKE OK". After adding class files, run `timeout 600 /opt/godot/godot --headless --path . --import` so new class names register.
- **Commit trailer.** Commits end with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01MTu58tPireLiEUGFAhAtYm
  ```

## Calls made in this plan

- **Talking drum type is set by size**, as the conga already names quinto, conga or tumba. The spec asks for a Type setting, tama (5 × 10) or dondo (7 × 15). This app has no way for one setting to change others, so a Type choice could not set the sizes. Instead the sizes are the settings, and the drum is called a tama up to 12 in long and a dondo from 12.5 in. The parts list and search use both names.
- **The shime's low angled stand** is a short tripod with a tilting snare-stand basket, angled 30° toward the player, head centre about 55 cm up. The nagado and okedo use wooden taiko stands.
- **Caixa wires.** `SnareDrum` learns to put its wires on the batter head when a piece's `wires` param is "top". Only the caixa has that param, so every existing snare is unchanged.
- **Repinique.** It is the marching snare's build without the snares: tall hoops, tube lugs, metal shell.

## Review Focus

1. **Overlap shapes round rope, cords and tacks.** A tack ring, rope zig-zag or cord cage drawn without `lathe_radius` turns into a square box, and the guard refuses clear air beside the drum (batch 3's tenors). Task 7, `test_no_square_boxes_round_the_world_drums`, over all ten at defaults, minimum and maximum.
2. **Taiko at the far ends of their ranges.** Cases: a 36 in nagado on the slanted stand, a 12 in on the low flat stand, and a 30 × 36 in okedo. The barrel rests on both cradles, nothing goes below the floor, and the stand stays under the drum, in both levels. Task 2, `test_the_stand_carries_the_barrel`; Task 3, `test_okedo_rests_on_its_stand`.
3. **Snare wires on the batter head.** A caixa with wires on top has every wire above its batter head and none through it. Switched to bottom, they hang under the bottom head. A plain snare drum still has its wires underneath. Task 4, `test_caixa_wires_top_or_bottom`.
4. **Drums on a percussion stand.** Added from the catalog, the talking drum and the cuíca come on a percussion stand at 80 cm. The drum clears the stand's clamp and post. Task 5, `test_cradle_drums_come_on_a_percussion_stand`.
5. **Searching by the usual names, with and without accents.** "taiko", "nagado", "chu daiko", "shime", "okedo", "surdo", "repique", "repinique", "caixa", "samba", "bodhran", "bodhrán", "talking drum", "tama", "dondo", "cuica", "cuíca", "tabor" and "field drum" each find their entry. Search tests in Tasks 1–6.

---

### Task 1: Natural skin heads, tack rings and the bodhrán

**Files:**
- Create: `src/catalog/drums/world_common.gd`, `src/geometry/tack_ring.gd`, `src/catalog/drums/bodhran.gd`
- Modify: `src/geometry/materials.gd`, `src/geometry/pbr.gd`, `src/geometry/mesh_kit.gd`, `src/catalog/catalog.gd`
- Test: `tests/unit/test_bodhran.gd`

**Interfaces:**
- **Produces head kind `"skin"`** for `Materials.head` and `Pbr.head`.
  - Normal: `Color8(222, 200, 160)`, roughness 0.85, opaque, no texture.
  - High: the same colour, roughness 0.8, `coating_normal` at strength 0.9, triplanar at `COATING_SCALE`.
  - `DrumCommon.HEAD_OPTIONS` is unchanged.
- **Produces `MeshKit.repeated(mesh: Mesh, xforms: Array[Transform3D]) -> ArrayMesh`.**
  - One triangle surface holding a copy of surface 0 of `mesh` at each transform.
  - Sets the `"tangents"` meta when `mesh` has it.
- **Produces `class_name WorldCommon`:**
  - `const SKIN_HEADS := [["skin", "Natural skin"], ["coated", "Coated"], ["clear", "Clear"], ["black", "Black"]]`.
  - `static func skin_heads(defs: Array[ParamDef], default_kind := "skin") -> Array[ParamDef]`: gives every `top_head`/`bottom_head` choice in `defs` the `SKIN_HEADS` options and `default_kind` as its default; returns `defs`.
  - `static func rope() -> Material`: `Materials.plastic(Color(0.85, 0.8, 0.65), 0.9)`; High `Pbr.surface("rope", that colour)`.
  - `static func leather() -> Material`: `Materials.plastic(Color8(105, 66, 38), 0.7)`.
  - `static func iron() -> Material`: `Materials.hardware("black")`.
  - The cradle functions come in Task 5.
- **Produces `class_name TackRing`:**
  - `const SPACING := 0.025`, `const ROW_GAP := 0.016`.
  - `static func count_for(radius: float) -> int`: `maxi(12, roundi(TAU * radius / SPACING))`.
  - `static func mesh(radius: float, rows: int, head_r: float) -> Mesh`:
    - Tacks round local Y on a cylinder of `radius`, each pointing radially out. Row k sits at y = −k × `ROW_GAP`; odd rows are staggered half a step.
    - Each tack is a dome of radius `head_r`, `head_r × 0.6` high: 6 sides by 1 ring in Normal, 10 sides by 3 rings in High.
    - Built with `MeshKit.repeated` and shared through `MeshKit.shared`, keyed by all arguments and the level.
    - Metas: `"tacks"` = rows × `count_for(radius)`; `"lathe_radius"` = `radius + head_r × 0.6`.
- **Produces `class_name Bodhran extends PartType`:**
  - id `bodhran`, name "Bodhrán", drums ▸ "World drums".
  - Description: "Irish frame drum (bodhran): goatskin head tacked over a deep wooden rim, with an optional cross-bar inside. Sizes 14–20 in, 3.5–5.5 in deep."
  - `mounts_on` `[Socket.TOM_POST]`, `default_holder` "tom_stand"; mounted as the frame drum is.
  - `mount_offset` = `Transform3D(Basis(), −DrumCommon.side_rod_end(r, h))`.
  - Params:
    - `diameter` 14–20 (18) and `depth` 3.5–5.5 (4.5), group Size.
    - `cross_bar` "Cross-bar inside" (true).
    - Then `WorldCommon.skin_heads(DrumCommon.single_head_params("wood_natural", "coated", "#a0703c"))`.
  - Strike point: `DrumCommon.batter_strike((0, h/2, 0), r)`. Label `DrumCommon.label("Bodhrán", p, display)`.
- Registered on a new catalog line after the marching line: `Bodhran.new(),`. Later tasks insert so the final line reads: `NagadoDaiko, ShimeDaiko, OkedoDaiko, Surdo, Repinique, Caixa, Bodhran, TalkingDrum, Cuica, Tabor`.

**Geometry**, centred on the origin, axis +Y, head at +h/2, in both levels unless marked:
- **"Rim":** a lathed wooden wall 8 mm thick from −h/2 to +h/2, outer radius r.
- **"TopHead":** the skin disc at +h/2.
- **"HeadWrap":** the skin wrapping 2 cm down the rim's outside.
- **"Tacks":** one `TackRing` row at radius `r + 0.001` and y = `h/2 − 0.012`, head 3 mm, brushed hardware.
- **"CrossBar"** (when on): a wooden bar across the inside at y = `−h/2 + 0.02`, short of the rim by 1 mm each end. Rounded in High.
- **Side mount:** `DrumCommon.add_side_mount`.
- **High extras:** the rim's edge rounded, and its inside drawn in `shell_interior`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_bodhran.gd`:
  - `test_bodhran_entry`:
    - name, drums ▸ "World drums", `mounts_on == [Socket.TOM_POST]`, `default_holder == "tom_stand"`.
    - The ranges and defaults above; `top_head` defaults to "skin", with the `SKIN_HEADS` values as its options.
    - One strike point "batter" at `(0, 4.5 × 0.0254 / 2, 0)`.
    - `mount_offset(p).origin == −DrumCommon.side_rod_end(r, h)`.
    - Label "Bodhrán 18 × 4.5 in".
  - `test_skin_head`:
    - Normal: `Materials.head("skin")` albedo within 0.01 of `Color8(222, 200, 160)`, transparency disabled.
    - High: `Pbr.head("skin")` has `normal_enabled`.
    - In both levels the bodhrán's `"TopHead"` has that albedo.
  - `test_tack_rings`:
    - `TackRing.count_for(0.2286) == 57`; `count_for(0.01) == 12`.
    - `MeshKit.repeated(m, 3 transforms)` has 3 × m's vertex count.
    - `TackRing.mesh(0.2, 2, 0.006)` has meta `tacks` 2 × `count_for(0.2)` and `lathe_radius` 0.2036, and its AABB's half-width in X is within 1 mm of 0.2036.
  - `test_tacks_round_the_rim`: at 14 and 20 in, both levels, `"Tacks"` mesh meta `tacks == TackRing.count_for(r + 0.001)`.
  - `test_cross_bar_switch`: with `cross_bar` on, `"CrossBar"` exists in both levels and its bounds lie inside radius r − 0.008 and between ±h/2. With it off, no `"CrossBar"`.
  - `test_hangs_on_a_tom_stand`: `PlanAdd.plan(KitDoc.new_doc(), "bodhran", "", Vector2.ZERO)` gives a `tom_stand` and the bodhrán, and `KitStore.new().try_add(specs)["reason"] == ""`.
  - `test_search_finds_the_bodhran`: `CatalogPanel.matches` is true for "bodhran", "bodhrán", "irish frame drum" and "goatskin".
- [ ] **Step 2: Run them and see them fail.** Run `GODOT=/opt/godot/godot tools/test.sh test_bodhran`. Expected: FAIL (parse error: no `Bodhran`, `TackRing` or `WorldCommon`).
- [ ] **Step 3: Implement** the skin head, `MeshKit.repeated`, `WorldCommon`, `TackRing`, `Bodhran` and its registration, then reimport.
- [ ] **Step 4: Run them and see them pass.** Run `GODOT=/opt/godot/godot tools/test.sh test_bodhran`. Expected: all pass.
- [ ] **Step 5: Run the whole suite.** Run `GODOT=/opt/godot/godot tools/test.sh`. Expected: "ALL TESTS PASSED".
- [ ] **Step 6: Commit** the files above (+ `.uid`): "Bodhrán, natural skin heads and tack rings".

### Task 2: Nagado-daiko and the taiko stands

**Files:**
- Create: `src/catalog/drums/taiko_stand.gd`, `src/catalog/drums/nagado_daiko.gd`
- Modify: `src/catalog/catalog.gd`
- Test: `tests/unit/test_nagado_daiko.gd`

**Interfaces:**
- Consumes `TackRing`, `WorldCommon` (Task 1).
- **Produces `class_name TaikoStand`**, wooden stands drawn in `Materials.drum("wood_dark", Color8(90, 60, 35))`:
  - `const TILT := 30.0`: the slanted stand's axis elevation, in degrees.
  - `const NANAME_LOW := 0.15` and `const BETA_LOW := 0.10`: the barrel's lowest point above the floor on each stand.
  - `const BEAM := 0.05`: square beam size.
  - `static func axis(stand: String) -> Vector3`:
    - "naname" gives `(0, sin 30°, cos 30°)`: the played head faces the player and up.
    - "beta" gives `(0, 0, 1)`: the head is upright, facing the player.
  - `static func cradle_points(stand: String, length: float, contact_r: Array[float], centre: Vector3) -> Array[Vector3]`:
    - Where the barrel rests on the stand's two crossbars, at axis positions s = −0.3 L and +0.3 L.
    - Each point is `centre + axis × s − up × contact_r[i]`, where `up` is the unit vector perpendicular to the axis in the YZ plane, pointing up.
  - `static func build(stand: String, length: float, contact_r: Array[float], centre: Vector3) -> Node3D`, node "Stand":
    - Two crossbars ("Cradle1", "Cradle2") along X, their top faces through the cradle points, each `2 × 0.8 × contact_r` long.
    - Posts straight down from each crossbar end to two skids along Z on the floor, at x = ±0.8 × the larger contact radius.
    - High rounds the beams (`MeshKit.rounded_box`), adds a wedge chock on each crossbar and bolt heads at the joints.
- **Produces `class_name NagadoDaiko extends PartType`:**
  - id `nagado_daiko`, name "Nagado-daiko", drums ▸ "World drums", floor piece, no sockets.
  - Description: "Japanese taiko (chu daiko) carved from one log: a bulging barrel, cowhide heads tacked on with rows of tacks and two iron ring handles, on a slanted (naname) or low flat (beta) stand. Heads 12–36 in."
  - Params:
    - `diameter` "Head diameter" 12–36 (18), group Size.
    - `stand` `[["naname", "Slanted (naname)"], ["beta", "Low flat (beta)"]]`, default "naname".
    - Then `WorldCommon.skin_heads(DrumCommon.single_head_params("wood_natural", "coated", "#a0703c"))`.
  - `const LENGTH := 1.15` and `const BELLY := 1.22`: the barrel's length and belly diameter, as multiples of the head diameter.
  - `func length_m(p) -> float` = 1.15 × head diameter (m). `func belly_r(p) -> float` = 1.22 × head radius.
  - `func radius_at(p, s: float) -> float`: the barrel's outside radius at axis position s ∈ [−L/2, L/2]. It is the head radius at the ends and `belly_r` at 0, with a smooth curve (`r + (belly_r − r) × (1 − (2s/L)²)`).
  - `func centre(p) -> Vector3`: the barrel's midpoint, with x = z = 0 (the origin is on the floor under it). Its y puts the barrel's lowest point at `NANAME_LOW` or `BETA_LOW`. The lowest point is the minimum over the profile, sampled every L/32, of `y(s) − radius_at(s) × cos(elevation)`.
  - `func rows(p) -> int`: 1 below 24 in, 2 from 24 in.
  - Strike point "head" at `centre + axis × L/2`, normal = axis, ring `r × 0.3`, limb "hand".
  - Label "Nagado-daiko 18 in on a slanted stand" (or "… on a low flat stand"), using `Units.format_param(diameter, "in", display)`.

**Geometry**, in the barrel's own frame (axis +Y), turned so +Y is `TaikoStand.axis(stand)` and moved to `centre(p)`:
- **"Barrel":** a lathe of the profile, 2.5 cm wall.
- **"FrontHead"/"BackHead":** skin discs at ±L/2, 2 mm wider than the barrel end, with a 3 cm skirt following the barrel down.
- **"Tacks"** at each head: `TackRing.mesh(radius_at(L/2 − 0.025) + 0.002, rows, 0.006)` at y = ±(L/2 − 0.025), on the skirt over the bulge, in `WorldCommon.iron()`, the back ring turned to face −Y.
- **"Handle1"/"Handle2":** iron rings (`MeshKit.ring` radius 0.035, tube 0.006) hanging from a bracket at ±X on the belly.
- **"Stand":** `TaikoStand.build(stand, L, [radius_at(−0.3L), radius_at(0.3L)], centre)`.
- **High extras:**
  - The barrel's grain runs along it (uv mode).
  - The barrel's rim edges are rounded.
  - The tacks are domed (TackRing High).
  - The handle brackets have rivets (`StandKit.rivet`).

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_nagado_daiko.gd`:
  - `test_nagado_entry`:
    - name, World drums, `is_floor()`, no sockets.
    - The ranges and defaults; `stand` options naname/beta; `top_head` defaults to "skin".
    - Label "Nagado-daiko 18 in on a slanted stand".
  - `test_barrel_bulges_and_heads_are_tacked`, at 12, 18 and 36 in, both levels:
    - `length_m == 1.15 × d × 0.0254` and `belly_r == 1.22 × r`.
    - `radius_at(±L/2) == r` and `radius_at(0) == belly_r` (±1e-6).
    - Two `"Tacks"` meshes, each with meta `tacks == rows × TackRing.count_for(radius_at(L/2 − 0.025) + 0.002)`; rows is 1 at 12 and 18 in, 2 at 36 in.
    - `"Handle1"` and `"Handle2"` sit one at +X and one at −X of the axis.
  - `test_slanted_stand_tilts_the_head_to_the_player`, at 12, 18 and 36 in:
    - The strike normal is `(0, sin 30°, cos 30°)` (±1e-4), and its position is `centre + normal × L/2`.
    - In both levels, the barrel's lowest drawn point is `NANAME_LOW` (±0.003).
  - `test_low_flat_stand_lays_it_level`: the strike normal is `(0, 0, 1)`; the barrel's lowest point is `BETA_LOW` (±0.003).
  - `test_the_stand_carries_the_barrel`, both stands, at 12 and 36 in, both levels:
    - Each cradle point is `radius_at(s)` from the axis (±0.002).
    - Each `"CradleN"` node's highest point is within 6 mm of its cradle point's height.
    - The model's lowest point is ≥ −0.001 and ≤ 0.02.
    - The `"Stand"` bounds stay within the barrel's horizontal footprint plus 0.15 m.
  - `test_search_finds_the_nagado`: "taiko", "nagado", "chu daiko", "naname" and "beta".
- [ ] **Step 2: Run them and see them fail.** Run `GODOT=/opt/godot/godot tools/test.sh test_nagado_daiko`. Expected: FAIL (no `NagadoDaiko`).
- [ ] **Step 3: Implement** `TaikoStand`, `NagadoDaiko` and its registration, then reimport.
- [ ] **Step 4: Run them and see them pass.** Run `GODOT=/opt/godot/godot tools/test.sh test_nagado_daiko`. Expected: all pass.
- [ ] **Step 5: Run the whole suite.** Expected: "ALL TESTS PASSED". The 36 in drum with two rows of tacks is the rebuild-budget maximum.
- [ ] **Step 6: Commit**: "Nagado-daiko on slanted and low flat taiko stands".

### Task 3: Rope lacing, shime-daiko and okedo-daiko

**Files:**
- Create: `src/geometry/rope_lacing.gd`, `src/catalog/drums/shime_daiko.gd`, `src/catalog/drums/okedo_daiko.gd`
- Modify: `src/catalog/catalog.gd`
- Test: `tests/unit/test_rope_taiko.gd`

**Interfaces:**
- Consumes `TaikoStand`, `WorldCommon` (Tasks 1–2), and `SnareStand.add_basket`, `StandKit.tripod`/`telescoping`.
- **Produces `class_name RopeLacing`:**
  - `static func zigzag_points(r_a: float, y_a: float, r_b: float, y_b: float, pairs: int) -> PackedVector3Array`:
    - A closed V zig-zag between ring A and ring B.
    - Point 2i is on ring A at angle `TAU × i / pairs`; point 2i+1 is on ring B at `TAU × (i + 0.5) / pairs`.
    - It has 2 × pairs + 1 points; the last repeats the first.
    - Angle a is at `(r sin a, y, r cos a)`.
  - `static func zigzag(r_a, y_a, r_b, y_b, pairs: int, rope_r: float) -> Mesh`:
    - `MeshKit.tube_path` through those points: 4 sides in Normal, 6 in High.
    - Shared by its arguments and the level.
    - Meta `"lathe_radius"` = `max(r_a, r_b) + rope_r`.
- **Produces `class_name ShimeDaiko extends PartType`:**
  - id `shime_daiko`, name "Shime-daiko", World drums, floor piece.
  - Description: "Small high-pitched taiko: two heads wider than the body, laced together with rope or pulled by bolts, on a low angled stand. Heads 12–16 in."
  - Params:
    - `diameter` "Head diameter" 12–16 (14) and `depth` "Body depth" 5–7 (6), group Size.
    - `tension` `[["rope", "Rope"], ["bolts", "Bolts"]]`, default "rope".
    - Then `WorldCommon.skin_heads(DrumCommon.single_head_params("lacquer", "coated", "#2a1a14"))`.
  - `const BODY := 0.78`: the body's radius as a share of the head's.
  - `const HEAD_Y := 0.55`: the top head's centre height.
  - `const LEAN := 30.0`: degrees from vertical toward the player.
  - `func head_axis() -> Vector3` = `(0, cos 30°, sin 30°)`.
  - `func pairs(p) -> int`: 10 below 13.5 in, else 12.
  - Strike "head" at the top head's centre, normal `head_axis()`.
  - Label "Shime-daiko 14 × 6 in, rope" (or ", bolts"), using `Units.size_label`.
- **Produces `class_name OkedoDaiko extends PartType`:**
  - id `okedo_daiko`, name "Okedo-daiko", World drums, floor piece.
  - Description: "Taiko with a staved body bound by hoops, its rope-tensioned heads wider than the body, on a slanted stand. Heads 14–30 in."
  - Params:
    - `diameter` "Head diameter" 14–30 (20) and `length` "Length" 16–36 (24), group Size.
    - Then `WorldCommon.skin_heads(DrumCommon.single_head_params("wood_natural", "coated", "#b08050"))`.
  - `func body_r(p)` = `r − maxf(0.025, r × 0.08)`.
  - `func staves(p)`: 18 up to 20 in, 24 above.
  - `func pairs(p)`: 8 up to 20 in, 12 above.
  - Stand: `TaikoStand.build("naname", L, [body_r, body_r], centre)`. `centre` puts the drum's lowest drawn point (the back head's rim, which overhangs the body) at `NANAME_LOW`.
  - Strike "head" at `centre + axis × L/2`, normal `TaikoStand.axis("naname")`.
  - Label "Okedo-daiko 20 × 24 in".

**Shime geometry**, in the drum's frame (axis +Y, top head at +h/2), turned to `head_axis()` and placed so the top head's centre is at height `HEAD_Y`:
- **"Body":** a lathed shell at radius `BODY × r`.
- **"TopHead"/"BottomHead":** skin discs at ±(h/2 + 0.005), each over an iron ring of radius r (`MeshKit.ring`, tube 0.006).
- **Rope tension:**
  - "Rope": `RopeLacing.zigzag(r, h/2 + 0.005, r, −(h/2 + 0.005), pairs, 0.004)`.
  - "Binding" round the legs at mid-height: 1 rope ring in Normal, 3 in High.
- **Bolt tension:** "Bolts": `pairs − 2` rods from ring to ring at radius r + 0.012, with a nut at each end (hex nut and washer in High).
- **"Stand":**
  - `StandKit.tripod(45, 10, hardware)`.
  - `StandKit.telescoping` up to a tilt joint.
  - `SnareStand.add_basket(root, joint, head_axis(), diameter, hardware)`, with its hoop plane at the bottom head.

**Okedo geometry**, in its frame (axis +Y), turned and placed like the nagado:
- **"Body":**
  - Normal: a lathed cylinder of `body_r`, L long.
  - High: a `staves`-sided lathe with flat faces, plus a thin dark seam strip along every joint.
- **"Hoops":** two iron bands round the body at ±0.35 L.
- **"FrontHead"/"BackHead":** skin over iron rings of radius r at ±(L/2 + 0.005).
- **"Rope":** `RopeLacing.zigzag(r, L/2, r, −L/2, pairs, 0.005)`.
- **"Stand":** as above.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_rope_taiko.gd`:
  - `test_rope_zigzag`:
    - `zigzag_points(0.2, 0.1, 0.2, −0.1, 8)` has 17 points; the first equals the last.
    - Even points have y 0.1 and odd ones y −0.1; every point is 0.2 from the Y axis.
    - `zigzag(...)` has `lathe_radius` 0.2 + rope_r.
  - `test_shime_entry` and `test_okedo_entry`: names, World drums, floor, the ranges and defaults, skin heads, the labels above.
  - `test_shime_heads_wider_than_the_body`, rope and bolts, both levels:
    - The body's widest radius is `0.78 r` (±0.002).
    - Both head rings reach r (±0.003).
    - Rope builds `"Rope"` and no `"Bolts"`; bolts builds `"Bolts"` with `pairs − 2` rods and no `"Rope"`.
  - `test_shime_leans_to_the_player`:
    - The strike normal is `(0, cos 30°, sin 30°)` (±1e-4).
    - The head centre is 0.55 m up (±0.002).
    - The model stands on the floor: lowest point ≥ −0.001 and ≤ 0.02.
  - `test_okedo_body_and_heads`, at 14 × 16 and 30 × 36, both levels:
    - Head rings at radius r.
    - Body ≤ `body_r` + 0.004 (hoops excepted).
    - Two `"Hoops"` bands.
    - The rope's `lathe_radius` is r + 0.005.
  - `test_okedo_rests_on_its_stand`: at 14 × 16 and 30 × 36, both levels:
    - Each cradle point is `body_r` from the axis.
    - The drum's lowest drawn point, stand left out, is `NANAME_LOW` (±0.003).
    - The model's lowest point is ≥ −0.001.
  - `test_search_finds_the_rope_taiko`: "shime", "shime daiko", "okedo", "taiko" (finds both) and "rope".
- [ ] **Step 2: Run them and see them fail.** Run `GODOT=/opt/godot/godot tools/test.sh test_rope_taiko`. Expected: FAIL.
- [ ] **Step 3: Implement** `RopeLacing`, `ShimeDaiko`, `OkedoDaiko` and their registration, then reimport.
- [ ] **Step 4: Run them and see them pass.** Run `GODOT=/opt/godot/godot tools/test.sh test_rope_taiko`. Expected: all pass.
- [ ] **Step 5: Run the whole suite.** Expected: "ALL TESTS PASSED".
- [ ] **Step 6: Commit**: "Shime-daiko and okedo-daiko with rope lacing".

### Task 4: Surdo, repinique and caixa

**Files:**
- Create: `src/catalog/drums/surdo.gd`, `src/catalog/drums/repinique.gd`, `src/catalog/drums/caixa.gd`
- Modify: `src/catalog/drums/marching_snare.gd`, `src/catalog/drums/snare_drum.gd`, `src/catalog/catalog.gd`
- Test: `tests/unit/test_samba_drums.gd`

**Interfaces:**
- **Changes `MarchingSnare`.** Its output must be identical:
  - `_tall_hoop` becomes `static func tall_hoop(side: float, r: float, h: float, count: int, hw: Material) -> Node3D`, with the same body.
  - New `func has_snares() -> bool: return true`. `build` skips `"CableSnares"` and `"Strainer"` when it is false.
- **Changes `SnareDrum`.** Its output must be identical:
  - New `static func wire_side(p: Dictionary) -> float`: 1.0 when `p.get("wires", "bottom") == "top"`, else −1.0.
  - Every y used for the wires, end plates, straps and the butt (Normal and High) becomes `wire_side(p) × −1 ×` its value today. So with no `wires` key nothing moves; with "top" they mirror onto the batter head.
  - The Normal wires box gets `Detail.tag(…, "snare_wire")`, as High's wires have. This is a meta only, so the Normal output is unchanged.
- **Produces `class_name Surdo extends PartType`:**
  - id `surdo`, name "Surdo", World drums, floor piece.
  - Description: "Deep samba (batucada) bass drum on three legs: metal or wood shell, tall hoops and long tension rods from hoop to hoop. Sizes 14–24 in, 16–24 in deep."
  - Params:
    - `diameter` 14–24 (18) and `depth` 16–24 (20), group Size.
    - `head_height` "Head height" cm 55–90 (70).
    - `shell` `[["aluminium", "Aluminium"], ["steel", "Steel"], ["wood", "Wood"]]`, default "aluminium".
    - Then `DrumCommon.finish_params("coated", "coated")`.
  - `func batter_height(p) -> float` = `maxf(head_height, h + MarchingSnare.HOOP_RISE + 0.03)`.
  - `static func rod_count(d) -> int`: 8 below 17 in, 10 below 21, else 12.
  - Strike `DrumCommon.batter_strike((0, batter_height, 0), r)`. Label `DrumCommon.label("Surdo", p, display)`.
  - **Geometry:**
    - The shell (lugs and vent off, shell material per `shell`) centred at `batter_height − h/2`.
    - `MarchingSnare.tall_hoop` top and bottom.
    - "Rods": `rod_count` rods hoop to hoop at radius `r + MarchingSnare.LUG_AXIS`. High adds nuts, washers and threaded ends.
    - Three legs, `FloorTom.add_leg(root, r, PI + TAU × k/3 + PI/rod_count, cy + h × 0.25, hw)`.
- **Produces `class_name Repinique extends MarchingSnare`:**
  - id `repinique`, name "Repinique", World drums.
  - Description: "Samba repique (repinique): a tall, high-tension metal drum with many lugs, played on a snare stand. Sizes 10–12 in, 10–14 in deep."
  - `holder_params = {"height": 45.0, "basket": 12.0}`.
  - Params:
    - `diameter` 10–12 (12) and `depth` 10–14 (12), group Size.
    - `shell` default "aluminium".
    - Then `DrumCommon.finish_params("clear", "clear", "Batter head", "Bottom head")`.
  - `has_snares()` is false. Label "Repinique 12 × 12 in".
- **Produces `class_name Caixa extends SnareDrum`:**
  - id `caixa`, name "Caixa", World drums.
  - Description: "Samba snare (caixa de guerra) with its snare wires across the top of the batter head, or under the bottom head. Sizes 12–14 in, 4–8 in deep."
  - Params:
    - `diameter` 12–14 (14) and `depth` 4–8 (6), group Size.
    - `shell` (`DrumCommon.SHELL_MATERIALS`, default "aluminium").
    - `wires` `[["top", "On the batter head"], ["bottom", "Under the bottom head"]]`, default "top".
    - Then `DrumCommon.finish_params("coated", "clear")`.
  - Label `DrumCommon.label("Caixa", p, display)`.
- Registered: `Surdo.new(), Repinique.new(), Caixa.new(),` before `Bodhran`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_samba_drums.gd`:
  - `test_surdo_entry`, `test_repinique_entry`, `test_caixa_entry`: names, World drums, mounts and holders (surdo floor; the other two `SNARE_BASKET` with `snare_stand`, the repinique's `holder_params`), the ranges and defaults, the labels "Surdo 18 × 20 in", "Repinique 12 × 12 in" and "Caixa 14 × 6 in".
  - `test_surdo_on_its_legs`, at 14 × 16 and 24 × 24, both levels:
    - `"Rods"` has `rod_count` rods.
    - The batter head's centre is at `batter_height` (±0.001).
    - The model's lowest point is ≥ −0.001 and ≤ 0.02.
    - With `head_height` 55 at 24 in deep, `batter_height` is `0.6096 + 0.02 + 0.03`.
  - `test_repinique_has_no_snares`: both levels: `"TallHoopTop"`, `"TallHoopBottom"` and `"TubeLugs"` with 2 × 10 lugs, and no `"CableSnares"` or `"Strainer"`.
  - `test_caixa_wires_top_or_bottom`, at 12 × 4 and 14 × 8, both levels:
    - With "top", every node tagged `snare_wire` lies between y = h/2 and h/2 + 0.01, in both levels.
    - With "bottom", they lie between −h/2 − 0.01 and −h/2.
    - `snare_drum` defaults still put its wires under the bottom head.
  - `test_snare_and_marching_snare_unchanged`:
    - For `snare_drum` and `marching_snare` at defaults, both levels, the built model's mesh count, triangle count and AABB equal the values recorded from `3affa45`'s code.
    - Record them in the test as constants before refactoring: run once against the code as it was before this task to get them, then write them in.
  - `test_search_finds_the_samba_drums`: "surdo", "repique", "repinique", "caixa", "samba" (finds all three) and "batucada" (finds the surdo).
- [ ] **Step 2: Run them and see them fail.** Run `GODOT=/opt/godot/godot tools/test.sh test_samba_drums`. Expected: FAIL (the new types are missing; the unchanged test passes).
- [ ] **Step 3: Implement** the `MarchingSnare` and `SnareDrum` changes, `Surdo`, `Repinique` and `Caixa`, then reimport.
- [ ] **Step 4: Run them and see them pass.** Run `GODOT=/opt/godot/godot tools/test.sh test_samba_drums`. Then run `test_marching_snare` and `test_normal_unchanged`. Expected: all pass.
- [ ] **Step 5: Run the whole suite.** Expected: "ALL TESTS PASSED".
- [ ] **Step 6: Commit**: "Surdo, repinique and caixa".

### Task 5: Talking drum and cuíca on a percussion cradle

**Files:**
- Create: `src/catalog/drums/talking_drum.gd`, `src/catalog/drums/cuica.gd`
- Modify: `src/catalog/drums/world_common.gd`, `src/catalog/catalog.gd`
- Test: `tests/unit/test_cradle_drums.gd`

**Interfaces:**
- Consumes `RopeLacing` (Task 3) and `PercussionAccessory.CLAMP_TOP`.
- **Adds to `WorldCommon`:**
  - `const CRADLE_RISE := 0.04`.
  - `static func cradle_centre_y(saddle_r: float) -> float` = `PercussionAccessory.CLAMP_TOP + CRADLE_RISE + saddle_r + 0.006`.
  - `static func add_cradle(root: Node3D, saddle_r: float, along: Vector3, finish: String) -> void`, node "Cradle":
    - A 35 mm clamp block on the post top, with its wing bolt, as `PercussionAccessory` has.
    - A short post up to a U saddle: a half-circle tube of radius `saddle_r + 0.006` below the drum's centre, in the plane across `along`, lined with rubber.
    - High adds a strap over the top.
- **Produces `class_name TalkingDrum extends PartType`:**
  - id `talking_drum`, name "Talking drum", World drums.
  - Description: "West African hourglass drum (dundun): two heads laced to each other with many leather cords; a small tama or a large dondo by size. Heads 4–8 in, 9–16 in long."
  - `mounts_on` `[Socket.PERCUSSION_POST]`, `default_holder` "percussion_stand", `holder_params = {"height": 80.0}`.
  - Params:
    - `diameter` "Head diameter" 4–8 (5) and `length` "Length" 9–16 (10), group Size.
    - Then `WorldCommon.skin_heads(DrumCommon.single_head_params("wood_natural", "coated", "#8a5a2e"))`.
  - `const WAIST := 0.55`: the waist radius as a share of the head radius.
  - `func kind(p) -> String`: "tama" when `length < 12.5`, else "dondo".
  - `func cord_pairs(p) -> int` = `maxi(16, roundi(TAU × r / 0.012))`.
  - Axis along X (heads facing sideways), centre at `(0, cradle_centre_y(WAIST × r), 0)`.
  - Strikes "right_head" at `(+(L/2 + 0.004), cy, 0)` (normal +X) and "left_head" at `(−(L/2 + 0.004), cy, 0)` (normal −X), ring `r × 0.3`.
  - Label "Talking drum (tama) 5 × 10 in", using `Units.size_label(diameter, length, display)`.
- **Talking drum geometry**, in its frame (axis +Y), turned to X:
  - "Body": a smooth hourglass lathe, `r − 0.004` at the ends and `WAIST × r` at the middle.
  - "RightHead"/"LeftHead": skin discs on cane hoops (`MeshKit.ring` radius r, tube 0.004) at ±(L/2 + 0.004).
  - "Cords": `RopeLacing.zigzag(r, L/2 + 0.004, r, −(L/2 + 0.004), cord_pairs, 0.0012)` in `WorldCommon.leather()`.
  - The cradle along X.
- **Produces `class_name Cuica extends PartType`:**
  - id `cuica`, name "Cuíca", World drums.
  - Description: "Brazilian friction drum (cuica): a metal body with one head toward the player and a thin stick inside, fixed to the head's centre. Heads 6–10 in, 9–12 in deep."
  - Mounts, holder and `holder_params` as the talking drum.
  - Params:
    - `diameter` 6–10 (8) and `depth` 9–12 (10), group Size.
    - `hardware` "Body" (`Materials.HARDWARE_FINISHES`, "brushed"), group Finish.
    - `top_head` "Head" from `SKIN_HEADS` ("skin"), group Heads.
  - Axis +Z (head toward the player), centre `(0, cradle_centre_y(r), 0)`.
  - Strike "head" at `(0, cy, h/2)`, normal +Z. Label `DrumCommon.label("Cuíca", p, display)`.
- **Cuíca geometry:**
  - `DrumShell.build` (single, `shell_material` = `Materials.hardware(hardware)`, its own lugs and hoop), turned `Basis(Vector3.RIGHT, PI/2)` so its head faces +Z.
  - "Stick": a bamboo rod (radius 0.003, `Materials.drum("wood_natural", Color8(205, 180, 120))`) from the head's centre back along −Z for 0.7 h. High adds a knot at the head.
  - The cradle along Z.
- Registered: `TalkingDrum.new(), Cuica.new(),` after `Bodhran`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_cradle_drums.gd`:
  - `test_talking_drum_entry` and `test_cuica_entry`: names, World drums, `mounts_on == [Socket.PERCUSSION_POST]`, `default_holder == "percussion_stand"`, `holder_params == {"height": 80.0}`, the ranges and defaults, strike points as above, and the labels "Talking drum (tama) 5 × 10 in" and "Cuíca 8 × 10 in".
  - `test_talking_drum_type_by_size`:
    - `kind` is "tama" at 5 × 10 and 6 × 12, "dondo" at 7 × 15 and 6 × 12.5.
    - The label at 7 × 15 reads "Talking drum (dondo) 7 × 15 in".
  - `test_hourglass_and_cords`, at 4 × 9 and 8 × 16, both levels:
    - The body's middle radius is `0.55 r` (±0.002).
    - The heads sit at ±(L/2 + 0.004) along X.
    - `"Cords"` has `lathe_radius` r + 0.0012, with a mesh spanning the heads.
  - `test_cuica_stick_inside`, both levels:
    - `"Stick"` lies within radius 0.01 of the drum's axis.
    - It runs from the head plane back 0.7 h (±0.003).
  - `test_cradle_drums_come_on_a_percussion_stand`, for both drums:
    - `PlanAdd.plan(KitDoc.new_doc(), id, "", Vector2.ZERO)` gives a `percussion_stand` with height 80 and the drum on socket "post".
    - `try_add` gives reason "".
    - The drum's model, without `"Cradle"`, has its lowest point above the clamp top (`PercussionAccessory.CLAMP_TOP`), or lies more than 3 cm from the post in X and Z.
  - `test_search_finds_the_cradle_drums`: "talking drum", "tama", "dondo", "dundun", "cuica", "cuíca" and "friction drum".
- [ ] **Step 2: Run them and see them fail.** Run `GODOT=/opt/godot/godot tools/test.sh test_cradle_drums`. Expected: FAIL.
- [ ] **Step 3: Implement** the cradle, `TalkingDrum`, `Cuica` and their registration, then reimport.
- [ ] **Step 4: Run them and see them pass.** Expected: all pass.
- [ ] **Step 5: Run the whole suite.** Expected: "ALL TESTS PASSED".
- [ ] **Step 6: Commit**: "Talking drum and cuíca on a percussion cradle".

### Task 6: Tabor

**Files:**
- Create: `src/catalog/drums/tabor.gd`
- Modify: `src/catalog/catalog.gd`
- Test: `tests/unit/test_tabor.gd`

**Interfaces:**
- Consumes `RopeLacing`, `WorldCommon`.
- **Produces `class_name Tabor extends SnareDrum`:**
  - id `tabor`, name "Tabor", World drums. Mounts and holder are inherited.
  - Description: "Rope-tension field drum: tall wooden hoops, a rope zig-zag with leather tugs and gut snares on the bottom head. Sizes 12–18 in, 8–16 in deep."
  - Params:
    - `diameter` 12–18 (14) and `depth` 8–16 (12), group Size.
    - Then `WorldCommon.skin_heads(DrumCommon.finish_params("coated", "coated", "Batter head", "Snare-side head"))` with finish "wood_natural" and colour "#9a6a3a".
  - `const HOOP_RISE := 0.022` and `const HOOP_OUT := 0.009`.
  - `func pairs(p) -> int`: 8 below 15 in, else 10.
  - `mount_offset` lifts by `h/2 + HOOP_RISE − 0.003`.
  - Strike `DrumCommon.batter_strike((0, h/2, 0), r)`. Label `DrumCommon.label("Tabor", p, display)`.

**Geometry:**
- The shell: `DrumShell` with lugs, vent and its own hoops off.
- **"WoodHoopTop"/"WoodHoopBottom":** lathed wooden hoops from 6 mm inside each head plane to `HOOP_RISE` past it, outer radius `r + HOOP_OUT`.
- **"Rope":** `RopeLacing.zigzag(r + HOOP_OUT + 0.003, h/2 + 0.01, same r, −(h/2 + 0.01), pairs, 0.004)`.
- **"Tugs":** `pairs` leather tugs, each gathering the two legs that meet at a bottom point, a quarter of the way up from it. Boxes 25 × 30 × 6 mm in Normal; rounded boxes with a slit in High.
- **"GutSnares":** cords across the bottom head at y = −h/2 − 0.003, between a strainer block at −45° and a butt block opposite.
  - Normal: 4 rods.
  - High: 6 twisted cords in `Pbr.surface("rope", Color8(235, 225, 200))`, a hook-and-screw strainer and a wooden butt block.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_tabor.gd`:
  - `test_tabor_entry`: name, World drums, `SNARE_BASKET`/`snare_stand`, the ranges and defaults, skin heads by default, label "Tabor 14 × 12 in".
  - `test_rope_and_tugs`, at 12 × 8 and 18 × 16, both levels:
    - `"Tugs"` has `pairs` children.
    - Each tug's centre lies within 1 cm of its two rope legs.
    - `"Rope"`'s mesh has `lathe_radius` `r + HOOP_OUT + 0.007`.
  - `test_gut_snares_under_the_bottom_head`, both levels: `"GutSnares"` lies between y = −h/2 − 0.01 and −h/2, and nothing in the model is lower than `−(h/2 + HOOP_RISE)` (±0.001).
  - `test_sits_in_the_snare_stand_basket`:
    - PlanAdd gives a `snare_stand` and the tabor; `try_add` is ok.
    - The tabor's bottom hoop edge, in world space, is 0.003 below the basket socket (±0.001).
  - `test_search_finds_the_tabor`: "tabor", "field drum", "rope tension" and "gut snares".
- [ ] **Step 2: Run them and see them fail.** Run `GODOT=/opt/godot/godot tools/test.sh test_tabor`. Expected: FAIL.
- [ ] **Step 3: Implement** `Tabor` and its registration, then reimport.
- [ ] **Step 4: Run them and see them pass.** Expected: all pass.
- [ ] **Step 5: Run the whole suite.** Expected: "ALL TESTS PASSED".
- [ ] **Step 6: Commit**: "Tabor".

### Task 7: Whole-app checks, README and pictures

**Files:**
- Modify: `tests/smoke/smoke_runner.gd`, `README.md`
- Test: `tests/unit/test_world_kit.gd`

**Interfaces:**
- Consumes every entry from Tasks 1–6 and these app functions:
  - `main.catalog.entry_for`, `main.select`, `main.store`
  - `KitStore.add_items`/`try_add`/`undo`
  - `KitFile.serialize`/`parse`, `KitMirror.mirrored`, `Overlap.pairs`, `PartsList.rows`, `ModelShapes.of`

- [ ] **Step 1: Write the whole-kit tests** in `tests/unit/test_world_kit.gd`.

  Build one kit through `KitStore.add_items` of `PlanAdd.plan` specs, using the `_add` helper from `test_marching_kit.gd`. Positions in cm:

  | Piece | Position |
  |---|---|
  | Throne | (0, 60) |
  | Nagado | (−160, −90) |
  | Shime | (−60, −110) |
  | Okedo | (70, −150) |
  | Surdo | (150, −40) |
  | Repinique | (−50, 0) |
  | Caixa | (50, 0) |
  | Bodhrán | (−130, 40) |
  | Talking drum | (120, 50) |
  | Cuíca | (170, 120) |
  | Tabor | (−170, 120) |

  If the guard finds a pair, move a piece further out and ledger it. Tests:
  - `test_world_kit_holds_every_piece`: all ten types, plus their stands.
  - `test_world_kit_saves_and_opens_unchanged`: saved text equals saved-opened-saved text, with no notes.
  - `test_world_kit_mirrors_and_back`: compared as `test_marching_kit.gd` does.
  - `test_world_kit_pieces_clear_each_other`: `Overlap.pairs` is empty.
  - `test_the_parts_list_names_them`: labels include:
    - "Nagado-daiko 18 in on a slanted stand"
    - "Shime-daiko 14 × 6 in, rope"
    - "Okedo-daiko 20 × 24 in"
    - "Surdo 18 × 20 in"
    - "Repinique 12 × 12 in"
    - "Caixa 14 × 6 in"
    - "Bodhrán 18 × 4.5 in"
    - "Talking drum (tama) 5 × 10 in"
    - "Cuíca 8 × 10 in"
    - "Tabor 14 × 12 in"
  - `test_no_square_boxes_round_the_world_drums`: for each of the ten types, over `KitStats.param_sets`, no `ModelShapes.of` shape of type "box" has two half-extents ≥ 0.05 m.

  Run `GODOT=/opt/godot/godot tools/test.sh test_world_kit`. Expected: all pass. A failure here is a real gap: fix it in the owning code, test-first.
- [ ] **Step 2: Add `_world(main)` to the smoke run**, called right after `_marching` in `run`. On the Rock 5-piece with nothing selected:
  - Press the nagado's entry: one more piece on the floor, and one undo takes it back.
  - Press the talking drum's entry: one percussion stand and one talking drum on its post, and one undo takes both back.
  - Press the caixa's entry: one snare stand and one caixa in its basket, and one undo takes both back.
- [ ] **Step 3: Run the smoke run.** Run `GODOT=/opt/godot/godot tools/smoke.sh`. Expected: "SMOKE OK".
- [ ] **Step 4: Add a "World drums" bullet to the README's Drums section:**
  - Nagado-daiko on a slanted or low flat taiko stand; shime-daiko (rope or bolts) and okedo-daiko.
  - Surdo on legs; repinique and caixa (wires on top or under) on snare stands.
  - Bodhrán on a tom post.
  - Talking drum and cuíca on a percussion stand.
  - The rope-tension tabor.
- [ ] **Step 5: Run the whole suite.** Run `GODOT=/opt/godot/godot tools/test.sh`. Expected: "ALL TESTS PASSED".
- [ ] **Step 6: Render the pictures** in Normal and High with `tests/visual/catalog_board.gd`, into the session scratchpad (not the repo):
  - The three taiko: the nagado on both stands, shime with rope and with bolts, and the okedo.
  - The samba drums: surdo, repinique and caixa with wires on top; plus a top view of the caixa.
  - Bodhrán, talking drum (tama and dondo), cuíca and tabor; plus a low view of the tabor's gut snares.

  Look at each: the tacks on the heads, the rope zig-zags, the barrel on its cradles, the wires on the caixa's batter head, and the stick inside the cuíca.
- [ ] **Step 7: Commit** `tests/unit/test_world_kit.gd` (+ `.uid`), `tests/smoke/smoke_runner.gd` and `README.md`: "Batch 4: smoke checks and README for the world drums".
