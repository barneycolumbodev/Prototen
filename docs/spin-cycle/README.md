# Spin Cycle · development plan

**Status — built 2026-12-31** ([design §7.6](../design.md)), with a different art direction by the owner: a poor, worn Chinatown family laundry instead of the orange and teal below. The layout, routes and numbers are this plan's. Not done: the controller session and the phone playtest. What follows is the plan as written. The reference revision is `437b7bd1` (Godot 4.7.2). The project ignores this directory on import. Keep the shipped level independent of files in `docs/`.

[12-page design guide](Spin-Cycle.pdf) · [Exact blockout](layout.json) · [Godot checks](check_layout.gd) · [Blender concept source](render_study.py)

## Brief for the implementing agent

Build **Spin Cycle**, a standard Sandbox and Survival map with the scene ID **`laundry`**. At 04:40 the Golden Dragon's industrial laundry is running unattended. A second manifest under a hotel linen tag gives away the Triads' weapons shipments. Tie the place to the hotel through its damask, trolleys and insignia. Let the fight start immediately.

The test is whether someone switches **with ammunition left**, then switches again when a better tool appears. A player with one Survival starter should have a good opening even if no weapon comes loose. Keep existing combat rules, enemy selection, progression and controls. No forced loadout, ammo penalties, scripted disarms or bespoke mission are needed.

1. Read pages 3–5 of the guide and run the collision check below.
2. Build a playable greybox from the JSON before investing in final assets. Try the Wash 02 turn in both directions with a controller.
3. Finish both modes, the production art and audio, the integration checks and the device playtest below. Treat the proposed weights and timings as starting values.

### Reproduce the study

Run from the project root. On a fresh checkout, import once with `STEPS=import tools/check.sh` so the Godot class cache and assets exist.

```sh
godot --headless docs/spin-cycle/check_layout.tscn
```

This opt-in scene calls the project's map, navigation, visibility and ballistic code. It exits with a failure on a missed check. It places no player or live squad. The sightline target is a measurement point. The **orange silhouette** in the guide belongs to the Blender study only.

To rebuild the four concept images, run `tools/blender.sh docs/spin-cycle/render_study.py` with Blender 5.2 or run the script directly with a Python environment containing bpy 5.2. Output goes to `screenshots/spin-cycle/`. The script models the original axis-aligned floor and uses the repository's Barlow font. Its camera framing, individual meshes and lights are for offline renders. Use the PDF as a visual reference and batch the production art separately.

## 1 · Establish the floor and the decision at Wash 02

Use [layout.json](layout.json) as the initial source for the production generator. Copy it into `raw_assets/levels/laundry/` during implementation. Generate `assets/levels/laundry/layout.json` and the visual mesh from that same plan. Keep this copy as a record of the study. Document deliberate departures and rerun the checks against the production scene.

- The 44 × 36 m floor spans x = −22…22 and y = −18…18. The flat deck is at height 0, the roof at 9 m. There is one playable floor. Intake is at (1.6, −10.8), facing north.
- The 35 boxes use `c` for centre, `s` for full size and `surface` for ballistic material. The coordinates are Blender metres (east, north, up). [ChinatownMap.b2g](../../src/levels/chinatown/chinatown.gd) converts to Godot (east, up, −north). The collision IDs and spawn `bay` fields are authoring labels.
- Preserve the one player marker, 18 spawn markers and four capture cameras. Use `CapRun`, `CapCatch`, `CapPress` and `CapDispatch` for before/after comparisons. The cameras in the JSON and the composed Blender views serve different purposes.
- Start with `AABB(Vector3(-23, -1, -19), Vector3(46, 4, 38))` in Godot, the inherited 0.5 m nav agent radius and ground-level cover sampling across the floor. Check for disconnected roofs, snagging props, vault shortcuts and blocked throws.

| Route | Layout to preserve | What the player can decide |
| --- | --- | --- |
| Wash 02 | Three offset banks, 3.4 m high with 3.4 m aisles. The middle bank is 1.6 × 8 m. | Shoot down the east aisle or break contact and draw on the west side. Leave the north exit clear for a catch, a slide or a Clinch. |
| Press and Folding, west | Two turns, hard cover, an exit at each end. | Buy a full reload, listen for a flank or return from the other side. Try a perfect reload and a build with QL-2 holsters separately. |
| Dispatch, east | Preserve the 23 m view along x = 14 between y = ±11.5. Give the carts unmistakable wooden sides. | Keep a rifle for cover penetration or cross the floor with the MP5. Use the long route to reset. |

**Recreate the turn.** From (1.6, −9) sight a fixed point at (1.6, 6), 15 m away. Cross to x = −1.6 by y = −5. Move north along Wash 02 from y = −4. The target is hidden at y = 3.3, visible at 3.4 and 3.77 m away horizontally at the north end. It is about 58° to the right there. Let the last drum cue the turn. Check thumbstick tracking and aim assist against a moving opponent.

At 11 m/s, 7.33 m of cover gives about 0.67 s. Base AUG holster plus MP5 draw is 0.24 + 0.30 = 0.54 s. Drawing the Mossberg instead takes 0.74 s total. These are timing estimates at 1× handling. Tap release, acceleration, turn speed, load, sprint recovery and frame stalls affect the actual first shot. Draw the MP5 before the AUG to set up the return tap. See [weapon handling](../../src/weapons/player_weapon.gd) and [movement tuning](../../data/player/movement_default.tres).

**Recreate the trade.** Keep the path to an airborne weapon unobstructed. [Snatch](../../src/player/player_snatch.gd) checks the weapon's position, with 4 m ordinary reach and 5 m within 18° of aim. It takes priority over Clinch. Within 2.2 m of an eligible opponent, the player can also try a grab. Do not rely on a successful disarm. Try a failed catch, a second Snatch and a clean return to the owned gun.

**Keep the material distinction.** Blue A is a fixed 2.6 × 1 × 1.08 m cart centred at (9, 2.6), using `crate`. In square-on test shots at 0.75 m height, the Five-seveN and MP5 stopped at the broad face. The AUG and stolen Type 56 passed through. The end of the cart and the `steel_post` body of Wash 02 stopped all four. Preserve the collision thickness and orientation when dressing the cart. Check angled shots and shots over the rim separately.

## 2 · Integrate the level and both modes

Create `src/levels/laundry/laundry.tscn` and `laundry.gd`. Extend [ChinatownMap](../../src/levels/chinatown/chinatown.gd). Use [HotelMap](../../src/levels/hotel/hotel.gd) for the indoor world shader, menu behaviour and atmosphere, and [FreighterMap](../../src/levels/freighter/freighter.gd) for per-map path overrides. Set the layout, scene, lightmap, texture prefix, configs, cover regions, nav bounds, room size and benchmark point. Use `is_outdoor() == false` and an indoor `data/levels/laundry_interior.tres`. Leave the title scene on the docks.

### Sandbox

Use `data/levels/laundry_spawns.tres` with [RollingSpawnConfig](../../src/levels/rolling_spawn_config.gd). The basename matters for [SandboxMenu](../../src/ui/sandbox_menu.gd). Keep spawns outside the playable centre, behind the six screens with three positions each. Keep the normal [RollingSpawner](../../src/levels/rolling_spawner.gd) occupancy, chest/head visibility and tall-unit checks.

| Proposed property | Starting value |
| --- | --- |
| `start_count`, `low_water`, `batch` | 6, 4, 3 |
| `spawn_gap`, `arrival_awareness` | 0.55 s, 0.6 |
| `min_distance`, `preferred_min`, `preferred_max` | 12, 16, 28 m |
| `max_alive`, `max_bodies` | 9, 8 |
| Gunman, Enforcer, Bruiser, Hatchet Man, Red Pole weights | 0.35, 0.22, 0.18, 0.15, 0.10 |
| Other default role weights and `hunter_interval` | 0 |

Check custom selections as well as map defaults. A positive jet weight can force the first arrival. A positive Hunter interval can schedule a robot near the start. **Mixed robot and infantry selection needs a specific test** because `_robot_due()` delegates to `_next_is_hunter()` when regular roles are enabled, and interval zero suppresses that path. If needed, use a map-local config copy for explicit mixed selections. Keep unrelated map defaults intact. Also check robots alone, bosses, dogs, jets and the two-person MG42 team.

### Survival

Add `data/run/survival_laundry.tres` following [the hotel overlay](../../data/run/survival_hotel.tres). Reference the generated `survival.tres` as `base`. Start with empty weight overrides, no lift bias and landmark `PRESS`. [SurvivalConfig.resolved](../../src/run/survival_config.gd) copies only the map overrides. [SurvivalDirector](../../src/run/survival_director.gd) uses the map's gap and living cap, but composes its own waves.

- **Waves 1–4.** Try each one-gun starter without relying on loot. Test for a second angle on close enemies. Wave 8 checks escapes under fire and grenades.
- **Wave 12.** Set `jammer_at = Vector3(-12, 0.05, 3)`. The shared 18 m radius reaches Wash while leaving a recharge route through Dispatch. Check ground placement, damage and cleanup.
- **Wave 16.** Set `drop_at = Vector3(11, 0.05, -5)`. The 5 m hold circle covers two carts. Verify 25 cumulative seconds and an optional exit.
- **Boss waves 5, 10, 15 and 20.** The roof obstructs the standard drop. Implement `boss_arrival(player, boss)` to return a finite, concealed, free position with headroom and a path out. Signal the selected loading bay with a shutter sound, then let the boss round the screen. Try each bay with the player nearby. Avoid the generic forward fallback placing a boss inside machinery. Confirm escorts, execution, wave clear and retry.

## 3 · Finish the map and register it

- Model in Blender, bake lighting and split the static level into cullable sections. Keep machine faces opaque, use the existing box occluders and preserve clear sightlines to hands and dropped weapons. Leave room for wall runs and aerial throws. Inspect the texture budget with [test_texture_sizes.gd](../../tests/unit/test_texture_sizes.gd).
- Give the west orange pipework, the east teal route signs and both ends of 02 large numerals. Use a press hiss, washer thump and metallic dispatch echo. Keep footsteps, callouts, dry clicks and the catch audible on a phone. Add `data/audio/maps/laundry.tres` and update credits for any new external material.
- Register the scene in [MainMenu.MAPS](../../src/ui/main_menu/main_menu.gd), [PauseMenu](../../src/ui/pause_menu.gd), `ChinatownMap.SURVIVAL_MAPS` and [Loading.PLACES](../../src/ui/loading_screen.gd). Supply `assets/ui/loading/laundry.webp`. Map both “Spin Cycle” and `laundry` to the same ID in [RunProfile](../../src/run/run_profile.gd).
- Add the map to [BenchFight.MAPS](../../src/core/debug/bench_fight.gd) before the final stress run and to [tools/views.sh](../../tools/views.sh). Verify the camera sweep and benchmark route actually traverse the floor. Update the map section of [design.md](../design.md) and [playtest-log.md](../playtest-log.md) with captures and outstanding device checks.

## 4 · Acceptance and handoff

**Checked on the proposal.** In the standalone Godot scene all 18 starts connected without relocation, both objective positions and six other landmarks were reachable, and the sightlines and 12 first contacts matched the study. At each eye height (0.95, 1.65 and 3.05 m), the 0.5 m grid yielded 4,138 floor samples. From every sample, at least 10 spawn positions were hidden and 12 m or more away. They spanned four or more bays. At least 10 also passed the Hunter height check. The study assumes all positions are unoccupied. This is a geometric baseline. Active enemies, jitter, moving cameras, actual catches and device frame times need live testing.

**Before shipping the implementation**

- [ ] Add focused `tests/scene/test_laundry.gd` checks following [test_freighter.gd](../../tests/scene/test_freighter.gd). Verify imported geometry, all spawns, critical routes, material behaviour, both objectives and indoor boss arrivals. Run `tools/check.sh -gselect=test_laundry` and the affected menu and roster tests.
- [ ] Verify both modes from a fresh profile, custom roster persistence, death, retry, wave transitions, records, map switching and return to menu on the APK. Inspect busy scenes on the Moto G 5G with the same settings as the comparison maps. Capture slowest 1%, long frames, memory and hitches on the first draw and first Snatch.
- [ ] Hand over the controller with only “Survive.” Rotate Golden Dragon, Deadweight and Spin Cycle with the same Sandbox body, weapon order and custom infantry roster. In Survival, repeat with each starter. Count voluntary changes followed by a hit within two seconds per ten kills, empty-magazine swaps and successful Snatches separately. Exclude automatic Clinch draws and returns. Track stationary time and deaths to unseen attackers.
- [ ] Look for more useful voluntary changes without more blind deaths. If one lane dominates, shift its backstop. If the player gets caught mid-draw, test one extra metre at the south end of 02. If the player always reloads in place, review the second approach. Recheck visibility and pathing after each change before altering shared combat tuning.
