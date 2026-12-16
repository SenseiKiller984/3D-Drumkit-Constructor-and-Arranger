# Drag and drop with a 3D preview — design

Date: 2026-12-16. Short design: a focused change to one existing feature.

This is the first of three projects from the same request, done in this order:

1. Drag and drop with a 3D preview (this document), on Windows, Linux and later Android.
2. New cymbals and drums, each with a Normal and a High detail model.
3. An Android version with every feature, laid out for both phones and tablets.

## Intent

You can already drag a part from the catalog into the 3D view, but while
dragging you only see the part's name under the pointer, and a part dropped
where something is in the way gets moved aside to the nearest clear spot. You
can't see where it will end up until you let go. The user wants a
see-through 3D copy of the part to follow the pointer, so they know where it
will go before they drop it, and it should turn red when it would overlap
something. On Android, dragging from the catalog will be the main way to add
parts, so this has to work well with a finger too.

## Goals

- While a catalog part is dragged over the 3D view, a see-through copy of
  exactly what the drop would add follows the pointer, standing on the floor
  (or the stage deck). A part that needs a stand comes with its usual stand
  (a cymbal arrives on a boom stand, a snare on a snare stand), just as
  clicking the catalog entry adds it today.
- Over a piece that can hold the part, the preview snaps onto that piece the
  way a drop there would mount it (a tom onto the bass drum's mount, a cymbal
  onto a rack through a clamp and arm), and that piece is highlighted.
- The preview is pale when the spot is clear and red when it would go
  through anything already in the kit.
- Dropping puts the part exactly where the preview was: one undo step, and
  the new part is selected.
- Dropping while the preview is red adds nothing. A short message says what
  is in the way, in the same words as when a moved piece runs into
  something ("Crash cymbal 18 in would go through Rack tom 12 in.").
- Leaving the 3D view hides the preview, and dropping anywhere else adds
  nothing. Pressing Esc cancels the drag.
- Works the same on Windows and Linux now, and is built so a finger drag on
  Android can use it unchanged later.

## Non-goals

- Turning the part while dragging; it can be turned after dropping, as now.
- Dragging pieces that are already in the kit: that already works and stays
  as it is.
- Clicking a catalog entry still adds the part as it does today, moved aside
  to the nearest clear spot if needed.

## Anti-goals

- The kit must not change until the drop: no undo steps, autosaves, parts
  list or warning changes while dragging.
- The preview must not stutter while dragging, even on the biggest starter
  kit.
- The preview must never disagree with the drop: if it's pale, the drop
  succeeds in that exact spot; if it's red, the drop adds nothing.

## Constraints

- Godot 4.8 and the app's existing code: the catalog's drag, the add
  planner that decides stands and mounts, and the overlap checker that
  already stops pieces going through each other.
- The overlap check costs about 5–25 ms on the largest starter kit, so it can
  run as the pointer moves.

## Approaches

- **A. Preview from the real model (picked by the user).** When the drag
  enters the 3D view, build the part and its stand with the same models the
  kit uses, give every surface one see-through material, and move it with
  the pointer. Each position is checked with the existing overlap checker
  against a trial copy of the kit. It shows the actual part, and the kit
  stays untouched until the drop. A big piece takes a moment to build the
  first time it's dragged.
- **B. Outline preview.** Draw only the simplified boxes and cylinders the
  overlap checker uses. Cheaper, but you'd see grey blocks instead of the
  drum, which doesn't give the clear idea of the spot that was asked for.
- **C. Add the real piece while dragging.** Add the part to the kit as a
  see-through piece, and remove it if the drag is cancelled. It reuses the
  most code, but every hover would touch the undo history, autosave and the
  parts list.

## Decisions

- Approach A (the user's pick).
- My call: the preview is built at Normal detail even when High detail is on.
  It builds faster, and Normal is the shape the overlap checker uses anyway.
  It casts no shadow.
- My call: pale means white at about 40% opacity. Red means red at about 45%
  opacity.
- My call: the part's name stays next to the pointer as it does today, so
  it's clear what is being dragged, even over the catalog.
- My call: when a part could go onto a bass drum in two ways (shell mount or
  hoop clamp), the preview shows the first way. Dropping asks which way, as
  adding does today. If the second way is picked and that spot is taken,
  the drop is refused with the usual message.
- My call: a drop that would be red is refused rather than moved aside,
  because the preview has to match the result.

## Left to the builder

- How the preview's trial copy of the kit is shared with the drop, so the
  preview and the drop can never disagree (one function both use is the
  obvious way).
- Caching built previews per part type and part of a plan, so a drag doesn't
  rebuild the model on every pointer move.
- Tests: the preview matches the drop for floor parts, parts with a stand,
  and parts that snap onto a hovered piece; it is red exactly when the
  drop is refused; the kit, undo history and autosave don't change during a
  drag; Esc and leaving the view add nothing. The smoke run drags a part in
  and drops it.
