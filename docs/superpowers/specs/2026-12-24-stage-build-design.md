# The stage build: design

This is the second of three projects from one request. The first, Mic up the kit, has landed. The third, the sound system, comes after this one; it is noted at the end.

## Intent

The user's first message asked for "stage tools and props like (stairs, tiles, metal bars and stabilizers, reflectors and lighting control console, light bars …)". Their second message said reflectors are "spotlights (white or colored/RGB)", and listed what a real stage is built from:

- **Heavy-duty modular decks**, 4 × 8 ft or 2 × 1 m: extruded aluminium frames, 18–21 mm Baltic birch plywood, a phenolic "hexa" top; **weatherproof surfaces**; a **load rating** of about 750 kg/m².
- **Aluminium box truss** and **chain hoists**.
- A **roof canopy**, and **scrim and mesh walls**.
- **Loading ramps and a dock**.
- **PA wings**.

Today the stage is one plain box sized with three sliders, with black cloth sides, an optional drum riser and three spotlights that can't be moved. With the walls on, it stands in a hall that grows to fit; the Room tab works out how the kit sounds there.

The person using this is a drummer, or the crew around them, planning a real show. They want to see the whole stage built round the kit, true to scale, the way a crew would put it up: what it's made of, that everything fits, what to rent or buy, and how the kit will look under the lights. The roof, the mesh walls and the weatherproof tops are what an outdoor festival stage has, so the stage can now stand outdoors as well as in the hall.

## What the user decided

- **Outdoor and indoor.** A new **Outdoor stage** setting beside Practice room and Stage, with the sound worked out outdoors too. The indoor stage in the hall stays, and all the stage gear works on both.
- **Two ways to build the stage, and the user picks:** **Built for you** (sized with the sliders, the app lays out the decks) or **Deck by deck** (a custom shape, placing each deck).
- **Decks are pieces**, like drums (see Approaches).
- **The lighting console runs the lights**: each light has a colour, brightness and aim, and the console stores looks you switch between, shown lit in 3D.
- **One aim per light.** Each light is aimed once, as these lights are when the rig goes up, and keeps that aim in every look. A look sets colour and brightness only.
- **The load check covers truss and hoists**, not the decks.
- They confirmed the stage parts as proposed: the deck sets, tops, heights, stairs, ramp and dock, PA wings, truss, hoists, towers, canopy and scrim, the switches of Built for you, and building it in two parts.

## My calls

Each of these is marked *My call* where it comes up below. The user saw and agreed to most of them as proposals in the conversation; the rest are new here.

- **Outdoors:** a grass field under the sky; a **Day / Night** choice that starts at Night; how far back the crowd reaches is a setting. There are no walls to switch off, so the sound is always worked out.
- **The roof canopy is outdoor-only**, because the hall has its own roof.
- **A deck set is chosen once per kit**: metric (2 × 1 m) or imperial (4 × 8 ft), starting from the kit's units. Switching cm and inches afterwards only changes how sizes are shown; it never re-lays the stage. Both sets are in the catalog either way.
- **Sizes snap to the deck set's grid**: 1 m for metric and 4 ft for imperial, for the stage and the riser alike, so every size tiles without cutting. (A 0.5 m or 2 ft grid leaves sizes such as 7.5 × 5.5 m that no set of these decks can cover.)
- **The drum riser goes with the kit**, as today: one riser for every setting, mirrored with the kit. On a stage it's built from decks; in the practice room it stays a plain box.
- **Built for you and Deck by deck each keep their own layout.** Deck by deck starts from the Built-for-you stage the first time, and after that brings back your own layout. "Start again from the sliders" replaces it with the current Built-for-you stage, in one undo step.
- **Indoors, hoists hang at the hall's ceiling height** whether the walls show or not. Turning the walls on or off never moves the rig.
- **Outdoors, the crowd isn't drawn**, as indoors, and Empty / Half / Full is hidden: in open air the crowd's density doesn't change the level.
- **Lighting cables are worked out by the app**, in chains along each truss or stand, as mic cables follow their plugs. Lights have no patch setting.
- **Stage height 0.2–2.0 m** (today 1.5 m at most).
- **Each setting keeps its own stage**: the decks, truss, lights, canopy and lighting console stay with the indoor stage or the outdoor stage when you switch, the way each setting keeps its own room today. The kit, its mics and the mixing console come with you.
- **Mirror flips the kit and its riser**, as today; the stage and its gear stay where they are.
- **The Stage section of the catalog shows only on the two stage settings**, as the Room section shows only with the walls on.
- **Indoors, stage gear doesn't change how the hall sounds**, except the stage's top, as today.
- **The deck load rating is shown, not checked.** Truss, tower and hoist loads are estimates from standard load tables.
- **Lighting cables are drawn and counted; power cables aren't.**
- **A look fades in over 1 s** unless its own fade time says otherwise.
- **Lights:** PAR can (white), LED PAR (RGB), profile spot (white), LED light bar (RGB cells), and a light stand with a T-bar.
- **No brand or model names and no logos**, on pieces or on the scrim.
- **Kit file version 5.**

## Goals

- **An Outdoor stage setting**: sky, ground, day or night, and its sound worked out.
- **The stage built from real decks**, either laid out for you from the sliders or placed deck by deck in any shape, on both stage settings.
- **Getting on and off**: stairs, a loading ramp and a loading dock.
- **PA wings** beside the stage, ready for project 3's speakers.
- **Truss, towers, chain hoists, a roof canopy and scrim**.
- **Lights run by a lighting console**: colours, brightness, aim and looks, with a Lights page and a "Light the stage" button.
- **A load check** on truss spans, towers and hoists.
- **Everywhere**: desktop (Windows, Linux) and Android phones and tablets, in Normal and High detail.
- **Built in two parts**, each working on its own when it lands (see Building it in two parts).

## Non-goals

- Speakers, amps, monitors and the rest of the sound system (project 3). PA wings are built empty, ready for them.
- LED video walls, moving-head lights, hazers, lasers, strobes and effects.
- Light shows timed to music: chases, cue timing, effects running by themselves. A look is a still picture; switching looks fades.
- Lights that re-aim between looks. Aim is set once per light, as the user decided.
- Power: generators, distros and power cables.
- Wind, rain and weather loads; checking the decks' load; structural engineering. The app is a planner, not a rigger's sign-off.
- Crowd barriers, tents, the front-of-house tent and other site gear.
- Light beams through haze. Lights light the pieces they hit; there is no visible beam in the air.

## Anti-goals

These would make it a failure even if it technically works.

- A stage that isn't true to scale: decks, legs, truss, stairs or lights at made-up sizes.
- Stage structure that makes the app slow: a big stage or a full lighting rig that makes the kit take longer than 3 s to switch, makes dragging a drum stutter, or makes the 3D view jerky.
- A custom deck layout lost without undo: switching to Built for you, changing a slider or switching settings must never throw away the user's deck-by-deck stage for good.
- A kit standing over a gap or half off a deck's edge with no warning.
- Truss or lights through a cymbal, a stand or the drummer, or truss hanging through the hall's ceiling.
- A load check that says a rig is safe when the standard tables say it isn't.
- Anything that breaks a check the user already gets: overlaps, walls, reach, mics, tips.

## Approaches

1. **Decks are pieces, like drums.** Decks, legs, stairs, ramps, truss, the canopy and lights are pieces in a new Stage section of the catalog, with drag and drop and its shadow preview, Edit, lock, undo, the parts list and the file. Built for you places the decks from the sliders; Deck by deck lets the user move, add and remove them. Lights clamp onto truss tubes as clamps go onto stand tubes today. The trade-off: a big stage is over a hundred pieces, so the overlap and drag checks must treat stage structure cheaply. *Chosen:* the user picked it. Building deck by deck feels like placing anything else, and the parts list counts every deck, leg and brace.
2. **The stage is a setting; the gear is pieces.** The deck layout is stored with the stage's settings and drawn as one model, edited with its own tool on the Kit tab. Faster for the app, but decks would work differently from everything else and miss the drag preview, lock, Edit and the parts list unless rebuilt for them.
3. **A separate stage planner**: a top-down 2D plan, then 3D. A second way of working to learn and to build.

## The settings

The toolbar's setting buttons become **Floor**, **Stage** and **Outdoor**. With the walls on, Floor reads Practice room as today.

- **Floor / Practice room** is unchanged. It has no stage and no stage gear.
- **Stage** is the indoor stage. With the walls on it stands in the hall, as today, and the sound is worked out; with the walls off it stands on the open floor with no sound worked out, as today.
- **Outdoor** is new. The Walls button is hidden there, because there are no walls, and the sound is always worked out.
- **Each setting keeps its own stage** (*My call*). Switching between Stage and Outdoor brings back that setting's own decks, stage gear, lights and looks, each where you left it, the way each setting keeps its own room today (`RoomRules.switch_room`). A first visit to a setting starts with Built for you at the default size and no gear. The kit, its mics, the mixing console and stage boxes come with you, as they do today.

### Outdoors

- **The ground** is a grass field, large enough that its edge never shows from the default views, with a dirt or tarmac pad under the stage (left to the builder).
- **Day or Night** (*My call*), starting at Night. Day uses today's daytime sky and sun. Night uses a dark sky with a little moonlight, so the stage lights carry the picture. In Day the lights still work but barely show, as in real daylight.
- **The crowd** stands in front of the stage. *My call:* a **Crowd reaches** setting, how far back from the stage's front edge the crowd goes, 5–150 m, default 30 m. Indoors the hall's length sets this, as today. The crowd isn't drawn, as it isn't indoors, and Empty / Half / Full is hidden outdoors (*My call*): it sets the hall's absorption indoors, but in open air the crowd's density doesn't change the level.
- **Front of house** stands in the middle of the crowd, as Mic up already places the mixing console on a stage; outdoors it uses Crowd reaches where indoors it uses the hall.

### How it sounds outdoors

The Room page works outdoors, with the same sections where they apply:

- **No ringing and no booms.** There is no room, so no reverberation time and no room modes. Those sections say why they're missing ("Outdoors: no walls to ring or boom").
- **How loud the kit is where it's heard**: at the drummer's ears, the front row and the back row. Away from the stage the level falls 6 dB each time the distance doubles (free field), from the kit's level at 1 m for each "how hard you play" choice (today's `PLAYING_DB`).
- **What the stage bounces back.** The canopy's roof and a solid or hard back wall each add a reflection, worked out as an image source with its material's absorption. They raise the level on stage and at the drummer's ears; mesh lets most sound through; a drape absorbs most of it.
- **The mics verdict**, as on the indoor stage: whether the back row hears a live-band level without mics.
- **Hearing protection** at the drummer's ears, as today.
- **Tips**: when a solid, hard back wall or the roof makes the stage much louder at the drummer's ears, a tip says which and suggests a drape or a mesh back wall, with a Fix that swaps the scrim's kind. Today's panel and bass-trap tips don't apply outdoors.
- The same note as today: "Estimates from standard formulas, not a measurement."

## The stage

### Two ways to build it

The stage's sliders on the Kit tab gain a choice: **Built for you** or **Deck by deck**. Each stage setting keeps its own choice.

**Built for you:**

- You size the stage with the width, depth and height sliders, as today. Width and depth snap to the deck set's grid, 1 m or 4 ft (*My call*, so decks tile without cutting).
- The app lays out the decks, legs and cross braces to fit: full decks, plus fill decks where the size needs them, with joins staggered as crews lay them.
- The drum riser keeps today's settings and is built from decks on short legs standing on the stage decks (see The drum riser).
- Switches: **Stairs** (on by default, at stage left), **Loading ramp**, **PA wings** and, outdoors, **Roof canopy** (which brings its back and side walls). Each switch places or removes those pieces.
- The decks it lays out are pieces like any other (in the parts list, the file and Edit), but they follow the sliders. Selecting one opens the stage's settings in Edit. To move a single deck, switch to Deck by deck.
- Changing a slider lays the stage out again, in one undo step.

**Deck by deck:**

- Each deck is a piece you place from the catalog's Stage section, by click or drag, with the shadow preview.
- A deck snaps edge to edge with its neighbours and turns in 90° steps. Each deck has its own height (0.2–2.0 m), and its legs follow it.
- The stage can be any shape: a thrust, an L, side wings at another height, a drum riser of decks on the stage decks.
- **The first switch** to Deck by deck starts from the Built-for-you stage exactly as it is: its decks, legs, braces, stairs, ramp, dock and PA wings become pieces you can move, add or remove.
- **Each way keeps its own layout** (*My call*). Switching back to Built for you lays the stage out from the sliders again and keeps your custom layout aside; switching to Deck by deck again brings your custom layout back, not the sliders' stage. Each switch is one undo step.
- **"Start again from the sliders"**, a button in Deck by deck, replaces your custom layout with the current Built-for-you stage, in one undo step.
- **What swaps** is the stage's structure: decks, legs, braces, stairs, ramps, the dock and PA wings. Everything else stays through a switch: the canopy and scrim, truss, towers, hoists, lights, light stands and the lighting console. Anything standing on the stage, the kit included, stands on whatever deck is now under it, and gets the level or off-edge warning if that changed.
- **The canopy** sizes itself round the stage in Built for you. In Deck by deck it keeps the size it had, and its own width, depth and height are settings in Edit.

### Decks

All true to scale, from common rental stage systems:

- **Metric set:** 2 × 1 m, with 1 × 1 m, 2 × 0.5 m and 1 × 0.5 m fill decks; stage and riser sizes snap to 1 m.
- **Imperial set:** 4 × 8 ft, with 4 × 4 ft, 2 × 8 ft and 2 × 4 ft fill decks; stage and riser sizes snap to 4 ft.
- The narrow fill decks are for building deck by deck; Built for you needs only the full and square decks.
- **The deck set** is one choice for the kit, on the Kit tab with the stage's sliders (*My call*). It starts from the kit's units: imperial for inches, metric for cm. Switching units later only changes how sizes are shown. Changing the deck set itself lays a Built-for-you stage out again in the other set, in one undo step; a custom layout keeps the decks it has.
- **Build:** extruded aluminium frame, 18–21 mm birch plywood (21 mm by default).
- **Tops** (a choice on each deck, and for the whole stage in Built for you): **phenolic hexa** (dark, anti-slip, weatherproof), **black paint** or **carpet**. *My call:* these are the user's "tiles" and "weatherproof surfaces". Outdoors the default is phenolic hexa; indoors, black paint.
- **Legs:** square aluminium legs at each deck corner, cut to height, with adjustable feet; from 1 m high, cross braces between legs. Above 1.5 m, legs become scaffold-style uprights with braces both ways.
- **Rating:** each deck shows "Rated 750 kg/m²" in Edit. It isn't checked (*My call*).
- **Edges:** the stage's front edge keeps today's gold marker line. The skirt (today's black cloth sides) is a switch, on by default indoors.

### The drum riser

- **It goes with the kit**, as today (*My call*): one riser shared by every setting, with today's settings (on or off, width, depth, height, where it stands), and Mirror flips it with the kit.
- **Its width and depth snap to the deck set's grid**, like the stage.
- **On a stage** it's built from decks of the deck set on short legs, standing on the decks under it, in either way of building. It counts in the parts list.
- **In the practice room** it stays the plain carpeted box it is today.
- In Deck by deck you can also build risers of your own from decks at a greater height, and turn the riser setting off.

### Getting on and off

- **Stairs:** step units with handrails that snap to a deck's edge, with as many steps as the deck's height needs (each rise at most 20 cm, treads at least 25 cm).
- **Loading ramp:** snaps to a deck's edge; its length follows the deck's height at a slope of 1:4, as rolling-case ramps are built, with side rails.
- **Loading dock:** a platform at truck-bed height (1.2 m by default) that joins the stage at the back, with its own legs and a dock plate.

### PA wings

Scaffold towers with a deck top, left and right of the stage, at stage height or lower, sized for speaker stacks: width, depth and height are settings (default 2 × 2 m at stage height). They stand empty until project 3 brings speakers.

### Where the kit stands

- A piece stands on the highest deck top under it: the drum riser over the stage, a wing over the floor. Indoors and outdoors work the same way.
- **New warning:** a piece whose feet stand on different levels, or partly over a gap or off a deck's edge: "The floor tom's legs stand on two levels." or "The hi-hat stand is half off the stage."
- Kit pieces are never counted as overlapping the deck they stand on.

## Truss, towers and hoists

- **Box truss**, 29 cm square, aluminium, in straight lengths of 0.5, 1, 2 and 3 m, plus 2-way, 3-way and 4-way corners. Truss ends snap to each other.
- **Truss towers**: an upright truss with a base plate and four outriggers, ballast plates on the outriggers outdoors (the user's "stabilizers"). A tower can carry a sleeve block that a hoist lifts a truss beam on.
- **Chain hoists**, rated 500 kg or 1 t, each with its chain drawn. Indoors a hoist hangs from the hall's ceiling; outdoors from the canopy's roof grid or a tower's sleeve block.
- **Indoors with the walls off** (*My call*), hoists still hang at the hall's ceiling height (the Stage setting's own room height), their chains rising into the dark as in a real hall. Turning the walls on or off never moves the rig, and Light the stage works the same way with them off. The truss hangs at a trim height you set (*left to the builder:* whether trim height lives on the truss or on its hoists).
- Truss can't go through the ceiling, the roof or the stage, and is checked against kit pieces and the drummer like any piece.

### The roof canopy (outdoors)

- **A ground-supported roof**: four truss towers at the stage's corners, a roof grid of truss lifted on hoists inside the towers, and a fire-retardant PVC roof over it, pitched. Its width, depth and clear height are settings; in Built for you it sizes itself round the stage, with clear height 6 m by default.
- The roof grid's front and back beams take lights, like any truss.
- **Scrim and walls**, on the back and on each side of the canopy, each one of: **mesh** (windwall; lets most wind and sound through), **solid** (vinyl; bounces sound) or **drape** (heavy cloth; absorbs sound). Colour is a choice from a short list (black by default); no logos or printing.
- Indoors, a scrim or drape can hang from a truss as a backdrop. It doesn't change the hall's sound (*My call*).

## The lights

### Lights and how they mount

All true to scale, with each one's real weight:

- **PAR can** (white), **LED PAR** (RGB), **profile spot** (white, narrow beam, for front light) and **LED light bar** (1 m, a row of RGB cells).
- **Mounting:** a light clamps onto a truss tube by its hook clamp, the way clamps go onto stand tubes today, and hangs below, turned to aim. It can also stand on a deck or the ground on its yoke, or sit on a **light stand**: a tripod with a T-bar, 1.5–3.5 m high, holding up to four lights.
- In 3D a light lights what it hits: a real spotlight with its colour, brightness and beam angle. Its lens glows when it's on.
- *Limit:* on phones each piece can be lit by about 8 spotlights at once; past that, lights still glow but don't light the kit. On desktop in High detail, the brightest few lights cast shadows (*left to the builder:* how many, within the speed budget).

### The lighting console

- A to-scale **lighting console** at front of house, next to the mixing console. Light the stage puts it there; by hand it can go anywhere.
- **Lighting cables** run from the console to the first light, then light to light along the truss in chains, the way real rigs are cabled. They are drawn along the ground and up a tower or hoist to the truss, like the mic cables, and counted in the parts list by standard length.
- **The app works out the chains** (*My call*): one chain per truss beam, light stand or group of lights standing near each other, in order along it, each starting from the console, at most 32 lights to a chain. Lights have no patch setting. Moving a light re-works its chain.
- The console stores **looks**. A look gives each light a colour and a brightness, and has a name and a fade time (1 s by default, *My call*). A light's aim belongs to the light, not the look: it stays the same in every look, as the user decided.
- **Picking a look** fades the whole rig's colours and brightness to it in 3D, so you see the kit lit the way the show will look. Nothing moves.
- With no lighting console, a warning says the lights have nothing to run them, and each light stays as its own settings say.

### The Lights page

Like the Mics page: on desktop a **Lights** tab, on a tablet a tab, on a phone a switch in the Room tab (Room | Mics | Lights), so the tab bar keeps its six tabs.

- **The looks**, as buttons; the chosen one is lit. Add, rename, copy, delete and reorder looks.
- **Every light**, one row each: its name and where it hangs ("Front truss, 3rd from left"), its colour (white lights: brightness only; RGB: a colour picker), brightness, and what it's aimed at.
- **Aiming:** a light aims at a point, the same in every look. Drag the point in the 3D view, or pick a piece to aim at ("the snare", "the drummer", "centre stage").
- **Changing a light's colour or brightness changes the chosen look;** changing its aim changes the light. Undo covers every change.
- **A "Light the stage" button** (see below), with a line that says what it did.
- Every row is a full touch target, as on the Mics page.

### Light the stage

One press, one undo. It puts up a standard rig sized to the stage, like Mic up does for mics, and never changes a locked piece.

- **Indoors:** a front truss over the audience floor and a back truss over the back of the stage, each hung on two or more hoists from the hall's ceiling.
- **Outdoors:** with the roof canopy, the lights go on its roof grid; without it, on a front and a back truss held by towers.
- **Front light:** white profile spots on the front truss, placed so they hit the drummer from about 45° above and to each side, the standard way to light a face.
- **Back light:** LED PARs on the back truss, aimed down at the kit.
- **Light bars** along the stage's front edge, aimed up.
- **The lighting console** at front of house, cabled to every light.
- **Three starting looks:** "Warm" (front white, back amber), "Blue and red" (front low, back blue and red), "Full" (everything at full white).
- What's already there is kept, and only what's missing is added, as with Mic up. The rig passes every check it would face if placed by hand, the load check included.

### Until there are lights

A stage with no lights of its own keeps today's three plain spotlights, so you can still see the kit. They switch off once the stage has a light.

## The load check

- **What it checks:** each truss span, truss tower and chain hoist, against its rating.
- **What counts:** the real weight of each light, light bar, scrim and piece of truss, and of the hoists and chains where they hang from the truss. Project 3's hung speakers will join in.
- **Ratings** come from standard load tables for 29 cm box truss (the allowed load falls as a span gets longer) and from each hoist's and tower's rating. The builder uses common published figures and a conservative method (comparing against the stricter of the span's spread-load and centre-point ratings).
- **Warnings** name what's overloaded and by how much: "The front truss carries 310 kg; its 10 m span is rated for 250 kg." and "Hoist 2 carries 620 kg; it is rated for 500 kg."
- Edit shows each truss span's, tower's and hoist's load and rating.
- The same note as the acoustics: "Estimates from standard load tables. A qualified rigger signs off the real rig."

## Everything else that touches it

Today several parts of the app assume the stage is one rectangle. Each learns any deck layout:

- **Where pieces stand** (`KitWorld.surface_height`): the highest deck top under a point.
- **Mic cables** (`MicCables`): the snake leaves the stage at the deck edge nearest the console, and cables drop at deck edges.
- **Front of house** (`MicUpGear.console_spot`): in the middle of the crowd, in front of the stage's front edge (the decks' front-most edge), indoors or out.
- **The hall** (`RoomRules`): grows to fit round all the stage's decks, wings, dock, stairs and truss, keeping today's audience floor in front.
- **Indoor sound** (`RoomModel`): the stage top's area and material come from the decks and their tops.
- **Walls** (`RoomFit`): stage gear stays inside the hall, and truss stays under the ceiling.
- **Room pieces** (`RoomRules`, `RoomAnalysis` panel spots): a back wall's panels stay above the stage's highest deck.
- **Footprint:** stage gear doesn't count in the kit's footprint, as consoles don't today.
- **Overlaps:** stage gear is checked against stage gear and against kit pieces with simple box shapes, kept quick. Light beams and cables aren't checked. Kit pieces standing on a deck don't overlap it.
- **Arrangement tips:** unaffected; a Fix that moves a piece keeps it on a deck at the same level.
- **Mirror:** flips the kit and its riser, as today, but not the stage or its gear (*My call*).
- **Parts list:** every deck by size and top, legs by length, braces, stairs, ramp, dock, wings, truss by length and corner kind, towers, outriggers, ballast plates, hoists, chains, canopy, scrim by size and kind, lights, light stands, clamps, the lighting console, and lighting cables by standard length.
- **The kit file:** version 5 (*My call*). New: the Outdoor setting and its own saved stage, each stage setting's build choice, Day / Night, Crowd reaches, the looks and which is chosen. Version 4 files open with Built for you, as today's stage: the deck set comes from the file's units, and the stage's and riser's width and depth round up to the grid (never down, so the kit stays on them), within the sliders' limits. Unknown piece types in older apps are skipped with a note, as now.
- **Speed:**
  - a kit on the largest Built-for-you stage with a full Light the stage rig still switches within 3 s;
  - dragging a drum on that stage is as quick as on today's stage (stage structure is worked out once per change, not per drag step);
  - changing a stage slider lays the stage out quickly enough to follow the slider;
  - the 3D view stays smooth with the full rig on a phone.

  The builder sets each number as a budget test, the way other budgets are held.
- **Detail levels:** every new piece in Normal and High detail. High detail adds the hexa pattern, brushed aluminium, plywood edges, the roof's vinyl, mesh you can see through, and grass.
- **Touch:** every new piece and page works by touch, as other pieces do.

## Building it in two parts

One design, two plans, built one after the other. Each part lands working on its own.

1. **The stage itself:** the Outdoor setting, its ground, sky and Day / Night, and its sound; decks both ways, legs, braces, tops, the riser of decks; stairs, ramp, dock, PA wings; truss, towers, hoists, the canopy and scrim; the level and off-edge warnings; everything in "Everything else that touches it" except the lights' parts; file version 5.
2. **The lights:** the four lights and light stand, the lighting console, lighting cables, looks, the Lights page, Light the stage, and the load check (it only matters once lights hang from the truss).

## Testing

- **Unit tests:**
  - each new piece's sizes, true to scale, in both deck sets and both units;
  - Built for you layouts for many sizes: full coverage, no overlaps, fill decks only where needed, legs and braces at every height;
  - switching between Built for you and Deck by deck and back, with the custom layout kept, in one undo step each;
  - each setting keeping its own stage, and a first visit's defaults;
  - where pieces stand on any deck shape, and the new level and off-edge warnings;
  - mic cables, front of house and the hall on custom shapes;
  - outdoor sound: 6 dB per doubling, the roof's and back wall's reflections by kind, the verdicts and tips;
  - stairs and ramp sizes from height;
  - load tables, the load check and its warnings;
  - lights: looks, fades, aims, cabling and its warnings;
  - Light the stage on every stage size, indoors and out, and that its rig passes every check;
  - opening version 4 files;
  - the speed budgets.
- **The conformance suite** covers every new piece type, as it does today.
- **Smoke runs:** build a stage both ways, indoors and outdoors, on desktop and on a phone; light it, pick each look, check the parts list, undo, and save and load.
- **Pictures** of built and lit stages, kept with the other screenshots. The README gains a Stage section and a Lights section.

## Later project

### 3. The sound system

What the user has asked for (unchanged from the Mic up design):

- PA system speakers.
- Line-array speakers flown from the roof or the PA wings.
- Subwoofers on the ground across the front of the stage, or flown.
- Front-fill speakers along the stage edge, and delay towers further back.
- On-stage speakers (monitors), and speakers held up on a beam.
- Sound bars.
- Racks of power amplifiers with DSP.
- Amps for other instruments.
- Wireless systems: rack receivers for handheld mics and guitar or bass packs.

With speakers in place, the Room tab can judge the back row with the PA on, and hung speakers join the load check.
