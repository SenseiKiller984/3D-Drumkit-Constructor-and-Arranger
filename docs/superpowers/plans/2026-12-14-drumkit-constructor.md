# 3D Drumkit Constructor & Arranger Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A native Windows/Linux desktop app (Godot 4.8) for building a true-to-scale drum kit from a parametric catalog and arranging it on a floor or stage.

**Architecture:** The kit is a plain JSON-compatible Dictionary owned by `KitStore` (all edits, undo/redo). Part types are GDScript classes that turn parameters into Godot nodes and expose sockets (mount points); `KitWorld` composes floor placements and socket chains into world transforms. The 3D view and every panel are rebuilt from the store's document; planning checks (reach, overlap, ranges) are pure functions over the document.

**Tech Stack:** Godot 4.8-stable, GDScript, Forward+ renderer (auto-fallback to Compatibility), headless GDScript test runner, Xvfb + Mesa lavapipe for screenshot/smoke runs here, GitHub Actions for Windows/Linux exports.

**Spec:** `docs/superpowers/specs/2026-12-14-drumkit-constructor-design.md`

## Global Constraints

- Godot 4.8-stable, GDScript only (no C#/.NET), no addons, no third-party models, images or fonts. All meshes and textures are generated in code.
- Output is a native app: Windows x86_64 `.exe` and Linux x86_64 executable, `.pck` embedded. No HTML or web technology.
- 1 scene unit = 1 m. +Y up. The drummer faces −Z (Godot's forward); the drummer's right is +X; the audience is at −Z.
- Floor items: local origin at floor level; at `rot_y = 0` the item is oriented for a drummer at the origin facing −Z.
- Stored units: drum and cymbal sizes in inches (`"in"`), hardware lengths in centimetres (`"cm"`), angles in degrees (`"deg"`), environment dimensions in metres.
- Display units are a global toggle, `"in"` or `"cm"`, default `"in"`. Toggling never changes a stored value.
- Real-world ranges per spec §9. Free mode is off by default; values outside a parameter's range are only possible in free mode and are then flagged.
- Warnings (reach, overlap, range, cable) never block an action.
- Generic part names only — no brand names or trademarks (use "Tube toms", "Closed hi-hat arm").
- Kit files: `*.drumkit.json`, JSON object with `"format": "drumkit"`, `"version": 1`.
- Every edit to the kit goes through `KitStore` and is undoable.
- Every socket either lies in its item's local YZ plane (its axis within that plane) or names its mirror counterpart via `mirror_id`.

## Review Focus

1. **A parent disappears** (a stand with cymbals is deleted; a rack is switched from wrap-around to straight so its wing bars vanish): the pieces on it are removed with a notice "N pieces were removed because their mount went away", and one Undo brings everything back. → Task 4 tests.
2. **A damaged, hand-edited or newer kit file** (bad JSON, unknown part type, missing/out-of-range params, mount pointing at a missing parent, a mount cycle, a future version): loads what is valid, lists what was dropped, refuses newer versions with a clear message, never crashes. → Task 5 tests.
3. **Unit toggles and slider drags**: switching in↔cm any number of times leaves stored values bit-identical; one slider drag is one undo step. → Task 1 and Task 4 tests.
4. **Pieces at stage or riser edges, and switching Floor↔Stage**: each floor item sits on the surface under its origin; turning the stage off drops everything to the floor; nothing ends up below the hall floor. → Task 3 tests.
5. **Odd but valid moves**: mounting something onto its own child, onto a full socket, or onto an incompatible socket is refused with a reason; adding a cymbal with nothing selected brings its default stand. → Task 4 tests.

---

## Conventions every task relies on

**Running tests.** `tools/test.sh [filter]` imports the project and runs `res://tests/run_tests.gd` headless. Passing output ends with `ALL TESTS PASSED (<n>)`; failing output ends with `FAILED <k> of <n>` and exits 1. `tools/test.sh` uses `$GODOT`, defaulting to `godot`. In this environment `GODOT=/opt/godot/godot` (Task 1 installs it there).

**Test files.** `tests/unit/test_<topic>.gd`, `extends TestCase`, test methods `func test_<name>() -> void`. `TestCase` provides `assert_eq(a, b, msg := "")`, `assert_true(c, msg := "")`, `assert_false(c, msg := "")`, `assert_near(a: float, b: float, eps := 1e-4, msg := "")`, `assert_vec_near(a: Vector3, b: Vector3, eps := 1e-4, msg := "")`, `assert_has(container, value, msg := "")`, `fail(msg)`, and optional `before_each()`. The runner calls `Catalog.register_all()` once before the tests (from Task 7 on; before that it is a no-op stub).

**Data shapes (plain Dictionaries, JSON-safe).**

```
doc = {
  "format": "drumkit", "version": 1, "name": String,
  "units": "in" | "cm", "free_mode": bool,
  "environment": {
    "mode": "floor" | "stage",
    "stage": {"width": 8.0, "depth": 6.0, "height": 0.6},          # metres, centred on origin
    "riser": {"enabled": false, "width": 2.4, "depth": 2.4, "height": 0.4, "x": 0.0, "z": 0.0}
  },
  "drummer": {"visible": false, "height_cm": 175.0, "show_reach": false},
  "items": [item, ...]
}
item = {"id": String, "type": String, "params": Dictionary, "placement": placement, "locked": bool}
placement = {"kind": "floor", "x": float, "z": float, "rot_y": float}          # metres, degrees
          | {"kind": "mount", "parent": String, "socket": String, "along": float, "spin": float}  # along 0..1, spin degrees
strike point = {"id": String, "label": String, "limb": "hand"|"foot", "pos": Vector3, "normal": Vector3, "ring": float}  # local; ring = radius of playing ring in m (0 = point)
collision shape = {"type": "cylinder", "center": Vector3, "axis": Vector3, "radius": float, "half_height": float}
                | {"type": "capsule", "a": Vector3, "b": Vector3, "radius": float}            # local
warning = {"kind": "reach"|"overlap"|"range"|"cable", "ids": PackedStringArray, "message": String}
new item spec = {"ref": String, "type": String, "params": Dictionary (optional),
                 "placement": floor placement | {"kind": "mount", "parent": id OR "parent_ref": ref, "socket": String, "along": float, "spin": float}}
```

**Socket frame rule** (`Socket.frame(origin, axis)`): `y = axis.normalized()`; `zr = Vector3(0,0,1) - y * y.z`, or if `zr.length() < 1e-3` then `zr = Vector3(0,1,0) - y * y.y`; `z = zr.normalized()`; `x = y.cross(z).normalized()`; `z = x.cross(y)`; basis `(x, y, z)`. A mounted item's local +Y lies along the socket axis. `spin` rotates about that axis.

**World transform of an item.** Floor: `Transform3D(Basis(UP, deg_to_rad(rot_y)), Vector3(x, KitWorld.surface_height(env, x, z), z))`. Mounted: `world(parent) * socket.pose(along) * Transform3D(Basis(UP, deg_to_rad(spin))) * child_type.mount_offset(child_params)`.

**Mirror rule.** Mirror plane is `x = c`, with `c` = x of the first throne item, or 0 if there is none. Floor items: `x → 2c − x`, `rot_y → −rot_y`. Mounted items: `spin → −spin`, socket → its `mirror_id` if it has one (`along` unchanged). Params: `mirror = "negate"` → `v → −v`; `"swap_enum"` → swap the two options of a two-option enum; `"pair:<other>"` → exchange values with `<other>`. Riser `x → 2c − x`.

---

### Task 1: Project skeleton, test runner, units, parameter definitions

**Files:**
- Create: `project.godot` (name "Drumkit Constructor", window 1600×900, minimum 1280×720, `rendering/rendering_device/fallback_to_opengl3=true`, MSAA 3D 4×), `main.tscn`, `src/main.gd` (placeholder `Node` that prints "Drumkit Constructor"), `icon.svg` (simple drum glyph), `.gitignore` (`.godot/`, `build/`, `*.tmp`)
- Create: `tools/test.sh`, `tests/run_tests.gd`, `tests/test_case.gd`
- Create: `src/core/units.gd`, `src/core/param_def.gd`, `src/catalog/catalog.gd` (stub `static func register_all() -> void: pass`)
- Test: `tests/unit/test_units.gd`, `tests/unit/test_param_def.gd`

**Interfaces:**
- Produces: `class_name Units` — `static func to_m(v: float, unit: String) -> float` (`"in"`, `"cm"`, `"m"`), `static func from_m(m: float, unit: String) -> float`, `static func format_length(m: float, display: String) -> String`, `static func format_param(v: float, unit: String, display: String) -> String`, `static func size_label(diameter_in: float, depth_in: float, display: String) -> String`, `static func trim(v: float, decimals := 1) -> String`.
- Produces: `class_name ParamDef extends RefCounted` with fields `key, label, kind ("number"|"enum"|"bool"|"color"|"ref"), unit, min_value, max_value, step, default_value, options: Array ([[value, label], ...]), ref_types: PackedStringArray, group: String, mirror: String`; constructors `static number(key, label, unit, min_v, max_v, default_v, step := 0.0)` (step 0 → in: 0.25, cm: 0.5, deg: 1, count: 1), `static choice(key, label, options: Array, default_v: String)`, `static boolean(key, label, default_v: bool)`, `static color(key, label, default_hex: String)`, `static ref(key, label, ref_types: PackedStringArray)`; fluent `in_group(g) -> ParamDef`, `mirrored(m) -> ParamDef`; `free_limits() -> Vector2`; `in_range(v) -> bool`; `clamp_value(v, free_mode: bool) -> Variant`; `static defaults(defs: Array) -> Dictionary`; `static sanitize(defs: Array, params: Dictionary, free_mode: bool) -> Dictionary`.

- [ ] **Step 1: Install Godot for this session.** Copy the downloaded 4.8 binary to `/opt/godot/godot`; unpack the export templates into `~/.local/share/godot/export_templates/4.8.stable/`. Run: `/opt/godot/godot --headless --version` → `4.8.stable.official.6b1d9928d`.

- [ ] **Step 2: Write the runner, `TestCase`, and failing tests.**

```gdscript
# test_units.gd
func test_length_conversions():
    assert_near(Units.to_m(14.0, "in"), 0.3556)
    assert_near(Units.to_m(56.0, "cm"), 0.56)
    assert_near(Units.from_m(0.3556, "in"), 14.0)
func test_format_length():
    assert_eq(Units.format_length(0.5, "in"), "19.7 in")
    assert_eq(Units.format_length(1.82, "in"), "5 ft 11.7 in")
    assert_eq(Units.format_length(0.356, "cm"), "35.6 cm")
    assert_eq(Units.format_length(1.82, "cm"), "182 cm")
func test_format_param():
    assert_eq(Units.format_param(14.0, "in", "in"), "14 in")
    assert_eq(Units.format_param(14.0, "in", "cm"), "35.6 cm")
    assert_eq(Units.format_param(56.0, "cm", "in"), "22 in")
    assert_eq(Units.format_param(20.0, "deg", "cm"), "20°")
    assert_eq(Units.format_param(4.0, "count", "in"), "4")
func test_size_label():
    assert_eq(Units.size_label(10, 8, "in"), "10 × 8 in")
    assert_eq(Units.size_label(14, 5.5, "cm"), "35.6 × 14 cm")
# test_param_def.gd
func test_number_clamps_to_real_range():
    var d := ParamDef.number("height", "Height", "cm", 75, 185, 140)
    assert_eq(d.clamp_value(300.0, false), 185.0)
    assert_eq(d.clamp_value(300.0, true), 300.0)
    assert_eq(d.clamp_value(900.0, true), 555.0)   # free limit = max * 3
    assert_false(d.in_range(300.0))
func test_sanitize_fills_drops_and_coerces():
    var defs := [ParamDef.number("size", "Size", "in", 6, 26, 18), ParamDef.choice("kind", "Kind", [["ride","Ride"],["crash","Crash"]], "ride"), ParamDef.boolean("rivets", "Rivets", false), ParamDef.color("color", "Colour", "#aa2222")]
    var out := ParamDef.sanitize(defs, {"size": "20", "kind": "bogus", "junk": 1, "color": "red"}, false)
    assert_eq(out, {"size": 20.0, "kind": "ride", "rivets": false, "color": "#aa2222"})
func test_unit_toggle_never_changes_stored_values():   # Review Focus 3
    var d := ParamDef.number("depth", "Depth", "in", 3, 9, 5.5)
    var v := 5.5
    for i in 50: Units.format_param(v, d.unit, "cm" if i % 2 == 0 else "in")
    assert_eq(v, 5.5)
    assert_eq(Units.from_m(Units.to_m(35.6, "cm"), "cm"), 35.6)
```

- [ ] **Step 3: Run `tools/test.sh`** → FAIL (`Units` not found).
- [ ] **Step 4: Implement `Units` and `ParamDef`.** `format_length`: cm → `round(m*100)` with no decimals at ≥ 100 cm, else one decimal trimmed; in → if ≥ 24 in, `"<ft> ft <in> in"`, else one decimal trimmed. `free_limits`: lengths `(0, max*3)`, deg `(-180, 180)`, count `(1, max*2)`. `sanitize` drops unknown keys, fills missing keys with defaults, coerces numeric strings, invalid enum/colour → default, then clamps.
- [ ] **Step 5: Run `tools/test.sh`** → `ALL TESTS PASSED`.
- [ ] **Step 6: Commit** `git add -A && git commit -m "Godot project skeleton, test runner, units and params"`.

---

### Task 2: Sockets, part types, registry

**Files:**
- Create: `src/core/socket.gd`, `src/core/part_type.gd`, `src/core/part_registry.gd`
- Test: `tests/unit/test_socket.gd`, `tests/unit/test_registry.gd`

**Interfaces:**
- Consumes: `ParamDef` (Task 1).
- Produces: `class_name Socket extends RefCounted` — fields `id, kind, label, capacity (int, -1 = unlimited), mirror_id`; `static at(id, kind, label, origin: Vector3, axis: Vector3, capacity := 1) -> Socket`; `static tube(id, label, points: PackedVector3Array, radius: float) -> Socket` (kind `"tube"`, capacity −1); `with_mirror(id) -> Socket`; `pose(along: float) -> Transform3D`; `length() -> float`; `is_tube() -> bool`; `static frame(origin: Vector3, axis: Vector3) -> Transform3D` (Socket frame rule above).
- Produces: socket kinds (constants on `Socket`): `CYMBAL_POST="cymbal-post"`, `HIHAT="hihat"`, `TOM_POST="tom-post"`, `SNARE_BASKET="snare-basket"`, `TUBE="tube"`, `CLAMP_OUT="clamp-out"`, `BASS_DRUM_MOUNT="bass-drum-mount"`, `PEDAL_HOOP="pedal-hoop"`, `PERCUSSION_POST="percussion-post"`, `GONG_HANG="gong-hang"`.
- Produces: `class_name PartType extends RefCounted` — fields `id, name, category ("drums"|"cymbals"|"hardware"|"percussion"|"electronic"), subcategory, description, params: Array[ParamDef], mounts_on: PackedStringArray (contains "floor" for floor items), default_holder := "", in_footprint := true`; virtuals with defaults `sockets(p) -> Array[Socket]` (`[]`), `build(p) -> Node3D` (abstract, push_error), `mount_offset(p) -> Transform3D` (identity), `strike_points(p) -> Array[Dictionary]` (`[]`), `collision_shapes(p) -> Array[Dictionary]` (`[]`), `parts_label(p, display) -> String` (`name`), `cable_anchor(p) -> Variant` (`null`); helpers `defaults() -> Dictionary`, `param(key) -> ParamDef`, `is_floor() -> bool`, `socket(p, socket_id) -> Socket`.
- Produces: `class_name PartRegistry` — `static register(t: PartType)` (duplicate id → push_error, ignored), `static get_type(id) -> PartType` (null if unknown), `static all() -> Array[PartType]` (ordered drums, cymbals, hardware, percussion, electronic, then name), `static clear()`.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_frame_rule_vertical_axis():
    var t := Socket.frame(Vector3(1,2,3), Vector3.UP)
    assert_vec_near(t.origin, Vector3(1,2,3))
    assert_vec_near(t.basis.y, Vector3.UP); assert_vec_near(t.basis.z, Vector3(0,0,1)); assert_vec_near(t.basis.x, Vector3(1,0,0))
func test_frame_rule_axis_along_z_uses_up_reference():
    var t := Socket.frame(Vector3.ZERO, Vector3(0,0,1))
    assert_vec_near(t.basis.y, Vector3(0,0,1)); assert_vec_near(t.basis.z, Vector3(0,1,0)); assert_vec_near(t.basis.x, Vector3(-1,0,0))
    assert_near(t.basis.determinant(), 1.0)
func test_tube_pose_by_arc_length():
    var s := Socket.tube("bar", "Bar", PackedVector3Array([Vector3(0,1,0), Vector3(1,1,0), Vector3(1,1,1)]), 0.02)
    assert_near(s.length(), 2.0)
    assert_vec_near(s.pose(0.25).origin, Vector3(0.5,1,0))
    assert_vec_near(s.pose(0.75).origin, Vector3(1,1,0.5))
    assert_vec_near(s.pose(0.75).basis.y, Vector3(0,0,1))
    assert_vec_near(s.pose(-1.0).origin, Vector3(0,1,0))   # along clamped to 0..1
func test_registry_orders_and_finds():
    PartRegistry.clear()
    PartRegistry.register(_fixture("zz_cymbal", "cymbals")); PartRegistry.register(_fixture("aa_stand", "hardware")); PartRegistry.register(_fixture("kick", "drums"))
    assert_eq(PartRegistry.all().map(func(t): return t.id), ["kick", "zz_cymbal", "aa_stand"])
    assert_eq(PartRegistry.get_type("nope"), null)
```

- [ ] **Step 2: Run `tools/test.sh socket`** → FAIL.
- [ ] **Step 3: Implement `Socket`, `PartType`, `PartRegistry`.** `PartRegistry` uses a `static var _types := {}`. Before each test file the runner calls `PartRegistry.clear()`, `Catalog.register_all()` and `FixtureTypes.register()` (Task 3), so a file that clears the registry can't leak into the next one.
- [ ] **Step 4: Run `tools/test.sh`** → PASS.
- [ ] **Step 5: Commit** "Sockets, part types and registry".

---

### Task 3: Kit document, mount rules, world transforms

**Files:**
- Create: `src/core/kit_doc.gd`, `src/core/mount_rules.gd`, `src/core/kit_world.gd`
- Test: `tests/unit/test_kit_world.gd`, `tests/unit/test_mount_rules.gd`, `tests/fixtures/fixture_types.gd` (`class_name FixtureTypes`, `static register()`; test-only part types: `fx_post` floor item, param `height` cm 50–185 **100**, with a `top` cymbal-post at y = `height` and a vertical `tube` from 0 to `height`; `fx_disc` mounts on cymbal-post, `default_holder = "fx_post"`; `fx_clamp` mounts on tube, socket `out` (clamp-out) at (0.06, 0, 0) axis UP; `fx_arm` mounts on clamp-out, socket `top` (cymbal-post) at (0, 0.3, 0); `fx_rack` floor item, param `wings` bool **true**, tubes `wing_left`/`wing_right` (mirror pair) only while `wings` is true)

**Interfaces:**
- Consumes: `Socket`, `PartType`, `PartRegistry`.
- Produces: `class_name KitDoc` — `const FORMAT := "drumkit"`, `const VERSION := 1`; `static new_doc(name := "Untitled kit") -> Dictionary` (shape above, empty items); `static floor_placement(x, z, rot_y := 0.0) -> Dictionary`; `static mount_placement(parent, socket, along := 0.5, spin := 0.0) -> Dictionary`; `static new_id() -> String` (`"i"` + 10 hex chars); `static find_item(doc, id) -> Dictionary` (`{}` if absent); `static children_of(doc, id) -> PackedStringArray`; `static descendants_of(doc, id) -> PackedStringArray`; `static first_throne(doc) -> Dictionary`.
- Produces: `class_name MountRules` — `static can_mount(doc, child_type_id: String, child_id: String, parent_id: String, socket_id: String) -> String` returns `""` when allowed, else one of: `"That piece no longer exists."`, `"<Parent name> has no '<socket>' mount."`, `"A <child name> can't go on a <socket label>."`, `"That mount is already in use."`, `"A piece can't be mounted on itself or on something mounted on it."`. Capacity counts other items on the same parent+socket (excluding `child_id`).
- Produces: `class_name KitWorld` — `static surface_height(env, x, z) -> float`; `static compute(doc) -> Dictionary` returning `{"xforms": {id: Transform3D}, "orphans": PackedStringArray}`; `static socket_world(doc, world: Dictionary, item_id, socket_id, along) -> Transform3D`. Items with a missing parent/socket or in a cycle are orphans placed at the origin on the floor.

`surface_height`: riser rect (if enabled) → `base + riser.height`, where `base` = stage height if the riser's centre is on the stage (stage mode), else 0; otherwise in stage mode inside the stage rect `[-w/2, w/2] × [-d/2, d/2]` → stage height; otherwise 0. Rect edges inclusive.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_surface_heights_floor_stage_riser():   # Review Focus 4
    var env := KitDoc.new_doc()["environment"]
    assert_eq(KitWorld.surface_height(env, 0, 0), 0.0)
    env["mode"] = "stage"
    assert_eq(KitWorld.surface_height(env, 0, 0), 0.6)
    assert_eq(KitWorld.surface_height(env, 4.0, 0), 0.6)        # on the edge
    assert_eq(KitWorld.surface_height(env, 4.01, 0), 0.0)       # off the stage
    env["riser"]["enabled"] = true
    assert_near(KitWorld.surface_height(env, 1.0, 1.0), 1.0)    # 0.6 + 0.4
    env["mode"] = "floor"
    assert_near(KitWorld.surface_height(env, 1.0, 1.0), 0.4)    # riser stands on the hall floor
func test_floor_item_sits_on_surface_and_rotates():
    var doc := _doc_with([{"id":"a","type":"fx_post","params":{"height":100.0},"placement":KitDoc.floor_placement(1,2,90)}])
    doc["environment"]["mode"] = "stage"
    var w := KitWorld.compute(doc)["xforms"]["a"] as Transform3D
    assert_vec_near(w.origin, Vector3(1,0.6,2)); assert_vec_near(w.basis.z, Vector3(1,0,0))
func test_mount_chain_post_clamp_arm_disc():
    # post at origin h=100cm; clamp on tube at along 0.5 spin 90; arm on clamp; disc on arm top
    var w := KitWorld.compute(_chain_doc())["xforms"]
    assert_vec_near((w["clamp"] as Transform3D).origin, Vector3(0, 0.5, 0))
    assert_vec_near((w["disc"] as Transform3D).origin, Vector3(0, 0.8, -0.06))   # out offset rotated by spin 90° about +Y
func test_orphans_and_cycles_do_not_crash():
    var doc := _doc_with([{"id":"x","type":"fx_disc","params":{},"placement":KitDoc.mount_placement("ghost","top")},
        {"id":"p","type":"fx_clamp","params":{},"placement":KitDoc.mount_placement("q","out")},
        {"id":"q","type":"fx_clamp","params":{},"placement":KitDoc.mount_placement("p","out")}])
    var r := KitWorld.compute(doc)
    assert_eq(Array(r["orphans"]).size(), 3)
func test_mount_rules():   # Review Focus 5
    var doc := _chain_doc()
    assert_eq(MountRules.can_mount(doc, "fx_disc", "", "post", "top"), "")
    assert_true(MountRules.can_mount(doc, "fx_disc", "", "arm", "top").begins_with("That mount"))   # disc already there
    assert_true(MountRules.can_mount(doc, "fx_disc", "", "post", "tube").begins_with("A "))
    assert_true(MountRules.can_mount(doc, "fx_clamp", "clamp", "arm", "top").begins_with("A "))
    assert_true(MountRules.can_mount(doc, "fx_post", "post", "clamp", "out") != "")    # cycle or kind
    assert_eq(MountRules.can_mount(doc, "fx_clamp", "", "post", "tube"), "")           # tubes are unlimited
```

- [ ] **Step 2: Run `tools/test.sh world`** → FAIL.
- [ ] **Step 3: Implement `KitDoc`, `MountRules`, `KitWorld`.** `compute` memoises per id, tracks an in-progress set to detect cycles, and caches `type.sockets(params)` per item.
- [ ] **Step 4: Run `tools/test.sh`** → PASS.
- [ ] **Step 5: Commit** "Kit document, mount rules and world transforms".

---

### Task 4: Kit store (edits, undo, gestures), mirror, add planning

**Files:**
- Create: `src/core/kit_store.gd`, `src/core/kit_mirror.gd`, `src/core/plan_add.gd`
- Test: `tests/unit/test_kit_store.gd`, `tests/unit/test_mirror.gd`, `tests/unit/test_plan_add.gd`

**Interfaces:**
- Consumes: Task 1–3 classes, fixture types.
- Produces: `class_name KitStore extends RefCounted` — `signal changed(reason: String)` (`"load"`, `"items"`, `"params"`, `"settings"`, `"undo"`, `"redo"`); `signal notice(text: String)`; `var doc: Dictionary` (read-only by convention); `_init(initial: Dictionary = {})`; `add_items(specs: Array) -> PackedStringArray` (one undo step; resolves `parent_ref`; refuses whole batch and returns `[]` + notice if any mount is refused); `add_item(type_id, placement, params := {}) -> String`; `update_params(id, patch: Dictionary)` (sanitized with the type's defs and `free_mode`; afterwards removes any item whose socket vanished, with descendants, in the same undo step, emitting notice `"1 piece was removed because its mount went away."` / `"<n> pieces were removed because their mount went away."`); `set_placement(id, placement) -> String` (reason or `""`); `remove(ids)` (cascades to descendants); `duplicate_items(ids) -> PackedStringArray` (copies subtrees; floor copies offset +0.25 m x); `move_floor(ids, dx, dz)`; `rotate_floor(ids, degrees, center: Vector2)` (orbits positions about `center` and adds to `rot_y`); `mirror_kit()`; `set_setting(path: String, value) -> void` for `name`, `units`, `free_mode`, `environment.mode`, `environment.stage.{width,depth,height}`, `environment.riser.{enabled,width,depth,height,x,z}`, `drummer.{visible,height_cm,show_reach}` (clamped: stage width 2–20, depth 2–15, height 0.2–1.5; riser width/depth 1–4, height 0.1–0.8; height_cm 150–200); `load_doc(d)` (clears history); `begin_gesture()` / `end_gesture()` (everything between is one undo step); `undo() -> bool`, `redo() -> bool`, `can_undo() -> bool`, `can_redo() -> bool`. History: whole-doc snapshots (`duplicate(true)`), max 200.
- Produces: `class_name KitMirror` — `static mirrored(doc: Dictionary) -> Dictionary` (Mirror rule above).
- Produces: `class_name PlanAdd` — `static plan(doc, type_id: String, selected_id: String, at: Vector2, clamp_type := "multi_clamp") -> Dictionary` → `{"specs": Array}` or `{"error": String}`. Order of attempts: (1) floor type → floor spec at `at`; (2) selected item has a free compatible socket → mount there (first in socket order); (3) type mounts on `clamp-out` and selected has a tube socket → a `clamp_type` item on its first tube at along 0.6, then the item on the clamp's `out`; (4) `default_holder` → holder on the floor at `at`, item on the holder's first compatible socket; (5) error `"Select a stand or mount for the <name> first."`.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_add_update_undo_redo():
    var s := KitStore.new()
    var id := s.add_item("fx_post", KitDoc.floor_placement(0,0))
    s.update_params(id, {"height": 120.0})
    assert_eq(KitDoc.find_item(s.doc, id)["params"]["height"], 120.0)
    assert_true(s.undo()); assert_eq(KitDoc.find_item(s.doc, id)["params"]["height"], 100.0)
    assert_true(s.redo()); assert_eq(KitDoc.find_item(s.doc, id)["params"]["height"], 120.0)
func test_slider_drag_is_one_undo_step():   # Review Focus 3
    var s := KitStore.new(); var id := s.add_item("fx_post", KitDoc.floor_placement(0,0))
    s.begin_gesture()
    for h in range(100, 160, 5): s.update_params(id, {"height": float(h)})
    s.end_gesture()
    s.undo(); assert_eq(KitDoc.find_item(s.doc, id)["params"]["height"], 100.0)
func test_remove_cascades_and_undo_restores():   # Review Focus 1
    var s := KitStore.new(_chain_doc())
    s.remove(PackedStringArray(["post"]))
    assert_eq(s.doc["items"].size(), 0)
    s.undo(); assert_eq(s.doc["items"].size(), 4)
func test_vanished_socket_removes_children_with_notice():   # Review Focus 1
    var s := KitStore.new(_doc_with_fx_rack_wings())   # fx_rack has wing tubes only when "wings" = true
    var notes := []; s.notice.connect(func(t): notes.append(t))
    s.update_params("rack", {"wings": false})
    assert_eq(notes, ["2 pieces were removed because their mount went away."])
    s.undo(); assert_eq(s.doc["items"].size(), 3)
func test_refused_mount_keeps_doc():   # Review Focus 5
    var s := KitStore.new(_chain_doc())
    assert_true(s.set_placement("post", KitDoc.mount_placement("clamp", "out")) != "")
    assert_eq(KitDoc.find_item(s.doc, "post")["placement"]["kind"], "floor")
func test_settings_are_clamped_and_undoable():
    var s := KitStore.new(); s.set_setting("environment.stage.height", 5.0)
    assert_eq(s.doc["environment"]["stage"]["height"], 1.5)
    s.set_setting("units", "cm"); s.undo(); assert_eq(s.doc["units"], "in")
func test_rotate_group_about_center():
    var s := KitStore.new(); var a := s.add_item("fx_post", KitDoc.floor_placement(1,0))
    s.rotate_floor(PackedStringArray([a]), 90, Vector2.ZERO)
    var p: Dictionary = KitDoc.find_item(s.doc, a)["placement"]
    assert_near(p["x"], 0.0); assert_near(p["z"], -1.0); assert_near(p["rot_y"], 90.0)
# test_mirror.gd
func test_mirror_twice_is_identity():
    var d := _chain_doc_with_throne_at(0.3)
    assert_eq(KitMirror.mirrored(KitMirror.mirrored(d)), d)
func test_mirror_reflects_world_positions_across_throne():
    var d := _chain_doc_with_throne_at(0.3)
    var a := KitWorld.compute(d)["xforms"]; var b := KitWorld.compute(KitMirror.mirrored(d))["xforms"]
    for id in a: assert_vec_near((b[id] as Transform3D).origin, Vector3(0.6 - a[id].origin.x, a[id].origin.y, a[id].origin.z), 1e-4, id)
# test_plan_add.gd
func test_cymbal_with_nothing_selected_brings_default_stand():   # Review Focus 5
    var r := PlanAdd.plan(KitDoc.new_doc(), "fx_disc", "", Vector2(0.5, 0))   # fx_disc.default_holder = "fx_post"
    assert_eq(r["specs"].map(func(s): return s["type"]), ["fx_post", "fx_disc"])
func test_arm_on_selected_stand_gets_a_clamp():
    var r := PlanAdd.plan(_post_only_doc(), "fx_arm", "post", Vector2.ZERO, "fx_clamp")
    assert_eq(r["specs"].map(func(s): return s["type"]), ["fx_clamp", "fx_arm"])
func test_no_target_gives_reason():
    assert_true(PlanAdd.plan(KitDoc.new_doc(), "fx_clamp", "", Vector2.ZERO).has("error"))
```

- [ ] **Step 2: Run `tools/test.sh store`** → FAIL.
- [ ] **Step 3: Implement `KitStore`, `KitMirror`, `PlanAdd`.**
- [ ] **Step 4: Run `tools/test.sh`** → PASS.
- [ ] **Step 5: Commit** "Kit store with undo, mirror and add planning".

---

### Task 5: Kit files and autosave

**Files:**
- Create: `src/core/kit_file.gd`, `src/core/autosave.gd`
- Test: `tests/unit/test_kit_file.gd`

**Interfaces:**
- Consumes: `KitDoc`, `PartRegistry`, `ParamDef.sanitize`, `KitWorld.compute` (for cycle/orphan detection).
- Produces: `class_name KitFile` — `const EXTENSION := ".drumkit.json"`; `static serialize(doc) -> String` (tab-indented JSON); `static parse(text: String) -> Dictionary` → `{"doc": Dictionary, "notes": PackedStringArray}` or `{"error": String}`; `static save(path: String, doc) -> Error` (write `path + ".tmp"` then rename); `static load_path(path: String) -> Dictionary` (as `parse`, plus `{"error": "Couldn't read <file>."}`).
- Produces: `class_name Autosave extends Node` — `const PATH := "user://autosave.drumkit.json"`; `attach(store: KitStore)` (debounced 1.0 s save after `changed`; saves on `NOTIFICATION_WM_CLOSE_REQUEST`); `static restore() -> Dictionary` (`{}` if missing or invalid).

Parse rules: not JSON or no `"format": "drumkit"` → `{"error": "This isn't a drum kit file."}`; `version > KitDoc.VERSION` → `{"error": "This kit was made by a newer version of the app."}`; migrations are a `const MIGRATIONS := {}` map from version → Callable (empty for v1); missing top-level keys filled from `KitDoc.new_doc()`; unknown part types dropped (note `"Skipped 1 unknown part: 'laser_harp'."`); params sanitized; non-numeric placement fields → 0; duplicate ids re-issued; orphans and cycle members dropped with their descendants (note `"Removed 2 pieces whose mount was missing."`).

- [ ] **Step 1: Write failing tests** (Review Focus 2):

```gdscript
func test_round_trip_is_identical():
    var d := _sample_doc(); var r := KitFile.parse(KitFile.serialize(d))
    assert_eq(r["doc"], d); assert_eq(r["notes"].size(), 0)
func test_not_a_kit_file():
    assert_eq(KitFile.parse("{oops")["error"], "This isn't a drum kit file.")
    assert_eq(KitFile.parse("{\"hello\": 1}")["error"], "This isn't a drum kit file.")
func test_newer_version_refused():
    assert_eq(KitFile.parse("{\"format\":\"drumkit\",\"version\":99,\"items\":[]}")["error"], "This kit was made by a newer version of the app.")
func test_damaged_items_are_dropped_with_notes():
    var r := KitFile.parse(_damaged_json())   # unknown type, out-of-range height 900, missing params, orphan mount, 2-item cycle
    assert_eq(r["doc"]["items"].size(), 1)
    assert_eq(r["doc"]["items"][0]["params"]["height"], 185.0)   # clamped (free_mode false)
    assert_eq(Array(r["notes"]), ["Skipped 1 unknown part: 'laser_harp'.", "Removed 3 pieces whose mount was missing."])
func test_save_and_load_path():
    var p := "user://test_kit.drumkit.json"
    assert_eq(KitFile.save(p, _sample_doc()), OK)
    assert_eq(KitFile.load_path(p)["doc"], _sample_doc())
```

- [ ] **Step 2: Run `tools/test.sh kit_file`** → FAIL.
- [ ] **Step 3: Implement `KitFile` and `Autosave`.**
- [ ] **Step 4: Run `tools/test.sh`** → PASS.
- [ ] **Step 5: Commit** "Kit files with validation, and autosave".

---

### Task 6: Geometry toolkit, materials, catalog conformance suite

**Files:**
- Create: `src/geometry/mesh_kit.gd`, `src/geometry/materials.gd`, `src/geometry/drum_shell.gd`, `src/geometry/cymbal_mesh.gd`, `src/geometry/stand_kit.gd`
- Test: `tests/unit/test_geometry.gd`, `tests/unit/test_catalog_conformance.gd`

**Interfaces:**
- Produces: `class_name MeshKit` — `static lathe(profile: PackedVector2Array, segments := 48) -> ArrayMesh` (points are (radius, y); radial UVs; smooth normals); `static tube(a: Vector3, b: Vector3, radius: float, mat: Material, segments := 12) -> MeshInstance3D`; `static cylinder(radius, height, mat, segments := 32) -> MeshInstance3D` (centred); `static ring(radius, tube_radius, mat) -> MeshInstance3D` (torus in XZ plane); `static box(size: Vector3, mat) -> MeshInstance3D`; `static aabb_of(root: Node3D) -> AABB` (union of mesh AABBs in `root`'s space; works headless).
- Produces: `class_name Materials` — finishes `const DRUM_FINISHES := [["lacquer","Lacquer"],["sparkle","Sparkle"],["wood_natural","Natural wood"],["wood_dark","Dark wood"],["wood_red","Mahogany"],["satin_fade","Satin fade"],["pearl_white","White pearl"],["pearl_black","Black pearl"]]`, `const HARDWARE_FINISHES := [["chrome","Chrome"],["black","Black"],["brushed","Brushed"]]`, `const CYMBAL_FINISHES := [["traditional","Traditional"],["brilliant","Brilliant"],["raw","Raw"],["dark","Dark"]]`; `static drum(finish: String, color: Color) -> StandardMaterial3D`; `static hardware(finish) -> StandardMaterial3D`; `static cymbal(finish) -> StandardMaterial3D`; `static head(kind: String) -> StandardMaterial3D` (`"coated"`, `"clear"`, `"black"`, `"mesh"`); `static plastic(color) -> StandardMaterial3D`. Each call returns a new material (per-item tinting); textures (wood grain, sparkle flakes, cymbal lathing rings) are generated once with `FastNoiseLite`/`Image` and cached.
- Produces: `class_name DrumShell` — `static build(diameter_in: float, depth_in: float, opts: Dictionary) -> Node3D`, shell axis +Y, centred on origin; opts: `finish, color, hardware ("chrome"|"black"|"brushed"), top_head ("coated"|"clear"|"black"|"mesh"|"none"), bottom_head (same), hoops ("metal"|"wood"), lugs (bool, default true)`. Lug count per side: ≤10″ → 6, ≤16″ → 8, ≥18″ → 10.
- Produces: `class_name CymbalMesh` — `static profile(kind: String, size_in: float, weight: String) -> PackedVector2Array`; `static build(kind, size_in, weight, finish, opts := {}) -> Node3D` (bell up +Y, centre hole at origin; opts `rivets`, `holes`, `inverted`).
- Produces: `class_name StandKit` — `static tripod(spread_cm: float, base_height_cm: float, finish: String, braced: String) -> Node3D` (three legs at 0°, 120°, 240° measured from local +Z); `static telescoping(height_cm: float, finish: String, sections := 3) -> Node3D` (vertical tubes from the tripod top with wing-nut joints); `static tilter(finish) -> Node3D`; `static boom(length_cm, finish) -> Node3D` (along +Y, rotate at use).
- Produces (test helper): `tests/unit/test_catalog_conformance.gd` iterates `PartRegistry.all()`; for each type and for parameter sets {defaults, all-min, all-max}: `build()` returns a Node3D with a finite non-empty AABB smaller than 5 m; every default is in range; every socket pose is finite and every socket's `mirror_id` names an existing socket; strike points and collision shapes are finite; `parts_label` is non-empty; `mounts_on` kinds are known socket kinds or `"floor"`; mirror invariant — placed on the floor at (0.4, 0, 0.2) rot 30° with a throne at x = 0, mirrored doc puts every socket origin and strike point at its reflection within 1 mm.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_snare_shell_is_true_to_scale():
    var n := DrumShell.build(14, 5.5, {"finish":"lacquer","color":Color.RED,"hardware":"chrome","top_head":"coated","bottom_head":"clear","hoops":"metal"})
    var box := MeshKit.aabb_of(n)
    assert_near(box.size.y, 5.5 * 0.0254, 0.012)                  # shell depth plus hoop lips ≤ 12 mm
    assert_true(box.size.x >= 14 * 0.0254 and box.size.x <= 14 * 0.0254 + 0.06)   # lugs stick out ≤ 3 cm per side
    n.free()
func test_cymbal_profile_matches_size():
    var p := CymbalMesh.profile("ride", 20, "medium")
    var max_r := 0.0
    for v in p: max_r = max(max_r, v.x)
    assert_near(max_r, 0.254, 0.001)
func test_tripod_spread():
    var n := StandKit.tripod(55, 30, "chrome", "double")
    var b := MeshKit.aabb_of(n)
    assert_true(b.size.x <= 0.55 + 0.03 and b.size.x >= 0.45)
    n.free()
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement** the geometry classes and the conformance suite (with fixture types registered it must pass). **Step 4: Run `tools/test.sh`** → PASS.
- [ ] **Step 5: Visual check.** `tools/shot.sh res://tests/visual/geometry_board.tscn build/shots/geometry.png` (Task 10 creates `tools/shot.sh`; until then, run Godot under `xvfb-run` with a scene that lays out a snare, a 20″ ride, a tripod and saves a screenshot). Look at it: shells round, hoops visible, metals reflective.
- [ ] **Step 6: Commit** "Geometry toolkit, materials, catalog conformance suite".

---

### Task 7: Core drums

**Files:**
- Create: `src/catalog/drums/kick_drum.gd`, `snare_drum.gd`, `rack_tom.gd`, `floor_tom.gd`; modify `src/catalog/catalog.gd` (register each, idempotent)
- Test: `tests/unit/test_core_drums.gd`

**Interfaces:**
- Consumes: `PartType`, `Socket`, `ParamDef`, `DrumShell`, `Materials`, `MeshKit`.
- Produces the part types below. Shared params on every drum: `finish` (enum `Materials.DRUM_FINISHES`, default `"lacquer"`), `color` (`"#8c1c1c"`), `hardware` (enum `HARDWARE_FINISHES`, `"chrome"`), `top_head` / `bottom_head` (enum coated/clear/black; group "Heads").

| id | mounts_on / holder | params (unit, min–max, default) | sockets | strike points / collision |
|---|---|---|---|---|
| `kick_drum` | floor | diameter in 16–28 **22**; depth in 12–26 **18**; port bool **true**; tom_mount bool **false**; hoops enum wood/metal **wood**; spur_angle deg 0–60 **35** | `pedal` (pedal-hoop) at batter hoop bottom, origin (0, 0, depth/2 + 0.01) axis UP; `mount` (bass-drum-mount, only if tom_mount) on shell top (0, diameter + 0.01, 0) axis UP; `hoop_left`/`hoop_right` tubes on the batter hoop arc from top centre to 3 o'clock / 9 o'clock (mirror pair) | collision cylinder (shell, axis Z); no strike point (pedals carry them) |
| `snare_drum` | snare-basket; holder `snare_stand` | diameter in 8–16 **14**; depth in 3–9 **5.5**; shell enum wood/brass/steel/aluminium/acrylic **wood** | — | strike hand at batter centre; collision cylinder; `mount_offset` lifts by depth/2 + 0.005 |
| `rack_tom` | tom-post; holder `tom_stand` | diameter in 6–18 **12**; depth in 5–16 **9**; single_headed bool **false** | — | strike hand at batter centre; collision cylinder; `mount_offset` puts the side bracket (local (0, 0, −(r + 0.03))) at the socket origin, so the drum hangs toward +Z |
| `floor_tom` | floor | diameter in 12–20 **16**; depth in 12–20 **16**; batter_height cm 40–75 **58** | — | strike hand at batter centre (y = batter_height); collision cylinder; three legs |

Kick geometry: shell axis along Z, batter head at +Z (toward the drummer), resting on the bottom hoops at y = 0, spurs at the front sides. `parts_label`: kick `"Bass drum 22 × 18 in"`, snare `"Snare 14 × 5.5 in"`, rack tom `"Rack tom 12 × 9 in"` (single-headed → `"Concert tom …"`), floor tom `"Floor tom 16 × 16 in"`.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_kick_proportions_and_pedal_socket():
    var t := PartRegistry.get_type("kick_drum"); var p := t.defaults()
    var n := t.build(p); var b := MeshKit.aabb_of(n)
    assert_near(b.size.z, 18 * 0.0254, 0.03); assert_near(b.end.y, 22 * 0.0254, 0.03); assert_near(b.position.y, 0.0, 0.005)
    assert_vec_near(t.socket(p, "pedal").pose(0).origin, Vector3(0, 0, 9 * 0.0254 + 0.01), 0.005)
    assert_eq(t.socket(p, "mount"), null)
    p["tom_mount"] = true; assert_true(t.socket(p, "mount") != null)
    n.free()
func test_floor_tom_batter_height():
    var t := PartRegistry.get_type("floor_tom"); var p := t.defaults()
    assert_near(t.strike_points(p)[0]["pos"].y, 0.58, 0.005)
func test_parts_labels():
    assert_eq(PartRegistry.get_type("rack_tom").parts_label({"diameter":10.0,"depth":8.0,"single_headed":false}, "in"), "Rack tom 10 × 8 in")
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement** the four types. **Step 4: Run `tools/test.sh`** (conformance suite now covers them) → PASS.
- [ ] **Step 5: Commit** "Core drums".

---

### Task 8: Cymbals

**Files:**
- Create: `src/catalog/cymbals/cymbal.gd`, `hihat_cymbals.gd`, `cymbal_stack.gd`; register in `catalog.gd`
- Test: `tests/unit/test_cymbals.gd`

**Interfaces:**

| id | mounts_on / holder | params | strike / collision |
|---|---|---|---|
| `cymbal` | cymbal-post; holder `boom_cymbal_stand` | kind enum ride/flat_ride/crash/crash_ride/china/splash/bell/effect/swish **crash**; size in 4–26 **18**; weight enum paper_thin/thin/medium/heavy **medium**; finish enum CYMBAL_FINISHES **traditional**; rivets bool **false**; holes bool **false**; inverted bool **false** | hand ring at radius 0.75 × r on the top surface; collision cylinder radius r, half_height 0.015 (swing clearance) |
| `hihat_cymbals` | hihat; holder `hihat_stand` | size in 10–18 **14**; top_weight / bottom_weight enum (as above) **medium / heavy**; finish **traditional**; gap cm 0–5 **1.0** | hand ring at 0.7 × r on the top cymbal; collision cylinder covering both |
| `cymbal_stack` | cymbal-post; holder `boom_cymbal_stand` | top_kind enum china/splash/crash/effect **china**; top_size in 6–20 **10**; bottom_kind enum china/crash/effect **crash**; bottom_size in 8–22 **14**; gap cm 0–3 **0.5** | hand ring on top cymbal; collision cylinder |

Profiles (`CymbalMesh.profile`): bell diameter fraction by kind (ride 0.27, flat_ride 0.0, crash 0.22, china 0.20 with upturned edge, splash 0.24, bell 0.55, effect 0.20, swish 0.20 upturned, crash_ride 0.24); thickness by weight (paper_thin 0.6 mm → heavy 2.2 mm at the edge, thicker toward the bell). `parts_label`: `"Crash cymbal 18 in"`, `"Hi-hat cymbals 14 in (pair)"`, `"Cymbal stack 10 in china over 14 in crash"`.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_cymbal_sizes_true_to_scale():
    for kind in ["ride","crash","china","splash","bell"]:
        var t := PartRegistry.get_type("cymbal"); var p := t.defaults(); p["kind"] = kind; p["size"] = 16.0
        var n := t.build(p); assert_near(MeshKit.aabb_of(n).size.x, 16 * 0.0254, 0.004, kind); n.free()
func test_hihat_gap_moves_top_cymbal():
    var t := PartRegistry.get_type("hihat_cymbals"); var p := t.defaults(); p["gap"] = 3.0
    var n := t.build(p); assert_true(MeshKit.aabb_of(n).size.y >= 0.03); n.free()
```

- [ ] **Step 2–4:** Run → FAIL; implement; run `tools/test.sh` → PASS.
- [ ] **Step 5: Commit** "Cymbals".

---

### Task 9: Core hardware and the rock starter kit

**Files:**
- Create in `src/catalog/hardware/`: `throne.gd`, `kick_pedal.gd`, `hihat_stand.gd`, `cymbal_stands.gd` (registers `straight_cymbal_stand` and `boom_cymbal_stand` from one class with a config dictionary), `snare_stand.gd`, `tom_stand.gd` (registers `tom_stand` and `double_tom_stand`), `tom_arm.gd`, `double_tom_holder.gd`, `cymbal_arm.gd`, `multi_clamp.gd`; register all
- Create: `src/presets/kit_builder.gd`, `src/presets/starter_kits.gd` (only "Rock 5-piece" in this task)
- Test: `tests/unit/test_core_hardware.gd`, `tests/unit/test_starter_kits.gd`

**Interfaces.** Every stand has `hardware` (finish enum, `"chrome"`), and where it has legs `leg_spread` cm and `braced` enum single/double **double**. Every stand with a vertical main tube exposes tube socket `tube` (floor-to-top centre line, for clamps).

| id | mounts_on | params (unit, min–max, default; mirror) | sockets / strike |
|---|---|---|---|
| `throne` | floor | seat enum round/saddle **round**; seat_height cm 46–74 **56**; seat_diameter cm 30–40 **35**; backrest bool **false** | collision cylinder (seat) |
| `kick_pedal` | pedal-hoop | style enum single/double **single**; drive enum chain/belt/direct **chain**; beater enum felt/plastic/wood **felt**; shaft_length cm 25–60 **40**; shaft_angle deg −60–60 **25** (measured from straight sideways, positive toward the drummer); slave_side enum left/right **left** (swap_enum); slave_rotation deg −45–45 **0** (positive = toe turned outward). Angles are relative to the slave's side, so only `slave_side` needs a mirror flag | foot strike at primary footboard centre (≈ (0, 0.04, 0.17)); double: second foot strike at the slave footboard, placed at `shaft_length` along the shaft direction toward `slave_side` |
| `hihat_stand` | floor | legs enum two/three **three**; height cm 70–110 **90** (bottom cymbal seat); tilt deg 0–15 **0**; leg_rotation deg −180–180 **0** (negate); leg_spread cm 40–60 **50** | `top` (hihat) at (0, height, 0); foot strike at footboard (toward +Z) |
| `straight_cymbal_stand` | floor | height cm 75–185 **140**; tilt deg −90–90 **20**; tilt_direction deg −180–180 **0** (negate); leg_spread cm 40–70 **55** | `top` (cymbal-post) at tilter; `tube` |
| `boom_cymbal_stand` | floor | height cm 75–185 **120** (to boom pivot); boom_length cm 30–60 **45**; boom_angle deg 0–135 **60** (0 = straight up, 90 = level); boom_direction deg −180–180 **0** (negate); tilt deg −90–90 **20**; tilt_direction deg −180–180 **0** (negate, relative to boom); leg_spread cm 40–70 **55**; counterweight bool **true** | `top` (cymbal-post) at boom tip; `tube`; `boom` (tube) |
| `snare_stand` | floor | height cm 45–70 **58** (basket plane); tilt deg 0–30 **8**; tilt_direction deg −180–180 **0** (negate); basket in 10–15 **14** | `basket` (snare-basket); `tube` |
| `tom_stand` | floor | height cm 60–120 **85**; reach cm 10–35 **20**; tilt deg 0–60 **15**; direction deg −180–180 **0** (negate) | `post` (tom-post); `tube` |
| `double_tom_stand` | floor | height cm 60–120 **85**; `left_reach`,`right_reach` cm 10–35 **20** (pair); `left_tilt`,`right_tilt` deg 0–60 **15** (pair); `left_out`,`right_out` deg 0–90 **35** (pair, measured outward) | `post_left` / `post_right` (tom-post, mirror pair); `tube` |
| `tom_arm` | clamp-out, bass-drum-mount | height cm 5–30 **15**; reach cm 10–35 **18**; tilt deg 0–75 **15** | `post` (tom-post) |
| `double_tom_holder` | bass-drum-mount, clamp-out | height cm 5–30 **15**; per side `left_/right_` reach cm 10–35 **18**, tilt deg 0–75 **15**, out deg 0–90 **30** (pairs) | `post_left` / `post_right` (tom-post, mirror pair) |
| `cymbal_arm` | clamp-out, bass-drum-mount | length cm 30–60 **40**; angle deg 0–135 **45**; tilt deg −90–90 **20**; tilt_direction deg −180–180 **0** (negate) | `top` (cymbal-post) |
| `multi_clamp` | tube | out_angle deg 0–90 **0** (0 = parallel to the tube) | `out` (clamp-out) 6 cm from the tube axis along local +Z |

Direction params rotate about +Y; 0° points the boom/arm toward −Z (away from the drummer). `tilt_direction` 0° tips the cymbal's near edge down toward the drummer.

- Produces: `class_name KitBuilder extends RefCounted` — `on_floor(type: String, x_cm: float, z_cm: float, rot_y := 0.0, params := {}) -> String`; `on(parent_id: String, socket: String, type: String, params := {}, along := 0.5, spin := 0.0) -> String`; `doc(name: String) -> Dictionary`.
- Produces: `class_name StarterKits` — `static names() -> PackedStringArray`; `static build(name: String) -> Dictionary`. This task adds `"Rock 5-piece"`: throne; 22×18 kick with tom_mount, single pedal; 14×5.5 snare on stand; 14″ hi-hats on stand; 10×8 and 12×9 toms on a double tom holder on the kick; 16×16 floor tom; 16″ and 18″ crashes on booms; 20″ ride on a boom.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_boom_tip_follows_params():
    var t := PartRegistry.get_type("boom_cymbal_stand"); var p := t.defaults()
    p["boom_angle"] = 90.0; p["boom_direction"] = 0.0; p["height"] = 120.0; p["boom_length"] = 45.0
    assert_vec_near(t.socket(p, "top").pose(0).origin, Vector3(0, 1.2, -0.45), 0.03)   # level boom toward −Z (tilter adds ≤ 3 cm)
func test_hihat_stand_height_is_cymbal_seat():
    var t := PartRegistry.get_type("hihat_stand"); var p := t.defaults(); p["height"] = 95.0
    assert_near(t.socket(p, "top").pose(0).origin.y, 0.95, 0.002)
func test_double_pedal_slave_on_chosen_side():
    var t := PartRegistry.get_type("kick_pedal"); var p := t.defaults(); p["style"] = "double"
    var sp := t.strike_points(p); assert_eq(sp.size(), 2); assert_true(sp[1]["pos"].x < -0.2)
    p["slave_side"] = "right"; assert_true(t.strike_points(p)[1]["pos"].x > 0.2)
func test_rock_kit_loads_cleanly():
    var d := StarterKits.build("Rock 5-piece")
    var r := KitFile.parse(KitFile.serialize(d)); assert_eq(r["notes"].size(), 0)
    assert_eq(Array(KitWorld.compute(d)["orphans"]).size(), 0)
```

- [ ] **Step 2–4:** Run → FAIL; implement; run `tools/test.sh` → PASS (conformance suite covers mirror invariants of every hardware type).
- [ ] **Step 5: Commit** "Core hardware and rock starter kit".

---

### Task 10: 3D app shell — environment, kit view, camera

**Files:**
- Create: `src/scene/stage_view.gd`, `src/scene/kit_view.gd`, `src/scene/camera_rig.gd`; replace `src/main.gd` / `main.tscn` (root `Control` named `Main` holding a `SubViewportContainer` → `SubViewport` (own `World3D`) with `StageView`, `KitView`, `CameraRig`)
- Create: `tools/shot.sh` (`xvfb-run -a $GODOT --path . --audio-driver Dummy --resolution 1600x900 -- --screenshot=<out.png> [--kit=<starter name>] [--view=<preset>]`), `tools/smoke.sh`, `tests/smoke/smoke_runner.gd`
- Test: `tests/unit/test_kit_view.gd`

**Interfaces:**
- Consumes: `KitStore`, `KitWorld`, `PartRegistry`, `StarterKits`.
- Produces: `class_name StageView extends Node3D` — `apply(env: Dictionary)`; `set_quality(high: bool)` (high: SDFGI, SSAO, SSR, glow, soft shadows; low: shadows only). Floor mode: neutral studio, 10 cm / 1 m grid lines on the floor, a 1 m scale marker. Stage mode: stage box with front edge at −Z, riser if enabled, dark hall, three spotlights with shadows.
- Produces: `class_name KitView extends Node3D` — `bind(store: KitStore)`; `node_for(id) -> Node3D`; `item_id_from(collider: Object) -> String`; `latest_world() -> Dictionary`; `rebuild_count: int`; `set_highlight(ids: PackedStringArray, kind: String)` where kind is `"selected"` (outline via `material_overlay` shader, cull_front + vertex grow), `"hover"`, `"warning"` (red tint overlay), `""` clears. Each item node gets a `StaticBody3D` (collision layer 2) built from its meshes for picking. Rebuild an item's node only when its `type + params` hash changes; transforms update for all items on every change.
- Produces: `class_name CameraRig extends Node3D` — `camera() -> Camera3D`; `orbit(delta: Vector2)`, `pan(delta: Vector2)`, `zoom(factor: float)`; `apply_preset(name: String, kit_box: AABB, eye: Vector3)` for `"drummer"` (perspective at `eye` looking −Z), `"front"`, `"side"`, `"top"` (orthographic, sized to fit `kit_box` + 20 %); transitions tween over 0.35 s.
- Produces: command-line flags handled in `main.gd`: `--screenshot=<path>` (render 2 frames after load, save PNG, quit), `--kit=<starter name>`, `--view=<preset>`, `--smoke` (run `SmokeRunner.run(main)`, exit code 0/1).

- [ ] **Step 1: Write failing test.**

```gdscript
func test_only_changed_items_rebuild():
    var s := KitStore.new(StarterKits.build("Rock 5-piece")); var v := KitView.new(); v.bind(s)
    var before := v.rebuild_count
    var snare_id := _first_of_type(s.doc, "snare_drum")
    s.update_params(snare_id, {"depth": 6.5})
    assert_eq(v.rebuild_count - before, 1)
    s.move_floor(PackedStringArray([_first_of_type(s.doc, "floor_tom")]), 0.1, 0)
    assert_eq(v.rebuild_count - before, 1)
    v.free()
```

- [ ] **Step 2–4:** Run → FAIL; implement; run → PASS.
- [ ] **Step 5: Visual check.** `tools/shot.sh build/shots/rock_front.png --kit="Rock 5-piece" --view=front`, and `--view=drummer`, `--view=top`; plus one with the stage on. Read each PNG. Check: the 22″ kick is about twice the 10″ tom's diameter, the cymbals look like bronze, no pieces float, and shadows sit on the floor. Fix anything off before committing.
- [ ] **Step 6: Commit** "3D view: environment, kit view, camera presets".

---

### Task 11: Interface — toolbar, catalog, properties, status bar, files

**Files:**
- Create in `src/ui/`: `ui_theme.gd`, `toolbar.gd`, `catalog_panel.gd`, `properties_panel.gd`, `param_field.gd`, `status_bar.gd`, `kit_settings_panel.gd`, `file_actions.gd`; modify `src/main.gd` to lay out toolbar (top), catalog (left, 260 px), 3D view (centre), properties (right, 300 px), status bar (bottom); wire `Autosave`
- Test: `tests/unit/test_param_field.gd`, extend `tests/smoke/smoke_runner.gd`

**Interfaces:**
- Consumes: `KitStore`, `PartRegistry`, `PlanAdd`, `KitFile`, `Autosave`, `StarterKits`, `Units`.
- Produces: `class_name ParamField extends HBoxContainer` — `static create(def: ParamDef, value: Variant, display: String, free_mode: bool) -> ParamField`; `signal edit_started`, `signal value_changed(value: Variant)`, `signal edit_finished`; number fields show a slider plus a spin box in display units and convert back with `Units` before emitting (a value typed in display units is converted once; the stored value only changes when the user edits).
- Produces: `class_name UiTheme` — `static build() -> Theme` (dark graphite panels, one warm accent colour, 14 px default font size, clear focus and hover states).
- Behaviour:
  - Toolbar: kit name field, Floor/Stage toggle, in/cm toggle, Undo/Redo, Views menu (1 Drummer, 2 Front, 3 Side, 4 Top), Drummer and Reach toggles, Measure, Mirror, Screenshot, Quality High/Low, and a File menu (New, Open…, Save, Save As…, Export parts list…). Open and Save use `FileDialog` with `use_native_dialog = true` and the filter `*.drumkit.json`.
  - Catalog: collapsible categories and subcategories, a search box (name and description, case-insensitive), each entry's description as its tooltip, and a Starters section. Clicking adds the item through `PlanAdd.plan(doc, type, selected, view_centre_on_floor)`. A refusal appears as a toast. Dragging an entry into the 3D view adds it at the drop point. Loading a starter over a non-empty kit asks first: "Replace the current kit? (You can undo this.)"
  - Properties: no selection → kit settings (name, environment, stage and riser sizes, "Add rug", drummer height, free mode). One item → title (parts label), parameter groups, position X/Z and rotation for floor items, or the mount (parent, socket, along, spin) for mounted items, and Duplicate, Delete and Lock buttons. Several items → count, Duplicate, Delete, and Rotate by ±15°. Slider drags wrap `begin_gesture`/`end_gesture`.
  - Status bar: footprint (filled by Task 16; shows "—" until then), piece count, warnings button (filled by Task 15), and Parts list (Task 16).
  - First launch with no autosave loads "Rock 5-piece".

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_param_field_converts_display_units_without_drift():   # Review Focus 3
    var f := ParamField.create(ParamDef.number("height","Height","cm",75,185,140), 140.0, "in", false)
    var got := []; f.value_changed.connect(func(v): got.append(v))
    f.set_display_value(55.0)          # 55 in
    assert_near(got[0], 139.7, 0.001)
    f.free()
```

Smoke additions (`SmokeRunner`): on the rock kit, select the snare, set its depth to 6.5 through its `ParamField`, undo, check the depth is back to 5.5; add a crash with nothing selected and check that a boom stand was added; save to `user://smoke.drumkit.json`, load a new kit, reopen the file, and compare docs; print `SMOKE OK`.

- [ ] **Step 2–4:** Run → FAIL; implement; run `tools/test.sh` and `tools/smoke.sh` → PASS and `SMOKE OK`.
- [ ] **Step 5: Visual check.** Take a screenshot of the full window and read it. Check: the 3D view dominates, the panels are readable, and nothing is clipped at 1280×720 or 1920×1080.
- [ ] **Step 6: Commit** "Interface: toolbar, catalog, properties, status bar, files".

---

### Task 12: Selecting, moving, mounting by hand

**Files:**
- Create: `src/scene/interaction.gd`, `src/scene/socket_markers.gd`, `src/scene/rotate_ring.gd`; modify `src/main.gd`, `src/ui/properties_panel.gd`
- Test: `tests/unit/test_interaction_math.gd`, extend smoke

**Interfaces:**
- Consumes: `KitView`, `CameraRig`, `KitStore`, `MountRules`, `KitWorld.socket_world`.
- Produces: `class_name Interaction extends Node` — `var selection: PackedStringArray`; `signal selection_changed(ids: PackedStringArray)`; `select(ids)`, `clear()`; `static nearest_along(points: PackedVector3Array, p: Vector3) -> float` (0..1 by arc length); `static floor_delta(cam: Camera3D, from_screen: Vector2, to_screen: Vector2, plane_y: float) -> Vector2`.
- Mouse: left-click selects (Shift adds); left-drag on a floor item moves the selection (one gesture); left-drag on a mounted item shows markers for compatible free sockets (`SocketMarkers`, collision layer 3; tube sockets as translucent tubes) and dropping on one remounts, while dropping elsewhere snaps back; left-drag on empty space orbits; Shift+left-drag on empty space box-selects; right-drag or middle-drag pans; the wheel zooms. A ring around the selected floor pieces (`RotateRing`, layer 4) rotates them. Locked items can't be moved.
- Keys: Delete, Ctrl+Z, Ctrl+Shift+Z / Ctrl+Y, Ctrl+D, Q/E rotate 15° (Shift: 5°), 1–4 views, Esc clears selection or cancels a drag.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_nearest_along_on_polyline():
    var pts := PackedVector3Array([Vector3.ZERO, Vector3(1,0,0), Vector3(1,0,1)])
    assert_near(Interaction.nearest_along(pts, Vector3(0.5, 0.2, 0)), 0.25)
    assert_near(Interaction.nearest_along(pts, Vector3(2, 0, 0.5)), 0.75)
func test_floor_delta_top_view():
    var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 4.0
    # helper places cam looking straight down at origin in a 400×400 viewport
    var d := _floor_delta_ortho(cam, Vector2(200,200), Vector2(300,200))
    assert_near(d.x, 1.0, 0.01); assert_near(d.y, 0.0, 0.01)
```

Smoke additions: simulate a drag (`Input.parse_input_event`) of the floor tom by 100 px and check that its x changed and one undo restores it. Remount the ride onto the crash stand: it is refused because the socket is full, and the toast text is checked.

- [ ] **Step 2–4:** Run → FAIL; implement; run tests and smoke → PASS.
- [ ] **Step 5: Commit** "Selection, dragging, rotating, mounting by hand".

---

### Task 13: Racks, clamps, arms, special stands, remote hi-hat, gongs

**Files:**
- Create in `src/catalog/hardware/`: `drum_rack.gd`, `hoop_clamp.gd`, `percussion_arm.gd`, `cymbal_stacker.gd`, `closed_hihat_arm.gd`, `remote_hihat.gd` (registers `remote_hihat_pedal` and `remote_hihat_top`), `gong_stand.gd`, `percussion_stand.gd`; extend `cymbal_stands.gd` with `mini_boom_stand`, `low_profile_stand`, `flat_base_stand`; create `src/catalog/cymbals/gong.gd`; modify `src/scene/kit_view.gd` to draw cables
- Test: `tests/unit/test_extended_hardware.gd`

**Interfaces:**

| id | mounts_on / holder | params | sockets / strike |
|---|---|---|---|
| `drum_rack` | floor | shape enum straight/curved/wrap **wrap**; front_length cm 60–150 **120**; curve cm 0–30 **15** (curved only); wing_length cm 30–120 **80**; wing_angle deg 0–90 **60**; height cm 70–120 **95**; hardware | `front_left` / `front_right` tubes, centre outward (mirror pair); `wing_left` / `wing_right` tubes (wrap only, mirror pair); `leg_left_front`, `leg_right_front`, `leg_left_back`, `leg_right_back` vertical tubes (pairs); straight/curved have 2 legs, wrap 4 |
| `mini_boom_stand` | floor | as boom stand; height cm 50–110 **80**; boom_length cm 15–30 **25** | as boom |
| `low_profile_stand` | floor | height cm 35–70 **50**; boom_length cm 10–25 **15**; boom_angle, boom_direction, tilt, tilt_direction as boom | as boom |
| `flat_base_stand` | floor | style enum straight/boom **boom**; height cm 70–160 **110**; boom_length cm 20–45 **35**; boom_angle, directions, tilt; flat legs | as boom |
| `hoop_clamp` | tube (kick `hoop_left`/`hoop_right`) | out_angle deg 0–90 **0** | `out` (clamp-out) |
| `percussion_arm` | clamp-out | length cm 10–30 **20**; angle deg 0–90 **45** | `post` (percussion-post) |
| `cymbal_stacker` | cymbal-post | length cm 10–30 **15** | `lower` (cymbal-post, at the base), `top` (cymbal-post) |
| `closed_hihat_arm` | clamp-out | length cm 15–35 **25** | `top` (hihat) |
| `remote_hihat_pedal` | floor | cable_length cm 100–300 **150** | foot strike; `cable_anchor` at the pedal's rear |
| `remote_hihat_top` | clamp-out | pedal (ref → remote_hihat_pedal) | `top` (hihat); `cable_anchor` under the unit |
| `gong_stand` | floor | frame_width cm 70–180 **110**; frame_height cm 90–220 **160** | `hang` (gong-hang) at top-bar centre |
| `gong` | gong-hang; holder `gong_stand` | kind enum chau/wind/tam_tam **chau**; size in 20–60 **32**; finish enum traditional/dark | hangs face toward +Z, centre `size/2 + 5 cm` below the bar; hand ring at 0.5 × r; collision cylinder axis Z |
| `percussion_stand` | floor | height cm 70–150 **100** | `post` (percussion-post); `tube` |

- Produces in `KitView`: a cable is drawn for every item with a `ref` param that points at an existing item, as a sagging curve between the two `cable_anchor`s.
- Produces: `class_name Cables` — `static required_length(a: Vector3, b: Vector3) -> float` = `a.distance_to(b) * 1.15 + 0.2` m. Task 15 uses it.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_rack_shape_changes_sockets():
    var t := PartRegistry.get_type("drum_rack"); var p := t.defaults()
    assert_true(t.socket(p, "wing_left") != null)
    p["shape"] = "straight"; assert_eq(t.socket(p, "wing_left"), null)
func test_rack_bar_height():
    var t := PartRegistry.get_type("drum_rack"); var p := t.defaults(); p["height"] = 100.0
    assert_near(t.socket(p, "front_left").pose(0.5).origin.y, 1.0, 0.01)
func test_gong_hangs_below_bar():
    var s := PartRegistry.get_type("gong_stand"); var g := PartRegistry.get_type("gong")
    var bar_y := s.socket(s.defaults(), "hang").pose(0).origin.y
    var centre := (s.socket(s.defaults(), "hang").pose(0) * g.mount_offset(g.defaults())).origin
    assert_near(bar_y - centre.y, 32 * 0.0254 / 2 + 0.05, 0.005)
```

- [ ] **Step 2–4:** Run → FAIL; implement; run → PASS (the conformance suite checks mirror pairs on the rack).
- [ ] **Step 5: Visual check.** Use a temporary scene with a wrap rack holding two toms and two cymbals on clamps and arms, plus a gong. Take a screenshot and read it.
- [ ] **Step 6: Commit** "Racks, clamps, arms, special stands, remote hi-hat, gongs".

---

### Task 14: Remaining drums, percussion, electronics, rug

**Files:**
- Create `src/catalog/drums/`: `gong_drum.gd`, `tube_toms.gd`, `roto_tom.gd`, `timbales.gd`, `hand_drums.gd` (registers `bongos`, `conga`, `djembe`, `cajon`, `frame_drum`, `darbuka`), `orchestral.gd` (`timpani`, `concert_bass_drum`)
- Create `src/catalog/percussion/`: `accessories.gd` (`cowbell`, `jam_block`, `tambourine`, `bar_chimes`, `triangle`)
- Create `src/catalog/electronic/`: `pads.gd` (`mesh_pad`, `cymbal_pad`, `kick_trigger_pad`, `multi_pad`, `drum_module`)
- Create `src/catalog/hardware/drum_rug.gd`
- Test: `tests/unit/test_more_parts.gd`

**Interfaces** (all have finish/colour where relevant, strike points and collision shapes):

| id | mounts_on / holder | key params (in = inches, cm, deg) |
|---|---|---|
| `gong_drum` | floor | diameter in 18–26 **20**; depth in 8–16 **14**; batter_height cm 45–80 **60**; tilt deg 0–30 **10**; cradle stand |
| `tube_toms` | tom-post; holder `tom_stand` | count 1–8 **4**; diameter in 5–8 **6**; shortest in 8–16 **11**; longest in 14–24 **23**; strike point per tube |
| `roto_tom` | tom-post; holder `tom_stand` | diameter in 6–18 **10**; raise cm 0–8 **3** |
| `timbales` | floor | small in 12–14 **13**; large in 13–15 **14**; height cm 75–110 **92**; socket `post` (percussion-post) |
| `bongos` | floor | small in 6–7.5 **7**; large in 8–9.5 **8.5**; height cm 60–100 **78** |
| `conga` | floor | diameter in 9–14 **11.75**; length cm 70–80 **75**; stand enum none/basket **none**; stand_height cm 10–25 **15** |
| `djembe` | floor | diameter in 8–16 **12**; height cm 50–65 **60** |
| `cajon` | floor | width cm 28–32 **30**; depth cm 28–32 **30**; height cm 45–50 **48** |
| `frame_drum` | tom-post; holder `tom_stand` | diameter in 8–22 **16**; depth in 2–4 **2.5** |
| `darbuka` | snare-basket; holder `snare_stand` | diameter in 8–10 **8.75**; height cm 40–45 **43** |
| `timpani` | floor | diameter in 20–32 **26**; head_height cm 70–95 **85** |
| `concert_bass_drum` | floor | diameter in 28–40 **32**; depth in 14–22 **18**; tilt deg 0–90 **15**; centre_height cm 70–110 **85** |
| `cowbell` | percussion-post; holder `percussion_stand` | length in 4–10 **6.5** |
| `jam_block` | percussion-post; holder `percussion_stand` | length cm 13–20 **16** |
| `tambourine` | percussion-post; holder `percussion_stand` | diameter in 6–10 **8** |
| `bar_chimes` | percussion-post; holder `percussion_stand` | bars count 20–40 **25**; length cm 40–90 **60** |
| `triangle` | percussion-post; holder `percussion_stand` | size in 4–10 **6** |
| `mesh_pad` | tom-post, snare-basket; holder `tom_stand` | diameter in 6–14 **10**; rim bool **true** |
| `cymbal_pad` | cymbal-post; holder `boom_cymbal_stand` | size in 12–18 **14**; choke bool **true** |
| `kick_trigger_pad` | floor | width cm 15–30 **20**; height cm 30–45 **36**; socket `pedal` (pedal-hoop) |
| `multi_pad` | snare-basket, tom-post; holder `snare_stand` | pads count 4–12 **9**; width cm 30–40 **33**; depth cm 25–33 **28** |
| `drum_module` | tom-post; holder `tom_stand` | width cm 15–35 **25**; height cm 10–20 **15** |
| `drum_rug` | floor (`in_footprint = false`, no collision) | width cm 100–300 **200**; depth cm 100–300 **160**; color **#5a2b2b** |

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_tube_toms_strike_point_per_tube():
    var t := PartRegistry.get_type("tube_toms"); var p := t.defaults(); p["count"] = 6.0
    assert_eq(t.strike_points(p).size(), 6)
func test_timpani_head_height():
    var t := PartRegistry.get_type("timpani"); assert_near(t.strike_points(t.defaults())[0]["pos"].y, 0.85, 0.01)
func test_every_category_is_populated():
    for c in ["drums","cymbals","hardware","percussion","electronic"]:
        assert_true(PartRegistry.all().any(func(t): return t.category == c), c)
func test_kick_pedal_fits_trigger_pad():
    assert_eq(MountRules.can_mount(_doc_with_trigger_pad(), "kick_pedal", "", "pad", "pedal"), "")
```

- [ ] **Step 2–4:** Run → FAIL; implement; run → PASS.
- [ ] **Step 5: Visual check.** Use a "catalog board" scene with every new part in a grid next to a 14″ snare for scale. Take a screenshot and read it.
- [ ] **Step 6: Commit** "Remaining drums, percussion, electronics, rug".

---

### Task 15: Drummer figure, reach, overlap and warnings

**Files:**
- Create in `src/planning/`: `body_dims.gd`, `reach.gd`, `overlap.gd`, `kit_warnings.gd`; create `src/scene/drummer_view.gd`; modify `src/ui/status_bar.gd` (warnings button + popup list; clicking a row selects its items), `src/ui/properties_panel.gd` (a "⚠ …" line per warning on the selected item), `src/scene/kit_view.gd` (warning tint), `src/main.gd` (recompute warnings 150 ms after the last change)
- Test: `tests/unit/test_planning.gd`

**Interfaces:**
- Produces: `class_name BodyDims` — `static compute(height_cm: float, seat_height_m: float) -> Dictionary`, in the throne's frame (origin at the throne floor point, facing −Z) and in metres, with keys `seat_y`, `hip_l`, `hip_r`, `shoulder_l`, `shoulder_r`, `eye`, `upper_arm`, `forearm`, `thigh`, `shank`, `hand_reach`, `foot_reach`, `min_hand_y`. With `H = height_cm / 100`:
  - `hip_y = seat_y + 0.045H`, with hips at `x = ±0.0955H`, `z = 0`
  - shoulders at `y = seat_y + 0.338H`, `x = ±0.1295H`, `z = −0.04H`
  - `eye = (0, seat_y + 0.45H, −0.06H)`
  - `upper_arm = 0.186H`, `forearm = 0.146H`, `thigh = 0.245H`, `shank = 0.246H`
  - `hand_reach = 0.85 × 0.386H + 0.30`
  - `foot_reach = 0.95 × 0.53H`
  - `min_hand_y = seat_y − 0.20`
- Produces: `class_name Reach` — `static check(doc, world: Dictionary) -> Array[Dictionary]`. It uses the first throne and the drummer height setting, runs whether or not the figure is shown, and returns no warnings when there is no throne. Hand strike points (or the nearest point on their ring) must be within `hand_reach` of the nearer shoulder and at or above `min_hand_y`. Foot strike points must be within `foot_reach` of the nearer hip and at least `0.15H` horizontally from it. Message: `"<label> is out of comfortable reach for a <H> drummer."`, with H formatted in display units.
- Produces: `class_name Overlap` — `static check(doc, world) -> Array[Dictionary]`.
  - Broad phase: bounding spheres.
  - Narrow phase: sample each cylinder at 3 slices along its axis (centre plus rings at 0.5r and 0.95r, 12 angles), and each capsule at 9 axis points plus 6 points around its middle; then test the samples of each shape inside the other.
  - Pairs where one item is an ancestor of the other are skipped.
  - Message: `"<label A> overlaps <label B>."`
- Produces: `class_name KitWarnings` — `static compute(doc, world) -> Array[Dictionary]`, which combines reach and overlap with range checks (`"<label>: <param label> is beyond what real hardware offers."` for any number param out of range) and cable checks (`"Remote hi-hat cable is too short (needs <len>, has <len>)."`).
- Produces: `class_name DrummerView extends Node3D` — `update_from(doc, world)`.
  - The mannequin uses rounded segments, and legs and arms use two-bone IK in a plane.
  - The right foot goes to the kick pedal's primary footboard. The left foot goes to the hi-hat stand footboard, or to a double pedal's slave if there is no hi-hat stand.
  - Hands rest above the snare.
  - Reach spheres are translucent (radius `hand_reach`) and shown only when `show_reach` is on.

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_body_dims_for_175cm():
    var b := BodyDims.compute(175, 0.56)
    assert_near(b["shoulder_r"].y, 0.56 + 0.5915, 0.001); assert_near(b["shoulder_r"].x, 0.2266, 0.001)
    assert_near(b["hand_reach"], 0.8742, 0.001)
func test_ride_far_away_is_out_of_reach():
    var d := StarterKits.build("Rock 5-piece"); _move_stand_of(d, "cymbal", "ride", 1.6, -0.2)   # helper moves the ride's stand
    var w := Reach.check(d, KitWorld.compute(d)); assert_eq(w.size(), 1); assert_eq(w[0]["kind"], "reach")
func test_two_toms_in_the_same_place_overlap():
    var d := _two_floor_toms_at(0.0, 0.0, 0.1, 0.0)
    assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 1)
    d = _two_floor_toms_at(0.0, 0.0, 0.6, 0.0); assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 0)
func test_cymbal_resting_inside_its_stand_is_not_an_overlap():
    var d := StarterKits.build("Rock 5-piece"); assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 0)
func test_free_mode_range_warning():
    var s := KitStore.new(StarterKits.build("Rock 5-piece")); s.set_setting("free_mode", true)
    s.update_params(_first_of_type(s.doc, "throne"), {"seat_height": 120.0})
    assert_true(KitWarnings.compute(s.doc, KitWorld.compute(s.doc)).any(func(w): return w["kind"] == "range"))
func test_rock_kit_has_no_reach_warnings():
    var d := StarterKits.build("Rock 5-piece"); d["drummer"]["visible"] = true
    assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 0)
```

- [ ] **Step 2–4:** Run → FAIL; implement; run → PASS. If the rock kit fails the overlap or reach check, adjust the kit's positions (not the checks) until it is clean.
- [ ] **Step 5: Visual check.** Take screenshots of the rock kit with the drummer and reach shown (drummer view and side view). The figure must look the right size for the kit, with feet on the pedals.
- [ ] **Step 6: Commit** "Drummer figure, reach and overlap warnings".

---

### Task 16: Measurements, parts list, screenshots

**Files:**
- Create in `src/planning/`: `footprint.gd`, `parts_list.gd`; `src/scene/measure_tool.gd`, `src/scene/dimension_lines.gd`, `src/ui/parts_list_dialog.gd`; modify `status_bar.gd`, `toolbar.gd`, `main.gd`
- Test: `tests/unit/test_measure.gd`

**Interfaces:**
- Produces: `class_name Footprint` — `static compute(doc, world: Dictionary) -> Rect2` (XZ, metres). It is the union of each counted item's built AABB transformed to world space (`in_footprint` items only). AABBs are cached by `type + params` hash, and an empty kit returns `Rect2()`. Also `static label(r: Rect2, display: String) -> String`, e.g. `"182 × 156 cm"`, or `"—"` when empty.
- Produces: `class_name PartsList` — `static rows(doc) -> Array[Dictionary]`, where each row is `{category, label, qty}`. Rows are grouped by category in the catalog's order, identical labels are merged, and labels use the doc's display units. Also `static to_csv(rows) -> String` (header `Category,Item,Qty`; fields quoted when needed) and `static to_text(rows, kit_name) -> String`.
- Measure tool: the first click sets point A (raycast against items or the floor) and the second sets point B. A line and a `Label3D` show the distance via `Units.format_length`. Esc clears it.
- Top view: dimension lines around the footprint, with width and depth labels.
- Parts list dialog: a table with Copy, Save CSV… and Save text… buttons.
- Screenshot: the 3D `SubViewport` renders at 2× size for one frame, then a native save dialog saves the PNG (default name `<kit name>.png`).

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_empty_kit_footprint():
    assert_eq(Footprint.label(Footprint.compute(KitDoc.new_doc(), {"xforms": {}, "orphans": []}), "cm"), "—")
func test_single_floor_tom_footprint():
    var d := KitDoc.new_doc(); var b := KitBuilder.new(); b.on_floor("floor_tom", 0, 0); d = b.doc("t")
    var r := Footprint.compute(d, KitWorld.compute(d))
    assert_true(r.size.x > 16 * 0.0254 and r.size.x < 16 * 0.0254 + 0.25)
func test_parts_list_groups_and_counts():
    var rows := PartsList.rows(StarterKits.build("Rock 5-piece"))
    assert_has(rows, {"category": "Cymbals", "label": "Crash cymbal 16 in", "qty": 1})
    assert_has(rows, {"category": "Hardware", "label": "Boom cymbal stand", "qty": 3})
func test_csv_quoting():
    assert_eq(PartsList.to_csv([{"category":"Drums","label":"Snare 14 × 5.5 in, deep","qty":1}]), "Category,Item,Qty\nDrums,\"Snare 14 × 5.5 in, deep\",1\n")
```

- [ ] **Step 2–4:** Run → FAIL; implement; run → PASS. Smoke addition: export the parts list to `user://smoke_parts.csv` and check the header line.
- [ ] **Step 5: Commit** "Measurements, parts list, screenshots".

---

### Task 17: Starter kits and mirror action

**Files:**
- Modify: `src/presets/starter_kits.gd` (add "Jazz 4-piece", "Fusion", "Metal double-kick", "Hybrid"), `src/ui/toolbar.gd` (Mirror button → `store.mirror_kit()`)
- Test: extend `tests/unit/test_starter_kits.gd`

Kit contents:
- **Jazz 4-piece:**
  - 18×14 kick
  - 14×5 snare
  - 12×8 rack tom on the kick
  - 14×14 floor tom
  - 14″ hi-hats
  - 20″ ride and 18″ crash-ride on straight stands
- **Fusion:**
  - 20″ kick
  - 14″ snare plus a 10×5.5 side snare
  - 8″, 10″ and 12″ rack toms
  - 14″ floor tom
  - 13″ hi-hats and a closed hi-hat arm
  - splash, stack and two crashes
  - ride
- **Metal double-kick:**
  - wrap rack
  - 22″ kick with a double pedal
  - 14×6.5 snare
  - 10″, 12″ and 13″ toms on the rack
  - 16″ and 18″ floor toms
  - remote hi-hat
  - chinas, crashes and a ride on rack arms
  - 8-tube tube-tom set
  - gong behind on a gong stand
- **Hybrid:**
  - acoustic 4-piece
  - mesh pad, multi-pad and cymbal pad
  - kick trigger pad with its own pedal
  - module

- [ ] **Step 1: Write failing tests.**

```gdscript
func test_every_starter_is_clean():
    for name in StarterKits.names():
        var d := StarterKits.build(name); d["drummer"]["visible"] = true
        var w := KitWorld.compute(d)
        assert_eq(Array(w["orphans"]).size(), 0, name)
        assert_eq(KitWarnings.compute(d, w).size(), 0, name)
func test_mirrored_starters_reflect_every_strike_point():
    for name in StarterKits.names():
        var d := StarterKits.build(name); var m := KitMirror.mirrored(d)
        var c := KitDoc.first_throne(d)["placement"]["x"]
        assert_true(_all_strike_points_reflect(d, m, c, 0.001), name)
func test_names():
    assert_eq(StarterKits.names(), PackedStringArray(["Jazz 4-piece","Rock 5-piece","Fusion","Metal double-kick","Hybrid"]))
```

- [ ] **Step 2–4:** Run → FAIL; build the kits, tuning positions until they are clean; run → PASS.
- [ ] **Step 5: Visual check.** Take a front-view and a drummer-view screenshot of each starter and read them.
- [ ] **Step 6: Commit** "Starter kits and mirror action".

---

### Task 18: Packaging for Windows and Linux

**Files:**
- Create: `export_presets.cfg` with two presets:
  - `"Windows Desktop"`: x86_64, `binary_format/embed_pck=true`, `application/modify_resources=false`, product name "Drumkit Constructor", output `build/windows/DrumkitConstructor.exe`
  - `"Linux"`: x86_64, `embed_pck=true`, output `build/linux/DrumkitConstructor.x86_64`
- Create: `.github/workflows/build.yml`. On push and pull request, on `ubuntu-latest`:
  - cache, then download Godot 4.8-stable and its templates
  - `--import`
  - `tools/test.sh`
  - install `xvfb` and `mesa-vulkan-drivers`, then `tools/smoke.sh`
  - export both presets
  - zip each build and upload the artifacts `DrumkitConstructor-windows-x86_64` and `DrumkitConstructor-linux-x86_64`
  - on `v*` tags, attach both zips to a GitHub release
- Create: `tools/export.sh` (both exports, then zip into `build/dist/`)
- Modify: `README.md` with what the app is, download and run steps for Windows (unzip, run the `.exe`; on a SmartScreen prompt choose "More info → Run anyway") and Linux (unzip, `chmod +x`, run), how to build from source, and the controls table.

- [ ] **Step 1:** Run `tools/export.sh`. Expected: `build/windows/DrumkitConstructor.exe` (PE32+, as `file` reports it) and `build/linux/DrumkitConstructor.x86_64` (ELF 64-bit) both exist.
- [ ] **Step 2:** Run the exported Linux build under Xvfb with `--smoke`. Expected: `SMOKE OK`, exit 0.
- [ ] **Step 3:** Run `tools/test.sh` and `tools/smoke.sh` from a clean `.godot/`. Expected: all pass.
- [ ] **Step 4: Commit** "Windows and Linux exports, CI workflow, README". Push the branch, then check that the workflow run succeeds with `gh api repos/SenseiKiller984/3D-Drumkit-Constructor-and-Arranger/actions/runs?branch=claude/amazing-keller-icmy0t`.
