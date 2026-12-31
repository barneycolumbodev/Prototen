# HK-09F · the gunship

The flying hunter-killer, its own machine since 2026-12-31 (owner: "a heavy-duty mobile weapons platform, simulating like a UAV or air support"). Before, it was the ground unit with engines bolted on. One idea decides every part: **an attack aircraft that grew arms**.

| Part | Why it looks like that |
| --- | --- |
| Head | A chined nose with no window in it. What sees is the ball slung under the beak, turning on its own trunnions; two range-finder slits under the brow |
| Chest | Two raked jet intakes either side of a prow, guide vanes inside |
| Plates | Flats that end in blades. Doors and joints close on saw teeth, as a stealth aircraft's do |
| Legs | Landing gear: an oleo with chrome, torque links, a wedge door in front and an outer door with a red inside |
| Lift frame | A pack on the spine, wing roots, two raked tails; each engine tilts with its own outer wing and a seven-tube launcher |
| Paint | Dark low-visibility grey over green primer and aluminium, bare titanium on every leading edge, soot behind the engines, a ground crew's stencils |

Same joints, clips and weapons as the [HK-09](../hunter_killer_baseline/README.md): `airframe.py` borrows its hands and running blades.

## What the game relies on

- Bones and clips come from `hunter_killer_baseline/motion.py`. The mesh is called `HK-09F` (`src/ai/hk09/hk09f.gd`).
- `lift_frame.glb`: `Spine` with the children `VectorL` and `VectorR`. The origin is the chest joint; the engines turn about X at (±598, 355, 327) mm. The game's flame starts 478 mm under the pivot, 106 mm in radius, and rockets leave 250 mm ahead of it and 34 mm below.
- The power cells sit where the ground unit's do; `_cell_at` in `hk09f.gd` puts the shutters over them.

## Rebuilding

As for the [HK-09](../hunter_killer_baseline/README.md#rebuilding), from this folder: `--bake 2048` makes `hk09f.glb`, `--weapons --bake 1024` makes `lift_frame.glb`. `--bare` leaves the lift frame out of a preview.

`airframe.py` is the body, `frame.py` the wings, engines and rockets, `finish.py` the materials, `markings.py` the stencils. `build.py` has to import `finish` and `transfer` before `airframe`: the ground machine's folder has files with the same names.
