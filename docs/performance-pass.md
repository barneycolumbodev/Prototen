# Performance pass, 2026-12-23

The [December 28 follow-up](performance-optimization.md) covers all five maps, combat, frame timing and pixel comparisons.

Asked for by the owner: an audit and optimization for the Moto G 5G (2025), with no loss of polish or fidelity. Stopped early for usage. Everything here was measured in the cloud, **nothing on the phone**. Pause → Benchmark gives the numbers that count.

## What was found

A fight on the docks, processor time per frame, on two reserved cores: 4.4 ms typical, 20 ms for the slowest 1 %. No single system dominates the typical frame:

| System | ms a frame |
|---|---|
| Enemy bodies | 0.67 |
| The player's weapon | 0.57 |
| Animation | 0.54 |
| Path-finding | 0.49 |
| Hit zones following the bones | 0.40 |
| The player | 0.37 |

The stutters were the bigger problem. Under the profiler (which inflates them): a killing hit cost 8 to 15 ms, a man arriving 4 to 10, the first dog 6, the first MG42 tripod 7.

For the graphics chip, Arm's own compiler for the Mali-G57 was run over the shaders Red Teak and the hotel use. Finished shaders are cheap (1 to 4 cycles a pixel for walls, ground and water; about 15 to 20 for the gun and arms). The general-purpose versions Godot draws with until a finished one is ready cost about 105 cycles and spill memory, so the first sight of anything is slow. That is what plan item C2 is for.

## What changed

- **Men are built before they're called for,** one small job a frame, in Sandbox and Survival. Nothing about when or where they come changes.
- **First uses are paid at load:** the flamer's flame, the dog, the MG42's tripod and ammunition box, the lighter, the jet's left gun.
- **Big blood bursts are spread over a few frames.** At most 90 launches a frame; the finest drops that go up late take the path they would have had. Nothing is dropped.
- **Subtitles reuse six rows.** Each Cantonese line used to build a new slanted font.
- **Red Teak's leaves** used a 16-bit calculation that Arm's compiler rejects as invalid for this chip. The same maths now runs at 32 bits: 2.4 cycles a pixel. One fixed view before and after differs by 0.3 of 255 on average.

## Before and after

The docks fight, both builds side by side on two cores each, cores swapped every run (mean of six pairs, ms a frame):

| | Before | After |
|---|---|---|
| Slowest 1 % of frames | 19.8 | 16.3 |
| Typical frame | 6.9 | 6.6 |
| Processor time | 7.0 | 6.8 |

So the stutters got shorter, by about a sixth, and **the typical frame did not measurably change**: single runs of one build differ by 25 %. Four earlier pairs on a busier machine gave 26.5 → 22.4 for the slowest 1 %, but a slightly dearer typical frame (8.5 → 9.8). The absolute numbers are higher than under "What was found" because the machine was busier. "After" includes the new sound mix. The other two maps weren't compared.

## Shaders

**A freeze on new installs.** Godot 4.7.2 can lock up for good. A shader that isn't in the phone's cache is compiled by worker threads. If all of them are busy building pipelines at that moment, each side waits for the other. Every mesh that loads asks for pipelines, so the first start after an install is the dangerous one, and a shader that froze the game is never cached, so the next start can freeze too. It happened in the cloud on this branch, and also on the build from before it (`fc35de6b`, Chinatown with an empty cache). It was never seen on the phone, which has twice the threads.

What prevents it now:

1. **The APK has the shaders compiled.** The Android preset turns the shader baker on. It needs a renderer, so CI exports under a virtual screen with software Vulkan, and falls back to an export without compiled shaders if that fails (a warning on the run). The export log says how many are in: look for "Compiled shaders in the APK".
2. **Every shader is made first.** The `Shaders` autoload runs before all other scripts and makes everything in `data/shaders/made.tres` and every `.gdshader`, before any model is read.
3. **`made.tres` is kept complete.** `tools/shaders/files.gd` adds what files have, before each export. Materials made in code are noted while the tests run; a CI warning says when one is missing, and `tools/shaders/merge.gd` adds it from the test logs.

Chinatown, the hotel, Red Teak and the test range each load from an empty cache in the cloud; Chinatown and Red Teak were checked not to compile a single shader on the way.

**The first sight of a thing.** Godot draws it with a general-purpose shader, 5 to 30 times dearer on this chip, until the right one is ready. The loading screen now draws one of everything first (`ShaderPrep`): each man, the dog, blood, smoke, sparks and every gun, tiny, under each combination of lights the map can give.

## Download and memory

- **One skin for eleven pairs of arms** (`raw_assets/characters/fp_arms/share_skin.py`). Each gun's arms had their own four 2K pictures of the same prosthetic parts. They share one set now: 165 MB of files became 22 MB, about 67 MB of the download, and a new gun loads 14 MB less. Old and new differ by at most 1.2 of 255 in 22 pictures.
- **The two Hunter-Killers' pictures** lay inside their model files in a form the phone had to unpack at each load. They are ordinary textures now (28 MB → about 24, and nothing to unpack).

## What the new props cost (polish plan G1, G2)

In the eight fixed views of each map, before and after: the hotel draws 85,000 triangles instead of 42,000 on average, Red Teak 165,000 instead of 140,000, the docks 184,000 instead of 178,000. Draw calls go up by at most 6. Texture memory goes down by about 19 MB. The busiest view with men in it is on the docks: 292,000 triangles, over the starting budget of 250,000, where it was 262,000 before. The benchmark on the phone has to say whether that matters; the props' LODs are the first thing to tighten.

## Next, in order of expected gain

1. The first cut of a body (its split mesh) and several voices starting in one frame: the largest parts left of a killing hit.
2. Draw Red Teak's leaves near to far, so hidden ones cost nothing. An experiment was written, not finished.
3. Move the 18 hit zones of each man only when something could hit him: about half of a body's cost.
