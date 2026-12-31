# The shop

What the HK-09, the HK-09F and the HK-12 are built with. The method is the [HK Mark 50](../hunter_killer_ravager/README.md)'s, never its look: one idea for the whole machine, a dense master and a game mesh from the same calls, materials that differ in sheen before they differ in colour, and one atlas.

| File | What's in it |
| --- | --- |
| `shop.py` | The Mark 50's `forge.py` plus hard-surface parts: rods, spars, foils, `honed` plates with a ground edge, `scythe` blades, rivets, welds, lenses, louvres, bellows |
| `surfaces.py` | Finishes by name: blackened, ground and bare steel, paint over primer over metal, canvas, light. Each machine's `finish.py` is a table of these |
| `garment.py` | Cloth: simulate, open the seams, fold, weight to the bones |
| `bake.py` | Master to game mesh: unwrap, bake, grade, skin, export |
| `studio.py`, `drive.py` | Camera views and the command line |
| `stage.tscn` | The real robots on a real map in the phone's renderer |

```sh
xvfb-run -a -s "-screen 0 960x1080x24" godot --path . --rendering-method mobile --resolution 960x1080 \
  raw_assets/characters/hunter_killer_shop/stage.tscn -- --nospawn --out=<folder> --map=docks --shots=hk09:hero,hk09f:face,all:lineup
```

The log must say `Forward Mobile`. One run at a time: each takes about 4 GB.

Learned the hard way:

- **Judge it in the game.** Paint reads much lighter there than in Cycles, and bare metal chalky; `bake.grade` and `plating.gdshader` meet it half way.
- The game draws one side of a face. `bake.face_out` turns open sheets the right way out; before it, wings and arm plates were holes.
- Where no ray found the master, the bake is filled from beside it (`hit`), or it shows as black slivers.
- The forge mirrors in world axes. The right half of a *turned* frame needs `shop.twin`, and a `field()` has to be made after `hold()`.
