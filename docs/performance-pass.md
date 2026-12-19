# Performance checks for loadouts, weapon previews and casing effects

These measurements use Godot 4.7.2 on a shared Linux CPU. The rendering
check uses the Mobile renderer with software Vulkan. The Moto G 5G still
needs a frame pacing and thermal test. Desktop memory here means
`OS.get_static_memory_usage()` in MiB, which excludes GPU allocations.

## Weapon wheel and loadout memory

| Check | Before | After |
| --- | --- | --- |
| Completed gun or arm scene requests left uncollected after browsing | 27 | 0 |
| Gun or arm scenes cached while the last choice is highlighted | 27 | 2 |
| Gun or arm scenes cached after leaving the map | 27 | 0 |
| Static memory at the last highlight | 582.8 MiB | 310.6 MiB |
| Static memory after freeing the player | 564.5 MiB | 253.1 MiB |
| Nodes under the camera after 12 default loadout rebuilds | 761 | 125 |

For the wheel check, instantiate the player in a fresh headless session.
Call `preload_async()` twice per rig, one rig per frame, across all 17
choices. This emulates pointing at a gun and requesting it again at
holster time. Inspect the 28 unique model paths after the loads settle,
then again 60 process frames after freeing the player. Starting memory
was 285.0 and 285.3 MiB in the two runs. A completed request needs a
matching `load_threaded_get()` even when the player never draws the gun.
The rig now collects skipped requests and retains only the latest preview.
Snatched guns also participate in the existing three-rig residency limit.
The snatch test checks five distinct guns and then takes the Type 56
again. It verifies that evicted rigs release their models, the active rig
loads its model, and each gun fires its first round.

For the loadout check, use the test room and reapply the default loadout
12 times, waiting two process frames between changes. The GX-4 used to
leave 53 extra nodes attached to the camera on every rebuild. The new
rig releases its predecessor, keeping the camera at its initial 125
descendants and three merged skeletons throughout the run.

Enemy prefetch had the same loader lifetime issue. Requesting the bomber
textures three times before the first request completed left its base
colour map cached even after a spawn and a map reset. The same sequence
now leaves no pending request or cached base colour map. A separate test
checks that the pilot shares the bomber textures and that a map change
collects unused enforcer textures without waiting on the loading thread.

## Model assembly and rendering

| Rigid model | Previous median | New median |
| --- | --- | --- |
| GX-4 Gauss arm | 50.2 ms | 17.0 ms |
| BW-6 fan shield | 38.0 ms | 12.7 ms |
| MW-7 whip | 23.8 ms | 8.6 ms |
| LC-6 catcher | 44.3 ms | 13.8 ms |
| SD-3 drone | 12.2 ms | 3.3 ms |

Time only `RigidMerge.apply()` on a freshly instantiated model, alternating
old and new implementations with one warmup and nine measured runs each.
Free the previous instance before the next sample to exclude geometry reuse.
Across 13 arm, equipment and knife models the median cost fell 56–75%.
Surface arrays and materials compared equal on all 13. Absolute times
vary under host contention. The packer now owns one set of arrays per
material, avoiding repeated copies and small per-vertex allocations.
A live rig with matching ordered source meshes and bind transforms can
also share its assembled geometry. Each rig retains its own skeleton and
material overrides.

| Casings visible together | Previous draws | New draws |
| --- | --- | --- |
| 24 brass | 24 | 1 |
| 24 brass and 10 shotshells | 44 | 3 |

The draw counts subtract six baseline draws in an isolated scene with a
camera and one directional light. The two 896 × 504 captures matched
pixel for pixel. A separate seeded 600-tick run over a floor matched all
34 transforms, bounce counters, live counts and random generator states.
The three batches cover brass cases, coloured hulls and brass heads.
Verify lighting on the docks at night because each batch shares the local
light selection for its bounds.

## Frame timing and remaining checks

Adaptive resolution and benchmarks now sample the monotonic clock, so
hit-stop, the weapon wheel and time dilation cannot make slow frames
look fast. Changing maps during a benchmark releases the temporary
resolution hold and frame cap. A Chinatown test interrupted the map cost
test at 50% resolution after selecting an 80% scale and 40 fps cap. Both
settings were active on exit.

The benchmark writes JSON under `user://bench`. The 1% low uses the
average duration of the slowest 1% of frames. Frame buckets are exclusive
counts by upper bound in milliseconds. The file includes physics tick
counts per frame, p95 GPU time, p95 draws and primitives, panel refresh
rate when available, and the Android frame pacing mode.

1. On hardware, run the same camera benchmark at fixed 100%, 80%
   and 70%. Record the actual scale in each result. Compare
   p95 GPU time against wall time before reducing visual quality.
2. Repeat the wheel test across map transitions, including repeated
   snatches. Track GPU memory and watch for a visible first-draw stall.
3. Check sustained automatic fire and shotshell changes near overlapping
   character lights, then repeat after 20 minutes of play.
4. Check Red Teak's canopy and treeline separately. A dense view of
   alpha-cut leaves can have a different cost from an open view even
   with comparable triangle counts.
