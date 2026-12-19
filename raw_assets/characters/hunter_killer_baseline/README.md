# HK-09 · Baseline hunter-killer

[Full body](previews/hero.png) · [Same-scale comparison](previews/scale.png) · [Low light](previews/portrait.png) · [Skull and optic](previews/face.png) · [Running blade](previews/foot.png) · [Side](previews/side.png) · [Rear](previews/rear.png) · [Baked mesh](previews/baked_front.png)

**Active design, further iterations planned.** Work in this folder for the default unit. Preserve the [original heavy](../hunter_killer/README.md) for a separate heavy or boss study.

The baseline keeps the single red optic, three amber chest cells and exposed claw mechanisms of the original HK-09. Each ankle carries a single upright carbon leaf with a short curved toe and a rubber wear strip. Recesses behind the cheek rails reveal the jaw supports. Thirteen chrome bars wrap around the mouth.

## Armament

[Rail cannon](previews/rail_cannon.png) · [Folding saw](previews/folding_saw.png) · [Charging in Godot](previews/charging.png) · [Saw struggle in Godot](previews/struggle.png)

The [combat controller](../../../src/ai/hk09/hunter_killer.gd) drives the existing locomotion rig. The [arm poses](../../../src/ai/hk09/armament.gd) use elbow hardpoints on `Forearm.L` and `Forearm.R`. The left cannon carries six copper stages around a split muzzle. The right cassette conceals a 308 mm black titanium–tungsten composite disc with a continuous ground edge. The hinge swings out and the spindle reaches roughly 12,800 rpm. Keep `Hinge` and `Disc` as separate pivots and `Induction` as a separate mesh so the charge shader can address it.

Run these commands from the project root with Blender 5.2's Python module and the audio dependencies below. The generator writes the two weapon GLBs in `assets/characters/hk09/` without rebuilding the body or changing the Blender master.

```sh
python raw_assets/characters/hunter_killer_baseline/armament.py
python raw_assets/audio/build_hk09_combat.py
bash tools/check.sh -gselect=test_hk09
```

## HK-09K Kestrel

[Hover over the docks](previews/kestrel.jpg) · [Two live missile passes in Godot](../../../docs/previews/hk09k_attack.mp4)

[Portrait 30 in the field guide](../../../docs/previews/graft_enemy_guide.pdf#page=10) shows the flight unit. The Kestrel uses the same skinned body, carbon blades and scanner. [The flight rig](../../../src/ai/hk09/kestrel_rig.gd) poses the limbs, sweeps the wings in tight spaces and aims each pod independently as the chassis banks. Keep the `WingL/R`, `EngineL/R` and `PodL/R` pivots intact. The separate missile faces local +Z. The alloy shader reads the flight hardware’s vertex colors and uses the original baked maps on the body.

Run from the project root with Blender 5.2’s Python module, NumPy and SciPy. The scripts rebuild the two flight GLBs and four sound cues. The demo uses two live passes with an invulnerable player and a scripted dodge on the second pass.

```sh
python raw_assets/characters/hunter_killer_baseline/kestrel.py
python raw_assets/audio/build_kestrel.py
godot --headless --import
godot --rendering-method mobile --resolution 1280x720 --disable-vsync --fixed-fps 30 --write-movie hk09k.avi -- --demo=hk09k
```

## Scale

Both versions stand on the same ground plane in the comparison. The original heavy is on the left. Its source files remain in the project's separate `hunter_killer` directory.

| Measured in the Blender bind pose | Original heavy | Revised baseline |
| --- | ---: | ---: |
| Ground to highest point | 2.571 m | 2.720 m |
| Outside of shoulder covers | 1.612 m | 0.991 m |
| Shoulder joint spacing | 1.032 m | 0.712 m |
| Width across chest assembly | 1.042 m | 0.715 m |

## What changed and what to check next

- The owner moved the default unit toward a tall walking exoskeleton. The hip line rose and the shoulder covers, chest and limb frames narrowed independently. Keep the joints round and the claws substantial. Check the open space at the waist and between hands and knees before resizing any part.
- The angular cheek arches leave real openings around the exposed jaw supports. The single red optic and reflective grille should read separately in low light. Keep the finish dark with chipped graphite, oily brushed metal, subdued orange and small worn stencils.
## Locomotion

[Watch the Godot motion study with sound](previews/locomotion.mp4). The close-up at 8.3 s plays at 40% speed until 10.2 s. The [Godot scene](../../../src/ai/hk09/hk09.tscn) faces local +Z. Place its origin at floor level. It can follow an optional Node3D `leader` on a clear, level path with a 2.4 m trailing gap. Without a leader it walks straight ahead.

| Clip | Duration at 60 fps | Travel | Cue |
| --- | ---: | ---: | --- |
| Walk | 80 frames | 0.78 m/s | Broad weight shift and overlapping contacts, with the scanner counter-rotating |
| Brace | 60 frames | stationary | Call `prepare_sprint()` during the walk. Both leaves load, the shin vents fire at 0.53 s and the arms swing forward into launch |
| Sprint | 38 frames | 10 m/s | Begins automatically after Brace. Call `walk()` to slow down |
| WallRun | 34 frames | 12 m/s | During Sprint call `wall_run(world_contact)` beside a parallel vertical wall. Call `leave_wall()` to return to Sprint |

Give the contact point the desired running height above the floor and a lateral offset to the wall. The demo uses 2.1 m high and 1.58 m to the side. The roll onto a wall takes 17 frames and the return to the floor takes 19. Godot handles travel, roll, steam, impact particles and positional audio. The GLB clips animate in place relative to the contact surface. The scene has no collision avoidance, wall detection, spawning or combat logic.

Movement references from [ASAP](https://asap-humanoid.github.io/) include the Unitree G1 [forward jump](https://asap-humanoid.github.io/static/videos/ASAP-Motion-JumpForward-Level3-1080P.mp4) at 1–3 s for the arm sweep and push-off, [lateral jump](https://asap-humanoid.github.io/static/videos/ASAP-Motion-SideJump_level3-1080P.mp4) at 1–2 s for single-leg loading, and [APT](https://asap-humanoid.github.io/static/videos/ASAP-Motion-APT-1080P.mp4) for upper-body balance. The speeds and wall traversal are fictional design choices.

## What to look and listen for

During the walk, both feet support the body for nine frames. The first blade compresses, partially unwinds, then reloads before toe-off. During the sprint, landings alternate every 19 frames. Starting at the left strike on frame 0, the pelvis drops about 15 cm and the socket compresses about 11 cm by frame 4. The blade straightens by frame 7, with the toe still planted. The shoulder covers follow the impact two frames late. The return stroke folds the blade behind the knee before reaching for the next plant.

The impact is a short contact sound, followed by the carriage stop and the rattle of the plates. The motor rises as the leg comes off load, then cuts out before the next strike. The sound banks for walking, running and wall contacts each have four variants. The brace has a separate winding sound and pressure release. The Godot `footfall` signal supplies the gait, side and world contact point. No contact is emitted during the airborne wall transfer.

The preview uses a tracking microphone and a small room reverb. Its brief camera movement at each contact is local to the preview. In the game the sound uses the existing positional SFX pool and the dust uses the shared FX pool.

## Editing in Blender

Open **HK-09_Baseline.blend** in Blender 5.2. The procedural shaders, ten packed stencil masks, bevels, lighting, camera and compositor are included. Use F12 to see the metal finish and glowing optic. Solid mode uses simplified material colors. The studio is in its own collection.

Select the 27-bone `Chassis` armature in Pose Mode. Choose an action in the Action Editor. The saved timeline loops Walk on frames 0–79. Each action has a terminal key at its full duration. Use Rest Position to inspect the original staggered stance.

`motion.py` solves the two rigid leg links from the hip and ankle positions. `Spring` carries the bearing, `Blade` pins the clamp, `Bow` deflects the middle of the leaf and `Toe` holds the contact patch flat. The deformation is keyed. Keep the Godot speeds and motor release offsets in sync with `GAITS` in the generator. Contact intervals come from the imported clip durations.

## Baked models

**hunter_killer_baseline.glb** contains 32,796 triangles and one material with four embedded 4096 × 4096 maps. The same bake generates **hunter_killer_baseline_2K.glb** with identical geometry and 2048 × 2048 maps. Copy the smaller file to `assets/characters/hk09/hk09.glb` for Godot. Both exports face +Z in Godot (−Y in Blender) and exclude the studio.

| Map | Encoding |
| --- | --- |
| Base color | sRGB |
| Normal | Tangent space, glTF +Y, linear |
| ORM | Red = ambient occlusion, green = roughness, blue = metallic, linear |
| Emission | sRGB, with `KHR_materials_emissive_strength` set to 24 |

The game ignores `raw_assets` during import. The standalone scene uses the 2K asset. Mobile performance and LODs are separate from these texture sizes.

## Continuing the design safely

1. Start a revision from this folder on a new branch. For hand edits, use **Save As** on the Blender master first. Keep a copy of any unsaved or uncommitted work before generating files.
2. Decide where the change lives. `build.py` constructs both meshes in millimetres. `--master` and `--bake` both start from that code. They cannot read edits made in Blender. Carry hand edits back into the generator before rebaking, or keep the edited blend and bake from it separately. **Omitting `--out` writes into this directory and can overwrite the saved work.**
3. For procedural edits, use `frame`, `trunk`, `arm` and `leg` for proportions, `head` for the skull, and `spring_path`, `leaf` and `spring_foot` for the supports. The `hi` branches add details to the master. Keep silhouette changes in both meshes. `finish.py` controls the surface and lighting, `markings.py` the stencils and `transfer.py` the UV layout and bake. Preserve the extra UV space for the scanner, springs and blades.
4. Build into a fresh folder. Compare at native scale with the heavy, check hose ends and circuit boards for gaps, and inspect both blade clamps. Verify planted tips stay at ground level. Reopen the new blend to check the armature and packed masks.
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


## Rebuilding sound and the preview

From the project root, with NumPy, SciPy, Godot 4.7 and FFmpeg available, run the following after copying the 2K GLB to the game. Use a local display or a virtual X server for movie recording.

```sh
python raw_assets/audio/build_hk09_sfx.py
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/scene/test_hk09.gd -gdir= -gexit
godot --rendering-method gl_compatibility --resolution 1280x720 --disable-vsync --fixed-fps 60 --write-movie hk09.avi res://raw_assets/characters/hunter_killer_baseline/preview.tscn
ffmpeg -i hk09.avi -vf "fade=t=out:st=11.52:d=0.27,format=yuv420p" -af "volume=-1.4dB,afade=t=out:st=11.47:d=0.32" -c:v libx264 -crf 16 -c:a aac -b:a 224k -movflags +faststart hk09.mp4
```
