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

## Next, in order of expected gain

1. Prepare shaders behind a loading screen (C2 with F1).
2. The first cut of a body (its split mesh) and several voices starting in one frame: the largest parts left of a killing hit.
3. Draw Red Teak's leaves near to far, so hidden ones cost nothing. An experiment was written, not finished.
4. Move the 18 hit zones of each man only when something could hit him: about half of a body's cost.
5. The automatic 60/40/30 step and heat steps (C3, C5; draft in commit `295f2ab`).
