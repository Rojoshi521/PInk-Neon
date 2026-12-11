# Pink Neon city art

Run `scenes/levels/sakura_crossing.tscn` with F6 for an enemy-free walk through the nine **After Hours** blocks. Press N for the next block and Esc for the menu. The normal game includes this theme in its random starts and between-round offers. Buildings, terminals and vehicles are scenery and cover. The microchip case is the reward after a wave.

## Asset guide

The 38 original JPEG sheets remain unmodified. The renderer samples their sprite rectangles and projects the four top corners of pavement onto the 2:1 floor grid. `sakura.png` and `cars.png` are transparent adaptations of the final two references. The atlas includes spare variations for future blocks.

| Submitted photo | Resource in `art/terrain/` |
| --- | --- |
| 1 | `workshop.jpg` |
| 2 | `cargo.jpg` |
| 3 | `terminals.jpg` |
| 4 | `waste.jpg` |
| 5 | `drums.jpg` |
| 6 | `cases.jpg` |
| 7 | `services.jpg` |
| 8 | `clubs.jpg` |
| 9 | `factories.jpg` |
| 10 | `transit.jpg` |
| 11 | `offices.jpg` |
| 12 | `civic.jpg` |
| 13 | `storefronts.jpg` |
| 14 | `kiosks.jpg` |
| 15 | `flats.jpg` |
| 16 | `garages.jpg` |
| 17 | `beacons.jpg` |
| 18 | `floodlights.jpg` |
| 19 | `lamps.jpg` |
| 20 | `brackets.jpg` |
| 21 | `strips.jpg` |
| 22 | `posts.jpg` |
| 23 | `ladders.jpg` |
| 24 | `pads.jpg` |
| 25 | `escalators.jpg` |
| 26 | `lifts.jpg` |
| 27 | `ramps.jpg` |
| 28 | `stairs.jpg` |
| 29 | `markings.jpg` |
| 30 | `rooftops.jpg` |
| 31 | `alleys.jpg` |
| 32 | `plaza.jpg` |
| 33 | `concourse.jpg` |
| 34 | `industrial.jpg` |
| 35 | `rain.jpg` |
| 36 | `worn.jpg` |
| 37 | `junctions.jpg` |
| 38 | `asphalt.jpg` |
| 39 | `sakura.png` |
| 40 | `cars.png` |

## Editing a block

- Put sprite regions in `scripts/map/terrain_atlas.gd`. Coordinates are source pixels, in left, top, width, height order. Closely packed lamps and diagonal light bars use additional clipping in `city_prop.gdshader`.
- Define a ground surface in `scripts/map/city_ground.gd` using top, right, front and left source coordinates. Keep the sample a few pixels inside the top face.
- For new scenery, add a `city:` prop in `scripts/map/cell_db.gd`. The final three fields set the visual width, solid footprint in tile axes and normalized point at which the picture contacts the ground. Keep variants on the same footprint and use the piece seed for the same facade in the preview and the run.
- Existing room cutaways, walkable structures, bridges and some railings still use their original silhouettes. Replacing them requires matching the openings, stair endpoints, landings and overhead clearances. Other replacements reuse the original collision polygons.
- `city_rim.gd` only lights exterior edges. Decorative pools don't affect character status. Changes to the navigation merge precision in `project.godot` prevent short edges in Stair Tower and Parapet Edge from collapsing together during baking.

## Verification

Run each with Godot from the project directory. When changing solid footprints, first run the cell test with `UPDATE_OPENINGS=1`, then clear the variable and rerun normally.

```
godot --headless --path . --fixed-fps 60 --script res://tests/test_cells.gd
godot --headless --path . --fixed-fps 60 --script res://tests/test_pieces.gd
godot --headless --path . --fixed-fps 60 --script res://tests/test_terrain.gd
godot --headless --path . --fixed-fps 60 --script res://tests/test_protagonist.gd
godot --path . --fixed-fps 60 --script res://tests/render_terrain.gd
```

Set `GALLERY=1` for the last command to include contact sheets of the themes and all nine After Hours layouts. Files go to `tests/results/`.

## Adaptation prompts

Both sheets below used the built-in image generation tool with transparent background enabled.

### Photo 39 to sakura.png

Edit target is attached image 39, a neon urban isometric game map. Extract the following six individual props from the reference and complete any occluded parts for use in the same game. Deliver a SINGLE wide landscape transparent PNG game sprite atlas. Exactly 3 columns by 2 rows, uniform grid, each sprite centered within its own cell fully isolated on transparent alpha with at least 8% empty padding all around, no overlap. Top row left: the little concrete ramen shop from the upper left of the reference, including its hot pink hanging neon soup bowl sign, rooftop AC unit and pipes, glowing warm windows, glass door on its right-facing side. Top middle: the lush pink cherry blossom tree in its square cyan-lit stone planter. Top right: the free-standing retro sunset skyline billboard on short concrete feet from bottom right, faces down-left. Bottom left: the two adjoining low concrete Jersey barriers with diagonal pink hazard stripes from the left edge, aligned from upper left to lower right and with the two tiny pink lights on top. Bottom middle: exactly one small orange traffic cone. Bottom right: a small cluster of teal roadside grass tufts and fallen pink sakura petals. Recreate each object closely, same isometric 2:1 axis directions, same painterly illustrative finish, saturated neon trim and warm glowing windows, midnight blue shadows and dark linework as source. NO ground tiles, NO ground plane, no background of any kind, no cast shadows outside of the objects, no surrounding glow bleeding into adjacent cells. No text or gridlines.

### Photo 40 to cars.png

Edit target is the attached game sprite sheet 40. Extract those same six cyberpunk vehicles. Remove the dark backdrop and glow on the surrounding area, replacing it with full alpha transparency, preserving the vehicle colors, interior dark parts, neon trims, reflections, black outlines, designs and the same viewing angles. Output one standalone transparent landscape PNG sprite atlas. Same 3 columns x 2 rows, each vehicle fully visible, isolated in the center of its cell, with generous transparent spacing all around and between vehicles. Top row magenta sports car, red stripe pickup and orange stripe van. Bottom row armored car, buggy and tow truck. No ground or shadows outside vehicles, no grid lines, no text or additions.
