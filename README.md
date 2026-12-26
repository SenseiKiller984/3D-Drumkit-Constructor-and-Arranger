# Drumkit Constructor

A desktop app for Windows and Linux to build a drum kit in 3D, true to scale,
and arrange it on a plain floor or on a stage, with walls round it if you want
to know how the room sounds.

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
- **Sound:** dynamic and condenser mics, mic stands, a drum rim clip, mixing
  consoles from 6 to 64 channels, stage boxes and DI boxes (see
  [Mics](#mics)).

Pieces mount onto each other the way real ones do: a cymbal onto a stand or
an arm, an arm onto a clamp, a clamp onto any tube. A life-size drummer
figure shows what is in reach. The app warns when a piece is out of reach,
when two pieces overlap, or when a pedal cable is too short. Warnings never
stop you from doing anything. Tell it how often you play each piece and it
suggests how to arrange the kit for less reaching, with a one-press fix.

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

### Android (phones and tablets, arm64)

The APK, `DrumkitConstructor-android-arm64.apk`, is installed straight onto
the device: it is not on Google Play.

1. Copy the APK to the phone or tablet, or download it there.
2. Open it from the Files app or the browser's downloads.
3. When Android asks, allow installing apps from that source (**Settings →
   Install unknown apps**), then choose **Install**.
4. Open **Drumkit Constructor**.

A newer APK installs over the old one only when both are signed with the
same key. One signed with a different key (such as a throwaway-key build)
needs the old app uninstalled first, which also removes its autosaved kit and
settings; kits saved through the file picker are kept. The app asks for no
permissions.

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

### On a phone or tablet

Phones (and tablets held upright) have a tab bar along the bottom, or a rail
on the right when held sideways, with **Parts**, **Edit**, **Kit**,
**Tools**, **Room** and **Tips** (the **Room** tab has a **Room** | **Mics**
switch at its top): a tab slides its panel over the 3D view, and
tapping it again, or Back, closes it. Drag the panel's handle to make it
taller or shorter. Tablets held sideways keep the parts list on the left and
Edit, Kit, Tools, Room, Mics and Tips on the right. The top bar has the file menu (☰), Undo, Redo,
View, Settings (⚙) and the warnings (⚠).

| Action | Touch |
| --- | --- |
| Add a part | Tap it in **Parts**, or hold it for a moment and drag it into the 3D view |
| Scroll a list | Swipe up or down |
| Select | Tap a piece; tap empty space to clear |
| Add to or remove from the selection | Long-press a piece (half a second) |
| Box select | Long-press empty space, then drag |
| Move a floor piece, or move a mounted piece to another mount | Drag the selected piece |
| Turn the selection | ⟲ / ⟳ above it (15°), or drag its ring |
| Duplicate or delete the selection | ⧉ / 🗑 above it |
| Orbit the camera | Drag one finger on empty space |
| Zoom | Pinch |
| Pan the camera | Move two fingers together |
| Drummer's, front, side and top views | **View** in the top bar |
| Measure | **Tools → Measure**, then tap two points |
| Close a menu, cancel a drag or measuring, close the panel, leave | Back (each press does the first that applies; the kit is autosaved) |

A keyboard and mouse plugged into a tablet work as on a computer.

Edit a selected piece's sizes, heights and angles in the properties panel on
the right (under **Edit**, beside **Room**, **Mics** and **Tips**). With nothing selected, the same
panel holds the kit's settings: floor or stage, drum riser, rug, the
drummer's height, and free sizes (which allow values beyond what is sold and
flags them in red).

## Room acoustics

**Walls** in the toolbar (in **Kit** on a phone or tablet) puts a room round
the kit. Turning it off takes the room away again and leaves the kit as it
was.

With the walls on, the **Practice room** and **Stage** buttons choose what the
room is: a small practice room (4.5 × 3.5 × 2.6 m to start with) or a hall
round the stage (20 × 12 × 6 m). Each setting keeps its own room: switching
back brings back the size, the kit's place, the materials and the panels and
bass traps you gave it there, each where you left it. The hall's panels never
land in the practice room, and the practice room's never go up in the hall.
The hall still grows to fit round a bigger stage.

### The Room tab

Open it with **Room** above the properties panel, or the **Room** tab on a
phone or tablet. Set the room's length, width and height, where the kit stands
in a practice room, what the floor, ceiling and each wall are made of, how
hard you play and, on a stage, how full the audience is. The results follow at
once:

- **Ringing** for low, middle and high notes, beside the range that suits
  drums, with a note when it is too long or boomy.
- **Booms:** the low notes the room's size favours, and where they bunch up
  or leave gaps.
- **Loudness** at your ears, or in the front, middle and back rows of the
  hall.
- **A verdict on mics:** in a practice room, how loud the kit is at your ears
  and whether to wear hearing protection; on a stage, whether you need mics.
- **Tips** for where a dampener would help. **Show** turns the camera to the
  spot, which is outlined on the wall, ceiling or corner, and **Add** puts the
  piece there.

These are estimates from standard room formulas, not a measurement. Dampeners
change how the room sounds, not how much sound gets out.

### Dampeners

There are three, in the catalog's **Room** section while the walls are on, or
added from a tip:

- **Wall panel** and **ceiling panel:** 60 × 60, 60 × 120 or 120 × 120 cm,
  5 or 10 cm thick. A panel dragged from a wall onto the ceiling, or the other
  way, becomes the other kind.
- **Bass trap:** stands in a corner, floor to ceiling or 120 cm tall, with a
  triangular or rounded front.

Drag a panel to slide it along the walls and ceiling, or a trap from corner to
corner. While the walls are off they are put away, and come back where they
were, or as near as the room allows, when you turn the walls on again.

A wall or ceiling fades away when the camera is behind it, so it never hides
the kit.

## Arrangement tips

The app can suggest how to arrange the kit so the pieces you play most are
the easiest to reach. The tips are for the drummer on the first throne, at
the drummer height set for the kit.

### How often you play each piece

Every piece you strike has one of four settings: **Every bar**, **Often**,
**Sometimes** or **Rarely**. Each type starts at a usual value: the snare,
hi-hat and bass drum pedal every bar, the ride often, toms and crashes
sometimes, and splashes, chinas and effects rarely. Change it under **How
often you play it** in a piece's **Edit** panel, or in one place on the
Tips page. It is saved with the kit.

The more often you play a piece, the closer it should be:

- **Every bar:** close, in front of you, the drums about at elbow height.
- **Often:** a little further out, the drums still about at elbow height.
- **Sometimes:** anywhere within comfortable reach.
- **Rarely:** may sit a little past easy reach.

Every bar and Often drums and pads, and the ride and hi-hat, should also face
you: one tilted away by more than about 25° gets a tip. A pedal should sit in
front of your hip.

### The Tips page

Open it with **Tips** above the properties panel, or the **Tips** tab on a
phone or tablet. It works the same with the walls on or off. From the top:

- **Effort:** one number for how much reaching the kit asks of you, weighted
  by how often you play each piece. Lower is easier; 0 means every piece is
  where its setting asks. Once the fixes are worked out (a moment after each
  change; "…" until then) it also shows what the number would be after all
  of them.
- **The tips,** biggest first, up to eight. A tip says a piece is too far for
  how often you play it, too high or too low, or tilted away from you; that a
  pedal should come further forward, in front of your hip; or that a piece
  you play less has a better spot than a like piece you play more, on the
  same side, so the two should swap. Like pieces are drums of the same type
  (rack tom and rack tom, floor tom and floor tom), any two cymbals but the
  hi-hat and clash cymbals, any two percussion pieces, and pads of the same
  kind. A tip never moves a piece to the other side of the snare, so it suits
  any lead hand and any way of playing. Changes under 3 cm or 3° get no tip,
  but a piece the reach warning names always gets one: with more than eight
  tips, those come first, so only a kit with more than eight warned pieces
  leaves one out.
  - **Show** turns the camera to the piece and highlights it.
  - **Fix** makes the smallest change that does it: the stand slides toward
    you (or, for a pedal, forward), a holder's height, length or angle is
    set, a floor tom's legs are set, the piece is tilted toward you, or the
    two pieces of a swap trade places. A fix changes only the piece's own
    stand, holder or legs (or the two in a swap), never puts pieces through
    each other or through a wall, never leaves a stand half off a stage deck
    or on two levels, and one Undo takes it back. A tip without a clean
    fix shows no Fix: it is advice only. A locked piece's tip says "It's
    locked." instead.
- **How often you play each piece:** every piece with its setting, left to
  right and nearest first.

A kit with nothing worth changing gets one line: "Your kit suits how you
play it." Without a throne the page asks you to add one.

With the walls on round a practice room, one more tip says where the kit
should stand: out of the middle of the room, where the low notes build up,
and not right against a wall, where they boom. Its **Fix** moves the room
round the kit, when that leaves every piece inside the walls; otherwise the
tip is advice only.

## Mics

Mic the kit for a gig or a recording: see which mic goes where, how each is
held, what it plugs into and what to buy. The app doesn't simulate sound.

### The Sound catalog

The catalog's **Sound** section has three groups, all true to size:

- **Microphones:** **Kick drum mic**, **Instrument mic**, **Clip-on drum mic**,
  **Vocal mic**, **Pencil condenser** (12–21.5 cm long) and
  **Large-diaphragm condenser**.
- **Mic stands & clips:** **Mic stand, round base**, **Boom mic stand**,
  **Short boom mic stand**, **Overhead boom stand** and **Drum rim clip**,
  which clamps a mic to a drum's hoop. A rim clip or a clip-on drum mic fits
  snares and side snares, toms (rack, floor, tube and roto), timbales, the
  cocktail and gong drums, congas, bongos, the cuíca, caixa, repinique
  and surdo, and marching drums. Other drums, the bass drum among them, take
  only stands.
- **Consoles, stage boxes & DI:** **Mixing console**, **Stage box** (8, 16, 32
  or 48 inputs) and **DI box** (mono or stereo, for the drum module or
  multi-pad). A console has 6, 8, 12, 16, 24, 32, 48 or 64 channels (tracks):
  a small desk on an X-stand up to 16, a digital console on a road case from
  24.

### Plugging in

Every mic, DI box and sub-kick has **Plugged into** (a stage box, a console or
**Not plugged in**) and **Input** in its **Edit** panel. A stage box has
**Console**, the console it feeds, and a DI box has **Source**, the piece it
takes its line from. A mic added by hand plugs itself into the first free
input of the nearest stage box, or of the nearest console if there is no
stage box with room.

Cables are drawn from each mic down its stand or drum and along the floor to
its input, and from a stage box along the floor to its console (the digital
snake).

### Mic up the kit

Open the **Mics** page with **Mics** above the properties panel, the **Mics**
tab on a tablet held sideways, or the **Room** tab's **Room** | **Mics** switch
on a phone or a tablet held upright. The Room tab's verdict also has a
**Mic up the kit** button that opens it, when it says mics are needed.

Choose **Every drum** or **Basics: kick, snare and two overheads**, tick
**Vocal mic for the drummer** if you want one, and press **Mic up the kit**.
It places the mics with their stands and clips, plugs them in and reports
"Placed 11 mics.", for example. One Undo takes it all back.

- **Bass drum:** a kick drum mic on a short boom stand outside the front head.
- **Snare and side snare:** an instrument mic on a rim clip.
- **Toms,** roto toms, timbales (one mic for the pair), the cocktail and gong
  drums: a clip-on drum mic on the hoop. Each tube of tube toms gets its own
  and counts as a tom of its own.
- **Hi-hat:** a pencil condenser on a boom mic stand. A hi-hat on a closed
  hi-hat arm is left to the overheads.
- **Two overheads:** pencil condensers on overhead boom stands, above the
  cymbals, the same distance from the snare. They also cover cymbals, chimes
  and small percussion.
- **Hand, world, orchestral and marching drums:** an instrument mic on a short
  boom stand, or a taller one for a high head.
- **The drum module and multi-pad:** a stereo DI box each. Pads get no mic.
- **Basics** mics every kick and the snare nearest the throne, and places the
  two overheads, the DI boxes and, if ticked, the vocal mic. Other snares and
  side snares get no mic.

It keeps the mics that already pick something up, so pressing it again only
fills gaps. It also plugs in every mic, DI box and sub-kick that isn't plugged
in, old or new, so a mic you unplugged on purpose is plugged in again. It
never changes a locked piece: lock a mic to keep it unplugged. A spot is used
only if it passes the same checks as a change made by hand, with nothing where
the sticks come down or a cymbal swings, and on a stage no stand half off the
riser or with its legs on two levels. A piece with no such spot is left out
and named: "No clean spot for: …".

In a practice room or on the floor, the mics plug straight into a console 1 m
out from the kit on the drummer's left, level with the throne. If that spot
isn't clean, it tries the right, then behind the throne, then the same three
0.5 m out, then in front of the kit. On a stage they plug into a stage box at
the side of the stage, and a digital snake runs to a console on the audience
floor, at front of house. A console or stage box with no clean spot is left
out and named. One already in the kit is reused, and made bigger if needed.

### The input list

The page shows what is used, such as "12 of 16 console channels · 12 of 16
stage box inputs", and one row per mic, DI box and sub-kick under the headers
**In**, **Picks up**, **Mic**, **Held by** and **Cable**. What a mic picks up
follows from where it points, so it changes if you move things. Two snares
are "Snare 1" and "Snare 2", nearest the throne first, and the same goes for
kicks, side snares, hi-hats and rides; toms go by size, "Tom 1" the smallest.
A row that isn't plugged in shows "—" and "not plugged in". Press a row to
select that piece and open it in **Edit**.

### Cables in the parts list

The parts list counts the mics, stands and consoles like any other piece, and
the cables by kind and standard length: "XLR mic cable, 5 m", "Digital snake
(Cat5 / fibre reel), 30 m" and "Instrument cable, 3 m" (in feet for a kit in
inches). A stereo DI box takes two inputs, so it counts two XLR mic cables and
two instrument cables. The copied, CSV and text versions also have the **Input
list**.

### Mic warnings

These join the other warnings:

- "14 inputs, but the console has 12 channels."
- "Two cables in input 5 of the stage box." (or "of the console")
- "Input 20 isn't on the 16-input stage box." (or "… the 16-channel console.")
- "Snare mic is where the sticks come down."
- "Ride cymbal 20 in can swing into the Hi-hat mic."

Mics and their stands count in the kit's footprint; consoles, stage boxes and
DI boxes don't.

## Stage

Put the kit on a stage built from real stage decks, true to size, with the
stairs, wings, truss and roof a show needs, and get the stage pieces in the
parts list.

### Three settings

**Floor**, **Stage** and **Outdoor** in the toolbar (or the **Setting** row
in the kit's settings: the properties panel with nothing selected, or the
**Kit** tab on a phone or tablet) choose where the kit stands:

- **Floor:** a plain floor, or with the walls on a practice room (the
  button then reads **Practice room**). A drum riser here is a simple box.
- **Stage:** an indoor stage. With the walls on it stands in a hall, which
  grows to fit: drag a deck past a wall and the wall moves out round it. A
  stage slider stops where the stage still fits in the hall with room for
  its stairs, so in a 12 m hall the widest stage with stairs is 10 m, and
  says "The stage stops at the hall's walls. Widen the hall on the Room
  tab."
- **Outdoor:** a stage on a tarmac pad in a field, by night or by day
  (**Time of day**), with the crowd reaching out in front of it (**Crowd
  reaches**, 5–150 m). There are no walls outdoors.

Stage and Outdoor each keep their own stage settings: switching between them
brings back the ones you left there.

### Built for you and Deck by deck

**Build** on the kit's settings chooses how the stage is made:

- **Built for you** (to start with): set **Stage width**, **Stage depth**
  and **Stage height**, and the decks are laid out for you, the way crews lay
  them, with no join running on from one row into the next. The switches
  add **Stairs** (on to start with), a **Loading ramp** on the back edge and
  two **PA wings**, one each side at the front; outdoors **Roof canopy**
  puts a roof over the stage and its wings. A stage deck can't be moved on
  its own here: it says to choose Deck by deck.
- **Deck by deck:** the stage is yours to change. The first time, the stage
  that was built for you becomes your own, as it is. Add decks, stairs, a
  ramp, a loading dock and wings from the catalog's **Stage** section (its
  **Decks** and **Steps & ramps** entries are only on Deck by deck), drag
  them, turn them or delete them. **Start again from the sliders** lays
  the sliders' stage out again in place of yours; one Undo brings yours
  back. Switching back to Built for you puts your layout aside, and Deck by
  deck brings it back.

**Deck top** (black paint, carpet or phenolic hexa) and **Skirt** (a black
cloth skirt hung round the stage's open edges, on to start with indoors)
work either way. A marker runs along the stage's front edge.

### Decks and the grid

**Deck set** chooses the decks: **Metric** (2 × 1 m, 1 × 1 m, 2 × 0.5 m
and 1 × 0.5 m) or **Imperial** (8 × 4 ft, 4 × 4 ft, 8 × 2 ft and 4 × 2 ft).
The stage's width and depth snap to the set's grid, a metre or 4 ft at a
time: 2–20 m across and 2–15 m deep (8–64 ft across and 8–48 ft deep in
imperial), and 0.2–2 m high. Choosing the other deck set rounds the
stage's and the riser's sizes up to its grid, never down, so the kit stays
on them (an 8 ft riser becomes 3 m). Until the kit first has a stage, its
deck set follows its units: imperial for inches, metric for cm. After
that, inches and cm only change how sizes are shown.

A deck dragged or turned goes edge to edge with the decks near it: its edges
go to the nearest edges of other decks within 15 cm, and it turns to the
nearest quarter turn. Decks can't overlap by more than 1 cm. Each deck
stands on legs down to whatever is under it: the ground, or a lower deck.
Legs under 2 cm are left off; from 1 m a deck gets a cross brace on each
long side, and over 1.5 m scaffold uprights braced on all four sides. The
parts list counts the decks by size and top, their legs and uprights (cut
to the next 5 cm) and their cross braces.

### The drum riser

**Drum riser** on the kit's settings puts the kit up on a riser. On a stage
it is built of decks (carpet topped) on top of the stage: set its width and
depth (1–4 m, or 4–12 ft in imperial, on the grid), its height (0.1–0.8 m)
and where it stands (**Riser left/right** and **Riser front/back**). It
always stands on what is under its middle, so raising, moving or taking
away a deck there carries it up or down. Built for you keeps the whole
riser on the stage: left/right and front/back stop where its decks reach
the stage's edge, and the rows show where they stopped. Its decks follow
its settings, Deck by deck too: change the riser on the kit's settings,
not deck by deck.

### Stairs, ramp, dock and wings

- **Stairs** climb from the ground to a deck's edge, with as many steps as
  the height needs. Built for you puts them against the left edge, a
  quarter of the depth back, or the next place round the stage clear of
  the ramp, the wings and the kit.
- **Loading ramp:** a ramp up to the back edge for gear.
- **Loading dock** (from the catalog): a raised platform at the edge, with a
  plate that bridges to a truck.
- **PA wings:** platforms beside the stage at its height for the speakers;
  Built for you makes them 2 × 2 m, their fronts flush with the stage's.

Placed by hand, stairs, a ramp and the dock go to the nearest free edge
(within 50 cm) facing in, and stairs and a ramp take that deck's height; a
wing's side goes flush with an edge. Stairs and ramps can't overlap other
stage pieces, and the kit can't go through them: a drum or a stand can't
be put or dragged into their footprint, from the ground up to the deck they
climb to (their handrails left out), nor they onto the kit.

### Truss, towers, hoists, the canopy and scrims

All in the catalog's **Stage** section:

- **Box truss** (0.5, 1, 2 or 3 m long) at a **Trim height** of 1–15 m,
  and **Truss corners** joining it two, three or four ways. A truss end
  placed near another goes flush against it (within 30 cm).
- **Truss tower** (2–10 m): stands on the ground beside the stage; a truss
  placed against it is carried on its sleeve, which follows the truss's
  height.
- **Chain hoist** (500 kg or 1 t) on a truss: its chain reaches up to the
  hall's ceiling indoors, or outdoors to the roof canopy's grid. Outdoors
  with no canopy over it, a hoist on a truss whose end sits in a tower's
  sleeve block (no higher than the tower's top less the block) hangs from
  that block, its chain running to the block's top, and its load is on
  that tower. The parts list counts its chain in whole metres.
- **Roof canopy** (outdoors only, one per kit): Built for you sizes it round
  the stage and its wings, 0.6 m past them on every side and 6 m clear, and
  hangs a black mesh scrim on its back and sides, except where stairs or a
  ramp come through. Deck by deck you can move it and set its size.
- **Scrim wall** hung from a truss or one of the canopy's walls: **Mesh
  (windwall)**, **Solid (vinyl)** or **Drape (heavy cloth)**, 1–24 m wide
  with a 1–10 m drop.

The truss can't go through the stage, the hall's ceiling or the canopy's
roof.

### Outdoor sound

Outdoors the **Room** tab has no room to set: there are no walls to ring or
boom, only **How hard you play**. It shows how loud the kit is at your ears
and in the front, middle and back of the crowd, whether you need mics, and
what the stage bounces back at your ears: the canopy's roof and its back
wall, each with how many dB it adds, or "Open air: nothing bounces back."
A solid back wall that adds 1 dB or more, about when your back is half a
metre from it, gets a tip: a drape or a mesh scrim there would soak most of
it up, and its **Fix** hangs a drape there instead. The note under the
results says what these are: estimates from standard formulas, not a
measurement.

### Stage warnings

A move the stage can't take is refused with a short message, and the piece
stays where it was:

- "Decks can't overlap." or "Stairs and ramps can't overlap other stage
  pieces."
- "Choose Deck by deck on the Kit tab to move a single deck." (Built for
  you lays the decks out.)
- "This piece is built for you from the stage settings on the Kit tab. To
  change it by hand, choose Deck by deck." (the stairs, ramp and PA wings
  Built for you lays out; their Edit page says so above their settings.)
- "The riser is built from its settings on the Kit tab."
- "The roof canopy sizes itself round the stage in Built for you. …",
  "The kit already has a roof canopy." and "The roof canopy is for the
  Outdoor setting."
- "The truss would go through the ceiling." (or "the roof", or "the
  stage"), "A truss tower stands on the ground, not on the stage." and
  "Outdoors a chain hoist hangs from the roof canopy's grid or a tower's
  sleeve block."

These join the other warnings, which never block anything:

- "The floor tom's legs stand on two levels.": its legs reach from one top
  onto another, such as half on the riser.
- "The floor tom is half off the stage.": some of its legs are over the
  edge.
- "The drum riser is half off the stage.": some of its decks hang past the
  edge of what is under them (a riser wider than the stage, or one moved
  past a deck's edge Deck by deck).
- "The chain hoist goes through the ceiling.": in a hall whose ceiling was
  lowered onto the rig.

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
  and their zips in `build/dist/` (and the Android APK, below)
- The smoke test also drives the app with made-up touches in the phone and
  tablet layouts (`--touch`), and `GODOT=/path/to/godot tools/shot.sh
  --touch-layouts` saves a picture of each layout in `build/shots/`
- One picture: `GODOT=/path/to/godot tools/shot.sh out.png --kit="Rock 5-piece"
  --view=front`, with `--stage` for the stage, `--walls` for the room's walls,
  or `--walls=tips` to also add the pieces of the first two tips. `--micup` or
  `--micup=basics` presses **Mic up the kit** first, and `--mics` opens the
  Mics page

### The Android APK

The Android build needs the Android SDK and Godot's Android export
templates. On Linux, with a JDK 17 or newer installed:

1. `tools/android-setup.sh` installs the SDK command-line tools,
   platform-tools, build-tools 36.1.0 and the android-36 platform in
   `~/android-sdk`, and the Android templates next to Godot's others, and
   points Godot's editor settings at the SDK and the JDK. Running it again
   skips what is installed.
2. `GODOT=/path/to/godot tools/export.sh` then also writes
   `build/dist/DrumkitConstructor-android-arm64.apk`, signed and checked
   with `apksigner verify`. Without the Android tools it builds Windows and
   Linux and says so.

To sign with your own key, so each new APK installs over the last, set:

```bash
export DRUMKIT_KEYSTORE=/path/to/drumkit-release.keystore
export DRUMKIT_KEYSTORE_USER=drumkit   # the key's alias
export DRUMKIT_KEYSTORE_PASS='the keystore password'
```

Make such a key once with
`keytool -genkeypair -v -keystore drumkit-release.keystore -alias drumkit -keyalg RSA -keysize 2048 -validity 10000`,
and keep it and its password safe, outside the repository: later updates
need the same key. Without these variables the APK is signed with a
throwaway key in `build/android/`, with a warning. Each build's version code
is the number of commits, so a newer build always counts as an update.
`docs/android-checklist.md` lists what to check on a real device.

Every push runs the same steps in GitHub Actions
(`.github/workflows/build.yml`). Pushing a `v*` tag also attaches both zips
to a GitHub release. The Actions runners have no Android tools, so
they skip the APK.

All geometry and textures are generated in code. The project has no
third-party models, images, fonts or addons.
