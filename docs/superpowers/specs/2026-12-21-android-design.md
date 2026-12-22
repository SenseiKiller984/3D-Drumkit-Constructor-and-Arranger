# Android version — design

This is the third of three projects from the same request:

1. Drag and drop with a 3D preview (done).
2. New cymbals and drums, each with a Normal and a High detail model (done).
3. An Android version with every feature, laid out for both phones and tablets (this document).

The next request, after this one, is **room acoustics** (work out the acoustics
of any room from its length, width and height) and **arrangement tips** (advice
on where to put each piece for less effort, based on an importance setting the
user gives each piece: how often they play it). This design does not build
either one, but it leaves room for both (see "Room for what comes next").

## Intent

The user wants the app on Android phones and tablets, doing everything the
Windows and Linux versions do. In their words, "the dimensions should adjust to
the screen so everyone has the best experience". Dragging a part from the
catalog onto the floor, with the see-through preview that turns red when it
would overlap, is the main way to add parts with a finger.

People install it from an APK file. Google Play is not part of this project.
The app would be the same on Play, so it can be added later.

## Goals

- An installable Android APK, built by `tools/export.sh` into `build/dist/`
  next to the Windows and Linux zips.
- Every desktop feature works on Android:
  - build, select, move, mount, turn, duplicate, delete and lock pieces;
  - undo and redo;
  - floor or stage, riser and rug;
  - inches or centimetres, and free sizes;
  - the drummer and their reach;
  - warnings;
  - measuring;
  - mirroring;
  - the parts list and its export;
  - screenshots;
  - starter kits;
  - new, open, save, save as and autosave;
  - Settings ▸ Quality.
- The layout adapts to the screen: a phone layout (either way up) and a tablet
  layout. It switches live when the device is rotated, without losing the kit,
  the selection or the open panel.
- Every mouse and keyboard action has a touch gesture or an on-screen button.
- Buttons, fields and list rows are at least 48 dp tall/wide, scaled by the
  screen's pixel density.
- Kit files are the same on every system. A kit saved on a phone opens
  unchanged on a PC, and the other way round.
- Windows and Linux look and behave as they do today. A touchscreen laptop also
  gets the finger gestures in the 3D view.

## Non-goals

- Google Play: no store listing, app bundle or Play signing.
- iOS.
- Room acoustics and arrangement tips (the next project).
- Turning a part while dragging it in from the catalog (as on desktop).
- A two-finger twist to turn pieces. Turning uses buttons and the rotate ring
  (my call: a twist fights the pinch zoom).
- An "interface size" setting. Sizes follow the screen's density.
- Changes to the drums, cymbals or any model.

## Anti-goals

- **Windows or Linux changes.** Any change to the desktop app's look or behaviour:
  - the desktop layout, shortcuts and mouse controls stay as they are;
  - every existing test and the smoke run still pass;
  - the Normal mesh and material pins stay as they are.
- **Lost work.** Losing a kit when Android closes the app in the background.
- **Hidden controls.** Controls hidden under a notch, rounded corner or the
  system gesture bar.
- **Fiddly controls.** Controls too small to hit with a finger.
- **Updates that wipe data.** An app update that can only be installed by
  uninstalling first, which wipes the autosave and settings. This means a
  signing key that changes between builds.
- **A different kit on Android.** A kit that opens differently, or loses a
  piece, on Android.

## Approaches

The approach was agreed with the user when they approved the design.

1. **One app, adaptive layouts (chosen).** The same Godot project and code
   exports to Android. The interface picks a layout from the device (touch or
   mouse) and the window's size in density-independent pixels. The kit model,
   catalog, planning and 3D code are shared unchanged.
   - *Trade-off:* the interface code gains a layout switch and touch handling.
   - *Gain:* every feature and future feature (rooms, tips) works everywhere at once.
2. **A separate Android interface project** that shares the core code.
   - *Gain:* each interface stays simpler.
   - *Cost:* every feature has to be wired twice, and the two drift apart.
     Rejected because the user wants every feature "working just like on
     Windows or Linux".
3. **Desktop layout scaled down to the phone.**
   - *Gain:* least work.
   - *Cost:* unusable on a phone (the desktop needs at least 1280×720, and
     shortcuts need a keyboard). Rejected because it fails "best experience".

## The layouts

The interface is in one of three layouts:

- **Desktop:** today's layout. Used on Windows and Linux, always (a mouse
  computer). Nothing in it changes.
- **Tablet:** used on a touch device whose window is at least 900 dp wide and
  560 dp tall. In practice, a tablet held sideways.
- **Phone:** any other touch device or window. Phones either way up, and
  tablets held upright. Upright (taller than wide) it uses a bottom tab bar
  with a panel that slides up. Sideways it uses a tab rail on the right with a
  panel that slides in from the right.

The layout is chosen again on every window resize or rotation. Switching keeps:
the kit, the undo history, the selection, the camera, the open tab, and any
text being typed (or commits it first).

For testing on a desktop, command-line options force touch mode and a layout:
`--touch` and `--layout=phone|tablet|desktop`, plus Godot's own `--resolution`.

### Phone, upright

```
┌──────────────────────────────┐
│ ☰  ↶  ↷   View ▾   ⚙   ⚠ 2   │  top bar
│                              │
│                              │
│           3D view            │
│                              │
│      [⟲] [⟳] [⧉] [🗑]         │  actions for the selection
├──────────────────────────────┤
│ ═══  panel (Parts, Edit, …)  │  slides up; drag the handle
│                              │
├──────────────────────────────┤
│  Parts   Edit   Kit   Tools  │  tab bar
└──────────────────────────────┘
```

### Phone, sideways

```
┌─────────────────────────────────────────────┬──────┐
│ ☰  ↶  ↷   View ▾   ⚠ 2  │  panel slides in  │ Parts│
│                         │  from the right   │ Edit │
│         3D view         │                   │ Kit  │
│   [⟲] [⟳] [⧉] [🗑]       │                   │ Tools│
└─────────────────────────────────────────────┴──────┘
```

### Tablet

```
┌──────────────────────────────────────────────────────────┐
│ ☰   ↶  ↷    View ▾     ⚠ 2                               │
├────────────┬────────────────────────────┬────────────────┤
│ Parts      │                            │ Edit  Kit Tools│
│ (catalog)  │          3D view           │ (panel)        │
│            │   [⟲] [⟳] [⧉] [🗑]          │                │
└────────────┴────────────────────────────┴────────────────┘
```

On a tablet the Parts list and the right-hand panel are always open. Today's
desktop status bar becomes part of the Kit tab and the warning badge in the
top bar.

### What goes where (phone and tablet)

**Top bar**
- ☰ menu: New kit, Open…, Save, Save As… and Export parts list…. Starter
  kits stay in the Parts list, as on desktop.
- ⚙: Settings ▸ Quality, the same menu as on desktop.
- Undo and Redo.
- View: Drummer, Front, Side or Top.
- Warning badge: shows the count. Tapping it opens the warning list, and
  choosing a warning selects its piece, as the status bar does today.

**Parts tab:** today's catalog, with search and categories.

**Edit tab:** today's right panel for a selection:
- one piece: its settings, position or mount, Duplicate, Delete and Lock;
- several pieces: their count, Duplicate, Delete and Rotate ±15°;
- the warnings that name the selected piece.

With nothing selected it says "Tap a piece to edit it".

**Kit tab:**
- today's kit settings: name, free sizes, rug and so on;
- Floor or Stage, with the stage and riser settings;
- inches or centimetres;
- Drummer (with height) and Reach;
- the piece count, footprint and warning list from today's status bar.

**Tools tab:**
- Measure;
- Mirror kit;
- Parts list;
- Screenshot.

**The panel on a phone**
- It has three heights: closed, half (about 45% of the screen) and full (up to
  the top bar).
- Tapping a tab opens it, and tapping the open tab again closes it.
- The handle drags it between heights.
- Sideways, the panel is 360 dp wide and has two states, open and closed.

**Messages:** toasts and activity messages (such as "Building High detail…")
show as toasts, as today.

## Touch in the 3D view

The 3D view handles touches itself. Godot's mouse events made from touches are
ignored in the 3D view, so nothing happens twice. Panels, lists, sliders and
buttons keep working through Godot's normal touch handling.

| Desktop | Touch |
|---|---|
| Left-drag on empty space: orbit | One finger drag on empty space: orbit |
| Wheel: zoom | Two-finger pinch: zoom |
| Right/middle drag: pan | Two fingers moving together: pan |
| Click a piece: select it; click empty: clear | Tap: the same |
| Drag a selected piece: move it, or show mount markers and drop on one | One finger drag on a selected piece: the same |
| Shift+click: add to/remove from selection | Long-press a piece (0.5 s): the same |
| Shift+drag on empty space: box select | Long-press empty space, then drag: box select |
| Drag the rotate ring | The same; the ring is easier to hit with a finger |
| Q / E: turn 15° | ⟲ / ⟳ buttons above the selection |
| Ctrl+D / Delete | ⧉ / 🗑 buttons above the selection |
| Ctrl+Z / Ctrl+Shift+Z | ↶ / ↷ in the top bar |
| 1–4: views | View menu in the top bar |
| Esc: cancel a drag or measuring | Android Back |
| Measure: click two points | Tap two points |
| Hover highlight | None (no hover with a finger) |

**Picking with a finger.** Tapping is more generous than a mouse. If nothing is
exactly under the finger, the nearest piece, socket marker or ring within
about 24 dp of the touch counts.

**The selection's buttons** (⟲ ⟳ ⧉ 🗑)
- They float just above the selection's screen position. If the selection is
  off screen, they sit at the bottom of the 3D view.
- They show only in the phone and tablet layouts, and are never covered by the
  panel.
- With several pieces selected, ⟲ ⟳ turn them together, as Rotate ±15° does.

**Adding a part from the catalog**
- Press and hold a part in the Parts list. A drag starts once the finger moves.
  A quick swipe scrolls the list, as usual.
- On a phone the panel slides out of the way so the whole view is free, and
  the see-through preview follows the finger: red if it would overlap, or on
  the mount it would snap to.
- Lifting the finger over the view adds the part. Lifting it back over the
  panel or tab bar, or pressing Back, adds nothing.
- The panel comes back at the height it had (my call: handy for adding several
  parts in a row).
- A quick tap on a part adds it at the nearest clear spot, as a click does now.

**Touchscreen laptops** (desktop layout)
- The same gestures work in the 3D view: orbit, pinch, pan, tap, drag and long-press.
- The selection's buttons do not appear; the keyboard and the panel cover them.

## Android behaviour

**Back button or gesture.** Each press does the first of these that applies:
1. closes an open menu or dialog;
2. cancels a drag, box select or measuring in progress;
3. closes the panel (phone layout);
4. leaves the app. The autosave already has the kit.

**Going to the background.** The app autosaves at once when it is paused, and
the autosaved kit comes back on the next start, as on desktop.

**Rotation.** Both orientations are allowed, and the layout follows.

**Safe area.** Bars and panels stay inside the display's safe area, clear of
notches, rounded corners and the gesture bar. The 3D view may run under them.

**On-screen keyboard**
- Text fields (such as the kit name) use the text keyboard. Number fields use
  the number keyboard.
- The panel scrolls the field being edited into view above the keyboard.

**Files**
- Open, Save As, Export parts list and Screenshot use Android's own file
  picker, through Godot's native file dialog. On Android (Godot 4.6 and later)
  it returns a URI that `FileAccess` can read and write.
- Save keeps writing to the file last picked.
- Screenshots are encoded to PNG in memory and written with `FileAccess`,
  because `Image.save_png` cannot write to a URI.
- Desktop file dialogs are unchanged.

**Clipboard.** The parts list's "Copy" uses the Android clipboard.

**Hardware keyboard and mouse** (tablets with a keyboard, Chromebooks): the
desktop shortcuts and mouse controls still work.

## Quality on Android

- **Renderer.** Android uses Godot's Mobile renderer, or Compatibility on
  devices without Vulkan. It cannot do ambient occlusion, screen reflections or
  bounced light.
- **Effect switches.** `QualityRules` already turns these off and gives a
  reason in Settings ▸ Quality, so they show as unavailable with that reason.
- **Detail level.** The default is Normal. High is available.
- **High's 3-second switch** is a desktop promise. On a phone, switching shows
  "Building High detail…" while it works, and there is no time limit.
- **Frame rate.** The app renders only when something changes or moves (it
  does not redraw an idle scene every frame), to save battery and heat.
  - *Builder check:* confirm how the 3D view redraws today. Keep the desktop
    behaviour if it already works like this.

## Building the APK

- **Export preset.** An Android preset in `export_presets.cfg`:
  - package name `com.drumkitconstructor.app` (my call);
  - app name "Drumkit Constructor", with the existing icon;
  - arm64-v8a only;
  - sensor orientation;
  - no permissions: file access goes through the system picker, so none are
    needed.
- **Export script.** `tools/export.sh` also exports
  `build/dist/DrumkitConstructor-android-arm64.apk`.
  - It needs the Android SDK build-tools and the Godot 4.8 Android export
    templates. It explains what is missing if they are not installed.
  - A helper script (`tools/android-setup.sh`) installs both into the user's
    home folder.
- **Signing.** The APK is signed with a release key.
  - The key's path and passwords come from environment variables:
    `DRUMKIT_KEYSTORE`, `DRUMKIT_KEYSTORE_USER`, `DRUMKIT_KEYSTORE_PASS`.
  - Without them, the script makes a throwaway key and warns that phones with
    an earlier build must uninstall it first.
  - The key is never committed.
  - For this project, a key is made once and handed to the user to keep, so
    later builds can be installed over earlier ones. Android refuses an update
    signed with a different key. Uninstalling to get round that would wipe the
    autosave and settings. Kits saved through the file picker are kept.
- **Version.** Each build sets `version/code` higher than the last, from the
  git commit count (my call).

## Room for what comes next

- **Room and Tips tabs.** They become new tabs on phones (bottom bar or rail)
  and on tablets (the right-hand panel). The tab bar is built from a list, and
  a phone's tab bar must fit six tabs at 360 dp wide (60 dp each).
- **The importance setting** is a per-piece value. It belongs in the Edit tab
  with the piece's other settings, and in the kit file next to the piece. The
  next project will add a kit file version for it.
- **Room size.** A room's length, width and height don't exist yet; today the
  kit has only floor or stage. The next project adds them to the Kit tab. This
  project does not change the kit file.

## Checking it

**Automated (on this machine)**
- Unit tests for:
  - choosing the layout from touch, size and density;
  - the touch gesture recogniser, fed made-up touch events: tap, long-press,
    one-finger drag, pinch, two-finger pan, and a second finger joining or
    leaving mid-drag;
  - finger picking within a radius;
  - the order of Back-button actions;
  - panel heights;
  - the Android quality defaults;
  - file writes through `FileAccess`, screenshots included.
- **Smoke runs.** The smoke run runs in each layout:
  - phone upright (412×915 dp);
  - phone sideways (915×412);
  - tablet upright (800×1280);
  - tablet sideways (1280×800).
  - In each one it drives a catalog drag with made-up touches, selects, turns,
    duplicates, deletes, measures, mirrors and saves.
- **Desktop.** All existing tests and the desktop smoke run pass unchanged.
- **Export.** It produces an APK that `apksigner verify` accepts and that holds
  the arm64 library and the game data.
- **Pictures.** Screenshots of each layout go to the user.

**On the user's phone or tablet.** This machine can't run Android (it has no
emulator support), so these are checked on the device, from a short checklist
handed over with the APK:
- it installs and opens;
- touch and gestures;
- Back;
- rotating;
- the file picker for opening, saving and screenshots;
- autosave after the app has been in the background;
- notch and gesture-bar clearance;
- frame rate in Normal and High.

## Left to the builder

- Exact sizes, colours and animation of the bars, tabs and panels, within the
  existing UI theme.
- How a part is drawn while it is dragged from the list (the existing drag
  preview is reused).
- Icons or short labels for the selection's buttons.
- How long-press feedback looks.
- How the rotate ring and markers get bigger or easier to hit on touch.
- How the layouts share code with the desktop panels. Reuse the existing panel
  classes rather than writing new copies.
