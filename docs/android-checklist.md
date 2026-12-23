# Android: checks on a real device

The app's Android build can't be run on the build machine (it has no Android
emulator), so these are checked by hand on a phone or tablet. Tick each one
off; "right" says what you should see. If something is wrong, note the device
and Android version.

## Install and start

- [ ] **It installs.** Opening `DrumkitConstructor-android-arm64.apk` from the
  Files app (after allowing installs from that source) installs
  **Drumkit Constructor**. Right: no "App not installed" message.
- [ ] **It opens.** The app starts on the rock kit within a few seconds.
  Right: the kit in 3D, the top bar, and on a phone the Parts, Edit, Kit,
  Tools, Room and Tips tabs.
- [ ] **Finger-sized.** Buttons, tabs and list rows are about as big as in
  other apps: easy to hit with a fingertip, never fiddly. Right: the text is
  the size of the phone's own settings text, not smaller.
- [ ] **The icon.** The launcher icon shows the whole drum, not cut off by the
  launcher's circle or rounded square.
- [ ] **The symbols show.** The top bar's ☰ (menu), ⚙ (settings) and ⚠
  (warnings) are drawn as symbols. Right: no empty boxes or question marks in
  their place.

## Touch and gestures

- [ ] **Tap to add.** Tapping a part in **Parts** adds it. Right: the new
  piece appears in the kit and is selected.
- [ ] **Hold and drag.** Holding a part for a moment, then dragging it into
  the 3D view, shows a see-through preview under the finger. Right: on a phone
  the panel slides away while dragging and comes back after; lifting the
  finger adds the part there; a red preview means it would go through
  something, and lifting then adds nothing and says why.
- [ ] **Swipe lists.** Swiping up and down in Parts, Edit and Kit scrolls them.
  Right: nothing is added or changed by a swipe, and a slider moves only when
  dragged sideways.
- [ ] **Select.** A tap on a piece selects it; a tap on empty floor clears.
  A long-press (half a second) on a second piece adds it to the selection.
- [ ] **Move.** Dragging a selected floor piece moves it; one Undo puts it
  back.
- [ ] **Buttons above the selection.** ⟲ and ⟳ turn it 15°, ⧉ copies it and
  🗑 deletes it. Right: the buttons sit just above the selected piece and never
  under the panel.
- [ ] **Camera.** One finger on empty space orbits, a pinch zooms, two fingers
  moving together pan. Right: smooth, and no piece gets selected or moved.
- [ ] **Measure.** **Tools → Measure**, then two taps, shows the distance.
- [ ] **Number keyboard.** Tapping a number field in **Edit** (a diameter)
  brings up the number keyboard. Right: the panel grows to full height so the
  field stays visible above the keyboard, and shrinks back when it closes.
  Typing 14.5 is taken; note whether the keyboard offers a comma instead.
- [ ] **Tablet keyboard.** On a tablet held sideways, tap the lowest field in
  **Kit** (or in **Edit** for a piece with many settings). Right: the list
  scrolls so the field sits above the keyboard while you type.
- [ ] **Colours.** A colour button in **Edit** opens a picker whose sliders
  and swatches can be used with a finger.

## Room

- [ ] **Walls button** (**Kit**). Tapping it puts a room round the kit; again
  takes it away. Right: the kit is unchanged both times.
- [ ] **Room tab.** With the walls on, **Room** shows the ringing, booms,
  loudness, verdict and tips. Right: it scrolls with a swipe, and **Show** and
  **Add** are easy to hit.
- [ ] **Walls fade.** Orbit so the camera passes behind the front wall. Right:
  the wall fades away smoothly on the phone's Mobile renderer, with no flicker,
  and the kit is never hidden.
- [ ] **Drag a panel.** Add a wall panel and drag it with a finger along the
  wall and up onto the ceiling. Right: it follows the finger, becomes a ceiling
  panel there, and one Undo puts it back.
- [ ] **No lag.** With the Room tab open, drag a panel or a size slider.
  Right: no lag.
- [ ] **Ceiling lights.** Walls on in a practice room. Right: the frame rate
  stays smooth with the two ceiling lights.

## Tips

- [ ] **Tips tab.** Set the ride to **Every bar** in the list on **Tips**,
  then drag its stand away. Right: the tab scrolls with a swipe, the list's
  choices and each tip's **Show** and **Fix** are easy to hit, and a tip about
  the ride appears.
- [ ] **No stall.** On the Metal double-kick kit with Tips open, drag a stand
  and let go. Right: the drag stays smooth, the effort reads "→ …" for a
  moment, then the Fix buttons appear without a hitch, and **Fix** applies at
  once.

## Back

- [ ] **Each press does the first that applies:** closes an open menu or
  dialog; cancels a drag or measuring; closes the panel; leaves the app.
  Right: leaving and opening again brings back the same kit.

## Turning the device

- [ ] **A phone held sideways** shows the tabs as a rail on the right and the
  panel sliding in from the right, not the tablet layout with the parts list
  on the left.
- [ ] **Rotating** between upright and sideways keeps the kit, the selection,
  the open tab, Undo and the camera. Right: on a phone the tabs move between
  the bottom bar and a rail on the right; a tablet held sideways shows the
  parts list on the left and Edit, Kit, Tools, Room and Tips on the right.

## Files

- [ ] **Save As** (☰) opens Android's file picker; saving there and choosing
  **Open** later reads the kit back. Right: the status shows the file's name,
  not a long `content://` address.
- [ ] **Save** after that writes to the same file without asking.
- [ ] **Downloads and Drive.** Save As into **Downloads**, then into Google
  Drive (if installed), and open each again. Right: both open the same kit,
  and no empty or extra file is left behind.
- [ ] **Screenshot** (Tools) and **Export parts list** (☰) save through the
  picker. Right: the PNG opens in the gallery or Files app, with the kit in
  the middle (not pushed up or aside by the open panel); the CSV opens in a
  spreadsheet app.
- [ ] **Copy** in the parts list puts it on the clipboard. Right: it pastes
  into a notes app.

## Background and autosave

- [ ] **Autosave.** Change the kit, switch to another app, then close
  Drumkit Constructor from the recent-apps screen and open it again. Right:
  the changed kit comes back.

## Screen edges

- [ ] **Notch and gesture bar.** In both orientations the top bar, tabs and
  panels stay clear of the camera cut-out, rounded corners and the gesture
  bar. Right: every button can be tapped; only the 3D view runs under them.

## Speed

- [ ] **Normal detail.** Orbiting and moving pieces feel smooth (about 30
  frames a second or better on a mid-range phone).
- [ ] **High detail** (⚙ → Quality → High). The toast "Building High detail…"
  shows while it switches; afterwards orbiting is still usable. Ambient
  occlusion, screen reflections and bounced light are listed as unavailable,
  with the reason.
- [ ] **Idle.** Left alone, the phone does not get warm: the app redraws only
  when something changes.
