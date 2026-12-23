# Arrangement tips: design

This is the second of two parts of one request. The first part, room acoustics, is built (`docs/superpowers/specs/2026-12-22-room-acoustics-design.md`).

## Intent

In the user's words: "I want the app to give you tips on how to arrange your equipment for the best efficiency and less effort based on everything that you have on the kit." They also want "something" that lets you "set the importance of a drum like how often do you use it", and the setting is made by the user. Their example: "the snare is one of the most used so it should be closer; an effect cymbal is less used so it can be further away".

The person using it is a drummer setting up a kit: a real kit they're about to build, or the one they already have. They want to play with less reaching and less strain. The pieces they play most should be the easiest to reach. The pieces they rarely play can go further out, leaving the best spots free.

## What the user decided

- **What a tip does.** It is advice plus a one-press fix.
  - Each tip names one piece, says what to change and why, and has **Show** and **Fix**.
  - Fix makes the change. It never makes anything collide or leave the room, and one undo takes it back.
  - When there's no clean fix, the tip stays as advice with no Fix.
  - The user turned down two other options: advice only, and an "arrange for me" button that reshuffles the whole kit.
- **The importance setting.** Every playable piece has one of four values: **Every bar, Often, Sometimes, Rarely**. Each piece type starts at a sensible value, which the user can change.
- **How it's built: zones and rules** (see Approaches).
- **These calls were proposed and accepted:**
  - **Who it's for.** The drummer on the first throne, at the drummer height already set. This is the same body the reach warning uses.
  - **Sides.** Sides stay where the user put them. Tips never move a piece to the other side of the snare. That way they suit any lead hand, and crossed or open-handed playing, without asking.
  - **Swaps.** Swaps happen only between like pieces (cymbal with cymbal, tom with tom, percussion with percussion), and only on the same side.
  - **Closeness by importance.**
    - Every bar pieces sit in the easiest zone: close, in front, around elbow height.
    - Often pieces sit a little further out.
    - Sometimes pieces sit anywhere within comfortable reach.
    - Rarely pieces may sit past easy reach without a tip.
  - **The kit's place in the room** becomes one tip when the walls are on.
  - **Electronic kits and percussion setups** get the same treatment.

## Goals

- **An importance on every playable piece.**
  - The user sets it in the piece's Edit panel. The Tips page lists every playable piece with its importance, so many can be set in one place.
  - It is saved in the kit file.
- **A Tips page** next to Edit and Room. On touch it is a Tips tab. It holds:
  - the kit's **effort** number, and what the number would be after every fix;
  - the list of tips, each with Show and, where possible, Fix;
  - the importance list.
- **The tips.**
  - **Too far:** a piece sits outside the zone for its importance.
  - **Wasted best spot:** a less played piece holds a better spot than a more played piece of the same kind on the same side. The fix swaps them.
  - **Height and angle:** a piece is too high, too low, or turned away from the drummer for its importance.
  - **Where the kit stands in the room:** with walls on, in a practice room only.
- **Fixes are safe.** A fix passes the same overlap and wall checks as a change made by hand. One undo takes it back.
- **Speed.** Tips update as instantly as the room results do, on Android too. Working out the fixes can wait for a short pause in editing, as the warnings already do.
- **Everywhere.** Desktop (Windows, Linux) and Android phones and tablets.

## Non-goals

- An "arrange for me" button that rearranges the whole kit.
- Playing-style settings: lead hand, crossed or open-handed, genre presets. Sides come from the kit as it stands.
- More than one drummer. Only the first throne counts, as for the reach warning.
- Tips about sound, tuning or which pieces to buy.
- Medical or injury advice.

## Anti-goals

These would make it a failure even if it technically works.

- **A tip that moves a piece to the other side of the snare.** It would break the user's lead hand or playing style.
- **A fix that makes two pieces collide, puts a piece outside the walls or into the stage, or takes more than one undo.**
- **Tips that contradict the warnings.** The Tips page saying a Rarely splash is fine while the warnings list says it's out of reach is one example (see "The reach warning and Rarely").
- **Tips that chase each other.** If following tip A brings back tip B, and following B brings back A, the tips are broken.
- **Nagging.** A well-arranged kit gets one line saying so, not a list of tiny changes. A tip that would change less than 3 cm or 3° is not shown. A swap must lower the effort by at least 3.
- **Walls off changing anything except the room tip.** Arrangement tips work the same with the walls on or off.

## Constraints

- **The app.** Godot 4.8 / GDScript, in this repository. The tips build on the existing body model (`BodyDims`), the strike points every playable type already declares, the reach check (`Reach`), and the overlap and wall checks (`Overlap`, `RoomFit`, `KitStore`).
- **Kit file version 4.**
  - Version 3 and older files open with every piece at its type's starting importance.
  - A version 5 or later file gets the existing "This kit was made by a newer version of the app." message.
- **Speed.** On the largest starter kit (Metal double-kick, 44 pieces):
  - Finding the tips takes no more than about 2 ms per edit on desktop.
  - Fixes are worked out after a short pause, as the warnings are. Both must stay smooth on Android.
- **Copy.** The copy in this document is exact wherever it is quoted. Elsewhere the builder writes plain, short sentences in the same voice.

## Approaches

1. **Zones and rules (chosen).**
   - Each importance value gets a zone round the drummer's body. A tip appears when a piece sits outside its zone, or when a less played piece holds a better spot than a more played one of the same kind.
   - Fix makes the smallest change to that piece's own settings that brings it into its zone with nothing colliding.
   - **Gains:** every tip says why in one sentence, and it is fast enough for every edit.
   - **Costs:** fixes work one piece (or one swap) at a time, so it won't invent a reshuffle of three pieces.
2. **Whole-kit effort search.** One effort score is minimised by trying many small changes to all pieces.
   - **Gains:** better combined moves.
   - **Costs:** tips are hard to explain; it is too slow for phones, because every try needs a collision check; and it suggests odd combinations.
3. **Compare with a standard layout.** Pieces are nudged toward a typical rock or jazz kit. This breaks for taiko, marching, percussion and the other unusual kits the app supports.

The user chose 1.

## The design

### Importance

- **Which pieces have it.** Every playable piece has an importance: any piece whose type declares strike points. That covers:
  - drums and cymbals;
  - the hi-hat cymbals and the hi-hat stand's pedal;
  - the kick pedal and the remote hi-hat;
  - percussion, and electronic pads.

  The kick drum itself has no strike points, because its pedal does. So "the kick" is the kick pedal. Stands, arms, clamps, racks, the throne, the rug, the drum module and the room pieces have no importance.
- **The four values,** shown with these labels: **Every bar**, **Often**, **Sometimes**, **Rarely**.
- **Where it is set.**
  - In the piece's Edit panel, in a row labelled **How often you play it**, near the top of the piece's settings.
  - In the Tips page's importance list.

  Both are the same setting, and each change is one undo step.
- **Locked pieces.** The importance can be changed on a locked piece, because it moves nothing. Locked pieces get tips, but no Fix (see Fixes).
- **Copies.** Duplicating a piece, mirroring the kit and loading a starter kit keep each piece's importance. Starter kits use the starting values.
- **Starting values (my call, accepted in outline by the user):**

  | Every bar | Often | Sometimes | Rarely |
  |---|---|---|---|
  | snare, hi-hat cymbals, hi-hat pedal, kick pedal | ride, crash-ride | rack toms, floor toms, crash, side snare, gong drum, tube toms, roto-toms, timbales, cocktail drum, remote hi-hat | splash, china, pang, swish, effect and bell cymbals, cup chimes, crotales, cymbal stacks, spiral stacker, clash cymbals, gong, cowbell, jam block, tambourine, bar chimes, triangle |

  - **World, hand, marching and orchestral drums** start at **Often.** In those setups they are usually the main instruments.
  - **Electronic pads** take the value of the acoustic piece they stand in for:
    - a hi-hat pad, and a kick trigger pad, start at Every bar;
    - a mesh pad on a snare stand starts at Every bar, and any other mesh pad at Sometimes;
    - a ride pad starts at Often;
    - a cymbal pad starts at Sometimes;
    - a multi-pad starts at Rarely.
  - The builder may adjust a starting value for a type not named here. They must say so in the code.

### The body and the zones

- **The body.** The zones use the body the reach warning already builds: shoulders, hips, elbows (from the shoulder height and upper-arm length), the comfortable hand reach (arm plus stick at 85 %) and the foot reach. They come from the first throne and the drummer height.
- **The measure.** A piece's distance is measured from its playing surface (its strike points) to the nearer shoulder for hands, or the nearer hip for feet, as the reach check does today.
- **The zone for each value,** as a fraction of comfortable reach:

  | Importance | Hands: within this much of comfortable reach | Feet |
  |---|---|---|
  | Every bar | 75 % | within the foot zone, and in front of the hip as today |
  | Often | 90 % | as above |
  | Sometimes | 100 % (today's comfortable reach) | as above |
  | Rarely | 115 % (a stretch) | as above |

  These are my call, starting values to tune against the starter kits. Every starter kit should come out with few or no "too far" tips, except where a starter kit really is spread out. The builder may adjust them and must say why in the code.
- **Height.**
  - **Hand-played drums:** an Every bar or Often drum head sits between about 15 cm below and 10 cm above elbow height.
  - **Cymbals and other overhead pieces:** an Every bar or Often piece sits no higher than shoulder height plus 25 cm.
  - Sometimes and Rarely pieces have no height tip, only reach.
  - Exact figures are the builder's, drawn from the same anthropometric ratios as the body model, and cited in the code.
- **Angle.**
  - A drum head or pad facing away from the drummer by more than about 25° gets a tip for Every bar and Often pieces, so the stick meets the head flat.
  - The same applies to a ride or hi-hat tilted away by more than about 25°.
  - Crashes and effect cymbals have no angle tip.
- **The reach warning and Rarely.** The existing reach warning ("… is out of comfortable reach for a … drummer.") takes the piece's importance into account. For a Rarely piece it fires only past the 115 % stretch. For every other value it stays as today. This keeps the Tips page and the warnings in agreement.

### Sides

- **Which side a piece is on.** Seen from the drummer (in the throne's frame), a piece is on the left or right of the snare's centre. The snare is the Every bar hand-played drum nearest the drummer's middle.
- **No snare.** In a kit with no snare (a percussion setup, say), the throne's centre line divides the sides.
- **Pieces in the middle.** A piece within about 10 cm of the line counts as being in the middle and can't be swapped across.
- **Fixes keep sides.** A fix never moves a piece across the line, and swaps only happen between two pieces on the same side.

### The tips

Tips are listed in order of benefit. Benefit is how much the fix would lower the effort; a tip with no fix is ranked by how far the piece is outside its zone. At most 8 tips are shown. Each tip's text names the piece by its parts-list label, as the warnings do.

The copy, with `…` replaced by the piece and the measurements:

- **Too far:** "{piece}: you play it {importance in lower case}, and it's {distance} past easy reach."
  - Example: "Ride 20": you play it often, and it's 18 cm past easy reach."
  - "Easy reach" here means the zone for its importance.
- **Wasted best spot:** "{piece}: you rarely play it, but it has a better spot than the {other piece}. Swap them."
  - Use the importance in lower case: "rarely", "sometimes", "often".
  - This applies only when swapping lowers the effort, and only between like pieces on the same side.
- **Too high / too low:** "{piece}: {distance} lower would put it at elbow height." (or "higher").
  - For cymbals: "{piece}: {distance} lower would save lifting your arm."
- **Turned away:** "{piece}: tilt it {angle} toward you so the stick meets it flat."
- **The kit in the room** (walls on, practice room only).
  - Text: "Move the kit {distance} {toward the back wall / toward the front wall / to the left / to the right}: in the middle of the room the low notes build up." or "…: right against a wall the low notes boom."
  - The rule (my call, from common room-setup advice):
    - Keep the drummer's head out of the middle tenth of the room's length and width (45 % to 55 %).
    - Keep every piece at least 50 cm from every wall.
    - The suggested spot is the nearest one that meets both, preferring about 38 % of the length from the front or back wall.
  - The fix changes the practice room's "From back wall" and "From left wall" settings, which move the room round the kit.

**Distances** use the kit's units at estimate precision: whole cm, or whole inches (feet and inches past 12 in), as the room tips now do. **Angles** are given in whole degrees.

**When nothing needs doing,** the list holds one line: "Your kit suits how you play it." With no throne it holds: "Add a throne so the tips know where you sit."

### Fixes

- **What a fix may change** (my call): only the piece's own position and holder settings.
  - The floor position of the floor-standing item that carries it. That is its stand, or the piece itself if it stands on the floor. The item slides along the floor toward or away from the drummer, never across the side line.
  - The holder's height, boom or arm length, and boom or arm angle and direction settings, within their allowed ranges.
  - The piece's tilt settings, for angle tips.
- **What a fix never changes:**
  - a piece's size or type, or what it is mounted on (except a swap);
  - the throne;
  - any other piece, except the two in a swap.

  When moving a stand that carries other pieces too (a rack, or a stand with two cymbals), the fix moves them with it. It counts only if none of them ends up worse off for its own importance.

  A fix never slides a floor item that carries an Every bar piece other than the one being fixed. For example, the kick drum carries the kick pedal, so a rack tom on the kick's mount is fixed through its arm settings only.
- **How a fix is found** (the builder's design within these rules). It is the smallest change, in distance moved plus settings changed, that:
  - brings the piece into its zone;
  - passes the overlap check and the walls and stage check;
  - leaves no other piece outside its own zone that wasn't before.

  If none is found within the allowed ranges, the tip has no Fix.
- **Swaps.**
  - **Cymbals and percussion:** a swap exchanges what each piece is mounted on.
  - **Toms:** a swap exchanges their mounts (or their floor positions, for floor toms).
  - **Refitting:** the two pieces differ in size, so the swap may also adjust each holder's height or boom to fit. That uses the same allowed settings and the same checks.
- **Locked pieces** get the tip text but no Fix. Below the text they show "It's locked." Fixes never move a locked holder either.
- **Pressing Fix** applies the change as one undo step, through the same store edits a hand edit uses. Fix is re-checked at the moment of pressing. If the kit changed and the fix no longer fits, nothing changes and a toast says "That no longer fits; the tips have been updated."
- **When fixes are worked out.** After a short pause in editing, as the warnings already are. Until they are ready, tips show without Fix and the "after" effort shows "…".

### The effort number

- **What it measures:** effort is the sum, over every playable piece, of its importance weight times how far it lies outside its zone. Distance is in cm past the zone edge, height in cm outside the band, and angle at about 1 cm per 2°. Weights: Every bar 4, Often 2, Sometimes 1, Rarely 0.25. These are my call; the builder may tune them and must say why in the code.
- **How it is shown:** as a whole number at the top of the Tips page, "Effort: 62", with "→ 48 after all fixes" once the fixes are ready. Lower is easier, and 0 means every piece is in its zone.
- **"After all fixes"** applies every available fix in order, each to the result of the one before, on a copy of the kit.

### The Tips page

- **Desktop:** the right panel's switch becomes **Edit | Room | Tips**.
- **Touch:** a sixth tab, **Tips**, after Room. The phone tab bar already fits six labels at 360 dp (there is a test for it). On a tablet, Tips joins the right-hand tabs.
- **Order, top to bottom:**
  1. The effort line.
  2. The tips. Each tip shows its text, then **Show** and **Fix**.
     - Show turns the camera to the piece and highlights it, as the room tips' Show does.
     - Fix appears only when a fix exists.
  3. A section titled **How often you play each piece**: every playable piece by its parts-list label, each with the four-value choice. It is ordered by side (left, middle, right), then by distance from the drummer.
- **Touch targets** are at least 48 dp, as everywhere else.
- **Works with walls off.** The Tips page works the same with the walls on or off. Only the room tip needs walls on and the practice room setting.

### The kit file, version 4

- Each playable item gains `"importance": "every_bar" | "often" | "sometimes" | "rarely"`. Items that aren't playable have no key.
- Saving always writes the key for playable items, so the kit opens the same everywhere.
- Loading a version 3 or older file gives every playable item its type's starting value.
- An unknown value, or a key on an item that isn't playable, is dropped. A playable item missing the key gets its starting value. Neither adds a load note.

## Checking it

- **Unit tests** cover:
  - the zones;
  - each tip kind, including its exact copy;
  - sides kept;
  - swaps only between like pieces on the same side;
  - fixes passing the overlap and wall checks, and taking one undo;
  - locked pieces;
  - the reach warning for Rarely pieces;
  - effort before and after;
  - the "suits how you play" and "add a throne" lines;
  - file version 4 loading v3 and v4, and refusing v5.
- **No chasing.** Starting from each starter kit, applying the top tip's fix over and over ends within 10 steps with no Fix left. No piece goes back and forth.
- **Starter kits.** Each one gives few or no tips at its starting values. This is the check used to tune the zones.
- **Speed.** Tips for the 44-piece Metal kit take about 2 ms per edit on desktop. Fixes finish within the warnings' pause.
- **Smoke run, desktop and phone layout.**
  1. Open Tips and set the ride to Every bar.
  2. A tip appears for it. Press Fix: the effort drops and nothing overlaps. Undo once and everything is back.
  3. Set the splash to Every bar and the crash to Rarely. If a swap tip appears, Fix swaps them.
  4. Turn on walls in a practice room with the kit in the middle. The room tip appears, and its Fix moves the room round the kit.
- **Pictures.** The Tips page on desktop and on a phone, checked by eye.

## What's left to the builder

- The exact height and angle figures, cited from the same ratios as the body model.
- The fix search, within the rules under Fixes.
- How long the pause is before fixes are worked out. Reuse the warnings' pause.
- Starting values for any type not named in the table.
- Tuning the zone fractions and effort weights against the starter kits, and saying why in the code.
- Where the code lives. A planning module beside `Reach` and `KitWarnings` fits the app's layout.
