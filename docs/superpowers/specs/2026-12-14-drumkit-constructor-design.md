# 3D Drumkit Constructor & Arranger — Design

Date: 2026-12-14
Status: approved 2026-12-14; platform revised to a Godot desktop app (user
request: "No HTML, it needs to be a fully running Windows and Linux app")

## 1. Intent

A program for building a drum kit piece by piece in 3D and arranging it on a
floor or a stage, true to real-world scale, so a drummer can plan a kit (a
dream kit or a real setup) and see how everything fits before buying or
setting it up. The catalog should cover what a drum shop sells: drums of any
size, every type of cymbal, gongs, percussion, and the full range of hardware
(stands, booms, racks, clamps, single and double pedals, thrones), with every
stand joint adjustable.

The user chose **true to scale** over "looks first": sizes are real, stands
only reach as far as real ones do, and the tool should help answer "will this
fit, and can I reach it?"

## 2. Goals

1. A 3D scene with two environments: a plain floor with a measuring grid, and
   a configurable stage (width, depth, height) with an optional drum riser and
   rug.
2. A catalog covering every common kit component, built as adjustable
   *types* (a tom with any diameter and depth) rather than fixed products.
3. All dimensions true to scale; sizes entered and shown in inches or
   centimetres (toggle), with drum and cymbal sizes in inches by default as
   the market labels them.
4. Hardware with real adjustment ranges: every height tube, boom length, boom
   angle, tilter angle, leg spread, and clamp position is adjustable, but only
   within the range real hardware of that kind offers.
5. Mounting: drums and cymbals attach to stands, clamps, arms, rack bars, or
   the bass drum, and follow them when the hardware is adjusted or moved.
6. Planning aids: a seated drummer figure scaled to the player's height with
   a reach zone; warnings for pieces outside comfortable reach and for pieces
   that overlap; floor-footprint measurement and a two-point measuring tool;
   a parts list.
7. Camera presets: drummer's seat, audience/front, side, top-down floor plan;
   free orbit, pan and zoom.
8. Work management: undo/redo, duplicate, delete, save/load to a file,
   automatic local save, built-in starter kits, PNG screenshot export,
   parts-list export.
9. Arranging aids: select several pieces (Shift-click or box-select) and move
   or rotate them together; mirror the whole kit for a left-handed setup.
10. A real desktop application for Windows and Linux: a Windows `.exe` and a
    Linux executable that run on their own, with no browser and no web
    technology inside.

## 3. Non-goals

- Sound or playability (hitting pieces to hear them). A possible later step.
- Brand-specific products, brand names, or logos. Parts use generic names
  (e.g. "tube toms", not a trademarked name).
- Photorealistic rendering, imported 3D models.
- Prices, shopping links, inventory.
- Microphones, mic stands, amps, other band gear.
- Pitched/mallet percussion (glockenspiel, marimba, tubular bells). Drums of
  any kind are in scope; tuned bar instruments are not, for now.
- Multi-user or cloud sharing (files can be shared by hand).
- macOS, phone, tablet or web builds. Windows and Linux desktops are the
  target.

## 4. Anti-goals (would make it a failure even if it "works")

- Wrong proportions: a 14" snare that does not look like a 14" snare next to
  a 22" kick, or a person who doesn't look the right size next to the kit.
- Hardware that can do what real hardware can't (a 3 m cymbal stand, a boom
  bent through itself) without the user deliberately unlocking it.
- A cluttered interface that buries the 3D view.
- Pieces that silently pass through each other with no indication.
- Losing work: closing the app or a crash must not throw away the kit.

## 5. Constraints

- Starts from an empty repository (README only).
- Must run as a native desktop application on Windows 10/11 (64-bit) and on
  64-bit Linux desktops. No HTML or web technology (user requirement).
- All geometry is generated from parameters (no third-party model assets), so
  every size is exact and there are no asset licences to manage.
- Real-world dimension ranges come from typical market hardware; exact values
  are the builder's to research and set (§9 lists starting ranges).

## 6. Approaches considered

| Approach | Trade-off | Verdict |
|---|---|---|
| **Godot 4 desktop app, parametric geometry** | Native Windows/Linux app, no web tech; best lighting of the options (real-time global illumination, screen-space reflections, ambient occlusion, soft shadows); native file dialogs | **Chosen.** User rule: "if the 3D is better in Godot do it in Godot" |
| Electron app wrapping a Three.js page | Installable app, but HTML inside; lighting can only approximate Godot's with extra work; large download | Rejected (user said "No HTML"; 3D not as good) |
| Browser app, Three.js | Originally chosen; no install | Rejected after the user asked for a Windows/Linux app |
| Ready-made 3D models instead of parametric geometry | Scaling one model to every size distorts it; hundreds of licensed models needed | Rejected |

## 7. Decided "how" (Claude's calls, stated to the user)

- **Stack:** Godot 4.8 (stable), GDScript only (no C#/.NET, so exports need
  no extra runtime). Interface built from Godot's own controls; panels are
  generated from each part type's parameter list. Forward+ renderer, falling
  back automatically to the Compatibility renderer on GPUs without Vulkan /
  Direct3D 12 support.
- **Tests:** a small GDScript test runner run headless
  (`godot --headless -s tests/run_tests.gd`), plus screenshot checks under a
  virtual display.
- **Units:** the scene works in metres (1 unit = 1 m). Each parameter
  declares its unit; drum/cymbal sizes are stored in inches, hardware lengths
  in centimetres, angles in degrees. Display toggles inches/cm globally.
- **Data model is the source of truth.** The kit is plain serialisable data;
  the 3D scene is rebuilt from it. Undo/redo works by snapshotting that data.
- **Delivery:** export presets for Windows (x86_64 `.exe`, data embedded in
  the executable) and Linux (x86_64 executable). A GitHub Actions workflow
  runs the tests and exports both on every push, publishing the builds as
  downloadable artifacts. Builds are unsigned (Windows may show a SmartScreen
  prompt on first run).

## 8. How it works

### 8.1 Screen layout

```
┌──────────────────────────────────────────────────────────────────────────┐
│ Kit name ▾ │ Floor | Stage │ in | cm │ ⟲ ⟳ │ Views ▾ │ Drummer ☐ │ Save ▾ │
├───────────┬──────────────────────────────────────────────┬───────────────┤
│ CATALOG   │                                              │ PROPERTIES    │
│ 🔍 search │                                              │ Floor tom     │
│ ▸ Drums   │               3D VIEW                        │ Diameter 16 in│
│ ▸ Cymbals │                                              │ Depth    16 in│
│ ▸ Hardware│                                              │ Finish  ▾     │
│ ▸ Percus. │                                              │ Leg height ━● │
│ ▸ Electr. │                                              │ Rotation  ━●  │
│ ▸ Starters│                                              │ ⚠ out of reach│
├───────────┴──────────────────────────────────────────────┴───────────────┤
│ Footprint 182 × 156 cm  ·  23 pieces  ·  2 warnings  ·  Parts list ▸     │
└──────────────────────────────────────────────────────────────────────────┘
```

- **Catalog (left):** categories, search box, a short description per type.
  Click a type to add it to the scene where the view is centred, or drag it
  into the view. Mountable pieces (cymbals, toms) added while a stand/clamp is
  selected go straight onto that stand.
- **3D view (centre):** click to select; drag a floor piece to move it on the
  floor/stage; a rotate handle around a selected floor piece; drag a mounted
  piece onto another mount to re-mount it. Hovering highlights; selected piece
  is outlined. Warnings show as a red tint and a badge.
- **Properties (right):** every parameter of the selected piece, generated
  from the type's parameter list: sliders with number inputs (clamped to the
  real range), dropdowns, colour/finish pickers, toggles. Mounted pieces also
  show their mount (which stand, which socket) and the mount's own
  adjustments. Delete, duplicate, lock buttons.
- **Status bar (bottom):** footprint, piece count, warning count, button to
  open the parts list.
- **Keyboard:** Delete, Ctrl+Z / Ctrl+Shift+Z, Ctrl+D duplicate, Q/E rotate,
  number keys for camera presets, Esc deselect.
- **Group moves:** moving a floor piece moves everything mounted on it.
  Shift-click or box-select adds pieces to the selection; the selection moves
  and rotates as one around its centre.
- **Mirror kit:** one action mirrors every floor position and rotation across
  the throne's centre line, swapping a right-handed setup to left-handed
  (pedals, hi-hat and double-pedal shaft included).

### 8.2 Environments

- **Floor:** a large plane with a 10 cm / 1 m grid and a scale marker.
- **Stage:** a box stage with configurable width, depth, height, front edge;
  optional drum riser (width, depth, height, position) and an optional rug
  (size, colour). Stage lighting (a few spotlights) for this mode.
- Floor pieces sit on whatever surface is under them (stage top, riser top or
  floor), found by casting a ray downward.

### 8.3 Part types

Each type is a definition with:

- `id`, `category`, `name`, description;
- a parameter list (`key`, label, kind = number/enum/boolean/colour/finish,
  unit, min, max, step, default), the real ranges for that type of part;
- a build function: parameters → a 3D object, with named **sockets**;
- what it mounts on: the floor, or one or more socket kinds.

**Sockets** are named attachment points a piece exposes, each with a kind and
a position/orientation computed from the piece's current parameters:

| Socket kind | Provided by | Accepts |
|---|---|---|
| `cymbal-post` | top of cymbal stands, boom ends, cymbal arms, stackers, hi-hat clutch | cymbals, stacker |
| `tom-post` | tom arms (L-arm), tom stands, snare-basket alternatives | rack toms, tube toms, pads |
| `snare-basket` | snare stand | snare, pad, small hand drums |
| `tube` (a length along a pipe) | stand height tubes, rack bars, bass drum hoop | clamps |
| `clamp-out` | clamps (multi-clamp, hoop clamp) | arms (cymbal arm, tom arm, percussion arm, closed hi-hat arm) |
| `bass-drum-mount` | bass drum top (optional) | tom arms, cymbal arm |
| `bass-drum-hoop` | bass drum batter hoop | kick pedal (auto-aligned) |
| `percussion-post` | percussion arm, cowbell holder | cowbell, jam block, tambourine, chimes |
| `gong-hang` | gong stand | gong |

A `tube` socket carries a position along the tube (0–1) and a rotation around
it, so a clamp can be slid and rotated on any tube. A mounted piece's world
position is: parent's socket transform × the piece's own mount offset
(tilt, rotation, height on post).

**Mount rules** decide what can attach where; dropping a piece on an
incompatible socket is refused with a short message.

### 8.4 Catalog (first full release)

Sizes in inches unless marked; ranges are starting points (builder verifies).

**Drums**
- Bass (kick) drum — dia 16–28, depth 12–26; spurs; front head port on/off;
  optional top mount; hoop accepts pedal and clamps.
- Snare — dia 8–16, depth 3–9 (piccolo, standard, deep, popcorn, side snare
  all from the same type); throw-off; shell material finish
  (wood/brass/steel/aluminium).
- Rack tom — dia 6–18, depth 5–16; double- or single-headed (concert tom).
- Floor tom — dia 12–20, depth 12–20; three legs with adjustable length.
- Gong bass drum — dia 18–26, depth 8–16, single head, on its own stand or
  legs.
- Tube toms — set of 1–8 tubes, dia ~6, adjustable lengths.
- Roto toms — dia 6–18, frame, tunable height.
- Timbales — pair 13/14 (or 14/15), on stand, optional cowbell post.
- Hand drums for kit setups — bongos, congas (quinto/conga/tumba), djembe,
  cajon (as seat or mounted), frame drum, darbuka.
- Orchestral drums some kit players add — timpani (20–32, on its own base),
  concert bass drum on a tilting frame (28–40).

**Cymbals** (one type with a `kind` selector, or one type per kind — builder's
call; profile driven by kind, size and weight)
- Ride, flat ride, crash, crash-ride, hi-hat (pair), china, splash, stack
  (two-cymbal), bell, effect/trash (with holes), sizzle (rivets on/off),
  swish.
- Size 4–26 depending on kind; weight (paper thin, thin, medium, heavy);
  finish (traditional, brilliant, raw, dark/patina).
- Gong / tam-tam — 20–60, hangs on a gong stand.

**Hardware**
- Throne — round or saddle seat, height 46–74 cm, optional backrest.
- Kick pedal — single or double; drive (chain, belt, direct — visual); beater
  (felt, plastic, wood); double-pedal drive shaft with adjustable length/angle
  and the slave pedal free-standing on the floor.
- Hi-hat stand — 2-leg/3-leg, height range, clutch; remote (cable) hi-hat with
  a visible cable; closed hi-hat arm (clamps on any tube).
- Cymbal stands — straight, boom, mini-boom, low-profile, flat-base (light);
  height tubes, boom length and angle, tilter angle, leg spread.
- Snare stand — height, tilt, basket size.
- Tom stand — single or double post.
- Drum rack — straight, curved front, or wrap-around (front + two side
  wings): bar lengths, side-wing angles, bar height, number/positions of legs.
- Clamps & arms — multi-clamp, hoop clamp, cymbal boom arm, tom arm (L-arm),
  percussion arm, cymbal stacker, closed hi-hat arm.
- Gong stand — frame width/height for the gong size.
- Drum rug — a size and colour (also offered in the stage settings).

**Electronic**
- Mesh pad (6–14), cymbal pad (12–18), kick trigger pad, multi-pad/sample pad,
  drum module on a mount.

**Starter kits:** jazz 4-piece, rock 5-piece, fusion with stacks and splashes,
metal double-kick on a wrap-around rack, hybrid acoustic/electronic.

### 8.5 Drummer figure and reach

- A simple seated mannequin (rounded segments, no face detail) placed on the
  throne. Player height 150–200 cm sets limb lengths by standard body
  proportions; throne height places the hips.
- A translucent reach zone (shoulder-centred, radius = arm + stick length)
  can be toggled on.
- Each drum/cymbal has a strike point (centre of batter head; edge/bow for
  cymbals). Strike points outside the reach zone, or below/above the
  comfortable band, get an "out of reach" warning.
- The figure is for checking fit; it does not animate or play.

### 8.6 Overlap warnings

Each piece has simple collision shapes (cylinders for shells, thin discs with
swing clearance for cymbals, capsules for tubes). Overlapping pieces that are
not parent/child are tinted red and listed in the status bar. Warnings never
block an action.

### 8.7 Measurements and parts list

- **Footprint:** the rectangle covering everything on the floor/riser, shown
  in the status bar and drawn in top-down view with dimension lines.
- **Measure tool:** click two points in the scene, see the distance.
- **Parts list:** grouped by category with sizes and counts ("Rack tom
  10 × 8 in ×1", "Boom cymbal stand ×3", "Multi-clamp ×2"); copy to the
  clipboard, save as CSV or plain text (printing is done from those files).

### 8.8 Saving and files

- Automatic save to the app's user-data folder shortly after every change and
  on exit; restored on the next launch.
- Save to / open from a `.drumkit.json` file. The file has a format version
  so older files can be upgraded.
- Starter kits are just built-in files.
- PNG screenshot of the current view at 2× the window resolution, saved
  through a native save dialog.

### 8.9 Finishes and look

- Drum finishes: solid lacquer colours, sparkle, wood grain (a few tones),
  satin/fade; hoops chrome or black; lugs follow hardware finish.
- Hardware finish: chrome, black, brushed.
- Cymbal finishes per §8.4.
- Textures generated in code (noise and gradients), no image assets.
- Lighting tuned so the kit reads well in both environments; soft shadows on
  the floor.

## 9. Starting real-world ranges (builder verifies and refines)

| Part | Range |
|---|---|
| Throne seat height | 46–74 cm |
| Snare stand basket height | 45–70 cm |
| Hi-hat stand (top cymbal) | 70–110 cm |
| Straight/boom cymbal stand height | 75–185 cm |
| Boom arm length | 30–60 cm |
| Low-profile cymbal stand | 35–70 cm |
| Tom arm reach | 10–35 cm |
| Rack bar height | 70–120 cm |
| Rack bar length | 30–150 cm |
| Remote hi-hat cable | 100–300 cm |
| Double-pedal drive shaft | 25–60 cm |
| Player height | 150–200 cm |

A "free mode" toggle (off by default) lets a user exceed ranges on purpose;
parts out of range are then marked.

## 10. Testing approach

- Unit tests (GDScript, headless): every part type's parameter list (defaults
  within range, ranges sensible), socket transforms for representative
  parameters, mount rules, unit conversion, serialisation round-trip and file
  upgrades, parts-list output, footprint maths, overlap and reach checks.
- App smoke test (real app under a virtual display): starts with no script
  errors, a part can be added, selected, edited, mounted, undone, saved and
  reloaded; each starter kit loads; a screenshot is produced.
- Export check: the Windows and Linux exports build; the Linux build starts.
- Visual checks by screenshot during development for proportions (a known
  kit against a reference figure).

## 11. Delivery order

The first usable version should come early; later steps extend it.

1. Scene, floor and stage, camera presets, units, data model, undo/redo,
   autosave, file save/load.
2. Core parts: kick, snare, rack/floor toms, all cymbal kinds, hi-hat stand,
   cymbal stands (straight/boom), snare stand, throne, single/double pedal,
   tom arm on bass drum, multi-clamp, mounting and property panels.
3. Drum racks, all clamps and arms, remote and closed hi-hats, low-profile
   and mini-boom stands, stacker, gong + gong stand.
4. Remaining drums, hand percussion, percussion accessories, electronic
   parts.
5. Drummer figure and reach, overlap warnings, measurements, parts list,
   screenshot, starter kits, finishes polish.

## 12. Left to the builder

- Exact visual detail of each part (lug count rules, tension rods, wing nuts,
  felts) as long as proportions are right.
- Whether cymbal kinds are one type or several.
- Exact ranges in §9 after research.
- Collision shape detail, reach comfort band, lighting setup.
- Code structure, file layout, naming.
- Scene orientation convention (which way the audience faces).
- Undo granularity (e.g. one undo step per finished slider drag).

## 13. Calls Claude made that the user should check

- Godot 4.8 with GDScript, parametric geometry (§6, §7) — chosen under the
  user's rule "if the 3D is better in Godot do it in Godot".
- Builds made by GitHub Actions for every push; unsigned (§7).
- First launch opens the rock 5-piece starter kit so there is something to
  look at; later launches restore the last kit.
- Sound/playability left out of the first release (§3).
- No brand names or logos; generic part names (§3).
- Timpani and concert bass drum included; mallet instruments excluded (§3,
  §8.4).
- Group selection and a left-handed mirror action added (§2, §8.1).
- Overlap and reach issues are warnings only; they never block (§8.5, §8.6).
- "Free mode" to exceed real hardware ranges on purpose, off by default (§9).
