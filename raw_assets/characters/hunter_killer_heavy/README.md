# HK-12 · Heavy destroyer

The rare heavy Hunter-Killer (design §8.8k). Copied from [the original heavy reference](../hunter_killer/README.md), which stays intact, then given a gorget, side skirts, hip tassets, a gun plinth and feed magazine on the left shoulder, and hands closed on a haft.

[In the game](../../../docs/previews/hk12_ingame.jpg)

About 2.7 m tall, 32,468 triangles in two meshes: `HK-12` (everything a pilot sits inside, hidden from the scanner view) and `HK-12 Arms`. Faces −Y in Blender and +Z in Godot.

| File | What it makes |
| --- | --- |
| `build.py` | The chassis; previews, poses and the bake |
| `finish.py`, `markings.py` | Paint, wear and stencils |
| `transfer.py` | Bakes to 2048 px maps, splits, rigs, exports `hk12.glb` |
| `motion.py` | Walk, Sprint, Brace, Sweep, Slam, Collapse. Both hands are solved onto the haft every frame |
| `armament.py` | `impact_hammer.glb` and `autocannon.glb`, vertex painted, with the turret's moving parts as nodes |

`SWINGS` in `motion.py` holds when each blow lands. `HK12.BLOWS` in `src/ai/hk12/hk12.gd` has to match it, and `HK12Armament.MOUNT` and `FACE` have to match `armament.py`.

```sh
P=/opt/bpy-venv/bin/python
$P build.py --view study --pose Slam 0.95 --draft --out rebuild
$P build.py --bake 2048 --out rebuild        # then copy rebuild/hk12.glb to assets/characters/hk12/
python3 ../../_lib/glb_textures.py ../../../assets/characters/hk12/hk12.glb   # its maps move to textures/
$P armament.py                               # writes assets/characters/hk12/
```

The sounds come from `raw_assets/audio/build_hk12_sfx.py`.
