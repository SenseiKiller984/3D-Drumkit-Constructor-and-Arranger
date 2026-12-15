# High Detail Quality Mode Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a Settings ▸ Quality menu with Normal / High detail and eight effect switches. High detail gives every catalog piece finer, physically based models and believable reflections, stays smooth on a laptop, and leaves Normal exactly as it is today.

**Architecture:**
- **Settings:**
  - `AppSettings` stores the Quality settings in `user://settings.cfg`.
  - `SettingsMenu` edits them.
  - `main.gd` applies them to `Detail` (app-wide level), `StageView` (effects, surroundings), `KitView` (rebuild) and a new `ReflectionRig`.
- **Pieces in High detail:**
  - Builders read `Detail.high()`.
  - They add tagged sub-parts and smoother curves.
  - They get shared PBR materials from `Pbr`, whose texture maps `SurfaceMaps` generates.
- **Merging:** `KitView` merges each built piece into one mesh per material (plus a no-shadow "tiny parts" mesh) to hold the draw-call budget.

**Tech Stack:**
- Godot 4.8-stable, GDScript only.
- Headless test runner `tools/test.sh`; smoke test `tools/smoke.sh` under Xvfb.
- CI on GitHub Actions (Linux, software Vulkan).

**Spec:** `docs/superpowers/specs/2026-12-15-high-detail-quality-design.md`. It builds on `docs/superpowers/specs/2026-12-14-drumkit-constructor-design.md`.

## Global Constraints

- **Engine and units:** Godot 4.8, GDScript only, 1 unit = 1 m, +Y up, the drummer faces −Z. No imported model files, no bundled texture packs, no brand names or logos.
- **Normal is unchanged:** every starter kit's Normal mesh count, triangle count and material fingerprint equal today's (Task 1 records them).
- **High detail moves nothing:**
  - `sockets()`, `strike_points()`, `collision_shapes()`, `mount_offset()` and `parts_label()` never read `Detail`.
  - High detail bounds stay within 2 cm of Normal on every side, for every part type at defaults, all-min and all-max.
- **Kit files are untouched:** detail and effects never enter the kit doc.
- **Settings file:**
  - Lives at `user://settings.cfg`, section `[quality]`.
  - Keys: `detail` (`"normal"`|`"high"`); `soft_shadows`, `ambient_occlusion`, `screen_reflections`, `glow` (default true); `sharper_shadows`, `live_reflections`, `bounced_light`, `smooth_edges` (default false).
  - First launch: `detail = "normal"`.
- **Who touches the file:**
  - Smoke and screenshot runs and unit tests never read or write the user's settings file.
  - Command-line overrides (`--quality=low`, `--detail=`, `--effects=`) are never saved.
- **Budgets, per starter kit in High detail (merged):**
  - mesh surfaces ≤ that kit's Normal mesh count today (Jazz 358, Rock 452, Fusion 653, Metal 769, Hybrid 520);
  - triangles ≤ 1,000,000.
- **Timing budgets** (minimum of 3 runs):
  - rebuilding any single piece at defaults in High detail ≤ 50 ms;
  - first switch of the Metal kit to High detail, texture generation included, ≤ 3 s;
  - later switches ≤ 3 s (user decision during Task 10; was 1.5 s).
- **Tiny parts** (screws, washers, nuts, threads, wires, rivets, chain links) cast no shadow and hide beyond `Detail.TINY_FADE = 6.0` m.
- **Commits** end with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01MTu58tPireLiEUGFAhAtYm
  ```
  Work on branch `claude/amazing-keller-icmy0t`.
- **Commands:**
  - tests: `GODOT=/opt/godot/godot tools/test.sh [file-filter]`; the filter matches test **file** names;
  - smoke: `GODOT=/opt/godot/godot tools/smoke.sh`;
  - shot: `GODOT=/opt/godot/godot tools/shot.sh out.png [args]`.
- **Parse errors hang headless scripts.** Check with `/opt/godot/godot --headless --path . --import 2>&1 | grep "SCRIPT ERROR"`.

## Review Focus

1. **Extreme sizes in High detail.** On an 8×3" snare (6 lugs), a 16×12" kick, a 28×26" kick, 6" pads and the smallest and largest cymbals, every added sub-part (lug casings, claws, snare wires, collars) fits the piece. Nothing pokes through a shell or past the 2 cm bounds rule. Task 8 pins the lug casing against shell depth; the conformance test covers bounds.
2. **Switching with state.**
   - Switching detail while pieces are selected, flagged by a warning, mid-measurement or with undo history keeps the selection, keeps highlight overlays on the new merged meshes, keeps undo depth and leaves the doc unchanged.
   - Undo after a switch rebuilds the right detail.
   - Pinned in Task 4 (store and selection) and Task 5 (overlays on merged meshes, undo).
3. **Garbled settings file.** Wrong types (`glow = "yes"`), unknown values (`detail = "ultra"`), unknown keys, a truncated or binary file, or a missing section each fall back to that key's default without errors. Pinned in Task 2.
4. **Compatibility or mobile renderer.**
   - Unsupported effects are greyed with the spec's reason.
   - `apply_effects` on those renderers raises no engine errors and never turns them on.
   - Pinned in Tasks 3 and 4 with an injected renderer name.
5. **Odd meshes in the merge.** A piece with no meshes, with hidden meshes, with meshes lacking UVs or tangents (cables, Normal-made shapes reused in High), or with transparent and opaque surfaces of the same colour merges without dropping triangles, crashing or mixing materials. Pinned in Task 5.

---

## File structure

| File | Responsibility |
|---|---|
| `src/core/app_settings.gd` (new) | `AppSettings`: Quality settings, load/save/validate, command-line overrides |
| `src/core/quality_rules.gd` (new) | `QualityRules`: which switch is unavailable, and why |
| `src/geometry/detail.gd` (new) | `Detail`: app-wide level, segment rule, sub-part tags, tiny marks |
| `src/geometry/mesh_merge.gd` (new) | `MeshMerge`: one mesh per material (+ tiny) per piece |
| `src/geometry/pbr.gd` (new) | `Pbr`: cached physically based materials |
| `src/geometry/surface_maps.gd` (new) | `SurfaceMaps`: generated textures, cached |
| `src/scene/reflection_rig.gd` (new) | `ReflectionRig`: reflection probe, probe-only light panels or spot glare |
| `src/ui/settings_menu.gd` (new) | `SettingsMenu`: the Settings ▸ Quality menu |
| `src/geometry/materials.gd` | Delegates to `Pbr` when `Detail.high()` |
| `src/geometry/mesh_kit.gd` | High detail smoothing, tangents, `"metres"` UVs |
| `src/geometry/drum_shell.gd`, `cymbal_mesh.gd`, `stand_kit.gd`, `cables.gd` | Shared High detail sub-parts |
| `src/catalog/**` | Per-piece High detail sub-parts, inline materials through `Pbr` |
| `src/scene/stage_view.gd` | `apply_effects`, hall sky, High detail stage surfaces, `spot_positions` |
| `src/scene/kit_view.gd` | Detail in the rebuild hash, merge in High, `rebuild_all` |
| `src/scene/camera_rig.gd` | Camera ignores the probe-only layer |
| `src/ui/toolbar.gd`, `src/ui/status_bar.gd`, `src/main.gd` | Menu placement, "Preparing high detail…", wiring |
| `tests/run_tests.gd` | Resets `Detail` before each test |
| `tests/unit/kit_stats.gd` (new) | Test helper: counts and fingerprints for built kits |
| `tests/visual/catalog_board.gd` | Optional `high` argument for close-up renders |
| `tests/smoke/smoke_runner.gd` | Quality switching and effects in the real app |
| `README.md` | "Quality settings" section |

---

### Task 1: Pin today's Normal output

**Files:**
- Create: `tests/unit/kit_stats.gd`, `tests/unit/test_normal_unchanged.gd`

**Interfaces:**
- Produces `class_name KitStats` (RefCounted, test-only):
  - `static func build_kit(kit_name: String) -> Array[Node3D]`: builds every item of `StarterKits.build(kit_name)` with `PartRegistry.get_type(type).build(params)`. Plain builds here; Task 5 changes it to merge each piece with `MeshMerge.merge` when `Detail.high()`.
  - `static func mesh_count(roots: Array[Node3D]) -> int`: visible `MeshInstance3D` with a mesh.
  - `static func surface_count(roots: Array[Node3D]) -> int`: sum of `mesh.get_surface_count()`.
  - `static func triangles(roots: Array[Node3D]) -> int`: index count / 3 per surface, or vertex count / 3 when unindexed.
  - `static func material_fingerprint(roots: Array[Node3D]) -> int`: `String.hash()` of one line per mesh instance in tree order. For a `StandardMaterial3D` the line is `"%s|%.3f|%.3f|%s|%s|%d|%s|%s"` % [class, metallic, roughness, albedo_color.to_html(), clearcoat_enabled, transparency, albedo_texture != null, normal_enabled]. Otherwise it is the material's class name.
  - `static func free_all(roots: Array[Node3D]) -> void`.

- [ ] **Step 1: Write `kit_stats.gd` and `test_normal_unchanged.gd`**

```gdscript
const GOLDEN := {  # kit: [meshes, triangles, fingerprint]
	"Jazz 4-piece": [358, 88408, 0], "Rock 5-piece": [452, 110720, 0],
	"Fusion": [653, 181672, 0], "Metal double-kick": [769, 193168, 0], "Hybrid": [520, 102096, 0],
}
func test_normal_starter_kits_match_today() -> void:
	for kit in GOLDEN:
		var roots := KitStats.build_kit(kit)
		assert_eq(KitStats.mesh_count(roots), GOLDEN[kit][0], kit + " meshes")
		assert_eq(KitStats.triangles(roots), GOLDEN[kit][1], kit + " triangles")
		assert_eq(KitStats.material_fingerprint(roots), GOLDEN[kit][2], kit + " materials")
		KitStats.free_all(roots)
```

- [ ] **Step 2: Record the fingerprints**

Run: `GODOT=/opt/godot/godot tools/test.sh normal_unchanged`
Expected: FAIL only on the five "materials" lines. Mesh and triangle counts match. Copy each actual fingerprint into `GOLDEN`.

- [ ] **Step 3: Confirm it passes on today's code**

Run: `GODOT=/opt/godot/godot tools/test.sh normal_unchanged`
Expected: `ALL TESTS PASSED (1)`. This is a characterization guard: it passes now by design, and every later task must keep it green.

- [ ] **Step 4: Commit**

```bash
git add tests/unit/kit_stats.gd tests/unit/test_normal_unchanged.gd docs/superpowers/plans/2026-12-15-high-detail-quality.md docs/superpowers/specs/2026-12-15-high-detail-quality-design.md
git commit -m "Pin today's Normal kit output before High detail work"
```

### Task 2: Quality settings store and rules

**Files:**
- Create: `src/core/app_settings.gd`, `src/core/quality_rules.gd`
- Test: `tests/unit/test_app_settings.gd`

**Interfaces:**
- Produces `class_name AppSettings extends RefCounted`:
  - `signal changed(key: String)`
  - `const PATH := "user://settings.cfg"`, `const SECTION := "quality"`
  - `const DEFAULTS := {"detail": "normal", "soft_shadows": true, "ambient_occlusion": true, "screen_reflections": true, "glow": true, "sharper_shadows": false, "live_reflections": false, "bounced_light": false, "smooth_edges": false}`
  - `const EFFECTS := ["soft_shadows", "ambient_occlusion", "screen_reflections", "glow", "sharper_shadows", "live_reflections", "bounced_light", "smooth_edges"]` (menu order)
  - `const HEAVY := ["sharper_shadows", "live_reflections", "bounced_light", "smooth_edges"]`
  - `var path := PATH`; `var read_only := false`
  - `func load_file() -> void`: a missing or unreadable file gives defaults. A wrong type, or `detail` not in `["normal","high"]`, gives that key's default. Unknown keys are ignored.
  - `func save_file() -> int`: returns `OK` without writing when `read_only`.
  - `func get_value(key: String) -> Variant`
  - `func set_value(key: String, value: Variant) -> void`: ignores unknown keys and invalid values; on a real change it saves (unless `read_only`) and emits `changed(key)`.
  - `func effects() -> Dictionary`: the eight booleans.
  - `func apply_args(args: Dictionary) -> void`:
    - `quality == "low"`: every effect false;
    - `detail`: that level;
    - `effects`: `"all"`, `"none"`, or a comma list meaning exactly those on.
    - Any of the three sets `read_only = true`. Unknown effect names are ignored.
- Produces `class_name QualityRules`:
  - `const NO_GPU_REASON := "Needs Vulkan or Direct3D 12 graphics, which this computer isn't using."`
  - `const NEEDS_HIGH_REASON := "Turn on High detail first."`
  - `static func renderer_supports(key: String, renderer: String) -> bool`: on `"gl_compatibility"` and `"mobile"`, false for `ambient_occlusion`, `screen_reflections` and `bounced_light`; otherwise true.
  - `static func unavailable_reason(key: String, renderer: String, detail: String) -> String`: `""` when available; `NO_GPU_REASON` when the renderer can't do it; `NEEDS_HIGH_REASON` for `live_reflections` while detail is `"normal"`. The renderer reason wins.

- [ ] **Step 1: Write the failing tests** (each uses a fresh `user://test-settings-<name>.cfg` path and deletes it first)
  - `test_defaults_when_no_file`: every key equals `DEFAULTS`.
  - `test_round_trip`: set `detail="high"` and `bounced_light=true`; a new instance with `load_file()` reads them back.
  - `test_garbled_values_fall_back_per_key`: write a ConfigFile with `detail="ultra"`, `glow="yes"`, `soft_shadows=false`, `extra=1`. Expect `detail=="normal"`, `glow==true`, `soft_shadows==false`.
  - `test_unreadable_file_gives_defaults`: write raw bytes `"\u0000[quality\nnot = = ini"`, then load. Expect defaults and no engine errors.
  - `test_set_value_emits_once_and_ignores_unknown`: set the same value twice gives one `changed`; `set_value("nope", 1)` gives none.
  - `test_args_override_without_saving`: `apply_args({"quality":"low"})` turns every effect false and sets `read_only`; `save_file()` leaves the file absent. `apply_args({"detail":"high","effects":"glow,bounced_light"})` leaves exactly those two effects on. `"all"` and `"none"` work.
  - `test_unavailable_reasons`: `ambient_occlusion` on `gl_compatibility` gives `NO_GPU_REASON`; `live_reflections` with `"normal"` on `forward_plus` gives `NEEDS_HIGH_REASON`; `glow` on `gl_compatibility` gives `""`; `live_reflections` with `"high"` gives `""`.

- [ ] **Step 2:** Run `GODOT=/opt/godot/godot tools/test.sh app_settings`. Expected: the file fails to load (`AppSettings` and `QualityRules` are undefined).
- [ ] **Step 3:** Implement both classes with `ConfigFile`.
- [ ] **Step 4:** Run `GODOT=/opt/godot/godot tools/test.sh app_settings`. Expected: `ALL TESTS PASSED (7)`.
- [ ] **Step 5: Commit**: `git add src/core/app_settings.gd src/core/quality_rules.gd tests/unit/test_app_settings.gd && git commit -m "Quality settings store and availability rules"`

### Task 3: Effect switches in the 3D view

**Files:**
- Modify: `src/scene/stage_view.gd`
- Test: `tests/unit/test_effects.gd`

**Interfaces:**
- Consumes `AppSettings.DEFAULTS` and `AppSettings.EFFECTS`, and `QualityRules.renderer_supports`.
- Produces on `StageView`:
  - `func apply_effects(fx: Dictionary, renderer: String, viewport: Viewport = null) -> void`. It sets:
    - **soft_shadows:** `_sun.light_angular_distance` 0.6/0.0, `_sun.shadow_blur` 1.5/1.0, spot `light_size` 0.25/0.0;
    - **ambient_occlusion:** `ssao_enabled` and `ssil_enabled`;
    - **screen_reflections:** `ssr_enabled`;
    - **glow:** `glow_enabled`, with intensity 0.25 and bloom 0 always set;
    - **sharper_shadows:** directional atlas 8192 vs 4096, soft-shadow filter quality 5 (ultra) vs 4 for both light kinds, viewport `positional_shadow_atlas_size` 8192 vs 4096, `_sun.directional_shadow_max_distance` 8.0 vs 12.0;
    - **bounced_light:** `sdfgi_enabled`, with `sdfgi_min_cell_size = 0.05`, `sdfgi_cascades = 4`, `sdfgi_use_occlusion = true`;
    - **smooth_edges:** viewport `msaa_3d` 8× vs 4×, and `screen_space_aa` SMAA vs disabled. SMAA only when the renderer is `forward_plus` or `mobile`.
    - Effects the renderer can't do are forced off.
    - `sdfgi_enabled` is always false today; set it explicitly.
  - `func shadow_settings() -> Dictionary`: `{"directional_atlas": int, "soft_quality": int, "positional_atlas": int, "sun_max_distance": float}`, i.e. what was last applied; global RenderingServer values can't be read back.
  - `var live_reflections := false`: records the switch for `ReflectionRig` (Task 7).
  - `set_quality(high)` becomes a wrapper calling `apply_effects` with the four default switches all on or all off, plus `"forward_plus"`. Task 4 removes it.
  - `_init` calls `apply_effects(AppSettings.DEFAULTS, "forward_plus")` in place of `set_quality(true)`.

- [ ] **Step 1: Write the failing tests**
  - `test_defaults_match_todays_high_quality_lighting`:
    - after `apply_effects(DEFAULTS, "forward_plus", vp)`: ssao, ssil, ssr and glow on, sdfgi off, sun angular distance 0.6, blur 1.5, spot light_size 0.25;
    - vp `msaa_3d == MSAA_4X`, `screen_space_aa == SCREEN_SPACE_AA_DISABLED`;
    - `shadow_settings() == {"directional_atlas":4096,"soft_quality":4,"positional_atlas":4096,"sun_max_distance":12.0}`.
  - `test_all_off_matches_todays_low_quality`: all eight false gives ssao, ssil, ssr, glow and sdfgi off, angular distance 0.0, blur 1.0, light_size 0.0.
  - `test_heavy_switches`: each heavy key on alone gives its values above: sdfgi on, 8× plus SMAA, atlas 8192 and quality 5, `live_reflections` recorded.
  - `test_compatibility_renderer_never_enables_unsupported`: everything on with `"gl_compatibility"` gives ssao, ssr and sdfgi off, msaa 8×, SMAA off, glow on, and no engine errors (the runner catches errors).
- [ ] **Step 2:** Run `GODOT=/opt/godot/godot tools/test.sh effects`. Expected: FAIL; `apply_effects` doesn't exist.
- [ ] **Step 3:** Implement it. Use `RenderingServer.directional_shadow_atlas_set_size`, `RenderingServer.directional_soft_shadow_filter_set_quality` and `RenderingServer.positional_soft_shadow_filter_set_quality`.
- [ ] **Step 4:** Run `GODOT=/opt/godot/godot tools/test.sh effects`, then the full suite. Expected: `ALL TESTS PASSED`.
- [ ] **Step 5: Commit**: `git add src/scene/stage_view.gd tests/unit/test_effects.gd && git commit -m "Separate effect switches, including the heavy ones"`

### Task 4: Settings menu, detail level, app wiring

**Files:**
- Create: `src/geometry/detail.gd`, `src/ui/settings_menu.gd`
- Modify:
  - `src/ui/toolbar.gd`: remove `QUALITY_ID`, the "High quality lighting" item, `quality_changed` and `set_quality_checked`; add `settings_menu`.
  - `src/ui/status_bar.gd`: `show_activity`.
  - `src/scene/kit_view.gd`: detail in the hash, `rebuild_all`.
  - `src/scene/stage_view.gd`: remove `set_quality`.
  - `src/main.gd`
  - `tests/run_tests.gd`: reset `Detail` before each test.
  - `tests/smoke/smoke_runner.gd`
- Test: `tests/unit/test_settings_menu.gd`, `tests/unit/test_kit_view.gd` (add tests)

**Interfaces:**
- Produces `class_name Detail`:
  - `const NORMAL := "normal"`, `const HIGH := "high"`, `const TINY_FADE := 6.0`
  - `static var level := NORMAL`
  - `static func set_level(l: String) -> void`: anything but `HIGH` means `NORMAL`.
  - `static func high() -> bool`
- Produces `class_name SettingsMenu extends MenuButton`, text `"Settings"`:
  - `const ID_NORMAL := 0`, `const ID_HIGH := 1`; effect ids are `10 + AppSettings.EFFECTS.find(key)`.
  - Items in order:
    - separator labelled `"Quality"`;
    - radio items `"Normal"`, `"High detail"`;
    - separator labelled `"Effects"`;
    - check items `"Soft shadows"`, `"Ambient occlusion"`, `"Screen reflections"`, `"Glow"`, `"Sharper shadows (heavy)"`, `"Live reflections (heavy)"`, `"Bounced light (heavy)"`, `"Extra-smooth edges (heavy)"`.
  - `get_popup().hide_on_checkable_item_selection = false`.
  - `const TIPS: Dictionary`: one line per item key (`"normal"`, `"high"` and the 8 effect keys). Heavy items end with `" For strong graphics cards; can slow down laptops."`
  - `var settings: AppSettings`; `var renderer: String = RenderingServer.get_current_rendering_method()`
  - `func bind(s: AppSettings) -> void`: connects `s.changed` to `refresh`.
  - `func refresh() -> void`
  - `func press(id: int) -> void`: what `id_pressed` does; writes to `settings`.
  - `func item_state(key: String) -> Dictionary`: `{"checked": bool, "disabled": bool, "tooltip": String}`. A disabled item's tooltip is its `QualityRules` reason.
- Produces on `KitView`:
  - `func rebuild_all() -> void`: clears hashes and calls `sync()`.
  - The per-item hash includes `Detail.level`.
- Produces on `StatusBar`: `func show_activity(text: String) -> void`; `""` hides it.
- Produces on `main.gd`:
  - `var app_settings: AppSettings`
  - `func set_detail(level: String) -> void` (async; Task 6 adds texture preparation)
  - `func apply_effects() -> void`
  - `app_settings.changed` routes `"detail"` to `set_detail` and every other key to `apply_effects`.
  - Startup order: create `AppSettings`.
    - Smoke or screenshot run: `path = "user://smoke-settings.cfg"`, `read_only = true`, no `load_file()`.
    - Otherwise: `load_file()`.
    - Then `apply_args(args)`, `Detail.set_level(...)` **before** `kit_view.bind(store)`, then `apply_effects()`.

- [ ] **Step 1: Write the failing tests**
  - `test_settings_menu.gd`:
    - `test_menu_lists_quality_then_effects`: item texts in the order above, separator labels "Quality" and "Effects".
    - `test_pressing_items_updates_settings`: `press(ID_HIGH)` gives `detail=="high"` and the High item checked, Normal not; `press(10 + 6)` toggles `bounced_light`.
    - `test_live_reflections_greyed_in_normal`: `item_state("live_reflections").disabled` with `tooltip == QualityRules.NEEDS_HIGH_REASON`; enabled after `press(ID_HIGH)`.
    - `test_compatibility_greys_unsupported`: with `renderer = "gl_compatibility"`, ambient occlusion, screen reflections and bounced light are disabled with `NO_GPU_REASON`; glow is enabled.
    - `test_heavy_tooltips_warn`: every `AppSettings.HEAVY` tooltip contains "strong graphics cards".
  - `test_kit_view.gd`:
    - `test_detail_switch_rebuilds_every_piece_and_keeps_the_doc`: bind a store with the Rock kit, record `rebuild_count`, `JSON.stringify(store.doc)` and undo depth. Then `Detail.set_level("high")` and `rebuild_all()`. `rebuild_count` grows by the item count; doc JSON and undo depth are unchanged.
    - `test_highlight_survives_detail_switch`: `set_highlight([id], "selected")`, switch; every MeshInstance3D under that holder has a non-null `material_overlay`.
- [ ] **Step 2:** Run `GODOT=/opt/godot/godot tools/test.sh settings_menu` and `... kit_view`. Expected: FAIL; classes and methods are missing.
- [ ] **Step 3:** Implement `Detail`, `SettingsMenu`, the `KitView` and `StatusBar` methods, the toolbar change (Settings menu right of View) and the main wiring.
  - `--quality=low` now goes through `AppSettings.apply_args`; update `main.gd`'s header comment to list `--detail=` and `--effects=`.
  - `run_tests.gd` calls `Detail.set_level("normal")` before each test's `before_each`.
- [ ] **Step 4: Smoke.** In `smoke_runner.gd` add `_quality(main)`:
  - check the Settings menu exists and View has no lighting item;
  - press High: `Detail.high()`, the doc and undo depth unchanged, the selection kept;
  - press every effect on, then off again;
  - press Normal;
  - check the user settings file `user://settings.cfg` was not written by the run.
- [ ] **Step 5: Verify**
  - Full suite, then `GODOT=/opt/godot/godot tools/smoke.sh`. Expected: `ALL TESTS PASSED` and `SMOKE OK`.
  - `GODOT=/opt/godot/godot tools/shot.sh /tmp/claude-0/s/686705655503/scratchpad/hd-t4.png` gives an image identical in look to before (Normal).
- [ ] **Step 6: Commit**: `git add -A src tests && git commit -m "Settings menu with Quality: detail level and effect switches"`

### Task 5: High detail pipeline: smoothing, tangents, merging, budgets

**Files:**
- Create: `src/geometry/mesh_merge.gd`
- Modify: `src/geometry/detail.gd`, `src/geometry/mesh_kit.gd`, `src/scene/kit_view.gd`, `tests/unit/kit_stats.gd` (merge when high)
- Test: `tests/unit/test_detail_pipeline.gd`, `tests/unit/test_detail_budget.gd`, `tests/unit/test_high_detail_conformance.gd`

**Interfaces:**
- Produces on `Detail`:
  - `static func segments(n: int, radius_m: float, polygon_ok := true) -> int`:
    - Normal: returns `n`.
    - High: returns `n` when `polygon_ok and n <= 6` (deliberate polygons: the square cowbell, the hex nut). Otherwise `clampi(maxi(n * 2, ceili(TAU * radius_m / 0.005)), n, n * 3)`.
  - `static func tag(n: Node3D, kind: String) -> Node3D`: sets meta `"detail_part"`; returns `n`.
  - `static func tiny(n: Node3D) -> Node3D`: sets meta `"detail_tiny" = true`; returns `n`.
  - `static func count(root: Node, kind: String) -> int`: counts tagged nodes in the subtree.
- `MeshKit`:
  - `lathe`, `lathe_instance`, `cylinder`, `ring` and `sphere` pass their segment count through `Detail.segments(n, r)`. `tube` and `capsule` use `polygon_ok = false`.
  - In High detail, `lathe` writes `ARRAY_TANGENT` along +u (around the axis, w = 1).
  - New `uv_mode "metres"`: v = distance from the axis in metres / 0.1, so one texture repeat is 10 cm on every size.
  - Normal output is byte-identical: the Task 1 test proves it.
- Produces `class_name MeshMerge`:
  - `static func merge(root: Node3D) -> Node3D`: returns a new Node3D with `root.name`, holding one `MeshInstance3D` per (material, tiny) group:
    - names `"Merged_%d"` / `"Tiny_%d"`;
    - a group's material is the instance's `material_override`, else the surface material;
    - hidden instances are skipped;
    - built with `SurfaceTool.append_from(mesh, surface, xform_relative_to_root)`; tangents are generated with `generate_tangents()` when the group has UVs and lacks them;
    - tiny instances get `cast_shadow = SHADOW_CASTING_SETTING_OFF`, `visibility_range_end = Detail.TINY_FADE`, `visibility_range_end_margin = 0.5`.
  - The caller frees the old root.
- `KitView._rebuild`: when `Detail.high()`, replace the built root with `MeshMerge.merge(root)` before naming it `"Mesh"`.

- [ ] **Step 1: Write the failing tests**
  - `test_detail_pipeline.gd`:
    - `test_segments_rule`: Normal is unchanged; High gives (6, 0.003, false) → 12, (56, 0.28) → 168, (48, 0.02) → 96, (4, 0.05) → 4, (6, 0.009) → 6.
    - `test_high_lathe_has_tangents`: the High `MeshKit.lathe(...)` surface format includes `Mesh.ARRAY_FORMAT_TANGENT`.
    - `test_metres_uv_mode`: a profile reaching r = 0.2 gives max v = 2.0; r = 0.1 gives 1.0.
    - `test_merge_keeps_triangles_bounds_and_groups_by_material`: 3 tubes sharing material A, 1 box of material B, 1 tiny sphere of A gives 3 instances. Triangle total and `MeshKit.aabb_of` are equal before and after (eps 1e-4). The tiny one has shadows off and range end 6.0.
    - `test_merge_odd_inputs`: an empty root gives zero children and no errors; a hidden mesh is skipped; a cable mesh from `Cables.build` (no tangents) merges with no triangles lost; a transparent clear-head material and an opaque material of the same colour stay separate groups.
  - `test_detail_budget.gd` (High detail, merged via `KitStats.build_kit`):
    - `test_high_kits_within_draw_call_budget`: `surface_count <= {358, 452, 653, 769, 520}` per kit.
    - `test_high_kits_within_triangle_budget`: `triangles <= 1_000_000` per kit.
    - `test_high_piece_rebuild_is_fast`: for every part type at defaults, min of 3 runs of build + merge ≤ 50 ms.
    - `test_high_switch_is_fast`: a KitView bound to the Metal kit; min of 3 runs of `Detail.set_level("high")` + `rebuild_all()` ≤ 3000 ms (user decision during Task 10; was 1500 ms).
  - `test_high_detail_conformance.gd`, for every type × {defaults, min, max} as in `test_catalog_conformance._param_sets`:
    - `test_high_builds_are_finite`;
    - `test_high_bounds_within_2cm_of_normal`: every face of the High `aabb_of` lies within 0.02 m of Normal's;
    - `test_attachment_data_ignores_detail`: sockets (id + `pose(0.5)`), strike points, collision shapes and `mount_offset` are equal in both levels;
    - `test_starter_planning_ignores_detail`: for each starter, `KitWarnings`, `Parts list` and reach results are equal in both levels. Use the same entry points `test_planning.gd` and `test_measure.gd` use.
    - `test_highlight_reaches_merged_meshes`: KitView in High, highlighted item: every merged instance has an overlay.
    - `test_undo_after_switch_rebuilds_high`: change a param, switch to High, undo: the rebuilt holder holds `Merged_*` nodes.
- [ ] **Step 2:** Run the three files. Expected: FAIL, because `Detail.segments`, `MeshMerge` and the `"metres"` UV mode are missing.
- [ ] **Step 3:** Implement. Keep every Normal code path untouched.
- [ ] **Step 4: Verify.** Run the three files, then the full suite including `normal_unchanged`. Expected: `ALL TESTS PASSED`. If a budget fails, lower that shape's High segment count (ledger a Ruling) rather than loosening the budget.
- [ ] **Step 5: Commit**: `git add -A src tests && git commit -m "High detail pipeline: smoother shapes, tangents, per-material merging, budgets"`

### Task 6: Physically based surfaces and generated maps

**Files:**
- Create: `src/geometry/pbr.gd`, `src/geometry/surface_maps.gd`
- Modify:
  - `src/geometry/materials.gd`: delegate in High detail.
  - `src/catalog/drums/drum_common.gd`: brass and acrylic shells.
  - `src/catalog/drums/orchestral.gd`: copper.
  - `src/catalog/hardware/drum_rug.gd`: carpet.
  - `src/catalog/percussion/accessories.gd`: cowbell.
  - `src/scene/stage_view.gd`: duplicate before mutating.
  - `src/main.gd`: `set_detail` prepares textures with "Preparing high detail…".
- Test: `tests/unit/test_pbr.gd`

**Interfaces:**
- Produces `class_name SurfaceMaps`:
  - `static func get_map(name: String) -> Texture2D`: cached.
  - `static func generate_all() -> void`
  - `static func is_ready() -> bool`
  - `static func clear_cache() -> void` (for tests)
  - `const NAMES := ["lathe_normal", "hammer_normal", "brushed_normal", "orange_peel_normal", "coating_normal", "felt_normal", "carpet_normal", "wood_albedo", "wood_normal", "pearl_albedo", "flake_metal", "patina_roughness", "grip_normal", "weave_normal", "thread_normal", "plank_normal", "cloth_normal"]`
  - Built with `FastNoiseLite.get_seamless_image` and `Image.bump_map_to_normal_map`; 1-D patterns (lathe, brushed, thread) as narrow images.
  - At most 512 px on a side.
- Produces `class_name Pbr`: cached and shared; callers must `duplicate()` before changing one. API matching `Materials`:
  - `static func drum(finish: String, color: Color) -> StandardMaterial3D`
  - `static func hardware(finish: String) -> StandardMaterial3D`
  - `static func cymbal(finish: String) -> StandardMaterial3D`
  - `static func head(kind: String) -> StandardMaterial3D`
  - `static func plastic(color: Color, roughness: float = 0.5) -> StandardMaterial3D`
  - `static func felt() -> StandardMaterial3D`, `static func rubber() -> StandardMaterial3D`
  - `static func surface(kind: String, color := Color.WHITE) -> StandardMaterial3D`, for `"shell_interior"`, `"brass"`, `"copper"`, `"aluminium"`, `"acrylic"`, `"carpet"`, `"deck"`, `"cloth"`, `"painted"`.
  - Values follow the spec's §8.4 table:
    - chrome base ≈ sRGB(196, 199, 199);
    - black hardware is powder coat: metallic 0;
    - cymbal bronze is metallic 1 for every finish, using `"metres"` UVs, lathe and hammer normal maps, and `anisotropy_enabled` with the highlight stretching radially (across the grooves).
- `Materials.drum`, `.hardware`, `.cymbal`, `.head`, `.plastic`, `.felt` and `.rubber` return `Pbr.*` when `Detail.high()`, and are unchanged otherwise.

- [ ] **Step 1: Write the failing tests** (`before_each`: `Detail.set_level("high")`)
  - `test_metal_or_not`: metallic == 1 for chrome, brushed, every cymbal finish, brass, copper and aluminium; metallic == 0 for powder_black, lacquer, satin_fade, pearl, every head, felt, rubber, plastic, carpet, deck, shell_interior.
  - `test_roughness_targets`:
    - chrome ≤ 0.1; brushed 0.2–0.4;
    - powder_black 0.35–0.55;
    - cymbal brilliant ≤ 0.1, traditional 0.15–0.35, raw ≥ 0.4, dark ≥ 0.35;
    - lacquer `clearcoat_enabled` and `clearcoat_roughness` ≤ 0.05; satin_fade ≥ 0.5 without clearcoat;
    - coated head ≥ 0.7; clear head ≤ 0.1 with alpha transparency;
    - felt ≥ 0.9; rubber ≥ 0.8; carpet ≥ 0.9.
  - `test_generated_detail_present`:
    - `normal_enabled` with a texture for brushed, powder_black, traditional/raw/dark cymbals, coated head, felt, carpet, deck, wood finishes;
    - brushed and cymbals have `anisotropy_enabled`;
    - sparkle has `metallic_texture`;
    - wood finishes have `albedo_texture`.
  - `test_materials_shared_in_high_and_fresh_in_normal`: `Materials.hardware("chrome")` is the same instance twice in High, two distinct instances in Normal.
  - `test_maps_generate_fast`: `SurfaceMaps.clear_cache()`; min of 3 timed `generate_all()` runs (clearing between) ≤ 1500 ms. Every map is non-null and ≤ 512 px; normal maps average blue > 0.7.
  - `test_normal_mapped_meshes_have_tangents`: for every type at defaults in High, every MeshInstance3D whose material has `normal_enabled` has `ARRAY_FORMAT_TANGENT` on that surface.
- [ ] **Step 2:** Run `GODOT=/opt/godot/godot tools/test.sh pbr`. Expected: FAIL; `Pbr` and `SurfaceMaps` are undefined.
- [ ] **Step 3: Implement.**
  - Route inline materials through `Pbr` in High: brass/acrylic shells, timpani copper, rug carpet, and the cowbell (`Pbr.surface("painted", Color(0.05, 0.05, 0.05)).duplicate()` with `CULL_DISABLED`).
  - `StageView._build_stage`: `.duplicate()` the deck material before setting its colour and UV scale.
  - `main.set_detail("high")`:
    - if not `SurfaceMaps.is_ready()`: `status_bar.show_activity("Preparing high detail…")`, await two frames, `generate_all()`;
    - then set the level, `rebuild_all()`, `stage_view.apply(env)`, and `show_activity("")`.
- [ ] **Step 4: Verify.**
  - `pbr`, `detail_budget`, `high_detail_conformance`, `normal_unchanged`, then the full suite and smoke. Expected: all pass, `SMOKE OK`.
  - Shot: `tools/shot.sh .../hd-t6.png --detail=high --kit="Rock 5-piece"`. Read the image; metal must not look washed out or black.
- [ ] **Step 5: Commit**: `git add -A src tests && git commit -m "Physically based surfaces with generated texture maps"`

### Task 7: Reflections, surroundings and stage surfaces

**Files:**
- Create: `src/scene/reflection_rig.gd`
- Modify:
  - `src/scene/stage_view.gd`: hall sky; High stage deck, riser and skirt; `spot_positions`.
  - `src/scene/camera_rig.gd`: cull mask.
  - `src/main.gd`: rig wiring.
  - `tests/visual/catalog_board.gd`: optional `high` argument rendering through `StageView` + `ReflectionRig`.
  - `tests/smoke/smoke_runner.gd`
- Test: `tests/unit/test_reflections.gd`

**Interfaces:**
- Produces `class_name ReflectionRig extends Node3D`:
  - `const PROBE_LAYER := 20`, `const REFRESH_DELAY := 0.3`, `const MARGIN := 1.0`, `const MIN_SIZE := Vector3(4, 2.5, 4)`
  - `var probe: ReflectionProbe`, with `box_projection = true`, `max_distance = 30.0` and `update_mode = UPDATE_ONCE`.
  - `func set_enabled(on: bool) -> void`: on only in High detail.
  - `func set_live(on: bool) -> void`: `UPDATE_ALWAYS` while on.
  - `func fit(box: AABB) -> void`: probe centred on the box, size = box + 2 × MARGIN, at least MIN_SIZE.
  - `func set_surroundings(mode: String, spots: Array[Vector3]) -> void`:
    - `"floor"`: four emissive light panels (two overhead at 3.2 m, one left, one right);
    - `"stage"`: an emissive glare disc at each spot.
    - Panels and discs are unshaded `QuadMesh`/`CylinderMesh` on `PROBE_LAYER` only.
  - `func request_refresh() -> void`: debounced by REFRESH_DELAY; when due, sets `UPDATE_ALWAYS` for one frame, then back to `UPDATE_ONCE`.
  - `func is_refresh_pending() -> bool`
  - `func panel_count() -> int`
- On `StageView`:
  - `func spot_positions() -> Array[Vector3]`
  - In High detail, stage mode uses a dark hall `ProceduralSkyMaterial` (all colours ≤ 0.03) for reflections; floor mode and Normal keep today's sky material.
  - The High stage uses `Pbr` deck planks, a carpeted riser top and a cloth skirt.
- `CameraRig`: `_cam.set_cull_mask_value(ReflectionRig.PROBE_LAYER, false)`.
- `main`:
  - creates the rig in the viewport;
  - after every store change: `fit(kit_view.items_box())` and `request_refresh()`;
  - after an environment change: `set_surroundings(mode, stage_view.spot_positions())`;
  - `set_enabled(Detail.high())`;
  - `set_live(Detail.high() and live_reflections)`.

- [ ] **Step 1: Write the failing tests**
  - `test_probe_fits_kit_with_margin`: box (1×1×1 at the origin) gives size (4, 2.5, 4) by the minimum; a big box gets +2 m on each axis.
  - `test_refresh_is_debounced_and_pulses_once`:
    - in a SceneTree-attached rig, call `request_refresh()` three times within 0.1 s: pending;
    - process 0.35 s of frames: exactly one frame at `UPDATE_ALWAYS`, then `UPDATE_ONCE`, not pending.
  - `test_live_keeps_updating`: `set_live(true)` gives `UPDATE_ALWAYS` and stays so through refreshes.
  - `test_surroundings_are_probe_only`: floor gives 4 panels and stage with 3 spots gives 3 discs. Every surroundings mesh has `layers == 1 << (PROBE_LAYER - 1)`, and the camera rig's camera does not see that layer.
  - `test_stage_hall_sky_only_in_high`: stage + High gives a sky top colour ≤ 0.03; stage + Normal gives today's colour (0.36, 0.39, 0.45); floor + High gives today's colour.
  - `test_disabled_in_normal`: `set_enabled(false)` hides probe and surroundings.
- [ ] **Step 2:** Run `GODOT=/opt/godot/godot tools/test.sh reflections`. Expected: FAIL; `ReflectionRig` is undefined.
- [ ] **Step 3:** Implement and wire it. Smoke: in `_quality`, switch to High and stage mode; check the rig is enabled with one disc per spot, a non-black `capture_view(1)` frame, then floor mode.
- [ ] **Step 4: Verify.**
  - Full suite, smoke.
  - Shots `--detail=high` floor and `--detail=high --stage --effects=all`. Read both: chrome must show bright panel or spot reflections, and the stage background must stay dark. Fix what looks wrong before committing.
- [ ] **Step 5: Commit**: `git add -A src tests && git commit -m "High detail reflections: probe, studio panels, stage hall and surfaces"`

### Task 8: High detail drums

**Files:**
- Modify: `src/geometry/drum_shell.gd`; `src/catalog/drums/kick_drum.gd`, `snare_drum.gd`, `floor_tom.gd`, `rack_tom.gd`, `roto_tom.gd`, `drum_common.gd`; others only if a test or render shows a gap.
- Test: `tests/unit/test_high_drums.gd` (`before_each`: `Detail.set_level("high")`)

**Interfaces:**
- Consumes `Detail.tag/tiny/count`, `Pbr`, `MeshKit` (Task 5).
- Sub-part tags (tests count these):
  - `"tension_rod"`, `"swivel_nut"`, `"rod_washer"`, `"hoop_ear"`, `"lug_body"`, `"lug_screw"`, `"head_collar"`, `"shell_interior"`, `"vent_grommet"`, `"badge"`
  - `"claw"`, `"spur_tip"`, `"port_ring"`, `"memory_lock"`
  - `"snare_wire"`, `"snare_end_plate"`, `"strainer_lever"`, `"tension_knob"`, `"butt_plate"`, `"shell_bead"`
  - `"leg_bracket"`, `"eye_bolt"`, `"leg_foot"`, `"spindle"`
- Screws, washers, swivel nuts, claws and wires are `Detail.tiny`.

- [ ] **Step 1: Write the failing tests**
  - `test_shell_rods_nuts_washers_per_lug_and_head`: a 12×8 tom with two heads (`n = DrumShell.lug_count(12)`): rods, swivel nuts and washers each == n × 2.
  - `test_metal_hoops_have_an_ear_per_rod`: that tom has `"hoop_ear"` == n × 2. A wood-hooped 22" kick has 0.
  - `test_lugs_have_two_screws`: `count("lug_screw") == 2 * count("lug_body")` for the tom, a 14×5.5 snare and a 16×16 floor tom.
  - `test_heads_have_collars`: tom 2, single-headed tube tom 1.
  - `test_shell_interior_is_raw_wood`: the tagged node's material is `Pbr.surface("shell_interior")`.
  - `test_vent_grommet_and_badge`: 1 each when `vent`, 0 when not.
  - `test_kick_claws_spurs_port`: 22" kick has `"claw"` == `lug_count(22)` × 2 and `"spur_tip"` == 2; `"port_ring"` 1 with port, 0 without; `tom_mount` true gives `"memory_lock"` ≥ 1.
  - `test_snare_wires_and_strainer`: 20 wires, 2 end plates, 1 each of lever, knob and butt plate.
  - `test_metal_snare_bead`: brass and steel have 1 `"shell_bead"`; wood and aluminium 0; acrylic's shell material has alpha transparency.
  - `test_floor_tom_legs`: 3 brackets, 3 eye bolts, 3 feet.
  - `test_rack_tom_mount_has_memory_lock`: ≥ 1.
  - `test_roto_tom_spindle`: 1.
  - `test_lug_casings_fit_shallow_drums`: on an 8×3 snare, every `"lug_body"`'s `aabb_of_node` height is ≤ shell depth.
- [ ] **Step 2:** Run `GODOT=/opt/godot/godot tools/test.sh high_drums`. Expected: FAIL; the counts are 0.
- [ ] **Step 3:** Implement per spec §8.3 "Drums". Normal paths stay untouched.
- [ ] **Step 4: Verify.**
  - `high_drums`, `detail_budget`, `high_detail_conformance`, `normal_unchanged`, then the full suite.
  - Close-ups: `xvfb-run -a /opt/godot/godot --path . -s res://tests/visual/catalog_board.gd -- /tmp/claude-0/s/686705655503/scratchpad/hd-drums.png snare_drum,rack_tom,floor_tom,kick_drum high`.
  - Read the image; fix floating or intersecting parts.
- [ ] **Step 5: Commit**: `git add -A src tests && git commit -m "High detail drums"`

### Task 9: High detail cymbals and gong

**Files:**
- Modify: `src/geometry/cymbal_mesh.gd`, `src/geometry/stand_kit.gd` (`tilter` seat), `src/catalog/cymbals/hihat_cymbals.gd`, `cymbal_stack.gd`, `gong.gd`, `src/catalog/hardware/gong_stand.gd`
- Test: `tests/unit/test_high_cymbals.gd`

**Interfaces:**
- Tags:
  - cymbal: `"felt"`, `"wing_nut"`
  - tilter: `"felt"`, `"cup_washer"`, `"sleeve"`
  - hi-hat: `"clutch"`, `"lock_nut"`, `"cup_felt"`
  - gong: `"gong_boss"`, `"gong_cord"`, `"gong_hook"`
- In High, `CymbalMesh.build` uses profile steps × 2 (10→20 bell, 24→48 bow), `"metres"` UVs, and `MeshKit.lathe` segments via `Detail.segments`. The edge is rounded with 3 extra profile points.

- [ ] **Step 1: Write the failing tests**
  - `test_cymbal_seat`: a cymbal with topper has `"felt"` 1 and `"wing_nut"` 1; `StandKit.tilter("chrome")` has `"felt"` 1, `"cup_washer"` 1 and `"sleeve"` 1.
  - `test_hihat_clutch`: 1 clutch, ≥ 2 lock nuts, 1 cup felt.
  - `test_profile_is_finer_in_high`: profile point count in High ≥ 2 × Normal for "crash" 18".
  - `test_groove_pitch_constant`: the cymbal mesh's v range per metre of radius is equal (±1%) for 8", 14" and 24" crashes.
  - `test_gong_boss_cord_hooks`: a gong on its stand has 1 boss, ≥ 2 cords and ≥ 2 hooks across gong and stand.
  - `test_cymbal_triangles_bounded`: a 22" ride in High has ≤ 30,000 triangles.
- [ ] **Step 2:** Run `GODOT=/opt/godot/godot tools/test.sh high_cymbals`. Expected: FAIL.
- [ ] **Step 3:** Implement per spec §8.3 "Cymbals". Hammer marks and lathing come from `Pbr.cymbal` (Task 6). Use `Detail.tiny` on nuts and washers.
- [ ] **Step 4: Verify.** The same file set as Task 8 step 4. Close-up `catalog_board ... cymbal,hihat_cymbals,cymbal_stack,gong high`, read it, fix.
- [ ] **Step 5: Commit**: `git add -A src tests && git commit -m "High detail cymbals, hi-hat clutch and gong"`

### Task 10: High detail stands, pedals, throne, racks and clamps

**Files:**
- Modify: `src/geometry/stand_kit.gd` (`tripod`, `telescoping`, `boom`, `wing_bolt`); `src/catalog/hardware/*.gd` as listed in spec §8.3 "Stands and hardware"
- Test: `tests/unit/test_high_hardware.gd`

**Interfaces:**
- Tags:
  - shared: `"end_cap"`, `"bushing"`, `"memory_lock"`, `"key_bolt"`, `"wing"`, `"leg_hinge"`, `"rivet"`, `"rubber_foot"`, `"ratchet_teeth"`, `"t_bolt"`
  - pedal: `"footboard"`, `"heel_hinge"`, `"chain_link"`, `"sprocket"`, `"belt"`, `"cam"`, `"direct_link"`, `"spring_coil"`, `"beater_head"`, `"hoop_clamp_screw"`, `"u_joint"`
  - hi-hat: `"pull_rod"`, `"spring_housing"`
  - throne: `"seat_panel"`, `"piping"`, `"height_lock"`
  - snare stand: `"cradle_tip"`
- Chain links, rivets, key bolts and threads are `Detail.tiny`.

- [ ] **Step 1: Write the failing tests**
  - `test_tripod_detail`: a double-braced `StandKit.tripod` has 3 leg hinges, ≥ 6 rivets and 3 rubber feet.
  - `test_telescoping_detail`: 3 sections give 2 memory locks, 2 key bolts and 1 end cap.
  - `test_wing_bolt_has_wings`: `"wing"` == 2.
  - `test_kick_pedal_drive_variants`: chain ≥ 12 chain links + 1 sprocket; belt has belt + cam; direct has 1 direct link. Each has 1 spring coil and 1 beater head. Double pedal has 2 u-joints.
  - `test_hihat_stand_detail`: 1 pull rod, 1 spring housing, 1 footboard.
  - `test_throne_detail`: round seat ≥ 4 seat panels + piping; saddle likewise; 1 height lock.
  - `test_snare_stand_cradles`: 3 cradle tips.
  - `test_rack_clamps_have_t_bolts`: a drum rack at defaults has ≥ 1 t-bolt per clamp and ≥ 2 end caps.
- [ ] **Step 2:** Run `GODOT=/opt/godot/godot tools/test.sh high_hardware`. Expected: FAIL.
- [ ] **Step 3:** Implement per spec §8.3.
- [ ] **Step 4: Verify.** As in Task 8 step 4. Close-up `catalog_board ... kick_pedal,hihat_stand,throne,snare_stand,drum_rack high`, read it, fix.
- [ ] **Step 5: Commit**: `git add -A src tests && git commit -m "High detail stands, pedals, throne and racks"`

### Task 11: High detail percussion, electronics, rug and cables

**Files:**
- Modify: `src/catalog/percussion/accessories.gd`, `src/catalog/electronic/pads.gd`, `src/catalog/hardware/drum_rug.gd`, `src/geometry/cables.gd`, `src/catalog/drums/hand_drums.gd`, `src/catalog/drums/orchestral.gd`
- Test: `tests/unit/test_high_misc.gd`

**Interfaces:**
- Tags: `"jingle"` (tambourine pairs), `"module_button"`, `"module_display"`, `"pad_surface"`, `"rug_binding"`.

- [ ] **Step 1: Write the failing tests**
  - `test_tambourine_jingle_pairs`: `"jingle"` is even and ≥ 8.
  - `test_module_buttons_and_display`: ≥ 6 buttons, 1 display.
  - `test_pad_surfaces_by_kind`: a mesh pad's `"pad_surface"` material has a weave normal map; a rubber pad's has roughness ≥ 0.8.
  - `test_rug_binding`: 4 bindings, carpet material roughness ≥ 0.9.
  - `test_cowbell_is_still_square`: the High cowbell body's mesh has the same vertex count around as Normal (4 sides).
- [ ] **Step 2:** Run `GODOT=/opt/godot/godot tools/test.sh high_misc`. Expected: FAIL.
- [ ] **Step 3:** Implement per spec §8.3 "Percussion, electronics, rug". Hand and orchestral drums get `Pbr` surfaces and smoothing.
- [ ] **Step 4: Verify.** As in Task 8 step 4. Close-up `catalog_board ... percussion high` and `... electronic high`, read them, fix.
- [ ] **Step 5: Commit**: `git add -A src tests && git commit -m "High detail percussion, electronics, rug and cables"`

### Task 12: Whole-app checks, renders, README

**Files:**
- Modify: `tests/unit/test_detail_budget.gd` (first-switch timing), `tests/smoke/smoke_runner.gd`, `README.md`

**Interfaces:** consumes everything above.

- [ ] **Step 1: Write the failing test** `test_first_switch_with_textures_is_fast`: `SurfaceMaps.clear_cache()`; then time `generate_all()` + `set_level("high")` + `rebuild_all()` on the Metal kit, min of 3 runs clearing each time, ≤ 3000 ms. Run it. It may pass at once: record that in the ledger as a guard, not a red-green test.
- [ ] **Step 2: Smoke in High detail** with `--effects=all` in floor and stage mode (`_quality` extended): no engine errors, non-black frames, `capture_view(2)` succeeds.
- [ ] **Step 3: Renders for the user**:
  - `tools/shot.sh` `--kit="Rock 5-piece"` Normal and `--detail=high`, both `--view=front`;
  - `--detail=high --view=drummer`;
  - `--detail=high --stage --effects=all`;
  - catalog-board close-ups of the snare, toms, kick pedal, cymbal seat and hi-hat.

  Read each image; anything that floats, intersects or looks wrong gets fixed first.
- [ ] **Step 4: README.** Add a "Quality settings" section: what Normal and High detail are; each effect switch, with heavy ones marked; that settings are remembered per computer; and the `--detail=` and `--effects=` options.
- [ ] **Step 5: Exports.** Run `GODOT=/opt/godot/godot tools/export.sh`. Expected: both zips are built. Run the Linux binary under Xvfb with `-- --smoke --detail=high`. Expected: `SMOKE OK`.
- [ ] **Step 6:** Full suite and smoke. Expected: `ALL TESTS PASSED`, `SMOKE OK`.
- [ ] **Step 7: Commit**: `git add -A README.md tests src && git commit -m "High detail: whole-app checks, smoke in High, README"`
