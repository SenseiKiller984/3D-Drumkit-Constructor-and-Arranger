# Room acoustics — design

This is the first of two parts of one request:

1. **Room acoustics** (this document).
2. **Arrangement tips**: advice on where to put each piece for less effort, using an importance the user gives each piece. This gets its own design once this one is approved. See "Room for what comes next".

## Intent

In the user's words: "I want the program to be able to calculate the acoustics of any room of any size (length, width, height)." The room's materials matter too, and "how the sound would bounce around". The app should give "tips on where to place sound dampeners so the unwanted reverberations are killed". It should also say "if the kit needs to be mic-ed up or it would sound loud enough on its own".

The person using it is a drummer working out how a kit will sound in one of two places, and what to change there:

- a **practice room**: the drummer plays for themselves and anyone in the room with them;
- a **stage** in a venue: the drummer plays to an audience.

Walls "are necessary to this feature but they can be disabled", which takes the user back to the open floor with no acoustics worked out.

## What the user decided

- A room of any length, width and height.
- What the room is made of counts, and so does how the sound bounces around it.
- The app gives tips on where to put sound dampeners to stop unwanted ringing.
- The app says whether the kit needs microphones or is loud enough on its own.
- The user chooses between being on a stage and being in a practice room.
- The 3D view draws the walls. They can be switched off, which goes back to today's open floor (or open stage) with no acoustics worked out.
- The calculations use the standard room formulas (approach 1 below), not simulated sound rays.

The user also agreed ("Looks right") to these proposals:

- **One material per surface:** the floor, the ceiling and each of the four walls has its own.
- **Walls never hide the kit:** walls between the camera and the kit fade out.
- **Panel spots in 3D:** each suggested panel spot is marked on its wall in the 3D view. The suggested panel can be added there, and the ringing time drops at once.
- **In a practice room**, the mics verdict is for the drummer and anyone in the room. It also says how loud the kit is at the drummer's ears, with a hearing-protection tip above the safe level.
- **On a stage:**
  - The stage stands inside the room, against the back wall, like a small venue.
  - The audience fills the floor in front of the stage. The mics verdict is judged for the back row.
  - The user sets how full the room is (empty, half or full), because a crowd soaks up sound.
- **"Loud enough"** means reaching the back row about as loud as a live band plays (roughly 95 dB), while still sounding clear rather than washed out.

## Goals

- **Walls on (one switch in the Kit tab):**
  - The kit stands in a box-shaped room of the size the user sets.
  - The app works out its acoustics and shows them in a new **Room** tab.
- **Walls off:** the app is exactly as it is today. Kits saved before this project open with the walls off and look and behave as they do now.
- **The results:**
  - how long a hit keeps ringing, for low, middle and high sounds, against what suits the setting;
  - the notes the room booms on;
  - how loud the kit is where it's heard, with the mics verdict;
  - a list of tips.
- **The tips:** where to put wall panels, ceiling panels and bass traps. Each one can be shown in the 3D view and added with one press, and one undo takes it back.
- **New pieces in the catalog:** wall panels, ceiling panels and bass traps, in Normal and High detail. They count in the calculation and appear in the parts list.
- **Speed:** every edit recalculates instantly, on Android too.
- **Everywhere:** desktop (Windows, Linux) and Android phones and tablets. The kit file is the same on all of them.

## Non-goals

- Arrangement tips and the importance setting (the next design).
- Rooms that aren't boxes: L-shapes, sloped ceilings, alcoves, pillars.
- Doors and windows as openings in a wall. A whole wall can be glass.
- Furniture, apart from the drum rug and the new dampeners.
- Playing back what the room would sound like.
- **Soundproofing**, meaning keeping sound from reaching neighbours. Dampeners change how a room sounds inside, not how much gets out. The app says so in one line in the Room tab, because people often expect one to do the other.
- Where to put the microphones, or how to set up a PA.
- Measuring a real room with the device's microphone.
- Tips about where in the room the kit should stand (possibly later; see the end).

## Anti-goals

These would make it a failure even if it technically works:

- **Slow edits.** Moving a slider or a panel must not lag, on a phone either.
- **False precision.** The results are estimates. They are rounded (ringing to 0.1 s, loudness to whole dB, booms to whole Hz) and the Room tab says plainly that they are estimates from standard formulas.
- **Walls in the way.** The walls must never block the view of the kit.
- **Changes to existing kits.** A kit saved before this project must open, look and behave exactly as today.

## Constraints

- **Built like the rest of the app:** Godot 4.8 and GDScript, with every model and surface drawn in code. New 3D pieces have a Normal and a High detail model.
- **Platforms:** desktop and Android share one layout system. Touch targets are at least 48 dp, and a phone's tab bar fits six tabs at 360 dp (already built for Room and Tips).
- **The kit file** moves to version 3. Version 2 files open unchanged, with the walls off.
- **Tests** sit in the existing runner. Anything timed uses `KitStats.timed`, so a slow moment on the test machine doesn't fail it.

## Approaches

| | How it works | Gain | Cost |
|---|---|---|---|
| **1. Room formulas** (picked) | Standard formulas for a box-shaped room: ringing time, booming notes, exact bounce points by mirroring the kit in each surface, loudness from distance and ringing | Instant on every change, even on a phone; the same answer every time; easy to check against textbook values | Less faithful in unusual cases, such as a crowd packed into one corner |
| 2. Simulated sound rays | Thousands of rays fired from each drum and followed as they bounce off every surface, panel and listener | Handles unusual cases; could draw bounce paths | A second or more per update on a phone, so results lag behind edits; numbers shift slightly between runs; much more to build and check |
| 3. Simulating the air (wave simulation) | Solving how the air itself moves in the room | Most faithful for the booming notes | Far too slow for a phone; dropped |

The user picked 1. Every room in the app is a box, which is where the formulas are at their best, and they keep edits instant like the rest of the app.

## The design

### Walls and the two settings

- **The switch:** the Kit tab, where Floor or Stage is chosen today, gains a **Walls** switch.
  - With walls on, the Setting choice reads **Practice room** or **Stage**.
  - With walls off, it reads Floor or Stage, as today.
  - The kit file keeps the same two values (`floor` and `stage`); only the labels change.
- **Turning walls on** gives a room of a sensible default size. *My call:*
  - a practice room 4.5 × 3.5 × 2.6 m;
  - for a stage, a hall 20 × 12 × 6 m, which fits round the default 8 × 6 m stage.
- **Sizes:** length and width from 1.5 to 100 m, height from 2 to 30 m. *My call:* that covers a box room up to an arena, and the formulas hold over that range.
  - They're shown in feet in an inch kit and metres in a centimetre kit, like the stage's size today.
  - Length runs front to back, along the way the drummer faces.
  - Width runs side to side.
- **Directions:** the drummer faces −Z.
  - The **back wall** is behind the drummer (+Z).
  - The **front wall** is the one the drummer faces.
  - Left and right are as the drummer sees them.
  - A mirrored kit doesn't mirror the room.
- **Where the kit stands in a practice room:** two settings, the distance from the back wall and from the left wall to the drummer's spot. That spot is the point (0, 35 cm) where every starter kit puts the throne. *My call:* the defaults are 1.2 m from the back wall and centred side to side.
  - The room doesn't follow the throne when the throne is moved, so walls never jump while dragging.
  - Moving the whole kit inside the room is selecting everything and dragging, as today.
- **Where the room stands on a stage:** the stage keeps its place, centred on the world origin. The room stands round it: back wall against the stage's back edge, centred side to side.
  - The room's width can't go below the stage's width, nor its length below the stage's depth plus 2 m of audience floor. The stage's size settings stop at the room's.
  - The riser stays as it is today.
- **The kit and the walls:**
  - With walls on, pieces can't be dropped, moved or duplicated through a wall. The see-through preview turns red there, as it does for an overlap.
  - Shrinking the room so that pieces stick out is allowed, but it raises a warning ("The kit doesn't fit in the room"). Nothing is moved automatically.

### What the room is made of

- **Materials:** the floor, the ceiling and each of the four walls has a material, picked from one list. *My call* on the list (each with published absorption values for six bands, 125 Hz to 4 kHz):
  - Walls: painted concrete or block, bare brick, plaster on masonry, plasterboard on studs, wood panelling, glass, heavy curtains.
  - Ceiling: the same, plus suspended acoustic tiles.
  - Floor: concrete, wooden floor, tiles, carpet.
- **Defaults:** *my call*, plasterboard walls and ceiling with a wooden floor in a practice room, and painted concrete walls with a plasterboard ceiling in a hall.
- **Other things that count:**
  - The stage's top counts as part of the floor, with its own surface (planks, carpet or cloth, as it has today). The riser counts the same way.
  - A drum rug counts as carpet over its own area.
  - On a stage, the audience counts over the floor in front of the stage: **Empty**, **Half full** or **Full**. *My call:* full is about 2 standing people per m², each soaking up the published per-person amount.
  - The kit's own pieces don't count: they are small next to the room.
- **How hard you play:** **Soft**, **Medium** or **Loud**. *My call:* this sets how loud the kit is, about 90, 100 and 110 dB(A) at 1 m, roughly jazz with brushes, a normal band and hard rock. Medium is the default.

### Dampeners (new catalog pieces)

There's a new catalog group, **Room**, which shows only while the walls are on:

- **Wall panel:** an absorbent panel hung on a wall.
  - Sizes 60 × 60, 60 × 120 and 120 × 120 cm; 5 or 10 cm thick; a fabric colour.
  - It hangs on any of the four walls at any height.
- **Ceiling panel:** the same panel, hung flat a few cm below the ceiling.
- **Bass trap:** a tall absorber that stands in a corner of the room, floor to ceiling or 120 cm tall, with a triangular or rounded front.
- **Behaviour:**
  - Each one counts in the calculation with published absorption values for its type and thickness, replacing the wall area it covers.
  - They appear in the parts list.
  - They don't overlap each other or the kit.
  - Dragging a panel slides it along its wall, and it can be dragged onto another wall or the ceiling. A bass trap snaps into the nearest corner.
- **With walls off,** they stay in the kit file but are hidden. They also leave the parts list, the overlap checks and the calculation. When the walls come back, so do they.
- **Placement:**
  - A panel's placement is a new kind, `surface`: which surface, and where on it, in metres from that surface's left and bottom edges as seen from inside the room.
  - A bass trap's placement is a new kind, `corner`: which of the four corners. A trap stays in its corner when the room is resized.
  - *My call:* when the room shrinks, panels that would hang past a surface's edge slide back inside it, in the same undo step as the size change.
  - *My call:* Mirror kit leaves panels and traps where they are, because they belong to the room, not the kit.

### The 3D view

- **Surfaces:** the walls and ceiling are drawn with the look of their material, in Normal and High detail. The floor takes its material's look too. The 10 cm grid stays on it, faint, as a scale.
- **Fading:**
  - A wall fades out while the camera is on its outside. The ceiling fades while the camera is above it.
  - Fading happens smoothly as the camera crosses over.
  - From the drummer's view, inside the room, every wall shows.
  - The camera's orbit isn't limited by the walls.
- **Lighting:** a practice room gets ordinary ceiling lights. A stage keeps its spotlights inside a darker hall. Reflections in High detail take in the room's walls.
- **Spots:** while the Room tab is open, each suggested spot is outlined on its surface. A tip's **Show** button turns the camera to its spot and highlights it.

### The calculations

- **Bands:** everything is worked out in six bands (125, 250, 500, 1000, 2000 and 4000 Hz). The Room tab shows three: low (125 and 250), middle (500 and 1000) and high (2000 and 4000).
- **Ringing time** (the time for a hit to die away by 60 dB):
  - The formula is the one that copes with uneven surfaces, Arau-Puchades. It treats the three pairs of opposite surfaces separately, so a carpeted floor in a plaster room is handled well.
  - Air absorption is included for the high bands, which matters in large halls.
  - When every surface is the same, it must agree with Eyring's formula.
- **What suits drums** (*my call*, from published guidance):
  - a practice room: 0.3–0.5 s in the middle band;
  - a stage hall: up to 0.8 s under 1,000 m³, 1.0 s up to 5,000 m³, and 1.2 s above.
  - Low ringing more than half again the middle is flagged as boomy.
- **Booming notes:**
  - The room's resonances up to the frequency where they stop standing out: the Schroeder frequency, at most 300 Hz. The ones along the length, the width and the height are the strongest, and they're listed first.
  - The results point out clusters, where two resonances lie within about 5 % of each other, and wide gaps.
  - *My call:* booms between 40 and 120 Hz, where bass drums and floor toms usually sound, are marked as the ones a drummer will notice.
- **Bounce points:** each surface mirrors the kit's sound sources, using every piece's strike points as they are today. The point where the line from each mirrored source to a listener crosses the surface is a first bounce point.
  - **Listeners in a practice room:** the drummer's two ears, from the drummer figure's body sizes. *My call:* with no throne in the kit, the ears are where a drummer of the set height would have them on a 56 cm seat at the drummer's spot.
  - **Listeners on a stage:** three audience spots: front-row centre, middle and back-row centre. Back-row centre is 0.5 m in front of the hall's front wall, at a standing listener's ear height (1.6 m).
  - **Clustering:** bounce points on one surface are grouped. Each group becomes one panel spot, sized from the panel sizes above to cover it.
- **Echoes:**
  - **Flutter echo:** two facing walls, or the floor and the ceiling, are both hard (middle-band absorption under 0.2) and more than 2 m apart.
  - **Slap-back:** on a stage, the hall's front wall facing the stage is hard and over 10 m away.
- **Loudness:** the kit's level at a listener is the direct sound at that distance plus the room's built-up sound. That's the standard direct-plus-reverberant formula, using the "how hard you play" level and the room's total absorption.
  - The direct distance is measured from the snare, or from the kit's middle when there's no snare.
  - The room's built-up sound is worked out in the middle bands and given in dB(A).
  - The listener spots are as for the bounce points.

### The tips and the verdict

The tips are worked out from the calculations above:

- **Panels:**
  - A panel spot is suggested only on a hard surface (middle-band absorption under 0.3).
  - It's suggested only when the ringing is too long for the setting, or when that surface makes an echo.
  - Spots that cut the ringing most come first.
  - When no panel would help, the tab says the room is already well damped.
- **Bass traps:** when the room is boomy, or a marked boom is in a cluster, the tab suggests traps in the corners, the two behind the drummer first (or behind the stage).
- **Echoes:** a flutter or slap-back gets a panel on one of the two surfaces involved, at ear height.
- **Mics verdict in a practice room:**
  - It reads "No mics needed: the kit is about N dB at your ears".
  - At 85 dB(A) or more at the ears it adds "Wear hearing protection".
  - *My call:* the line covers anyone in the room, because they hear about the same.
- **Mics verdict on a stage:**
  - "Mics needed" when the back row gets less than 95 dB(A).
  - "Mics needed for clarity" when the back row is loud enough but more than three times the room's critical distance away and the middle-band ringing is over 1.2 s. Past that point the kit sounds washed out.
  - Otherwise "Loud enough on its own".
  - It shows the back row's level and distance, and names the "how hard you play" choice used.
- **Each tip has:**
  - one line of text, such as "Panel on the left wall, 1.2 m from the back corner: stops the first bounce to your ears";
  - **Show**;
  - **Add** (for panels and traps), which places the suggested piece. One undo takes it back, and the results update at once.

### The Room tab

On a phone the Room tab joins the tab bar. On a tablet held sideways, and on desktop, it joins the right-hand panel's tabs, with the desktop right panel gaining an **Edit | Room** row.

*My call:* the room settings sit in the Room tab, not the Kit tab as the Android design first planned, so a wall can be changed while its effect is in view. The Walls switch and Practice room/Stage stay in the Kit tab, beside the other floor and stage settings.

From top to bottom, the tab holds:

1. Room size, and where the kit stands (practice room only).
2. Materials: six rows, one per surface.
3. How hard you play, and the audience (stage only).
4. Results: ringing (low, middle and high, with what suits drums), booms, loudness and the mics verdict.
5. Tips, each with Show and Add.
6. One line: "Estimates from standard room formulas, not a measurement. Dampeners change how the room sounds, not how much sound gets out."

With the walls off, the tab says "Turn on Walls to work out the room's acoustics" and has a **Turn on walls** button.

With no pieces in the kit, ringing and booms still show. Loudness, the verdict and the panel tips say "Add pieces to the kit to see these".

### The kit file, version 3

- **The room:** `environment.room` holds:
  - `enabled` (false by default);
  - `length`, `width` and `height` in metres;
  - `from_back` and `from_left`, which place the practice room;
  - `materials`, one entry each for `floor`, `ceiling`, `front`, `back`, `left` and `right`;
  - `audience` (`empty`, `half` or `full`);
  - `playing` (`soft`, `medium` or `loud`).
- **Panels** are items with `{"kind": "surface", "surface": ..., "u": ..., "v": ...}` placements.
- **Migration:** version 2 files gain `environment.room` with `enabled: false`, and nothing else changes. The app's existing message handles a version 3 file opened in an older app ("made by a newer version").

## Checking it

**Unit tests**

- **Booms:** a 4 × 3 × 2.5 m room has its first resonances along each direction at 42.9, 57.2 and 68.6 Hz (speed of sound 343 m/s).
- **Ringing:**
  - It agrees with Eyring when every surface is the same.
  - It matches a worked textbook example of a room with uneven surfaces.
  - Adding a panel lowers it.
  - A full audience lowers it in a hall.
- **Bounce points:** a mirrored source gives the exact bounce point for simple cases (source and listener at the same height, midway).
- **Loudness:** the direct-plus-reverberant level matches worked values. Each verdict line comes out at its threshold.
- **An empty kit:** ringing and booms are still shown; loudness, bounce points and the panel tips say "Add pieces to the kit to see these".
- **Tips:**
  - No panel tips for a well-damped room.
  - A flutter tip for two bare facing walls.
  - Bass-trap tips for a boomy room.
  - Add, then undo.
- **The kit file:**
  - Version 3 opens unchanged after saving.
  - A version 2 file opens with the walls off.
  - The Normal golden output is unchanged with the walls off.
- **Walls and pieces:**
  - A drop through a wall is refused.
  - A shrunken room raises the fit warning.
  - Panels are hidden and not counted with the walls off.
- **Speed:** a full recalculation for the largest room with the largest starter kit takes under 5 ms at the reference speed (`KitStats.timed`).

**Smoke runs** (desktop and touch)

- Turn the walls on, set a practice room, add the first suggested panel, and see the ringing drop.
- Undo it.
- Switch to Stage and see the verdict.
- Turn the walls off and see today's open floor again.

**Pictures**

- A practice room and a stage, with walls and panels, on desktop and on a phone. These are checked by eye.

## Room for what comes next

- The **Tips** tab and the per-piece importance setting are the next design. That will probably mean kit file version 4.
- **Where in the room the kit should stand** (away from the middle of the room and not against a wall) is a natural tip that this design leaves out. It could come with the arrangement tips.

## What's left to the builder

- Which published absorption tables to use. Cite the source in the code.
- The exact values for each material, panel, trap and audience member.
- Within the stated rules:
  - how the materials look, and the panel colours;
  - how walls fade;
  - the room's lights;
  - how bounce points are grouped into panel spots;
  - the exact wording of the tips.
- How the Room tab's rows look, following the existing panels' style.
