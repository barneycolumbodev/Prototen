# HK-09 · Original heavy reference

Keep this wide, booted chassis intact for future heavy and boss studies. Further baseline design work belongs in [hunter_killer_baseline](../hunter_killer_baseline/README.md). To explore a heavy variant, copy this directory to a new sibling under `raw_assets/characters` and use separate output names.

HK-09 is a working unit stencil. The model stands 2.57 m to the top of the aerial, with its soles at zero. The chassis faces −Y in Blender and +Z in Godot. The head is turned slightly toward the camera.

[Full body](previews/hero.png) · [Optic and chest](previews/face.png) · [Hand](previews/hand.png) · [Back](previews/rear.png) · [Baked GLB](previews/baked_front.png)

## Editing

Open **HK-09.blend** in Blender 5.2. The file includes the stencils, Cycles materials, camera, studio lights and compositor. Use Rendered view or F12 for the paint and lens. Solid view uses the base material colors. The studio collection can be hidden as a unit.

The 22 named empties under `Pelvis` are pivots for rigid parts. Rotate `Scanner` for the sightline. The shoulder covers (`Mantle.L` and `Mantle.R`) move independently from the arms. The three amber cells, radiator stacks and ribbed conduits are visible geometry. The pivots support manual adjustments. The hoses are static and may need repositioning for a new pose.

## Baked model

**hunter_killer.glb** is a static 31,636-triangle mesh with a single PBR material. It has no camera, lights, skeleton, animations or gameplay dependencies. All four 4096 × 4096 maps are embedded. The tangent normals use the glTF +Y convention. Occlusion, roughness and metallic share the red, green and blue channels of the ORM map. Emission uses `KHR_materials_emissive_strength`.

The GLB stays under `raw_assets` for review. The project ignores this directory during import. Choose mobile texture sizes and LODs when the enemy goes into the game.

## Rebuilding

Use the project’s Blender 5.2 Python environment with Pillow, NumPy and DejaVu Sans Mono Bold. The saved blend itself needs no Python setup. Run these from this directory with the Python interpreter that has `bpy` installed. A separate output folder keeps hand edits intact.

```sh
python build.py --master --out rebuild
python build.py --bake 4096 --out rebuild
python build.py --view hero --size 1840 --samples 12 --out rebuild/previews
python build.py --view face --size 1440 --samples 14 --out rebuild/previews
python build.py --view hand rear --size 1160 --samples 10 --out rebuild/previews
python build.py --load rebuild/hunter_killer.glb --view front --out rebuild/inspection
```

The bake writes loose PNGs beside the GLB. It regenerates both meshes from the dimensions in `build.py`. Edits made directly to the saved blend do not propagate into that generator. `finish.py` controls paint, metal, wear and lighting. `markings.py` draws the stencils. `transfer.py` unwraps the lighter mesh, projects the high-detail surfaces in Cycles and exports the GLB using the project’s shared baking utilities.
