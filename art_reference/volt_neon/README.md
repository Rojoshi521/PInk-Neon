# Pink Neon · Volt

Choose **Start Game** and press **3** or click Volt. Use A/D to select, Q/E to turn the characters and W/S or the wheel to change poses. The selection carries over on retry. Volt uses the same controls, stats, hitboxes, upgrades and equipment as the other players.

[The original character](volt.jpg) and [the eight weapon views](rifle.jpg) are the supplied references. Volt is a working name. His sidearm and the back of his coat were inferred from the references. The accessory across his back is cosmetic.

## Art and animation

[The generation prompts](prompts.json) list the source images for each panel. The first [idle](idle.png) and [rifle](aim_rifle.png) drawings were guides for revisions. References to the Photographer's idle, coat and joints panels are panels 1, 2 and 9 of [her atlas](../../art/photographer/neon/photographer.png).

[Volt's transparent atlas](../../art/volt/neon/volt.png) packs nine 1774 × 887 panels at their original size.

| Row | Left | Middle | Right |
| --- | --- | --- | --- |
| 1 | Revised idle | Walking torso | Crouch |
| 2 | Pistol ready | Revised rifle ready | Unarmed sprint |
| 3 | Pistol sprint | Rifle sprint | Paired legs and sleeves |

Each directional panel faces south, southeast, east and northeast across the top, then north, northwest, west and southwest across the bottom. The limb panel has five pairs per row from front to back.

[Volt's frame builder](../../tools/build_volt_frames.gd) sets the pose scale, foot anchors, coat contours, fists and effect positions. His lime lens stays over his right eye. The builder places a dark rectangular eye and a brief idle reflection on the lens to keep his expression legible in the game. Update the corresponding `LENS` entry along with the anchors when replacing a pose.

[The shared animation script](../../tools/player_rig.gd) articulates the limbs and adds secondary movement to hair and fabric. Each direction has four 12-frame stationary loops, seven 16-frame movement loops and three five-frame dashes. [The character registry](../../scripts/run/run.gd) points the selection preview and the player at the same [baked animations](../../art/volt/neon/player_frames.res).

## Rebuilding and testing

From the project root with Godot 4.7, run

```sh
godot --headless --path . --import
godot --headless --path . --script res://tools/build_volt_frames.gd
godot --headless --path . --script res://tests/test_volt.gd
godot --headless --path . --script res://tests/test_photographer.gd
godot --headless --path . --script res://tests/test_protagonist.gd
```

Running the Volt test with a renderer also checks the eight-direction gallery and writes it to `tests/results/volt.png`.
