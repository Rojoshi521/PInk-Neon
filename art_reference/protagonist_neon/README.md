# Pink Neon · Gunslinger

Pick **1** at the start of a run to play as Gunslinger. The mouse wheel cycles between empty hands, pistol and rifle.

The three JPEGs here are the original standing, aiming and sprinting references. The built-in image generator produced the transparent sheets in `art/protagonist/neon`. The inputs and exact prompts for each sheet are in [prompts.json](prompts.json).

## Editing the sprites

Each sheet is 1774 × 887 pixels, in the following order from the player's point of view on screen.

| Row | 1 | 2 | 3 | 4 |
| --- | --- | --- | --- | --- |
| Top | Northwest | North | Northeast | East |
| Bottom | Southwest | South | Southeast | West |

The crouch sheet has two forward poses facing right. The build script mirrors the bottom-left one for southwest. The west-facing rifle extends into the adjacent grid square, so the script shifts that boundary.

The [frame builder](../../tools/build_neon_frames.gd) records the foot positions, the gaps between the legs and the visual effects positions in sheet pixels. Update these coordinates if a pose moves. Godot reuses the sheets for the 12-frame movement cycles, dash trails and decoys.

## Rebuilding

The game loads the ready-to-use `player_frames.res` through [player.tscn](../../scenes/player.tscn). After changing the sheets or the rig, run these commands from the project root using Godot 4.7.

```sh
godot --headless --path . --import
godot --headless --path . --script res://tools/build_neon_frames.gd
godot --headless --path . --script res://tests/test_protagonist.gd
```

Running the last command with a renderer also saves `tests/results/protagonist.png` and checks the rendered silhouettes. Use F6 on `scenes/levels/map_test.tscn` to try the art in a map without enemies. The earlier player art remains in `art/protagonist/protagonist_frames.tres`.
