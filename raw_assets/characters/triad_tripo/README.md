# Triad character art

The game loads 12 fitted characters, two Grenadier variants and a shared jet pilot. Each has one intact surface, a matching set of 12 damage pieces and a skin for the shared 23-bone rig. The clothing and accessories are cosmetic. Weapon, armor, boss equipment, collision and damage behavior still come from the enemy config.

[Chinatown before and after](../../../docs/previews/triad_street_cast.jpg) · [Full cast](../../../docs/previews/triad_lineup.jpg) · [Jacket prints](../../../docs/previews/triad_prints.jpg) · [Pilot gear](../../../docs/previews/triad_pilots.jpg) · [Motion review](../../../docs/previews/triad_motion.mp4)

## Rebuild

Run from the project root. The source meshes are the checked-in `<id>/master.glb` files. Rebuilding them is offline. The Blender wrapper accepts an installed Blender or a Python with the `bpy` module via `BPY_PY`. These exports used bpy 5.2.3 and NumPy.

```sh
art=raw_assets/characters/triad_tripo
tools/blender.sh "$art/build.py" gun_bomber --mesh-only
tools/blender.sh "$art/build.py" gun_older --bandana --mesh-only
```

Use `--mesh-only` for proportions, weights or hardware changes. Omit it to rebuild the character's texture maps from the master as well. This requires Pillow and SciPy. The full roster can be rebuilt with the following loop.

```sh
art=raw_assets/characters/triad_tripo
for master in "$art"/*/master.glb; do
    id=$(basename "$(dirname "$master")")
    tools/blender.sh "$art/build.py" "$id" --mesh-only || exit 1
done
for id in gun_older sum_singlet; do
    tools/blender.sh "$art/build.py" "$id" --bandana --mesh-only || exit 1
done
tools/blender.sh "$art/build.py" jet_pilot --mesh-only
tools/blender.sh raw_assets/characters/jet_rig/build.py --out assets/characters/jet_rig/jet_rig.gltf
godot --headless --import
```

## Field and flight gear

* The ID names describe the source masters. Both Lanterns and the two younger Gunmen wear a fitted mesh vest over a cargo jacket. The old hair is cut at the hat band. The vest uses tiles 30 and 31 for open weave and bar-tacked tape. The weave is opaque and works with both body shaders.
* The Enforcers wear their built-in carriers. The battery and motor frame in `load_frame` connect the spine to the clavicles and upper arms. The arm cuffs sit above the cut. Gameplay armor still comes from the role.
* `jet_pilot` uses the `gun_bomber` master and shares its base, normal and ORM textures. Its weights, gear and leather finish are separate. Rebuild it when the master changes. Its report is `gun_bomber/build_info_pilot.json`.
* `../jet_rig/build.py` bakes the turbines, articulated landing frame, oxygen mask and helmet with Cycles. It uses the vendored typeface with fontTools and Brotli for the fuel warning. The nozzle and weak point coordinates must match `JetHardware`. Vertex colors encode limb visibility, nozzle heat, painted markings and glass. `data/enemies/jet/{kite,hornet}.tres` control the identification colors.
* The toes point down in hover and the soles lead the kick. In the landing, the rear ankle follows a circular arc about the toe. The right hand holds the rifle clear of the ground as the pilot braces. These poses live in `../triad/build.py` on the common skeleton.

## Change a look

* **Fit.** `build.py` solves the source joints and binds each master. `fit.py` positions the eyes, shapes the neck and sleeves, separates the trousers and makes wrist sockets. Check the shoulder in both idle and aim. The left arm rolls in as it reaches across the chest.
* **Gear.** Start with `STYLES` and `dress()` in `kit.py`. Coordinates are millimetres, Y up, Z towards the viewer. The visor, eye, jaw, receiver, collar, chest rig, shoulder shells, cuffs, gloves and pockets are assembled in Blender. A module has bone weights for animation and a part assignment for dismemberment. A shoulder guard above the arm cut stays on the torso. The gloves use the hand and finger bones. The boss's Gauss arm and diamond pendant are equipped separately by `BossHardware`.
* **Texture.** The original maps use U below 0.94. The reserved strip contains flesh caps and bandanas. Hardware uses the next UV square. Run `python3 raw_assets/characters/triad_tripo/markings.py` to redraw the shared 1024² kit sheet, then reimport. It uses NumPy, Pillow, Noto Serif CJK Bold and DejaVu Sans Mono Bold. The top half holds the two worn back prints. The bottom half is an 8×4 grid. Tile numbers select material properties in `src/ai/triad_finish.gdshaderinc`.
* **Variation.** `TriadLook.FINISHES` lists each body's fabric mask, three dyes and two indicator colors. The shader also projects a print in bind space, so seams between UV islands don't interrupt the design. A hash of the spawner's current random state selects these details without consuming a gameplay roll. Only the body ID enters the mesh cache. The Incense Master has a fixed color scheme.

## Review in Godot

```sh
scene=res://raw_assets/characters/triad_tripo/preview.tscn
godot --rendering-method mobile --resolution 1680x960 "$scene" -- res://screenshots/triad all
godot --rendering-method mobile --resolution 1680x960 "$scene" -- res://screenshots/triad flight
godot --rendering-method mobile --resolution 1680x960 "$scene" -- res://screenshots/triad street
godot --rendering-method mobile --resolution 1440x810 --fixed-fps 24 "$scene" -- res://screenshots/triad motion
godot --headless -s addons/gut/gut_cmdln.gd -gdir= -gtest=res://tests/scene/test_tripo_bodies.gd,res://tests/scene/test_jet.gd -gexit
```

The studio captures standing, closer front and rear views, aim and running poses. Replace `all` with a row number from 0 to 2 for one group. The flight pass shows the pilots in hover, landing and kick poses. The street and motion modes stage the actual enemy scenes in Chinatown, with its environment, rain and shop lighting. Append a group number from 0 to 5 to capture only that group. Motion writes numbered PNG frames at 24 fps. Keep this scene out of the shipping levels.

The review reel uses groups 0, 4, 3, 1, 5 and 2 in that order. To encode another take after the motion pass, run the following in the capture directory.

```sh
ffmpeg -framerate 24 -i shot0_%03d.png -framerate 24 -i shot4_%03d.png \
    -framerate 24 -i shot3_%03d.png -framerate 24 -i shot1_%03d.png \
    -framerate 24 -i shot5_%03d.png -framerate 24 -i shot2_%03d.png \
    -filter_complex '[0:v][1:v][2:v][3:v][4:v][5:v]concat=n=6:v=1:a=0,format=yuv420p' \
    -movflags +faststart -c:v libx264 -preset slow -crf 20 triad_motion.mp4
```

The Hatchet Man's chop comes from `../triad/build.py`. The recovery keys move the grip around the ribcage after the hit at 0.46 s. Rebuild the shared animation if changing that path. The body build only adjusts geometry and skin weights.
