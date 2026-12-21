# Drumkit Constructor

A desktop app for Windows and Linux to build a drum kit in 3D, true to scale,
and arrange it on a plain floor or on a stage.

- **Drums:** bass drums, snares, rack toms, floor toms, tube toms, roto toms,
  timbales, a gong bass drum, orchestral drums and hand drums, each in any
  size sold. Rack toms go down to pancake toms (2–5 in deep), and floor toms
  can be single-headed concert toms. Side snares (sopranino, popcorn and
  piccolo) stand on their own stand or clamp onto a cymbal stand or rack
  with a side snare holder. The cocktail drum has a built-in pedal that
  beats its bottom head from below, snare wires and an optional cymbal
  holder, and the sub-kick stands on its own low cradle in front of the
  bass drum. Marching drums: the marching snare (tall hoops, tube lugs,
  cable snares and a Kevlar head) sits on a snare stand; tenors come as
  quads, small or large quints, or sextets on their tenor stand, laid out
  for a right- or left-handed player; and the marching bass drum rests on
  its cradle stand.
  - **World drums:** the nagado-daiko on a slanted or low flat taiko stand,
    the shime-daiko (laced with rope or tightened with bolts) and the
    okedo-daiko; the surdo on its three legs, and the repinique and the
    caixa (snare wires on top of the batter head or under the bottom head)
    on snare stands; the bodhrán on a tom post; the talking drum and the
    cuíca on a percussion stand; and the rope-tension tabor.
- **Cymbals:** hi-hats, crashes, splashes, crash/rides, rides (standard,
  flat and mega-bell), chinas, pangs, swishes, effect cymbals, bells
  (including the Zil-Bel and the ice bell), cup chimes, crotales, stacks,
  spiral stackers, clash cymbals and gongs, in every common size and weight.
  Cymbals can have O-Zone, trash or perforated holes, rivets, jingles or a
  chain sizzler, or hang upside down; crashes, splashes, crash/rides, rides,
  chinas and hi-hats also come in low-volume versions, and a hi-hat can carry
  a jingle ring.
- **Hardware:** straight, boom and low-profile cymbal stands, hi-hat and
  remote hi-hat stands, single and double pedals, tom arms and stands, racks
  (straight, curved and wrap-around), clamps, cymbal and tom arms, thrones,
  gong stands and rugs. Every height, length and angle adjusts within the
  range real hardware offers.
- **Electronics and percussion:** mesh pads, multi-pads, cymbal pads, ride
  pads with a bell and an edge zone, hi-hat pads with their motion sensor, kick
  triggers, drum modules, cowbells, jam blocks, tambourines, triangles and
  bar chimes.

Pieces mount onto each other the way real ones do: a cymbal onto a stand or
an arm, an arm onto a clamp, a clamp onto any tube. A life-size drummer
figure shows what is in reach. The app warns when a piece is out of reach,
when two pieces overlap, or when a pedal cable is too short. Warnings never
stop you from doing anything.

Five starter kits are included: Jazz 4-piece, Rock 5-piece, Fusion, Metal
double-kick and Hybrid. The app can also measure distances, show the kit's
footprint, list its parts (copy them, or save as CSV or text), save
screenshots, and mirror the whole kit for a left-handed player. Kits are
saved as `.drumkit.json` files.

## Download and run

Builds come from the repository's **Actions** tab (artifacts
`DrumkitConstructor-windows-x86_64` and `DrumkitConstructor-linux-x86_64`)
and, for tagged versions, from **Releases**. Each download is a zip holding
one self-contained program file.

### Windows (64-bit)

1. Unzip `DrumkitConstructor-windows-x86_64.zip`.
2. Run `DrumkitConstructor.exe`.
3. If Windows SmartScreen says it protected your PC, choose
   **More info → Run anyway**. The build is not code-signed, so Windows
   shows this the first time.

### Linux (x86_64)

1. Unzip `DrumkitConstructor-linux-x86_64.zip`.
2. Make it executable: `chmod +x DrumkitConstructor.x86_64`
3. Run it: `./DrumkitConstructor.x86_64`

The app uses Vulkan and falls back to OpenGL 3.3 when Vulkan is not
available.

## Controls

| Action | Control |
| --- | --- |
| Add a part | Click it in the catalog, or drag it into the 3D view: a see-through preview shows where it will go, red where it would go through something |
| Cancel a drag from the catalog | Esc |
| Select | Click a piece |
| Add to or remove from the selection | Shift+click |
| Box select | Shift+drag on empty space |
| Move a floor piece | Drag it |
| Move a mounted piece to another mount | Drag it onto a highlighted mount point |
| Turn the selection | Drag the ring around it, or press Q / E (15°; with Shift, 5°) |
| Orbit the camera | Drag on empty space |
| Pan the camera | Right- or middle-drag |
| Zoom | Mouse wheel |
| Drummer's, front, side and top views | 1, 2, 3, 4 |
| Undo / Redo | Ctrl+Z / Ctrl+Shift+Z or Ctrl+Y |
| Duplicate the selection | Ctrl+D |
| Delete the selection | Delete or Backspace |
| Measure | Turn on **Measure**, then click two points |
| Cancel, clear a measurement, clear the selection | Esc |
| Inches or centimetres | **in** / **cm** in the toolbar |

Edit a selected piece's sizes, heights and angles in the properties panel on
the right. With nothing selected, the same panel holds the kit's settings:
floor or stage, drum riser, rug, the drummer's height, and free sizes (which
allow values beyond what is sold and flags them in red).

## Quality settings

**Settings → Quality** in the toolbar chooses how the 3D view looks.

- **Normal**: the models as they have always been, quick on any computer.
  This is what the app starts with the first time.
- **High detail**: much finer models (lugs and claws, threaded tension rods,
  snare wires, lathed cymbals, pedal chains and springs, hi-hat clutches,
  wing screws) with physically based surfaces. Holes in cymbals are cut
  right through, so you see the floor behind them (Normal draws them as dark
  spots). Chrome, brass and lacquer reflect like metal and
  lacquer; heads, felt, rubber, wood and carpet stay matte. It is built to run
  smoothly on a laptop. The first switch takes a moment while the app
  prepares the surface textures; the status bar says "Preparing high
  detail…" until it is ready.

Switching changes nothing in your kit: sizes, positions, the selection and
undo history stay as they are, and kit files never record the quality.

Below the detail level are separate effect switches. The first four are on by
default. The ones marked *heavy* are off by default; turn them on if you have
a strong graphics card.

| Switch | What it does |
| --- | --- |
| Soft shadows | Shadows with soft edges, like real lights |
| Ambient occlusion | Soft shading in corners, under drums and where parts meet |
| Screen reflections | Shiny surfaces reflect what is on screen |
| Glow | A gentle glow around the brightest highlights |
| Sharper shadows (*heavy*) | Crisper, more detailed shadows |
| Live reflections (*heavy*) | Reflections follow every change as it happens (needs High detail) |
| Bounced light (*heavy*) | Light bounces off the floor and drums onto everything nearby |
| Extra-smooth edges (*heavy*) | Smoother edges on thin rods and rims |

A switch the computer's graphics can't do (on the OpenGL fallback, for
example) is greyed out, and its tooltip says why.

Your choices are remembered on this computer, in `settings.cfg` in the app's
data folder (`%APPDATA%\Godot\app_userdata\Drumkit Constructor` on Windows,
`~/.local/share/godot/app_userdata/Drumkit Constructor` on Linux). They are
not part of any kit file.

To try a setting for one run without changing what is remembered, start the
app with options after `--`:

- `--detail=normal` or `--detail=high`
- `--effects=all`, `--effects=none`, or a comma list such as
  `--effects=soft_shadows,glow` (the names are `soft_shadows`,
  `ambient_occlusion`, `screen_reflections`, `glow`, `sharper_shadows`,
  `live_reflections`, `bounced_light`, `smooth_edges`)
- `--quality=low`: every effect off

For example: `./DrumkitConstructor.x86_64 -- --detail=high --effects=all`.
While any of these options is given, changes made in the Settings menu last
for that run only.

## Build from source

You need [Godot 4.8](https://godotengine.org/download) (the standard build,
not .NET). To export, also install the Godot 4.8 export templates (in the
editor: **Editor → Manage Export Templates**).

- Open the project: start Godot and import `project.godot`, or run
  `godot --path .`
- Unit tests: `GODOT=/path/to/godot tools/test.sh` (prints
  `ALL TESTS PASSED (n)`)
- Smoke test, which drives the real app under Xvfb (Linux, needs `xvfb`):
  `GODOT=/path/to/godot tools/smoke.sh` (prints `SMOKE OK`)
- Windows and Linux builds: `GODOT=/path/to/godot tools/export.sh`, which writes
  `build/windows/DrumkitConstructor.exe`, `build/linux/DrumkitConstructor.x86_64`
  and their zips in `build/dist/`

Every push runs the same steps in GitHub Actions
(`.github/workflows/build.yml`). Pushing a `v*` tag also attaches both zips
to a GitHub release.

All geometry and textures are generated in code. The project has no
third-party models, images, fonts or addons.
