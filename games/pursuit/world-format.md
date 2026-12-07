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
| How the map is made | In an editor in the browser prototype, which exports the Z80 file |

Why a centre line and not polygons: handling (how far is the car from the middle of the road), traffic (follow the line at a lane's offset), the map and the street names all want the line. Polygons would have to be stored as well as the line.

## 2. Units

| Quantity | Value |
|---|---|
| World unit | About 22.5 mm. A car is 88 units wide and about 204 long |
| Axes | x east, z north, y up. All signed 16-bit |
| Grid | 48 × 48 cells of 1,024 units; the map runs from −24,576 to +24,576 (about 1.1 km) |
| Road half-width | 150 units (two lanes) or 260 units (four lanes) |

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
               "via": [ { "x": 9000, "z": 12000 } ] } ] }
```

- `a` and `b` are node numbers. `lanes` is lanes each way: 1 or 2.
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
   - The patch is flat, at the node's height. Each mouth point takes that height.
   - A node with one road end gets a round patch. A node where one road passes through (two ends, same lanes) gets none; the roads meet at the node.
4. **Height.** Each other point takes the height of the land formula at its place, then the heights are smoothed along the road (four passes of a 1-2-1 average, ends held).
5. **Sideways vector.** Each point gets a unit vector to its right, from its neighbours, in signed 1.7 fixed point. The Z80 never takes a square root.
6. **Land.** Each grid corner takes the land formula's height, eased to the height of the nearest road point within 1,700 units (fully the road's height within 350). Stored in steps of 8 units.
7. **Cells.** Each road piece (two points in a row) is listed in every cell within the road's half-width plus 420 units of it. Each junction is listed in every cell its patch touches. Trees and marker posts go in the cell they stand in.

## 4. The built file (`world.bin`)

Little-endian. Offsets are 24-bit, from the start of the file.

### 4.1 Header (40 bytes)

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
| 12 | 27 | Nine offsets: nodes, outline, roads, points, land, cells, lists, names, end of file |
| 39 | 1 | 0 |

### 4.2 Node (20 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | x |
| 2 | 2 | z |
| 4 | 2 | y |
| 6 | 1 | Radius that holds the whole tarmac patch, in units of 4 |
| 7 | 1 | Number of road ends (1–4) |
| 8 | 8 | Four road ends: road number, then 0 for the road's first point or 1 for its last. Road number 255: unused |
| 16 | 2 | Number of its first outline point |
| 18 | 1 | Number of outline points (0: a round patch of the radius, or none) |
| 19 | 1 | Flags: bit 0 set, one road passing through, no patch |

### 4.2a Outline point (6 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | x |
| 2 | 2 | z |
| 4 | 1 | Kind: 0 left corner of a mouth, 1 right corner of a mouth, 2 on a corner curve |
| 5 | 1 | 0 |

The patch is drawn as a fan of triangles from the node to each pair of outline points in turn. The edge from a kind 0 point to the next point is a mouth; every other edge has a verge and an edge line.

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

### 4.4 Road point (8 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | x |
| 2 | 2 | z |
| 4 | 2 | y |
| 6 | 1 | Right vector x, signed, 127 = 1.0 |
| 7 | 1 | Right vector z |

A road's edge at a point is the point plus the right vector times the half-width.

### 4.5 Land (49 × 49 bytes)

One signed byte a grid corner, row by row from the south-west: height ÷ 8. Each cell is drawn as two triangles split along the south-west to north-east diagonal.

### 4.6 Cells (48 × 48 × 3 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | Offset of the cell's list in the lists section. 0: the shared empty list |
| 2 | 1 | Shade of its two triangles: bits 1–0 the first, bits 3–2 the second (0 normal, 1 dark, 2 light) |

### 4.7 Cell list

| Part | Layout |
|---|---|
| Road pieces | Count, then 2 bytes each: road number, number of the piece's first point within the road |
| Junctions | Count, then 1 byte each: node number |
| Things | Count, then 4 bytes each: type, x within the cell ÷ 4, z within the cell ÷ 4, a value |

Thing types: 1 tree (value = size × 100), 2 marker post. Buildings and street lamps take further types in a later stage.

### 4.8 Names

One byte of length, then ASCII. At most 20 characters.

### 4.9 Size

The first map (10 junctions, 15 roads, 865 points, with its trees and marker posts) builds to 38.3 KB: points 6.9 KB, land 2.4 KB, cells 6.9 KB, lists 20.8 KB.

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
| Editor: move a point, add a junction, join two points, end a road on another road (splits it), rename, change lanes, undo, drive from a point | Done, by script |
| Save the map and load it again gives the same built file | Not done |
| A reader written from this document alone reads `world.bin` and matches the prototype's world | Not done |
| The Z80 loads `world.bin` and finds the road under a point | Not done; belongs to the Z80 stage |

## 7. Open points

1. **Land heights cannot be edited.** They come from a fixed formula. An editor brush for hills, with the grid stored in the source, is the likely next step.
2. **Road heights follow the land.** A road cannot yet cut through a hill or cross a valley on a bank, and there are no bridges. Roads cross only at junctions.
3. **The lists are over half the file.** Each road piece is listed in every cell within 420 units of its edge. A tighter margin, or one list per run of pieces, would shrink it.
4. **How the Z80 pages the file** through its MMU is not settled; no record crosses a page badly if tables are paged one at a time, but this is untested.
5. **Junction markings.** Road markings stop at the mouths. Give-way lines and traffic lights wait for the traffic stage. Two roads that meet at a sharp angle give a long, pointed patch.
7. **Is the car on a junction?** The prototype tests the outline as a polygon. The Z80 may test the fan triangles, or the radius alone.
6. **Width along a road is fixed.** A road that widens needs a node where it changes.
