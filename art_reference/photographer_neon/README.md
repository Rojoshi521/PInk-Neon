# Pink Neon · Snapshot

Pick **2** at the start of a run to play as Snapshot. Her rifle is her only weapon. The mouse wheel draws or holsters it during play. In character select, use A/D to select, Q/E to rotate the previews, W/S or the wheel to change pose, and Enter or a click to confirm. The most recent character stays highlighted on retry during the session.

[photographer.jpg](photographer.jpg) and [rifle.jpg](rifle.jpg) are the supplied references. [prompts.json](prompts.json) records the image generation inputs. The atlas retains the original pistol artwork for the shared animation layout. Only Gunslinger can equip a pistol.

## Animation sources

The [transparent atlas](../../art/photographer/neon/photographer.png) contains nine 1774 × 887 panels, packed without resizing.

| Row | Left | Middle | Right |
| --- | --- | --- | --- |
| 1 | Idle | Walking torso | Crouch |
| 2 | Pistol ready | Rifle ready | Unarmed sprint |
| 3 | Pistol sprint | Rifle sprint | Leg and sleeve pairs |

Each directional panel has two rows of four. The top row faces south, southeast, east and northeast. The bottom row faces north, northwest, west and southwest. The last panel has paired legs over sleeves for five angles, from front to back.

[The frame builder](../../tools/build_photographer_frames.gd) positions each pose by its foot anchor. It animates jointed limbs and layers the coat, hair and camera over the stride. Update the anchor, hem and detail coordinates when replacing a drawing. The effect origins are stored on each aiming frame. Dash uses the extended sprint drawings with a five-frame, non-looping motion.

The [player](../../scripts/player.gd) loads the baked SpriteFrames from [the character registry](../../scripts/run/run.gd). The same frames drive the in-game preview and dash trails. Each of eight directions has four 12-frame resting animations, seven 16-frame locomotion loops and three five-frame dashes.

## Rebuilding

From the project root with Godot 4.7, run

```sh
godot --headless --path . --import
godot --headless --path . --script res://tools/build_photographer_frames.gd
godot --headless --path . --script res://tests/test_photographer.gd
godot --headless --path . --script res://tests/test_protagonist.gd
```

Running the Snapshot test with a renderer also checks and writes the eight-direction lineup to `tests/results/photographer.png`.
