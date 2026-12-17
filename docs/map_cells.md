# Pink Neon - Map Cells

## Build your own cell in Godot

Open `res://Cell_Workshop.tscn` in the FileSystem dock and press **F6** (Run Current Scene).
You can create, test and save the entire layout here without writing code.

1. Start with the blank **7 × 7** for complete control over a whole map piece.
   **New** also offers 3 × 3, 3 × 6 and 6 × 3 drafts. In runs these get extra ground and a light wall to fill the 7 × 7 plot.
   **Open / Copy** reopens saved designs or copies one of the built-in layouts.
2. Select a floor on the left and drag to paint. **Rotate** changes the next stroke.
   **Fill floor** repaints every tile. Right-click to finish painting.
3. Pick an object and click to place its base. Shift-click to place several.
   **Working lights** affect gameplay. **Climbable** has functional stairs and ramps.
   Click a flat platform to mount a working light at its height. Hold **Alt** to place it on the street below.
   Mounted lights affect characters on the same level and leave the route underneath clear.
   **Details** can be walked over. Decorative lights and structures are scenery.
4. Drag an object or its base dot to move it. For overlapping objects, select one in
   the **Objects** list. Use **Collision** to see blocked ground. Scroll to zoom,
   middle-drag to pan, and choose **Free move** in the snap menu for fine placement.
   Right-click an object in Move mode to delete it. Ctrl+Z undoes, Ctrl+Y redoes.
5. Use **Set start** to place the turquoise marker on open ground. **Playtest** lets
   you walk with WASD. Press Esc or click **Stop playtest** to return.
6. Name the layout, select a run theme and click **Save draft** (Ctrl+S) before
   stopping the scene. Files live in `res://cells/` and end in `.cell.tres`.

**Add to runs** checks the layout, measures its open edges and makes it eligible for
random selection in the chosen theme the next time you launch the game with F5.
A full 7 × 7 needs a working light, some cover and a clear exit. Use 7 × 7 for full control of the edges.
Later draft edits stay separate until you choose **Update in runs**. **Remove from
runs** keeps the draft. **Save copy** starts a separate draft with a new identity.

## Terrain and collision

- **Street kit** pieces and modular elevation turn in 90° steps. Press **R** to turn
  forward, **Shift+R** to go back, or hold **Shift** while scrolling. Flat sprite
  props have two facing directions. Their lettering stays readable.
- Turn on **Repeat** to keep the current brush and direction after placing it.
- **Solid collision** switches a selected street piece or ordinary scenery prop
  between solid and decorative. Terrain bases follow their orientation.
- Press **B** or choose **Draw box** and drag to draw an independent solid footprint.
  Click once for a short box. Select its center dot to move, rotate or delete it.
  A box stays where you put it when you move the art. It only appears in the editor.
- Older six-tile square drafts open on a larger plot. Check the new center guides
  before publishing an old layout with raised edges.

## Expanding the map

After clearing a wave, press **E** at the cyan exit on odd rounds or open the chip
chest on even rounds. You can explore and shop first. When the expansion map
opens, click a site or use the arrow keys to inspect its cell. Each open site
offers one cell whose elevations match its neighbors.

## Special terrain

Choose **Special terrain** in the object palette, place a machine and leave room to
walk up to its base. Press **E** to interact and **Esc** to close the menu. If a
chest or exit is also in reach, **E** continues the run and **B** opens the machine.
Shopping pauses the action. A dimmed machine is spent for this run.

**Playtest** starts you with 100 Scrap and sample chips. You can try the fights
immediately. Lighting changes apply to the current cell, **Keep running** opens
a sample chest and the bounty starts a practice fight. Stopping the test clears
rewards and upgrades.

Use **Add to runs** to include the cell in its theme. Built-in cells offer a random
station in round 2 or 3 and every 2–3 rounds afterward. The card shows its name in
gold. Workshop cells keep their own machines. Choosing one defers a pending random
station until the next expansion.

In F5 runs you start with 20 Scrap and collect 5 more by walking over
each enemy drop. Clear the regular wave before triggering a vault or beacon.
Use the exit or chest after the optional fight. Next-round choices are unavailable
on the last round.

| Station | Effect in a run |
| --- | --- |
| Microchip Vending Machine | Buy one of three chips for 15 Scrap. Each reroll costs 3. |
| Generator | Overload it to leave at most one working light next wave, or keep it running for one extra choice in the next chip chest. |
| Light Tuner | Choose the color of the next piece's working lights for one round. |
| Vault | Defeat the guards and spend a total of 8 seconds in the ring for a rare chip. |
| Elite Beacon | Defeat one Overseer for a rare chip. |
| Bounty Board | Clear the next wave without dashing or in under 40 seconds, according to the contract you accept, for a rare chip. |
| Chip Fence | Sell a chip for 8 Scrap or fuse two of one color into a different chip of that color. Repeatable. |
| Augment Rehab | Swap one augment for a choice of three for 10 Scrap, or pay 15 to shorten its cooldown by 20%. |
| Equipment Workbench | Level 2 costs 15 Scrap and shortens cooldown by 20%. Level 3 costs 25 and adds a second charge and a color bonus. |
| Slot Machine | Spend 6 Scrap for one spin. Equal chances of a chip, a corrupted chip, 35% healing or an equipment upgrade. A full prize category pays 12 Scrap. |

Challenge rewards draw from the unowned chips in `StationHub.RARE`. Completing
that set changes further challenge payouts to 30 Scrap each.

## Modular elevation

The run library contains 633 plots across nine themes. Each plot covers 7 × 7 tiles.
There are 624 elevated configurations and a flat court for each theme.

Read the digits in **front-left, front-right, back-left, back-right** order.
A height code of **2041** means L2, street, L4 and L1. The corresponding binary
signature is **1011**. Search either code in **Open / Copy**. Each level adds 54 pixels.

- With **Grid** on, the mint marks show the one-tile connection slots. Use tile index 3
  along the edge, counting from zero. Keep the whole slot clear.
- Press **R** to turn a piece. Join flat decks at equal heights and use **Level links**
  between tiers. Connect each route to ground with a ramp or stairs.
- **Collision** shows linked edges. **Playtest** shows the current height.
- Select a platform or level link and toggle **Walk underneath** to open a street-level passage.
- In a run the pink diamond shows exactly where the card will go. The colored lines
  trace elevated routes. Every touching side must match, including inside corners.

The generator lives in scripts/map/cell_network.gd. Run tests/test_cell_network.gd
to check all signatures, heights, widths, routes and seam crossings. The longer
tests/test_cells.gd checks actual floor clearance, enemy navigation and player movement.

## Historical design notes

The following notes describe earlier layouts and design ideas. The current run uses the modular library above.

> **Update (round 3): the cell library - 88 cells, 8 themes.** Pictures: `docs/cell_previews/v3_*.png`
> (all existing art; the script is a preview only, nothing in the game uses it yet).
>
> **Cell shapes**
> - **Square** 3 x 3 tiles.
> - **Long** 6 x 3 or 3 x 6. These are two different cells, not one rotated: walls and props face
>   the camera properly in each.
> - **Landmark** 6 x 6: a whole piece on its own, built around one building or a bridge.
>
> **How a piece (6 x 6) is filled:** 4 squares, or 1 long + 2 squares, or 2 longs, or 1 landmark.
> All cells in a piece come from one theme. With 10+ squares and 4 longs, a theme makes over
> 10,000 different pieces.
>
> **Edges:** cell edges stay at ground level. A wall or fence on an edge blocks that edge. Gutted
> Rooms block their two back edges. A piece may attach only where it touches an open edge.
>
> | Theme | Squares | Longs / landmarks |
> |---|---|---|
> | Back Alley (15) | Dumpster Corner, Brick Wall, Trash Heap, Back Door, Fenced Lot, Graffiti Nook, Barred Window, Barrel Fire, Puddle Pocket, Gated Yard, Can Row | Alley Lane 6x3, Fire Door Run 3x6, Fence Line 6x3, Dumpster Row 3x6 |
> | Neon Street (13) | Lamp Island, Crosswalk, Bus Stop Corner, Roadblock, Dead Lamp, Bike Racks, Bollard Row, Rail Corner, Roadworks | Avenue 6x3, Barricade Line 3x6, Bus Stop 6x3, Neon Row 3x6 |
> | Loading Yard (12) | Crate Stack, Barrel Corner, Pallet Lane, Power Corner, Barrier Pen, Forklift Lane, Crate Maze, Gate Post | Dock Front 6x3, Ramp Run 3x6, Stair Tower 6x3, Container Row 3x6 |
> | Rooftops (14) | AC Block, Stair Platform, Roof Shed, Skylight, Parapet Edge, Duct Run, Roof Hatch, Solar Deck, Antenna Mast, Access Hut | AC Farm 6x3, Lookout 3x6, Parapet Run 6x3, Shed Row 3x6 |
> | Concrete Works (13) | Planter Block, L-Wall Corner, Pillar Row, Raised Deck, Block Maze, Rail Ledge, Ramp Deck, Barrier Wall | Stair Terrace 6x3, Wall Run 3x6, Colonnade 6x3, Low Wall Maze 3x6, Grand Stairs 6x3 |
> | Catwalk Works (8, new) | Scaffold Tower, Small Platform, Corner Gantry, T-Junction, Beam Brace | Gantry Run 6x3, Tower Lane 3x6, Scaffold Yard 6x3 |
> | Gutted Rooms (8, new) | Bar, Kitchen, Living Room, Office, Bathroom, Entry Hall, Stairwell, Utility Room (room in the back corner, open floor in front) | - |
> | Landmarks (5) | - | Garage, Fire Escape, Balcony House, Rooftop Deck, Under the Bridge (all 6x6) |
>
> Scale note: the dock, ramp, metal/concrete stairs and the buildings are shown at their real
> in-game size, which is why they only fit in long or landmark cells.

> **Update (round 2):** cells are now **3 x 3 floor tiles** (a piece = 6 x 6). Heights stay
> **inside** a cell (a platform with its own stairs); every cell's edges are at ground level so
> cells always connect. Each cell has a **focus**: CENTRE (the big thing in the middle), CORNER
> or SIDE. Pictures: `docs/cell_previews/v2_*.png` (made from art already in the project; the
> little character in each cell shows the size).
>
> Round-2 cells (all existing art):
> - Back Alley: Dumpster Corner (corner), Brick Wall (side), Trash Heap (centre), Back Door (side), Fenced Lot (corner)
> - Neon Street: Lamp Island (centre), Crosswalk (side), Bus Stop Corner (corner), Roadblock (centre)
> - Loading Yard: Crate Stack (centre), Dock Side (side), Barrel Corner (corner), Pallet Lane (side)
> - Rooftops: AC Block (centre), Stair Platform (corner, raised), Roof Shed (side), Skylight (centre), Parapet Edge (side)
> - Concrete Works: Planter Block (centre), L-Wall Corner (corner), Pillar Row (side), Raised Deck (centre, raised)
>
> The rest of this file is the first draft (5 x 5 cells) - kept for the special cells, credits and art list.


The player builds the map during the run.

- **Cell** = 5 x 5 floor tiles (about 640 px across, roughly half a screen).
- **Piece** = 2 x 2 cells (10 x 10 tiles). Round 1 starts on one piece.
- Between city waves, choose an open site to add its cell.
- **No rotation**: pieces always face the way they were drawn.
- Next round's enemies spawn in the new piece.
- Rounds 10, 20, 30, 40 and 50 take place in dedicated boss arenas.
- **Credits** drop from enemies and are spent at Shop cells.

---

## How a piece is made

Each piece on offer = **4 cells from one theme**, picked at random from that theme's cells,
plus sometimes **1 special cell** in place of a normal one. So ~24 normal cells + 6 special
cells can make hundreds of different pieces.

Rules that keep pieces fair:
- The **outer edge** of every cell is walkable except where its map shows a wall - so a piece
  attached "anywhere" is always reachable.
- At most **1 special cell** per piece, and the 3 offered pieces are **3 different themes**.
- Every piece has at least **one light** and at least **one bit of cover**.

Map key used below (each cell is 5 x 5):

```
.  open floor          #  solid (wall, building corner, big prop - blocks movement and shots)
h  half wall (cover, vaultable)   c  crates / barrels (cover)   =  jersey barrier (cover, vaultable)
L  street lamp         b  betty (short light)    f  floor light    w  wall light
~  puddle (cosmetic)   S  stairs up              P  raised platform / landing
D  dumpster            x  hazard (sparks / steam vent)
```

---

## Themes

| Theme | Feel | Floor | Uses art you already have? |
|---|---|---|---|
| **Back Alley** | tight, grimy, short sightlines | wet concrete, puddles | yes - fences, dumpsters, trash, wall lights |
| **Neon Street** | wide, open, long lanes, lots of lamps | asphalt, crosswalk stripes | yes - road tiles, street lamps, jersey barriers |
| **Loading Yard** | industrial, crates, a raised dock | metal plates | yes - loading dock, crates, barrels, floor lights |
| **Night Market** | busy, stalls everywhere, colourful | patterned tiles | **new art** - stalls, awnings, string lights, planters |
| **Rooftops** | high up, AC units, skylights | gravel / roof slabs | **partly** - roof details exist (AC units, vents, skylight, turbine); need a parapet edge |
| **Lumen Works** | clean lab, light emitters everywhere | glossy lab floor | **new art** - server racks, emitter columns, glass partitions |

---

## Normal cells (4 per theme = 24)

### Back Alley
1. **Dumpster Row** - a lane with cover on both sides. Good for ambushes.
   ```
   D . . . D
   . . ~ . .
   . . . . .
   . . ~ . .
   D . w . D
   ```
2. **Dead End** - one side fenced off. A safe corner or a trap.
   ```
   # # # # #
   . . c . #
   . . . . #
   . h . . #
   . . b . .
   ```
3. **Puddle Crossing** - open and dark, one betty in the middle. A "dark pocket" for Darkwalker / Nightcrawler builds.
4. **Fire Escape Foot** - stairs up to a small landing (shooting position).
   ```
   . . P P #
   . . S P #
   . . S . .
   c . . . .
   . . . h .
   ```

### Neon Street
5. **Crosswalk** - wide open road, two lamps. Long sightlines favor snipers.
6. **Barricade Line** - a row of jersey barriers across the road; vault over them.
   ```
   L . . . .
   . . . . .
   = = . = =
   . . . . .
   . . . . L
   ```
7. **Bus Stop** - a shelter with a betty and benches (low cover).
8. **Broken Lamp Corner** - lamps that start already broken. Darker street cell.

### Loading Yard
9. **The Dock** - the raised loading dock (you have this art). High ground with a ramp.
   ```
   P P P . .
   P P P . .
   S S . . c
   . . . . c
   f . . . .
   ```
10. **Crate Maze** - crate stacks making short lanes. Close-range fights favor Execution.
    ```
    c . c . c
    . . . . .
    c . c c .
    . . . . .
    . c . . f
    ```
11. **Forklift Lane** - long open strip with floor lights on one side.
12. **Barrel Fire** - a burning barrel (hazard) in the middle, crates around it.

### Night Market (new art)
13. **Stall Row** - two rows of stalls with a walkway between. Stalls block movement, awnings are just looks.
14. **Food Court** - tables and stools as low cover, string lights overhead (lots of small coloured lights).
15. **Lantern Square** - open middle, a lantern pole that's a coloured light (cycles colours like lamps).
16. **Back of the Stalls** - crates, tarps, one wall light. Darker, a flanking route.

### Rooftops (partly new art)
17. **AC Field** - big AC units as hard cover (you have AC art from the building roofs).
18. **Skylight** - a skylight in the middle that blocks movement; you circle around it.
19. **Antenna Mast** - a mast with a red wall light; a good spot to fight from.
20. **Ledge** - one side is the roof edge (a parapet wall); tight against the drop.

### Lumen Works (new art)
21. **Emitter Hall** - three tall light emitters (coloured lights) in a row. Very bright: Pink builds love it, everyone else is careful.
22. **Server Racks** - rows of racks as hard cover, cold blue light.
23. **Glass Office** - glass partitions (block movement, not shots). Shoot through, walk around.
24. **Coolant Leak** - steam vents (hazard: damage over time) with a clear path through.

---

## Special cells (replace one normal cell in a piece)

| Special cell | What it does | How often | Art needed |
|---|---|---|---|
| **Shop** | Spend credits: a random chip (cost goes up each buy), a heal, or **reroll the next piece choice**. | ~1 in 5 pieces | vendor kiosk / black-market chip stall with a shutter and holo-sign |
| **Med Bay** | Walk in: full heal, once. | ~1 in 6 | clinic booth with a green cross, a cot or pod |
| **Chip Shrine** | Interact: +1 toward one colour's synergy (the shrine's colour). Doesn't take a chip slot. | ~1 in 8 | a terminal / altar holding a glowing microchip, **6 colour versions** |
| **Lumen Relay** | Every light in this piece and the pieces touching it is stronger; you can switch it to "friendly" for a round with E. | ~1 in 8 | a power pylon / transformer with cables and the Lumen logo |
| **Elite Den** | When this piece's round starts, an extra elite is locked in the cage and released; beating it drops a **second chest**. | ~1 in 8, never round 1-2 | a caged pit / gated arena with warning stripes and floodlights |
| **Data Cache** | Interact: see all 3 piece choices for the **next two** rounds, and a handful of credits. | ~1 in 10 | a smashed terminal / server box spilling cables, a holo-screen |

---

## Boss rounds and difficulty

A run lasts **50 rounds**. The map seed draws five different opponents from
the nine arena bosses for rounds **10, 20, 30, 40 and 50**. Any boss can fill
any slot. Gridlock remains a separate random city event, at most once per run.

The exit before each boss leads straight to its arena. The city stays intact.
Chip chests drop on even rounds 2 through 48, including four golden boss
chests with an additional legendary choice. The first boss unlocks prestige
selection and the second satisfies the boss requirement for District 00.
Each boss awards a skill point. Defeating the fifth wins the run immediately.

The first elite appears in round 4. Round 5 has two, then ordinary waves gain one
elite every three rounds. Advancing rounds leaves health and damage multipliers
unchanged. Each minute of combat adds 3.5% of base health for new
spawns and 2% of base damage. The timer pauses while choosing chips, augments,
equipment or map pieces, and while any special terrain menu is open.

---

## Credits

- Henchmen drop **5**, elites **25**, the Elite Den chest **50**.
- Picked up by walking near (they fly to you), shown next to your health.
- Spent only at Shops: chip **60** (+20 each time you buy), heal 50% **30**, reroll piece choice **20**.
- Lost when the run ends.
- Art needed: a **credit chip icon** (small, pink-neon coin or data chip) for drops and the HUD.

---

## Full art list

**Special cells (6):** shop kiosk; med bay booth; chip shrine (x6 colours); Lumen relay pylon; elite den cage; data cache terminal.

**Boss:** Lumen Spire centrepiece; plaza floor tiles.

**New themes:**
- Night Market: 2 stall types, awning, table + stools, lantern pole (colour versions like the lamps), string lights, tarp pile; patterned floor tiles.
- Rooftops: parapet edge pieces, roof floor tiles (the AC units, vents, skylight, mast already exist as roof details).
- Lumen Works: emitter column (colour versions), server rack, glass partition, steam vent; lab floor tiles.

**Small:** credit chip icon.

All props: isometric cut-outs, same camera angle and style as the current props, transparent background.
