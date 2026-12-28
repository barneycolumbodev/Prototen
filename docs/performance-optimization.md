# Performance and image checks, 2026-12-28

Compared with `c4203ce7` using Godot 4.7.2. This is the source from GitHub build 482. The target is the Moto G 5G (2025). All timing measurements here are from Linux in the cloud.

**What to expect from build 482.** At 50 FPS, budget for roughly 0–3 extra FPS. The upper end assumes the CPU is the bottleneck and its savings on the phone match the controlled Linux fights. At the default cap, a scene already running at 60 FPS stays at 60. Graphics cost, thermal throttling and frame pacing on the Moto G remain unmeasured. The slowest frames gave mixed results.

## What changed

- **Loading a map.** Assemble each compound collider and set up the scenery before it enters the scene tree. This avoids rebuilding a growing physics body once per shape. Outdoor maps reuse the parsed layout. Cover sampling first tests a box around four candidate positions. If it could contain a low obstacle, run the original ground, clearance and cover tests in their original order.
- **Spawns and deaths.** Keep the source meshes for cuts in a shared bank. Each live rig can omit eleven hidden mesh nodes. Pack the same rest positions and normals with fewer script operations. Loose pieces move as rigid bodies and need no skin weights. Collect late worker results across map changes. Build ragdoll joints and collision exceptions before attaching the simulator.
- **Each frame.** Reuse sight and projectile queries, resolve the current weapon once for its pose, and avoid rebuilding the holstered list. Stop polling fully stocked enemy reserves. Leave an unchanged player capsule alone. Skip finished effects, empty pools, unchanged material updates and work on an invisible destroyed rig.
- **Effects.** Keep original launch and landing order. Wait until the next landing is due to scan the queue. Submit fewer unused instances of fire, smoke and drops. Reset decal slots that could reappear. Skip wound, material and rain calculations outside their contribution to the image.

The update keeps the graphics presets, resolution policy, 4× MSAA default, camera, lighting, textures, LOD thresholds, effect budgets, spawn limits, damage tuning and simulation rates. No import preset or game asset changed.

## Measurements

### Full fights

Both versions ran the Chinatown docks probe in the same Linux release template, with game data exported through the Android preset. This measures game logic and physics without graphics or audio playback. The probe advances the simulation at a fixed 60 Hz, so a measured 6 ms here cannot be translated directly into a displayed FPS. In particular, the game's headless mode waits for a mesh-building worker that can run in parallel with normal play.

**Release code, separate cores.** There were 12 pairs of 35-second fights and 8 pairs of 24-second steady scenes. Each run followed a six-second warm-up. The M14 bot selects a target every 0.45 seconds in fights. In the steady scene the bot is off. Both versions ran at the same time, each on a separate group of two logical CPUs. They traded groups after each pair.

The first comparison showed no clear average benefit. In the fight, the update took less CPU time in three of six complete swaps. The slowest 1% took longer in five of six swaps. Per-swap CPU results varied from 8% faster to 25% slower. These runs leave phone performance unresolved.

| Time per frame | Fight, ms | Time saved | Steady, ms | Time saved |
| --- | ---: | ---: | ---: | ---: |
| Main thread CPU | 6.43 → 6.37 | -2.4% (3/6) | 4.93 → 4.72 | -3.0% (2/4) |
| Mean elapsed | 6.71 → 6.62 | -2.3% (3/6) | 5.04 → 4.80 | -3.1% (1/4) |
| Median elapsed | 6.12 → 6.15 | -1.8% (3/6) | 4.55 → 4.31 | -3.3% (2/4) |
| 95th percentile elapsed | 10.62 → 11.03 | -3.8% (3/6) | 7.65 → 7.28 | -1.7% (2/4) |
| Mean of slowest 1% | 36.89 → 39.68 | -14.1% (1/6) | 23.89 → 27.29 | -15.6% (1/4) |

Time columns give the median of run results for build 482 → optimized. Savings use the geometric mean of the after/before time ratios, with the sign reversed so a positive percentage means less time. Each swap consists of two pairs, one with each assignment of the CPU groups. This cancels a fixed difference in speed between the groups. Parentheses count swaps that favored the optimized build. These percentages can differ from comparing the two separate medians.

The fight covered 26,055 original and 26,081 optimized frames. Steady runs covered 11,520 original and 11,520 optimized frames. The same encounter and bot seeds give similar conditions. Hit reactions, time spent in hit stop and the number of objects in play still vary. The main thread CPU measurement excludes time waiting to be scheduled. Elapsed measurements include scheduling and work on other threads. The cloud host was shared.

**Checking the result on the same core.** In the first test, even the same build varied substantially between CPU groups. No pair of fights had the same number of simulation ticks. To better isolate script and simulation cost, the next runs shared one CPU between the two versions of the game. In this arrangement a build spends some wall time waiting for the other build. The comparison uses only time the CPU spent executing each game.

For these checks the same Linux release template loaded unpacked copies of the two projects. Disposable test code set repeatable random streams and recorded frame numbers, enemy and ragdoll counts, mesh jobs and random generator counts. The probe still used the original targets and spawn seeds. These extra controls are excluded from the APK. Physics and event timing can still diverge, so the results include every pair.

In the first 12 same-core fights, the update used 5.1% less main thread CPU time per frame across the pairs. It took less time in 11 of 12. Four pairs matched all of the recorded event counts and tick sequences. The same calculation in those four gave a 5.9% reduction. Only whole-run averages are used for this set because the Linux scheduler counter sometimes updated less often than once a frame.

A second check used six new fight seeds and four steady seeds. Each ran twice with the order of the builds reversed. A Linux-only timing extension read the main thread clock and the entire process clock at consecutive frame boundaries. The whole process includes worker threads. This measures how much CPU time frames required, independent of how long other processes took. The two series ran on separate CPU groups.

| CPU time per frame | Fight, ms | Time saved | Steady, ms | Time saved |
| --- | ---: | ---: | ---: | ---: |
| Main thread, mean | 6.48 → 6.10 | +5.6% (11/12) | 5.50 → 5.37 | +4.0% (8/8) |
| Main thread, median | 5.72 → 5.39 | +6.3% (12/12) | 4.51 → 4.46 | +4.4% (7/8) |
| Main thread, 95th percentile | 12.04 → 10.84 | +5.9% (11/12) | 10.89 → 10.88 | +2.5% (6/8) |
| Main thread, mean of slowest 1% | 33.97 → 32.21 | +4.4% (7/12) | 36.26 → 34.59 | +2.6% (4/8) |
| All threads, mean | 7.49 → 7.10 | +5.2% (11/12) | 6.30 → 6.13 | +3.9% (8/8) |
| All threads, mean of slowest 1% | 42.59 → 38.38 | +6.2% (7/12) | 46.72 → 42.95 | +5.6% (6/8) |

Time columns again show medians of the runs. Percentages compare time within pairs. Parentheses count individual pairs with lower CPU time. Of the 12 fight pairs, 3 agreed on all recorded event counts and tick sequences. In steady scenes 7 of 8 agreed.

Over all 24 same-core fights, the main thread used 5.3% less CPU time per frame and improved in 22 pairs. For the 7 pairs with identical recorded counts and tick sequences, the change was 5.7% less time. Both figures use the game probe's whole-run thread counter. This sample describes the Linux test workloads.

The slowest frames require caution. The first set of release runs showed an increase in elapsed time for the slowest 1%. The same-core test found a smaller average CPU cost for these frames, with individual runs moving in both directions. CPU cost and elapsed time include different things. A stall while waiting on a worker, the GPU or Android can still be visible to the player. There is no confirmed reduction in phone stutter.

### Individual operations

These timings isolate pieces of work. They overlap and cannot be added together to predict frame rate. The runs used the headless editor on two logical CPUs while no other test or render was active. Each comparison alternated the old and new code in the same process.

| Operation | Original | Optimized |
| --- | ---: | ---: |
| Tick 19 holstered weapons | 53.3 µs | 22.7 µs |
| Check an already stocked 11-role reserve | 12.1 µs | 0.15 µs |
| Advance 48 pending landings with none due | 31.2 µs | 1.0 µs |
| Update the stationary first-person weapon | 124.3 µs | 104.0 µs |
| Merge intact character geometry | 5.37 ms | 1.74 ms |
| Merge the split mesh used on a first cut | 8.76 ms | 4.10 ms |
| Merge a detached arm | 1.44 ms | 0.61 ms |
| Build and start the physical skeleton | 0.448 ms | 0.397 ms |

The per-frame rows are median time per call over 31 pairs of blocks after warm-up. Within pairs, the median reduction was 59% for holstered weapons and 13% for the first-person update. Standing capsule updates were too variable to quantify. Geometry rows cover the array merge on the hooded gunman, 33 paired blocks with six merges each. All compared arrays were identical except the omitted bone and weight arrays on the rigid piece. The skeleton test rotated three construction orders over 120 runs each. Bone names, indices, transforms, collision layers and masks, simulation flags and exception counts agreed.

### Map setup

Elapsed milliseconds for the named step, medians of 15 runs each. Column pairs show original → optimized. Collision timing includes adding the bodies to the tree. Cover timing uses the full scene, including doors and glass.

| Map | Collision shapes | Cover scan | Cover points |
| --- | ---: | ---: | ---: |
| Chinatown | 38.1 → 15.6 | 79.7 → 65.0 | 105 |
| Golden Dragon | 83.8 → 14.3 | 90.5 → 88.9 | 135 |
| Deadweight | 16.8 → 6.1 | 33.3 → 30.8 | 103 |
| Red Teak | 201.3 → 17.6 | 50.3 → 47.2 | 72 |
| Deep Water | 218.6 → 28.2 | 38.3 → 31.0 | 15 |

Collision assembly took 59–91% less time. Loading art, navigation, sound and shaders is separate. The cover timings on Golden Dragon, Deadweight and Red Teak were close enough to vary in either direction across pairs. The ordered arrays of all 430 cover positions matched on every pass.

## Image and behavior checks

All captures used 1280×720 and the same settings on both sides. The cloud used Godot Mobile Vulkan on a software renderer, plus a separate OpenGL compatibility check. Native PNGs were compared before making any previews. This checks the scenes sampled here. GPU timing and driver behavior on the phone remain open.

| Scene | Byte-identical PNGs | Result |
| --- | ---: | --- |
| Eight fixed cameras per map | 40 / 40 | Draw count, triangle count and texture memory matched. Reported video memory ranged from unchanged to 1.2 MB lower. |
| First-person weapon stills | 6 / 6 | Scope, rifles, pistol and shotgun |
| Clothing, wounds and split meshes | 27 / 27 | Three outfits, nine views and wound states each |
| Fire and smoke | 10 / 10 | One test submitted 120 of the original 320 instance slots. |
| Drops, decals and cleared slots | 10 / 10 | At one point 420 slots were submitted in place of 768. The same test still used all 768 when full. |
| OpenGL compatibility | 40 / 40 | 27 clothing views, 10 fire views and three Chinatown views |
| Controlled firing, Chinatown | 0 / 2 | 58 pixels differed in the burst and 68 in the flame frame. The largest channel difference was 10 out of 255. |
| Controlled firing, Golden Dragon | 1 / 2 | 100 pixels differed in the burst, by up to 4 out of 255. The flame frame matched. |
| Eight-view weapon sequence with scripted firing | 0 / 8 | Moving rain and small shading differences were visible in comparisons. Mean absolute differences ranged from 0.000009 to 0.263 per channel out of 255. Some individual pixels differed by up to 200. |

The first uncontrolled firing comparison used independent random spread. A different shot count moved the camera. Those two frames were kept separately and excluded from the controlled results. The capture tool now seeds the weapon and effects for staged shots. Gameplay randomness is unchanged.

The full eight-view sequence produced identical 44-line event logs in both builds. Shorter firing-only runs began in a fresh scene on each map. All 34 Chinatown and 36 hotel log lines matched their corresponding originals, including timing, ammunition, camera transforms, shot directions and impacts. Across the four firing-only frames 226 of 3,686,400 pixels differed (0.0061%). Small variations also occurred on repeat captures of the unchanged original, where 30 of 32 PNGs matched exactly. The replay checks establish matching behavior at the logged points. They cannot rule out every visual difference in motion.

### Verification

- The optimized checkout passed 531 script loads and 511 distinct targeted tests across 67 files, with 6,113 assertions after removing overlaps. This covers the systems touched by this pass. The full CI suite was outside the local run.
- Some headless tests and benchmark runs reported objects still present at shutdown in both builds. Counts differed by run. An earlier candidate run logged a dummy-renderer texture error. Both the focused rerun and the repeated group passed without that error. An original-build check also reported an unreleased dummy texture at exit. These runs do not establish the cause of those warnings or long-session phone memory use.
- The unchanged original failed one shotgun comparison and one grenade assertion in separate runs. The shotgun test was firing past pieces of the previous target and its dropped gun. It now clears that lane, pairs four poses and seeds projectile deflection in addition to spread. Matched runs produced the same hit counts by body part and the same recorded damage for all 16 shells. The grenade check fixes the muzzle pose and the first shot's scatter. Its landing target matched. Random fragments still caused a small difference in damage. These are test fixtures only. Both builds passed all 14 tests in these two files with the corrected fixtures and unchanged thresholds.
- The release export has 8,128 entries, the same as the original. The differences are 31 compiled scripts, three shader includes and two shaders. The regular Android APK passed v2/v3 signature, alignment, ZIP integrity and the project's 332-file data check. Comparing uncompressed bytes found all 3,262 imported resources (1,226,297,404 bytes), 3,271 asset entries and 676 data and exported-resource entries unchanged from the baseline. All 914 code entries checked against the tested release pack matched.
- The regular APK uses the same GRAFT application ID and certificate as GitHub Actions build 482, version code 483 and the project's lossless texture compression step. The diagnostic version label reads `482 + local optimization`. These APK settings apply to the local export. The repository's versioning and signing workflow is unchanged. Installation and physical device performance remain unverified.

## Repeat the comparison

1. Import the original and current projects with the same version of Godot. Use the current `tools/views.sh` for both captures. For the firing comparison, copy the current `src/core/debug/fixed_views.gd` into a disposable copy of the original checkout before import. This gives both sides identical spread and effect seeds without changing gameplay. The checks also used passive shot and impact listeners for the event logs. Choose fresh output directories.
2. From the current checkout, run the following commands. `BASE` points to the imported original checkout. The capture director holds adaptive resolution and the script uses Mobile Vulkan, 1280×720 and a fixed step of 1/30 s. Software rendering may need a larger `VIEW_TIMEOUT`.
3. Inspect `differences.json` for changed pixels in the original RGB images and `measure.json` for draw calls, triangles and memory. The JPEG is a preview. Repeat moving scenes on an unchanged build to check variance. Use `METHOD=gl_compatibility` for an additional OpenGL check.

```bash
PROJECT="$BASE" tools/views.sh /tmp/graft-before
tools/views.sh /tmp/graft-after /tmp/graft-before
PROJECT="$BASE" MAPS=chinatown VIEWS="$PWD/tools/views/combat.json" tools/views.sh /tmp/kit-before
MAPS=chinatown VIEWS="$PWD/tools/views/combat.json" tools/views.sh /tmp/kit-after /tmp/kit-before
export VIEWS="$PWD/tools/views/combat.json" ONLY=burst,flame MAPS="chinatown hotel"
PROJECT="$BASE" tools/views.sh /tmp/action-before
tools/views.sh /tmp/action-after /tmp/action-before
```

For the CPU comparison, use Linux and four available logical CPUs. Put each Android export pack next to a matching Godot Linux release template, as `game.pck` and `game.x86_64`. Use an empty output directory for each comparison. The tool uses `taskset`, runs the builds together, swaps their CPU assignments each pair and saves the raw logs and paired medians. The equivalent single run is `./game.x86_64 --headless --audio-driver Dummy --fixed-fps 60 -- --perf=35`.

```bash
python3 tools/perf_compare.py before/game.x86_64 after/game.x86_64 fight --pairs 12 --seconds 35
python3 tools/perf_compare.py before/game.x86_64 after/game.x86_64 steady --pairs 8 --seconds 24 --calm
```

On the phone, use **Pause → Benchmark**. Compare the same graphics and frame cap settings on a cool device. For a fixed pixel budget, turn adaptive resolution off for both runs, then restore the original setting. The five maps each take ten seconds to warm up and ninety seconds to measure. Check measured 3D scale per map, slowest 1%, GPU time, thermal steps and pipeline compilations during play. With adaptive resolution on, each map can settle at a different scale during warm-up. The report shows both the requested and measured scales.
