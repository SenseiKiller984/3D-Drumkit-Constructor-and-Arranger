# Room acoustics Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Walls that can be switched on round the kit. Inside them is a practice room, or a stage hall of any size and material. The app works out the room's ringing, booms, loudness, mics verdict and dampener tips instantly and shows them in a new Room tab. Wall panels, ceiling panels and bass traps can be added from the catalog or from a tip.

**Architecture:**
- **Pure maths** lives in `src/acoustics/`, with no nodes, so it all tests headless:
  - `AcousticMaterials`: the absorption tables.
  - `RoomAcoustics`: the formulas.
  - `RoomGeometry`: the room box, its surfaces and corners.
  - `RoomModel`: turns the kit doc into surfaces and absorption.
  - `RoomAnalysis`: the results, the verdict and the tips.
- **The room is part of the kit doc.**
  - `environment.room` holds the settings. They are set through `KitStore.set_setting` like the stage's.
  - `RoomRules` handles the rules that tie settings together: defaults, room and stage limits, hiding room pieces, and keeping panels inside.
- **Room pieces are ordinary items.**
  - They use two new placement kinds, `surface` and `corner`, which `KitWorld` resolves through `RoomGeometry`.
  - While the walls are off they move into `environment.room.hidden_pieces`, in the same undo step. So no other part of the app has to skip them.
- **3D and UI:**
  - `RoomView` draws the walls, ceiling and floor look beside `StageView`, with fading, lights and spot outlines.
  - `RoomPanel` is the Room tab. On desktop it sits in a new `RightPanel` with an Edit | Room row. On touch it is a tab like the others.

**Tech Stack:** Godot 4.8, GDScript (tabs), the repo's test runner (`tools/test.sh`), smoke run (`tools/smoke.sh`) and screenshot tool (`tools/shot.sh`).

**Spec:** `docs/superpowers/specs/2026-12-22-room-acoustics-design.md` (approved). Read all of it; this plan argues from it.

## Global Constraints

- **Walls off is today's app.** Nothing changes with the walls off:
  - `tests/unit/test_normal_unchanged.gd` passes without edits.
  - Every existing smoke section passes without edits.
  - A version 2 kit opens with the walls off and looks and behaves as today.
- **Drawn by code.** Every new 3D piece has a Normal and a High model, and the High model reads `Detail.high()` while building. Placement never reads the detail level.
- **Speed.** A full `RoomAnalysis.compute` for the largest room (100 × 100 × 30 m) with the largest starter kit takes under 5 ms at the reference speed. Measure it with `KitStats.timed`. Anything else timed uses `KitStats.timed` too.
- **Rounding shown to the user:** ringing to 0.1 s, loudness to whole dB, booms to whole Hz. Verdicts compare the rounded level, so a verdict never disagrees with the number beside it.
- **Speed of sound** is 343 m/s.
- **Directions:**
  - The drummer faces −Z. The back wall is at +Z, the front wall at −Z.
  - Left is −X, as the drummer sees it.
  - The drummer's spot is (0, 0.35) on the floor.
- **Units.** Room sizes are "m" settings, so they show in feet in an inch kit and in metres in a centimetre kit (`ParamField`). Panel positions in the properties panel are "cm" fields, like a floor piece's position.
- **Touch.** Touch targets are at least 48 dp. The phone's tab bar keeps fitting six labels at 360 dp (`test_six_tab_labels_fit_a_small_phone`).
- **Kit file version 3.**
  - A version 2 file opens with the walls off.
  - A version 4 file gets today's message, "This kit was made by a newer version of the app."
- **Exact copy** (from the spec, used verbatim):
  - "Turn on Walls to work out the room's acoustics" and a **Turn on walls** button.
  - "Add pieces to the kit to see these".
  - "No mics needed: the kit is about N dB at your ears", "Wear hearing protection".
  - "Mics needed", "Mics needed for clarity", "Loud enough on its own".
  - "Estimates from standard room formulas, not a measurement. Dampeners change how the room sounds, not how much sound gets out."
  - The fit warning: "The kit doesn't fit in the room." It ends with a full stop like every other warning.
- **Running the checks.**
  - Tests: `GODOT=/opt/godot/godot tools/test.sh [filename-filter]`, which ends "ALL TESTS PASSED (n)".
  - Smoke: `GODOT=/opt/godot/godot tools/smoke.sh`, which ends "SMOKE OK". It takes about 10 minutes, so run it in the background.
  - `tools/test.sh` imports first, so new `class_name` files register.
- **Commits** are made by path and end with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01MTu58tPireLiEUGFAhAtYm
  ```

## Calls made in this plan

Each of these settles something the spec leaves open or that the code forces:

- **Hidden pieces are moved, not filtered.** Turning the walls off moves every room piece from `items` into `environment.room.hidden_pieces`, keeping its id and placement. Turning them on moves them back. This happens in the same undo step. Nothing else (select all, delete, overlap, parts list, mirror, footprint) needs to know about it. The file keeps the one extra key.
- **Two panel types, one class.** `wall_panel` and `ceiling_panel` share `AcousticPanel` and the same params, so the catalog shows two entries.
  - Placing a panel on the other kind of surface swaps its type and keeps its params.
  - This happens in `KitStore.set_placement` and `PlanAdd`.
- **The trap's height is kept in a hidden param.** A floor-to-ceiling trap needs the room's height, but `PartType.build` only sees params. So `BassTrap` has a hidden `fit_height` param (metres) that `RoomRules` keeps equal to the ceiling height above the trap's base. `ParamDef` gains a `hidden` flag; the properties panel skips hidden params.
- **Each setting keeps its own room.** Switching Floor/Practice room ↔ Stage keeps the room being left (size, kit spot, materials) in `environment.room.saved` and brings back the other setting's, or its defaults on a first visit, in the same undo step. Walls, playing, audience and put-away pieces stay with the room. This happens whether the walls are on or off, and a stage always gets a hall that fits round it.
  - Turning the walls on or off never changes the room's size.
  - A version 2 file gets the default room for its own setting.
- **The hall's floor is concrete.** The spec gives the hall's walls and ceiling only.
- **Absorption sources:**
  - Materials and people: Everest & Pohlmann, *Master Handbook of Acoustics*, absorption table.
  - Panels: published Owens Corning 703 board data, A-mounting.
  - Air: the ISO 9613-1 formula at 20 °C, 50 % humidity and 101.325 kPa.
  - The bass trap: a published corner-trap measurement if one is to hand. Otherwise the values below, marked in the code as an estimate.
  - Every source is cited in a comment beside its table.
- **Air absorption** is used in the 2000 and 4000 Hz bands only ("included for the high bands").
- **The uneven-room check is worked by hand.** The spec asks for a worked textbook example. No textbook figure is to hand offline, so Task 1 works one from the published Arau-Puchades formula: a 10 × 8 × 4 m room, an absorbent floor and ceiling, hard walls. The test pins its numbers. Swap in a textbook figure if the builder finds one.
- **Coefficients near or over 1.** Absorption above 1 (panel edge effect) is kept in the absorption sums. A surface pair's mean coefficient is capped at `MAX_ALPHA` 0.99 before any logarithm.
- **Ears.** They sit at eye height, ±0.0435 × height sideways and 0.046 × height behind the eye. That puts them about 15 cm apart and 8 cm behind the eyes for a 175 cm drummer.
- **Stage listeners** stand at x = 0, at an ear height of 1.6 m:
  - front row: 1 m in front of the stage's front edge;
  - back row: 0.5 m from the front wall;
  - middle: halfway between them.
- **Kit middle.** It is the mean of all strike points, used when there's no snare. The snare's point is its first strike point.
- **Booms.** The listed booms are axial. Tangential and oblique modes only count towards clusters.
  - A gap is two neighbouring axial booms more than a third of an octave apart (ratio above 2^(1/3)).
  - A cluster is two within 5 % of the lower one.
- **Panel spots** are grouped by the rule in Task 5, with at most 8 panel tips.
- **Catalog click on a room piece.** It goes to the first free suggested spot of its kind:
  - otherwise a wall panel goes centred on the front wall, its middle 1.5 m up;
  - a ceiling panel goes to the ceiling's centre;
  - a trap goes to the first free corner, back corners first.
- **Room drags and drops skip faded surfaces.** A ray from the camera ignores surfaces the camera is outside of. So pointing through a faded wall reaches the far wall, which is the one in view.
- **The stage counts as an obstacle for room pieces only.**
  - Kit pieces stand on the stage.
  - Panels and traps may not go into the stage or riser box. A back-wall panel in stage mode sits above the stage's top.
- **The open floor stays outside the room.** With walls on, `StageView`'s big floor plane is lowered 2 mm under the room floor and darkened. The room floor is drawn by `RoomView`.
- **Walls cast no shadows.**
  - A practice room turns the sun off and lights the room with two ceiling lights.
  - A stage keeps today's spotlights in the dark hall.
- **The walls toggle sits in the toolbar,** beside Floor and Stage. The touch Kit tab adopts it with the other toggles. With walls on, the Floor button reads "Practice room".

## Review Focus

Each of these has its test in the task that owns the code:

1. **Extreme rooms.** Cases: a 1.5 × 1.5 × 2 m room of glass and tiles, and a 100 × 100 × 30 m room of curtains, acoustic tiles and carpet, each with the largest kit. Every result must be finite, there must be no more than `MODE_LIMIT` modes, and nothing may divide by zero or take the log of zero. Task 1 `test_absorption_never_reaches_one`; Task 5 `test_extreme_rooms_give_finite_results`.
2. **Shrinking the room with panels and traps in it.** Panels slide back inside their surface, never through the next wall. Traps stay in their corner and their height follows the ceiling. One undo restores all of it. Task 4 `test_shrinking_slides_panels_inside_in_one_undo`.
3. **Pieces kept through walls off.** With walls off:
   - selecting all and deleting leaves the hidden panels;
   - saving and reopening keeps them;
   - turning the walls back on returns them, with the same ids and places.
   Task 3 `test_hidden_pieces_survive_select_all_delete_and_save`.
4. **The stage and the room limiting each other.**
   - The room can't shrink below the stage.
   - The stage can't grow past the room while the walls are on.
   - A stage grown with walls off makes the room grow when the walls come on.
   - Panels can't go into the stage.
   Task 2 `test_stage_and_room_limit_each_other`; Task 4 `test_panel_cannot_go_into_the_stage`.
5. **No view ever blocked by a wall.** From every camera preset in a walls-on practice room and hall, every surface between the camera and the kit's middle is faded. That includes a camera outside two walls at once (a corner). Task 6 `test_no_preset_view_is_blocked_by_a_wall`.

---

### Task 1: Absorption tables and room formulas

**Files:**
- Create: `src/acoustics/acoustic_materials.gd`, `src/acoustics/room_acoustics.gd`
- Test: `tests/unit/test_room_acoustics.gd`

**Interfaces:**
- **Produces `AcousticMaterials`:**
  - `const BANDS := [125, 250, 500, 1000, 2000, 4000]`
  - `const MAX_ALPHA := 0.99`
  - `const MATERIALS := {id: {"name": String, "on": Array (of "wall", "ceiling", "floor"), "alpha": Array (6 floats)}}`, in this order:

    | id | name | on | 125 | 250 | 500 | 1k | 2k | 4k |
    |---|---|---|---|---|---|---|---|---|
    | painted_concrete | Painted concrete or block | wall, ceiling | 0.10 | 0.05 | 0.06 | 0.07 | 0.09 | 0.08 |
    | brick | Bare brick | wall, ceiling | 0.03 | 0.03 | 0.03 | 0.04 | 0.05 | 0.07 |
    | plaster | Plaster on masonry | wall, ceiling | 0.013 | 0.015 | 0.02 | 0.03 | 0.04 | 0.05 |
    | plasterboard | Plasterboard on studs | wall, ceiling | 0.29 | 0.10 | 0.05 | 0.04 | 0.07 | 0.09 |
    | wood_panel | Wood panelling | wall, ceiling | 0.28 | 0.22 | 0.17 | 0.09 | 0.10 | 0.11 |
    | glass | Glass | wall, ceiling | 0.18 | 0.06 | 0.04 | 0.03 | 0.02 | 0.02 |
    | curtains | Heavy curtains | wall, ceiling | 0.14 | 0.35 | 0.55 | 0.72 | 0.70 | 0.65 |
    | acoustic_tiles | Suspended acoustic tiles | ceiling | 0.76 | 0.93 | 0.83 | 0.99 | 0.99 | 0.94 |
    | concrete | Concrete | floor | 0.01 | 0.01 | 0.015 | 0.02 | 0.02 | 0.02 |
    | wood_floor | Wooden floor | floor | 0.15 | 0.11 | 0.10 | 0.07 | 0.06 | 0.07 |
    | tiles | Tiles | floor | 0.02 | 0.03 | 0.03 | 0.03 | 0.03 | 0.02 |
    | carpet | Carpet | floor | 0.02 | 0.06 | 0.14 | 0.37 | 0.60 | 0.65 |

  - `const PANEL := {"5": [0.17, 0.86, 1.14, 1.07, 1.02, 0.98], "10": [0.84, 1.24, 1.24, 1.08, 1.00, 0.97]}`
  - `const TRAP := [0.60, 0.85, 0.99, 0.99, 0.99, 0.99]`, per m² of the trap's front face.
  - `const PERSON := [0.23, 0.33, 0.39, 0.43, 0.46, 0.46]`, in m² per person (Everest's 2.5–5.0 sabins per person).
  - `static func alpha(id: String) -> PackedFloat64Array`: the six values, or empty for an unknown id.
  - `static func mid(id: String) -> float`: the mean of the 500 and 1000 Hz values.
  - `static func options(kind: String) -> Array`: `[[id, name], …]` for "wall", "ceiling" or "floor", in table order.
  - `static func air_m(band: int) -> float`: the energy attenuation per metre from ISO 9613-1. It is 0.0 for bands 0–3.
- **Produces `RoomAcoustics`** (sizes are `Vector3(width x, height y, length z)`):
  - Constants: `C := 343.0`, `SCHROEDER_MAX := 300.0`, `MODE_LIMIT := 200`, `CLUSTER := 0.05`, `GAP_RATIO := pow(2.0, 1.0 / 3.0)`
  - `static func modes(size: Vector3, f_max: float) -> Array[Dictionary]`: each `{"freq": float, "kind": "axial"|"tangential"|"oblique", "n": Vector3i}` up to `f_max`. They are sorted axial, then tangential, then oblique, each by frequency, with at most `MODE_LIMIT`. Loops stop as soon as a frequency passes `f_max`.
  - `static func axis_name(n: Vector3i) -> String`: "width", "height" or "length" for an axial mode, "" otherwise.
  - `static func eyring(volume: float, area: float, mean_alpha: float, m: float = 0.0) -> float`
  - `static func arau_puchades(volume: float, pairs: Array, m: float = 0.0) -> float`: `pairs` holds the three `{"area": float, "absorption": float}` (m² of absorption) for the x, y and z pairs. The formula is T = Π (0.161 V / (−S ln(1 − ᾱᵢ) + 4 m V))^(Sᵢ/S), where ᾱᵢ = min(absorptionᵢ / areaᵢ, MAX_ALPHA).
  - `static func schroeder(rt: float, volume: float) -> float`: min(2000 √(rt / V), `SCHROEDER_MAX`).
  - `static func clusters(freqs: PackedFloat64Array) -> Array`: `[[f_lo, f_hi], …]` for neighbours (sorted) within `CLUSTER` of the lower one.
  - `static func gaps(freqs: PackedFloat64Array) -> Array`: `[[f_lo, f_hi], …]` for neighbours whose ratio is above `GAP_RATIO`.
  - `static func mirror(p: Vector3, plane_point: Vector3, normal: Vector3) -> Vector3`
  - `static func bounce_point(source: Vector3, listener: Vector3, plane_point: Vector3, normal: Vector3) -> Variant`: the point where the line from the mirrored source to the listener crosses the plane. It is `null` when either point is on the plane's far side, or when the line is parallel to the plane.
  - `static func room_constant(absorption: float, area: float) -> float`: A / (1 − ᾱ), with ᾱ capped at MAX_ALPHA.
  - `static func level_at(lp1: float, r: float, room_constant: float) -> float`: lp1 + 10 log₁₀(1 / max(r, 0.1)² + 16π / R).
  - `static func critical_distance(room_constant: float) -> float`: √(R / 16π).

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_room_acoustics.gd` (extends TestCase):
  - `test_axial_modes_of_a_4_by_3_by_2_5_room`: `modes(Vector3(3, 2.5, 4), 100)`. The first three are axial, at 42.875 ("length"), 57.167 ("width") and 68.6 Hz ("height"), each within 0.05.
  - `test_modes_are_listed_axial_first`: in `modes(Vector3(3, 2.5, 4), 150)`, no axial mode comes after a tangential one, and none of those after an oblique one.
  - `test_modes_stop_at_the_limit`: `modes(Vector3(100, 30, 100), 300).size() == MODE_LIMIT`, and it returns well inside a second.
  - `test_eyring_uniform_room`: `eyring(30, 59, 0.2)` is within 0.001 of 0.36687.
  - `test_arau_puchades_equals_eyring_when_uniform`: pairs `{15, 3}`, `{20, 4}` and `{24, 4.8}` with V 30 come within 1e-4 of `eyring(30, 59, 0.2)`.
  - `test_arau_puchades_worked_example`: a 10 × 8 × 4 m room. The floor and ceiling have α 0.5; the walls 0.05.
    - The pairs are x `{80, 4}`, y `{160, 80}`, z `{64, 3.2}`, with V 320.
    - The result is within 0.001 of 0.83927.
    - The same room by Eyring (S 304, ᾱ 0.286842) is within 0.001 of 0.50132.
  - `test_air_absorption_from_iso_9613`:
    - `air_m(4)` is within 2e-5 of 0.002277.
    - `air_m(5)` is within 5e-5 of 0.006831.
    - `air_m(0..3)` are all 0.0.
    - A 20 × 12 × 6 m hall with ᾱ 0.1 rings less in band 5 with `air_m(5)` than without.
  - `test_absorption_never_reaches_one` (Review Focus 1): each of these is finite and > 0:
    - `arau_puchades` with absorption equal to or above the area on every pair;
    - `eyring(30, 59, 1.0)`;
    - `room_constant(100, 100)`;
    - `level_at(100, 0.0, 1e-6)`.
  - `test_schroeder_frequency`:
    - `schroeder(0.5, 40.95)` is within 0.1 of 221.0.
    - `schroeder(2.0, 4.5)` is 300.0.
  - `test_clusters_and_gaps`: with `[42.875, 57.167, 68.6, 85.75, 86.0]`:
    - clusters is `[[85.75, 86.0]]`;
    - gaps contains `[42.875, 57.167]` (ratio 1.333);
    - gaps doesn't contain `[57.167, 68.6]` (ratio 1.2).
  - `test_bounce_point_on_the_floor_is_midway`: source (0, 1, 0), listener (2, 1, 0), floor plane (0, 0, 0) with normal up. The point is (1, 0, 0).
  - `test_bounce_point_on_a_wall`: source (1, 1.2, 0), listener (3, 1.2, 0), wall x = 0 with normal +X. The point is (0, 1.2, 0). A listener at x = −1 gives `null`.
  - `test_level_and_critical_distance`:
    - `level_at(100, 2, 50)` is within 0.01 of 100.9875.
    - `critical_distance(50)` is within 1e-3 of 0.99736.
    - `room_constant(20, 100)` is 25.0.
  - `test_material_lists`:
    - `options("floor")` holds exactly concrete, wood_floor, tiles and carpet.
    - `options("ceiling")` holds acoustic_tiles; `options("wall")` doesn't.
    - Every material has 6 values in [0, 1].
    - `alpha("nope")` is empty.

- [ ] **Step 2: Run them and see them fail**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_acoustics`
  Expected: FAILED (the classes don't exist yet).

- [ ] **Step 3: Implement `AcousticMaterials` and `RoomAcoustics`** as in Interfaces.
  - Cite each table's source in a comment above it, as listed in "Calls made in this plan".
  - Write `air_m` as the ISO 9613-1 formula (relaxation frequencies of oxygen and nitrogen), converted from dB/m to energy per metre: m = α_dB / (10 log₁₀ e).

- [ ] **Step 4: Run them and see them pass**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_acoustics`
  Expected: ALL TESTS PASSED (14)

- [ ] **Step 5: Commit**

  ```bash
  git add src/acoustics tests/unit/test_room_acoustics.gd && git commit -m "Add room acoustics formulas and absorption tables" -- src/acoustics tests/unit/test_room_acoustics.gd
  ```

### Task 2: The room in the kit, its geometry and kit file version 3

**Files:**
- Create: `src/acoustics/room_geometry.gd`, `src/core/room_rules.gd`
- Modify: `src/core/kit_doc.gd`, `src/core/kit_store.gd`, `src/core/kit_file.gd`
- Test: `tests/unit/test_room_geometry.gd`, `tests/unit/test_room_rules.gd`, `tests/unit/test_kit_file.gd`. Where an existing test uses version 3 as the "newer" file, change it to 4.

**Interfaces:**
- Consumes: `AcousticMaterials.options`, `AcousticMaterials.MATERIALS` (Task 1).
- **`KitDoc`:**
  - `VERSION := 3`.
  - `new_doc()` adds `environment.room`: `RoomRules.defaults("floor")` merged with `{"enabled": false, "audience": "empty", "playing": "medium", "hidden_pieces": []}`.
- **`KitStore._SETTINGS`** gains these paths:

  | path | type | rule |
  |---|---|---|
  | `environment.room.enabled` | bool | |
  | `environment.room.length` | float | 1.5–100 |
  | `environment.room.width` | float | 1.5–100 |
  | `environment.room.height` | float | 2–30 |
  | `environment.room.from_back` | float | 0–100 |
  | `environment.room.from_left` | float | 0–100 |
  | `environment.room.materials.floor` | string | options: floor ids |
  | `environment.room.materials.ceiling` | string | options: ceiling ids |
  | `environment.room.materials.front` / `.back` / `.left` / `.right` | string | options: wall ids |
  | `environment.room.audience` | string | empty, half, full |
  | `environment.room.playing` | string | soft, medium, loud |

- **`KitStore.set_setting`** calls `RoomRules.after_setting(doc, path)` after writing the value, before `changed.emit("settings")`, inside the same snapshot. A value equal to the current one still returns early, as today.
- **Produces `RoomRules`:**
  - `const PRACTICE := {"length": 4.5, "width": 3.5, "height": 2.6, "from_back": 1.2, "from_left": 1.75, "materials": {"floor": "wood_floor", "ceiling": "plasterboard", "front": "plasterboard", "back": "plasterboard", "left": "plasterboard", "right": "plasterboard"}}`
  - `const HALL := {"length": 20.0, "width": 12.0, "height": 6.0, "from_back": 1.2, "from_left": 6.0, "materials": {"floor": "concrete", "ceiling": "plasterboard", "front": "painted_concrete", "back": "painted_concrete", "left": "painted_concrete", "right": "painted_concrete"}}`
  - `const AUDIENCE_FLOOR := 2.0`
  - `static func defaults(mode: String) -> Dictionary`: a deep copy of PRACTICE ("floor") or HALL ("stage").
  - `static func after_setting(doc: Dictionary, path: String) -> void`:
    - `environment.mode` → the room takes `defaults(mode)`;
    - `environment.stage.*` with walls on → the stage is clamped to the room: stage width ≤ room width, stage depth ≤ room length − AUDIENCE_FLOOR;
    - every path → `enforce(doc)`.
    Tasks 3 and 4 add more to it.
  - `static func enforce(doc: Dictionary) -> void`:
    - in stage mode, room width ≥ stage width and room length ≥ stage depth + AUDIENCE_FLOOR;
    - from_back ≤ length and from_left ≤ width.
- **Produces `RoomGeometry`:**
  - Constants:
    - `SURFACES := ["floor", "ceiling", "front", "back", "left", "right"]`
    - `WALLS := ["front", "back", "left", "right"]`
    - `CORNERS := ["back_left", "back_right", "front_left", "front_right"]`
    - `DRUMMER_SPOT := Vector2(0.0, 0.35)`
  - `static func enabled(env: Dictionary) -> bool`
  - `static func size(env: Dictionary) -> Vector3`: (width, height, length).
  - `static func bounds(env: Dictionary) -> AABB`. y runs from 0 to height.
    - Practice room: z_back = 0.35 + from_back, z_front = z_back − length, x from −from_left to width − from_left.
    - Stage: z_back = stage.depth / 2, z_front = z_back − length, x from −width/2 to width/2.
  - `static func surface_frame(env: Dictionary, surface: String) -> Transform3D`: origin at the surface's (u 0, v 0) corner, X along u, Y along v, Z into the room, right-handed. With bounds x0..x1, z0 (front)..z1 (back), height H:

    | surface | origin | X (u) | Y (v) | Z |
    |---|---|---|---|---|
    | back | (x1, 0, z1) | −x | +y | −z |
    | front | (x0, 0, z0) | +x | +y | +z |
    | left | (x0, 0, z1) | −z | +y | +x |
    | right | (x1, 0, z0) | +z | +y | −x |
    | ceiling | (x0, H, z0) | +x | +z | −y |
    | floor | (x0, 0, z1) | +x | −z | +y |

    On walls, u runs from the left edge as seen facing the wall from inside, and v from the floor. On the ceiling, u runs from the left wall and v from the front wall.
  - `static func surface_size(env: Dictionary, surface: String) -> Vector2`: back and front are (width, height); left and right are (length, height); ceiling and floor are (width, length).
  - `static func surface_point(env: Dictionary, surface: String, u: float, v: float) -> Vector3` and `static func surface_uv(env: Dictionary, surface: String, p: Vector3) -> Vector2`.
  - `static func outside_distance(env: Dictionary, surface: String, p: Vector3) -> float`: how far `p` is beyond the surface's plane (> 0 outside).
  - `static func corner_frame(env: Dictionary, corner: String) -> Transform3D`: origin at the floor corner, Y up, X and Z along the two walls into the room, right-handed:

    | corner | X | Z |
    |---|---|---|
    | back_left | −z | +x |
    | back_right | −x | −z |
    | front_left | +x | +z |
    | front_right | +z | −x |

  - `static func nearest_corner(env: Dictionary, p: Vector3) -> String`
  - `static func ray_hit(env: Dictionary, from: Vector3, dir: Vector3, allowed: PackedStringArray = PackedStringArray()) -> Dictionary`: `{"surface", "u", "v", "point"}` for the nearest hit inside a surface's rectangle, or `{}`. It skips surfaces with `outside_distance(from) > 0`, and surfaces not in `allowed` when `allowed` is given.
- **`KitFile`:**
  - Version 3. The 2 → 3 step needs no `MIGRATIONS` entry, because the settings are copied by path.
  - If the raw file has no `environment.room`, the doc's room becomes `defaults(environment.mode)` with `enabled: false`.
  - `RoomRules.enforce(doc)` runs before `parse` returns.

- [ ] **Step 1: Write the failing tests**
  - In `test_room_geometry.gd`:
    - `test_practice_room_bounds`: the default room's AABB has position (−1.75, 0, −2.95) and size (3.5, 2.6, 4.5).
    - `test_stage_room_stands_round_the_stage`: stage mode with stage depth 6 and the hall defaults gives x −6..6 and z −17..3.
    - `test_surface_frames_face_into_the_room`: for every surface:
      - `basis.determinant()` is within 1e-6 of 1;
      - origin + Z × 0.1 is inside the bounds;
      - `surface_point(s, size.x/2, size.y/2)` is the centre of that face;
      - `surface_uv` undoes `surface_point`.
    - `test_corner_frames_point_into_the_room`: for every corner, origin + 0.1 (X + Y + Z) is inside the bounds, and the determinant is 1.
    - `test_ray_hit_skips_walls_the_camera_is_outside`:
      - from (x0 − 1, 1.2, 0) towards +X, the hit is "right";
      - from (0, 1.2, 0) towards −X, it's "left", with u = z_back and v = 1.2, each within 1e-4;
      - with `allowed = ["ceiling"]` towards −X, it's `{}`.
    - `test_nearest_corner`: a point near (x0, z1) gives "back_left".
  - In `test_room_rules.gd`:
    - `test_new_kits_have_walls_off_and_a_practice_room`: `new_doc()["environment"]["room"]` has enabled false, the PRACTICE sizes and materials, audience "empty", playing "medium" and hidden_pieces `[]`. `new_doc()["version"]` is 3.
    - `test_mode_switch_gives_that_settings_room`: `set_setting("environment.mode", "stage")` gives the HALL sizes and materials, keeps playing, and one `undo()` restores the practice room.
    - `test_stage_and_room_limit_each_other` (Review Focus 4): with walls on in stage mode:
      - setting width 5 leaves it at 8;
      - setting length 7 leaves it at 8;
      - setting stage.width 15 leaves it at 12.
      Then with walls off, stage.width 15 is accepted. Turning the walls on makes the room width 15.
    - `test_kit_spot_stays_inside_the_practice_room`: with length 4.5, setting from_back 6 gives 4.5. Then setting length 2 makes from_back 2.
    - `test_room_settings_reject_bad_values`:
      - `coerce_setting("environment.room.materials.floor", "glass")` is null;
      - `coerce_setting("environment.room.materials.left", "acoustic_tiles")` is null;
      - `coerce_setting("environment.room.length", 0.5)` is 1.5;
      - `coerce_setting("environment.room.height", 50)` is 30.
  - In `test_kit_file.gd`:
    - `test_version_3_round_trip_with_room`: a doc with walls on and changed materials comes back from `parse(serialize(d))` equal, with no notes.
    - `test_version_2_opens_with_walls_off`: a version 2 floor file without a room gets the PRACTICE room with enabled false. A version 2 stage file gets the HALL.
    - The existing "newer version" test uses version 4.

- [ ] **Step 2: Run them and see them fail**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_`, then `GODOT=/opt/godot/godot tools/test.sh kit_file`
  Expected: FAILED.

- [ ] **Step 3: Implement** `RoomGeometry` and `RoomRules`, the `KitDoc` version and room, the `KitStore` settings and hook, and the `KitFile` defaulting, as in Interfaces.

- [ ] **Step 4: Run them, then the whole suite**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_`, `GODOT=/opt/godot/godot tools/test.sh kit_file`, then `GODOT=/opt/godot/godot tools/test.sh`
  Expected: ALL TESTS PASSED each time, with `test_normal_unchanged.gd` untouched.

- [ ] **Step 5: Commit**

  ```bash
  git commit -m "Add the room to the kit, its geometry and kit file version 3" -- src/acoustics/room_geometry.gd src/core tests/unit
  ```
  (Run `git add` on the new files first.)

### Task 3: Room pieces: wall panels, ceiling panels and bass traps

**Files:**
- Create: `src/catalog/room/acoustic_panel.gd`, `src/catalog/room/bass_trap.gd`, `src/core/room_pieces.gd`
- Modify:
  - catalog: `src/core/part_registry.gd`, `src/catalog/catalog.gd`, `src/ui/catalog_panel.gd`, `src/planning/parts_list.gd`
  - params and doc: `src/core/param_def.gd`, `src/core/kit_doc.gd`
  - placing: `src/core/kit_world.gd`, `src/core/kit_file.gd`, `src/core/kit_store.gd`, `src/core/room_rules.gd`, `src/core/kit_mirror.gd`
  - view and UI: `src/scene/kit_view.gd`, `src/ui/properties_panel.gd`, `src/main.gd`
  - tests: `tests/unit/test_catalog_conformance.gd`
- Test: `tests/unit/test_room_pieces.gd`

**Interfaces:**
- Consumes: `RoomGeometry` and `RoomRules.after_setting` (Task 2), and `AcousticMaterials.PANEL` (Task 1, for the label only).
- **The new category:** `PartRegistry.CATEGORY_ORDER` ends with "room". The `CatalogPanel.CATEGORY_NAMES` and parts-list names map "room" to "Room".
- **`ParamDef`:** `var hidden := false` and `func hidden_from_ui() -> ParamDef`. `PropertiesPanel` skips hidden params; `sanitize` keeps them.
- **`KitDoc`:**
  - `static func surface_placement(surface: String, u: float, v: float) -> Dictionary` gives `{"kind": "surface", "surface", "u", "v"}`.
  - `static func corner_placement(corner: String) -> Dictionary` gives `{"kind": "corner", "corner"}`.
- **`AcousticPanel.new(id)`** for "wall_panel" ("Wall panel", `mounts_on ["wall"]`) and "ceiling_panel" ("Ceiling panel", `mounts_on ["ceiling"]`):
  - Settings: `category "room"`, `in_footprint false`, `background false`, no sockets and no strike points.
  - Params:
    - `size`: a choice of "60x60" "60 × 60 cm", "60x120" "60 × 120 cm" and "120x120" "120 × 120 cm"; default "60x120".
    - `turned`: bool "On its side"; default false.
    - `thickness`: a choice of "5" "5 cm" and "10" "10 cm"; default "10".
    - `color`: default "#3c4048".
  - `static func panel_size(p: Dictionary) -> Vector2`: (across, up) in metres; `turned` swaps a 60 × 120.
  - `const CEILING_GAP := 0.05`
  - The model: the back face is at local z = 0, centred on the origin in X and Y, with the thickness along +Z.
    - Normal: a fabric-coloured box.
    - High: a rounded box with `Pbr.surface("cloth", colour)` and a slightly inset face.
  - `parts_label`: e.g. "Wall panel 60 × 120 × 10 cm", in the display units.
- **`BassTrap`** ("bass_trap", "Bass trap", `mounts_on ["corner"]`, category "room", `in_footprint false`):
  - Params:
    - `reach`: a choice of "ceiling" "Floor to ceiling" and "120" "120 cm"; default "ceiling".
    - `front`: a choice of "triangle" "Triangular" and "rounded" "Rounded".
    - `color`.
    - `fit_height`: a number in metres, 0.3–30, default 2.6, `hidden_from_ui()`.
  - `const LEG := 0.6`
  - `static func height_m(p: Dictionary) -> float`: `fit_height` for "ceiling", else min(1.2, fit_height).
  - The model fills the frame's +X +Z quadrant: legs of LEG along X and Z, with a flat (triangle) or quarter-round (rounded) front, from y = 0 to `height_m`.
- **Produces `RoomPieces`:**
  - `const KINDS := ["surface", "corner"]` and `const MOUNT_KINDS := ["wall", "ceiling", "corner"]`
  - `static func is_room_piece(it: Dictionary) -> bool`: its placement kind is in KINDS.
  - `static func clean_placement(p: Dictionary) -> Dictionary`: an unknown surface becomes "front", an unknown corner "back_left", and u and v become floats ≥ 0.
  - `static func type_for_surface(type_id: String, surface: String) -> String`: wall_panel ↔ ceiling_panel; other ids are unchanged.
  - `static func fits(type_id: String, placement: Dictionary) -> bool`: a panel takes a `surface` placement on its kind of surface, and a trap takes a `corner`.
  - `static func xform(env: Dictionary, it: Dictionary) -> Transform3D`:
    - surface: `surface_frame * Transform3D(Basis.IDENTITY, Vector3(u, v, CEILING_GAP if ceiling else 0))`;
    - corner: `corner_frame`, raised to `base_height`.
  - `static func base_height(env: Dictionary, corner: String) -> float`: `KitWorld.surface_height` 5 cm inside the corner along both walls.
- **`RoomRules` additions:**
  - `static func set_walls(doc: Dictionary, on: bool) -> void`: moves room pieces between `items` and `environment.room.hidden_pieces`, keeping their order.
  - `static func place_pieces(doc: Dictionary) -> void`: puts each room piece where `enabled` says.
  - `static func sync_trap_heights(doc: Dictionary) -> void`: sets every trap's `fit_height` = height − base_height.
  - `after_setting` calls `set_walls` for `environment.room.enabled`, and `sync_trap_heights` last for every path.
- **`KitWorld._resolve`:** gains `elif RoomPieces.KINDS.has(p["kind"])` → `RoomPieces.xform(env, it)`.
- **`KitFile`:**
  - `_clean_placement` keeps surface and corner placements through `RoomPieces.clean_placement`.
  - A panel's type is swapped to fit its surface.
  - Room pieces whose placement doesn't fit their type (`RoomPieces.fits`) are dropped and counted in the existing "Removed … pieces whose mount was missing." note.
  - `_accepted_ids` accepts room pieces as roots.
  - Items from `environment.room.hidden_pieces` go through the same cleaning as `items`.
  - `RoomRules.place_pieces(doc)` and `sync_trap_heights(doc)` run before `parse` returns.
- **`KitStore`:**
  - `try_add`:
    - a spec with a room placement uses `RoomPieces.clean_placement` and `type_for_surface`;
    - with walls off it gives the reason "Turn on Walls to add room pieces.";
    - a placement that doesn't fit its type gives "A %s can't go there." with the type name in lower case.
  - `set_placement`: room placements are cleaned, the type is swapped, then the same `_new_overlap` guard runs. A room piece can't take floor or mount placements, nor a kit piece room ones ("A %s can't go there.").
  - `_placement_for_copy`:
    - a surface copy goes on the same surface at u + across + 0.05, or u − across − 0.05 if that leaves the surface, or `{}`;
    - a corner copy goes to the first free corner, back corners first, or `{}`.
- **`KitMirror.mirrored`:** leaves room pieces as they are.
- **`KitView.items_box`:** skips room pieces, so the camera presets and the reflection probe frame the kit.
- **`PropertiesPanel`:** a room piece shows its params but no Position or Mount section yet (Task 8 adds it). It never takes the mount branch.
- **`Interaction._start_item_drag`:** leaves a room piece where it is (no drag, no socket markers) until Task 8 adds its drag.
- **`CatalogPanel`:** `func set_room_shown(on: bool) -> void` hides the Room section and keeps its entries out of search while off. `main._on_store_changed` calls it with `RoomGeometry.enabled(env)`.
- **`test_catalog_conformance.gd`:**
  - `mounts_on` kinds may also be in `RoomPieces.MOUNT_KINDS`.
  - `_placed_doc` puts room types in a walls-on practice room: a panel on the left wall at (1.0, 1.4), a ceiling panel at (1.5, 2.0) and a trap in back_left.

- [ ] **Step 1: Write the failing tests** in `test_room_pieces.gd`:
  - `test_room_types_are_registered`: "wall_panel", "ceiling_panel" and "bass_trap" exist, with category "room", not `is_floor()`, `in_footprint` false. `CatalogPanel.entry_for` finds each once `rebuild()` has run.
  - `test_panel_sits_on_its_wall`: with walls on, a wall panel on "left" at u 1.0, v 1.5 has its xform origin within 1e-6 of `surface_point(env, "left", 1.0, 1.5)`, and its basis z equals the left frame's Z. A ceiling panel's origin is at y = 2.6 − 0.05.
  - `test_trap_stands_in_its_corner_and_reaches_the_ceiling`:
    - A trap in back_left has fit_height 2.6.
    - Setting the height to 3.0 makes fit_height 3.0, and the model's AABB top is within 0.01 of 3.0.
    - In stage mode, with the stage as wide as the room, a back corner's `base_height` is the stage's height.
  - `test_walls_off_hides_room_pieces`:
    - Add a panel with walls on, then turn the walls off.
    - `items` no longer holds it and `hidden_pieces` does.
    - Before that, with walls on, `PartsList.rows` has a "Room" row for it.
    - With walls off, `KitWorld.compute` has no xform for it, and `PartsList.rows` has no "Room" row.
    - Turning the walls on brings it back with the same id and placement. One undo hides it again.
  - `test_hidden_pieces_survive_select_all_delete_and_save` (Review Focus 3):
    - With walls off, `store.remove` every item id.
    - `hidden_pieces` still holds the panel.
    - `KitFile.parse(KitFile.serialize(doc))` keeps it.
    - Turning the walls on returns it.
  - `test_file_keeps_room_pieces_and_cleans_bad_ones`: a version 3 file with:
    - a wall_panel on "ceiling" → it opens as a ceiling_panel;
    - a panel on surface "attic" → front;
    - a bass_trap with a surface placement → dropped, with the removed note.
  - `test_mirror_leaves_room_pieces`: in `KitMirror.mirrored(doc)`, the panel's and trap's placements are unchanged.
  - `test_room_catalog_group_shows_only_with_walls`: after `set_room_shown(false)`, `entry_for("wall_panel")` is not visible in the tree, and search "panel" finds nothing. After `set_room_shown(true)` it is visible.
  - `test_duplicate_room_pieces`:
    - A duplicated panel lands on the same surface at u + 0.65 (60 cm across).
    - A duplicated trap goes to the next free corner.
    - With all four corners taken, nothing is added and the "Couldn't find a free mount" notice is emitted.
  - `test_adding_room_pieces_needs_walls`: `try_add` of a wall panel with walls off returns the reason "Turn on Walls to add room pieces.".

- [ ] **Step 2: Run them and see them fail**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_pieces`
  Expected: FAILED.

- [ ] **Step 3: Implement** the types, `RoomPieces`, and every change in Interfaces, in `catalog.gd` order (after `DrumRug`).

- [ ] **Step 4: Run them, the conformance suite and the whole suite**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_pieces`, `GODOT=/opt/godot/godot tools/test.sh catalog_conformance`, then `GODOT=/opt/godot/godot tools/test.sh`
  Expected: ALL TESTS PASSED each time. The conformance checks cover the three new types (finite builds, High within 2 cm of Normal, rebuild budget).

- [ ] **Step 5: Commit**

  ```bash
  git commit -m "Add wall panels, ceiling panels and bass traps" -- src tests/unit
  ```
  (Run `git add` on the new files first.)

### Task 4: Walls keep pieces in

**Files:**
- Create: `src/planning/room_fit.gd`
- Modify: `src/core/kit_store.gd` (`_new_overlap`), `src/planning/kit_warnings.gd`, `src/core/room_rules.gd`
- Test: `tests/unit/test_room_fit.gd`

**Interfaces:**
- Consumes: `RoomGeometry.bounds` and `surface_size`, `RoomPieces`, `AcousticPanel.panel_size`, `ModelShapes.of`/`extremes`, and `Overlap.to_world`.
- **Produces `RoomFit`:**
  - `const SLACK := 0.001`
  - `static func blocked_by(doc: Dictionary, world: Dictionary, id: String) -> String`: "" when the piece is inside. Otherwise it names what the piece goes through: "the floor", "the ceiling", "the front wall", "the back wall", "the left wall", "the right wall", or, for room pieces only, "the stage" or "the riser".
    - The test is whether any extreme point of the piece's world model shapes is more than SLACK outside `bounds(env)`. The first surface crossed (in `SURFACES` order) is named.
    - For room pieces, it also tests the stage's box (y 0 to stage height over its footprint) and the riser's box.
  - `static func outside_ids(doc: Dictionary, world: Dictionary) -> PackedStringArray`
  - `static func warnings(doc: Dictionary, world: Dictionary) -> Array[Dictionary]`: with walls on and any piece outside, it returns `[{"kind": "room", "ids": outside_ids, "message": "The kit doesn't fit in the room."}]`. Otherwise `[]`.
- **`KitStore._new_overlap(after, moved, check)`:** with walls on, a moved piece that wasn't blocked in `doc` but is blocked in `after` returns "%s would go through %s." (label, `blocked_by`). This is the same message form as the overlap guard. Pieces already outside may still move.
- **`KitWarnings.compute`:** appends `RoomFit.warnings(doc, world)`.
- **`RoomRules.clamp_panel(env: Dictionary, surface: String, size: Vector2, uv: Vector2) -> Vector2`:** the nearest centre that keeps a panel of `size` (across, up) inside its surface.
  - In stage mode, a back-wall panel's bottom edge stays at or above the stage's top.
  - So does a side-wall panel's, when the stage spans the room's width and the panel's u range overlaps the stage's depth.
  - Task 5's spots and Task 8's drops and drags use it too.
- **`RoomRules.keep_pieces_inside(doc: Dictionary) -> void`:** runs `clamp_panel` on every panel. `after_setting` calls it for every room, stage and mode path, before `sync_trap_heights`.

- [ ] **Step 1: Write the failing tests** in `test_room_fit.gd`:
  - `test_drop_through_a_wall_is_refused`: walls on, a Rock 5-piece kit, and `try_add` of a floor tom at x = right wall + 0.1. The reason contains "would go through the right wall".
  - `test_moving_into_a_wall_stops`: `move_floor` of the floor tom 3 m towards +X stops short, and `store.blocked_by` names the right wall.
  - `test_pieces_already_outside_can_still_move`: with the room shrunk to width 1.5, moving an outside piece 1 cm is not refused.
  - `test_shrinking_the_room_warns`: setting width 1.5 makes `KitWarnings.compute` hold "The kit doesn't fit in the room." with the ids of the pieces outside. No placement changed.
  - `test_shrinking_slides_panels_inside_in_one_undo` (Review Focus 2):
    - Room width 3.5, a 120 × 120 panel on the back wall at u 2.8, and a trap in back_right.
    - Setting width 2.0 gives the panel u = 1.4, and its extremes are inside the room.
    - The trap's xform origin is the new back_right corner.
    - Setting height 2.0 gives the trap fit_height 2.0.
    - The first undo gives fit_height 2.6. The second gives width 3.5 and u 2.8.
  - `test_panel_cannot_go_into_the_stage` (Review Focus 4): in stage mode (stage height 0.6), `set_placement` of a 60 × 60 back-wall panel at v 0.8 returns "… would go through the stage.". Setting the stage height to 1.2 with that panel at v 1.0 moves it to v 1.5, so its bottom edge is at 1.2.
  - `test_duplicate_into_a_wall_is_refused`: duplicating a floor tom that stands 10 cm from the right wall puts the copy clear of the wall or not at all, never through it.
  - `test_walls_off_never_blocks`: with walls off, a floor tom at x = 50 is accepted, and `RoomFit.warnings` is empty.

- [ ] **Step 2: Run them and see them fail**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_fit`
  Expected: FAILED.

- [ ] **Step 3: Implement** `RoomFit`, the guard, the warning and `keep_pieces_inside`.

- [ ] **Step 4: Run them and the whole suite**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_fit`, then `GODOT=/opt/godot/godot tools/test.sh`
  Expected: ALL TESTS PASSED each time.

- [ ] **Step 5: Commit**

  ```bash
  git commit -m "Keep pieces inside the walls and warn when the kit doesn't fit" -- src tests/unit
  ```
  (Run `git add` on the new files first.)

### Task 5: The room model and analysis

**Files:**
- Create: `src/acoustics/room_model.gd`, `src/acoustics/room_analysis.gd`
- Modify: `src/planning/body_dims.gd`
- Test: `tests/unit/test_room_analysis.gd`

**Interfaces:**
- Consumes: everything from Tasks 1–4, plus `BodyDims`, `Overlap.pairs`, `KitWorld.surface_height` and `Units.format_length`.
- **`BodyDims.compute`** gains `"ear_l"` = (−0.0435 h, eye y, eye z + 0.046 h) and `"ear_r"` = (+0.0435 h, eye y, eye z + 0.046 h). `for_kit` moves them like the other points.
- **Produces `RoomModel.build(doc: Dictionary, world: Dictionary) -> Dictionary`:**
  - It returns `{"volume", "area", "size", "surfaces", "pairs", "listeners", "sources", "origin", "has_kit"}`:
    - `"surfaces"`: `{surface: {"area": float, "mid": float (its material's mid α), "absorption": PackedFloat64Array (6, m²)}}`.
    - `"pairs"`: `[x, y, z]` of `{"area", "absorption": PackedFloat64Array}`.
    - `"listeners"`: `[{"name": String, "pos": Vector3}]`.
    - `"sources"`: every strike point in world space.
    - `"origin"`: the snare's first strike point, or the kit middle.
  - **The floor** is made of patches. Each replaces what it stands on, over its own area:
    - the stage top (wood_floor, w × d);
    - the riser top (carpet);
    - each rug (carpet, width × depth).
    A patch stands on the patch under its centre (`KitWorld.surface_height`), and never takes more than that patch's area.
  - **Panels** replace the area they cover on their surface with `PANEL[thickness]`.
  - **A trap** removes LEG × height from each of its two walls. It adds its front face (LEG √2 wide for a triangle, LEG π/2 for a rounded one, × height) × TRAP, split half to each wall's pair.
  - **The audience** in stage mode: density 0, 1 or 2 per m² (empty, half, full) over width × (length − stage depth). People × PERSON are added to the floor's pair.
  - **Listeners:**
    - Practice room: "Left ear" and "Right ear" from `BodyDims.for_kit`. With no throne, they come from `BodyDims.compute(height_cm, 0.56)` placed at the drummer's spot on its surface height.
    - Stage: "Front row", "Middle" and "Back row", as in "Calls made in this plan".
- **Produces `RoomAnalysis`:**
  - Constants:
    - `NO_KIT := "Add pieces to the kit to see these"`
    - `ESTIMATES := "Estimates from standard room formulas, not a measurement. Dampeners change how the room sounds, not how much sound gets out."`
    - `DAMPED := "The room is already well damped."`
    - `PLAYING_DB := {"soft": 90.0, "medium": 100.0, "loud": 110.0}`
    - `PROTECTION_DB := 85`, `LIVE_DB := 95`, `HARD_PANEL := 0.3`, `HARD_ECHO := 0.2`, `FLUTTER_MIN := 2.0`, `SLAP_MIN := 10.0`, `MAX_PANEL_TIPS := 8`, `MARKED := Vector2(40, 120)`
  - `static func target(mode: String, volume: float) -> Vector2`: practice (0.3, 0.5); hall (0, 0.8) under 1,000 m³, (0, 1.0) up to 5,000 m³, (0, 1.2) above.
  - `static func practice_verdict(ear_db: int) -> Dictionary`: `{"title": "No mics needed: the kit is about %d dB at your ears", "lines": ["Wear hearing protection"] when ear_db ≥ 85, else []}`.
  - `static func stage_verdict(back_db: int, distance: float, rc: float, mid_rt: float) -> String`:
    - "Mics needed" when back_db < 95;
    - else "Mics needed for clarity" when distance > 3 rc and mid_rt > 1.2;
    - else "Loud enough on its own".
  - `static func compute(doc: Dictionary, world: Dictionary) -> Dictionary`. With walls off it returns `{"enabled": false}`. Otherwise it returns:
    - `"enabled": true`
    - `"rt"`: PackedFloat64Array (6), by Arau-Puchades with `air_m` per band.
    - `"ringing"`: `{"low", "mid", "high"}` rounded to 0.1, plus `"mid_raw"`.
    - `"target"`: Vector2.
    - `"too_long"`: mid_raw > target.y.
    - `"boomy"`: low > 1.5 × mid.
    - `"booms"`: `[{"freq": int, "axis": String, "marked": bool}]`, axial modes up to `schroeder(mid_raw, volume)`.
    - `"clusters"` and `"gaps"`: whole-Hz pairs. Clusters are found among all modes up to the Schroeder frequency; gaps among axial ones.
    - `"echoes"`: `[{"kind": "flutter"|"slap", "surfaces": PackedStringArray}]`.
    - `"has_kit"`.
    - `"levels"`: `[{"name", "db": int, "distance": float}]`, from `level_at(PLAYING_DB[playing], |listener − origin|, room_constant of the mid bands)`.
    - `"verdict"`: `{"title", "lines"}`. On a stage its lines include "Back row: %d dB at %s, playing %s." (the distance from `Units.format_length`, the playing choice in lower case).
    - `"spots"`: `[{"surface", "u", "v", "size", "turned", "cut"}]`.
    - `"tips"`: `[{"kind": "panel"|"trap"|"echo"|"damped", "text": String, "spot": Dictionary, "add": Dictionary (a `try_add` spec, or {})}]`.
    With no kit, `levels`, `verdict`, `spots` and the panel and echo tips are empty, and `has_kit` is false.
  - **Echoes:**
    - A flutter is a facing pair (left and right, front and back, floor and ceiling) whose surfaces both have an effective mid α < `HARD_ECHO`, more than `FLUTTER_MIN` apart.
    - A slap is in stage mode only: the front wall is hard and more than `SLAP_MIN` from the origin.
    - An echo tip adds a 60 × 120 wall panel at the drummer's ear height, on the first wall of the pair, at the u nearest the drummer. A floor and ceiling pair gets a ceiling panel above the drummer. A slap gets a 120 × 120 panel on the front wall at x = 0.
  - **Panel spots:**
    1. For every source and listener and each wall or the ceiling, take the bounce point when it lies inside the surface's rectangle.
    2. On each surface, sort the points by (u, v). Each point joins the first spot whose bounding box, grown to include it, stays within 1.2 × 1.2 m; otherwise it starts a new spot.
    3. A spot's panel is the smallest of 60 × 60, 60 × 120 (turned when wider than tall) and 120 × 120 that covers its box plus 0.1 m on each side. Otherwise it's 120 × 120 on the box's centre. Its centre then goes through `RoomRules.clamp_panel`.
    4. Drop a spot when:
       - its surface's material mid α ≥ `HARD_PANEL`;
       - an existing panel covers half its area or more;
       - its panel would overlap a piece (`Overlap.pairs` with the spot added, `only` the spot);
       - `RoomFit` blocks it.
    5. `cut` = mid RT now − mid RT with the panel added.
  - **Tips, in order:**
    1. Panel tips when `too_long` (spots on every surface) or for the surfaces in an echo (their spots), sorted by `cut`, at most 8.
    2. Echo tips.
    3. Trap tips when `boomy` or a marked boom is in a cluster: the free corners, back_left and back_right first.
    4. One "damped" tip (`DAMPED`, no add) when the room is too long or echoing but no panel spot survived.

    Text forms:
    - "Panel on the left wall, 1.2 m from the back corner: stops the first bounce to your ears" (on a stage, "to the audience");
    - "Ceiling panel 1.5 m from the back wall: stops the first bounce to your ears";
    - "Bass trap in the back left corner: tames the booms at 43 and 86 Hz";
    - "Flutter echo between the left and right walls: a panel at ear height on the left wall stops it";
    - "Slap-back from the front wall: panels at ear height on it stop the echo".
    Distances use `Units.format_length` in the kit's units.

- [ ] **Step 1: Write the failing tests** in `test_room_analysis.gd`. They use a practice room with walls on and the Rock 5-piece kit unless stated:
  - `test_ears_sit_beside_the_eyes`: `BodyDims.compute(175, 0.56)` gives ear_l.x = −ear_r.x ≈ −0.0761, ear y = eye y, and ear z = eye z + 0.0805.
  - `test_model_areas_and_volume`: the default room has volume 40.95 and area 73.1. The pair areas are x 23.4, y 31.5 and z 18.2, each within 1e-6.
  - `test_a_rug_counts_as_carpet`: adding a drum rug raises the floor's 2 kHz absorption by about the rug's area × (0.60 − 0.06), within 1 %.
  - `test_a_panel_lowers_the_ringing`: adding the first panel tip's spec lowers `rt[2]` and `rt[3]`.
  - `test_full_audience_lowers_hall_ringing`: in stage mode, `ringing.mid` with audience "full" is below that with "empty".
  - `test_levels_use_the_direct_and_room_sound`: each listener's `db` is `roundi(RoomAcoustics.level_at(100, distance, R))` for the model's mid-band R.
  - `test_no_throne_ears_at_the_drummer_spot`: with the throne removed, the left ear is within 1e-6 of `BodyDims.compute(175, 0.56)["ear_l"] + Vector3(0, 0, 0.35)`.
  - `test_practice_verdict_lines`: 84 has no lines. 85 gives the title "No mics needed: the kit is about 85 dB at your ears" and the lines `["Wear hearing protection"]`.
  - `test_stage_verdict_thresholds`:
    - (94, 10, 3, 0.8) → "Mics needed";
    - (95, 10, 3, 1.3) → "Mics needed for clarity";
    - (95, 9, 3, 1.3) → "Loud enough on its own";
    - (95, 10, 3, 1.2) → "Loud enough on its own".
  - `test_empty_kit_shows_ringing_and_booms_only`: with no items, `ringing` and `booms` are filled; `levels`, `verdict` and `spots` are empty; no panel or echo tips; `has_kit` false.
  - `test_spots_lie_on_walls_and_ceiling`: every spot is on a wall or the ceiling (never the floor), and its panel rectangle is inside its surface.
  - `test_well_damped_room_gets_no_panel_tips`: curtain walls, acoustic tile ceiling and carpet floor give no "panel" tips and no "damped" tip, because it isn't too long.
  - `test_flutter_tip_for_two_bare_facing_walls`:
    - Glass left and right walls, the rest curtains, tiles on the ceiling, carpet floor.
    - `echoes` has a flutter on left and right.
    - An "echo" tip adds a wall_panel on "left" with v within 0.05 of the ear height.
  - `test_slap_back_on_a_deep_hall`: stage mode, the hall defaults and audience empty give a "slap" echo on "front".
  - `test_boomy_room_gets_trap_tips_back_corners_first`: curtain walls, tiles on the ceiling and carpet floor (check `boomy` first). The first two trap tips are back_left and back_right.
  - `test_tip_add_then_undo`: `store.add_items([tip.add], {}, false)` adds one item and lowers `ringing.mid_raw`. One undo gives the item count and ringing back.
  - `test_extreme_rooms_give_finite_results` (Review Focus 1): a 1.5 × 1.5 × 2 m room (glass walls and ceiling, tiles) and a 100 × 100 × 30 m room (curtains, acoustic tiles, carpet), with the Metal double-kick kit. Every float in the result is finite, and `booms.size() <= MODE_LIMIT`.
  - `test_recalculation_is_fast`: `KitStats.timed(func(): RoomAnalysis.compute(doc, world))` < 5.0 for:
    - the 100 × 100 × 30 m room;
    - the default practice room (most spots);
    - the hall in stage mode.
    Each uses the starter kit with the most items (find it with `StarterKits.names()`; today that is Metal double-kick). `world` is computed outside the timing, as the app has it already.

- [ ] **Step 2: Run them and see them fail**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_analysis`
  Expected: FAILED.

- [ ] **Step 3: Implement** the ears, `RoomModel` and `RoomAnalysis` as in Interfaces.

- [ ] **Step 4: Run them and the whole suite**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_analysis`, then `GODOT=/opt/godot/godot tools/test.sh`
  Expected: ALL TESTS PASSED each time. Reach tests are unchanged; the ears are new keys.

- [ ] **Step 5: Commit**

  ```bash
  git commit -m "Work out the room's ringing, booms, loudness, verdict and tips" -- src tests/unit
  ```
  (Run `git add` on the new files first.)

### Task 6: The room in 3D

**Files:**
- Create: `src/scene/room_view.gd`, `src/scene/room_looks.gd`
- Modify: `src/scene/stage_view.gd`, `src/scene/reflection_rig.gd`, `src/scene/camera_rig.gd`, `src/geometry/surface_maps.gd` (brick and tile maps), `src/main.gd`
- Test: `tests/unit/test_room_view.gd`

**Interfaces:**
- Consumes: `RoomGeometry`, `AcousticMaterials` and `RoomAnalysis` spots (Tasks 2 and 5).
- **Produces `RoomView extends Node3D`:**
  - `func apply(env: Dictionary) -> void`: with walls on it builds the six surfaces, each a quad of its `surface_size` on its `surface_frame` with its material's look. With walls off it hides everything and keeps no surface nodes.
    - Walls and ceiling cast no shadows and are not pickable.
    - The floor carries a faint 10 cm grid as a `next_pass` overlay (line alpha ≤ 0.15).
    - In a practice room, two OmniLight3D hang 0.3 m under the ceiling, at a third and two thirds of its length.
  - `func surface_node(surface: String) -> MeshInstance3D`
  - `const FADE := 0.5`
  - `func update_fade(camera_pos: Vector3) -> void`: opacity = 1 − smoothstep(−FADE, 0.0, `outside_distance(env, surface, camera_pos)`). A surface starts fading 0.5 m before the camera reaches it and is gone once the camera is on or past its plane. So a wall between an outside camera and the kit is always fully gone. At 0 the node is hidden. The floor never fades.
  - `func opacity(surface: String) -> float`
  - `func lights() -> Array[Light3D]`
  - `func show_spots(spots: Array) -> void`, `func highlight_spot(index: int) -> void`, `func spot_count() -> int`: thin outlines 5 mm off their surfaces. The highlighted one is drawn in the accent colour.
- **Produces `RoomLooks`:**
  - `static func material(id: String, high: bool) -> Material`.
  - Normal: a StandardMaterial3D with a colour per material:
    - painted concrete light grey;
    - brick (0.55, 0.3, 0.22);
    - plaster and plasterboard off-white;
    - wood panelling and wooden floor (0.55, 0.38, 0.22);
    - glass pale blue at alpha 0.35;
    - curtains dark red;
    - acoustic tiles white;
    - concrete mid grey;
    - tiles (0.8, 0.8, 0.78);
    - carpet dark grey.
  - High: `Pbr.surface("wood")`, `"carpet"` and `"cloth"` where they fit. Brick and tiles use new `SurfaceMaps` maps "brick_albedo"/"brick_normal" and "tiles_albedo"/"tiles_normal", made in `generate_all` like the existing maps. The others use the existing noise normal maps with a matching roughness.
- **`StageView.set_walls(on: bool, mode: String) -> void`:**
  - With walls on, the open floor plane drops 2 mm and darkens.
  - In a practice room the sun is off, and the ambient light is the room's.
  - A stage is as today.
- **`ReflectionRig.set_surroundings(mode: String, spots: Array[Vector3], room: Dictionary = {}) -> void`:** with walls on, the probe sees opaque copies of all six surfaces on `PROBE_LAYER`, faded or not. A practice room swaps the light panels for glare discs at the ceiling lights.
- **`CameraRig.look_at_spot(point: Vector3, normal: Vector3, distance: float, instant: bool = false) -> void`:** the camera sits `distance` along `normal` from `point`, looking at it.
- **`main`:**
  - `var room_view: RoomView`, created beside `stage_view`.
  - `_apply_environment` calls `room_view.apply` and `stage_view.set_walls`, and passes the room to the reflection rig.
  - `_process` calls `room_view.update_fade(camera.global_position)` while walls are on.
  - A `--walls` argument turns the walls on before the run, like `--stage`. `--walls=tips` also adds the pieces of the first two tips that have one, so a picture can show panels.

- [ ] **Step 1: Write the failing tests** in `test_room_view.gd`:
  - `test_walls_off_draws_no_room`: `apply(KitDoc.new_doc()["environment"])` leaves no visible surface node and no lights.
  - `test_room_surfaces_match_the_room`: with walls on, each of the six surface meshes has its AABB size equal to its `surface_size` and lies on its frame's plane, within 1e-4.
  - `test_fading`:
    - From the drummer's eye, every opacity is 1.
    - 1 m outside the left wall, left is 0 (hidden) and the others are 1.
    - 0.2 m inside it, left is strictly between 0 and 1; on its plane, left is 0.
    - 1 m above the ceiling, the ceiling is 0.
  - `test_no_preset_view_is_blocked_by_a_wall` (Review Focus 5):
    - For a walls-on practice room and a hall, and for each preset "front", "side", "top" and "drummer":
      1. `camera_rig.apply_preset(name, kit_box, eye, true)`;
      2. `update_fade(camera position)`;
      3. every surface whose plane the segment from the camera to the kit box's centre crosses has opacity 0.
    - Repeat with the camera outside both the left and front walls: both are 0.
  - `test_material_looks_in_both_levels`: for every id, `RoomLooks.material(id, false)` and `(id, true)` are non-null, and the Normal one has no albedo texture.
  - `test_practice_room_has_ceiling_lights_and_stage_keeps_spots`: practice gives 2 lights under the ceiling. A stage gives 0 room lights, and `StageView.spots()` are visible.
  - `test_spot_outlines_lie_on_their_surfaces`: `show_spots` with two spots gives `spot_count() == 2`, each outline origin within 1 cm of its surface plane.
  - `test_look_at_spot_puts_the_camera_inside`: `look_at_spot(point on left wall, left normal, 2.0, true)` puts the camera inside the bounds and facing the point (dot > 0.99).

- [ ] **Step 2: Run them and see them fail**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_view`
  Expected: FAILED.

- [ ] **Step 3: Implement** `RoomView`, `RoomLooks`, the new maps, and the `StageView`, `ReflectionRig`, `CameraRig` and `main` changes.

- [ ] **Step 4: Run them, the whole suite and a picture**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_view`, then `GODOT=/opt/godot/godot tools/test.sh`
  Expected: ALL TESTS PASSED each time, with `test_normal_unchanged.gd` and the High budget tests unchanged.

  Run: `tools/shot.sh build/shots/room-check.png --kit="Rock 5-piece" --walls=tips --view=front`
  Expected: a PNG where the front wall is faded and the other walls, floor grid and lights show. Check it by eye.

- [ ] **Step 5: Commit**

  ```bash
  git commit -m "Draw the room's walls, ceiling and floor, with fading and lights" -- src tests/unit
  ```
  (Run `git add` on the new files first.)

### Task 7: The Room tab

**Files:**
- Create: `src/ui/room_panel.gd`, `src/ui/right_panel.gd`
- Modify:
  - desktop: `src/main.gd`, `src/ui/toolbar.gd`
  - touch: `src/ui/touch/layout_rules.gd`, `src/ui/touch/touch_shell.gd`, `src/ui/touch/kit_tab.gd`
- Test: `tests/unit/test_room_panel.gd`; update the tab lists in `tests/unit/test_touch_shell.gd` and `tests/unit/test_layout_rules.gd`.

**Interfaces:**
- Consumes: `RoomAnalysis.compute` and its constants (Task 5), `RoomView.show_spots`/`highlight_spot` and `CameraRig.look_at_spot` (Task 6), and `AcousticMaterials.options`.
- **Produces `RoomPanel extends VBoxContainer`:**
  - `signal show_spot_requested(tip_index: int)` and `signal add_requested(spec: Dictionary)`
  - `func build(store: KitStore) -> void`, `func refresh() -> void`, `func show_results(r: Dictionary) -> void` and `func scroll_container() -> ScrollContainer`
  - `static func shape_of(doc: Dictionary) -> String`: walls | mode | units. It rebuilds on a shape change and only refreshes values otherwise, like `KitSettingsPanel`.
  - `func tip_row(index: int) -> Dictionary`: `{"label": Label, "show": Button, "add": Button}`.
  - The order of its rows follows the spec:
    1. "Room": Length, Width and Height ("m" fields). In a practice room only, "From back wall" and "From left wall" too.
    2. "Materials": "Floor", "Ceiling", "Front wall", "Back wall", "Left wall" and "Right wall" choices from `options(kind)`.
    3. "How hard you play": Soft, Medium or Loud. In stage mode only, "Audience": Empty, Half full or Full.
    4. "Results":
       - Ringing rows "Low", "Middle" and "High" ("%.1f s");
       - "Suits drums: 0.3–0.5 s" or "Suits drums: up to 1.0 s";
       - "Too long" or "Boomy" flags;
       - up to 8 boom rows ("43 Hz · length"; marked ones in the accent colour), the clusters and gaps lines;
       - a loudness row per listener ("Left ear · 112 dB");
       - the verdict title and lines.
    5. "Tips": a row per tip with Show and Add. Add is hidden when `add` is empty.
    6. The `ESTIMATES` line, dim and wrapped.
  - Walls off: only "Turn on Walls to work out the room's acoustics" and a "Turn on walls" button, which runs `store.set_setting("environment.room.enabled", true)`.
  - With `has_kit` false, the loudness, verdict and tips rows show `NO_KIT`.
  - Fields use `ParamField` bound to `store.set_setting`. A touch build gets touch-sized rows and buttons.
- **Produces `RightPanel extends VBoxContainer`:**
  - `signal page_changed(id: String)`
  - `func setup(pages: Dictionary) -> void` (`{"edit": PropertiesPanel, "room": RoomPanel}`), `func show_page(id: String) -> void` and `func current() -> String`
  - A row of two toggle buttons, "Edit" and "Room", above the page.
- **`main`:**
  - `properties` and `room_panel` go into a `RightPanel` in the desktop layout.
  - `var room_result: Dictionary`.
  - `func room_shown() -> bool`: the desktop right panel's current page is "room", or the touch shell's current tab is "room".
  - `func refresh_room() -> void`: while the walls are on and `room_shown()`, it computes `RoomAnalysis.compute(store.doc, kit_view.latest_world())`, then calls `room_panel.show_results` and `room_view.show_spots`. Otherwise it clears the spots.
  - It is called from `_on_store_changed` and on page or tab changes.
  - `show_spot_requested(i)` → `camera_rig.look_at_spot` for tip i's spot (2.5 m, or 0.8 × the room's size along the normal if smaller) and `room_view.highlight_spot`.
  - `add_requested(spec)` → `store.add_items([spec], {}, false)`, selecting the new piece. A refusal shows its reason as a toast.
- **`Toolbar`:**
  - `var walls_btn: Button`: a toggle "Walls", with the tooltip "Walls round the kit, and the room's acoustics".
  - `floor_btn.text` is "Practice room" with walls on, and "Floor" off.
  - `refresh` sets both.
- **Touch:**
  - `LayoutRules.PHONE_TABS` and `TABLET_TABS` gain `{"id": "room", "label": "Room"}` after "tools".
  - `TouchShell.PAGES["room"] = "room_tab"` and `RIGHT_PAGES` gains "room".
  - `setup` passes `app.room_panel` as "room_tab", with a `TouchScroll`.
  - The `KitTab` toggles include `walls_btn` after `stage_btn`.

- [ ] **Step 1: Write the failing tests** in `test_room_panel.gd`:
  - `test_walls_off_says_how_to_turn_them_on`: with walls off, the only label's text is exactly "Turn on Walls to work out the room's acoustics". Pressing "Turn on walls" makes the doc's room enabled true.
  - `test_rows_come_in_the_spec_order`: with walls on, the section titles read Room, Materials, How hard you play, Results, Tips, in order. The last label is exactly `ESTIMATES`.
  - `test_practice_only_and_stage_only_rows`: practice has "From back wall" and "From left wall" and no "Audience". Stage has "Audience" and neither "From" field.
  - `test_materials_offer_the_right_lists`: the Floor choice's values are the floor ids; the Ceiling's include acoustic_tiles; no wall choice does.
  - `test_no_kit_rows_say_add_pieces`: walls on with an empty doc shows the ringing rows, and the loudness row reads `NO_KIT`.
  - `test_tip_show_and_add_emit`: pressing tip 0's Show emits `show_spot_requested(0)`, and Add emits `add_requested` with tip 0's spec.
  - `test_typing_keeps_focus`: changing the Length value refreshes values without rebuilding, so the same field node stays.
  - `test_right_panel_edit_room_row`: `show_page("room")` shows the room panel, hides the properties and emits `page_changed("room")`.
  - `test_floor_button_reads_practice_room_with_walls`: `Toolbar.refresh` with walls on gives `floor_btn.text == "Practice room"`; off gives "Floor".
  - In `test_touch_shell.gd`:
    - `test_phone_has_a_room_tab`: the PHONE_TABS ids are `["parts", "edit", "kit", "tools", "room"]`, and `open_tab("room")` shows the RoomPanel.
    - `test_tablet_right_tabs_include_room`.
  - Update every existing tab-list assertion for the new tab. The six-label width test stays as it is.

- [ ] **Step 2: Run them and see them fail**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_panel`, then `GODOT=/opt/godot/godot tools/test.sh touch_shell`
  Expected: FAILED.

- [ ] **Step 3: Implement** `RoomPanel`, `RightPanel`, the toolbar toggle, the touch tabs and `main`'s wiring.

- [ ] **Step 4: Run them and the whole suite**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_panel`, `GODOT=/opt/godot/godot tools/test.sh touch`, then `GODOT=/opt/godot/godot tools/test.sh`
  Expected: ALL TESTS PASSED each time.

- [ ] **Step 5: Commit**

  ```bash
  git commit -m "Add the Room tab with results, tips and the walls switch" -- src tests/unit
  ```
  (Run `git add` on the new files first.)

### Task 8: Placing and dragging room pieces

**Files:**
- Modify: `src/core/plan_add.gd`, `src/core/drop_plan.gd`, `src/main.gd`, `src/scene/interaction.gd`, `src/ui/properties_panel.gd`
- Test: `tests/unit/test_room_placing.gd`

**Interfaces:**
- Consumes: `RoomGeometry.ray_hit`/`nearest_corner`, `RoomPieces`, `RoomAnalysis.compute` tips, and `KitStore.set_placement` (Tasks 2–5).
- **`PlanAdd.plan(doc, type_id, selected_id, at, clamp_type := "multi_clamp", route := "", room_hit: Dictionary = {}) -> Dictionary`:**
  - Room types return `{"specs": [{"ref": "r0", "type", "params", "placement"}], "updates": {}}`.
  - With walls off they return `{"error": "Turn on Walls to add room pieces."}`.
  - With every corner taken, a trap returns `{"error": "Every corner already has a bass trap."}`.
- **`PlanAdd.room_placement(doc: Dictionary, type_id: String, room_hit: Dictionary) -> Dictionary`:**
  - With a hit: a panel goes on the hit surface, its centre at the hit through `RoomRules.clamp_panel`. Its type follows the surface: a wall panel dropped on the ceiling becomes a ceiling panel. A trap goes to the corner nearest the hit.
  - Without a hit: the catalog-click rule in "Calls made in this plan".
  - It returns `{"type", "placement"}` or `{"error"}`.
- **`DropPlan.compute(store, type_id, target_id, at, route := "", room_hit: Dictionary = {})` and `clear_routes`:** pass `room_hit` on. Room types ignore `target_id`.
- **`main.drop_spot(at)`:** adds `"room": RoomGeometry.ray_hit(env, ray origin, ray direction)` while walls are on. `preview_drop`, `drop_part` and `_drop_planned` pass it on, and the preview key includes it. `add_part` passes `{}`.
- **`Interaction`:**
  - A new mode `ROOM`. `_start_item_drag` enters it for room pieces.
  - Each motion calls `static func room_drag_placement(env: Dictionary, it: Dictionary, hit: Dictionary) -> Dictionary`:
    - panels: walls and the ceiling, the centre at the hit through `RoomRules.clamp_panel`;
    - traps: the nearest corner.
  - The placement is applied with `store.set_placement` inside the gesture. A refused one keeps the last good place, as a floor drag does. `cancel_drag` restores it.
- **`PropertiesPanel`, room pieces:**
  - "Position", for a surface placement:
    - "On": Front wall, Back wall, Left wall, Right wall or Ceiling, keeping u and v clamped;
    - "Across", in cm, 0 to the surface's u size;
    - "Height" on walls, or "From front wall" on the ceiling, in cm.
  - For a corner placement, "Corner": Back left, Back right, Front left or Front right.
  - All of them go through `store.set_placement` and are locked when the piece is.

- [ ] **Step 1: Write the failing tests** in `test_room_placing.gd`:
  - `test_catalog_add_puts_a_panel_on_a_suggested_spot`: a practice room with the Rock kit. `PlanAdd.plan(doc, "wall_panel", "", Vector2.ZERO)` places the panel at the first wall-panel tip's spot.
  - `test_catalog_add_without_tips_uses_the_front_wall`: a well-damped room places it on "front" at u = width / 2, v 1.5.
  - `test_drop_on_a_wall_and_on_the_ceiling`:
    - A `room_hit` on left (u 1.0, v 1.4) gives a wall_panel there.
    - A wall_panel with a ceiling hit gives a spec of type "ceiling_panel".
  - `test_trap_drop_snaps_to_the_nearest_corner`: a hit on the right wall near the front gives "front_right".
  - `test_every_corner_taken`: with four traps, a fifth gives "Every corner already has a bass trap.".
  - `test_drag_moves_a_panel_across_walls_and_onto_the_ceiling`: `room_drag_placement` with hits on back, then right, then ceiling gives those surfaces, each clamped. `set_placement` with the ceiling one turns the wall_panel into a ceiling_panel. One undo of the gesture restores it.
  - `test_preview_turns_red_into_a_piece`: `DropPlan.compute` for a wall panel whose spot overlaps the Rock kit's ride cymbal (with the cymbal moved near the right wall) gives a non-empty `reason`.
  - `test_properties_show_room_positions`: selecting a panel shows the "On", "Across" and "Height" fields. Changing "On" to Ceiling makes its type ceiling_panel. A trap shows "Corner".

- [ ] **Step 2: Run them and see them fail**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_placing`
  Expected: FAILED.

- [ ] **Step 3: Implement** the planning, the drop hit, the drag mode and the properties fields.

- [ ] **Step 4: Run them and the whole suite**

  Run: `GODOT=/opt/godot/godot tools/test.sh room_placing`, then `GODOT=/opt/godot/godot tools/test.sh`
  Expected: ALL TESTS PASSED each time.

- [ ] **Step 5: Commit**

  ```bash
  git commit -m "Place, drop and drag room pieces on walls, ceiling and corners" -- src tests/unit
  ```

### Task 9: Whole-app checks, pictures and README

**Files:**
- Modify: `tests/smoke/smoke_runner.gd`, `tests/smoke/touch_smoke.gd`, `tools/shot.sh` (usage line for `--walls`), `README.md`

**Interfaces:**
- Consumes everything above.

- [ ] **Step 1: Add the smoke sections.** Add `_room(main)` to `smoke_runner.gd` after `_world`, and a matching phone-layout section to `touch_smoke.gd`. Each:
  1. turns the walls on with the toolbar's Walls button;
  2. opens the Room tab (`RightPanel.show_page("room")` on desktop, `open_tab("room")` on touch);
  3. checks `room_result.ringing.mid` is shown;
  4. presses tip 0's Add and checks the item count grew by one and the mid ringing dropped;
  5. undoes, and checks both are back;
  6. presses Stage, and checks the verdict title is one of the three stage verdicts;
  7. turns the walls off, and checks:
     - no `RoomView` surface is visible;
     - `StageView`'s floor is back at y = 0;
     - the item count equals the count before step 1;
     - the catalog's Room section is hidden.

- [ ] **Step 2: Run the smoke run**

  Run: `GODOT=/opt/godot/godot tools/smoke.sh` (in the background, about 10 minutes)
  Expected: it ends "SMOKE OK", with every existing section unchanged.

- [ ] **Step 3: Take the pictures and check them by eye**

  Run:
  - `tools/shot.sh build/shots/room-practice.png --kit="Rock 5-piece" --walls=tips --view=front`
  - `tools/shot.sh build/shots/room-stage.png --kit="Rock 5-piece" --walls=tips --stage --view=front`
  - `tools/shot.sh --touch-layouts --walls=tips --tab=room`

  Expected:
  - The practice room shows the faded front wall, the other walls, the floor grid and the two tip panels.
  - The stage shows the hall round the stage, with its panels.
  - The phone pictures show the Room tab's rows.
  - Nothing is clipped, and every touch target is at least 48 dp.

  Put the pictures where the README's earlier pictures live.

- [ ] **Step 4: README.** Add a "Room acoustics" section:
  - the Walls switch;
  - Practice room or Stage;
  - the Room tab's results and tips;
  - the three dampeners;
  - the estimates line;
  - the `--walls` argument in the screenshot usage.

- [ ] **Step 5: Run the whole suite once more**

  Run: `GODOT=/opt/godot/godot tools/test.sh`
  Expected: ALL TESTS PASSED.

- [ ] **Step 6: Commit**

  ```bash
  git commit -m "Room acoustics: smoke runs, pictures and README" -- src/main.gd tests/smoke tools/shot.sh README.md docs
  ```
  (Run `git add` on the new picture files first.)
