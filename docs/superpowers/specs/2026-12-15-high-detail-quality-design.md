# High Detail Quality Mode — Design

Status: draft for approval · 2026-12-15 · builds on
`docs/superpowers/specs/2026-12-14-drumkit-constructor-design.md` (the app's
original design; everything there still holds unless this document says
otherwise).

## 1. Intent

The user asked for two ways to draw the kit, chosen under **Quality** in a
**Settings** menu:

- **Normal**: the 3D models exactly as they are now.
- **High detail**: very detailed 3D models whose surfaces behave like what they
  are made of. Chrome is a mirror, bronze is lathed metal, lacquer shines under
  a clear coat, and felt and rubber stay matte. In short: physically based
  (PBR) materials on higher-quality models.

On performance, the user said: *"Smooth on laptops with higher quality optional
features like better shadows, reflections, etc. available as separate toggles
(so the user still has the option to enable really high detail options)."*

Claude's reading, not stated by the user: the point is for a kit built in the
app to look like real gear in close-ups and screenshots someone would show
others. Normal keeps the app quick on modest computers.

## 2. Goals

- A Settings menu on the top bar with a Quality section holding:
  - the model detail choice (Normal / High detail);
  - separate switches for each lighting effect, including heavy ones meant for
    strong graphics cards.
- **High detail stays smooth on a laptop's built-in graphics** with the
  default effects on. §8.7 turns this into measurable budgets.
- Every piece in the catalog gets a High detail version: finer geometry and
  real-world sub-parts (§8.3), with physically based surfaces (§8.4).
- Reflections that make metal read as metal: in High detail, shiny parts reflect
  believable surroundings and the pieces beside them (§8.5).
- **Normal is unchanged.** Normal with the default effects on looks exactly like
  the app does today.
- Settings are remembered on this computer between launches.

## 3. Non-goals

- No imported or ready-made model files (see §6).
- No brand names, logos or trademarked badge shapes on any part.
- The seated drummer figure, the floor grid, the scale marker and the overlays
  (highlights, socket markers, measure lines, reach zones) look the same in both
  modes.
- No change to kit files: detail and effects are not saved in a kit. A kit
  opens the same way whatever quality is on.
- No new catalog pieces and no new piece parameters.

## 4. Anti-goals (failure even if it "works")

- High detail moves anything. Pieces must keep exactly the same size, position,
  strike points, sockets, collision shapes and footprint. Reach, overlap
  warnings, measurements and the parts list must come out identical in both
  modes.
- High detail stutters on an ordinary laptop with only the default effects on.
- Switching quality loses work, clears undo history, drops the selection or
  moves the camera.
- Normal mode changes in any visible way.
- A heavy effect is turned on by default, or turning one on crashes or blacks
  out the view on a computer that can't run it.

## 5. Constraints

- Godot 4.8, GDScript only. The app keeps building every piece in code from its
  parameters, true to scale (1 unit = 1 m).
- **Graphics paths.** The app normally runs on the Forward+ renderer (Vulkan, or
  Direct3D 12 on Windows). On machines without these it falls back to the
  Compatibility renderer (OpenGL 3), which can't run some effects (§8.2).
- **Download size.** Windows and Linux single-file exports, as today. No large
  bundled texture packs: textures are generated in code.
- **CI renders in software.** CI (GitHub Actions, Linux) runs the smoke test
  under Xvfb with Mesa's software Vulkan. High detail, with every effect on,
  must still render there without errors, even if slowly.

## 6. Approaches considered

How the High detail models get built:

1. **Detail inside each piece's own construction code (picked).** In High
   detail, each piece's builder (and the shared builders: drum shell, cymbal,
   stand pieces, basic shapes) adds the extra sub-parts and smoother curves.
   - It works from the same measurements Normal uses, so High detail can't drift
     out of scale or move a strike point.
   - Cost: the work is spread across about 30 files.
2. **A separate detail layer over today's models.** A second pass would add
   screws, washers and claws after the Normal model is built.
   - It leaves today's code alone.
   - But it must re-derive where every lug and rod is, giving two sources of
     truth that drift as pieces change. Rejected.
3. **Ready-made model files.** Each fits only one size, while the app allows
   any size. Rejected.

How the surfaces get their detail:

- **Textures the app generates itself (picked).** Lathe grooves, hammer marks,
  brushed steel, wood grain, head coating and the like are made in code at the
  right scale for each size. The download stays small, and every cymbal gets
  grooves that fit its own size.
- **Free photo-scanned texture packs bundled with the app.** More lifelike wood
  and fabric up close, but tens of MB more download, and the textures don't
  adapt to each piece's size. Rejected.

The user said "Go with your picks."

## 7. Decided "how" (Claude's calls, stated to the user)

- **Settings menu.** Added to the top bar, right of View. View's "High quality
  lighting" item is removed; its effects become the four default-on switches.
- **Where settings live.** App settings go in `user://settings.cfg` (Godot
  `ConfigFile`), not in kit files.
- **Starting values.** First launch starts on Normal, with today's four
  lighting effects on and the four heavy ones off.
- **One code path per piece.** A piece's `build(params)` keeps its signature
  and reads the app-wide detail level while building.

## 8. How it works

### 8.1 Settings ▸ Quality

```
Settings ▸
  ── Quality ─────────────────────────────────
  (•) Normal
  ( ) High detail
  ── Effects ─────────────────────────────────
  [x] Soft shadows
  [x] Ambient occlusion
  [x] Screen reflections
  [x] Glow
  [ ] Sharper shadows      (heavy)
  [ ] Live reflections     (heavy)
  [ ] Bounced light        (heavy)
  [ ] Extra-smooth edges   (heavy)
```

- Normal / High detail are radio items; effects are check items. The menu stays
  open while ticking items, so several can be changed in one go.
- Each item has a one-line tooltip saying what it does. Heavy items add "For
  strong graphics cards; can slow down laptops."
- **Greyed-out items, each with a tooltip saying why:**
  - an effect the running renderer can't do ("Needs Vulkan or Direct3D 12
    graphics, which this computer isn't using");
  - Live reflections while Normal is chosen ("Turn on High detail first").
- **When a change takes effect.** Every change applies immediately and is saved
  at once.
- **Bad settings file.** A missing or unreadable settings file means defaults.
  Unknown keys are ignored.
- **Test and smoke runs** never read or write the user's settings file.
- **Command-line overrides** apply to that run only and are never saved:
  - `--quality=low` (existing): all effects off;
  - `--detail=normal|high`;
  - `--effects=<comma list>|all|none`, using the setting keys below.

  The screenshot tool can use them.

Setting keys in section `[quality]`:

| Key | Values |
|---|---|
| `detail` | `"normal"` or `"high"` |
| `soft_shadows`, `ambient_occlusion`, `screen_reflections`, `glow` | bool |
| `sharper_shadows`, `live_reflections`, `bounced_light`, `smooth_edges` | bool |

### 8.2 What each effect switch does

| Switch | Engine features | Default | Compatibility renderer |
|---|---|---|---|
| Soft shadows | Soft sun and spotlight shadow edges (today's light size, angular distance and shadow blur) | on | available |
| Ambient occlusion | SSAO + SSIL (today's pair) | on | greyed |
| Screen reflections | SSR | on | greyed |
| Glow | Glow, as today | on | builder verifies |
| Sharper shadows | Larger shadow maps, highest soft-shadow filter, more sun shadow splits | off | available |
| Live reflections | The reflection capture (§8.5) re-renders every frame | off | builder verifies |
| Bounced light | SDFGI global illumination | off | greyed |
| Extra-smooth edges | MSAA 8× (today 4×) plus SMAA | off | MSAA only |

With the four default-on switches, the engine settings are exactly today's
"High quality lighting: on". With all four off, they are today's "off".

### 8.3 High detail models

**General rules for every piece in High detail:**

- **Rounder.** Round things are about three times smoother than Normal.
  Normal's main surfaces use 48–56 segments around; small tubes use 6–14.
- **Proper shapes.** Edges that are bevelled or rolled on the real part are
  modelled that way.
- **Normal maps work.** Every generated mesh carries tangents.
- **Same outside.** A piece's outer bounds stay within 2 cm of its Normal
  bounds on every side.

**Drums.** The shared drum-shell builder gives every shelled drum:

- **Shell:** real wall thickness, 45° bearing edges, and an unfinished
  natural-wood interior, visible through clear heads and on open drums.
- **Heads:**
  - every head has a collar that wraps over the bearing edge into the hoop;
  - coated heads have a fine sprayed texture;
  - clear heads are glossy and see-through;
  - black heads are semi-matte;
  - mesh heads have a woven texture.
- **Metal hoops:** triple-flange profile, with ears at every tension rod.
- **Wood hoops:** rounded edges, in the shell finish.
- **Tension rods:** threaded shaft, square drum-key head and washer at the
  hoop, screwing into a swivel nut inside the lug.
- **Lugs:** shaped casings with two mounting screws and a gasket. Deep drums
  keep long tube lugs.
- **Vent and badge:** the air vent has a grommet and a real hole, next to a
  small plain oval badge.

Per piece, on top of that:

- **Kick:**
  - claw hooks and T-handle rods instead of plain rods;
  - spur brackets with telescoping legs and rubber tips;
  - port hole edged with a ring, when `port` is on;
  - shell tom mount with a memory lock, when `tom_mount` is on.
- **Snare:**
  - throw-off with a lever and tension knob, and a butt plate;
  - 20 individual snare wires with end plates and straps to both;
  - brass and steel shells have a rolled centre bead; aluminium is plain; acrylic
    is see-through.
- **Floor tom:** leg brackets with eye bolts and wing screws, and legs with
  rubber feet.
- **Rack tom:** its mount bracket with a memory lock.
- **Timbales, roto toms, gong drum, tube toms, hand drums, orchestral drums:**
  shared shell detail where they use the shell builder. Their own parts get
  smoother curves and the §8.4 surfaces; roto toms show a threaded spindle and
  frame.

**Cymbals** (cymbal, hi-hat, stack, gong):

- **Shape:** about four times smoother profile and circumference, with a
  rounded edge and a true taper from bell to edge.
- **Surface per finish:**

  | Finish | Lathe grooves | Hammer marks | Look |
  |---|---|---|---|
  | Traditional | fine | visible | standard |
  | Brilliant | faint | — | polished to a mirror |
  | Raw | none | visible | matte patina |
  | Dark | — | heavy | dark patina |

  Highlights stretch across the grooves, from bell to edge, like the bright
  spokes on a real lathed cymbal (anisotropic shine).
  Groove spacing is the same in millimetres on every size.
- **Seat:** felts above and below, plastic sleeve, metal cup washer, and a wing
  nut on a threaded post.
- **Hi-hat:** clutch with felts and lock nuts, and a felted bottom cup.
- **Gong:** hammered surface with a centre boss, hung on cord from hooks on the
  frame.

**Stands and hardware.** The shared stand builder gives every stand:

- tubes about three times rounder, with end caps and nylon bushings at the
  joins;
- memory locks as hinged clamps with a key bolt;
- wing bolts with real wings and threads;
- tripod leg hinges with rivets, and shaped rubber feet;
- tilter ratchet teeth;
- boom clamps with ratchet faces;
- clamp jaws with T-bolts or key bolts.

Per piece, on top of that:

- **Kick pedal:**
  - footboard with a grip pattern, and heel plate with hinge;
  - drive per `drive`: a chain of individual links over a sprocket, a belt over
    a cam, or a direct-drive link;
  - spring with real coils;
  - beater per `beater`: felt, plastic or wood head on a shaft and hub;
  - hoop clamp with T-screw, and spurs on the base plate;
  - double pedals: a drive shaft with universal joints.
- **Hi-hat stand:**
  - pedal as above, with a strap or chain;
  - pull rod, spring housing and clutch.
- **Throne:**
  - round or saddle seat with stitched panels and piping;
  - spindle with height lock, and the backrest when on.
- **Snare stand:** basket arms with rubber-tipped cradles, and an angle
  ratchet.
- **Drum rack:** rack clamps with T-bolts, and end caps on the tubes.
- **Everything else** (tom, cymbal, percussion and gong stands, arms, clamps,
  remote hi-hat): the shared stand detail.

**Percussion, electronics, rug:**

- **Percussion:** each accessory gets smoother shapes and the right surfaces:
  painted steel cowbells, wood or plastic blocks, a tambourine with real jingle
  pairs, metal chime bars.
- **Electronic pads:** textured rubber or woven-mesh playing surfaces, a matte
  plastic body and rim. The module has buttons and a display panel.
- **Drum rug:** carpet pile with a bound edge.

### 8.4 High detail surfaces (physically based)

Every surface in High detail takes its look from what it is made of. The
targets are below; the builder refines them against published PBR reference
values. "Metal" means fully metallic, "non-metal" means metallic 0. Roughness
runs from 0 (mirror) to 1 (fully matte).

| Surface | Metal? | Roughness | Generated detail |
|---|---|---|---|
| Chrome plating | metal | ≈0.05 | — |
| Brushed steel / aluminium | metal | ≈0.3 | brushed streaks, anisotropic shine |
| Black hardware (powder coat) | non-metal | ≈0.45 | fine orange-peel bump |
| Cymbal bronze | metal | per finish ≈0.06–0.5 | lathe grooves, hammer marks, patina |
| Lacquer drum finish | non-metal + clear coat | base ≈0.35, coat ≈0.03 | — |
| Sparkle finish | flakes metal, binder not | ≈0.3 + clear coat | flake map drives metalness |
| Wood finishes | non-metal (+ clear coat if glossy) | ≈0.35–0.5 | wood grain colour and bump |
| Satin fade | non-metal | ≈0.55 | — |
| Pearl wraps | non-metal | ≈0.2 | pearl swirl |
| Shell interior | non-metal | ≈0.7 | raw wood grain |
| Coated head | non-metal | ≈0.8 | sprayed coating bump |
| Clear head | non-metal, see-through | ≈0.08 | — |
| Felt | non-metal | ≈1.0 | fibre bump |
| Rubber | non-metal | ≈0.85 | — |
| Plastic parts | non-metal | ≈0.4 | — |
| Carpet (rug, riser) | non-metal | ≈1.0 | pile bump |
| Stage deck | non-metal | ≈0.5 | plank seams and grain |

Normal mode keeps its current materials untouched. That includes today's
half-metal black hardware and 80%-metal cymbals.

Generated textures are made once per session the first time High detail
needs them, using the engine's native noise and normal-map conversion so
generation is fast. They are shared by every piece that uses them.

### 8.5 Reflections and surroundings (High detail only)

- **Floor mode:** shiny parts reflect a generated studio surround: a soft
  grey room with large light panels overhead and to the sides. The background
  you see stays as today.
- **Stage mode:** shiny parts reflect a dark hall, with bright spots where the
  stage lights are. This fixes today's daytime-sky reflections on the stage.
- **The kit reflects itself:** a reflection capture box around the kit lets
  chrome and bronze show the drums and floor beside them. It refreshes about
  0.3 s after the kit stops changing, so dragging doesn't pay for it. With Live
  reflections on, it refreshes every frame.
- **Stage and riser:** the stage deck gets plank seams and a satin finish, the
  riser a carpeted top with edging, and the stage skirt a cloth surface.

### 8.6 Switching

- Changing Normal/High detail rebuilds every piece in place. The kit document,
  undo history, selection, highlights, camera, measurement and autosave are
  untouched.
- Switching to High detail for the first time in a session generates the
  textures (§8.4), and the app shows "Preparing high detail…" in the status bar
  while it does.
- Screenshots use whatever quality is on.

### 8.7 Performance budget (how "smooth on a laptop" is checked)

Measured headlessly in tests, for each starter kit with High detail on:

- **Draw calls:** total mesh surfaces no higher than the same kit's Normal mesh
  count today (today: Jazz 358, Rock 452, Fusion 653, Metal 769, Hybrid 520).
  High detail merges each piece's geometry by material to make this possible.
- **Triangles:** at most 1,000,000 for any starter kit. Today Metal is about
  193,000 in Normal.
- **Shadows:** tiny parts (screws, washers, threads, wires) cast no shadows.
  They fade out only when the camera is farther than the whole-kit views put it
  (about 3–5 m; the builder sets the distance from the camera presets), so
  ordinary views never lose them.
- **Editing speed:** rebuilding the most detailed single piece in High detail
  takes ≤ 50 ms on the CI runner, so parameter sliders stay responsive.
- **Switching speed:** any switch to High detail with the Metal kit open,
  the first one included (textures generated then), takes ≤ 3 s on the CI
  runner. (Raised from 1.5 s for later switches at the user's request, to
  allow more detail.)
- **Normal is today's:** Normal mesh and triangle counts for each starter kit
  equal today's numbers exactly.
- **What CI can't measure:** GPU frame rate. CI renders in software, so these
  budgets stand in for "smooth on a laptop". Today's Normal view, with the same
  default effects, is the yardstick: High detail draws no more pieces of
  geometry and at most about five times the triangles.

## 9. Testing approach

- **Settings:**
  - defaults, save/load round trip, unreadable file, unknown keys;
  - the menu reflects the settings, and every switch changes the matching
    engine flag;
  - renderer greying (with the renderer name injectable for tests), and Live
    reflections greyed in Normal;
  - command-line overrides don't save.
- **No movement:** for every part type and parameter set (defaults, all-min,
  all-max):
  - High detail builds are finite;
  - bounds are within 2 cm of Normal;
  - sockets, strike points and collision shapes are identical.

  Reach, overlap warnings and parts list are identical for every starter kit.
- **Surfaces:** each surface class meets its §8.4 metal and roughness targets,
  and meshes with normal maps carry tangents.
- **Budgets:** every §8.7 number is a test, including the exact Normal counts.
- **Switching:** the doc, undo depth, selection and camera are unchanged after
  switching both ways.
- **Smoke:** the real app under Xvfb in High detail with every effect on, in
  floor and stage mode: no errors, a non-black frame, a screenshot saved.
- **Eyes:** close-up renders of the toms, snare, kick pedal, cymbal seat and
  hi-hat in both modes, shown to the user. The catalog and kit visual boards
  render in High detail.

## 10. Delivery order

1. Settings store, Settings menu, effect switches wired to the existing
   lighting. The detail switch rebuilds the kit, with no visual change yet.
   View's lighting item is removed.
2. Detail pipeline in the shared builders: segments, tangents, per-material
   merging, tiny-part handling. Budget and "Normal unchanged" tests.
3. Surface library: the §8.4 table and generated maps.
4. Reflections and surroundings, plus the four heavy effects.
5. Drums.
6. Cymbals and gong.
7. Stands, pedals, throne, racks, clamps.
8. Percussion, electronics, rug, stage deck and riser.
9. Close-up renders, README "Quality settings" section, exports checked.

## 11. Left to the builder

- How the detail level reaches the builders: an app-wide value read during
  `build`, without changing `build(params)`.
- How per-material merging is done, and how tiny parts are split out for
  no-shadow and fade-out.
- Exact segment counts and texture resolutions within the §8.7 budgets.
- Standard materials with texture maps, or custom shaders, per surface.
- How the reflection capture is told to refresh.
- Which effects the Compatibility renderer supports in Godot 4.8 (§8.2
  "builder verifies").
- Where real hardware varies (lug styles, hoop profiles, claw shapes), any
  believable common design.
- Screw threads are drawn with a bump texture rather than real geometry,
  wherever geometry would break the triangle budget.
- Whether the gong's cords and hooks belong to the gong or to its stand.

## 12. Calls Claude made that the user should check

- Settings sit in a new **Settings** menu on the top bar. Quality is
  remembered per computer, not saved in kit files.
- First launch starts on **Normal**.
- View's "High quality lighting" switch is replaced by the four default-on
  effect switches.
- **Live reflections** needs High detail; the other switches work in both
  modes.
- The four heavy effects start **off**.
- The **drummer figure** looks the same in both modes.
- **Badges are plain**, with no brand names.
- In **Normal**, metal on the stage still reflects the daytime sky, as it does
  today, because Normal is meant to stay unchanged. High detail fixes it.
