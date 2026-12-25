# Stage Build, Part 1: The Stage Itself — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A third setting, Outdoor, beside Floor and Stage, with its own ground, sky, Day / Night and outdoor sound. The stage is built from real decks, either Built for you from sliders or Deck by deck, with a riser of decks, stairs, a loading ramp and dock, PA wings, box truss, towers, chain hoists, a roof canopy and scrim walls. Everything in the app stands pieces on the decks.

**Architecture:**
- **Settings.** `Setting` (`src/core/setting.gd`) answers "is there a stage", "is it outdoors", "are there walls" and "is the sound worked out". Each stage setting keeps its own stage settings dict and its own stage pieces in `room.saved`, the way each keeps its room today.
- **Stage pieces are part types** in `src/catalog/stage/`, in a new "stage" category. They stand on the ground (`PartType.on_ground`): their transform's y is 0 and their own height settings say how tall they are.
- **Pure logic, no nodes,** in `src/stage/`, so it tests headless:
  - `StageDecks`: sizes, grid, snapping;
  - `StageLayout`: what Built for you lays out;
  - `StageRules`: what happens after a setting changes and after every change (`sync`), plus refusals;
  - `StageSnap`: edge snapping;
  - `StageSurface`: the tops pieces stand on;
  - `StageChecks`: the level and off-edge warnings.
- **The surface is in the doc.** `StageRules.sync(doc)` writes `environment.surface`, a list of top rectangles. So `KitWorld.surface_height(env, x, z)` and every function that takes only `env` (hall bounds, panel clamps) keep their signatures and read the decks. Files never store it; it is worked out again on load.
- **Built for you pieces carry `"built"`** on the item: `"stage"`, `"riser"` or `"canopy"`. `StageRules` lays them out again from the settings, reusing their ids.
- **Outdoor sound** is `OutdoorSound` (`src/acoustics/outdoor_sound.gd`): free field plus image sources. `RoomAnalysis.analyze` hands over to it outdoors.
- **Kit file version 5.**

**Tech Stack:** Godot 4.8, GDScript (tabs), the repo's test runner (`tools/test.sh`), smoke run (`tools/smoke.sh`) and screenshot tool (`tools/shot.sh`).

**Spec:** `docs/superpowers/specs/2026-12-24-stage-build-design.md` (approved). Read all of it; this plan argues from it. Part 2 (the lights, the light stand, the lighting console, looks, the Lights page, Light the stage, the load check) is **not** in this plan. Leave today's three plain spotlights in place.

## Global Constraints

- **No brand or model names, and no logos,** anywhere in the app or its copy.
- **Settings** (`environment.mode`): `"floor"`, `"stage"`, `"outdoor"`. The labels are "Floor" ("Practice room" while the walls are on), "Stage" and "Outdoor".
- **New kit settings** (`KitStore._SETTINGS`), with their exact labels:

  | path | values (start) | label |
  |---|---|---|
  | `environment.deck_set` | `"metric"` "Metric, 2 × 1 m" / `"imperial"` "Imperial, 4 × 8 ft" (from units: `"in"` → imperial, `"cm"` → metric) | "Deck set" |
  | `environment.stage.build` | `"auto"` "Built for you" / `"decks"` "Deck by deck" (`"auto"`) | "Build" |
  | `environment.stage.top` | `"phenolic"` "Phenolic hexa" / `"black"` "Black paint" / `"carpet"` "Carpet" (outdoors `"phenolic"`, else `"black"`) | "Deck top" |
  | `environment.stage.stairs` | bool (true) | "Stairs" |
  | `environment.stage.ramp` | bool (false) | "Loading ramp" |
  | `environment.stage.wings` | bool (false) | "PA wings" |
  | `environment.stage.canopy` | bool (false), outdoors only | "Roof canopy" |
  | `environment.stage.skirt` | bool (indoors true, outdoors false) | "Skirt" |
  | `environment.outdoor.time` | `"night"` "Night" / `"day"` "Day" (`"night"`) | "Time of day" |
  | `environment.outdoor.crowd` | 5–150 m (30) | "Crowd reaches" |

  `environment.stage.kept` (an item list, the custom layout put aside) is not a setting path.
- **The grid** is 1.0 m for metric and 1.2192 m (4 ft) for imperial. Stage width and depth, and riser width and depth, snap to the nearest multiple within their limits:
  - stage width: metric 2–20 m, imperial 8–64 ft;
  - stage depth: metric 2–15 m, imperial 8–48 ft;
  - riser width and depth: metric 1–4 m, imperial 4–12 ft;
  - stage height is 0.2–2.0 m (the design's limit), not snapped.

  A first visit's stage is 8 × 6 m (metric) or 24 × 20 ft (imperial), 0.6 m high. The riser starts at 2 × 2 m or 8 × 8 ft.
- **Deck sizes.** The size id, then metres along X × along Z with no turn, then the label:

  | metric | imperial |
  |---|---|
  | `"2x1"` 2.0 × 1.0, "2 × 1 m" | `"8x4"` 2.4384 × 1.2192, "8 × 4 ft" |
  | `"1x1"` 1.0 × 1.0, "1 × 1 m" | `"4x4"` 1.2192 × 1.2192, "4 × 4 ft" |
  | `"2x0.5"` 2.0 × 0.5, "2 × 0.5 m" | `"8x2"` 2.4384 × 0.6096, "8 × 2 ft" |
  | `"1x0.5"` 1.0 × 0.5, "1 × 0.5 m" | `"4x2"` 1.2192 × 0.6096, "4 × 2 ft" |

  The full deck is `2x1` / `8x4`; the square fill is `1x1` / `4x4`.
- **Category.** `PartRegistry.CATEGORY_ORDER` is `["drums", "cymbals", "hardware", "percussion", "electronic", "sound", "stage", "room"]`. The label is "Stage". Subcategories, in order: "Decks", "Steps & ramps", "Truss & rigging", "Canopy & scrim". The Stage section shows only on Stage and Outdoor.
- **Stage pieces.** All are category `"stage"` and `in_footprint = false`. Every floor-placed one is `on_ground`; the hoist and the scrim mount. Lengths are in m (`ParamDef` unit `"m"`). Every number is written as min–max (start).

  | id | Name | Subcategory | Settings |
  |---|---|---|---|
  | `stage_deck` | Stage deck | Decks | size (8 above), height 0.2–2.8 (0.6; a riser deck's top can reach the highest stage plus the highest riser), top, base (hidden, 0–2, 0) |
  | `pa_wing` | PA wing | Decks | width 1–4 (2), depth 1–4 (2), height 0.2–2.0 (0.6), top |
  | `loading_dock` | Loading dock | Decks | width 2–4 (2.4), depth 1–3 (2.0), height 0.9–1.6 (1.2) |
  | `stage_stairs` | Stage stairs | Steps & ramps | width 1.0–2.0 (1.0), height 0.2–2.0 (0.6), handrails bool (true) |
  | `loading_ramp` | Loading ramp | Steps & ramps | width 1.0–2.0 (1.2), height 0.2–2.0 (0.6) |
  | `box_truss` | Box truss | Truss & rigging | length `"0.5"` / `"1"` / `"2"` / `"3"` ("0.5 m" … "3 m"; `"2"`), trim 1–15 (5) |
  | `truss_corner` | Truss corner | Truss & rigging | ways `"2"` / `"3"` / `"4"` ("2-way", "3-way", "4-way"; `"2"`), trim 1–15 (5) |
  | `truss_tower` | Truss tower | Truss & rigging | height 2–10 (6), ballast bool (outdoors true), sleeve_block bool (true), sleeve (hidden, 0–10, 0) |
  | `chain_hoist` | Chain hoist | Truss & rigging | rating `"500"` "500 kg" / `"1000"` "1 t" (`"500"`), chain (hidden, 0–30, 0) |
  | `roof_canopy` | Roof canopy | Canopy & scrim | width 4–24 (10), depth 3–18 (8), clear 4–10 (6) |
  | `scrim_wall` | Scrim wall | Canopy & scrim | kind, colour, width 1–24 (6), drop 1–10 (4) |

  - Scrim kind: `"mesh"` "Mesh (windwall)", `"solid"` "Solid (vinyl)", `"drape"` "Drape (heavy cloth)". It starts at `"mesh"`.
  - Scrim colour: `"#141414"` "Black", `"#4a4a4a"` "Dark grey", `"#e6e6e6"` "White", `"#1b2640"` "Navy". It starts at Black.
  - Labels: "Height", "Width", "Depth", "Top", "Size", "Handrails", "Length", "Trim height", "Ways", "Ballast", "Sleeve block", "Rating", "Clear height", "Kind", "Colour", "Drop".
- **Geometry** (m):
  - **Deck:** frame 0.10 deep, so its top is at its height and its frame runs from height − 0.10. The top is 0.021 thick. Legs are 0.05 square, inset 0.04 from each corner, running from base to height − 0.10, with a 0.12 square foot plate. Decks have 4 legs.
    - A leg at least 1.0 long has a cross brace on each long side.
    - A leg over 1.5 long is a scaffold upright (0.048 tube), with braces on all four sides.
    - A leg shorter than 0.02 is left out.
  - **Stairs:** treads = max(1, ceil(height / 0.20) − 1), and rises = treads + 1, each at most 0.20. Each tread is 0.28 deep; the run is treads × 0.28. Handrails are 0.9 above the tread nosings.
  - **Ramp:** run = 4 × height, with side rails 0.10 high.
  - **Dock:** legs as a deck; a 0.6-deep dock plate along its far edge.
  - **Truss:** 0.29 square box. Chords are 0.048 tube, lacing 0.025. It spans y = trim to trim + 0.29.
  - **Tower:** a 0.29 upright on a 0.8 square base plate, with four 1.2 outriggers at 45°. Ballast plates are 0.4 × 0.4 × 0.05, at the outrigger ends. The sleeve block is 0.45 × 0.45 × 0.6.
  - **Hoist:** body 0.25 × 0.40 (tall) × 0.35, sitting on the truss top, with its chain rising `chain` from the body's top.
  - **Canopy:** a 0.29 truss tower inside each corner, and a roof grid of 0.29 truss whose bottom is at clear height (perimeter plus one beam across the middle). The PVC roof is pitched 10° each way to a ridge along X.
  - **Scrim:** 0.01 thick.
- **Built for you places** (W, D = stage width and depth, h = stage height; −Z is the audience; stage left is −X):
  - Decks are laid in rows of the short side (1 m / 4 ft) from the front.
    - Even rows are full decks from the left, plus a square at the right when W / grid is odd.
    - Odd rows are a square at the left, then full decks, plus a square at the right when W / grid is even.
  - **Stairs:** against the left edge, centred at z = D / 4, facing into the stage (local +Z toward +X, `rot_y` 90).
    - If the left PA wing would overlap them, they go on the back edge instead: centred at x = −W / 4, `rot_y` 180.
  - **Ramp:** on the back edge, centred at x = W / 4, `rot_y` 180.
  - **PA wings:** 2 × 2 m at stage height, against the side edges, front edges flush with the stage's: centres (±(W/2 + 1), −D/2 + 1).
  - **Canopy:** covers "the stage" and "the PA wing" tops plus 0.6 on every side, centred on them, clear height 6. Three mesh, black scrims hang on its back and side walls.
  - **Riser decks:** laid the same way over the riser's rectangle, all with one height, riser base + riser height (top "carpet").
- **Accessible pieces' local frame:** for stairs, ramp and dock, the end that meets the deck is the local +Z edge, and the run goes toward −Z.
- **Exact copy** (verbatim; `{…}` is filled in):
  - Kit tab: "Start again from the sliders". For a selected built deck: "This deck is built for you from these settings. To move one deck, choose Deck by deck."
  - Catalog tooltip, for Decks and Steps & ramps entries in Built for you: "Choose Deck by deck on the Kit tab to place these by hand."
  - Deck description: "Aluminium frame with a 21 mm birch top. Rated 750 kg/m²."
  - Refusals:
    - "Decks can't overlap."
    - "Choose Deck by deck on the Kit tab to move a single deck."
    - "The riser is built from its settings on the Kit tab."
    - "The truss would go through the ceiling."
    - "The truss would go through the roof."
    - "The truss would go through the stage."
    - "A truss tower stands on the ground, not on the stage."
    - "Outdoors a chain hoist hangs from the roof canopy's grid."
    - "The roof canopy is for the Outdoor setting."
  - Warnings: "{Subject}'s legs stand on two levels." and "{Subject} is half off {top name}." Top names are "the stage", "the riser", "the PA wing" and "the loading dock". The subject is named the way KitWarnings' other warnings name a piece: "The floor tom".
  - Room page outdoors:
    - "Outdoors: no walls to ring or boom"
    - "What the stage bounces back"
    - "The roof: +{n} dB at your ears"
    - "The back wall ({kind}): +{n} dB at your ears", where kind is "mesh", "solid" or "drape"
    - "Open air: nothing bounces back."
    - Tip: "The solid back wall adds {n} dB at your ears. A drape or mesh back wall sends less back.", with a "Fix" button
    - The existing note "Estimates from standard formulas, not a measurement."
  - Parts list labels:
    - "Stage deck, {size label}, {phenolic hexa | black paint | carpet} top"
    - "Deck leg, {len}" or "Scaffold upright, {len}"; "Cross brace, {len}"
    - "Stage stairs, {n} steps, {w} wide" ("1 step")
    - "Loading ramp, {run} long, {w} wide"
    - "Loading dock, {w} × {d}, {h} high"
    - "PA wing, {w} × {d}, {h} high"
    - "Box truss, {length label}"; "Truss corner, {n}-way"
    - "Truss tower, {h}"; "Outrigger"; "Ballast plate"
    - "Chain hoist, {500 kg | 1 t}"; "Hoist chain, {len}", the chain rounded up to the next whole metre
    - "Roof canopy, {w} × {d}"
    - "Scrim wall, {w} × {drop}, {mesh | solid | drape}"

    Lengths use `Units.format_short`, and legs are rounded up to the next 5 cm first.
- **Outdoor sound numbers:**
  - The direct level is PLAYING_DB − 20·log10(max(d, 1)).
  - The share of sound each surface sends back:

    | surface | share |
    |---|---|
    | roof | 0.90 |
    | mesh | 0.15 |
    | solid | 0.95 |
    | drape | 0.35 |

  - The roof plane is at clear height + 0.29.
  - Listeners:
    - the ears are `RoomModel.ears`;
    - "Front row" stands 1.0 in front of the front edge, at height `RoomModel.STANDING_EARS`;
    - "Back row" stands Crowd reaches in front of the front edge;
    - "Middle" is halfway between them.
  - The verdict is "Mics needed" when the back row is under `RoomAnalysis.LIVE_DB`, else "Loud enough on its own". It adds the line "Wear hearing protection" when the ears are at or over `PROTECTION_DB`.
  - The tip appears at 3 dB or more added by a solid back wall.
- **Speed budgets** are at reference speed (`KitStats.timed`), the best of up to 7 runs:
  - `StageRules.sync` on the largest stage: 3 ms or less;
  - one stage-slider step there: 150 ms or less;
  - a kit-piece drag step on it: 18 ms or less;
  - switching Floor ↔ Outdoor with the largest stage, canopy, wings, 12 truss pieces, 6 hoists and the miked Metal kit, in High detail: 3000 ms or less;
  - for phones, every stage piece's model draws in at most 4 mesh surfaces in Normal and in High.
- **Checks:**
  - Tests: `GODOT=/opt/godot/godot tools/test.sh [filter]` ends "ALL TESTS PASSED (n)". The only warning allowed is "Nodes with non-equal opposite anchors will have their size overridden after _ready()".
  - Smoke run: `GODOT=/opt/godot/godot tools/smoke.sh` ends "SMOKE OK".
- **Commits:** commit by path (`git add -- <paths> && git commit -m "..." -- <paths>`), including the `.gd.uid` files Godot makes. Messages end with your harness's Co-Authored-By line and `Claude-Session: https://claude.ai/code/session_01MTu58tPireLiEUGFAhAtYm`. No model names anywhere else.
- **Existing tests** that assume a new kit's 8 × 6 m stage set `environment.deck_set` to `"metric"` before they switch to a stage. Each task's report lists the tests it changed and why. Never skip, disable or weaken a test.

## Review Focus

1. **A round trip through all three settings.** Do Stage (custom decks, truss, kit on the riser), then Outdoor (canopy), then Floor, then back to Stage, then Outdoor. Nothing is lost or duplicated, every id is unique, and the kit lands at the right height each time. Test: `test_round_trip_through_all_three_settings_loses_nothing` (Task 6).
2. **Undo and redo across a stage re-lay.** Change a slider, move a drum, then undo twice and redo once. `environment.surface` always matches the items: no floating or sunken pieces. Test: `test_undo_keeps_the_surface_in_step` (Task 4).
3. **A hand-edited version 5 file.** It has a deck with an unknown size, a `"built"` mark on a drum, a stale `"surface"`, and an off-grid stage width. It opens cleaned: the deck gets its set's full size, the drum loses the mark, the surface is worked out again and the width snaps. Test: `test_hand_edited_file_is_cleaned` (Task 4).
4. **Shrinking the stage under the kit.** The kit is at the back right of a 10 m stage, then the width goes to 4 m. The kit stands on the ground, pieces straddling the new edge warn "half off", mic cables re-route, and nothing errors. Test: `test_shrinking_the_stage_under_the_kit` (Task 12).
5. **A deck dragged past the hall's wall.** Deck by deck, with the walls on: the hall grows to fit, keeping its audience floor, and the wall panels stay on their walls. Test: `test_hall_grows_when_a_deck_goes_past_its_wall` (Task 11).

---

### Task 1: Three settings

**Files:**
- Create: `src/core/setting.gd`, `src/stage/stage_rules.gd` (defaults and cleaning only in this task), `tests/unit/test_setting.gd`
- Modify: `src/core/kit_doc.gd` (VERSION 5, new_doc), `src/core/kit_store.gd` (`_SETTINGS`, `set_setting` and `with_changes` pass the old value), `src/core/room_rules.gd` (MODES, defaults, `after_setting`, `switch_room`, `clean_saved`), `src/acoustics/room_geometry.gd` (`enabled`), `src/core/kit_file.gd` (version 5 and `MIGRATIONS[4]`), `tests/unit/test_room_rules.gd`, `tests/unit/test_kit_file.gd`

**Interfaces:**
- Produces:
  - `Setting.MODES := ["floor", "stage", "outdoor"]`
  - `Setting.has_stage(env: Dictionary) -> bool`: stage or outdoor
  - `Setting.is_outdoor(env: Dictionary) -> bool`
  - `Setting.walls(env: Dictionary) -> bool`: `room.enabled` and not outdoor
  - `Setting.sound(env: Dictionary) -> bool`: outdoor, or walls
  - `Setting.is_stage_type(type_id: String) -> bool`: the type's category is `"stage"`
  - `Setting.setting_pieces(doc: Dictionary) -> Dictionary`: id → true for room pieces in `items`, stage-type pieces, and everything mounted on a stage piece, at any depth
  - `RoomGeometry.enabled(env)` now returns `Setting.walls(env)`.
  - `RoomRules.after_setting(doc: Dictionary, path: String, before: Variant = null) -> void`
  - `RoomRules.switch_room(doc: Dictionary, from: String, to: String) -> void`
  - `RoomRules.defaults("outdoor")` is HALL (unused outdoors, but always a valid room).
  - `StageRules.defaults(mode: String, deck_set: String) -> Dictionary`: `{"width", "depth", "height": 0.6, "build": "auto", "top", "stairs": true, "ramp": false, "wings": false, "canopy": false, "skirt", "kept": []}` with the Global Constraints values
  - `StageRules.clean(raw: Variant, mode: String, deck_set: String) -> Dictionary`: a file's stage dict made safe, with defaults for anything missing or bad
- The new doc's environment is `{"mode": "floor", "deck_set": "imperial", "stage": StageRules.defaults("stage", "imperial"), "outdoor": {"time": "night", "crowd": 30.0}, "riser": {... "width": 2.4384, "depth": 2.4384 ...}, "room": ...}`.
- `room.saved[setting]` gains `"stage"` for the stage settings. `"pieces"` now holds that setting's stage pieces, in item order, as well as its room pieces.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_setting.gd`

```gdscript
func test_new_kit_has_a_deck_set_and_an_outdoor_dict() -> void:
	var env: Dictionary = KitDoc.new_doc()["environment"]
	assert_eq(env["deck_set"], "imperial")
	assert_eq(env["stage"], StageRules.defaults("stage", "imperial"))
	assert_near(env["stage"]["width"], 7.3152); assert_near(env["stage"]["depth"], 6.096)
	assert_eq(env["stage"]["top"], "black"); assert_true(env["stage"]["skirt"])
	assert_eq(env["outdoor"], {"time": "night", "crowd": 30.0})

func test_outdoor_defaults() -> void:
	var d := StageRules.defaults("outdoor", "metric")
	assert_eq([d["width"], d["depth"], d["height"], d["top"], d["skirt"]], [8.0, 6.0, 0.6, "phenolic", false])

func test_setting_helpers() -> void:
	# has_stage: floor false, stage true, outdoor true.
	# walls: false outdoors even with room.enabled; true on stage with it.
	# sound: true outdoors with room.enabled false.

func test_each_stage_setting_keeps_its_own_stage() -> void:
	# metric store; mode stage; set environment.stage.height 1.0 and environment.stage.ramp true
	# mode outdoor: height 0.6, ramp false, top "phenolic" (first visit)
	# set outdoor height 1.2; mode floor; mode stage: height 1.0, ramp true
	# mode outdoor: height 1.2

func test_the_kit_comes_with_you() -> void:
	# a snare drum added on Stage is still in items after switching to Outdoor and to Floor

func test_walls_never_show_outdoors() -> void:
	# stage, walls on, add a wall panel; mode outdoor: no room piece in items,
	# RoomGeometry.enabled(env) false; mode stage: the panel is back where it was
```

Also add these to `tests/unit/test_kit_file.gd`:
- `test_v4_file_opens_as_v5_rounding_sizes_up`:
  - A version 4 JSON with units `"cm"`, mode `"stage"`, stage 7.5 × 5.5 × 0.6 and riser 2.4 × 2.4 opens as version 5 with deck_set `"metric"`, stage 8.0 × 6.0, riser 3.0 × 3.0 and build `"auto"`.
  - The same with units `"in"` gives imperial, stage width 8.5344 (28 ft) and riser 2.4384.
- `test_v4_floor_kit_keeps_its_stage_for_the_stage_setting`: version 4, mode floor, stage 10 × 6. After parsing, `room.saved.stage.stage.width` is 10.0 (metric) and `env.stage` is the same dict.
- `test_v5_round_trip`: deck_set, every stage key, `outdoor`, `saved.outdoor.stage` and an item's `"built"` survive serialize then parse.

- [ ] **Step 2: Run them to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_setting` and `... tools/test.sh test_kit_file`
Expected: FAIL. `Setting` and `StageRules` are not defined.

- [ ] **Step 3: Implement**

Create `Setting` and `StageRules.defaults` / `clean`, and extend `_SETTINGS` with the Global Constraints paths. Then:
- **`switch_room(doc, from, to)`:**
  - It saves into `saved[from]`: OWN, `"pieces"` (= `Setting.setting_pieces` in item order, then the hidden room pieces), and `"stage"` (a copy of `env.stage`) when `from` is a stage setting.
  - It restores `saved[to]`, or `RoomRules.defaults(to)`. A stage setting also gets its `"stage"`, or `StageRules.defaults(to, env.deck_set)`; Floor leaves `env.stage` as it is.
  - Restored room pieces go to `hidden_pieces`, then `place_pieces`. Restored stage pieces go straight into `items`.
- **`after_setting`** calls `switch_room(doc, before, env.mode)` for `environment.mode`.
- **`clean_saved`** walks all three MODES, and reads `"stage"` with `StageRules.clean`.
- **`KitFile`:**
  - `MIGRATIONS[4]` sets `environment.deck_set` from units. It rounds the stage's and the riser's width and depth up to the grid (ceil, within limits). For a floor kit it copies `environment.stage` into `room.saved.stage.stage`.
  - Parse reads the new setting paths, `environment.stage.kept` and `saved.<s>.stage.kept` (cleaned as items are), and an item's `"built"` when it is `"stage"`, `"riser"` or `"canopy"` on a stage type.
- Replace `RoomGeometry.enabled`'s body with `Setting.walls(env)`.

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED. Fix existing tests only where the spec changed what they assert (the 8 × 6 rule above), and list them in the report.

- [ ] **Step 5: Commit** "Three settings: Floor, Stage and Outdoor, each keeping its own stage"

---

### Task 2: The Stage category and the deck

**Files:**
- Create: `src/stage/stage_decks.gd`, `src/catalog/stage/stage_common.gd`, `src/catalog/stage/stage_deck.gd`, `tests/unit/test_stage_deck.gd`
- Modify:
  - `src/core/part_type.gd` (`on_ground`, `parts_extras`, `defaults_in`)
  - `src/core/part_registry.gd` (CATEGORY_ORDER)
  - `src/core/kit_world.gd` (`_resolve`: on_ground floor items at y 0)
  - `src/planning/parts_list.gd` (extras; "stage": "Stage")
  - `src/ui/catalog_panel.gd` (CATEGORY_NAMES; `set_stage_shown(on)`)
  - `src/catalog/catalog.gd`
  - `src/geometry/pbr.gd` (surface kinds `"phenolic"` and `"black_paint"`)
  - `src/main.gd` (catalog adds use `defaults_in(store.doc)`; `set_stage_shown(Setting.has_stage(env))` wherever `set_room_shown` is called)

**Interfaces:**
- Consumes: `Setting.has_stage`, `Setting.setting_pieces` (Task 1).
- Produces:
  - `PartType.on_ground: bool = false`
  - `PartType.parts_extras(p: Dictionary, display: String) -> PackedStringArray`: by default empty
  - `PartType.defaults_in(doc: Dictionary) -> Dictionary`: by default `defaults()`
  - `StageDecks.GRID := {"metric": 1.0, "imperial": 1.2192}`
  - `StageDecks.SIZES`: size id → `{"size": Vector2, "label": String, "set": String}`
  - `StageDecks.full(deck_set: String) -> String` and `StageDecks.square(deck_set: String) -> String`
  - `StageDecks.size_of(size_id: String) -> Vector2`
  - `StageDecks.footprint(x: float, z: float, rot_y: float, size: Vector2) -> Rect2`: XZ, with rot_y rounded to the nearest 90°
  - `StageDecks.snap(metres: float, deck_set: String, lo: float, hi: float) -> float`: the nearest grid multiple inside [ceil(lo/g)·g, floor(hi/g)·g]
  - `StageDecks.snap_up(...)`: the same, rounding up
  - `StageDecks.THICKNESS := 0.10`
  - `StageDecks.leg_rows(height: float, base: float, size: Vector2, display: String) -> PackedStringArray`: the leg and brace labels, shared by the deck, PA wing and dock
  - `StageDeck` (`stage_deck`):
    - `background = true`, `on_ground = true`;
    - `defaults_in(doc)` gives the size `StageDecks.full(env.deck_set)`, the top `env.stage.top` and the height `env.stage.height`.
- Move `MIGRATIONS[4]`'s rounding onto `StageDecks.snap_up` here.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_stage_deck.gd`

```gdscript
func test_deck_sizes_are_true_to_scale() -> void:
	assert_eq(StageDecks.size_of("2x1"), Vector2(2.0, 1.0))
	assert_vec_near(Vector3(StageDecks.size_of("8x4").x, 0, StageDecks.size_of("8x4").y), Vector3(2.4384, 0, 1.2192))
	assert_eq(StageDecks.full("metric"), "2x1"); assert_eq(StageDecks.square("imperial"), "4x4")

func test_deck_top_stands_at_its_height() -> void:
	# build stage_deck {size "2x1", height 0.6, base 0}; ModelShapes/AABB of the model:
	# top y 0.6 ±0.002, bottom y 0.0 ±0.002, x span 2.0 ±0.002, z span 1.0 ±0.002

func test_legs_reach_down_to_the_base() -> void:
	# height 1.0, base 0.6 -> lowest point 0.6 ±0.002

func test_footprint_turns_in_quarter_steps() -> void:
	assert_eq(StageDecks.footprint(1.0, 0.0, 90.0, Vector2(2, 1)), Rect2(0.5, -1.0, 1.0, 2.0))
	assert_eq(StageDecks.footprint(1.0, 0.0, 80.0, Vector2(2, 1)), Rect2(0.5, -1.0, 1.0, 2.0))

func test_snap_keeps_sizes_on_the_grid() -> void:
	assert_near(StageDecks.snap(7.4, "metric", 2, 20), 7.0); assert_near(StageDecks.snap(7.6, "metric", 2, 20), 8.0)
	assert_near(StageDecks.snap(7.0, "imperial", 2, 20), 7.3152); assert_near(StageDecks.snap(1.0, "imperial", 2, 20), 2.4384)
	assert_near(StageDecks.snap_up(7.5, "metric", 2, 20), 8.0)

func test_parts_rows_count_legs_and_braces() -> void:
	# metric cm kit with one deck {2x1, height 1.2, base 0, top "black"}:
	# rows have "Stage deck, 2 × 1 m, black paint top" x1, "Deck leg, " + Units.format_short(1.10, "cm") x4,
	# "Cross brace, " + Units.format_short(2.0, "cm") x2. Height 1.7: "Scaffold upright, ..." x4 and braces x4
	# (two of 2.0, two of 1.0). Height 0.1 on base 0: no leg rows.

func test_stage_is_a_category() -> void:
	assert_eq(PartRegistry.CATEGORY_ORDER, ["drums", "cymbals", "hardware", "percussion", "electronic", "sound", "stage", "room"])
	assert_eq(PartsList.CATEGORY_NAMES["stage"], "Stage")

func test_a_deck_from_the_catalog_takes_the_kit_set() -> void:
	# metric doc: defaults_in size "2x1"; imperial "8x4"; top follows env.stage.top; height env.stage.height

func test_ground_pieces_stand_at_zero() -> void:
	# floor mode with the riser on at (0, 0); a deck at (0, 0): world y 0.0

func test_decks_go_with_their_setting() -> void:
	# a deck added on Stage: gone on Outdoor, back on Stage with the same id and placement
```

Also: the catalog panel's Stage section is hidden on Floor and shown on Stage and Outdoor. Add that test next to the panel's room-section test.

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_stage_deck`
Expected: FAIL. `StageDecks` is not defined.

- [ ] **Step 3: Implement**
- `StageCommon` holds the aluminium, birch-edge and top materials. It also builds legs (`legs(root, rect, height, base)`, with braces by the leg rules), shared later by the dock and wings.
- In High detail, the phenolic top gets a generated hexagon pattern (`Pbr.surface("phenolic")`) and the frame a brushed-aluminium surface.
- The conformance suite picks up the new type by itself. Make it pass in both detail levels.

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "A Stage category with the stage deck: true-to-scale decks, legs and braces"

---

### Task 3: Built for you

**Files:**
- Create: `src/stage/stage_layout.gd`, `tests/unit/test_stage_layout.gd`
- Modify:
  - `src/stage/stage_rules.gd` (`after_setting`, `relay`)
  - `src/core/room_rules.gd`: `after_setting` calls `StageRules.after_setting` after `switch_room`. The stage-to-hall clamp moves into StageRules.
  - `src/core/kit_store.gd`: `mirror_kit` calls `relay` afterwards, so the riser decks follow the flipped riser.
  - `src/core/kit_file.gd`: `relay` at the end of parse.
  - `src/scene/stage_view.gd`: on a stage, no deck box and no riser box. Keep the gold front-edge marker and the three spotlights; the riser box stays in Floor only.

**Interfaces:**
- Consumes: Task 1's settings and Task 2's `StageDecks` and `stage_deck`.
- Produces:
  - `StageLayout.grid(width: float, depth: float, deck_set: String) -> Array[Dictionary]`: `[{"size", "x", "z", "rot_y"}]`, rows from the front by the Global Constraints rule, centred on the origin
  - `StageLayout.stage_specs(env: Dictionary) -> Array[Dictionary]`: item specs `{"type", "params", "placement", "built": "stage"}` for the current stage setting. Decks here; Tasks 5 and 8 add stairs, ramp, wings, canopy and scrims.
  - `StageLayout.riser_specs(env: Dictionary) -> Array[Dictionary]`: `"built": "riser"`, empty in Floor
  - `StageRules.after_setting(doc: Dictionary, path: String) -> void`, in this order:
    1. snap the stage's and riser's width and depth (indoors with the walls on, within today's hall limit);
    2. when on a stage and the path is `environment.mode`, `environment.deck_set`, `environment.stage.*` or `environment.riser.*`, call `relay`.
  - `StageRules.snap_sizes(doc: Dictionary) -> void`: step 1 above on its own. Task 4's file reading calls it too, so a hand-edited file snaps.
  - `StageRules.relay(doc: Dictionary) -> void`: replace the built pieces with fresh specs. With build `"auto"` that is `"stage"` and `"riser"`; with `"decks"` only `"riser"`. Reuse the old ids in order, so KitView re-places pieces rather than rebuilding them.
- Before Task 4, KitWorld still finds heights from the sliders' rectangle. The decks cover exactly that rectangle, so nothing moves.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_stage_layout.gd`

```gdscript
func _metric_stage() -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	return s

func _decks(s: KitStore, built := "stage") -> Array:
	return s.doc["items"].filter(func(it): return it["type"] == "stage_deck" and it.get("built", "") == built)

func test_metric_8_by_6_lays_21_full_and_6_square_decks() -> void:
	var g := StageLayout.grid(8.0, 6.0, "metric")
	assert_eq(g.size(), 27)
	assert_eq(g.filter(func(d): return d["size"] == "2x1").size(), 21)

func test_imperial_24_by_20_ft_lays_13_full_and_4_square() -> void:
	var g := StageLayout.grid(7.3152, 6.096, "imperial")
	assert_eq(g.filter(func(d): return d["size"] == "8x4").size(), 13)
	assert_eq(g.filter(func(d): return d["size"] == "4x4").size(), 4)

func test_every_size_is_covered_without_overlaps() -> void:
	# for metric widths 2..20 and depths 2..15 (step 1), and imperial 2..16 x 2..12 grid steps:
	# footprints sum to W x D (±1e-6), pairwise overlap areas are 0, all inside [-W/2, W/2] x [-D/2, D/2],
	# and the square deck is used only in rows the rule says

func test_joins_are_staggered() -> void:
	# W 8 and W 7 (metric): the internal x joins of each row share no value with the next row's

func test_first_visit_lays_the_stage() -> void:
	var s := _metric_stage()
	assert_eq(_decks(s).size(), 27)
	for it in _decks(s):
		assert_eq([it["params"]["height"], it["params"]["top"], it["params"]["base"]], [0.6, "black", 0.0])

func test_a_slider_change_is_one_undo_step_and_keeps_ids() -> void:
	# ids before; set width 10 -> 27 full + 6 square, the first 27 ids reused in order; undo -> 27 decks, width 8

func test_sizes_snap_to_the_grid() -> void:
	# width 7.4 -> 7.0; riser width 2.4 -> 2.0; imperial: width 7.0 -> 7.3152, riser 2.4 -> 2.4384
	# walls on, room width 9.5: width 20 -> 9.0

func test_riser_is_built_from_decks_on_a_stage() -> void:
	# riser on, 2 x 2 at (0, 1), height 0.4, on the 8 x 6 x 0.6 stage: riser decks are one "2x1" and two "1x1",
	# each height 1.0, base 0.6, top "carpet"

func test_riser_in_the_practice_room_stays_a_box() -> void:
	# floor mode, riser on: no stage_deck in items

func test_deck_set_change_lays_again_and_units_never_do() -> void:
	# metric 8 x 6 -> deck_set imperial: width 8.5344, depth 6.096, decks "8x4"/"4x4"
	# then units "cm": deck_set and decks unchanged

func test_mirror_flips_the_riser_decks() -> void:
	# riser at x 1.0 -> mirror_kit -> riser x -1.0 and the riser decks centred on x -1.0
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_stage_layout`
Expected: FAIL. `StageLayout` is not defined.

- [ ] **Step 3: Implement** the functions above.

- [ ] **Step 4: Run the whole suite and the smoke run**

Run: `GODOT=/opt/godot/godot tools/test.sh`, then `GODOT=/opt/godot/godot tools/smoke.sh`
Expected: ALL TESTS PASSED, then SMOKE OK.
- Parts-list and stage tests that now see decks are updated, and listed in the report.
- A smoke step that clicked the empty stage now meets a deck. Make it click off the stage, or press Escape, and say which.

- [ ] **Step 5: Commit** "Built for you lays the stage and the riser out in real decks"

---

### Task 4: The surface from the decks

**Files:**
- Create: `src/stage/stage_surface.gd`, `tests/unit/test_stage_surface.gd`
- Modify:
  - `src/stage/stage_rules.gd` (`sync`)
  - `src/core/kit_world.gd`: `surface_height`, `riser_base` and `ray_surface_point` read `environment.surface`. `compute_subtree` works everything out again when the edited piece is a surface type.
  - `src/core/kit_doc.gd` (`"surface": []`)
  - `src/core/kit_store.gd` (`sync` on every landed doc)
  - `src/core/kit_file.gd`: serialize drops `"surface"`; parse ends with `snap_sizes`, `relay` and `sync`.

**Interfaces:**
- Consumes: Task 3's built pieces.
- Produces:
  - `StageSurface.tops(doc: Dictionary) -> Array[Dictionary]`. Each top is `{"x0", "z0", "x1", "z1", "y", "base", "name", "id", "stand": bool}`.
    - In Floor, a riser that is on is one top: "the riser", base 0.
    - On a stage, every `stage_deck` is a top: "the riser" when built `"riser"`, else "the stage".
    - Tasks 5, 7 and 8 add wings, dock, stairs, ramp, truss, towers and canopy through `StageSurface.SOURCES`: type id → `{"name", "stand", "rect": Callable(item) -> Rect2, "y": Callable(item) -> float}`.
  - `StageSurface.top_at(env: Dictionary, x: float, z: float) -> Dictionary`: the highest standing top containing the point, or {}
  - `StageSurface.outline(env: Dictionary, names: Array = []) -> AABB`: XZ bounds of the tops (all of them when `names` is empty), from y 0 to the highest y; `AABB()` when there are none
  - `StageRules.sync(doc: Dictionary, before: Dictionary = {}) -> void`:
    1. Set each deck's `base`: the highest other standing top under its centre that is lower than its top by at least `StageDecks.THICKNESS`, else 0.
    2. Write `env["surface"] = StageSurface.tops(doc)`.
    3. Tasks 7 and 8 add hoist chains, tower sleeves and scrim sizes.

    When `before` is given and its stage pieces (id, type, params, placement), mode and riser equal doc's, it copies `before`'s surface and returns. A drum drag then costs no stage work.
- KitStore calls `StageRules.sync(work, doc)` before every `doc = work`: the places that call `RoomRules.sync_trap_heights`, plus `update_params`, `remove`, `_edit_floor`, `mirror_kit`, `set_setting`, `with_changes`, `apply_changes`, `commit`, `replace_doc` and `load_doc`.
- `KitFile.parse` ends with `StageRules.snap_sizes`, then `relay`, then `sync`.
- **Rule:** a doc built by hand in a test calls `StageRules.sync(doc)` before `KitWorld.compute`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_stage_surface.gd`

```gdscript
func test_pieces_stand_on_the_highest_deck() -> void:
	# metric 8 x 6 x 0.6, riser 2 x 2 at (0, 1) height 0.4:
	# surface_height (0, 1) 1.0; (3, -2) 0.6; (5, 0) 0.0

func test_built_stage_matches_the_old_box() -> void:
	# 8 x 6 x 0.6, no riser: every point of a 0.25 m grid over [-6, 6] x [-5, 5] reads 0.6 inside |x|<=4, |z|<=3, else 0

func test_deck_legs_reach_what_is_under_them() -> void:
	# riser decks: base 0.6; a hand-built decks-mode doc with one deck at height 1.0 over bare ground: base 0

func test_ray_meets_the_riser_top_first() -> void:
	# ray from (0, 10, 1) toward -Y: point y 1.0

func test_an_edit_to_a_deck_moves_what_stands_on_it() -> void:
	# decks-mode doc (env.stage.build "decks", decks unbuilt), floor tom on a deck at height 0.6;
	# update_params(deck, {"height": 1.0}); KitWorld.compute_subtree(store.doc, world_before, deck_id)
	# puts the floor tom's xform origin y at 1.0

func test_files_never_store_the_surface() -> void:
	# serialize has no "surface"; parse gives env.surface == StageSurface.tops(parsed)

func test_undo_keeps_the_surface_in_step() -> void:
	# metric stage; set width 10; move_floor(snare, 0.5, 0); undo; undo; redo:
	# after each, env.surface == StageSurface.tops(store.doc) and the snare's y == surface_height at its x, z

func test_hand_edited_file_is_cleaned() -> void:
	# v5 JSON: a stage_deck with size "3x3", a snare with "built": "stage", "surface": [{"y": 9}],
	# stage width 7.4 (metric): parse -> deck size "2x1", snare has no "built", width 7.0,
	# env.surface == StageSurface.tops(doc)

func test_sync_is_fast_on_the_largest_stage() -> void:
	# metric 20 x 15 with riser: best of 7 KitStats.timed(func(): StageRules.sync(doc)) <= 3.0
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_stage_surface`
Expected: FAIL. `StageSurface` is not defined.

- [ ] **Step 3: Implement** the functions above. Keep `KitWorld.surface_height`'s signature; its callers don't change in this task.

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED. Today's stage results don't move.

- [ ] **Step 5: Commit** "Pieces stand on the decks: the stage's surface comes from its decks"

---

### Task 5: Getting on and off, and PA wings

**Files:**
- Create:
  - `src/catalog/stage/stage_stairs.gd`, `loading_ramp.gd`, `loading_dock.gd`, `pa_wing.gd`
  - `src/stage/stage_snap.gd`
  - `tests/unit/test_stage_access.gd`
- Modify: `src/stage/stage_layout.gd` (stairs, ramp, wings), `src/stage/stage_surface.gd` (SOURCES), `src/catalog/catalog.gd`

**Interfaces:**
- Consumes: `StageSurface.top_at` and `outline` (Task 4); `StageCommon.legs` (Task 2).
- Produces:
  - `StageStairs.treads(height: float) -> int`
  - `StageStairs.run(height: float) -> float`
  - `LoadingRamp.run(height: float) -> float`
  - SOURCES:
    - `pa_wing` is "the PA wing" and `loading_dock` "the loading dock", both standing;
    - `stage_stairs` and `loading_ramp` don't stand (`"stand": false`, name "the stairs" / "the ramp").
  - `StageSnap.snap(doc: Dictionary, item: Dictionary, x: float, z: float, rot_y: float) -> Dictionary`: `{"x", "z", "rot_y", "params": Dictionary}`.
    - For stairs, ramp and dock within 0.5 of a deck edge: the local +Z edge goes flush against the nearest standing deck edge, facing in. Stairs and ramp take that deck's top as `height`; the dock keeps its own.
    - For PA wings: the side touching the nearest deck edge goes flush.
    - Anything else is returned as given. Tasks 6 and 7 add decks and truss.
  - `StageLayout.stage_specs` adds, with built `"stage"`:
    - stairs when `stage.stairs` is on;
    - the ramp when `stage.ramp` is on;
    - two wings when `stage.wings` is on, at stage height with top `stage.top`.

    They go where the Global Constraints say.
- Stairs, ramp, dock and wings are `background = true`, with `parts_label` and `parts_extras` as the Global Constraints say. The wing and dock use `StageDecks.leg_rows`; wing uprights stand at least every 2 m.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_stage_access.gd`

```gdscript
func test_stairs_rise_at_most_20_cm() -> void:
	for h in [0.2, 0.4, 0.6, 1.0, 1.5, 2.0]:
		var n := StageStairs.treads(h)
		assert_true(h / (n + 1) <= 0.2 + 1e-9, "rise at %s" % h)
		assert_near(StageStairs.run(h), n * 0.28)
	assert_eq(StageStairs.treads(0.6), 2); assert_eq(StageStairs.treads(0.2), 1)

func test_ramp_is_one_in_four() -> void:
	assert_near(LoadingRamp.run(0.6), 2.4)

func test_built_stage_has_stairs_at_stage_left() -> void:
	# metric 8 x 6 x 0.6: one stage_stairs, built "stage", x -4 - 0.28, z 1.5, rot_y 90, height 0.6

func test_switches_place_and_remove_in_one_step() -> void:
	# ramp on: one loading_ramp at x 2.0, z 3 + 1.2, rot_y 180; wings on: pa_wing at (5, -2) and (-5, -2);
	# each off removes them; each change undoes in one step

func test_stairs_go_to_the_back_beside_wings_on_a_shallow_stage() -> void:
	# metric 8 x 3, wings on: stairs rot_y 180 at x -2.0, z 1.5 + run/2

func test_stairs_snap_to_the_nearest_deck_edge() -> void:
	# 8 x 6 x 0.6: StageSnap.snap(doc, stairs item, -4.4, 0.3, 0) -> x -4 - run/2, z 0.3, rot_y 90, params.height 0.6

func test_wings_and_dock_are_stood_on_but_stairs_are_not() -> void:
	# a snare at a wing's centre stands at the wing's height; surface_height at the stairs' centre is 0

func test_access_pieces_are_true_to_scale() -> void:
	# stairs height 0.6 model: z span run (±0.01), top tread at 0.4 (±0.005), handrail top 0.9 above the top nosing
	# ramp height 0.6: z span 2.4; dock: plate 0.6 deep beyond its depth
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_stage_access`
Expected: FAIL. `StageStairs` is not defined.

- [ ] **Step 3: Implement** the four types, the SOURCES entries, `StageSnap.snap` for them, and the layout additions. Catalog drops and drags of these pieces use `StageSnap.snap` from Task 6 on, which wires it into the drag.

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "Stairs, loading ramp, loading dock and PA wings"

---

### Task 6: Deck by deck

**Files:**
- Create: `tests/unit/test_deck_by_deck.gd`
- Modify:
  - `src/stage/stage_rules.gd` (the build switch, `start_again`, `refusal`)
  - `src/stage/stage_snap.gd` (decks)
  - `src/core/kit_store.gd` (`restart_stage`; `StageRules.refusal` where `_new_outside` is checked)
  - `src/scene/interaction.gd` and `src/planning/drop_plan.gd`: drags and drops of stage pieces go through `StageSnap.snap`; params patches land inside the drag's gesture.
  - `src/ui/catalog_panel.gd`: the Decks and Steps & ramps entries are off in Built for you, with the tooltip.

**Interfaces:**
- Consumes: `StageLayout.stage_specs`, `relay`, `sync` and `StageSnap.snap` (Tasks 3–5).
- Produces:
  - **The build switch** (`StageRules.after_setting` for `environment.stage.build`):
    - **auto → decks:** if `stage.kept` is empty, the built `"stage"` pieces lose `"built"`. Otherwise they are dropped, `stage.kept` goes back into items, and `kept` empties.
    - **decks → auto:** every structure piece goes into `stage.kept`, then `relay`. Structure pieces are `stage_deck` not built `"riser"`, `stage_stairs`, `loading_ramp`, `loading_dock` and `pa_wing`.
    - Riser decks stay built `"riser"` both ways.
  - `StageRules.start_again(doc: Dictionary) -> void`: in decks mode, the structure pieces are replaced with `StageLayout.stage_specs` (structure only), unbuilt.
  - `KitStore.restart_stage() -> void`: one undo step.
  - `StageRules.refusal(before: Dictionary, after: Dictionary) -> String`, "" when fine:
    - a built `"stage"` piece moved, removed, edited or copied while in auto mode: "Choose Deck by deck on the Kit tab to move a single deck.";
    - a built `"riser"` piece: "The riser is built from its settings on the Kit tab.";
    - two decks whose footprints overlap by more than 0.01 each way, and whose heights differ by less than `StageDecks.THICKNESS`: "Decks can't overlap.".

    Tasks 7 and 8 add more checks. The store sets `blocked_by` to it, as it does for other refusals.
  - `StageSnap.snap` for decks: `rot_y` to the nearest 90°. Each edge goes to the nearest edge of another deck within 0.15, on X and Z separately.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_deck_by_deck.gd`

```gdscript
func test_first_switch_keeps_the_stage_as_it_is() -> void:
	# metric 8 x 6: placements of decks and stairs before == after build "decks"; none has "built" "stage"; one undo step

func test_each_way_keeps_its_own_layout() -> void:
	# decks: remove one deck, move another by (0, 0, 1 m via set_placement); build auto -> 27 built decks,
	# stage.kept has 26 decks + stairs; build decks -> 26 decks, the moved one where it was, kept empty

func test_start_again_replaces_the_custom_layout() -> void:
	# decks, remove 3 decks; restart_stage -> 27 unbuilt decks; undo -> 24

func test_built_decks_stay_put_in_built_for_you() -> void:
	# move_floor([a built deck], 1, 0) -> placement unchanged, blocked_by "Choose Deck by deck on the Kit tab to move a single deck."

func test_riser_decks_follow_their_settings_only() -> void:
	# decks mode: remove(riser deck) refused with "The riser is built from its settings on the Kit tab."

func test_decks_snap_edge_to_edge() -> void:
	# decks mode, 8 x 6: StageSnap.snap(doc, new 2x1 deck, 5.08, 0.55, 0) -> x 5.0, z 0.5, rot_y 0

func test_decks_turn_in_quarter_steps() -> void:
	# StageSnap.snap rot_y 50 -> 90; rot_y 30 -> 0

func test_decks_cant_overlap_at_one_level() -> void:
	# decks mode: try_add a deck at (0, 0) height 0.6 -> refused "Decks can't overlap.";
	# height 1.0 -> added, base 0.6, and a snare on it stands at 1.0

func test_deck_set_change_keeps_a_custom_layout() -> void:
	# decks mode, deck_set imperial: structure pieces unchanged; riser decks re-laid in 8x4 / 4x4

func test_round_trip_through_all_three_settings_loses_nothing() -> void:
	# metric; Stage: decks mode, remove a deck, riser on, snare on the riser, add a box_truss once Task 7 exists
	# (until then a pa_wing); Outdoor: canopy on (once Task 8 exists; until then wings on); Floor; Stage; Outdoor:
	# each setting's structure pieces and ids are as left; ids unique across items; the snare's world y equals
	# surface_height at its spot every time
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_deck_by_deck`
Expected: FAIL

- [ ] **Step 3: Implement** the switch, `start_again`, `restart_stage`, `refusal` with its store hook, deck snapping, the drag and drop wiring, and the catalog's disabled entries. Tasks 7 and 8 extend the round-trip test when their pieces exist; say so in their reports.

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "Deck by deck: place, snap and turn decks, each way keeping its own layout"

---

### Task 7: Truss, towers and hoists

**Files:**
- Create:
  - `src/catalog/stage/truss_common.gd`, `box_truss.gd`, `truss_corner.gd`, `truss_tower.gd`, `chain_hoist.gd`
  - `tests/unit/test_truss.gd`
- Modify:
  - `src/core/socket.gd` (`TRUSS_PICK := "truss-pick"`, `SCRIM := "scrim"`, added to KINDS)
  - `src/stage/stage_snap.gd` (truss ends, tower sleeves)
  - `src/stage/stage_rules.gd` (sync chains and sleeves; refusals)
  - `src/stage/stage_surface.gd`: SOURCES for truss and towers as non-standing tops "the truss", so the hall grows round them.
  - `src/catalog/catalog.gd`

**Interfaces:**
- Consumes: `StageRules.refusal` and `sync` (Tasks 4 and 6).
- Produces:
  - **`box_truss`:** its length runs along X with no turn, centred on its placement.
    - Sockets:
      - `"bottom_front"` and `"bottom_back"`: TUBE, radius 0.024, along the bottom chords (for part 2's clamps);
      - `"top_pick"`: TRUSS_PICK along the top centre, capacity −1;
      - `"hang"`: SCRIM along the bottom centre, capacity 1.
  - **`truss_corner`:** a 0.29 cube with chord stubs on its 2, 3 or 4 faces (−X and +Z for 2-way; plus +X for 3-way; all four for 4-way). It has no sockets.
  - **`truss_tower`:** `defaults_in` gives ballast true outdoors. Its `sleeve` is synced: the trim of a truss whose end rests in it, else 0, which parks the block at 1.0.
  - **`chain_hoist`:** `mounts_on [TRUSS_PICK]`. Its `chain` is synced to the anchor's height minus the body's top.
    - The anchor indoors is `env.room.height`: the Stage setting's own hall height, the same with the walls off.
    - The anchor outdoors comes in Task 8; with none, the hoist is refused.
    - Sync works out the hoist's spot from its truss's floor placement and the socket's `along`, never from `KitWorld.compute`.
  - **`StageSnap.snap` for truss and corners:** an end face within 0.3 (in XZ) of a free face of another truss piece, or of a tower's sleeve face, goes flush. `rot_y` aligns to it. Against a truss piece, `params.trim` copies that piece's trim; against a tower, the trim is kept and the tower's sleeve follows.
  - **New `StageRules.refusal` checks:**
    - a truss whose trim + 0.29 is over the indoor stage's room height: "The truss would go through the ceiling.";
    - a truss whose trim is under the highest standing top beneath any corner of its footprint: "The truss would go through the stage.";
    - a tower whose 0.8 base plate overlaps a standing top: "A truss tower stands on the ground, not on the stage.";
    - outdoors, a hoist with no anchor: "Outdoors a chain hoist hangs from the roof canopy's grid.".
  - **Parts labels and extras**, as the Global Constraints say. A tower lists 4 × "Outrigger" and, with ballast, 4 × "Ballast plate". A hoist lists "Hoist chain, {len}".
  - **Shapes:** truss, tower and hoist give `Overlap.shapes_of` boxes shrunk by 0.01, so truss ends that touch don't count.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_truss.gd`

```gdscript
func test_truss_is_a_29_cm_box_at_its_trim() -> void:
	# box_truss {length "2", trim 5} model: x span 2.0, y 5.0..5.29, z span 0.29 (±0.003)

func test_truss_ends_snap_together() -> void:
	# truss A at (0, 0) length 2 trim 5; StageSnap.snap B (length 2, trim 4) at (2.1, 0.05, rot 0) -> x 2.0, z 0.0, trim 5

func test_corner_snaps_to_an_end() -> void:
	# corner dropped at (1.2, 0.0) next to A -> x 1.145, z 0.0, trim 5

func test_hoist_chain_reaches_the_hall_ceiling_even_with_walls_off() -> void:
	# indoor stage, room height 6, walls off; truss trim 5, hoist on top_pick: chain 6 - (5 + 0.29 + 0.40) = 0.31 (±0.001);
	# walls on: same chain

func test_truss_cant_go_through_the_ceiling_or_the_stage() -> void:
	# trim 5.8 with room height 6 -> "The truss would go through the ceiling."
	# trim 0.4 over the 0.6 stage -> "The truss would go through the stage."

func test_towers_stand_on_the_ground() -> void:
	# tower at (0, 0) on the stage -> "A truss tower stands on the ground, not on the stage."; at (6, -5) -> added

func test_a_truss_end_in_a_sleeve_lifts_the_sleeve() -> void:
	# outdoor tower at (6, -5): ballast true; truss snapped into its sleeve at trim 4 -> tower sleeve 4.0

func test_outdoors_a_hoist_needs_the_canopy() -> void:
	# outdoor, truss at (0, -8) trim 5, try_add hoist -> "Outdoors a chain hoist hangs from the roof canopy's grid."

func test_truss_and_kit_are_checked_for_overlaps() -> void:
	# floor-level truss trim 1.0 through a crash cymbal stand at 1.5 m: Overlap.check names both;
	# two touching truss ends: no overlap

func test_truss_parts_rows() -> void:
	# "Box truss, 2 m", "Truss corner, 2-way", "Truss tower, " + format_short(6), "Outrigger" x4,
	# "Chain hoist, 500 kg", "Hoist chain, " + format_short(1.0)
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_truss`
Expected: FAIL

- [ ] **Step 3: Implement** the four types, the sockets, snapping, sync, refusals and shapes. Extend Task 6's round-trip test with a box truss in place of the PA wing.

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "Box truss, corners, towers and chain hoists"

---

### Task 8: The roof canopy and scrim walls

**Files:**
- Create: `src/catalog/stage/roof_canopy.gd`, `src/catalog/stage/scrim_wall.gd`, `tests/unit/test_canopy.gd`
- Modify:
  - `src/stage/stage_layout.gd`: the canopy and its scrims, outdoors with `stage.canopy` on.
  - `src/stage/stage_rules.gd`:
    - the canopy re-sizes in auto mode only;
    - scrim sizes sync;
    - the hoist anchor comes from the canopy;
    - new refusals.
  - `src/stage/stage_surface.gd`: SOURCES for the canopy, as non-standing "the canopy".
  - `src/catalog/catalog.gd`

**Interfaces:**
- Consumes: Task 7's sockets, anchors and refusals.
- Produces:
  - **`roof_canopy`:** sockets `"front_beam"` and `"back_beam"` (TUBE, bottom chords, for part 2), and `"back_wall"`, `"left_wall"`, `"right_wall"` (SCRIM, capacity 1, along the grid's bottom edges).
    - Built `"canopy"`: in auto mode `relay` sizes and places it by the Global Constraints rule. In decks mode it keeps its size, and its width, depth and clear height are edited in Edit.
    - Switching `stage.canopy` off removes it and everything mounted on it.
  - **`scrim_wall`:** `mounts_on [SCRIM]`.
    - On a canopy wall socket, sync sets its width to that side's length and its drop to the clear height. A change there is put straight back.
    - On a truss `"hang"` it keeps its own width and drop, hanging centred below the truss.
    - Mesh draws see-through (alpha 0.55; a fine grid in High), solid opaque satin, and drape opaque with pleats in High.
  - **Hoist anchor outdoors:** the clear height of a canopy whose footprint contains the hoist.
  - **New refusals:**
    - "The truss would go through the roof." for a truss under a canopy with trim + 0.29 over its clear height;
    - "The roof canopy is for the Outdoor setting." when a canopy is added indoors.
  - **Shapes:** four tower boxes, four grid beams, two thin roof boxes; for a scrim, one thin box.
  - **High detail:** the roof gets a vinyl surface with seams.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_canopy.gd`

```gdscript
func test_canopy_covers_the_stage() -> void:
	# metric outdoor 8 x 6, canopy on: one roof_canopy built "canopy", width 9.2, depth 7.2, clear 6, at (0, 0);
	# three scrim_wall "mesh" "#141414" on back_wall / left_wall / right_wall; back width 9.2, sides 7.2, drop 6

func test_canopy_covers_the_wings_too() -> void:
	# wings on: canopy width 8 + 4 + 1.2 = 13.2, depth 7.2 (wings are flush at the front)

func test_canopy_follows_the_sliders_but_not_deck_by_deck() -> void:
	# width 10 -> canopy 11.2; build decks; width 12 -> canopy still 11.2

func test_canopy_off_takes_its_walls() -> void:
	# canopy off -> no roof_canopy, no scrim_wall; undo -> both back

func test_canopy_is_for_outdoors() -> void:
	# indoor stage try_add roof_canopy -> "The roof canopy is for the Outdoor setting."

func test_hoist_under_the_canopy_hangs_from_its_grid() -> void:
	# outdoor canopy clear 6, truss trim 4 under it, hoist -> chain 6 - (4 + 0.29 + 0.40) = 1.31

func test_truss_cant_go_through_the_roof() -> void:
	# truss trim 5.8 under the canopy -> "The truss would go through the roof."

func test_a_backdrop_hangs_from_a_truss() -> void:
	# indoor truss trim 5; scrim on "hang" with drop 4: its world AABB bottom y is trim - drop = 1.0 (±0.01)

func test_scrim_edits_on_the_canopy_snap_back() -> void:
	# update_params(back scrim, {"width": 3}) -> width stays 9.2
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_canopy`
Expected: FAIL

- [ ] **Step 3: Implement.** Extend Task 6's round-trip test with the canopy in place of the wings.

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "The roof canopy and scrim walls"

---

### Task 9: The stage in 3D, indoors and out

**Files:**
- Create: `tests/unit/test_outdoor_view.gd`
- Modify:
  - `src/scene/stage_view.gd`: skirt, front edge, outdoor ground, pad, Day / Night.
  - `src/scene/reflection_rig.gd`: outdoors reflects the sky as Floor does; both stage settings keep today's stage probe disc.
  - `src/geometry/pbr.gd` (`"grass"`, `"tarmac"`)
  - `src/main.gd`: shot flags `--outdoor`, `--day`, `--build=decks`, `--canopy` and `--wings`. `StageView.apply(env)` reads `env.surface` and `env.outdoor`.
  - `tools/shot.sh`: the usage line.

**Interfaces:**
- Consumes: `env.surface` and `StageSurface.outline` (Task 4).
- Produces:
  - The StageView node names `"StageSkirt"`, `"StageFrontEdge"`, `"OutdoorGround"` and `"OutdoorPad"`.
  - **The skirt:** black cloth down each exposed edge of every standing deck top, from its base to its top. An edge is exposed unless another standing top at the same y is flush against it. It is drawn only with `stage.skirt` on.
  - **The front edge:** the gold marker along every exposed −Z edge of "the stage" tops whose z0 is the outline's front.
  - **Outdoors:**
    - a 400 × 400 m grass plane, and a tarmac pad 2 m beyond the stage's whole outline;
    - **Night:** a dark sky, a cool moonlight `DirectionalLight3D` at 0.08 energy, low ambient;
    - **Day:** today's day sky and sun;
    - the Walls switch has no effect;
    - today's three spotlights stay on every stage setting.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_outdoor_view.gd`

```gdscript
func test_built_stage_draws_no_box() -> void:
	# apply(stage env after sync): no child mesh with a 8 x 0.04 x 6 box; StageFrontEdge length 8.0 at z -3

func test_skirt_runs_round_the_exposed_edges() -> void:
	# 8 x 6 x 0.6: StageSkirt segments total length 28.0; riser 2 x 2 on: 36.0; skirt off: no StageSkirt

func test_outdoor_has_grass_and_a_night_sky() -> void:
	# outdoor night: OutdoorGround and OutdoorPad visible, sun energy <= 0.1; day: sun as Floor's day sun

func test_spotlights_stay_until_there_are_lights() -> void:
	# spots() all visible on stage and outdoor, hidden on floor
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_outdoor_view`
Expected: FAIL

- [ ] **Step 3: Implement.** Take pictures to check by eye; look at them yourself, and don't commit them:
- `RES=1600x900 tools/shot.sh build/shots/stage-built.png --stage --kit="Rock 5-piece"`
- `... --outdoor`
- `... --outdoor --day --canopy --wings --detail=high`

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "The stage in 3D: skirt, front edge, and an outdoor field by night or day"

---

### Task 10: How it sounds outdoors

**Files:**
- Create: `src/acoustics/outdoor_sound.gd`, `tests/unit/test_outdoor_sound.gd`
- Modify:
  - `src/acoustics/room_analysis.gd`: `analyze` hands over to OutdoorSound outdoors.
  - `src/acoustics/room_model.gd`: `sources` is public.
  - `src/ui/room_panel.gd`: the outdoor layout. Room size, materials and Empty / Half / Full are hidden; "How hard you play" stays.
  - `src/main.gd`: a tip's Fix calls `store.apply_changes(tip["changes"])`.

**Interfaces:**
- Consumes: the canopy and scrims (Task 8), `StageSurface.outline` (Task 4) and `RoomModel.ears`.
- Produces:
  - `OutdoorSound.level(at_1m: float, d: float) -> float`
  - `OutdoorSound.analyze(doc: Dictionary, world: Dictionary) -> Dictionary`, giving:

    ```
    {"enabled": true, "outdoor": true, "has_kit": bool,
     "levels": [{"name", "db", "distance"}],
     "bounces": [{"text", "db"}],
     "verdict": {"title", "lines"},
     "tips": [{"kind", "text", "spot": {}, "add": {}, "changes": [...]}]}
    ```

    - `levels` are "Left ear", "Right ear", "Front row", "Middle" and "Back row".
    - The source is the centroid of `RoomModel.sources`. Images are the canopy roof over the source, and the canopy's `"back_wall"` scrim, with the shares in Global Constraints.
    - `bounces` are measured at the ears. With none, it is one line, "Open air: nothing bounces back.".
  - RoomPanel shows a "Fix" button on a tip with non-empty `"changes"`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_outdoor_sound.gd`

```gdscript
func test_level_falls_6_db_per_doubling() -> void:
	assert_near(OutdoorSound.level(100.0, 2.0) - OutdoorSound.level(100.0, 4.0), 6.0206, 0.001)
	assert_near(OutdoorSound.level(100.0, 0.5), 100.0)

func test_no_ringing_outdoors() -> void:
	# outdoor kit: analyze has no "rt"; RoomPanel.show_results shows "Outdoors: no walls to ring or boom"

func test_back_wall_kinds_bounce_in_order() -> void:
	# canopy with back scrim solid / drape / mesh: the ears' added dB solid > drape > mesh > 0

func test_open_air_bounces_nothing() -> void:
	# no canopy: bounces == [{"text": "Open air: nothing bounces back.", ...}]

func test_tip_swaps_a_solid_back_wall_for_a_drape() -> void:
	# solid back wall close behind the kit: one tip, text starts "The solid back wall adds ", changes set its kind "drape";
	# apply_changes -> kind "drape", tip gone

func test_crowd_reaches_moves_the_back_row() -> void:
	# crowd 30 -> back row distance ≈ 30 + kit's distance to the front edge; crowd 60: about 6 dB lower (±0.6)

func test_mics_verdict_and_hearing_protection_outdoors() -> void:
	# loud, crowd 30: title "Mics needed"; lines include "Back row: " and "Wear hearing protection"

func test_outdoor_room_page_hides_the_room() -> void:
	# RoomPanel built outdoors: no room size fields, no audience field; the note is shown
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_outdoor_sound`
Expected: FAIL

- [ ] **Step 3: Implement.** The "Back row" verdict line uses today's indoor format: "Back row: {n} dB at {d}, playing {p}.".

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "Outdoor sound: free field, the roof's and back wall's bounce, verdict and tips"

---

### Task 11: Cables, front of house, the hall and the room learn the decks

**Files:**
- Create: `tests/unit/test_custom_stage.gd`
- Modify:
  - `src/sound/mic_cables.gd`: the snake leaves at the deck edge nearest the console. Floor legs cut at the edges of `env.surface` standing tops, and `_floor_key` includes `env.surface`.
  - `src/sound/mic_up_gear.gd`: `console_spot` and `box_spot` on both stage settings, from the outline. Outdoors z = front − crowd / 2.
  - `src/core/room_rules.gd`:
    - `enforce`: hall width ≥ 2 · max(|x0|, |x1|), and length ≥ (z1 − z0) + AUDIENCE_FLOOR, of the whole outline;
    - `clamp_panel`: panels go above the highest deck.
  - `src/acoustics/room_geometry.gd`: the hall's back wall is at the whole outline's back.
  - `src/acoustics/room_model.gd`: floor patches per standing top, carpet for carpet tops, else `STAGE_TOP`. Indoor listeners are measured from the "the stage" outline's front.
  - `src/acoustics/room_analysis.gd`: the stage top is the highest standing top.
  - `src/planning/room_fit.gd`: obstacles by top name, from `env.surface`.
  - `src/core/room_pieces.gd` (if needed)
  - existing tests where rectangle-only values were pinned

**Interfaces:**
- Consumes: `StageSurface.outline` and `top_at` (Task 4); every structure piece (Tasks 5–8).
- Produces: no new names. Each function above keeps its signature.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_custom_stage.gd`

```gdscript
func test_snake_leaves_at_the_deck_edge_nearest_the_console() -> void:
	# decks mode L-shape: 8 x 6 plus a 2 x 2 thrust at the front-left (x -4..-2, z -5..-3); kit and stage box on the main block;
	# console at FOH: the snake's ground point is on the thrust's front edge (z -5) when that edge is nearest

func test_cables_drop_at_riser_deck_edges() -> void:
	# riser on: a mic cable from the snare to a stage box off the riser has a vertical drop at the riser's edge (x or z)

func test_front_of_house_outdoors_is_mid_crowd() -> void:
	# outdoor 8 x 6, crowd 30: console placement z -3 - 15, rot_y 180; crowd 60: z -3 - 30
	# decks mode thrust to z -5: console z -5 - 15

func test_hall_grows_when_a_deck_goes_past_its_wall() -> void:
	# walls on, decks mode, a deck dragged to x 7.5: room width >= 17.0; length >= outline depth + 2.0;
	# a wall panel on the left wall is still on the left wall

func test_room_model_reads_deck_tops() -> void:
	# stage top "carpet": the floor surface has a carpet patch of the stage's area (48 m² for 8 x 6)

func test_room_fit_names_the_pa_wing() -> void:
	# walls on, wings on, a snare placed inside the wing's box (y below its top): RoomFit's message names "the PA wing"

func test_back_wall_panels_stay_above_the_highest_deck() -> void:
	# riser 0.8 high against the back edge: a back-wall panel clamps to v - size/2 >= 0.6 + 0.8
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_custom_stage`
Expected: FAIL

- [ ] **Step 3: Implement.** Built-for-you results for today's kits don't change. The existing mic cable, Mic up, room and room-fit tests pass unchanged; list any that needed a change and why.

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "Cables, front of house, the hall and its sound follow any deck layout"

---

### Task 12: Level warnings, overlaps, footprint and mirror

**Files:**
- Create: `src/stage/stage_checks.gd`, `tests/unit/test_stage_checks.gd`
- Modify: `src/planning/kit_warnings.gd` (adds `StageChecks.check`), `src/core/kit_mirror.gd` (leaves stage pieces and what's on them)

**Interfaces:**
- Consumes: `StageSurface.top_at` (Task 4); `Overlap.shapes_of` and `bounds`.
- Produces: `StageChecks.check(doc: Dictionary, world: Dictionary) -> Array[Dictionary]`. It gives warnings `{"kind": "level", "ids": [id], "message"}` for floor-placed pieces that aren't stage, room or background pieces, on a stage setting:
  - Let `stand` be `surface_height` at the piece's placement point. Sample the four corners of its shape bounds' XZ rectangle, shrunk 10% toward its centre.
  - If any corner is higher than `stand` by more than 0.02: "{Subject}'s legs stand on two levels.".
  - Else, if any corner is lower by more than 0.02: "{Subject} is half off {name of top_at the placement point}.". Under nothing, no warning.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_stage_checks.gd`

```gdscript
func test_floor_tom_on_two_levels() -> void:
	# riser 2 x 2 at (0, 1); floor tom placed so its legs straddle the riser's front edge (z 0):
	# a warning "The floor tom's legs stand on two levels."

func test_hihat_half_off_the_stage() -> void:
	# hi-hat stand at the stage's front edge with its centre 0.1 inside: "The hi-hat stand is half off the stage."

func test_a_flat_kit_has_no_level_warning() -> void

func test_shrinking_the_stage_under_the_kit() -> void:
	# metric 10 x 6, Rock 5-piece moved to x 3.5; width 4: no errors, pieces past x 2 stand at 0,
	# pieces across x 2 warn "is half off the stage", MicCables.runs gives a run per mic

func test_kit_never_overlaps_its_deck() -> void:
	# Rock 5-piece on the stage: Overlap.check has no pair with a stage_deck

func test_stage_gear_is_not_in_the_footprint() -> void:
	# Footprint.compute with and without a truss tower beside the kit: equal

func test_mirror_leaves_the_stage() -> void:
	# decks-mode L-shape + truss; mirror_kit: structure and truss placements unchanged, kit flipped, riser x flipped
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_stage_checks`
Expected: FAIL

- [ ] **Step 3: Implement**

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "Warnings for pieces on two levels or half off the stage; the stage stays put in a mirror"

---

### Task 13: The Kit tab, toolbar and Edit

**Files:**
- Create: `tests/unit/test_stage_ui.gd`
- Modify:
  - `src/ui/toolbar.gd`: `outdoor_btn` "Outdoor"; Walls is hidden outdoors; only the chosen setting is lit.
  - `src/ui/kit_settings_panel.gd`
  - `src/ui/properties_panel.gd`: a selected built deck shows the Kit settings, with the note.
  - `src/main.gd`: the outdoor button, `restart_stage`, and the catalog's Stage section and disabled entries on every change.
  - touch layouts, if a new row doesn't fit

**Interfaces:**
- Consumes: every setting path (Tasks 1, 3, 5, 8); `KitStore.restart_stage` (Task 6).
- Produces: the Kit tab's Environment section, in order:
  1. Setting (three choices);
  2. outdoors: Time of day, Crowd reaches;
  3. on a stage: Build, Deck set, Deck top;
  4. in Built for you: Stage width, Stage depth, Stage height, Stairs, Loading ramp, PA wings; outdoors, Roof canopy;
  5. on a stage: Skirt;
  6. in Deck by deck: the button "Start again from the sliders";
  7. then the Drum riser rows as today, then Add rug.

  `shape_of` adds the mode, build and deck set.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_stage_ui.gd`

```gdscript
func test_toolbar_has_three_settings() -> void:
	# texts "Floor", "Stage", "Outdoor"; only the chosen one pressed; Walls hidden on Outdoor, shown on Stage;
	# with walls on, Floor reads "Practice room"

func test_kit_tab_rows_follow_the_setting_and_build() -> void:
	# Floor: no Build row; Stage auto: width/depth/height, Stairs, Loading ramp, PA wings, Skirt, no Roof canopy;
	# Outdoor auto: also Time of day, Crowd reaches, Roof canopy; decks: no sliders, "Start again from the sliders"

func test_selecting_a_built_deck_opens_the_stage_settings() -> void:
	# select a built deck: the properties panel shows the Kit settings and the exact note

func test_catalog_stage_entries_off_in_built_for_you() -> void:
	# entry_for("stage_deck").disabled true with the tooltip in auto; false in decks; box_truss enabled in both
```

- [ ] **Step 2: Run to see them fail**

Run: `GODOT=/opt/godot/godot tools/test.sh test_stage_ui`
Expected: FAIL

- [ ] **Step 3: Implement.** Check the phone and tablet layouts with `tools/shot.sh --touch-layouts --tab=parts`, and with the Kit tab open on Outdoor. Every row is a full touch target.

- [ ] **Step 4: Run the whole suite**

Run: `GODOT=/opt/godot/godot tools/test.sh`
Expected: ALL TESTS PASSED

- [ ] **Step 5: Commit** "Outdoor in the toolbar; the stage's settings on the Kit tab"

---

### Task 14: Speed budgets, smoke runs, pictures and README

**Files:**
- Create: `tests/unit/test_stage_budget.gd`
- Modify:
  - `tests/smoke/smoke_runner.gd`: new `_stage_build(main)` and `_outdoor(main)` sections, also run under touch.
  - `README.md`: a "Stage" section after "Mics".
  - wherever a budget fails: KitView, StageLayout, StageRules. Merge each stage piece's model per material with MeshMerge if draw calls are what's slow.

**Interfaces:**
- Consumes: everything above.

- [ ] **Step 1: Write the failing budget tests** in `tests/unit/test_stage_budget.gd`, at the Global Constraints numbers:
  - `test_sync_on_the_largest_stage`: metric 20 × 15, riser, wings, outdoor canopy.
  - `test_a_slider_step_follows_the_slider`: `set_setting("environment.stage.width", ...)` one grid step, then `KitView` sync, on that stage.
  - `test_a_drum_drag_on_the_largest_stage`: as `test_mic_cables`' drag-step budget, at 18 ms.
  - `test_switching_with_a_big_rig`: the miked Metal kit; that stage with 12 box truss and 6 hoists; Floor ↔ Outdoor in High, ≤ 3000 ms, measured as `test_detail_budget` does.
  - `test_stage_pieces_draw_in_few_surfaces`: every stage type at its defaults, built as KitView builds it, has at most 4 mesh surfaces in Normal and in High.

- [ ] **Step 2: Run them**

Run: `GODOT=/opt/godot/godot tools/test.sh test_stage_budget`
Expected: either PASS, or FAIL naming the budget. Make every one pass without loosening a number.

- [ ] **Step 3: Smoke sections.** Each section:
  - builds a stage both ways, indoors and outdoors;
  - drags a deck and snaps it, turns the switches, starts again from the sliders;
  - adds a truss with a hoist, and a canopy outdoors with a solid back wall;
  - presses the Room tip's Fix, checks the parts list has a "Stage" group, undoes, and saves and loads.

  Run on desktop and with `--touch` on a phone layout.

- [ ] **Step 4: README and pictures.** The Stage section covers:
  - the three settings;
  - Built for you and Deck by deck;
  - the deck sets and grid;
  - the riser of decks;
  - stairs, ramp, dock and wings;
  - truss, towers, hoists, canopy and scrim;
  - outdoor sound and its note;
  - what the warnings mean.

  Take `build/shots/stage-*.png` pictures (built and Deck by deck, indoors, outdoors by night and by day, High detail) and keep them with the other screenshots, uncommitted as before.

- [ ] **Step 5: Run everything**

Run: `GODOT=/opt/godot/godot tools/test.sh`, then `GODOT=/opt/godot/godot tools/smoke.sh`
Expected: ALL TESTS PASSED, then SMOKE OK

- [ ] **Step 6: Commit** "Stage build: speed budgets, smoke runs and README"
