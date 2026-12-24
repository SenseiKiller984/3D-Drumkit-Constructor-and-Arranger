# Mic Up the Kit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Sound section of true-to-scale mics, mic stands, a rim clip, consoles, stage boxes and DI boxes. A "Mic up the kit" button places a mic on every drum plus overheads, plugs them in, and draws and counts the cables. A Mics page lists what each input picks up. New warnings cover channels, sticks and cymbals.

**Architecture:**
- **Part types** go in `src/catalog/sound/`: `Microphone`, `MicStand`, `RimClip`, `MixingConsole`, `StageBox`, `DiBox` and `SoundCommon`.
- **Drums gain hoop sockets** (`Socket.HOOP`) that clips mount on. Their strike points gain the playing surface's `radius`.
- **Pure logic, no nodes,** in `src/sound/`, so it tests headless:
  - `Patch` (plugs, inputs, channels, their warnings);
  - `MicCables` (cable paths and standard lengths);
  - `InputList` (what each mic picks up, the rows);
  - `MicChecks` (stick zones, cymbal swing);
  - `MicAim` (solving a stand or clip so a mic points where it should);
  - `MicUp` (the button).
- **Plugs are piece settings** (`ref` params), so the kit file format stays version 4.
- **The store.** `KitStore` gains a `base` for `try_add` and `commit(work)`, so Mic up builds the whole change on a copy and lands it as one undo step.
- **UI.**
  - `MicsPanel` is the Mics page: the third page of `RightPanel` on desktop, a tablet tab, and on phones half of a Room | Mics switch.
  - `KitView` draws the mic cables.

**Tech Stack:** Godot 4.8, GDScript (tabs), the repo's test runner (`tools/test.sh`), smoke run (`tools/smoke.sh`) and screenshot tool (`tools/shot.sh`).

**Spec:** `docs/superpowers/specs/2026-12-23-mic-up-the-kit-design.md` (approved). Read all of it; this plan argues from it.

## Global Constraints

- **No brand or model names, and no logos,** anywhere in the app or its copy.
- **Piece type ids, names and sizes** (metres unless marked) are below. The names are copied verbatim.

  Microphones:

  | id | Name | Size |
  |---|---|---|
  | `kick_mic` | Kick drum mic | 0.150 long, 0.095 across the head |
  | `instrument_mic` | Instrument mic | 0.157 long, 0.032 grille |
  | `clip_on_drum_mic` | Clip-on drum mic | 0.055 body, 0.035 across, built-in clip arm 0.10 |
  | `vocal_mic` | Vocal mic | 0.162 long, 0.051 ball grille |
  | `pencil_condenser` | Pencil condenser | 0.021 across; Length 12–21.5 cm, 16 to start |
  | `large_diaphragm_condenser` | Large-diaphragm condenser | 0.056 across, 0.200 long, 0.100 shock mount |

  Stands and clips (heights in cm):

  | id | Name | Height | Boom | Base |
  |---|---|---|---|---|
  | `round_base_mic_stand` | Mic stand, round base | 85–160 (150) | none | 25 cm disc |
  | `boom_mic_stand` | Boom mic stand | 90–170 (120) | 45–80 (70) | tripod, legs spread 60 |
  | `short_boom_mic_stand` | Short boom mic stand | 25–60 (40) | 30–50 (40) | tripod, legs spread 40 |
  | `overhead_boom_stand` | Overhead boom stand | 130–250 (200) | 60–120 (100), counterweight | tripod, legs spread 80 |
  | `drum_rim_clip` | Drum rim clip | Arm length 8–15 (10) | Arm lean 0–90° (45) | — |

  Consoles, stage boxes and DI boxes:
  - **`mixing_console`, "Mixing console".** Channels 6/8/12/16/24/32/48/64 (16 to start), each with this width × depth: 0.25×0.30, 0.30×0.35, 0.40×0.45, 0.55×0.45, 0.70×0.55, 0.90×0.60, 1.20×0.70, 1.50×0.80. Up to 16 channels it is analog on an X-stand; from 24 it is digital with a screen, on a desk on a road case. Height 70–100 cm (80).
  - **`stage_box`, "Stage box".** Inputs 8/16/32/48 (16 to start). Width × height × depth: 8 is 0.30×0.10×0.20; 16 is 0.48×0.13×0.30; 32 is 0.48×0.27×0.35; 48 is 0.48×0.40×0.40.
  - **`di_box`, "DI box".** Mono is 0.11×0.05×0.09; Stereo is 0.20×0.05×0.09 (w × h × d).
- **Sound category.** `PartRegistry.CATEGORY_ORDER` is `["drums", "cymbals", "hardware", "percussion", "electronic", "sound", "room"]`. The category label is "Sound". The subcategories are "Microphones", "Mic stands & clips", and "Consoles, stage boxes & DI".
- **Cable standard lengths:**
  - XLR mic and instrument cables: 1, 3, 5, 10, 15, 20, 30 m, or 3, 10, 15, 25, 50, 75, 100 ft.
  - The digital snake: 15, 30, 50, 75, 100 m, or 50, 100, 150, 250, 330 ft.
  - A run's length is its path × 1.10 + 0.3 m, rounded up to the next standard length. Past the longest, it rounds up to the next 10 m (or 25 ft).
- **Exact copy** (from the spec and this plan, used verbatim; `{…}` is filled in):
  - Page and controls: "Mics", "Mic up the kit", "Every drum", "Basics: kick, snare and two overheads", "Vocal mic for the drummer".
  - Settings: "Plugged into", "Input", "Not plugged in", "Console", "Source".
  - "Placed {n} mics." ("Placed 1 mic."), then " No clean spot for: {pieces, comma-separated}.", "Every piece already has a mic.".
  - "{n} of {c} console channels · {m} of {s} stage box inputs" (either half alone when there's only one kind), and "Nothing to plug into yet.".
  - Input list headers "In", "Picks up", "Mic", "Held by", "Cable"; "—" for no input; "not plugged in".
  - Warnings:
    - "{n} inputs, but the console has {c} channels."
    - "Two cables in input {n} of the stage box." ("of the console" when plugged straight in)
    - "Input {n} isn't on the {s}-input stage box." ("{c}-channel console")
    - "{subject} is where the sticks come down."
    - "{cymbal label} can swing into the {subject}."
  - Parts list cable rows: "XLR mic cable, {length}", "Digital snake (Cat5 / fibre reel), {length}", "Instrument cable, {length}". Lengths are written "5 m" or "15 ft".
- **Check geometry:**
  - A stick zone is a cylinder on a hand-played drum head: 0.8 × the head's radius, 0.15 m tall.
  - A cymbal swing is a disc of the cymbal's radius + 0.03 m, from 0.08 m below to 0.08 m above the cymbal.
- **Pickup rule.** A mic picks up the nearest strike point (perpendicular to the front's line) within 30° of the line and 1 m. A mic with nothing within 1.5 m is "Room".
- **Speed** is measured with `KitStats.timed`, best of up to 7 runs as in `test_room_analysis.gd`:
  - `MicUp.plan` on "Metal double-kick", Every drum, takes under 3000 ms at reference speed.
  - `MicChecks.check` plus `Patch.warnings` on that mic'd kit take under 5 ms.
  - A mic'd Metal kit switches within the existing 3 s budget (`test_detail_budget.gd`'s switch measure).
- **Directions.** The drummer faces −Z, and left is −X as the drummer sees it. Sides are measured in the first throne's frame (`BodyDims.for_kit`'s `xform`). With no throne, use world axes and treat the drummer as standing at the kit's +Z edge.
- **Kit file stays version 4.** New types load in today's files. No new load notes.
- **Unchanged starter kits.** `tests/unit/test_normal_unchanged.gd` passes without edits. Every existing smoke section passes.
- **Touch.** Targets are at least 48 dp. The phone tab bar keeps exactly six tabs at 360 dp.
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

1. **Removing what mics plug into.** The stage box or console a mic is plugged into is deleted. The mic reads "not plugged in", draws no cable, and nothing errors. Task 5: `test_removing_the_stage_box_unplugs_its_mics`.
2. **Mics with no place.** A mic whose clip's drum was removed (an orphan), or whose plug names an unknown type, is skipped by cables, the input list and the checks without errors. Task 6: `test_orphan_mics_are_skipped`, and Task 7 the same.
3. **One undo.** Undo after Mic up gives back exactly the kit before, including a reused console it had resized. Task 11: `test_mic_up_is_one_undo_step`.
4. **Locked pieces.** Mic up never changes a locked piece. A locked console is not resized; the channels warning shows instead. Clipping a mic to a locked drum is allowed, because it doesn't move the drum. Task 11: `test_mic_up_leaves_locked_pieces_as_they_are`.
5. **A small practice room.** The console's first spot, 1 m to the side, falls outside the walls. It tries the other side, then behind the kit. If none fits, it is skipped and named in the message. Task 11: `test_console_finds_a_spot_inside_a_small_room`.

---

### Task 1: Sound category, drum hoops and surface radius

**Files:**
- Modify:
  - `src/core/socket.gd`, `src/core/part_registry.gd`, `src/core/kit_mirror.gd`, `src/ui/catalog_panel.gd`, `src/ui/properties_panel.gd`, `src/planning/parts_list.gd`;
  - `tests/unit/test_catalog_conformance.gd` (the centre-plane rule, below);
  - `src/catalog/drums/drum_common.gd`, and the drums listed below;
  - `src/catalog/cymbals/*.gd`, for the strike point radius.
- Test: `tests/unit/test_sound_hoops.gd` (new)

**Interfaces:**
- Produces, in `Socket`:
  - `const HOOP := "drum-hoop"` and `const MIC_CLIP := "mic-clip"`, both added to `KINDS`.
  - `static func hoop(p_id: String, p_label: String, centre: Vector3, radius: float, up: Vector3 = Vector3.UP) -> Socket`: capacity −1, and `length()` is TAU × radius.
  - `pose(along)` for a hoop: the point at angle θ = along × TAU round the ring. θ = 0 is on the frame's +Z, and θ grows toward its +X, where the frame is `Socket.frame(centre, up)`. The basis has Y = `up`, Z pointing out from the centre, and X = Y × Z.
  - `pose` is worked out from the angle, not from a polyline. `points()` gives the ring as 48 points, closed, for the markers that draw tubes.
  - `is_tube()` is true for `TUBE` and `HOOP`. `along` is 0..1 round the ring, as it is 0..1 along a tube.
- Produces, in `KitMirror`: an item on a HOOP socket gets `along` → `fposmod(1.0 - along, 1.0)`, as well as today's spin and socket-pair swap.
- Produces, in the Edit panel: an item on a HOOP socket shows "Around the hoop" in degrees, 0–360 (along × 360), in place of "Position on tube".
- Produces, in `test_catalog_conformance.gd`'s `test_sockets_lie_on_the_centre_plane_or_have_a_mirror`: a HOOP socket counts as on the plane when its centre (pose(0) origin − radius × basis.z) and its up (basis.y) have |x| < 1e-5. A hoop on the plane is mirror-symmetric even though its points are not on it.
- Produces, on strike points: every hand strike point of a "drums" or "cymbals" type has `"radius"`, the radius of the head or cymbal it is on. For a flat face such as the cajon, it is half the face's width.
  - `DrumCommon.batter_strike` sets it.
  - `DrumCommon.strike` gains a last argument `radius := 0.0`.
- Produces, on drums: a hoop socket at the batter head's top hoop.
  - Its id is `"hoop"`, or `"hoop_1"`, `"hoop_2"`… in strike point order for pieces with several heads. Mirror pairs use `with_mirror`.
  - Types: `snare_drum`, `side_snare`, `rack_tom`, `floor_tom`, `cocktail_drum` (top head), `gong_drum`, `roto_tom`, `timbales`, `tube_toms`, `marching_snare`, `marching_tenors`, `marching_bass`, `surdo`, `repinique`, `caixa`, `cuica`, `conga`, `bongos`.
  - No other type gets one.
- Produces: `"sound": "Sound"` in `CatalogPanel.CATEGORY_NAMES` and `PartsList.CATEGORY_NAMES`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_sound_hoops.gd`:

```gdscript
func test_hoop_pose_goes_round_the_ring() -> void:
	var s := Socket.hoop("hoop", "Hoop", Vector3(0, 0.1, 0), 0.18)
	assert_true(s.is_tube())
	assert_eq(s.capacity, -1)
	assert_near(s.length(), TAU * 0.18, 1e-6)
	var p0 := s.pose(0.0)
	assert_vec_near(p0.origin, Vector3(0, 0.1, 0.18), 1e-5)
	assert_vec_near(p0.basis.y, Vector3.UP, 1e-5)
	assert_vec_near(p0.basis.z, Vector3(0, 0, 1), 1e-5)
	assert_vec_near(s.pose(0.25).origin, Vector3(0.18, 0.1, 0), 1e-5)
	assert_vec_near(s.pose(0.25).basis.z, Vector3(1, 0, 0), 1e-5)

func test_hooped_drums_have_a_hoop_at_each_batter_head() -> void:
	# For every type listed in Task 1: at defaults it has ≥ 1 HOOP socket, and
	# each hoop's centre (pose(0) origin minus radius × basis.z) is within 1 cm
	# of a hand strike point's pos, with its radius within 1.5 cm of that
	# point's "radius".

func test_other_types_have_no_hoop() -> void:
	# Every other registered type has no HOOP socket.

func test_mirroring_a_hoop_mount_goes_round_the_other_way() -> void:
	# Rock 5-piece's snare with a drum_rim_clip on "hoop" at along 0.25: after
	# KitMirror.mirrored, the clip's along is 0.75 and its world origin is the
	# old one with x negated (within 1 mm).

func test_hand_strike_points_of_drums_and_cymbals_have_a_radius() -> void:
	for t in PartRegistry.all():
		if t.category in ["drums", "cymbals"]:
			for sp in t.strike_points(t.defaults()):
				if sp["limb"] == "hand":
					assert_true(float(sp.get("radius", 0.0)) > 0.0, "%s %s" % [t.id, sp["id"]])

func test_sound_sits_between_electronics_and_room() -> void:
	assert_eq(PartRegistry.CATEGORY_ORDER, ["drums", "cymbals", "hardware", "percussion", "electronic", "sound", "room"])
	assert_eq(CatalogPanel.CATEGORY_NAMES["sound"], "Sound")
	assert_eq(PartsList.CATEGORY_NAMES["sound"], "Sound")
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh sound_hoops`
  - Expected: FAIL. `Socket.hoop` does not exist.
- [ ] **Step 3: Implement** the interfaces above.
  - Hoop sockets are tube-like, so the existing tube code paths accept them. These are KitStore's along handling, PlanAdd's tube spots, the socket markers and the properties panel's along slider.
  - Check each `is_tube()` caller treats `along` as a fraction round the ring.
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh sound_hoops`, then the whole suite.
  - Expected: ALL TESTS PASSED, `test_normal_unchanged.gd` included without edits.
- [ ] **Step 5: Commit** "Sound category, drum hoops and surface radius".

---

### Task 2: Microphones

**Files:**
- Create: `src/catalog/sound/sound_common.gd`, `src/catalog/sound/microphones.gd`
- Modify: `src/catalog/catalog.gd`, `src/catalog/drums/sub_kick.gd`
- Test: `tests/unit/test_microphones.gd` (new)

**Interfaces:**
- Produces, in `class_name SoundCommon`:
  - `static func plug_params() -> Array[ParamDef]`, in group "Plugged in":
    - `ParamDef.ref("plug", "Plugged into", ["stage_box", "mixing_console"])`;
    - `ParamDef.number("input", "Input", "count", 1, 64, 1, 1)`.
- Produces, in `class_name Microphone extends PartType`:
  - `_init(type_id := "instrument_mic")`, with a `CONFIGS` entry for each of the six mic ids in Global Constraints. All are category "sound", subcategory "Microphones".
  - Mounting:
    - `clip_on_drum_mic` has `mounts_on [Socket.HOOP]`.
    - The rest have `[Socket.MIC_CLIP]`.
  - Default holders are left empty here. Task 3 sets them once the stands exist, because the conformance suite requires a mic's holder type to be registered.
  - Settings:
    - Clip-held mics have "tilt" (deg, −90 to 90, 0 to start). Their `mount_offset` turns them about local X by the tilt, so tilt 0 points the front along the clip's axis.
    - The pencil condenser adds "length" (cm, 12–21.5, 16 to start).
    - The clip-on drum mic has "tilt" (deg, 0–90, 30 to start; pre-flight said 45, see ledger): how far its head aims down from level, toward the drum's centre.
    - Every mic adds `SoundCommon.plug_params()`.
  - `func front(p: Dictionary) -> Dictionary` returns `{"pos": Vector3, "dir": Vector3}` in the item's own space, `dir` a unit vector:
    - end-address clip-held mics: pos on +Y at the grille's tip, dir +Y;
    - the large-diaphragm condenser (side-address): dir +Z at the body's middle;
    - the clip-on: its head centre on the built-in arm, 0.05 up and 0.03 out (+Z) from the hoop point, so the mic stays clear of the stick zone on toms down to 6 in. The front is that centre moved half the body's length along dir, with dir = (0, −sin tilt, −cos tilt), down and in toward the drum.
  - `func cable_anchor(p)` returns the mic's tail.
  - `static func is_mic(type_id: String) -> bool`: the six ids and `"sub_kick"`.
- Produces, on `SubKick`: `SoundCommon.plug_params()` and a cable anchor at the back of its shell. `Microphone.is_mic("sub_kick")` is true.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_microphones.gd`. Read the built model's size with the AABB helper used in `test_core_hardware.gd`:

```gdscript
func test_mic_sizes_are_true_to_scale() -> void:
	# instrument_mic: 0.157 ± 0.005 long, 0.032 ± 0.003 across
	# vocal_mic: 0.162 ± 0.005 long, 0.051 ± 0.003 across
	# kick_mic: 0.150 ± 0.005 long, 0.095 ± 0.005 across
	# pencil_condenser: length param 16 → 0.160 ± 0.005, 21.5 → 0.215 ± 0.005, 0.021 ± 0.002 across
	# large_diaphragm_condenser: body 0.200 ± 0.005 long, 0.056 ± 0.003 across, mount 0.100 ± 0.008 across
	# clip_on_drum_mic: body 0.055 ± 0.004 long, 0.035 ± 0.003 across

func test_every_mic_is_in_the_sound_section_and_plugs_in() -> void:
	for id in ["kick_mic", "instrument_mic", "clip_on_drum_mic", "vocal_mic", "pencil_condenser", "large_diaphragm_condenser"]:
		var t := PartRegistry.get_type(id)
		assert_eq(t.category, "sound")
		assert_eq(t.subcategory, "Microphones")
		var keys := t.params.map(func(d: ParamDef) -> String: return d.key)
		assert_has(keys, "plug")
		assert_has(keys, "input")
		assert_true(Microphone.is_mic(id))
		assert_false(Importance.playable(id), "mics have no strike points, so no importance")
	assert_true(Microphone.is_mic("sub_kick"))
	assert_false(Microphone.is_mic("snare_drum"))

func test_front_is_a_unit_direction_at_the_grille() -> void:
	# For each mic at defaults: front().dir is unit length; front().pos is on the
	# model's AABB surface within 1 cm; end-address dir is +Y, the large-diaphragm +Z.

func test_clip_on_at_its_default_tilt_aims_near_the_head_centre() -> void:
	# A clip_on_drum_mic at default params on the "hoop" of the Rock kit's snare,
	# each rack tom and the floor tom, at along 0.5: the angle between its world
	# front dir and (head centre − front pos) is under 25°.
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh microphones`
  - Expected: FAIL. `Microphone` is not declared.
- [ ] **Step 3: Implement** the mics and register them in `Catalog._types()`, after the electronics.
  - High detail adds the grille mesh, the XLR socket ring at the tail and the clip's thumb screw. Normal is simple cylinders and spheres.
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh microphones`, then the conformance tests (`catalog_conformance`, `high_detail_conformance`, `detail_budget`).
  - Expected: PASS.
- [ ] **Step 5: Commit** "Microphones".

---

### Task 3: Mic stands, the rim clip, and mics on drums

**Files:**
- Create: `src/catalog/sound/mic_stands.gd`, `src/catalog/sound/rim_clip.gd`
- Modify: `src/catalog/catalog.gd`, `src/catalog/sound/microphones.gd` (default holders), `src/planning/overlap.gd`
- Test: `tests/unit/test_mic_holders.gd` (new)

**Interfaces:**
- Produces, in `class_name MicStand extends PartType`:
  - `_init(type_id := "boom_mic_stand")`, with a config for each of the four stand ids in Global Constraints, in subcategory "Mic stands & clips".
  - Settings: "height", plus for boom stands "boom_length", "boom_angle" (0 = up, 90 = level, up to 135, 90 to start) and "boom_direction" (−180..180, 0, mirrored "negate").
  - The overhead stand adds "counterweight" (true).
  - Tripod legs come from `HardwareCommon.leg_params`, plus the finish.
  - **The "clip" socket**, kind `MIC_CLIP`:
    - boom stands: at pivot + `HardwareCommon.arm_dir(boom_angle, boom_direction)` × boom length, with that as its axis;
    - the round base: at the top of the tube, with axis UP.
  - `func cable_path(p: Dictionary) -> PackedVector3Array`: local points from the clip down the boom and the tube to the floor (y = 0).
- Produces, in `class_name RimClip extends PartType`, id `drum_rim_clip`, "Drum rim clip":
  - It mounts on `[Socket.HOOP]`.
  - Settings: "arm_length" (cm, 8–15, 10) and "arm_lean" (deg, 0–90, 45; 0 = upright, 90 = flat over the head).
  - The arm starts 0.01 up from the hoop point and runs along (0, cos lean, +sin lean) in the hoop frame: up, and out away from the drum.
  - Its "clip" `MIC_CLIP` socket is at the arm's end, on a swivel. Its basis has Y pointing horizontally in toward the drum's centre (−Z of the hoop frame), Z up and X = Y × Z. So a mic at tilt 0 points level at the centre, and the mic's tilt and spin aim it down.
  - `func cable_path(p) -> PackedVector3Array`: the clip, then the clamp.
- Produces, in `Microphone`, the default holders:
  - `kick_mic` comes on a `short_boom_mic_stand`.
  - `vocal_mic` comes on a `round_base_mic_stand`.
  - `instrument_mic`, `pencil_condenser` and `large_diaphragm_condenser` come on a `boom_mic_stand`.
  - `clip_on_drum_mic` has none.
- Produces, in `Overlap.pairs`: a pair is skipped when one piece is a Sound piece mounted, through any chain of mounts, on the other. So a mic on a rim clip is never "through" its drum.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_mic_holders.gd`:

```gdscript
func test_stand_ranges_match_the_spec() -> void:
	# For each stand id: height min/max/default as in Global Constraints;
	# boom_length the same; overhead has counterweight; round base has no boom params.

func test_boom_clip_is_at_the_boom_tip() -> void:
	var t := PartRegistry.get_type("boom_mic_stand")
	var p := t.defaults()
	var clip := _socket(t, p, "clip")
	assert_vec_near(clip.pose(0.0).origin, Vector3(0, 1.20, 0) + HardwareCommon.arm_dir(90, 0) * 0.70, 1e-4)
	assert_vec_near(clip.pose(0.0).basis.y, HardwareCommon.arm_dir(90, 0), 1e-4)

func test_cable_path_runs_down_to_the_floor() -> void:
	# For each stand at defaults: cable_path starts at the clip's origin, ends at
	# y = 0, and no point is higher than the one before it.

func test_rim_clip_on_a_snare_holds_the_mic_over_the_rim() -> void:
	# Rock 5-piece's snare with a drum_rim_clip on "hoop" at along 0.5 (KitBuilder):
	# the clip socket's world point is above the hoop's height and outside the
	# hoop radius; its axis is level (|y| < 1e-4) and points at the drum's centre.

func test_mics_on_rim_clips_do_not_count_as_through_their_drum() -> void:
	# The snare from above with a rim clip and an instrument mic on it: no
	# Overlap.check entry names the snare together with the clip or the mic.

func test_adding_a_mic_from_the_catalog_brings_its_stand() -> void:
	# Through PlanAdd as the catalog does: "instrument_mic" on an empty floor adds
	# a boom_mic_stand with the mic on its "clip".

func test_default_holders() -> void:
	assert_eq(PartRegistry.get_type("kick_mic").default_holder, "short_boom_mic_stand")
	assert_eq(PartRegistry.get_type("vocal_mic").default_holder, "round_base_mic_stand")
	assert_eq(PartRegistry.get_type("instrument_mic").default_holder, "boom_mic_stand")
	assert_eq(PartRegistry.get_type("clip_on_drum_mic").default_holder, "")

func test_tilt_turns_the_front_about_the_clip() -> void:
	# A boom mic stand with an instrument mic mounted (KitBuilder): tilt 0 → the
	# world front dir equals the clip axis; tilt 30 → 30° ± 0.5° from it.
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_holders`
  - Expected: FAIL. `MicStand` is not declared.
- [ ] **Step 3: Implement** the stands, the rim clip and the overlap rule.
  - Reuse `HardwareCommon.base_and_tubes`, `StandKit.tripod` and `StandKit.boom`.
  - Build the round base's disc as a flat cylinder, 25 cm across.
  - Register the types in `Catalog._types()` after the mics.
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_holders`, then the whole suite.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "Mic stands and the drum rim clip".

---

### Task 4: Consoles, stage boxes and DI boxes

**Files:**
- Create: `src/catalog/sound/console.gd`, `src/catalog/sound/stage_box.gd`, `src/catalog/sound/di_box.gd`
- Modify: `src/catalog/catalog.gd`, `src/catalog/electronic/pads.gd`
- Test: `tests/unit/test_sound_gear.gd` (new)

**Interfaces:**
- Produces, in `class_name MixingConsole extends PartType` (id `mixing_console`):
  - `const CHANNELS := [6, 8, 12, 16, 24, 32, 48, 64]`, and `const SIZES` with channels → `Vector2(width, depth)` from Global Constraints.
  - The "channels" setting is a choice of `[["6", "6 channels"], …]`, "16" to start. "height" is cm, 70–100, 80 to start.
  - `static func channels(p: Dictionary) -> int`.
  - The description says "channels (tracks)".
  - The engineer stands on its +Z side, facing −Z.
  - `cable_anchor` is the middle of its −Z edge at working height.
  - `parts_label` is "Mixing console, 16 channels".
- Produces, in `class_name StageBox` (id `stage_box`):
  - `const INPUTS := [8, 16, 32, 48]`.
  - The "inputs" choice is `[["8", "8 inputs"], …]`, "16" to start. `ParamDef.ref("console", "Console", ["mixing_console"])`.
  - `static func inputs(p) -> int`.
  - `cable_anchor` is the front panel's middle.
  - `parts_label` is "Stage box, 16 inputs".
- Produces, in `class_name DiBox` (id `di_box`):
  - "style" is a choice of `[["mono", "Mono"], ["stereo", "Stereo"]]`, "mono" to start.
  - `ParamDef.ref("source", "Source", ["drum_module", "multi_pad"])`, plus `SoundCommon.plug_params()`.
  - `static func width(p) -> int` is 1 or 2.
  - `parts_label` is "DI box, mono" or "DI box, stereo".
- All three are subcategory "Consoles, stage boxes & DI", `mounts_on ["floor"]`, `in_footprint = false`.
- Produces, in `ElectronicPad`: `cable_anchor` for `drum_module` and `multi_pad`, at the back panel's middle. That way `Cables.links` draws the DI's source cable.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_sound_gear.gd`:

```gdscript
func test_console_sizes_follow_the_channels() -> void:
	# For each CHANNELS value: the built model's top (desk) width and depth are
	# SIZES[c] ± 0.02; the working surface is at height ± 0.02.

func test_stage_box_sizes() -> void:
	# 8 → 0.30×0.10×0.20, 16 → 0.48×0.13×0.30, 32 → 0.48×0.27×0.35, 48 → 0.48×0.40×0.40 (± 0.01).

func test_di_box_sizes_and_width() -> void:
	# mono 0.11×0.05×0.09, stereo 0.20×0.05×0.09 (± 0.005); width 1 and 2.

func test_channels_and_inputs_read_the_choice() -> void:
	assert_eq(MixingConsole.channels({"channels": "24"}), 24)
	assert_eq(StageBox.inputs({"inputs": "48"}), 48)

func test_gear_is_off_the_footprint_and_labelled() -> void:
	# in_footprint false for all three; parts labels "Mixing console, 16 channels",
	# "Stage box, 16 inputs", "DI box, mono" in a cm kit.

func test_a_di_box_gets_a_cable_from_its_source() -> void:
	# Hybrid starter kit plus a di_box on the floor with source = the drum module:
	# Cables.links has one link between them.
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh sound_gear`
  - Expected: FAIL. `MixingConsole` is not declared.
- [ ] **Step 3: Implement** the three types.
  - **Consoles:** High detail adds the fader rows, the knob columns, and the screen on the digital sizes. Normal is the top panel with simple fader strips.
  - **Stage boxes:** the front panel shows a grid of round XLR inputs, one per input.
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh sound_gear`, then the whole suite.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "Mixing consoles, stage boxes and DI boxes".

---

### Task 5: Plugging in

**Files:**
- Create: `src/sound/patch.gd`
- Modify: `src/core/kit_store.gd` (`try_add`), `src/planning/kit_warnings.gd`, `src/geometry/cables.gd`, `src/ui/properties_panel.gd`
- Test: `tests/unit/test_patch.gd` (new)

**Interfaces:**
- Produces, in `class_name Patch`:
  - `const PLUG_KEYS := ["plug", "console"]`.
  - `static func sources(doc: Dictionary) -> Array[Dictionary]` returns `{"id", "to", "input": int, "width": int}` for every item with a "plug" setting.
    - "to" is "" when the plug is empty or names a piece that isn't a stage box or console in the kit.
  - `static func size_of(doc, id: String) -> int`: a stage box's inputs or a console's channels, else 0.
  - `static func console_inputs(doc, console_id: String) -> int`: every input plugged into it directly, plus everything plugged into stage boxes whose "console" is it. A stereo DI counts 2.
  - `static func free_input(doc, target_id: String, width := 1) -> int`: the first n with n…n+width−1 free and within the size, else 0.
  - `static func auto_plug(doc, world, id: String) -> Dictionary`:
    - with a stage box in the kit: `{"plug": the nearest, "input": its free_input}`;
    - else with a console: the same for the nearest console;
    - else `{"plug": ""}`.
  - `static func target_label(doc, id: String) -> String`: "Stage box 1", "Stage box 2"… or "Console", "Console 2"… in kit order. The number is shown only when there is more than one of that kind.
  - `static func warnings(doc) -> Array[Dictionary]`, with kinds "channels", "busy_input" and "missing_input", and the Global Constraints copy. `ids` are the sources involved and their target.
- Produces, in `KitStore.try_add`: each new item whose type has a "plug" setting, when its spec params have no "plug" key, gets `Patch.auto_plug` on the work copy. `KitWorld.compute(work)` runs once per batch, only when such an item is present.
- Produces, in `KitWarnings.compute`: `Patch.warnings(doc)` appended.
- Produces, in `Cables.links`: ref settings whose key is in `Patch.PLUG_KEYS` are skipped. Those cables are `MicCables`' (Task 6).
- Produces, in `PropertiesPanel._ref_choices`: for a key in `PLUG_KEYS`, the empty choice reads "Not plugged in", and targets are named by `Patch.target_label`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_patch.gd`:

```gdscript
func test_a_new_mic_plugs_into_the_nearest_stage_box() -> void:
	# A kit with two stage boxes, at x = -2 and x = 3. A boom_mic_stand plus an
	# instrument_mic added at x = 2.5 through store.add_items is plugged into the
	# x = 3 box at input 1. A second mic at the same spot gets input 2.

func test_without_a_stage_box_it_plugs_into_the_console() -> void:

func test_with_nothing_to_plug_into_it_stays_unplugged() -> void:

func test_console_inputs_count_through_stage_boxes_and_stereo_dis() -> void:
	# A console, one stage box with "console" set to it, 5 mics in the box, 1 mic
	# straight into the console and a stereo DI in the box: console_inputs == 8.

func test_channel_warning() -> void:
	# A 6-channel console with 8 inputs: one warning with message
	# "8 inputs, but the console has 6 channels."

func test_busy_and_missing_input_warnings() -> void:
	# Two mics on input 5 of a 16-input box: "Two cables in input 5 of the stage box."
	# A mic on input 20 of it: "Input 20 isn't on the 16-input stage box."
	# A mic on input 7 of a 6-channel console: "Input 7 isn't on the 6-channel console."

func test_removing_the_stage_box_unplugs_its_mics() -> void:
	# Review Focus 1: remove the box; sources() gives "to" == "" for its mics;
	# warnings() has no entry for them; nothing errors.

func test_target_labels() -> void:
	# One box: "Stage box"; two: "Stage box 1", "Stage box 2"; one console: "Console".
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh patch`
  - Expected: FAIL. `Patch` is not declared.
- [ ] **Step 3: Implement** the interfaces above.
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh patch`, then the whole suite. The remote hi-hat cable tests must pass unchanged.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "Plugging mics and DI boxes into stage boxes and consoles".

---

### Task 6: Mic cables: paths, lengths, drawing and the parts list

**Files:**
- Create: `src/sound/mic_cables.gd`
- Modify: `src/scene/kit_view.gd`, `src/planning/parts_list.gd`, `src/ui/parts_list_dialog.gd`
- Test: `tests/unit/test_mic_cables.gd` (new)

**Interfaces:**
- Produces, in `class_name MicCables`:
  - `const XLR_M`, `XLR_FT`, `SNAKE_M` and `SNAKE_FT`: arrays of floats from Global Constraints.
  - `const SLACK := 0.10` and `const EXTRA_M := 0.3`.
  - `static func runs(doc: Dictionary, world: Dictionary) -> Array[Dictionary]` returns `{"kind": "xlr" | "snake", "from", "to", "points": PackedVector3Array, "length": float (m, with slack), "standard": float, "unit": "m" | "ft"}`:
    - one "xlr" run per plugged source with a target;
    - one "snake" run per stage box with a console.
    - Orphans and unknown types are skipped.
  - `static func standard(length_m: float, kind: String, display: String) -> float`: in m for a cm kit and ft for an inch kit.
  - `static func down_path(doc, world, id: String) -> PackedVector3Array`. It starts at the source's cable anchor, then:
    - each mount's socket point up its mount chain;
    - the root's `cable_path` if the root is a stand (`MicStand`);
    - finally straight down to the floor (`KitWorld.surface_height` + 0.01).
  - `static func build(run: Dictionary) -> Node3D`:
    - XLR: black, radius 0.003;
    - snake: orange `#e07020`, radius 0.0025;
    - High detail: smooth, with a connector at each end, as `Cables.build` does.
  - `static func label(run: Dictionary, display: String) -> String`: "XLR mic cable, 5 m" or "Digital snake (Cat5 / fibre reel), 30 m".
- **A run's points** are `down_path` of the source, then along the floor in a straight line to the floor under the target's anchor, then up to that anchor.
- **A snake on a stage** goes from the box down to the stage top, then to the stage's front edge at the point nearest the console, down to the audience floor, and on to the console.
- Produces, in `PartsList`:
  - `static func rows(doc: Dictionary, world: Dictionary = {}) -> Array[Dictionary]`. It works the world out when it isn't given, and adds cable rows in category "Sound":
    - XLR and snake rows from `MicCables`;
    - "Instrument cable, {length}" for each `Cables.links` link that has a DI box at either end, rounded to the XLR list.
  - Existing callers keep working.
- Produces, in `KitView`: the mic cables are drawn with the other cables, rebuilt when the kit changes.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_mic_cables.gd`:

```gdscript
func test_standard_lengths_round_up() -> void:
	assert_eq(MicCables.standard(4.2, "xlr", "cm"), 5.0)
	assert_eq(MicCables.standard(31.0, "xlr", "cm"), 40.0)
	assert_eq(MicCables.standard(4.2, "xlr", "in"), 15.0)
	assert_eq(MicCables.standard(16.0, "snake", "cm"), 30.0)
	assert_eq(MicCables.standard(101.0, "snake", "in"), 350.0)

func test_a_stand_mic_cable_goes_down_then_along_the_floor() -> void:
	# A boom stand mic plugged into a stage box 3 m away: points[0] is the mic's
	# anchor; no point is higher than the one before until the floor is reached;
	# the floor points are at surface height + 0.01; the last point is the box's
	# anchor; length == path length × 1.10 + 0.3.

func test_a_rim_clip_cable_never_rises_above_the_mic() -> void:
	# A rim-clip mic on the Rock kit's rack tom: every point is at or below points[0].y.

func test_a_snake_on_a_stage_crosses_the_stage_front() -> void:
	# Stage mode: a box on the stage, a console on the audience floor 8 m out.
	# The snake has a point on the stage's front edge at stage height, and one
	# below it at floor height.

func test_orphan_mics_are_skipped() -> void:
	# Review Focus 2: a mic whose clip's parent drum is removed, and a mic whose
	# plug names a snare: runs() has no run for them and nothing errors.

func test_parts_list_counts_cables_by_length() -> void:
	# Three mics needing 5 m in a cm kit and a snake needing 30 m: rows include
	# {"category": "Sound", "label": "XLR mic cable, 5 m", "qty": 3} and
	# {"category": "Sound", "label": "Digital snake (Cat5 / fibre reel), 30 m", "qty": 1}.
	# The same kit in inches reads "XLR mic cable, 15 ft".

func test_mic_cables_are_drawn() -> void:
	# KitView on a kit with two plugged mics has two mic cable nodes.
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_cables`
  - Expected: FAIL. `MicCables` is not declared.
- [ ] **Step 3: Implement** the interfaces above.
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_cables`, then the whole suite.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "Mic cables: paths, standard lengths, drawing, parts list".

---

### Task 7: The input list

**Files:**
- Create: `src/sound/input_list.gd`
- Modify: `src/planning/parts_list.gd` (exports), `src/ui/parts_list_dialog.gd`
- Test: `tests/unit/test_input_list.gd` (new)

**Interfaces:**
- Produces, in `class_name InputList`:
  - `const SHORT: Dictionary`: type id → short name. "kick_drum" is "Kick", "sub_kick" "Sub-kick", "snare_drum" "Snare", "side_snare" "Side snare", "hihat_cymbals" "Hi-hat" and "ride_cymbal" "Ride". Other types use their `parts_label`.
  - `static func pickup(doc, world, id: String) -> Dictionary` returns `{"piece": id or "", "label": String}`, checked in this order:
    1. A `vocal_mic` whose front line passes within 30° and 0.3 m of the throne's mouth (`BodyDims` "mouth", Task 11) is "Vocal".
    2. A mic whose front is higher than every cymbal strike point and whose dir has y < −0.5 is "Overhead L" or "Overhead R", by its side in the throne frame.
    3. Otherwise it picks up the piece with the strike point nearest its front's line (the perpendicular distance), within 30° of the line and 1 m of the front, labelled by the naming rules below.
    4. Otherwise "Room" when no strike point is within 1.5 m.
    5. Otherwise "nothing".
    - A DI box picks up its source's short name.
    - The sub-kick picks up "Sub-kick".
  - **Naming toms:**
    - `rack_tom`, `tube_toms`, `roto_tom`, `cocktail_drum` and `gong_drum` are "Tom 1", "Tom 2"… by diameter, smallest first. Equal diameters go left to right in the throne frame.
    - `floor_tom` is "Floor tom", or "Floor tom 1", "Floor tom 2"… when there are more than one.
  - `static func rows(doc, world) -> Array[Dictionary]` returns `{"id", "input": String, "picks_up", "mic", "held_by", "cable"}`, one per source:
    - "input" is "1", "3–4" for a stereo DI, or "—".
    - "held_by" is "Rim clip", "On the drum" (the clip-on), "Short boom", "Boom stand", "Overhead stand", "Round base" or "—".
    - "cable" is the run's standard length as "5 m" or "15 ft", or "not plugged in".
    - Plugged rows come first, ordered by target in kit order, then input. Unplugged rows come last.
  - `static func summary(doc) -> String`, from the Global Constraints copy.
- Produces, in `PartsList.to_text` and `to_csv`: an optional `inputs: Array = []`, written as an "Input list" section after the parts, one line per row with the page's columns. The parts list dialog passes `InputList.rows`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_input_list.gd`:

```gdscript
func test_a_mic_aimed_at_the_snare_picks_up_the_snare() -> void:
	# A boom stand mic whose front is 5 cm from the snare's batter centre, aimed at it: "Snare".

func test_toms_are_numbered_high_to_low() -> void:
	# Rock 5-piece: rim-clip mics on the 12 in rack tom, the 13 in rack tom and the floor tom
	# read "Tom 1", "Tom 2", "Floor tom".

func test_overheads_are_left_and_right_as_the_drummer_sees_them() -> void:
	# Two pencils 70 cm above the highest cymbal, aimed down, at throne-frame
	# x = -0.5 and x = 0.5: "Overhead L" and "Overhead R". After mirror_kit()
	# the same two mics read the other way round.

func test_room_and_nothing() -> void:
	# A mic 3 m from the kit: "Room". A mic 1.2 m from the snare, aimed away: "nothing".

func test_rows_order_and_columns() -> void:
	# Three mics on inputs 3, 1, 2 and one unplugged: inputs read "1","2","3","—" in that
	# order, and the unplugged row's cable is "not plugged in"; a stereo DI on input 5 reads "5–6".

func test_summary() -> void:
	# A 16-channel console fed by a 16-input box with 12 inputs used:
	# "12 of 16 console channels · 12 of 16 stage box inputs". Neither kind: "Nothing to plug into yet."

func test_orphan_and_unknown_sources_are_skipped() -> void:
	# Review Focus 2, as in Task 6: rows() skips them without errors.

func test_text_export_has_the_input_list() -> void:
	# PartsList.to_text(rows, "Kit", InputList.rows(...)) contains "Input list" and a line with "Kick".
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh input_list`
  - Expected: FAIL. `InputList` is not declared.
- [ ] **Step 3: Implement** the interfaces above.
  - Until Task 11 adds "mouth" to `BodyDims`, compute it here as `Vector3(0, seat + 0.405 * h, -0.07 * h)` in the throne frame, behind a helper Task 11 replaces.
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh input_list`, then the whole suite.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "The input list".

---

### Task 8: Stick zone and cymbal swing checks

**Files:**
- Create: `src/sound/mic_checks.gd`
- Modify: `src/planning/kit_warnings.gd`, `src/planning/arrangement_fix.gd`
- Test: `tests/unit/test_mic_checks.gd` (new)

**Interfaces:**
- Produces, in `class_name MicChecks`:
  - `const STICK_FRACTION := 0.8`, `const STICK_HEIGHT := 0.15`, `const SWING_MARGIN := 0.03` and `const SWING_HALF := 0.08`.
  - `static func is_mic_piece(t: PartType) -> bool`: true for mics and their holders (`Microphone`, `MicStand`, `RimClip`). False for consoles, stage boxes and DI boxes.
  - `static func check(doc, world) -> Array[Dictionary]` returns warnings of kind "stick_zone" and "cymbal_swing", using the Global Constraints copy and geometry.
    - Stick zones come from each "drums" item's hand strike points.
    - Swings come from each "cymbals" item's hand strike points, along the point's normal.
    - Each mic piece's world shapes (`ModelShapes`, as `Overlap` builds them) are tested against `ModelShapes.cylinder` zones with `Overlap.shapes_overlap`.
  - **The subject** of a warning:
    - for a mic: "{pickup label} mic" when it picks something up (for example "Snare mic" or "Hi-hat mic"), else its type name;
    - for a holder: the subject of the mic on it, else its type name.
- Produces, in `KitWarnings.compute`: `MicChecks.check` appended after `Patch.warnings`.
- Produces, in `ArrangementFix.find`: a candidate whose changed kit has a `MicChecks` warning (by kind and ids) that the current kit hasn't got is refused like a store refusal. The check runs only when the kit has a mic piece.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_mic_checks.gd`:

```gdscript
func test_a_mic_over_the_snare_is_in_the_sticks_way() -> void:
	# Rock 5-piece plus a boom stand instrument mic whose front is 5 cm above the
	# snare's centre: a "stick_zone" warning "Snare mic is where the sticks come down."

func test_a_mic_at_the_rim_is_clear() -> void:
	# The same mic moved to 4 cm above the head at 0.95 × radius, aimed at the
	# centre: no MicChecks warning.

func test_a_mic_under_a_cymbal_edge_can_be_hit() -> void:
	# A pencil on a short boom stand, 3 cm under the ride's edge, aimed at the hi-hat:
	# "Ride cymbal 20 in can swing into the Hi-hat mic." in an inch kit.

func test_consoles_and_boxes_are_not_checked() -> void:
	# A stage box placed inside a floor tom's stick zone gives no MicChecks warning
	# (Overlap still applies).

func test_a_fix_never_adds_a_mic_warning() -> void:
	# A kit where ArrangementFix.find for the crash's tip returns changes; put an
	# instrument mic where the crash would end up after them (inside its swing).
	# find now returns changes whose kit has no cymbal_swing warning, or [].

func test_checks_are_quick() -> void:
	# Metal double-kick with a rim-clip mic on every hooped drum and a kick mic on a
	# short boom per kick, placed by hand with KitBuilder: check + Patch.warnings
	# under 5 ms at reference speed (KitStats.timed, best of up to 7).
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_checks`
  - Expected: FAIL. `MicChecks` is not declared.
- [ ] **Step 3: Implement** the interfaces above.
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_checks`, then `arrangement`, then the whole suite.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "Stick zone and cymbal swing checks".

---

### Task 9: Aiming a mic, and building a change on a copy

**Files:**
- Create: `src/sound/mic_aim.gd`
- Modify: `src/core/kit_store.gd`
- Test: `tests/unit/test_mic_aim.gd` (new), `tests/unit/test_kit_store.gd`

**Interfaces:**
- Produces, in `class_name MicAim`:
  - `static func spin_tilt(socket_basis: Basis, dir: Vector3) -> Vector2`: (spin°, tilt°) such that `socket_basis * Basis(UP, spin) * Basis(RIGHT, tilt) * Vector3.UP == dir`. With d = socket_basisᵀ · dir, tilt = acos(d.y) and spin = atan2(d.x, d.z). When tilt > 90, returns `Vector2(NAN, NAN)`.
  - `static func on_boom(stand_type: String, foot: Vector2, mic_type: String, target: Vector3, dir: Vector3, env: Dictionary) -> Dictionary` returns `{"stand": {"placement", "params"}, "mic": {"params", "spin"}}`, so the mic's front sits at `target` aiming along `dir`. It returns `{}` when no setting in range does it. End-address mics only.
    - The clip point is C = target − dir × the front's distance from the clip.
    - The stand's rot_y is 0, and its boom direction heads from the foot to C.
    - For boom angles in the order 90, 75, 105, 60, 120, 45, 135:
      - boom length = horizontal distance ÷ sin(angle);
      - pivot height = C.y − boom length × cos(angle) − the floor height at the foot;
      - take the first angle with both in range and a valid `spin_tilt`.
  - `static func on_rim(doc: Dictionary, world: Dictionary, drum_id: String, socket_id: String, along: float, mic_type: String, aim_at: Vector3) -> Dictionary`:
    - for the clip-on: `{"mic": {"placement", "params"}}`, with the tilt that best aims at `aim_at`, clamped to 0–90;
    - otherwise: `{"clip": {"placement", "params"}, "mic": {"params", "spin"}}`. The caller gives the front's spot as `front_at` (a new last argument, `front_at := Vector3.INF`, used only for clip-held mics). The clip point is C = front_at − dir × the front's distance from the clip, with dir toward `aim_at`. In the hoop frame at `along`, C's outward and upward offsets from the arm's start give arm_length = |(out, up)| and arm_lean = atan2(out, up). The mic's spin and tilt come from `spin_tilt`.
    - `{}` when arm_length is outside 8–15 cm, arm_lean outside 0–90°, or the tilt out of range.
- Produces, in `KitStore`:
  - `func try_add(specs: Array, updates: Dictionary = {}, find_room: bool = false, base: Dictionary = {}) -> Dictionary`: as today, but working on `base` when it isn't empty.
  - `func commit(work: Dictionary) -> void`: one undo step that makes `work` the kit and emits `changed("items")`. Only for a copy built from the current kit through `try_add` or `with_changes`. It does nothing when `work == doc`.

- [ ] **Step 1: Write the failing tests:**

```gdscript
# tests/unit/test_mic_aim.gd
func test_spin_tilt_points_the_front_along_dir() -> void:
	# For a few socket bases and dirs within 90° of the socket's Y: building the
	# basis from the returned spin and tilt maps UP to dir within 1e-4.

func test_on_boom_puts_the_front_on_target() -> void:
	# boom_mic_stand at foot (0.8, 0.2), instrument_mic, target (0.2, 0.75, -0.1),
	# dir toward (0, 0.62, -0.1): a doc with the returned stand and mic, worked out
	# with KitWorld.compute, has the mic's world front pos within 5 mm of target
	# and dir within 1°.

func test_on_boom_out_of_reach_is_empty() -> void:
	# A target 3 m from the foot: {}.

func test_on_rim_aims_at_the_head_centre() -> void:
	# The Rock snare, "hoop", along 0.5, instrument_mic, aim_at = batter centre,
	# front_at = 0.04 above the head at 0.9 × radius on that side: after adding
	# clip and mic, the mic's front is within 5 mm of front_at and its dir points
	# at the centre within 2°.

# tests/unit/test_kit_store.gd
func test_try_add_on_a_base_and_commit_is_one_undo_step() -> void:
	# r1 = try_add(stand+mic specs); r2 = try_add(other specs, {}, false, r1["work"]);
	# commit(r2["work"]): both groups are in the kit; undo() gives back the kit before r1.
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_aim` and `kit_store`
  - Expected: FAIL. `MicAim` is not declared, and `commit` is missing.
- [ ] **Step 3: Implement** the interfaces above.
- [ ] **Step 4: Run the tests.**
  - Run: both filters, then the whole suite.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "Aiming mics; building a change on a copy".

---

### Task 10: Mic up the kit: the mics

**Files:**
- Create: `src/sound/mic_up.gd`
- Test: `tests/unit/test_mic_up.gd` (new)

**Interfaces:**
- Produces, in `class_name MicUp`:
  - `const EVERY := "every"` and `const BASICS := "basics"`.
  - `static func targets(doc, world, choice: String) -> Array[Dictionary]` returns `{"piece": id, "rule": String}` in input order, skipping pieces some mic already picks up (`InputList.pickup`).
    - Overheads are skipped when an "Overhead L" and an "Overhead R" exist.
    - Rules: "kick", "snare", "tom", "hihat", "overhead_l", "overhead_r", "hand", "di", "sub_kick", "vocal".
  - `static func plan(store: KitStore, world: Dictionary, choice: String, vocal: bool) -> Dictionary` returns `{"work", "placed": int, "skipped": PackedStringArray (pieces' parts labels), "ids": PackedStringArray}`.
  - `static func run(store, world, choice, vocal) -> Dictionary`: `plan`, then `store.commit(work)`, with "message" added (`message`).
  - `static func message(r: Dictionary) -> String`, from the Global Constraints copy.
- **Rules** (spec, What goes where), each solved with `MicAim`:
  - **kick:** a `kick_mic` on a `short_boom_mic_stand`, front 0.05 out from the front head's centre on the drum's axis, aimed at it.
  - **snare** (also `side_snare`): an `instrument_mic` on a `drum_rim_clip`, front 0.04 above the head at 0.9 × radius, aimed at the centre.
  - **tom** (`rack_tom`, `floor_tom`, `tube_toms`, `roto_tom`, `timbales`, `cocktail_drum`, `gong_drum`): a `clip_on_drum_mic` on the hoop, aimed at the centre. Timbales get one mic, on the first hoop, aimed at the midpoint of their two heads. Tube toms get one per tube.
  - **hihat:** a `pencil_condenser` on a `boom_mic_stand`, front 0.12 above the top cymbal at 0.6 × its radius, on the half away from the drummer, aimed straight down.
  - **overhead_l/r:** a `pencil_condenser` each on an `overhead_boom_stand`, front 0.70 above the highest cymbal strike point (0.60–0.80 allowed), over the left and right halves, aimed down at the kit.
    - The two fronts' distances to the snare's batter centre differ by under 0.02.
    - The stands' feet are outside `Footprint` as it was before Mic up.
  - **hand** (hand, world and orchestral drums: every "drums" type not covered above, bongos and congas included): an `instrument_mic` on a `short_boom_mic_stand` when the head is under 0.9 m high, else a `boom_mic_stand`, aimed at the head's centre.
    - The front is at the head's rim (1.0 × radius from its centre, on the side the stand is on) and 0.10 out along the head's normal. That keeps it out of the stick zone.
    - A piece with two heads (bongos) gets one mic: the front 0.10 out along the normal from the midpoint between the two heads' centres, aimed at that midpoint.
  - Cymbals, gongs, chimes and the percussion category get nothing (the overheads cover them).
  - **basics** is only kick, snare, overhead_l and overhead_r, plus "di" (Task 11).
- **Spots:**
  - Rim clips start on the far side from the drummer and go round in 15° steps both ways (the `along` values).
  - Stand feet start at the rule's spot, then go round the miked piece's centre in 15° steps both ways, up to 180°.
  - A spot is taken when all of these hold:
    - `store.try_add(specs, {}, false, work)` gives reason "";
    - `MicChecks.check` of the result has no entry the work before lacks;
    - `RoomFit.warnings` has no new entry.
  - A piece with no spot goes in "skipped".
- **Speed:** `plan` on "Metal double-kick", EVERY, takes under 3000 ms at reference speed.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_mic_up.gd`:

```gdscript
func test_every_drum_on_every_starter_kit_gets_a_mic() -> void:
	# For each StarterKits.names(): run EVERY; every drum target (kick, snares, toms,
	# hand drums) is picked up by exactly one mic or named in skipped; skipped is
	# empty for the five starter kits; two overheads exist.

func test_mic_up_passes_every_check() -> void:
	# For each starter kit, after run: Overlap.check pairs are a subset of the pairs
	# before; MicChecks.check is empty; RoomFit.warnings has nothing new.

func test_kick_mic_is_5_cm_off_the_front_head() -> void:
func test_snare_mic_is_at_the_rim_above_the_head() -> void:
	# front 0.03–0.05 above the head, horizontally 0.75–1.05 × radius from its centre,
	# aimed within 15° of the centre.
func test_hihat_mic_is_12_cm_above_on_the_far_side() -> void:
func test_overheads_are_equidistant_from_the_snare() -> void:
	# |d(L, snare) - d(R, snare)| < 0.02; both 0.60–0.80 above the highest cymbal;
	# stand feet outside the footprint before mic up.

func test_basics_places_four_mics() -> void:
	# Rock 5-piece, BASICS: 4 mics: Kick, Snare, Overhead L, Overhead R.

func test_running_it_again_adds_nothing() -> void:
	# Second run: placed 0, message "Every piece already has a mic."

func test_it_keeps_the_mics_already_there() -> void:
	# A hand-placed snare mic is kept (same id, same params); the snare gets no second mic.

func test_message() -> void:
	assert_eq(MicUp.message({"placed": 11, "skipped": PackedStringArray(["Floor tom 18 × 16 in"])}),
		"Placed 11 mics. No clean spot for: Floor tom 18 × 16 in.")
	assert_eq(MicUp.message({"placed": 1, "skipped": PackedStringArray()}), "Placed 1 mic.")
	assert_eq(MicUp.message({"placed": 0, "skipped": PackedStringArray()}), "Every piece already has a mic.")

func test_mic_up_is_quick() -> void:
	# plan on Metal double-kick, EVERY: under 3000 ms at reference speed.
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_up`
  - Expected: FAIL. `MicUp` is not declared.
- [ ] **Step 3: Implement** the rules and spots above.
  - Every mic spec sets `"plug": ""` in its params, so `try_add` doesn't auto-plug it (Task 5). The mics stay unplugged in this task; Task 11 plugs them in input order.
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_up`, then the whole suite.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "Mic up the kit: the mics".

---

### Task 11: Mic up the kit: stage box, console, plugs, DI, sub-kick and vocal

**Files:**
- Modify: `src/sound/mic_up.gd`, `src/planning/body_dims.gd`, `src/sound/input_list.gd` (use the real "mouth")
- Test: `tests/unit/test_mic_up.gd`, `tests/unit/test_planning.gd` (where `BodyDims` is tested), `tests/unit/test_detail_budget.gd`

**Interfaces:**
- Produces, in `BodyDims.compute`: `"mouth": Vector3(0, seat + 0.405 * h, -0.07 * h)`, moved to world space by `for_kit` like the other points.
- Produces, in `MicUp`:
  - `static func gear_sizes(inputs: int, stage: bool) -> Dictionary` returns `{"boxes": Array[int], "console": int}`.
    - Boxes are only on a stage: the smallest of `StageBox.INPUTS` that takes every input. Past 48, boxes of 48 plus the smallest for the rest.
    - The console is the smallest of `MixingConsole.CHANNELS` ≥ inputs, else 64.
  - `static func console_spot(doc, world) -> Array[Dictionary]`: candidate floor placements in order.
    - **In a practice room or on the floor:** 1 m out from the footprint's side, beside the throne, facing the kit: the left side, then the right, then behind the kit.
    - **On a stage:** front of house, centred on the stage's x, on the audience floor, facing the stage. With walls on it is two-thirds of the way from the stage's front edge to the room's front wall. With walls off it is 15 m out from the stage edge.
  - `static func box_spot(doc, world) -> Array[Dictionary]`: on the stage top, 0.4 m in from the side edge nearest the kit, in the third of the stage furthest from the audience. Then the other side.
- **The plan's order:**
  1. The mics (Task 10).
  2. DI boxes: a stereo DI on the floor 0.3 m from each `drum_module` and `multi_pad`'s root, with `source` set.
  3. Vocal, when asked for and there's a throne: a `vocal_mic` on a `boom_mic_stand`, front 0.05 in front of the mouth, aimed at it, the boom coming in from the drummer's left, then the right. With no throne, "Vocal mic" goes in skipped.
  4. The stage box (on a stage) and the console. They are reused when the kit has one, and grown to `gear_sizes` unless locked.
  5. Plugs: every new mic, every DI box, and an unplugged sub-kick take the first free inputs, in input order (Task 10's rule order), on the box (or the console, with no box).
  6. The box's "console" is set when it is empty.
- Every new piece in this task passes the same spot checks as Task 10. If the console has no clean spot, "Mixing console" goes in skipped.

- [ ] **Step 1: Write the failing tests:**

```gdscript
func test_gear_sizes() -> void:
	assert_eq(MicUp.gear_sizes(12, true), {"boxes": [16], "console": 12})
	assert_eq(MicUp.gear_sizes(12, false), {"boxes": [], "console": 12})
	assert_eq(MicUp.gear_sizes(50, true), {"boxes": [48, 8], "console": 64})
	assert_eq(MicUp.gear_sizes(70, true), {"boxes": [48, 32], "console": 64})

func test_practice_room_mics_plug_straight_into_a_console_beside_the_kit() -> void:
	# Rock 5-piece, walls on, practice room: no stage_box; one mixing_console 0.9–1.3 m
	# out from the footprint's side; every mic plugged into it, inputs 1..n in input
	# order (Kick is 1, Snare 2).

func test_stage_has_a_box_on_the_stage_and_a_console_out_front() -> void:
	# Stage mode, walls on: one stage_box on the stage top within 0.5 m of a side edge
	# and in its back third; console on the audience floor, centred within 0.05 m,
	# two-thirds of the way to the front wall within 0.3 m; box "console" set;
	# MicCables.runs has one snake. Walls off: the console is 15 m out within 0.3 m.

func test_hybrid_gets_a_stereo_di_for_the_module() -> void:
	# Hybrid: one di_box, style stereo, source the drum module, plugged on two inputs.

func test_a_sub_kick_is_plugged_in() -> void:

func test_vocal_mic_is_5_cm_from_the_mouth() -> void:
	# vocal = true: a vocal_mic whose front is 0.04–0.06 from BodyDims mouth, aimed at
	# it within 10°, picking up "Vocal"; no MicChecks warning.

func test_mic_up_is_one_undo_step() -> void:
	# Review Focus 3: a kit with a 6-channel console; run; the console is now 16;
	# undo() once gives back the doc before, equal to the saved copy.

func test_mic_up_leaves_locked_pieces_as_they_are() -> void:
	# Review Focus 4: the console locked at 6 channels: still 6 after run, and the
	# "inputs, but the console has 6 channels." warning shows; a locked snare still
	# gets its rim clip mic and its placement is unchanged.

func test_console_finds_a_spot_inside_a_small_room() -> void:
	# Review Focus 5: a practice room just wider than the kit on its left (the first
	# spot is outside the walls): the console stands on the right or behind; in a
	# room too small for any spot, "Mixing console" is in skipped and the message names it.

func test_mirrored_mic_up_stays_clean() -> void:
	# Run on Rock 5-piece, mirror_kit(): MicChecks.check is still empty and the
	# overhead labels have swapped.

func test_acoustics_ignore_sound_pieces() -> void:
	# Rock 5-piece, walls on, practice room: RoomAnalysis results before and after
	# MicUp.run (EVERY, vocal) are equal (same verdict, same levels, same spots).

# tests/unit/test_planning.gd
func test_mouth_is_below_and_in_front_of_the_eyes() -> void:
	# BodyDims.compute(175, 0.56): mouth == Vector3(0, 0.56 + 0.405 * 1.75, -0.07 * 1.75).

# tests/unit/test_detail_budget.gd
func test_a_miked_metal_kit_switches_fast() -> void:
	# As test_high_switch_is_fast, on Metal double-kick after MicUp.run (EVERY, vocal),
	# walls on, stage mode: best of 3 switches to High is at most 3000 ms.
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_up`, `planning` and `detail_budget`
  - Expected: FAIL. `gear_sizes` and "mouth" are missing.
- [ ] **Step 3: Implement** the interfaces above. Replace Task 7's mouth helper with `BodyDims` "mouth".
- [ ] **Step 4: Run the tests.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mic_up`, then the whole suite.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "Mic up the kit: stage box, console, plugs, DI and vocal".

---

### Task 12: The Mics page

**Files:**
- Create: `src/ui/mics_panel.gd`
- Modify: `src/ui/right_panel.gd`, `src/ui/room_panel.gd`, `src/ui/touch/layout_rules.gd`, `src/ui/touch/touch_shell.gd`, `src/main.gd`
- Test: `tests/unit/test_mics_panel.gd` (new), `tests/unit/test_layout_rules.gd`

**Interfaces:**
- Produces, in `class_name MicsPanel` (built like `TipsPanel`, with a `scroll_container()`):
  - `signal mic_up_requested(choice: String, vocal: bool)` and `signal row_pressed(id: String)`.
  - `func show_inputs(rows: Array, summary: String) -> void` and `func show_result(text: String) -> void`.
  - Layout, top to bottom:
    - a choice of "Every drum" or "Basics: kick, snare and two overheads", and the "Vocal mic for the drummer" check box;
    - the "Mic up the kit" button;
    - the result line;
    - the summary;
    - the rows, under the headers "In", "Picks up", "Mic", "Held by", "Cable".
  - Each row is a full-width button, at least 48 dp tall on touch.
- Produces, in `RightPanel.PAGES`: `[["edit", "Edit"], ["room", "Room"], ["mics", "Mics"], ["tips", "Tips"]]`.
- Produces, in `LayoutRules.TABLET_TABS`: `{"id": "mics", "label": "Mics"}` after "room". `PHONE_TABS` is unchanged.
- Produces, in `TouchShell`:
  - "mics": "mics_tab" in `PAGES`, and "mics" in `RIGHT_PAGES`.
  - On phones the "room" tab's page is a `VBoxContainer` with a two-button "Room | Mics" switch over the Room and Mics panels. `func show_mics() -> void` opens the room tab with Mics shown.
- Produces, in `RoomPanel`:
  - `signal mics_requested()`.
  - A "Mic up the kit" button under the verdict when its title starts with "Mics needed".
- Produces, in `main.gd`:
  - While the Mics page is shown, `InputList.rows` and `summary` are worked out on kit changes and shown.
  - `mic_up_requested` → `MicUp.run(store, world, …)` → `show_result(r["message"])`.
  - `row_pressed` selects the piece and opens it in Edit.
  - `mics_requested` opens the Mics page: `right_panel.show_page("mics")` on desktop, the tab on tablets, `show_mics()` on phones.

- [ ] **Step 1: Write the failing tests:**

```gdscript
# tests/unit/test_mics_panel.gd
func test_page_has_the_controls_and_copy() -> void:
	# A built MicsPanel has a button "Mic up the kit", an OptionButton with items
	# "Every drum" and "Basics: kick, snare and two overheads", and a CheckBox
	# "Vocal mic for the drummer".

func test_pressing_mic_up_sends_the_choice() -> void:
	# Pick Basics, tick the box, press: mic_up_requested("basics", true) once.

func test_rows_show_and_press() -> void:
	# show_inputs with two rows: two row buttons showing their cells; pressing the
	# second emits row_pressed with its id.

func test_room_verdict_offers_mic_up() -> void:
	# A RoomPanel shown a stage result whose verdict title is "Mics needed" has a
	# "Mic up the kit" button that emits mics_requested; for "Loud enough on its own" none.

# tests/unit/test_layout_rules.gd
func test_tablet_has_a_mics_tab_and_phone_keeps_six() -> void:
	assert_eq(LayoutRules.PHONE_TABS.size(), 6)
	assert_has(LayoutRules.TABLET_TABS.map(func(t: Dictionary) -> String: return t["id"]), "mics")
```

- [ ] **Step 2: Run them and see them fail.**
  - Run: `GODOT=/opt/godot/godot tools/test.sh mics_panel` and `layout_rules`
  - Expected: FAIL. `MicsPanel` is not declared.
- [ ] **Step 3: Implement** the interfaces above. Follow `TipsPanel` for the theme, the touch sizes and how it's refreshed.
- [ ] **Step 4: Run the tests.**
  - Run: both filters, then the whole suite. The existing touch tests must pass, including the six labels fitting 360 dp.
  - Expected: ALL TESTS PASSED.
- [ ] **Step 5: Commit** "The Mics page".

---

### Task 13: Smoke runs, pictures, README

**Files:**
- Modify: `tests/smoke/smoke_runner.gd`, `tests/smoke/touch_smoke.gd`, `README.md`; pictures where the README's other pictures live
- Test: the smoke runs

**Interfaces:** consumes everything above, and produces nothing new.

- [ ] **Step 1: Add the smoke sections:**
  - **Desktop:**
    1. Load Rock 5-piece. Open Mics, choose Every drum, press Mic up the kit.
    2. The page shows at least 9 rows and the result line starts "Placed".
    3. The parts list dialog has an "XLR mic cable" row and an "Input list" section.
    4. Save and reopen: the same rows.
    5. Undo removes every Sound piece.
  - **Walls on:** in a practice room, mic up gives a console inside the room and no stage box. On a stage it gives a stage box on the stage and a console on the audience floor.
  - **Touch (phone):**
    1. Room tab, then Mics.
    2. Mic up the kit.
    3. A row press selects the mic.
    4. The tab bar still has six tabs.
  - **Touch (tablet):** the Mics tab opens the page.
- [ ] **Step 2: Run the smoke.**
  - Run: `GODOT=/opt/godot/godot tools/smoke.sh` (in the background, about 12 minutes).
  - Expected: SMOKE OK.
- [ ] **Step 3: Take pictures** with `tools/shot.sh`:
  - Rock 5-piece mic'd up in a practice room;
  - Metal on a stage with the console out front;
  - the Mics page on desktop and on a phone.
  - Look at each one. Mics must sit at the rims and over the kit, and cables must run down and along the floor.
- [ ] **Step 4: Write the README's "Mics" section** after "Arrangement tips", covering:
  - the Sound catalog;
  - plugging in;
  - Mic up the kit and what it places;
  - the Mics page and the input list;
  - the cables in the parts list;
  - the new warnings.
  - Use the Global Constraints copy for every on-screen word. Keep the README's style.
- [ ] **Step 5: Run the whole suite and the smoke once more,** then commit "Mics: smoke runs, pictures, README".
  - Expected: ALL TESTS PASSED and SMOKE OK.
