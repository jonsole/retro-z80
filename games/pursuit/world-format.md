# Red Pursuit: how the world is stored

How the roads, junctions and land of the game are kept: in the map editor, in the running game, and in the file the Z80 version loads. Decided with the user on 7 December 2026.

The browser prototype (`prototype.html`) builds its world through this format and rounds every number as the file does, so the browser drives what the machine will load.

## 1. Decisions

| Question | Decision |
|---|---|
| What is a road? | A centre line: a list of points with heights. One width and lane count for the whole road. Polygons are made from the points when a frame is drawn |
| Where roads meet | Junction nodes. A road runs from one node to another and stops at a mouth short of it. A node has its own patch of tarmac, with rounded corners between the mouths, and a list of the roads that leave it |
| The land | A coarse grid of heights, fitted to the roads when the map is built |
| Finding what is near | Each grid cell lists the road pieces, junctions and things in it |
| City and country | Each grid cell is country or city. The user paints the cells in the editor. City cells get paved ground; roads in them get pavements, street lamps and buildings, placed when the map is built |
| How the map is made | In an editor in the browser prototype, which exports the Z80 file |

Why a centre line and not polygons: handling (how far is the car from the middle of the road), traffic (follow the line at a lane's offset), the map and the street names all want the line. Polygons would have to be stored as well as the line.

## 2. Units

| Quantity | Value |
|---|---|
| World unit | About 22.5 mm. A car is 70 units wide and about 163 long |
| Axes | x east, z north, y up. All signed 16-bit |
| Grid | 48 × 48 cells of 1,024 units; the map runs from −24,576 to +24,576 (about 1.1 km) |
| Road half-width | 190 units (two lanes), 340 (four lanes) or 490 (six lanes) |
| Verge and pavement | A country road has a 46-unit verge each side; a city road a 110-unit pavement |

## 3. Two forms of the map

| Form | Kept in | Holds |
|---|---|---|
| Source | `pursuit-map.json`, and the browser's storage | What the user edits: nodes, and each road's via points, lanes and name |
| Built | `world.bin` | What the game uses: sampled road points with heights, the land grid, the cell lists |

The editor always builds from the source. The Z80 only sees the built file.

### 3.1 Source (JSON)

```json
{ "version": 1,
  "nodes": [ { "x": 6832, "z": 16493 } ],
  "roads": [ { "a": 0, "b": 1, "lanes": 1, "name": "Harbour Way",
               "via": [ { "x": 9000, "z": 12000 } ] } ],
  "zones": [ "000000111100…", "…" ] }
```

- `a` and `b` are node numbers. `lanes` is lanes each way: 1, 2 or 3.
- `zones` is 48 strings of 48 characters, south row first, west cell first: `0` country, `1` city.
- `via` points shape the road between its nodes, in order from `a` to `b`. At most 60.
- A node takes at most four road ends. A road may start and end at the same node (a loop).
- A node with no road is kept in the source and left out of the built file.

### 3.2 Building

1. **Curve.** Each road is a Catmull-Rom curve through node `a`, the via points and node `b`. At a node the curve runs on smoothly into the road most nearly opposite (more than 120° away); with none, it ends straight.
2. **Sample.** A point about every 230 units, fewer on a long road so that no road has more than 255 points. The last point is the node itself.
3. **Junction shape.** At a node with three or more road ends, or two of different widths:
   - Each end's direction is taken from the node to the road's point 500 units out. The ends are put in clockwise order.
   - The corner between two neighbours is where the right edge of one meets the left edge of the next.
   - Each road is cut back to a mouth 70 units beyond the further of its two corners (at most 45% of the road's length). The mouth is square to the end's direction.
   - The outline runs clockwise: for each end its left mouth corner, its right mouth corner, then two points of a curve round the corner to the next end.
   - In a city cell the mouths sit further back, at least 20 units beyond where the two roads' building lines meet (the building line is the back edge of the pavement), so a building can stand on the corner.
   - The patch is flat, at the node's height. Each mouth point takes that height.
   - A node with one road end gets a round patch. A node where one road passes through (two ends, same lanes) gets none; the roads meet at the node.
4. **Height.** Each other point takes the height of the land formula at its place, then the heights are smoothed along the road (four passes of a 1-2-1 average, ends held).
5. **Sideways vector.** Each point gets a unit vector to its right, from its neighbours, in signed 1.7 fixed point. The Z80 never takes a square root.
6. **Land.** Each grid corner takes the land formula's height, eased to the height of the nearest road point within 1,700 units (fully the road's height within 350). Stored in steps of 8 units.
7. **Cells.** Each road piece (two points in a row) is listed in every cell within the road's half-width plus 420 units of it. Each junction is listed in every cell its patch touches. Everything else goes in the cell it stands in.
8. **Country.** Trees are scattered over country cells, clear of roads. Marker posts stand both sides of a country road at every third point.
9. **City.** Along a road, at every other point that lies in a city cell:
   - A street lamp at the kerb, on alternate sides.
   - Buildings stand in a row down each side, joined side by side. A building's front runs along the back edge of the pavement from one road point to another, one to three road pieces wide, so its corners are road points pushed sideways by the half-width plus the pavement. Every building is 300 units deep.
   - Each building has its own colour (never its neighbour's) and height (520–3,000 units above its lowest point; most are low, a few are towers). Its roof is level.
   - A road piece gets no building on a side where the building would touch another road, its pavement or the buildings that could stand along it, a junction, the edge of the map, or a country cell. 
10. **Corner buildings.** At a city junction, between each two neighbouring road ends:
    - Where their building lines meet, a four-cornered building: from the first building in one road's row, along the building line to the meeting point, along the other road's building line to the first building in its row, and a fourth corner behind to make a parallelogram.
    - Where the two roads run straight on past a side road, a building 300 units deep that bridges the gap between the two rows.
    - A corner building is left out if any corner of it would lie on a road or pavement, in a country cell, or off the map.
11. **Traffic signals.** A city junction of three or more road ends has signals. Each road end has a post on the pavement at its mouth, on the left of traffic coming in, and a stop line across the lanes coming in. Road ends are in two phases: at four ends, alternate ends share a phase; at three, the two most nearly opposite share one. A phase is 7 s green, 2 s amber, then red; the two phases are 10 s apart, so every light is red for 1 s between them. Junctions are out of step with each other by 3.7 s times the node number.

## 4. The built file (`world.bin`)

Little-endian. Offsets are 24-bit, from the start of the file.

### 4.1 Header (44 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | `RPW1` |
| 4 | 1 | Grid size in cells (48) |
| 5 | 1 | Cell size as a shift (10) |
| 6 | 1 | Number of nodes |
| 7 | 1 | Number of roads |
| 8 | 2 | Number of road points |
| 10 | 1 | Number of names |
| 11 | 1 | 0 |
| 12 | 30 | Ten offsets: nodes, outline, corners, roads, points, land, cells, lists, names, end of file |
| 42 | 2 | 0 |

### 4.2 Node (20 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | x |
| 2 | 2 | z |
| 4 | 2 | y |
| 6 | 1 | Radius that holds the whole tarmac patch, in units of 4 |
| 7 | 1 | Number of road ends (1–4) |
| 8 | 8 | Four road ends: road number, then a byte: bit 0, 0 for the road's first point or 1 for its last; bit 1, its signal phase. Road number 255: unused |
| 16 | 2 | Number of its first outline point |
| 18 | 1 | Number of outline points (0: a round patch of the radius, or none) |
| 19 | 1 | Flags: bit 0, one road passing through, no patch; bit 1, traffic signals |

### 4.2a Outline point (6 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | x |
| 2 | 2 | z |
| 4 | 1 | Kind: 0 left corner of a mouth, 1 right corner of a mouth, 2 on a corner curve |
| 5 | 1 | 0 |

The patch is drawn as a fan of triangles from the node to each pair of outline points in turn. The edge from a kind 0 point to the next point is a mouth; every other edge has a verge and an edge line.

### 4.2b Corner building (20 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 1 | Node number |
| 1 | 1 | Number of walls that face a street, counted from the first corner: 1 or 2 |
| 2 | 16 | Four corners, clockwise from above: x, z each |
| 18 | 1 | Roof height, (y + 1,024) ÷ 16 |
| 19 | 1 | Colour (materials 4–8) |

Its base is at the node's height. The entries are in node order.

### 4.3 Road (10 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 1 | Node at its first point |
| 1 | 1 | Node at its last point |
| 2 | 2 | Number of its first point in the points table |
| 4 | 1 | Number of points (2–255) |
| 5 | 1 | Half-width, in units of 2 |
| 6 | 1 | Lanes each way |
| 7 | 1 | Name number |
| 8 | 2 | 0 (for speed limit, one-way, surface) |

### 4.4 Road point (12 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | x |
| 2 | 2 | z |
| 4 | 2 | y |
| 6 | 1 | Right vector x, signed, 127 = 1.0 |
| 7 | 1 | Right vector z |
| 8 | 1 | Building on the left of the piece that starts here: height of its roof, (y + 1,024) ÷ 16. 0: none |
| 9 | 1 | Its colour (materials 4–8) |
| 10 | 1 | Building on the right: roof height, as above |
| 11 | 1 | Its colour |

Pieces in a row with the same roof height and colour are one building. A road's last point has no piece and holds zeros.

A road's edge at a point is the point plus the right vector times the half-width.

### 4.5 Land (49 × 49 bytes)

One signed byte a grid corner, row by row from the south-west: height ÷ 8. Each cell is drawn as two triangles split along the south-west to north-east diagonal.

### 4.6 Cells (48 × 48 × 3 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | Offset of the cell's list in the lists section. 0: the shared empty list |
| 2 | 1 | Bits 1–0 and 3–2: shade of its two triangles (0 normal, 1 dark, 2 light). Bits 5–4: zone (0 country, 1 city) |

### 4.7 Cell list

| Part | Layout |
|---|---|
| Road pieces | Count, then 2 bytes each: road number, number of the piece's first point within the road |
| Junctions | Count, then 1 byte each: node number |
| Things | Count, then each thing: type, x within the cell ÷ 4, z within the cell ÷ 4, then what its type needs |

| Type | Thing | Bytes | After type, x and z |
|---|---|---|---|
| 1 | Tree | 4 | Size × 100 |
| 2 | Marker post | 4 | 0 |
| 4 | Street lamp | 4 | Angle its arm points, towards the road |
| 5 | Traffic signal | 4 | Bits 6–0: the direction out of the junction along its road, 128 to the turn; bit 7: its phase |

Type 3 is not used. Buildings are kept with the road points (4.4). Their windows are not stored: the game draws rows of them as dashed lines.

### 4.8 Names

One byte of length, then ASCII. At most 20 characters.

### 4.9 Size

The first map (14 junctions, 22 roads, with its trees, posts, lamps, signals and buildings) builds to about 45 KB.

## 4.10 Drawing the buildings

Decided with the user: the camera turns but never rolls or tilts, and building sides are always vertical. Looking up or down is a vertical shift of the whole picture. So every wall edge is a vertical line on the screen: one x, a bottom y and a top y, shared by the two buildings it joins.

For each road piece, each side, far pieces first, with the road piece itself:

1. An end wall at either end of the piece, where the neighbour is lower or absent and that end faces the camera. It runs from the neighbour's roof (or the pavement) up to this roof.
2. The long wall: the front if the camera is on the road side, else the back, 300 units behind.
3. Rows of windows on a near front wall.

## 4.11 How traffic uses the map

Traffic is not stored. Cars are made near the player, out of sight, and removed when far away (36 at most in the prototype).

| Rule | How |
|---|---|
| Side of the road | Left. A car going from a road's first point to its last is on the left of the centre line |
| Where a car is | On a road: road, direction, lane (0 nearest the centre), distance along the centre line. Its place is that point pushed sideways by (lane + ½) × (half-width − 14) ÷ lanes. In a junction: a curve from its lane at one mouth to its lane at another |
| Speed | The least of: the road's speed (about 45 km/h in the city, 58 on a country road, 65 on a wider one, a little different for each driver); what the bend ahead allows; what the car or player in front allows; what stopping at the line needs |
| What is in front | The nearest car, or the player, straight ahead within 220 units plus 1.4 s of travel and within about 62 units either side |
| Lane change | Held up for 1.2 s on a road with more than one lane each way, a car moves to the next lane if no car is alongside in it |
| Steering | A car moves sideways only as fast as 0.8 of its forward speed (150 units a second at most), so it steers into a lane and cannot slide across. Part way across, it may creep past what held it up. Its body turns towards the way it is really moving, at 2.2 radians a second at most |
| Signals | A car stops at the line on red, and on amber unless it is within 140 units. It also waits if the lane it will leave by is blocked at its start |
| Junction without signals | One car at a time |
| Way out | Chosen at random from the other roads; at a dead end, back the way it came |
| Player hits a car | Both stop; the car waits 1.2 s |

Not done: giving way to oncoming cars when turning across them, so two cars can pass through each other in the middle of a junction.

## 4.12 What the game adds to the map

The game (stage 4) puts three more kinds of thing on the map. All are worked out when the map is built, so the Z80 only reads them.

| Thing | Type | Where the builder puts it | Angle byte |
|---|---|---|---|
| Petrol station | 6 | Beside a country road, clear of junctions and other roads. Up to five, at least 5,000 units apart. Trees within 330 units are removed. | Heading of the road |
| Roadworks barrier | 7 | In the outside lane, half-way along every third city road with four or six lanes. | Heading of the road |

Pedestrians, suspects and ordinary cars are not stored. The game makes them near the player while it runs.

| Rule | Value |
|---|---|
| Pedestrians alive at once | 36, on city pavements within 6,500 units |
| Where a pedestrian crosses | Across a road's mouth at a signalled junction, 72 units inside the mouth, while that road's light is red |
| Crossing markings | White stripes along the road, 40 to 104 units inside the mouth, behind the stop line. One stripe per 80 units of width, drawn within 3,200 units. Not stored: worked out from the junction's arms |
| Refuelling | Within 330 units of a station and slower than 60 units/s |
| Default city | A loose 5 × 5 grid of junctions 2,300 units apart inside the inner ring; the middle row and column have four lanes |

## 4.13 Keeping a frame cheap

The prototype counts what a frame asks for (B key). These rules cut the city junction view from about 13,800 vertices to 3,400.

| Rule | What it saves |
|---|---|
| A road point is turned into camera space once for each offset across the road. The pieces on both sides share it. | About half of every road piece's vertices |
| All road surfaces are at the road's height + 4. Draw order alone puts paint over tarmac. | One vertex serves the tarmac edge and the verge edge |
| A wall's top is its foot with another height. | No second turn for wall tops |
| Window rows are worked out on the screen between a wall's two upright edges. | All window vertices |
| Road paint is strips nearer than 1,500 units and one-pixel lines beyond; lane dashes stop at 3,400. | Two vertices a mark, not four |
| A crossing or stop line turns its four corners; stripes are cut between them. | 16 vertices an arm, not 4 a stripe |
| Land grid points are turned once and shared by the four cells round them. A cell's first view test uses its even step across the grid. | Three in four land vertices |
| Road pieces, junctions and things outside the view's cone are not listed. | Their vertices and triangles |
| City road pieces, junctions and corner buildings are not drawn beyond 6,600 units. | The far end of long streets; the skyline layer shows there |

Measured in the prototype, car standing still. The frame rate is an estimate (244 T-states a vertex, 200 a triangle assumed, 400,000 a frame).

| Place | Vertices | Triangles | Pixels | Estimate |
|---|---|---|---|---|
| City junction | 3,395 | 2,416 | 242,737 | 12.5 fps |
| City six-lane road | 1,881 | 1,338 | 165,589 | 25 fps |
| Country | 1,219 | 731 | 87,652 | 25 fps |

## 5. Limits

| Limit | Value |
|---|---|
| Nodes | 255 |
| Roads | 255 |
| Points in one road | 255 |
| Road ends at a node | 4 |
| Via points in one road (source) | 60 |
| Lists section | 64 KB |

## 6. Test plan

| Test | State |
|---|---|
| The prototype builds the first map and drives on it | Done, by script |
| Editor: paint a patch of city | Done, by script |
| Editor: move a point, add a junction, join two points, end a road on another road (splits it), rename, change lanes, undo, drive from a point | Done, by script |
| Save the map and load it again gives the same built file | Not done |
| A reader written from this document alone reads `world.bin` and matches the prototype's world | Not done |
| The Z80 loads `world.bin` and finds the road under a point | Not done; belongs to the Z80 stage |

## 7. Open points

1. **Land heights cannot be edited.** They come from a fixed formula. An editor brush for hills, with the grid stored in the source, is the likely next step.
2. **Road heights follow the land.** A road cannot yet cut through a hill or cross a valley on a bank, and there are no bridges. Roads cross only at junctions.
3. **The lists are over half the file.** Each road piece is listed in every cell within 420 units of its edge. A tighter margin, or one list per run of pieces, would shrink it.
4. **How the Z80 pages the file** through its MMU is not settled; no record crosses a page badly if tables are paged one at a time, but this is untested.
5. **Junction markings.** Road markings stop at the mouths. Country junctions have no give-way lines. Nothing obeys the signals yet; that waits for the traffic stage. City junctions are large, because the mouths sit back at the building line. Two roads that meet at a sharp angle give a long, pointed patch.
7. **Is the car on a junction?** The prototype tests the outline as a polygon. The Z80 may test the fan triangles, or the radius alone.
8. **Buildings are placed by rule, not by hand.** The user cannot yet place, remove or size one building. Rows are one building deep; the middle of a block is empty. Two corners of the first map, where roads meet at a very sharp angle, have no building.
9. **A building is seen only within the view distance** (nine cells). A far skyline for the city, on the scrolled layer, is not done.
6. **Width along a road is fixed.** A road that widens needs a node where it changes.
