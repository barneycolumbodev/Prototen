# HK-09 · the headsman

The common hunter-killer, redesigned 2026-12-31 (owner: "a feared assassin droid ... something that causes dread on the battlefield"). One idea decides every part: **an executioner**. A torn thermal shroud over oxide-black slabs, edges dressed on a wheel before every job, and one red eye in a scowling mask.

| Part | Why it looks like that |
| --- | --- |
| Hood, half-cape, split coat | It hides its heat and its outline. The cape covers the saw arm; the lining is dull red. Simulated cloth, weighted to the bones |
| Mask | Two flat facets and a keel. One eye, its left; two slits for the other |
| Chest | An inverted sword down the middle with the three power cells let into the fuller; scythe-blade ribs either side |
| Edges | Ground bright only where they face you (`honed`, `scythe`). Everything else is black |
| Left forearm (2027-01-01) | The K-40's accelerator, clamped on by somebody else: its own grey paint, its own serials (31 昆明, 试 K-40), copper coils, the sight blades it was made with. It doesn't match, and isn't meant to |
| Left pauldron | One broad stroke of oxide red, half worn off, and a tally someone keeps with a scriber |

The joints, the stance, the clips, the running blades' contact points and both weapon hardpoints are the old model's, so nothing in the game moved. The gunship on the same skeleton is [HK-09F](../hunter_killer_flight/README.md); the tools all three machines share are in [the shop](../hunter_killer_shop/README.md).

## Rebuilding

From this folder, with Blender 5.2's `bpy` (`/opt/bpy-venv/bin/python`), numpy, scipy, shapely, Pillow. Keep `--maps` and `--out` outside the repository.

```sh
python build.py --view hero face rear --size 900 --samples 6 --out <scratch>     # look at the master
python build.py --bake 2048 --maps <maps> --out <out>                            # about 75 s: hk09.glb
python build.py --finish --maps <maps> --out <out>                               # grade and export again, 3 s
python build.py --weapons --bake 1024 --maps <maps> --out <out>                  # rail_cannon.glb (the HK-09F's), folding_saw.glb, splinter_arm.glb (baked at 2048), splinter_arm_blades.glb
../../../tools/blender.sh pilot_arms.py                                                            # the forearms and fists a pilot sees, cut from hk09.glb
python build.py --load <out>/hk09.glb --view hero --out <scratch>                # look at what was exported
python shroud.py cape|coat|hood                                                  # simulate a garment again (1 to 12 min), into drape/
```

Copy the GLBs to `assets/characters/hk09/`, run `python3 raw_assets/_lib/glb_textures.py` on each (their maps move to `textures/`; keep the `.import` files), then `godot --headless --import`. See it on a map with [the shop's stage](../hunter_killer_shop/README.md).

`body.py` is the shape, `shroud.py` the cloth, `arms.py` the cannon, the shard gun and the saw, `finish.py` the materials, `markings.py` the paint, `motion.py` the skeleton and clips (unchanged). Keep `Induction`, `Hinge` and `Disc` as separate parts: the game lights the first and turns the other two. The six coil stages must stay between 340 and 680 mm along the barrel.

The design before this one is `HK-09_Baseline.blend`, `hunter_killer_baseline.glb`, `armament.py`, `compare.py`, `portrait.py` and `previews/`; nothing in the game uses them.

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

## Rebuilding sound and the preview

From the project root, with NumPy, SciPy, Godot 4.7 and FFmpeg available, run the following after copying the 2K GLB to the game. Use a local display or a virtual X server for movie recording.

```sh
python raw_assets/audio/build_hk09_sfx.py
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/scene/test_hk09.gd -gdir= -gexit
godot --rendering-method gl_compatibility --resolution 1280x720 --disable-vsync --fixed-fps 60 --write-movie hk09.avi res://raw_assets/characters/hunter_killer_baseline/preview.tscn
ffmpeg -i hk09.avi -vf "fade=t=out:st=11.52:d=0.27,format=yuv420p" -af "volume=-1.4dB,afade=t=out:st=11.47:d=0.32" -c:v libx264 -crf 16 -c:a aac -b:a 224k -movflags +faststart hk09.mp4
```
