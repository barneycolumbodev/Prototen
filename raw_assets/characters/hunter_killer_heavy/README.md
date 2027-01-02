# HK-12 · Heavy destroyer

The rare heavy Hunter-Killer (design §8.8k): **a main battle tank that stood up.** Everything on it is a part of a tank doing a tank's job in a new place: a turret sunk between the shoulders for a head, with the gunner's sight for an eye; a glacis for a chest, with reactive bricks, a tow cable and spare track on it; final drives for shoulders, road wheels for elbows and knees, side skirts on the hips, mufflers on its back, a track pad under each foot.

[In the game](../../../docs/previews/hk12_ingame.jpg)

About 2.7 m tall, about 35,000 triangles in two meshes: `HK-12` (everything a pilot sits inside, hidden from the seat) and `HK-12 Arms`. Faces −Y in Blender and +Z in Godot. The dense master (about 640,000 triangles) and the game mesh come from the same calls.

| File | What it makes |
| --- | --- |
| `body.py` | The chassis, part by part, and the hands' frames on the haft |
| `arms.py` | The impact hammer and the autocannon, at the size they are in the game |
| `finish.py`, `markings.py` | Surfaces and stencils |
| `build.py` | Previews and the way into the bake |
| `transfer.py` | Bakes to 2048 px maps (1024 for each weapon), splits, rigs, exports |
| `motion.py` | Walk, Sprint, Brace, Sweep, Slam, Collapse, and the two a pilot swings with, SweepDrive and SlamDrive, which step into it. Both hands are solved onto the haft every frame |
| `reclip.py` | Puts clips from `motion.py` into the shipped `hk12.glb` without baking anything again. `--check` only compares |
| `pose.py` | The exported machine with both weapons on it, stopped anywhere in a clip |

The tools they share with the other machines are in [`../hunter_killer_shop`](../hunter_killer_shop).

These have to match the game: `SWINGS` in `motion.py` and `HK12.BLOWS`; the step (`STEP*` and `travelled()` in `motion.py`, against `lunge_*` in `data/enemies/hk12.tres` and `STANCE` and `HOME` in `hk12.gd`); the hammer's face and `HK12Armament.FACE`; the ring on the left shoulder (`body.magazine`) and `HK12Armament.MOUNT`; the three amber cells and the calf vents and `HK12._cell_at`, `_jet_at` (`src/ai/hk12/`).

```sh
P=/opt/bpy-venv/bin/python
$P build.py --view hero face --samples 8                  # the dense master; --low for the game mesh, --only head for a part
$P build.py --only armed --view hero                      # with the cannon on
$P build.py --bake 2048 --maps maps --out rebuild         # about 2 min; hk12.glb
$P build.py --finish --maps maps --out rebuild            # the kept bake graded again, seconds
$P build.py --weapons --bake 1024 --maps maps --out rebuild
$P pose.py --from rebuild --view hero --at Slam 0.95      # look before copying to assets/characters/hk12/
$P reclip.py --clips SweepDrive SlamDrive                 # only the motion changed: straight into the shipped file, seconds
python3 ../../_lib/glb_textures.py ../../../assets/characters/hk12/hk12.glb   # its maps move to textures/
```

The sounds come from `raw_assets/audio/build_hk12_sfx.py`.
