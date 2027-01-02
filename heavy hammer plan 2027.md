# HK-12 Heavy Destroyer · Hammer plan 2027

**Design and implementation handoff.** This proposal covers the piloted HK-12. New values are starting points for playtesting. Section 1 compares them with the [current design](docs/design.md) (§§8.8j–k) and the game at `9c2847a7`.

**Give the heavy enough reach to catch a running gunman across a room. Let the pilot decide where the body goes.**

Picture a gunman crossing a hotel doorway four metres away. Press Sweep as he crosses the sight. The heavy loads its right leg, turns with him and drives forward. Its front boot lands just before the hammer. The blow folds him sideways over the hammer head and drives his shoulders into the plaster. You hear the second hit to your left as you're already looking for the next man.

Repeat that attack one doorway earlier and he goes through the window. Use Slam instead and the hammer drives him into the floor, throwing the men beside him up past the scanner. The glass, wall and floor are what make those kills different. The pilot sees the whole thing through the same thermal sight.

## 1. What changes

Start with **RK-8 Mk II and III piloting**. The hostile heavy and the autonomous Mk I retain their current reach, steering, damage and tells. A late backstep must still beat an enemy Sweep and a jump must still beat its Slam. Give the player the new reach first and evaluate hostile balance separately.

| Measure | Current HK-12 | Proposed while piloting |
| --- | --- | --- |
| Sweep, RB or R3 | 2.45 m from the chassis, 160° total arc | Same local arc and reach after a step of up to 2.00 m. Up to **4.45 m** straight ahead from rest |
| Slam, LT | Centre 2.10 m ahead, shock radius 3.60 m | Move the centre up to **4.10 m** ahead from rest. Keep the radius, giving a far edge of 7.70 m on level ground |
| Sweep timing | Hit at 0.72 s, recover for 1.10 s | Keep 0.72 s as the centre crossing and the same recovery. Resolve side contacts as the head passes them |
| Slam timing | Hit at 0.95 s, recover for 1.20 s, cooldown 6.50 s | Keep all three. Track for the first 70% of windup |
| Steering | Hull follows the pilot's heading through 62% of windup | A visible target can pull the hull up to 18° off the pilot's intended heading before commitment |
| Damage before multipliers | Sweep 105, Slam 120 at centre with falloff | Keep both for the first pass. Throw bodies harder with Sweep and drive the central Slam victim down |

These are upper bounds for a clear, straight approach. At 7.70 m only the edge of the shockwave reaches the target, carrying 35% of centre damage. The pilot earns distance by moving the whole 2.7 m machine into the fight. A short swing in a doorway stays short.

Keep the normal attack inputs (F or V for Sweep and right mouse for Slam on desktop), autocannon rules, recovery and link countdown. The player can look, line up the next shot and disconnect throughout. No execution prompt, camera cut, paired victim animation, invulnerability, hull reward or link extension. Keep those last two rewards special to the Ravager.

## 2. Catch an enemy without taking the sight away

### Choose once, at the press

1. Read the [pilot's scanner contact](src/ai/hk09/pilot.gd) after input. Limit candidates to **4.45 m for Sweep or 4.10 m for Slam**. Use horizontal distance from the chassis, with the existing vertical eligibility checks. Prefer a valid enemy directly under the reticle. Otherwise search within 16° either side of the sight. Reject targets outside the view or too far around the hull to face by commitment.
2. Require a clear route from the chest to the target and a safe patch of floor on the approach. Ignore dead, friendly, carried, scripted or otherwise unavailable targets. Use the current team and hitbox rules. Keep bosses, dogs and other machines on their existing damage paths without assisted pursuit or human finish effects.
3. Rank eligible candidates by angular error, then distance, then stable instance ID. Store one target for this swing. A crowd crossing the sight cannot steal it. Selection steers the attack only. Anyone the blow actually reaches can still be hit.

### Follow, commit, land

| Windup | What the hull does | What the pilot sees and hears |
| --- | --- | --- |
| 0–32% | Sink into the rear leg, start turning toward the selected chest or the ground beneath it for Slam | The shoulder gun tucks clear. The capacitor climbs from cyan to white |
| 32–70% | Drive forward. Recalculate direction and remaining safe distance each physics step | The near boot comes through. Keep the current thruster ignition 0.34 s before impact |
| 70–88% | Freeze the attack bearing and remaining travel budget. Finish the step on that line | A short mechanical catch signals commitment. The target can still dodge |
| 88–100% | Plant and transfer the chassis weight through the haft | Boot impact, then a distinct hammer impact at the existing contact mark |
| Recovery | Let the head carry through a Sweep or stay buried briefly on a Slam. Settle back on the new footing | The pilot can already look away. Keep the first-person hammer aligned with the committed blow |

Commit at **0.504 s on Sweep** and **0.665 s on Slam**. Before that, turn the hull toward the enemy's current position at a limited rate. Start at 60°/s of assisted correction, capped at 18° relative to manual steering and within the existing pilot hull turn limit of 4.5 rad/s. Use the existing stick and mouse look unchanged. Never write the assisted direction into the camera or turret aim.

If the pilot turns more than 25° away, pulls back, or the target dies, disappears behind cover or leaves the approach envelope before commitment, drop assistance for this attack. Brake the step and return to manual heading until commitment. After commitment, a departing target leaves a genuine miss. A wall or ledge can always stop travel. Never switch victims or chase a last known position.

### How far to step

- Aim to leave **2.10 m** between the chest line and the target's ground position. Start with `clamp(horizontal_gap - 2.10, 0, 2.00)` metres. At 4.00 m the heavy travels 1.90 m. At 1.50 m it stays planted. A retreating target can use up the remaining budget before commitment.
- With no target, hold forward to step up to 0.80 m along the chosen bearing. Neutral or backward input gives a planted attack. Keep manual area denial viable, including slamming the floor in an empty doorway.
- Ease into the step and brake before planting. Use the change in `smoothstep(0.32, 0.88, windup_fraction)` between physics ticks to distribute travel. Cap speed at 8 m/s and total assisted path length at 2.00 m. Count actual forward displacement. Recompute only the remaining distance, with no catch-up jump if a target moves or the chassis stalls.
- Sweep the chassis volume and probe the floor ahead on each step. Shorten or stop before a solid obstacle, unsafe drop or occupied landing. Keep gravity, slopes, shield knockback and collision response. A blocked lunge loses its unused travel. Never teleport, pass through an enemy, slide around a corner to find one or count the step as a sprint ram.

## 3. Make the kill depend on the collision

**Sweep clears a lane. Slam makes a hole in the formation.** Give each hit one primary response. Let a later collision supply a second beat only when something is really there.

### Sweep

- **Clean hit in open space.** The hammer catches the torso and the shoulders go first. The legs trail, the body turns over the moving head and flies out along the arc. Start with 20 m/s horizontal speed and 3 m/s lift near the middle of the arc. Blend the hammer's horizontal travel direction with the outward direction so the pilot can aim the throw. A late edge hit spins the target out with the current 15 m/s shove. Leave a clear view down the lane.
- **Against a wall.** First the short steel impact, then a separate sound from the actual wall. Plaster caves around the shoulders and drops flakes after the body falls. Sheet metal dishes inward with a long clang. Brick stops the body abruptly, sheds grit and lets it slide down. Preserve the Ravager's exclusive body-sized brick embeds.
- **Through a window or weak partition.** Shatter only the pane the body crosses. Let the body keep moving through the opening. A frame or nearby pillar stops it. Use real breakage on the range's destructible walls. A surviving enemy can die from that second collision.
- **Across a group.** Sweep contacts throw separate bodies along the arc in the order the head reaches them. A launched survivor can bowl over someone outside the arc through existing body collisions. A corpse uses its normal collision effects. Never award a second kill just because two silhouettes overlap.

### Slam

- **Dead centre.** When the descending head meets a torso over a valid floor within 0.55 m of the landing point, drive that body **down**. Let the knees buckle, the back hit the surface and the limbs kick outward on the rebound. Keep the head down for the first beat of the existing recovery. As the hammer pulls free, grit drops off the face into the impression. This is the signature kill.
- **One step away.** Everyone else inside 3.60 m takes the current radial shock with distance falloff, up to 14 m/s outward and 8.5 m/s upward. The centre stays low while the ring rises. A direct victim receives one hit and one downward response. Exclude them from the ring. Jumping above the existing 0.60 m height gate or standing behind solid cover still works.
- **Follow-up on a downed enemy.** Reward aiming at a prone or broken fighter. Test the actual torso and floor under the head. A lethal hit drives the body flat into the mark. A survivor stays in the normal injury and recovery system. A crawling enemy missed by the head gets only the shock.
- **The floor tells the story.** On stone, leave a fractured depression about 1.25 m in radius, a dark central strike and a low outward skirt of fragments. Wood splinters along the boards. Metal buckles with sparks and loose fasteners. Scale the mark down at seams and stairs. A strike on bare floor still leaves damage. No floating craters, stone cracks on carpet or shockwaves over open air.

### Damage and gore rules

Keep the existing blunt hit, chest multiplier, kill attribution, morale, boss protections and wave accounting. A clean pilot Sweep should already kill a fresh 100 HP Gunman and leave a 150 HP Enforcer vulnerable to the wall. With the default 1.25 chest multiplier, 105 becomes 131.25 before further effects. Verify this in play before raising any damage numbers.

Use the resolved damage result to choose presentation. An ordinary hit must never become lethal because a spectacular effect was selected. The only additional gameplay damage comes from existing physical collisions. Never call a second death routine for a corpse.

| Gore setting | Same physical outcome, different presentation |
| --- | --- |
| Off | Intact ragdolls, displaced equipment, surface damage, dust, sparks and sound carry the impact. No blood or body fragments |
| Standard | Add a directional streak along a Sweep or a short radial splash under Slam, with a contact stain at the actual wall or floor |
| Maximum | Reserve the most severe crush for a confirmed lethal, direct Slam on a hard surface. Let the existing gore system throw fragments low across the cracks. Keep swept bodies intact long enough to read the flight and second impact |

Select at most one centre victim for the full crush per Slam. Choose the closest confirmed head-to-torso contact. Never burst the entire shock ring or force a burst by inflating damage or wound energy. If the body is already fragmented or the effects budget is spent, fall back to the surface impact.

## 4. Sell the weight from the scanner

**Give contact three distinct sounds.** A boot slams home just ahead of the blow. The head hits with a short steel crack over a deep chassis thump. Then the room answers from the actual impact point with glass, tearing wood, bent steel or falling masonry. In open space the last sound may be the body landing several metres away. A clean miss gets just the drive, air and actuator stop.

- Keep the cyan core, white ignition and rear thrusters visible. Push the shoulder gun clear during windup. On contact let the haft recoil against the hands, the shoulders compress and the loose plates settle a fraction later. Avoid a full-screen flash. Keep the hot silhouette readable through low dust.
- Try **35 ms of hit-stop at 0.20 time scale** on a clean Sweep and **50 ms** on a direct Slam. Use one pulse per attack through `TimeControl.hitstop`, never per body. Coordinate with existing kill feedback. No extra freeze on a whiff, a distant shock kill or delayed wall contact.
- Send a short rumble at the plant, a harder low-frequency pulse at contact and a softer aftershock. Respect motion and rumble settings. Keep aim live, the horizon stable and the centre of the scanner clear. Check that a forceful hit still reads with camera shake and gore off.
- Reuse `hk12_swing`, `hk12_smash`, `hk12_slam` and material sounds. Add any missing mechanical layers to [the HK-12 sound builder](raw_assets/audio/build_hk12_sfx.py) and preload once. One main impact sound per swing, even in a crowd.

## 5. Implementation order

### A. Prove reach and control in the range

1. Put pilot-only distances, timing fractions, correction limits, impact speeds and feedback values in [HeavyConfig](src/ai/hk12/heavy_config.gd) and [hk12.tres](data/enemies/hk12.tres). Keep the shared `reach`, `commit` and [AI drive](data/enemies/hk12_ground.tres) intact. The [pilot drive](data/enemies/hk12_drive.tres) supplies the existing Slam profile. Gate new behavior on `piloted` because `hacked` also includes Mk I.
2. Give [HeavyDestroyer](src/ai/hk12/heavy_destroyer.gd) one short-lived record per blow. Store the selected instance, phase, bearing, remaining travel, victims already struck and feedback already played. Begin on `CUT` or `STOMP`. Clear when the state ends, including stagger, shutdown, death, transfer, disconnect, timeout and scene exit. A cancelled blow cannot land later.
3. In [HunterKiller](src/ai/hk09/hunter_killer.gd), the hull turns before `_maneuver`. Add a small overridable heading function at that turn, defaulting to the existing direction. Make the HK-12 override handle tracking and the pilot commit fraction. Feed step velocity through `_maneuver` and the existing single `move_and_slide()`. Do not add a second movement or yaw pass.
4. Draw the candidate, step limit, committed bearing, hammer arc and Slam centre in a debug capture. Log the intended and actual travel and why assistance released. Review a moving hit, a deliberate miss and a doorway stop before adding spectacle.

### B. Make the animation and collision agree

The current [swing generator](raw_assets/characters/hunter_killer_heavy/motion.py) keeps both feet planted. Author a driven variation for Sweep and Slam with a rear push, advancing lead boot and trailing foot recovery. Blend the leg travel to the distance actually achieved, including a blocked half-step. Keep the planted version for point-blank and AI attacks. Physics owns world travel. Avoid moving the root twice or skating the feet.

Keep `SWINGS`, [HK12.BLOWS](src/ai/hk12/hk12.gd) and the contact poses synchronized. Verify both hands stay on the haft. The Slam animation comment places the face about 1.9 m out while gameplay uses 2.10 m. Measure [HK12Armament.head()](src/ai/hk12/armament.gd) in the imported rig and align the pose to the gameplay centre. Fit the Sweep volume to the head, haft and target hitboxes. If the weapon visibly falls short, adjust shoulder extension and grip before accepting the advertised range.

Check both the world model and [pilot view](src/ai/hk12/pilot_view.gd). Its lifted, camera-relative hammer is a display copy. Compensate for the gap between hull and camera yaw during a committed strike. A pilot who looks away should see the hammer leave the frame in the direction of the blow.

Today, contact runs before movement and gait advancement in the shared physics tick. For the pilot, queue the contact and resolve it after the current move and pose through a default-empty hook. Preserve the cooldown and recovery transitions. Skip the original hit when the new path runs. Use one attack clock and crossed time marks so a long frame cannot lose or repeat a hit.

- **Sweep** — In [HK12Ground](src/ai/hk12/ground.gd), sample the moving hammer head across the striking portion of the clip, initially 0.64–0.83 s with the centre crossing at 0.72 s. Sweep between samples. Include the inner haft for point-blank coverage. Clip to the 160° arc, 2.45 m local limit, vertical gate and cover. Stop at solid obstructions. Deduplicate per target across all samples.
- **Slam** — Resolve once at 0.95 s. Use one validated floor point and normal for the hammer, direct test, radial falloff, cover rays, mark, sound and shock. The current `_epicentre` has a fallback over missing floor. Require actual ground for the new pilot effect. If a wall intercepts the head, play its material impact there and suppress the ground ring beyond it.

### C. Connect damage, surfaces and feedback

Keep [shared ground combat](src/ai/hk09/ground.gd) intact for the other machines. HK-12 currently maps the saw sweep to a blunt ram in `_strike`. Preserve the blunt result while retaining the distinction between a hammer and a charge. Use [AugHit](src/augments/aug_hit.gd) once per victim with the heavy as source and penetration disabled. Preserve `damage_scale()` and normal special-target handling.

Use `Enemy.launch` or the existing tumble response for living targets and `EnemyBody.fling_spin` for intact corpses. Give a direct Slam a downward impulse with slight lateral spill. Remove the default upward launch for that victim. Use [Tumble.on_slam](src/ai/tumble/tumble.gd) and [BodySlam.corpse](src/vfx/body_slam.gd) for subsequent contacts. Check glass on both paths. Never preselect a nearby wall and snap a body to it.

Resolve materials through `SurfaceLibrary`. Use [WallCraters.ground](src/vfx/wall_craters.gd) for fitted stone marks and existing dents or material debris elsewhere. Keep cosmetic craters separate from level collision and navigation. Only surfaces already built to break can open a path. Reuse pooled debris, gore and ragdolls. Limit each Slam to one main crater and one shockwave. With `Fx.enabled` off, damage, movement and breakable gameplay must still work.

## 6. Acceptance and playtest

Extend [test_hk12.gd](tests/scene/test_hk12.gd) with a few parameterized range scenes. Use a real Mk III takeover and attack inputs for the pilot cases. Test once with Mk II as well. Keep the current hostile Sweep, jump escape, belt and collapse coverage.

| Set up in the range | Pass condition |
| --- | --- |
| Stationary target at 1.50, 4.00, 4.40 and 4.60 m, neutral stick, level ground | Sweep stays planted at 1.50, hits at 4.00 and 4.40, misses at 4.60. Record the distance travelled and one damage event per victim |
| Target at 4 m crosses the sight at 1.5 m/s. A second enemy crosses closer. Repeat with a late reversal | First target steers the approach and takes the clean Sweep in the unobstructed case. The second never steals guidance. No correction after commitment. A target that gets clear of the final arc takes no hit |
| Slam at 4.10 m with a second enemy 2 m from the centre and one outside 3.60 m | First goes down once, second goes up once, third is untouched. Repeat with cover, a jumper and a prone centre target |
| Start beside a pillar, a low barrier, a window frame and a quay edge | No clipping, free ram, turn around cover, step into open water or damage through a solid. A pane breaks only on contact |
| Lose the target, cancel the link, stagger or destroy the heavy just before contact | Target loss allows a normal whiff. An interrupted attack leaves no delayed hit, drift, stale steering or locked controls |
| Run the same attack as hostile, Mk I, Mk II and Mk III | Only the last two lunge. The hostile 0.85 damage scale and the Mk I full damage scale survive. No extra link time or hull on kills |

Run `tools/check.sh -gselect=test_hk12` on the implementation. If shared movement or view code changes, run the relevant `test_requisition_ground`, `test_requisition_view`, `test_hk09_combat` and `test_ravager` selections. Check the affected `test_clinch`, `test_hotel` and `test_gore` cases when touching shared impact code.

**Before calling the hammer finished**

1. In Sandbox → test range → Pause → Hunter-Killer drill, cycle to HK-12. Record the four-metre crossing shot and a miss at normal speed from the scanner. Review the same contact from outside at quarter speed. Confirm that boot plant, hammer contact, enemy reaction and sound agree within one physics tick of their respective marks.
2. Repeat in the Golden Dragon by plaster and glass, then on the Chinatown docks beside masonry and an edge. Compare the same input in all three gore modes. Repeat with reduced motion, on a controller and with a mouse. The pilot should be able to follow a second enemy with the sight while the first is still flying.
3. Compare the current build and the proposed build on the target Android phone in the same crowded fight. Record frame times during ten Slams and ten Sweeps, including the first strike. Check for first-use stalls, sound clipping, accumulating physics bodies and dust that hides the next target. Reduce debris and secondary effects first if the cost is visible.
4. Include the clips, test results, final tuned values and any outstanding device checks in the implementation PR. Update [design §§5.7f, 8.8j and 8.8k](docs/design.md) and the [playtest log](docs/playtest-log.md) with the behavior that ships.

**The deciding playtest** is whether the pilot starts moving sideways before a swing to line a gunman up with a wall or a window. When the player chooses the angle and the room supplies the finish, the hammer has its own reason to be used alongside the autocannon.
