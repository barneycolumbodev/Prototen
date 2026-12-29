# Map fights after the weapon update

The starting point is **PR #132** (`ffb82fd6`), including the [previous performance work](performance-optimization.md) in PR #131. The target is the Moto G 5G (2025) at 60 FPS. The reported problem was about 30 FPS during fights with occasional long pauses. The measurements below come from Linux. Actual play on the phone is still unmeasured.

The twelve refinished first-person weapon files together went from 225,007 to 229,607 source triangles. Only the selected gun and any active second gun need to be drawn. This pass keeps the new finishes, both reflex sights, all gun and arm geometry, skinning, recoil and reload animations. It also keeps the player's anti-aliasing, texture quality, effects, enemy counts, damage and simulation rates.

## Results at a glance

In a matched Chinatown fight, reducing distant detail at the same resolution cut main-view triangles by 16.0% and vertex shader invocations by 26.8%. The most visible difference was distant scenery through the AUG scope. The 55 fixed views all stayed below 250,000 triangles with reduced detail. The scoped AUG still needed 167 draws.

In the [final 44 paired fights](#final-cpu-checks-with-one-process-at-a-time), main-thread CPU time averaged 3.87 → 3.69 ms per frame. Golden Dragon showed the largest improvement in the slowest 1%. Red Teak and Deadweight took more CPU time on average. Deadweight also had more long frames. Across all maps, frames over 33.4 ms fell from 83 to 75 while those over 66.8 ms rose from 12 to 14. The rendering and CPU comparisons measure different kinds of work. Neither establishes that the phone holds 60 FPS or that the longest pauses are resolved.

## Complete change list

### Spawns, injuries and motion

- Build all 15 standard enemy bodies at asset import. Each includes the intact mesh, the split mesh, their levels of detail and all 19 loose pieces for first and follow-up cuts. Enemies with different colours can share the geometry.
- Keep the original skin weights, visible positions, normals and UVs. Use half precision for the extra rest coordinates used to paint wounds and signed bytes for the extra wound normals. These two attributes occupy 12 bytes per vertex instead of 28.
- Share the mesh builder between the importer and the custom wardrobe worker. Extract individual skinned pieces from the split mesh only when needed. Pass the worker a snapshot of the source table so that preparing another look cannot race its reads.
- Keep glass, white trim and indicator faces on enemy equipment at every level of detail. This prevents the simplified mesh from losing sunglasses and other small distinctive features.
- Stop playing underlying animation clips while physics controls a limp body. Keep the clips for living tumbles, including throws from a hold. Suspend skeleton modifiers on settled or destroyed bodies and wake them when a new impact starts physics again.
- Skip a pending pose update if a map change has already removed the skeleton. This prevents an interpolation error during map switches with enemies on screen.
- Cache the Hunter Killer’s arm measurements, mounting angles and scanner tilt. During a transition, use only the rotation of the moving bone. Once the gun, saw or scanner is in position, set its angle directly. This fixes a rotation error seen in long fights.
- Keep the warmed attack dog model alive in the map's spawner through gaps between waves. An arriving dog can reuse it even if the previous one has already left the scene.
- Group box-only surfaces into ten-metre cells so a moving character can check a smaller part of the map. Keep surfaces that include round logs or posts together to avoid changing grazing hits. Keep invisible barriers and terrain separate. A bullet can still enter and exit through different cells of the same material on one map.
- Exclude small disconnected surfaces from the navigation bake. This prevents searches for unreachable footholds, including a narrow strip on Deep Water that could stop pursuers more than 40 m from their goal. Narrow paths connected to the floor remain usable.
- Let enemies keep following a route when they receive the same destination again. A different destination, a completed route or a hunter who is stuck can still request a new path. The agent handles changes to the map and deviations from the path.

### Switching weapons and aiming

- Store the 12 first-person arm masks and two operative paint masks as directly readable region IDs. The original artwork stays intact. The APK still compresses the files losslessly. The mask generator writes the same import setting on future rebuilds.
- Request the arm mask while the incoming gun and arms load during selection or holstering. Keep the texture through painting and release skipped wheel previews, including when the scene changes.
- Make the scope's small background camera follow the rendered eye directly. Running a second round of physics interpolation on that camera could leave the outside view behind on a turn.
- Skip nine background samples for each pixel completely covered by the scope's metal housing. Keep the original blur wherever the background shows through, including the soft edges. The glass, reticle and magnification are unchanged.

### Scenery and automatic detail

- Draw nearby opaque surfaces earlier in eight distance bands. Each spans eight metres, with the last covering everything from 56 m out. On the outdoor maps with layered ground, draw nearby buildings and trees before the ground so they can hide expensive terrain shading.
- On Auto, first try simpler distant scenery and, more gently, distant enemies, dogs and HK chassis. Apply it only to tagged meshes. New arrivals inherit the current setting. Guns, arms, optics and HUD stay outside the selection.
- Give geometry one 0.75-second measurement window to avoid a resolution change. Under a severe overload the existing scale adjustment can run immediately too. Restore detail after eight comfortable windows at the player's scale limit. Fixed scale and a change of map clear the temporary reduction. The existing Auto resolution floor and frame caps are unchanged.
- Schedule static reflection captures on the first view and use simpler geometry in their small cubemap faces. This reduces the cost of building reflections and the risk of a new capture when turning a corner. A reflected object can look slightly different on a wet surface or a polished gun.
- Keep every Chinatown lantern underneath its glow. The distant mesh uses half as many triangles for the paper, with the same rims, size and lighting. Signs, bulbs and close lanterns stay intact. Remove 11,004 triangles with coincident corners from the full-detail street mesh. They have no visible area.
- At Red Teak, divide the mountain backdrop into angular sectors. Remove only faces that point away from every camera in a conservative box around the playable area. Under pressure, draw nearby depth-writing leaves before distant leaves, keeping the original plants and wind.
- On Deadweight, split the dense deck into local batches, with long faces separate. Divide the sea into 20 tiles with the same wave sample positions and bounds that include the stretched horizon. The camera can skip whole sections of water and deck. This costs additional draw calls on a map that started with relatively few.

### Measurement and checks

- Include the active geometry setting, 95th and 99th percentile frame times and the number of frames over 33.4 ms in the phone benchmark report. Older reports still open.
- Add fixed comparison views of the Five-seveN reflex sight, Model 629, MP40, MG42 and M32. The capture tool can force the lighter geometry without lowering the rendering resolution.
- Extend checks for repeat cuts, mesh data, sleeping and waking bodies, penetration across cells, lanterns, mountain and sea bounds, switching weapons, automatic detail and benchmark output. Update the design notes and phone playtest checklist.

## Measurements

### A moving fight in Chinatown

The comparison used Godot 4.7.2 Mobile Vulkan with Mesa's software renderer on Linux. Both sides include PR #132, use 1604 × 720 at 100% scale and keep 4× MSAA. The optimized side used the detail setting Auto selects under load. These counters measure work submitted to the renderer. The phone's GPU, scheduling, heat and frame pacing determine the actual frame rate.

For a matched rendering comparison, a temporary copy kept the old physics grouping and pathfinding on both sides. The 90-second fight ran at fixed simulation steps. It drew two frames every three seconds, with 29 checkpoints from 3 through 87 seconds. Simulation time, camera transform, requested weapon, enemy counts, active ragdolls and kills matched at all 29 checkpoints. The regular build uses the new physics groups and pathfinding. Enemies can take different routes in that run, so the comparison isolates the rendering changes.

| Work per frame | PR #132 | Updated | Reduction |
| --- | ---: | ---: | ---: |
| Triangles in the main view, mean of 29 checkpoints | 260,500 | 218,900 | 16.0% |
| Draw calls in the main view | 122.7 | 121.6 | 0.8% |
| Vulkan input primitives, including reflection passes | 335,924 | 239,937 | 28.6% |
| Vertex shader invocations | 494,960 | 362,399 | 26.8% |
| Fragment shader invocations | 4,891,929 | 4,564,846 | 6.7% |
| Most input primitives in any sampled frame | 2,139,228 | 867,623 | 59.4% |

The Vulkan rows include all 59 rendered frames, counting the initial frame and both frames at each checkpoint. This short sample gives the one-time reflection captures more weight than continuous play would. The main-view counts come from the second frame of each pair. Peak reported video memory at the checkpoints fell from 729.1 to 706.7 MiB. Peak texture memory varied from 505.5 to 503.5 MiB.

The main view drew fewer triangles at every checkpoint. The number exceeding 250,000 triangles fell from 22 to 10. The maximum fell from 381,100 to 326,900 in a close fight with the HK-09. Five checkpoints still exceeded 150 draws on each build. The highest draw count rose from 186 to 187. The peak number of fragment shader invocations only fell 0.7%, so the largest improvement here is in geometry. The draw-time pipeline compilation counter stayed at zero for all 29 checkpoints on both builds. The engine still compiled specialised pipelines in the background.

The same 29 moving views had an average absolute RGB difference of 0.275 out of 255 per channel. On average, 0.34% of pixels changed by more than 20 in any channel. This compares the whole frame, including the HUD, particles and reflections. Still images cannot show transitions between detail levels.

### Same camera, normal and reduced detail

Each map row averages eight fixed views. The last two rows use a separate set of weapon, aiming and combat views. Normal detail includes the permanent changes. Reduced detail forces just the automatic geometry step so a change of resolution cannot disguise the difference. Image error is the average absolute difference per RGB channel on a scale of 0–255. Small averages can hide local changes, particularly on foliage edges and distant silhouettes.

| View | PR #132, k triangles | Normal, k | Reduced, k | Draws before → reduced | Image error normal / reduced |
| --- | ---: | ---: | ---: | ---: | ---: |
| Chinatown | 187.5 | 182.1 | 145.1 | 71 → 71 | 0.038 / 0.122 |
| Golden Dragon | 45.2 | 45.2 | 40.4 | 65 → 65 | 0.001 / 0.056 |
| Red Teak | 148.3 | 128.4 | 127.4 | 59 → 61 | 0.053 / 0.393 |
| Deep Water | 159.2 | 159.2 | 152.1 | 98 → 98 | <0.001 / 0.021 |
| Deadweight | 154.0 | 82.5 | 79.8 | 23 → 40 | 0.003 / 0.008 |
| Chinatown, 13 combat views | 284.4 | 278.2 | 223.4 | 117 → 117 | 0.087 / 0.406 |
| Golden Dragon, two combat views | 107.7 | 106.4 | 96.5 | 125 → 125 | 0.003 / 0.118 |

At reduced detail all 55 fixed views came in below the project's starting budget of 250,000 triangles. In PR #132, 13 exceeded it. The mean fell from 172,100 to 135,600 triangles. The average number of draw calls rose from 78.1 to 81.0. The magnified AUG view still exceeds the starting budget of 150 draws, with 167 in both builds. Both the scope and its small second camera remain active.

The ship saves the most geometry. Its extra draw calls may cost more on a CPU-limited device. The island saves the least. More aggressive settings lost shutters, furniture or lit details. A cheaper distant shader changed the wet street. Those options were left out. The reduced setting keeps the same plants, wind, rain, particles, effects budgets and lightmaps.

Drawing in eight bands initially increased overall fragment shader work by 3.1% at normal detail in Red Teak. The old ground priority came after just one band, which was now only eight metres deep. Testing eight orders showed that drawing the layered ground after nearby trees and buildings gave better coverage. It cut the Red Teak terrain shader's invocations by 24.5% compared with PR #132. Under load, the new leaf order also removed 28.2% of the foliage shader invocations.

| All fragment shader invocations, change from PR #132 | Normal | Reduced |
| --- | ---: | ---: |
| Chinatown | −3.7% | −3.8% |
| Golden Dragon | −1.0% | −1.0% |
| Red Teak | −3.3% | −7.9% |
| Deep Water | −1.1% | −1.1% |
| Deadweight | −4.8% | −4.8% |

These are means across the eight fixed cameras per map, using the median of five Vulkan frames per camera. They include the full-screen output passes. The most visible change in the combat comparisons was distant detail through the magnified AUG scope. At reduced detail, the average difference in that view was 0.945 out of 255 and 1.71% of pixels changed by more than 20 in any channel. The scope geometry and magnification stayed the same.

The following counts are for the entire scene when holding each weapon. They include both the player and everything in view. Keeping distant lights visible cost 2,000 extra triangles in the magnified view at normal detail (+0.55%). Across all 13 Chinatown combat views, normal detail saved 2.2% and reduced detail saved 21.4%.

| View | PR #132, k triangles | Normal, k | Reduced, k | Draws before and after |
| --- | ---: | ---: | ---: | ---: |
| Five-seveN, reflex triangle | 293.9 | 285.4 | 228.0 | 98 |
| Lance, reflex dot | 304.4 | 294.3 | 226.4 | 95 |
| MP40 | 274.5 | 268.1 | 219.8 | 108 |
| MG42/A | 285.6 | 279.2 | 230.9 | 110 |
| AUG A1, 4× | 365.5 | 367.5 | 238.9 | 167 |

I repeated those five views at the existing 60% render scale, with both versions outputting 1604 × 720. Comparing PR #132 to reduced detail, the average went from 304,800 to 228,800 triangles and stayed at 116 draws. The mean RGB difference was 0.419 out of 255 per channel. The AUG view had the largest change, at 0.972, with 1.70% of pixels differing by more than 20 in any channel. The automatic resolution floor is unchanged.

### Lanterns and scope

The street simplifier used to erase whole paper shells while their halos remained visible. Restoring the original lights at every distance cost 14,444 additional street triangles in one scoped view. Simplifying just the lantern paper to one quarter of its original count left some outlines up to 94 mm narrower on one side. The chosen version keeps half the triangles at distance. The 98 paper shells went from 27,440 to 13,720 triangles. All six spatial limits of every lantern and all 2,744 oriented edges along the rims matched. Each lantern's surface area stayed within 1.4% of the original.

A separate shader comparison used the same housing texture, background and eye position on both sides, varying zoom, recoil and how far the gun had come up. All six pairs of 1604 × 720 RGBA frames matched byte for byte. Repeating the in-game AUG view before and after the final camera and shader changes gave four changed pixels out of 1,154,880, by at most three steps per channel. An extra shader marked the pixels where the housing completely covered the background. At centred full aim that was 131,805 pixels, skipping 1,186,245 requests to sample the background. The larger count while raising the sight was 2,585,916 requests. This measures the branches in the shader. Actual hardware work depends on the compiler, neighbouring pixels and texture cache.

### Avoiding individual stalls

| Operation in isolation | PR #132 | Updated |
| --- | ---: | ---: |
| Load an arm colour mask, median of 48 loads | 7.43 ms | 0.61 ms |
| Activate a gun and arm rig after the two model loads, median of 56 switches | 8.81 ms | 1.66 ms |
| Add a dog after the last dog has left, median of 15 spawns | 14.11 ms | 0.77 ms |

These are main-thread CPU times in the headless Linux release template. The mask check loads all 12 arm masks four times each. The switch check uses 14 gun and arm pairs four times, in two sessions per build with the test order reversed. The median elapsed wait for background loads varied from 47 to 57 ms across the two builds. Activation starts once those model requests settle. It includes applying the paint. The old dog model had dropped out of the resource cache before every spawn. The updated spawner held it for all 15. These tests exclude drawing, GPU upload and decompressing the APK on Android.

I repeated the switch test with a fixed head start for the background loaders. The main thread then requested the weapon even if the loads were unfinished. Each row covers 56 switches per version. Each visit built a fresh rig, so this stresses first use. In a fight the player keeps the rig once drawn.

| Time allowed to preload | Median main-thread CPU | Median elapsed activation | Elapsed over 16.7 ms | Worst elapsed activation |
| --- | ---: | ---: | ---: | ---: |
| 100 ms | 7.62 → 1.49 ms | 7.71 → 1.68 ms | 9 → 3 | 163.0 → 28.5 ms |
| 200 ms | 9.58 → 1.84 ms | 10.34 → 1.85 ms | 20 → 4 | 305.6 → 114.3 ms |

The 200 ms runs came first and included the slowest initial loads. Compare the builds within a row. The updated 114.3 ms outlier was the first Five-seveN and arm load of a fresh process. The next activation of that weapon took 0.66 ms. The real player scene loads the Five-seveN as it enters the tree. Other weapons can still incur waits on first use. The longest MP5/SD-L and SCAR-UH Fenrir activations in the 200 ms test took 65 and 41 ms. The tests count time spent inside activation, excluding the lead time. These are separate from the frame measurements.

In six fresh processes per version, preparing all 15 standard outfits took a median 149 → 164 ms on the main thread during warm-up. Requesting those outfits afterwards fell from 6.14 to 0.11 ms of main-thread CPU. Their mesh workers used 1,040 → 0 ms of CPU in total. This is accumulated work across the whole collection, spread over multiple arrivals in a normal game. This test excluded texture requests and checked the intact mesh, split mesh and a detached part for every outfit. The prepared bodies add 14.7 MiB to the APK. Map data and masks together add another 0.3 MiB in the final export.

### Collision checks

All 2,501 static shapes across five maps kept their dimensions, transforms, layers and materials. In 12,000 seeded rays per map, all 60,000 agreed on hit or miss and all 56,945 hits agreed on material and normal. The largest point offset was 0.096 mm. Keeping the original compounds around round surfaces resolved two discrepancies found during testing.

The movement check swept a character capsule from positions near static shapes at four starting heights. All 10,364 sweeps that started clear on both versions agreed on hit or miss and on travel to within 0.001 mm. At exact contact, Jolt can classify a shape as already overlapping on one version. When starting inside geometry, its penetration recovery can push the capsule out differently. A whole fight can diverge with small changes in contact order.

### Pursuit during fights

The Deep Water benchmark exposed a problem already in PR #132. Agents sent towards a narrow raised surface searched for a route across the whole level, then tried again for a partial route. Six searches in the first 28 seconds hit a Godot navigation error. The returned paths ended 44–49 m short. Recast now ignores isolated surfaces smaller than 32 × 32 cells at 0.25 m per cell. Across all five maps the bake fell from 10,511 to 9,526 polygons. Comparing the coordinates and winding of every polygon connected by shared edges to the player start gave 9,049 identical polygons. The change removes no connected walking surface on these maps.

In 28 simulated seconds per map the enemy movement code recorded 874 path changes in PR #132 and 571 with the update. Repeating an order while a man is making progress no longer clears his route. Differences in the ensuing fights affect how often enemies ask for a path.

To compare identical requests, a separate test replayed the 874 original start and target pairs against both navigation meshes. It used a search limit of 4,096 polygons and six passes in alternating order. The times below sum each query's median main-thread CPU time, including error handling. They are totals across the recorded paths.

| Map | Requests | PR #132, ms | Updated, ms |
| --- | ---: | ---: | ---: |
| Chinatown | 163 | 17.70 | 10.78 |
| Golden Dragon | 141 | 15.36 | 9.37 |
| Red Teak | 162 | 34.13 | 33.37 |
| Deep Water | 202 | 71.48 | 56.13 |
| Deadweight | 206 | 16.49 | 9.74 |
| All five | 874 | 155.17 | 119.39 |

The new queries used 23.1% less CPU time. Of the resulting paths, 827 matched and 47 ended closer to the target. None ended farther away by over 1 mm. The six failing requests now ended within 2.1 m, and averaged 0.37 ms each, down from 1.49 ms. Nine other paths still ended over 3 m from their requested target. An order can name a position off the walkable ground.

### CPU in combat

The Linux release template ran the docks probe at fixed 60 Hz without rendering or audio. Each pair shared a logical CPU and reversed launch order on the next pair. The comparison used seeded enemies and bot inputs. Each fight lasted 35 simulated seconds after six seconds of warm-up. The steady scene ran for 24 seconds with the bot off. The CPU clock counts time executing on the thread and excludes time waiting for another process to yield. In headless mode the old build waits for a mesh worker that can run in parallel during regular play.

#### Before the navigation changes

The first 24 pairs ran on a shared host while other builds or rendering tests were also active. Each side recorded 51,861 fight frames. The first 12 pairs preceded the final guard for round colliders. Chinatown has no such colliders. The second 12 used the guard. These runs preceded the map-exit guard and the navigation changes. They used a cached import of one outfit in the reference build. The steady runs recorded 11,520 frames per version.

| Main-thread CPU, ms | 24 fight pairs | Saved | 8 steady pairs | Saved |
| --- | ---: | ---: | ---: | ---: |
| Mean | 5.01 → 4.84 | 3.4% | 4.57 → 4.45 | 2.8% |
| 95th percentile | 8.24 → 7.95 | 3.4% | 7.00 → 6.73 | 4.5% |
| 99th percentile | 23.11 → 22.57 | 5.1% | 27.21 → 20.45 | 26.6% |
| Mean of slowest 1% | 44.00 → 38.24 | 15.5% | 50.28 → 40.81 | 23.4% |

Times are arithmetic means of per-run statistics. Savings use the geometric mean of paired after/before ratios, so they can differ from comparing the means directly. The updated code used less main-thread CPU on average in 17 of 24 fight pairs and in the slowest 1% in 19 of 24. The fights scheduled 281 → 0 body mesh jobs, including warm-up. The steady scenes scheduled 92 → 0. Fight outcomes vary even with seeded inputs. The slowest frames in particular are sensitive to other jobs on the host.

Under lighter background load, 12 further pairs used the corrected reference import and the map-exit guard. Before the navigation changes, the mean went from 3.95 to 3.82 ms (3.2% saved), the 95th percentile from 6.10 to 6.04 ms (1.3%), the 99th from 17.38 to 16.39 ms (3.4%) and the slowest 1% from 33.43 to 29.87 ms (7.6%). The mean improved in eight pairs. The slowest 1% also improved in eight. The old build scheduled 140 mesh jobs, the update zero.

#### With the new pursuit routes

The next runs used the corrected reference import and the new navigation. The host was busy exporting builds and drawing scenes. The moving fights preceded the final HK-09 pose adjustment. All of these CPU tests ran with rendering disabled.

| Main-thread CPU, ms | 12 fight pairs | Saved | 8 steady pairs | Saved |
| --- | ---: | ---: | ---: | ---: |
| Mean | 6.96 → 5.87 | 16.4% | 5.77 → 5.40 | 6.4% |
| 95th percentile | 12.42 → 10.07 | 20.3% | 8.22 → 7.65 | 6.6% |
| 99th percentile | 36.85 → 27.56 | 24.6% | 36.58 → 30.35 | 13.2% |
| Mean of slowest 1% | 60.61 → 41.51 | 33.3% | 62.72 → 51.41 | 16.6% |

The mean improved in eight of the 12 moving fights and the slowest 1% in ten. Of 26,004 original frames, 295 used more than 33.4 ms of main-thread CPU (1.13%). Of 25,712 updated frames, 206 exceeded that time (0.80%). The steady runs had 11,520 frames per side and improved on average in seven of the eight pairs.

The new routes changed the encounters. Active enemy counts in the moving fights averaged 4.25 → 4.35 and the number of bodies under active ragdoll simulation averaged 1.48 → 1.03. The number of enemies in the steady runs averaged 7.22 → 6.60. The spawn rules and physics budgets were the same. The comparisons include the different demands of those encounters. They cannot tell us the speedup for identical action on the phone.

#### Final CPU checks with one process at a time

I stopped the builds and rendering tests, then ran each version alone on logical CPU 0 with the Linux release template, sound and graphics disabled. Every seed ran in both orders. The 44 pairs of fights use the final gameplay changes, with six seeds on Chinatown and four per other map. The last row is a separate control with the shooting bot off. These tests exclude rendering, which means they cannot capture GPU savings or the extra cost of draw calls.

Each run has six simulated seconds of warm-up, then 35 seconds for fights or 24 seconds without shooting. The table uses the arithmetic mean of each per-run statistic. The combined row weights each fight pair equally. Time thresholds count main-thread CPU use on Linux, which excludes the GPU, display pacing and time spent waiting.

| Scene | Pairs | Mean, ms | 95th, ms | 99th, ms | Slowest 1% mean, ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Chinatown | 12 | 3.71 → 3.18 | 5.90 → 5.10 | 9.20 → 9.19 | 16.91 → 16.00 |
| Golden Dragon | 8 | 4.09 → 3.71 | 7.35 → 6.22 | 12.13 → 9.72 | 21.10 → 15.89 |
| Red Teak | 8 | 3.40 → 3.54 | 5.28 → 5.66 | 8.16 → 8.60 | 13.16 → 12.97 |
| Deep Water | 8 | 4.29 → 4.16 | 7.13 → 6.96 | 10.95 → 10.68 | 18.10 → 16.69 |
| Deadweight | 8 | 3.93 → 4.11 | 6.37 → 6.77 | 9.84 → 10.81 | 13.32 → 16.82 |
| All five fights | 44 | 3.87 → 3.69 | 6.36 → 6.05 | 9.98 → 9.74 | 16.55 → 15.70 |
| Chinatown without shooting | 8 | 3.64 → 3.09 | 5.89 → 4.66 | 8.29 → 6.50 | 17.88 → 11.05 |

| Scene | Frames | Frames over 16.7 ms | Frames over 33.4 ms | Pairs with lower mean | Pairs with faster slowest 1% |
| --- | ---: | ---: | ---: | ---: | ---: |
| Chinatown | 25,928 → 25,718 | 41 → 58 | 28 → 28 | 11 / 12 | 7 / 12 |
| Golden Dragon | 17,350 → 17,326 | 87 → 29 | 25 → 14 | 4 / 8 | 6 / 8 |
| Red Teak | 17,140 → 17,230 | 25 → 24 | 8 → 7 | 3 / 8 | 3 / 8 |
| Deep Water | 17,380 → 17,452 | 48 → 37 | 16 → 13 | 4 / 8 | 6 / 8 |
| Deadweight | 17,612 → 17,555 | 20 → 52 | 6 → 13 | 3 / 8 | 1 / 8 |
| All five fights | 95,410 → 95,281 | 221 → 200 | 83 → 75 | 25 / 44 | 23 / 44 |
| Chinatown without shooting | 11,520 → 11,520 | 32 → 17 | 15 → 4 | 7 / 8 | 7 / 8 |

Across the 44 fight pairs, the geometric mean of ratios gives 5.2% less main-thread time per frame and 7.0% less for the slowest 1%. The share of frames over 33.4 ms went from 0.09% to 0.08%. Active enemies averaged 4.36 → 4.35 and active ragdolls 1.48 → 1.43. The fights scheduled 518 → 0 body mesh jobs, including warm-up.

Average CPU time improved on Chinatown, Golden Dragon and Deep Water. Red Teak and Deadweight took slightly more CPU time on average. The slowest 1% on Deadweight averaged 13.32 → 16.82 ms. The same 206 path requests on Deadweight took less time in isolation, but the full encounters differed. This test does not isolate the cause. The updated build had 14 frames over 66.8 ms across the five maps compared to 12 in PR #132. The results do not establish a consistent improvement in the worst stutters. The regular Chinatown fights had similar average enemy counts (4.32 → 4.31) but different average active ragdoll counts (1.40 → 1.04). Treat changes to encounters as part of the measured effect.

Some long frames were inconsistent across repeats of the same version. To check this, I compared only repeats with identical frame counts and matching enemy and active ragdoll counts on every frame. Across 15 comparable PR #132 repeats, 6 out of 39 positions above 33.4 ms in either run crossed the threshold both times. Across 16 comparable updated repeats, 0 of 58 did. In one updated Chinatown run, frame 1,394 took 145 ms of main-thread time. In the repeat it took 6.7 ms. All samples remain in the tables. These tests cannot establish a guaranteed change to stutter on the phone.

### Model checks

The same 57 weapon and first-person arm scene files produced matching digests for nodes, materials and geometry across 233 meshes and 423 surfaces. The APK retained 247 weapon and arm imports byte for byte. For the 14 colour masks, every exported region ID matched the original PNG at every pixel.

An older cached import of `gun_older.gltf` missed an update to its companion binary. Reimporting the original outfit from PR #132 fixed the reference. The full-detail comparison covers 195 enemy meshes, 721,535 vertices and 729,437 triangles. It matched triangles by vertex attributes and winding so a change in the order of the buffers could not hide changes to shape, UVs, normals, segmentation or skin weights. The maximum differences in the extra coordinates used for wounds were below 1 mm per component and 0.004 per normal component. A fresh import of the changed assets also passed the check for all body banks, 285 loose pieces, 14 region maps and five environments.

## Verification and repeatable checks

Godot 4.7.2 validated 532 scripts with warnings treated as errors. The focused tests covered 354 cases and 6,438 assertions. They included gun and arm alignment, aiming and reloading, incoming and skipped weapon previews, repeated cuts, live falls and throws, squad pursuit, all five maps and the benchmark summaries. Two groups printed ObjectDB cleanup warnings at process exit. A separate test fed the automatic controller simulated high and low frame times and switched among the five scenes both immediately and with a deferred change. It checked 354 scenery instances and 30 actor instances and confirmed that the 30 first-person mesh instances retained their original detail.

In the first complete run of the packaged benchmark with debug checks, the HK-09 scanner and arms triggered 42 rotation errors. A scale drift of 0.000014 in the parent bone reproduced the error. The updated rig held both targets for 2,400 steps with that drift and produced zero errors. The Android release omits the debug assertion, so this result counts as a correctness check.

For build 491 revision 2, Android's v2 and v3 signature checks passed with the same certificate as build 490. The archive check read all 8,221 entries and all 332 gameplay data files matched the project. The build targets arm64 and Android API 36 with a minimum of 24. Its SHA-256 is `1268612074c07215e42570ce20ccd50278745fa62a4408f9d0d6bdc49005b031`.

I ran the full five-map benchmark on Linux using the resources and compiled scripts extracted from the APK. Godot's debug checks were active and rendering was disabled. Each fight recorded 90 seconds after warm-up. The run completed without warnings or errors, including the HK-09 poses and scope camera. The report and all five per-map records passed checks for the frame counts, timing buckets and detail fields. The simulation ran at a fixed step as fast as the host allowed, so these counts give no estimate of Android FPS. Kills include warm-up.

| Scene | Recorded frames | Bot kills |
| --- | ---: | ---: |
| Chinatown | 21,365 | 49 |
| Golden Dragon | 21,146 | 74 |
| Red Teak | 24,151 | 40 |
| Deep Water | 17,571 | 96 |
| Deadweight | 15,876 | 130 |
| Total | 100,109 | 389 |

The short command-line tests that quit directly from a map printed ObjectDB shutdown warnings. A verbose three-second Chinatown check showed six reference-counted objects at exit on both PR #132 and the new package. The full benchmark used the usual scene transitions. The Android package inspector also warned about the template's unused `themed_icon.xml` alias. The launcher icon referenced by the app was present.

For the 40 fixed map views, import both copies with the same Godot version. Point `BASE` to a clean checkout at `ffb82fd6`. Run these commands from the updated project on a Linux machine with Xvfb and Vulkan.

```bash
export SHOT_RES=1604x720
PROJECT="$BASE" tools/views.sh /tmp/maps-before
tools/views.sh /tmp/maps-normal /tmp/maps-before
ARGS=--capture-reduced-detail tools/views.sh /tmp/maps-reduced /tmp/maps-before
```

For the extra 15 combat views, use the same file of camera positions for both builds.

```bash
export VIEWS="$PWD/tools/views/combat.json" MAPS="chinatown hotel"
PROJECT="$BASE" tools/views.sh /tmp/combat-before
tools/views.sh /tmp/combat-normal /tmp/combat-before
ARGS=--capture-reduced-detail tools/views.sh /tmp/combat-reduced /tmp/combat-before
```

The per-shader Vulkan counters, seeded CPU timers and navigation replay used separate test instrumentation. They are absent from the game. For a standard CPU comparison of Linux release executables, use [the paired probe](../tools/perf_compare.py). For a device test, **Pause → Benchmark** runs the five maps and copies the report. Each map has ten seconds of warm-up, then 90 seconds of measurement. Start with a cool phone and use the same frame cap, anti-aliasing, Auto and graphics settings for both builds. Check the measured scale and distant geometry per map. The benchmark holds those settings after warm-up. Compare the slowest 1%, frames over 33.4 ms, GPU time, pipeline compilations and thermal readings alongside the average.
