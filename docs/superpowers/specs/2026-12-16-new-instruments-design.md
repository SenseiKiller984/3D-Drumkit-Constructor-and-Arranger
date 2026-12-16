# New cymbals and drums — design

Date: 2026-12-16. Full design: a project, built in four batches.

This is the second of three projects from the same request, done in this order:

1. Drag and drop with a 3D preview (done, on the branch).
2. New cymbals and drums, each with a Normal and a High detail model (this document).
3. An Android version with every feature, laid out for both phones and tablets.

## Intent

The user handed over a list of instruments the app is missing: cymbal types,
specialty kit toms and snares, marching percussion and stick-played world
drums. They want every one of them in the catalog, true to scale, each with a
Normal and a High detail model, so any real setup a drummer might build can
be planned in the app. In High detail, cymbal holes must be real holes you
can see through, not the dark spots painted on today.

Some of the list is already in the app, but hard to find: crash, ride, flat
ride, crash/ride, china, splash, swish, bell and effect cymbals are all one
catalog entry called "Cymbal" with a Type setting, and rivets and holes are
switches on it. The list calls them "missing as a standalone file" for that
reason. Concert toms exist only as a rack tom setting ("single-headed"), and
rack toms stop at 5 in deep, so pancake toms can't be made.

## Goals

- Every instrument on the list has its own catalog entry under its own name
  (or is a clearly named setting of one, where the list groups variants of
  one instrument), and search finds it by its usual names.
- Every new piece is true to scale, with the sizes real instruments come in,
  and reads as the real instrument at a glance: taiko tacks, rope tension
  with leather tugs, talking drum cords, high-tension hoops, cut-away tenor
  shells.
- Every new piece has a Normal and a High detail model. High adds detail the
  way the High detail project did for today's parts; Normal stays light.
- Cymbal holes are real in High detail: you see through them, light passes
  through them (their shadow has holes), and a big hole shows the metal's
  edge. Normal keeps painted dark spots.
- Every new piece works with everything the app already does: click or drag
  from the catalog with the 3D preview, mounting on the right stands and
  arms, the overlap guard, the reach warnings, measurements, the parts list,
  mirroring for left-handed kits, undo, saving and loading.
- Kits saved before this change open unchanged: a cymbal saved as "Cymbal"
  with Type crash opens as a Crash cymbal of the same size, weight and finish.

## Non-goals

- Sound of any kind.
- Marching drums worn on a harness or carrier by the drummer figure: in a
  kit, marching and hand-held drums stand on stands.
- Playing technique (a cuíca's inner stick moving, a talking drum squeezed).
- Full chromatic crotale sets on a frame: crotales come singly or stacked on
  a cymbal post, the way they're used on a kit.
- New starter kits.
- Android (project 3).

## Anti-goals

- A saved kit fails to open, loses a piece, or a piece moves.
- Today's parts look different or get slower in Normal detail (the starter
  kits' Normal mesh, triangle and material counts are pinned by tests and
  stay as they are).
- Switching a starter kit to High takes longer than the 3 seconds agreed in
  the High detail project.
- A new instrument that is a generic drum with a different name.

## Constraints

- Godot 4.8, GDScript; every part is drawn by code, like today's parts.
- One builder per part type draws both detail levels, reading the detail
  level while building. What places a piece (sockets, strike points, mount
  offsets, picking and overlap shapes) must not depend on the detail level.
- A High model's bounds stay within 2 cm of its Normal model's.
- Rebuilding one High piece stays within 50 ms at its defaults, its smallest
  and its largest sizes (the existing budget test runs over every catalog
  entry).
- The existing conformance tests run over every catalog entry and must pass
  for the new ones: finite builds, sockets, strike points and shapes, mirror
  rules, labels, holders.
- Full unit suite and the smoke run pass after each batch.

## Approaches

- **A. Each instrument drawn by its own code at true size, like today's
  parts (picked).** One builder per instrument, with sizes as settings and
  extra detail in High. Fits everything the app already does (sizes,
  mirroring, overlap shapes from models, the High pipeline and budgets).
- **B. Imported 3D models.** Needs modelled or licensed assets this project
  doesn't have, wouldn't follow the size settings, and would need its own
  Normal/High versions. Rejected.
- **C. One generic configurable drum.** Cheap, but can't show what makes
  each instrument itself (tacks, ropes, cords, cut-away shells). Rejected:
  it's the anti-goal.

The user approved approach A and the design summary in conversation.

## What gets built

Sizes are in inches unless marked; "range" is what the size settings allow,
"default" is what a new piece starts at. Where it says "on a snare stand" or
"on a tom post", the piece mounts the same way today's snare or frame drum
does, and its default stand comes along when added on its own.

### Batch 1 — Cymbals

The "Cymbal" entry is replaced by one entry per type. Each keeps today's
settings (size, weight, finish, mounted upside down) and gets the extras
listed below. All mount on a cymbal post and arrive on a boom stand.

| Entry | Subcategory | Range (default) | Notes |
|---|---|---|---|
| Crash | Crashes & splashes | 8–24 (18) | |
| Splash | Crashes & splashes | 4–14 (10) | |
| Crash/ride | Crashes & splashes | 16–24 (20) | |
| Ride | Rides | 16–26 (20) | Type: standard, flat, mega-bell. Mega-bell: bell about 40% of the diameter and taller. "Sizzle" in the description: a ride with rivets. |
| China | Chinas & effects | 6–26 (18) | |
| Pang | Chinas & effects | 12–22 (18) | China-like: a gentler, narrower upturned edge and a rounder bell. |
| Swish | Chinas & effects | 14–24 (20) | Rivets on by default. |
| Effect cymbal | Chinas & effects | 6–22 (16) | Today's "effect" shape. Holes default to Trash. Description names O-Zone, trash and perforated. |
| Bell | Bells & chimes | 4–12 (8) | Type: bell, Zil-Bel (thick, unlathed, bell over most of the disc), ice bell (small lip). |
| Cup chimes | Bells & chimes | largest 2.5–7 (6) | 1–5 nested bells on one threaded rod, each about 0.75 in smaller than the one below. |
| Crotales | Bells & chimes | largest 3.5–6 (5) | 1–4 thick discs with a raised centre boss, stacked on one rod, each 0.5 in smaller above. |
| Spiral stacker | Stacks | spiral 10 or 12 | A spiral-cut cymbal lying on top of a cymbal of the same size or bigger (china, crash or splash, its own size setting), on one post. The spiral sags in a shallow helix over the cymbal under it. |
| Clash cymbals | Hand cymbals | 14–22 (18) | A matched pair with leather straps and pads, standing upright in a padded cradle on its own floor stand (cradle 70–100 cm high). Floor piece. |

Extras (in the "Extras" group). The single cymbals are Crash, Splash,
Crash/ride, Ride, China, Pang, Swish, Effect cymbal and Bell; every one of
them has Holes and Rivets, so nothing a saved kit had switched on is lost:

- **Holes**: none, O-Zone, trash, perforated. O-Zone follows Sabian's: 1.5 in
  holes in a ring on the bow, 6 of them on cymbals under 17 in and 8 from
  17 in up. Trash: holes of three or four sizes scattered over the bow, in a
  fixed layout (the same cymbal always looks the same). Perforated: rings of
  small holes across the bow.
- **Low volume**: the whole cymbal, bell included, covered in small holes,
  with a matte grey finish. On Crash, Splash, Crash/ride, Ride, China and on
  Hi-hat cymbals.
- **Rivets (sizzle)**: as today, on every single cymbal.
- **Jingles**: 3–6 pairs of tambourine jingles on pins through the bow near
  the edge. On the single cymbals, and as a jingle ring on the top hi-hat
  cymbal's clutch.
- **Chain sizzler**: a ball chain hung from the top of the post, draped over
  the bow. On the single cymbals.

Normal detail: holes and low-volume perforation are painted (today's dark
spots; low volume a dotted surface), jingles, chain and rivets drawn simply.
High detail: holes and perforation are real (see Goals); how they are made
(cut geometry, a see-through mask, or both) is the builder's call, within
the 50 ms rebuild and the 3-second switch.

Electronics gets two pads next to the cymbal pad (subcategory Pads):

- **Ride pad**: 13–20 (18), with a raised bell zone and an edge zone, on a
  cymbal post.
- **Hi-hat pad**: 12–14 (12), a top pad and a motion-sensor bottom unit, on
  a hi-hat stand's seat.

Saved kits: the kit file format moves to version 2. Opening a version 1 kit
turns every "Cymbal" into the entry for its Type (flat ride becomes Ride with
type flat; bell becomes Bell; effect becomes Effect cymbal with holes none),
keeping size, weight, finish, rivets and upside down. A size outside the new
entry's range is brought into range, and the load note says so, except in
a kit saved in free mode, where sizes past the ranges are kept and marked as
they are today. Holes switched on become O-Zone holes: today's five painted
spots match no real cymbal, so such a cymbal changes from five spots to the
O-Zone's six or eight (my call; nothing else about an upgraded cymbal
changes). The starter kits switch to the new entries and look
exactly as before.

### Batch 2 — Kit toms, snares and specials

- **Pancake toms**: rack toms go down to 2 in deep (range 2–16). The bracket
  and arm fit a shallow shell. The description mentions pancake toms.
- **Concert floor toms**: floor toms get "Single-headed (concert tom)".
- **Cocktail drum** (Drums ▸ Specialty): a tall drum 12–16 (14) across and
  18–28 (22) tall on three short legs, top head 65–90 cm (75 cm) off the
  floor, played standing. Snare wires under the top head (switch, on by
  default). A built-in pedal with an upward beater strikes the bottom head
  from below. Optional cymbal holder on the shell that gives a cymbal post.
  Strike points: top head (hand), pedal (foot). Floor piece.
- **Sub-kick** (Drums ▸ Specialty): 16–22 (20) across, 6–8 (7) deep, a
  speaker grille on the face toward the kick and a drum head on the other,
  in a cradle on its own low stand (centre 20–45 cm, 30). Floor piece; it is
  placed in front of the kick by the user, and the overlap guard keeps it off
  the kick.
- **Side snare** (Drums ▸ Snares): 8–14 (10) across, 3–6 (5) deep, drawn
  like a snare. The parts list names it by size: sopranino (10 or less
  across), popcorn (11–12), piccolo (13–14). On its own snare stand when
  added on its own; dropped on a stand or rack tube it goes on a clamp and a
  side snare holder.
- **Side snare holder** (Hardware ▸ Clamps & arms): a short arm with a
  tilting snare basket, on a multi-clamp. Only the side snare goes on a clamp
  and holder by itself, when added or dropped with a stand or rack tube as
  its target, the way a cowbell gets a percussion arm. Every other piece that
  sits in a snare basket behaves as today (a snare drum or darbuka brings its
  own snare stand, a mesh pad or multi-pad gets a tom arm). A holder put on a
  clamp by hand takes any of them in its basket.

### Batch 3 — Marching

Drums ▸ Marching. All are floor pieces with their own stand, except the
snare.

- **Tenors**: Set: quads (10, 12, 13, 14), small quints (6, 8, 10, 12, 13),
  large quints (6, 10, 12, 13, 14), sextets (6, 6, 10, 12, 13, 14).
  Single-headed cut-away shells about 10–11 deep (the 6s shallower), on a
  frame arranged in the usual drumline layout (builder checks a maker's
  layout drawing), on a tenor stand with head height 75–100 cm (85).
  Strike point on every head. Mirroring swaps the layout for left-handed.
- **Marching snare**: 13–14 (14) across, 9–12 (12) deep, high-tension: tall
  reinforced hoops, separate tube lugs top and bottom, a cable snare unit
  underneath, white Kevlar-look head by default. On a snare stand.
- **Marching bass**: 14–32 (22) across, 12–16 (14) deep, heads facing left
  and right, on a cradle stand with its centre 70–100 cm (85) up. Strike
  points on both heads.

### Batch 4 — World drums

Drums ▸ World drums.

| Entry | Range (default) | How it's held | What makes it read as itself |
|---|---|---|---|
| Nagado-daiko | head 12–36 (18), length about 1.15× head | Own stand: slanted (naname) or low flat (beta). Floor piece. | Bulging one-piece barrel, heads tacked with rows of tacks, two iron ring handles. |
| Shime-daiko | head 12–16 (14), body 5–7 deep | Own low angled stand. Floor piece. | Heads wider than the body, laced together with rope (or bolts: a Tension setting). |
| Okedo-daiko | head 14–30 (20), length 16–36 (24) | Own slanted stand. Floor piece. | Staved body with hoops, heads wider than the body, rope tension. |
| Surdo | 14–24 (18) across, 16–24 (20) deep | Three floor legs like a floor tom, head height setting. Floor piece. | Deep double-headed drum, metal or wood shell, tall hoops. |
| Repinique | 10–12 (12) across, 10–14 (12) deep | Snare stand. | Tall metal shell, high-tension hoops, many lugs. |
| Caixa | 12–14 (14) across, 4–8 (6) deep | Snare stand. | Snare wires across the top of the batter head (switch: top or bottom). |
| Bodhrán | 14–20 (18) across, 3.5–5.5 (4.5) deep | Tom post, like the frame drum. | Goatskin head, wooden rim, optional cross-bar inside. |
| Talking drum | heads 4–8, length 9–16; Type tama (5 × 10) or dondo (7 × 15) | Cradle on a percussion post, heads facing sideways. | Hourglass body, heads laced to each other with many leather cords. |
| Cuíca | head 6–10 (8), body 9–12 (10) deep | Cradle on a percussion post, head toward the drummer. | Metal body, single head, thin stick inside from the head's centre. |
| Tabor | 12–18 (14) across, 8–16 (12) deep | Snare stand. | Rope-tension field drum: wooden hoops, rope zig-zag with leather tugs, gut snares on the bottom head. |

## Decided in conversation

- All instruments on the list, all four groups.
- Every one in Normal and High detail.
- High detail cymbal holes are real cut-outs; Normal keeps painted spots
  (my call, stated to the user and approved with the design).
- Approach A; separate catalog entries for the cymbal types; marching and
  hand-held drums on stands; four batches in the order above.

## Calls made while writing this up

- Catalog subcategories for the new entries, as in the tables above.
- Holes and Rivets on every single cymbal, so a saved kit never loses a
  setting; an upgraded cymbal with holes gets the real O-Zone's 6 or 8
  holes instead of today's 5 spots.
- Free-mode kits keep sizes past the new ranges, as free mode does today.
- Only the side snare clamps onto a stand by itself; every piece that
  exists today is added exactly as before.
- The spiral stacker lies on another cymbal, as the real one does (sold in
  10 and 12 in, it rests on a cymbal of the same size or bigger).
- Clash cymbals stand in a padded cradle; the marching snare sits on an
  ordinary snare stand; tenors, marching bass and taiko come with their own
  stands.

## Left to the builder

- How real holes are made in High (cut geometry, see-through mask, both),
  within the budgets.
- Exact proportions within the ranges above, checked against real
  instruments (bell sizes, hoop heights, tack counts, cord counts).
- Shell finishes and head options: reuse today's finish and head settings
  where the instrument has them.
- How the parts list names each piece, following today's style.
- Test shape: the existing conformance, budget and High-vs-Normal tests
  cover every new entry automatically; each batch adds tests for its own
  sizes, mounts and features (a hole you can see through in High, a saved
  version 1 kit opening as before, a side snare clamping onto a stand).
- One plan per batch; each batch is reviewed, tested and pushed before the
  next starts, and the user gets pictures of the new pieces in Normal and
  High after each batch.
