# Mic up the kit: design

This is the first of three projects from one request. The other two, the stage build and the sound system, are listed at the end with what the user has asked for so far. They get their own designs later.

## Intent

In the user's words: "Now we need a way to actually mic-up the kit, you need to implement microphones (dynamic and condenser), also other types of equipment like amps, consoles (6 track, 16 track, 24 track, 32 track, 48 track, etc.), cables". Their second message adds how a live rig carries the sound:

- dynamic mics "for vocals and loud drums", and condenser mics "for cymbals and acoustic instruments";
- **stage boxes** on the side of the stage, which every mic plugs into;
- a **digital snake** (Cat5 or fibre) between the stage boxes and the console;
- a **front of house (FOH) console** "out in the middle of the crowd where the sound engineer mixes";
- **DI boxes** for instruments with a line output.

Today the Room tab tells the drummer "Mics needed" or "Loud enough on its own", but the app has no mics. The person using this is a drummer, or the person doing their sound, planning a gig or a recording. They want to see, true to scale, which mics go where on their own kit, how each is held, that nothing gets in the way of the sticks, what each one plugs into, and what to buy.

## What the user decided

- **Three projects, in order** (see Later projects). This one comes first.
- **Mics are pieces in the catalog**, dynamic and condenser, held by real clips and stands (see Approaches).
- **A "Mic up the kit" button** puts a suitable mic on every drum, a few cm off the head and aimed at it, plus a pair of overheads. The user can then move, swap or remove any of them.
- **Consoles from 6 up to 64 channels**, and a stage box.
- **Each mic gets a cable** drawn along the floor to the stage box. The parts list counts the cables and their lengths.
- **Warnings** when there are more mics than channels, or a mic is in a stick's path or under a cymbal's edge.
- **The stage box sits at the side of the stage**, a digital snake runs to the console, and on a stage the console stands out in the audience.

## My calls

Each of these is marked *My call* where it comes up below.

- No brand or model names and no logos. Pieces get plain names ("Vocal mic"), with sizes taken from the common models of each kind.
- The word on screen is "channels", as consoles are sold, with the user's "track" in the console's description.
- Mics plug in through piece settings. The kit file format doesn't change.
- Mic up keeps the mics already there and adds only what's missing.
- On phones the Room tab gets a Room | Mics switch, so the tab bar keeps six tabs.
- The input list is worked out from where each mic points. There are no hand-typed channel names.
- Snare-bottom mics, mics inside the bass drum and stereo bars are left for later.

## Goals

- **Mics, holders, consoles, stage boxes and DI boxes** in a new **Sound** section of the catalog, true to scale, in Normal and High detail.
- **Plugging in.** Every mic and DI box plugs into an input of a stage box or console. Every stage box plugs into a console. The cables are drawn and counted.
- **Mic up the kit**, in one press and one undo.
- **An input list**: what each input picks up, the mic, its holder and its cable.
- **Checks**: channels, inputs, sticks and cymbals.
- **Everywhere**: desktop (Windows, Linux) and Android phones and tablets.

## Non-goals

- Hearing anything: levels, gain, EQ, bleed or phase. The app doesn't simulate sound.
- Speakers, amps, monitors, wireless systems and in-ear packs (the sound system project).
- Stage decks, truss, lights and the rest of the stage build (the stage build project).
- Snare-bottom mics, mics inside the bass drum, stereo bars and X-Y pairs. *My call:* left for later.
- Typed channel names, scenes, or anything set on the console.
- Recording or exporting audio.
- Mics for other band members' instruments. Those come with their amps in the sound system project.

## Anti-goals

These would make it a failure even if it technically works.

- A mic-up that leaves a mic or its holder where a stick comes down or a cymbal swings.
- Cables flying through the air across the kit, or drawn through the drummer.
- Gear that isn't true to scale.
- A mic-up that can't be undone in one step, or that makes the kit take longer than 3 s to switch.
- A mic-up that breaks a check the user would get by hand: overlaps, walls, reach.

## Approaches

1. **Mics, stands and consoles as ordinary catalog pieces, plus a "Mic up the kit" button.** The button places them through the same checks as a change made by hand, and cables come from each piece's plug settings. *Chosen:* the user approved it. It reuses what the app already has: mounting, the overlap and wall checks, undo, the parts list, mirroring, and the cables between linked pieces (today's remote hi-hat and electronic pads).
2. **A "Miked" switch on each drum** that draws a mic on it. It is quick to build, but the mics can't be moved, held by real stands, plugged in or counted. It doesn't show whether the mics fit around the kit, which is the point.
3. **A separate patch view**: a diagram of inputs and the console, with no mics in 3D. It is good for the input list, but says nothing about whether stands and clips fit among the drums and cymbals.

## The Sound section of the catalog

A new catalog category, **Sound**, comes after Electronics and before Room. It has three groups. Every piece takes the app's finishes where it has metal parts. Sizes are true to scale. *My call:* sizes are taken from the common models of each kind, named plainly, with no brands or logos.

### Microphones

| Piece | Kind | Size | Held by |
|---|---|---|---|
| Kick drum mic | dynamic | 150 mm long, 95 mm across the head | a stand's mic clip |
| Instrument mic | dynamic | 157 mm long, 32 mm grille | a mic clip or rim clip |
| Clip-on drum mic | dynamic | 55 mm body, 35 mm across, its own rim clip with a 10 cm arm | a drum's hoop |
| Vocal mic | dynamic | 162 mm long, 51 mm ball grille | a mic clip |
| Pencil condenser | condenser | 21 mm across, 120–215 mm long (a Length setting, 160 mm to start) | a mic clip or rim clip |
| Large-diaphragm condenser | condenser, side-address | 56 mm across, 200 mm long, in a 100 mm shock mount | a mic clip |

- Each mic has a **front**: the end it picks up from, or the side for the large-diaphragm one.
- Each mic has a **Tilt** setting in its clip, from −90° to +90°, and turns on the clip's spin like any mounted piece.
- The sub-kick (already in Drums) counts as a mic: it plugs in like one.

### Mic stands and clips

| Piece | Height | Boom | Base |
|---|---|---|---|
| Mic stand, round base | 0.85–1.6 m | none | 25 cm cast disc |
| Boom mic stand | 0.9–1.7 m | 0.45–0.8 m | tripod, 60 cm spread |
| Short boom mic stand | 0.25–0.6 m | 0.3–0.5 m | tripod, 40 cm spread |
| Overhead boom stand | 1.3–2.5 m | 0.6–1.2 m, with a counterweight | tripod, 80 cm spread |
| Drum rim clip | — | arm 8–15 cm | clamps on any drum's hoop |

- Boom stands take Height, Boom length, Boom angle and Boom direction, the same settings and feel as the boom cymbal stands. A mic clip at the boom's end takes a mic.
- **The rim clip** clamps onto the top hoop of any drum (snare, toms, hand and world drums with a hoop). An Around-the-hoop angle, 0–360°, sets where on the hoop it sits, and an Arm angle sets how it leans in.
  - Drums gain a hoop place a clip can mount on, the way the bass drum hoop takes a hoop clamp today. The Around-the-hoop angle is where on that hoop the clip sits.
  - Drums with a counter-hoop or rim take it: snare, side snare, toms, timbales, the marching drums, surdo, repinique, caixa, cuíca, congas and bongos. Drums with tacked or roped heads, or none (taiko, djembe, cajon, bodhrán, frame drum and the like), take only stands.
- The clip-on drum mic has its own rim clip built in, so it goes straight on a hoop.

### Consoles, stage boxes and DI boxes

**Mixing console.** One piece, with a Channels setting of 6, 8, 12, 16, 24, 32, 48 or 64. The description says "channels (tracks)".

| Channels | Kind | Width × depth |
|---|---|---|
| 6 | analog, desktop | 25 × 30 cm |
| 8 | analog, desktop | 30 × 35 cm |
| 12 | analog, desktop | 40 × 45 cm |
| 16 | analog, desktop | 55 × 45 cm |
| 24 | digital, with a screen | 70 × 55 cm |
| 32 | digital, with a screen | 90 × 60 cm |
| 48 | digital, with a screen | 120 × 70 cm |
| 64 | digital, with a screen | 150 × 80 cm |

- A console stands on its own support: an X-stand for desktop sizes and a desk on a road case for the digital ones. Its working height is set by a Height setting, 70–100 cm (80 to start).
- High detail draws faders, knobs and the screen.

**Stage box.** Inputs: 8, 16, 32 or 48, as a floor box. The 8-input box is 30 × 10 × 20 cm. The rest are 19-inch rack boxes, 48 cm wide:

| Inputs | Height | Depth |
|---|---|---|
| 16 | 13 cm | 30 cm |
| 32 | 27 cm | 35 cm |
| 48 | 40 cm | 40 cm |

**DI box.** Mono (11 × 9 × 5 cm) or Stereo (20 × 9 × 5 cm). It has a Source setting naming the piece it takes a line from (the drum module or the multi-pad today). An instrument cable runs from the source to the DI.

## Plugging in

- **Every mic and DI box** has two settings in Edit:
  - **Plugged into**: a stage box, a console, or "Not plugged in".
  - **Input**: a number. A stereo DI takes that input and the next one.
- **Every stage box** has a **Console** setting. That draws the digital snake.
- These are piece settings, like the remote hi-hat's link to its pedal today. *My call:* the kit file format doesn't change. New piece types load in files of today's version.
- **A mic added by hand** plugs itself into the first free input of the nearest stage box. If there is no stage box, it uses the nearest console. If there is neither, it stays unplugged.
- **A console's channels** are every input plugged into it, directly or through its stage boxes.

## Cables

- **Mic cables** (XLR, black, 6 mm):
  - Each runs from the mic's tail, down its holder to the floor, then along the floor to the input it is plugged into.
  - A cable never crosses the air over the kit. It follows its holder down: the stand's tube, or the drum and its stand or mount for a rim clip.
  - Cables aren't in the overlap check: they lie on the floor and drape over things.
- **Length** is the length of that path, plus 10 % and 0.3 m, rounded up to a standard length:
  - centimetre kits: 1, 3, 5, 10, 15, 20, 30 m;
  - inch kits: 3, 10, 15, 25, 50, 75, 100 ft.
- **The digital snake** runs from a stage box to its console along the floor.
  - On a stage it goes down the stage front and across the audience floor.
  - It is drawn thinner and in a different colour.
  - It comes on a reel of a standard length: 15, 30, 50, 75 or 100 m, or 50, 100, 150, 250 or 330 ft.
- **DI boxes** get an instrument cable (1/4-inch) from their source, the same kind of cable the electronics use today, as well as their XLR cable on to the input.
- **Drawing:** cables are thin tubes along their path in Normal detail. High detail draws them smooth, with connectors at both ends.

## Mic up the kit

A button on the new Mics page (see The Mics page), with two choices beside it:

- **Every drum** (the default) or **Basics: kick, snare and two overheads**;
- a **Vocal mic for the drummer** box, off to start.

It places everything as one change, so one undo takes it all back.

### What goes where

The guide is standard drum-miking practice:

- **Bass drum:** a kick drum mic on a short boom stand, outside the front head, 5 cm off it, aimed at its centre.
- **Snare and side snare:** an instrument mic on a rim clip, 3–5 cm above the head at the rim, aimed at the centre.
- **Toms** (rack, floor, tube, roto, timbales, cocktail, gong drum): a clip-on drum mic on the hoop, aimed at the centre. Timbales get one mic for the pair, between them.
- **Hi-hat:** a pencil condenser on a boom mic stand, 12 cm above the top cymbal, aimed halfway between the bell and the edge, on the side away from the drummer.
- **Overheads:**
  - Two pencil condensers on overhead boom stands, 60–80 cm above the highest cymbal: one over the drummer's left half of the kit, one over the right.
  - Both mics are the same distance from the snare's centre, within 2 cm, the usual check for a spaced pair.
  - The stands stand outside the kit.
- **Hand, world and orchestral drums** (congas, bongos, djembe, darbuka, frame drum, cajon, taiko, surdo, timpani and the rest): an instrument mic on a short boom stand, aimed at the playing area from 10 cm out. A pair such as bongos gets one mic.
- **Cymbals, gongs, chimes and small percussion** (cowbell, tambourine and so on) are covered by the overheads.
- **Electronics:** the drum module and the multi-pad each get a stereo DI box beside them. Pads get no mic.
- **A sub-kick** already on the floor is plugged in.
- **Vocal mic for the drummer** (when ticked): a vocal mic on a boom mic stand, 5 cm in front of the drummer's mouth at the set drummer height. Its boom comes in from the side, clear of the snare and the stick zone.
- **Basics** places only the kick, snare and overhead mics, plus any DI boxes.

### Spots and checks

- **Each mic tries spots in order** and takes the first that passes every check a change by hand must pass: overlaps, walls, and the stick and cymbal checks below.
  - Rim clips start from the far side of the hoop, away from the drummer, and go round in 15° steps both ways.
  - Stands start at the spot the rule above gives, then try spots further round the piece they mic, in 15° steps both ways, up to halfway round.
- **A mic with no clean spot is skipped.** The page says which pieces got no mic, for example "No clean spot for: Floor tom 18 × 16 in".
- **What is kept.** *My call:* mics already picking up a piece (see The input list) are kept. Mic up only adds mics for pieces that have none, so pressing it again fills gaps.
- **Stage box and console:**
  - **In a practice room, or on the floor with walls off:** no stage box. Mics plug straight into a console on its stand, 1 m to the side of the kit, facing it, outside the drummer's reach.
  - **On a stage:**
    - A stage box at the side of the stage nearest the kit, in the back third.
    - A console at front of house, centred, on the audience floor. With walls on it stands two-thirds of the way from the stage edge to the far wall. With walls off it stands 15 m out.
    - A digital snake between them.
  - **Sizes:** the smallest stage box and console that take every input. Past 48 inputs, a second stage box is added.
  - A console or stage box already in the kit is reused. Its size goes up if it is too small.
- **Input numbers** follow the usual order: kick, sub-kick, snare, side snare, hi-hat, toms (high to low), overhead left, overhead right, percussion, DI boxes, vocal.
- **Speed:** on the Metal starter kit, Every drum finishes within 3 s at reference speed.

## The input list

- **What a mic picks up** is worked out from where it points.
  - A mic picks up the piece with the strike point nearest its front's line, within 30° of that line and within 1 m.
  - A mic higher than every cymbal and pointing down at the kit is an overhead. It is labelled left or right by its side of the kit as the drummer sees it.
  - A vocal mic pointing at the drummer's mouth is "Vocal".
  - A mic picking up nothing in 1.5 m is "Room".
  - Otherwise it reads "nothing".
- **Labels** use the piece's short name ("Kick", "Snare", "Hi-hat"). Toms are numbered high to low ("Tom 1", "Tom 2", "Floor tom"): by size, smallest first, and same sizes left to right as the drummer sees them.
- Labels are worked out every time. *My call:* no typed names. If a drum moves, a stand mic's label follows what it now points at.

## Checks

These join the existing warnings and show the same way.

| Check | When | Text |
|---|---|---|
| Too few channels | a console's inputs outnumber its channels | "14 inputs, but the console has 12 channels." |
| Busy input | two plugs share an input | "Two cables in input 5 of the stage box." |
| Missing input | an input number past the box's size | "Input 20 isn't on the 16-input stage box." |
| Stick zone | a mic or its holder (a Sound piece) is inside a drum's stick zone | "Snare mic is where the sticks come down." |
| Cymbal swing | a mic or its holder is inside a cymbal's swing | "Ride cymbal 20 in can swing into the Hi-hat mic." |

- **A drum's stick zone** is a cylinder standing on its batter head: 80 % of the head's radius across, and 15 cm tall. It applies to pieces played by hand.
- **A cymbal's swing** is a disc round the cymbal: its radius plus 3 cm across, from 8 cm below to 8 cm above the cymbal, in the cymbal's own frame.
- **Not plugged in**, and **picking up nothing**, show on the Mics page only, not as warnings.
- **Fixes on the Tips page** never create a stick-zone or cymbal-swing warning. *My call:* they don't today, and mics would make that possible.

## The Mics page

- **On desktop**, the right panel gains a **Mics** page: Edit, Room, Mics, Tips.
- **On tablets** it is a sixth tab.
- **On phones**, the Room tab gets a **Room | Mics** switch at its top, so the bar keeps its six tabs. *My call:* a seventh tab doesn't fit 360 dp.

```
Mics
  [Every drum ▾]  [ ] Vocal mic for the drummer
  [ Mic up the kit ]
  Placed 11 mics. No clean spot for: Floor tom 18 × 16 in.

  12 of 16 console channels · 12 of 16 stage box inputs

  In   Picks up        Mic                Held by          Cable
  1    Kick            Kick drum mic      Short boom       3 m
  2    Snare           Instrument mic     Rim clip         5 m
  3    Hi-hat          Pencil condenser   Boom stand       5 m
  …
  —    nothing         Vocal mic          Boom stand       not plugged in
```

- **Pressing a row** selects that mic in 3D and opens it in Edit.
- **The Room tab's "Mics needed" verdict** gets a **Mic up the kit** button, which opens the Mics page.
  - The verdict itself doesn't change: mics alone make nothing louder. Speakers come with the sound system project.

## Everything else that touches it

- **Parts list:** mics, stands, clips, consoles, stage boxes and DI boxes are rows like any piece. Cables are grouped by kind and standard length: "XLR mic cable, 5 m × 6", "Digital snake (Cat5 / fibre reel), 30 m × 1", "Instrument cable, 3 m × 2". The input list prints and exports with it.
- **Footprint:** mics and their holders count in the kit's footprint. Consoles, stage boxes and DI boxes don't, so a console 10 m out doesn't make the kit look 10 m wide to the room and tips checks.
- **Walls** keep every Sound piece inside the room, the console included.
- **Overlaps:**
  - Mics and their holders are checked like any piece.
  - A rim clip and its mic count as part of the drum they're mounted on, as mounted pieces do today.
  - Cables aren't checked.
- **Room acoustics:** Sound pieces don't count as surfaces or sound sources.
- **Arrangement tips:** mics aren't playable and have no importance. Rim-clip mics move with their drum when a Fix moves it.
- **Mirror:** mics and holders mirror like other pieces. Overhead left and right follow where they end up. Plugs are unchanged.
- **Speed:** a mic'd Metal kit still switches within 3 s, and the warnings stay as quick as today's.
- **Touch:** everything works by touch as other pieces do. A row on the Mics page is a full touch target.

## Testing

- **Unit tests:**
  - each new piece's size and holders, true to scale;
  - plugging in, channel counts and stage box sizes;
  - cable paths and standard lengths in both units;
  - each mic-up rule on every starter kit, and that its result passes every check;
  - labels from aim;
  - each new warning, and that no Fix creates one;
  - mirroring;
  - the speed budget.
- **The conformance suite** covers every new piece type, as it does today (models build, shapes match, both detail levels).
- **Smoke runs:** mic up a kit on the floor, in a practice room and on a stage, on desktop and on a phone. Check the input list, the parts list, undo, and saving and loading a mic'd kit.
- **Pictures** of mic'd kits for the README. The README gains a Mics section.

## Later projects

These are noted so nothing from the user's messages is lost. Each gets its own design first. *My call on order:* the stage build comes before the sound system, because the line arrays and hung speakers need its truss and PA wings to hang from.

### 2. The stage build

What the user has asked for:

- **Modular decks** ("tiles"): standard 4 × 8 ft, or 2 × 1 m in Europe. Extruded aluminium frames, 18–21 mm Baltic birch plywood, topped with dark non-slip phenolic ("hexa" or "buffalo board"). Rated about 750 kg/m² (125–150 lb/ft²) for pianos, drum risers and road cases.
- **Steel supports** under the decks.
- **Stairs**, and **loading ramps and a dock** at the back or side.
- **Aluminium box truss** ("metal bars"): columns and an overhead grid, with stabilizers, holding line arrays, lighting rigs, LED video walls and backdrops.
- **Chain hoists** (motors) that lift the roof grid and heavy gear.
- **A roof canopy** of fire-retardant PVC vinyl over the top truss.
- **Scrim and mesh walls** (windwall) on the back and sides.
- **PA wings**: scaffold towers on the left and right of the main stage for the speaker arrays.
- **Lights:**
  - spotlights ("reflectors"), white or coloured (RGB);
  - light bars;
  - a lighting control console.

Open for that design: the rain, wind and roof call for an outdoor stage. Today the app has only the open floor and a stage inside a hall.

### 3. The sound system

What the user has asked for:

- PA system speakers.
- Line-array speakers flown from the roof or the PA wings.
- Subwoofers on the ground across the front of the stage, or flown.
- Front-fill speakers along the stage edge, and delay towers further back.
- On-stage speakers (monitors), and speakers held up on a beam.
- Sound bars.
- Racks of power amplifiers with DSP.
- Amps for other instruments.
- Wireless systems: rack receivers for handheld mics and guitar or bass packs.

With speakers in place, the Room tab can judge the back row with the PA on.
