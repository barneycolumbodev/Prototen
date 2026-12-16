# HK-09 · Baseline hunter-killer

[Full body](previews/hero.png) · [Same-scale comparison](previews/scale.png) · [Low light](previews/portrait.png) · [Skull and optic](previews/face.png) · [Spring and heel](previews/foot.png) · [Side](previews/side.png) · [Rear](previews/rear.png) · [Baked mesh](previews/baked_front.png)

**Active design, further iterations planned.** Work in this folder for the default unit. Preserve the [original heavy](../hunter_killer/README.md) for a separate heavy or boss study.

The baseline keeps the single red optic, three amber chest cells and exposed claw mechanisms of the original HK-09. The long lower limbs end in curved composite springs with separate heel links. Recesses behind the cheek rails reveal the jaw supports. Thirteen chrome bars wrap around the mouth.

## Scale

Both versions stand on the same ground plane in the comparison. The original heavy is on the left. Its source files remain in the project's separate `hunter_killer` directory.

| Measured on the Blender masters | Original heavy | Revised baseline |
| --- | ---: | ---: |
| Ground to highest point | 2.571 m | 2.720 m |
| Outside of shoulder covers | 1.612 m | 0.991 m |
| Shoulder joint spacing | 1.032 m | 0.712 m |
| Width across chest assembly | 1.042 m | 0.715 m |

## What changed and what to check next

- The owner moved the default unit toward a tall walking exoskeleton. The hip line rose and the shoulder covers, chest and limb frames narrowed independently. Keep the joints round and the claws substantial. Check the open space at the waist and between hands and knees before resizing any part.
- The angular cheek arches leave real openings around the exposed jaw supports. The single red optic and reflective grille should read separately in low light. Keep the finish dark with chipped graphite, oily brushed metal, subdued orange and small worn stencils.
- The boots became J-shaped spring blades. In profile, keep the gap between the front tread and short trailing heel visible. Check each side separately because the stance is staggered.
- The heavy and boss concepts are future work. This revision covers the character model only.

## Editing in Blender

Open **HK-09_Baseline.blend** in Blender 5.2. The procedural shaders, ten packed stencil masks, bevels, lighting, camera and compositor are included. Use F12 to see the metal finish and glowing optic. Solid mode uses simplified material colors. The studio is in its own collection.

The 23 named pivots under `Pelvis` control rigid assemblies. Select a pivot in the Outliner and rotate it to adjust a part.

- `Scanner` controls the head. `Cervical` controls the neck beneath it.
- `Mantle.L` and `Mantle.R` move the shoulder covers independently.
- `Spring.L` and `Spring.R` turn each foot at its ankle. The child pivots `Heel.L` and `Heel.R` swing the small rear supports. Use local X (R, X, X) to rotate around the bearing pins. Both heels and both forefeet touch Z = 0 in the saved stance.

These are manual posing controls. The curved blades are rigid geometry. Hoses may need adjustment for a different pose. The model includes no skeleton, animation, physics or gameplay logic.

## Baked models

**hunter_killer_baseline.glb** contains 35,212 triangles and one material with four embedded 4096 × 4096 maps. The same bake generates **hunter_killer_baseline_2K.glb** with identical geometry and 2048 × 2048 maps. The repository keeps the 4K export. The separate download names the smaller file **HK-09_Baseline_2K.glb**. Both are static, face +Z in Godot (−Y in Blender) and exclude the studio.

| Map | Encoding |
| --- | --- |
| Base color | sRGB |
| Normal | Tangent space, glTF +Y, linear |
| ORM | Red = ambient occlusion, green = roughness, blue = metallic, linear |
| Emission | sRGB, with `KHR_materials_emissive_strength` set to 24 |

The game ignores `raw_assets` during import. This is a model for review and later integration. Mobile performance and LODs are separate from these texture sizes.

## Continuing the design safely

1. Start a revision from this folder on a new branch. For hand edits, use **Save As** on the Blender master first. Keep a copy of any unsaved or uncommitted work before generating files.
2. Decide where the change lives. `build.py` constructs both meshes in millimetres. `--master` and `--bake` both start from that code. They cannot read edits made in Blender. Carry hand edits back into the generator before rebaking, or keep the edited blend and bake from it separately. **Omitting `--out` writes into this directory and can overwrite the saved work.**
3. For procedural edits, use `frame`, `trunk`, `arm` and `leg` for proportions, `head` for the skull, and `spring_path`, `leaf` and `spring_foot` for the supports. The `hi` branches add details to the master. Keep silhouette changes in both meshes. `finish.py` controls the surface and lighting, `markings.py` the stencils and `transfer.py` the UV layout and bake. Preserve the extra UV space for the scanner, springs and heels.
4. Build into a fresh folder. Compare at native scale with the heavy, check hose ends and circuit boards for gaps, and rotate each heel around its pin. Verify both pairs of ground contacts in the neutral pose. Reopen the new blend to check the pivots and packed masks.
5. Inspect the exported GLB after reimport. Check the red optic, grille, markings and tread in the baked view. In Godot, check scale, material count and all four maps. Keep the mesh and its baked textures together after UV changes. Update the baseline sources, master, export, previews and measurements together once the revision passes review.

## Rebuilding

The saved Blender file works on its own. For generation, run the following from this directory with Blender 5.2's `bpy` Python environment, NumPy, Pillow and DejaVu Sans Mono Bold. Preserve the relative path to `../../_lib/bakeutil.py`. A separate output folder protects edits to the master.

```sh
python build.py --master --out rebuild
python compare.py rebuild/HK-09_Baseline.blend rebuild/previews/scale.png
python build.py --bake 4096 --out rebuild
python build.py --view hero --size 1770 --samples 12 --out rebuild/previews
python build.py --view face foot --size 1200 --samples 10 --out rebuild/previews
python build.py --view rear side --size 1040 --samples 7 --out rebuild/previews
python build.py --load rebuild/hunter_killer_baseline.glb --view front --size 1190 --samples 7 --out rebuild/inspection
python portrait.py 1180 13 rebuild/previews/portrait.png
```

The 4096 bake writes both GLBs and loose PNGs for each size. `compare.py` links the archived heavy and the supplied master at native scale for one render. `portrait.py` always reads the master in the current directory, so its preview shows the saved version. The reimport command writes `front.png`, which is stored here as `previews/baked_front.png`.
