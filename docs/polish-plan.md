# Polish plan: from a clean prototype to a professional one

> **Stopped, 2026-12-29 (owner).** The rest of this plan was built and merged in PR #114, and taken out again the same day: the game felt wrong with it. Don't continue the plan, merge that branch or apply the `wip/` patches unless the owner asks. The table below is the state from before that merge.

Written 2026-12-22, after a review of PR #104 ("Polish GRAFT lighting, character and weapon animation, UI and sound", Codex, merged as `990fc57`). It covers presentation and user experience only.

**Rule for every item: no gameplay changes.** Damage, timings, recoil, spread, movement speeds, AI decisions, spawns, prices and drops stay exactly as they are. Anything that could change how the game plays goes in as a setting that defaults to today's behaviour, or it isn't in this plan.

**Status, 2026-12-22 (first session, stopped early when the owner's usage ran out).** The owner asked for all seven phases. Built so far:

| Item | State | Still open |
|---|---|---|
| A1, A2 | Built. Import, four test jobs, APK and publish run side by side; the release notes open with the failing tests. Tests run at a fixed 60 steps a second (`TimeControl.now_ms()`). | Three clean runs in a row |
| A3 | Built: the import is cached between runs and tried twice | Ten runs without a stall |
| A4 | Pause → Benchmark runs five maps and records the measured 3D scale and pipeline compilation counts for each. The report goes to Download and the clipboard. | The owner's numbers |
| A5 | `tools/views.sh <out> [before]` compares RGB pixels and frame costs in 40 fixed views across five maps. Additional first-person views are in [the performance checks](performance-optimization.md). | |
| B1 | Built: 4x MSAA by default (Pause → Display → Edge smoothing) | Its cost on the phone; SMAA was never captured |
| B3 | Built, short of its target: Picture → Deep (default) has 13 % more contrast in 8 views, Open is the old look (design §6.2) | Pure black is over 1 % in 4 of those views, worst in the hotel at 2.3 % |
| B5 | Not possible as planned: the Mobile renderer in Godot 4.7.2 has no FSR | Another way to sharpen |
| B7 | Replaced: the XS-4 Switchback is a real active now, and its marker shows only while LB is held (design §3.4f) | |
| C1 | Built (design §5.8): men, dogs, robots, bodies, casings and thrown weapons are drawn between steps | A look at 120 Hz |
| C2, C3 | Part: sounds load on a thread at start, and bodies and guns are prepared before the first wave. Worst frame in the cloud 178 ms → 15 ms. 2026-12-23: men are put together a small job a frame before they're called for, big blood bursts are spread over a few frames ([`performance-pass.md`](performance-pass.md)) | Shaders, the loading screen, the automatic 40/30 step |
| D1, D3 | Built. Listen: [gun handling](previews/polish2/d1_own_hands.ogg), [impacts](previews/polish2/d3_impacts.ogg) | The owner's ear; nobody has listened yet |
| D2 | Built 2026-12-23 (design, "a mix with priorities"): threats stand 6 to 10 dB further above the fight; about 4 fewer sounds at once. [Listen](previews/polish3/d2_mix.ogg) | The owner's ear; nobody has listened yet |
| D4 | Echo by place, untuned and untested: [`wip/d4_echo.patch.xz`](wip/d4_echo.patch.xz). Applies on commit `2e2840ff` | Tune it, check the cross-fade for clicks, test |
| E1, E2 | Built: `Rumble` and the camera budget, with Vibration and Camera motion under Pause → Preferences | Playtest |
| C5 | Draft in commit `295f2ab` (`frame_pacer.gd`); `HeatGuard` only reads the phone's heat for the benchmark | |
| D6 | Searched again 2026-12-23: nothing free is clearly closer to the eight guns than what they have, so none changed (design §4.14) | Better sources, before a release |
| F2 to F7 | Code written, not finished: [`wip/f2_f7_screens.patch.xz`](wip/f2_f7_screens.patch.xz) (controls, options, first run, wave cards, results, screen rules). Applies on commit `329c4a8f` | Import, validate, the ~70 touched test files, pictures. Its `design.md` text describes it as built |
| B2, B4, B6, G1, G2, G4 | Code written, never seen running: [`wip/b2_g4_image.patch.xz`](wip/b2_g4_image.patch.xz) (scripts only, no assets). Applies on commit `2e734a7b` | Bake the light grids and the hotel lightmap, rebuild the maps, tests, pictures |
| A6 | Tried: one shared texture set for all gun arms, about 100 files fewer. The patch above has the script (`share_skin.py`), not the rebuilt arms | Rebuild, compare, weigh the APK |
| C4, D7, E3 to E6, F1, G3, G5, G6 | Not started, or see "Next" in the playtest log | |
| D5 | Done 2026-12-22 with ElevenLabs: everyone, mostly in Cantonese (design §8.13) | `test_voice_lines.gd` |

Found on the way: the hotel's lightmap doesn't match its mesh, so about 17 % of the texels in use are black (unlit pillar faces). Rebuild it with `raw_assets/levels/hotel/build.py`, then `bake.py`.

---

## 1. Was PR #104 worth keeping, and did it do the job?

**Keep it.** It fixed real faults, its code is sound, and its weapon timings, recoil, damage and AI values are unchanged.

**It did about half of the job.** The brief was crisper, smoother and more professional in every pillar. The interface and the animation got there. The image, the audio identity and the parts of a game around the fighting did not.

| Pillar | Verdict | What the review found |
|---|---|---|
| Interface | **Met** | HUD, menus, weapon wheel, loadout and Survival screens now look like one product. The largest gain in the PR. |
| Animation | **Mostly met** | Feet match the ground covered, stumbles blend back into the guard pose, hands follow the magazine in reloads. Nothing new for deaths, get-ups or turning on the spot. |
| Hit and muzzle effects | **Mostly met** | Better flashes, sparks that follow their direction of travel, one muzzle light. |
| Lighting | **Mixed** | Crushed blacks in the hotel and under the market roof are fixed. In exchange the picture went hazier: in the same Chinatown view contrast fell 22 % and edge detail 18 %. |
| Enemy visibility | **Mixed** | Easier to see at range, but the fill light is the same grey-blue everywhere, so men look pasted on. In the hotel they are blue in a warm room. |
| Crispness | **Missed** | No anti-aliasing of any kind. Angled texture filtering is at its lowest step. Below 100 % render scale the picture is stretched with the softest filter. |
| Audio | **Mixed** | Fuller handling sounds and better voice management. But the reload and dry-fire sounds of different guns became more alike (see D1), and some impacts lost their ring. |
| Smoothness | **Not shown** | No measurement on the phone. The enemies move at 60 steps a second with no smoothing between steps, so on a 120 Hz screen only the camera is smoother. |
| Flow, onboarding, options | **Barely touched** | No loading screen, no control remapping, no vibration or camera-shake setting. |
| Process | **Missed** | Merged while the build was red. The CI run on the PR stopped at the import step, so its tests never ran and no APK was made before the merge. |

### The gore change before it (PR #103, "Gore 2.0")

The simulation is good and its documentation is accurate: wound tracks, vessels, organs and reactions that follow from the injury. Its weakness was the picture. It spent its effort on what a wound *does* and little on what the player *sees*. The review also found two faults that hid most of the blood:

- On Chinatown and in the hotel, blood on the ground and in the air rendered almost black (about RGB 6, 2, 4).
- Men turned into black shapes when they died, so wounds on a body couldn't be seen.

Both are **done**, together with the much heavier splatter and spurts (design §5.5, "Splatter and spurts").

---

## 2. The plan in one page

| Phase | Goal | Size | Needs from the owner |
|---|---|---|---|
| **A. A trustworthy build** | Every build tested, every claim measured on the phone | Small | One 20-minute run on the phone |
| **B. A crisp image** | Clean edges, sharp textures, deep blacks, men who belong in the scene | Medium | Pick between two looks |
| **C. Smooth motion** | No hitches, even frames, fluid enemies | Medium | A phone run per map |
| **D. Sound with identity** | Every gun sounds like itself, a mix that makes room for what matters | Medium | Listening notes on phone speaker and headphones |
| **E. Feel** | Rumble, camera and body language that agree with each other | Medium | Playtest |
| **F. Around the fight** | Loading, first run, options, death and restart | Medium | Playtest from a fresh install |
| **G. Worlds and people** | Environments and characters up to the level of the best guns | Large | Yes or no on paid calls |

**Order.** A first, because without it nobody can tell whether the rest helps. Then B and C, which the player sees in every second of play. F can run alongside D and E. G is last and largest.

**If only five things get done:** A1, B1, B3, C1 and F1.

---

## 3. Phase A: a trustworthy build

| # | Now | Change | Done when |
|---|---|---|---|
| A1 | CI has been red on every completed run since 2026-12-12. The test suite hits a 15-minute limit and is killed, so a real failure can't be seen. | Split the tests into four parallel jobs, each with its own time. Print a list of failures at the top of the release notes. | Four green jobs in under 12 minutes. |
| A2 | **Done.** `test_mp40.gd` failed because it stopped watching before the reload had finished on a slow machine. The gun was right: the bolt does cock. | Other tests that wait by the clock and not by the game's own state can fail the same way. Find and convert them. | Three full runs in a row with the same result. |
| A3 | The PR's import step hung on one texture and used up its 10 minutes. | Cache the imported project between runs. Retry an import once if it stalls. | Ten runs in a row without a stalled import. |
| A4 | Frame rate, memory and heat on the Moto are unknown. The budgets in `CLAUDE.md` §8 are still guesses. | A "Benchmark" entry in the pause menu that plays the same fixed 90-second fight on each map and saves one shareable file: average and slowest 1 % of frames, GPU time, memory, temperature steps. | The owner sends one file per map. The guesses get replaced. |
| A5 | Looks are judged by eye, one change at a time. | A fixed set of 24 views (3 maps × 8) captured on every visual change, with contrast, edge detail and darkest and brightest 1 % measured. | A before/after sheet comes with every visual PR. |
| A6 | The app is a 494 MB download. | Find the largest textures and sounds that the phone's 720p screen can't show, and shrink those only. Compress long sounds. | Under 350 MB with no visible change on the A5 sheet. |

---

## 4. Phase B: a crisp image

This is what "crisper" was asking for, and the biggest gap PR #104 left.

**B1. Anti-aliasing.** Every edge in the game is a hard staircase at 720p, which is the clearest "mobile prototype" signal in the picture. Two candidates: 4× multisampling, which tends to be cheap on this type of GPU, and SMAA, a filter over the finished picture. [Hotel, same view: off, 4×, SMAA](previews/polish_plan_aa.jpg). Measure both with A4 on the phone and take the better one that costs under 1.5 ms.
*Done when:* rails, wires, gun outlines and men at 28 m have smooth edges, and the slowest 1 % of frames hasn't dropped.

**B2. Texture sharpness at an angle.** Floors, walls and roads blur a few metres away because filtering is at 2×, the lowest step, and only materials that ask for it get even that. Give the floors, walls and roads 4×.
*Done when:* the hotel marble and the wet asphalt keep their pattern to 15 m.

**B3. Contrast back, without losing the shadows.** Keep the recovered detail and restore depth:

- Fog: start it farther away, so the first 12 m are clear and distance still separates.
- A proper black point per map, so the darkest 1 % of the picture is near black but not a flat patch.
- One light colour contrast per map, stated in its `.tres`: cold street and warm shops on the docks, gold and burgundy in the hotel, warm sun and cool shade in the jungle.
- The flat grey faces of the hotel pillars get bounced light from the marble.

*Done when:* contrast on the A5 sheet is back to the level before PR #104 and no more than 1 % of the picture is pure black. The owner picks between two versions.

**B4. Light men from where they stand.** Replace the one grey-blue fill with the light of the map at that spot: a small grid of colours baked from the same lighting as the walls. A man under a red sign turns red on that side. The visibility rim stays, tinted by the place. The blood and bodies already do a simple form of this (`Gore.lamp_light`), so the method is proven.
*Done when:* the line-up capture shows different light on the same man in four places, and he's as easy to find at 28 m as today.

**B5. A steadier picture at lower render scale.** When the phone lowers its resolution, use a sharpening upscaler (FSR 1, built into the engine) if A4 shows it's affordable. Test it against dropping to 85 % with B1.
*Done when:* a side-by-side at 80 % scale reads as sharp as 100 % does today.

**B6. Glow that means something.** Bloom is off by default. Give lamps, muzzle flashes, plasma and hot metal a tight, cheap glow and nothing else.
*Done when:* signs and flashes glow, white walls don't, and the cost is under 0.8 ms.

**B7. The swap prompt.** The XS-4's "RB SWAP" label sits on the target's chest at all times and covers the man you're aiming at. Move it beside the reticle, fade it to the two brackets after the third use, and bring the words back only when the target changes.
*Done when:* nothing covers a man's silhouette for longer than a second.

---

## 5. Phase C: smooth motion

**C1. Smooth enemies and physics between steps.** The world advances 60 times a second. The camera is smoothed between steps; men, dogs, bodies, thrown weapons and casings aren't. On a 120 Hz screen, or whenever the frame rate drifts from 60, they judder against a smooth camera. Turn on the engine's interpolation for them, skipping teleports and spawns. Hit zones keep using the true position, so shots land exactly as before.
*Done when:* a slow pan past a running man at 120 fps shows even steps in a frame-by-frame capture, and the hit tests are unchanged.

**C2. No first-time hitches.** The first shot of a gun, the first explosion and the first of each enemy type can stall while the phone prepares their shaders and models. Prepare them all behind the loading screen (F1).
*Done when:* the first use of each gun, active and enemy adds no frame over 25 ms on the phone.

**C3. Even frames before many frames.** Lock 60, 40 or 30 by what the phone can hold in a full wave, and spread heavy work over several frames: spawns, body baking, sound loading, path-finding.
*Done when:* 99 % of frames in a wave-10 fight are inside their slot.

**C4. A bound on the worst case.** One stress test with 12 men, two bodies bursting, an explosion and the MG42 firing, at Maximum gore. Each effect gets a cut-down order: far sparks, then smoke, then small casings. Blood goes last, because it's the one the owner asks for.
*Done when:* the stress test holds 40 fps on the phone.

**C5. Heat.** Twenty minutes in one map. If the phone throttles, step down in a fixed order (glow, render scale, foliage detail), one step at a time and never mid-fight.
*Done when:* minute 20 plays like minute 2.

---

## 6. Phase D: sound with identity

**D1. Give every gun its own hands back.** Across six guns, the likeness between their dry-fire clicks rose from 0.16 to 0.36 after PR #104 (0 = unrelated, 1 = the same sound), and between their magazine-in sounds from 0.12 to 0.24. Several guns' clips now share the same lengths. Rebuild the five handling sounds of each gun from its own recording or the closest real mechanism, and keep the PR's better levels.
*Done when:* likeness is back under 0.16, and the owner can name the gun from its reload with eyes closed.

**D2. A mix with priorities.** Order: threats to you, your gun, hits you land, voices, the rest. Your own gun ducks the ambience for a moment. A shout or a boss tell ducks the music. In a crowd, distant guns merge into one bed. Keep it as a table in a `.tres`, not in code.
*Done when:* with eight men firing, the grenade warning and the hatchet man's breath can be heard every time.

**D3. Impacts that name the material.** Steel lost its ring (1.60 s down to 0.36 s) and glass lost 9 dB. Bring back a long tail for the first hit on steel and a short one for repeats. Wood, wet concrete, water and flesh need to be told apart on a phone speaker.
*Done when:* six materials are identified in a blind test on the phone.

**D4. Space.** One reverb character for each kind of place: market roof, alley, open water, marble lobby, corridor, longhouse, jungle. Cross-fade as the player moves, and send gunshots into it.
*Done when:* the same shot sounds different in seven places, without a click between them.

**D5. Voices.** *Done 2026-12-22 with ElevenLabs, all roles and the Handler (design §8.13).* 330 of 708 possible lines exist, and the Handler has none, only radio noise. Record the lines a player hears most: boss entrances, "last man", grenade, reload, flank. *This needs ElevenLabs and the owner's yes.* Rough size: 378 clips to fill every gap in all six voices, plus 24 for the Handler. Bosses with one voice each would need fewer.
*Done when:* no line in a normal ten-wave run falls back to a chirp.

**D6. Eight guns on borrowed recordings.** The list is in [`polish-audit.md`](polish-audit.md). Search for better free ones first. It matters before a release, less for a prototype.

**D7. Phone speaker.** The small speaker has almost no bass. Add a speaker mix (more mid-range in shots and steps, less in the music) and switch to the full mix with headphones.
*Done when:* footsteps and dry fire can be heard on the Moto's speaker at half volume.

---

## 7. Phase E: feel

**E1. One place for rumble.** 32 files each command the controller's motors directly, so a weak event can cut off a strong one. Give rumble the same treatment as sound: a small mixer with priorities, and a short pattern library in a `.tres` (light tap, heavy thud, saw, heartbeat, tear). Every event keeps today's strength at first.
*Done when:* an explosion is never cut short by a footstep, and there's a Vibration setting: off, low, full.

**E2. One place for camera shake.** The same idea for the view: recoil, blasts, landings, hits taken and the Clinch add into one budget with a ceiling, so two events at once stay readable. Aim is never moved by it.
*Done when:* the worst stack stays inside the ceiling, and a Camera motion setting (full, reduced, off) exists. Recoil stays in all three, since it's gameplay.

**E3. Kills that finish.** Deaths rely on the ragdoll alone. Add a short authored start for the common cases, 0.2 to 0.4 s before the physics takes over: gut shot folding, headshot dropping straight down, a leg giving way, a stagger into a wall. Gore 2.0 already knows the injury.
*Done when:* eight deaths in a row show eight different falls. The moment he stops being a threat is unchanged.

**E4. Enemies who look alive at rest.** Turning on the spot with the feet, looking at noises before the body turns, weight changes in cover, a hand on a wound, a glance at a friend who dies. Presentation only: what they know and when they shoot is untouched.
*Done when:* a 30-second capture of a squad in cover has no frozen man and no sliding foot.

**E5. The arms.** Blend between all states, with no snap from sprint to fire, active to gun or snatch to gun. Add small settling movements after stopping, landing and long bursts.
*Done when:* a frame-by-frame capture of 20 transitions has no jump over 2 cm in one frame, and no transition takes longer than today.

**E6. Slow motion as a showcase.** RX-9 is the moment people will show others. Check casings, blood, smoke, cloth, brass on concrete and the sound sweep at the slowest speed, and fix whatever steps or pops.
*Done when:* a five-second RX-9 clip holds up paused at any frame.

---

## 8. Phase F: around the fight

**F1. Loading screens.** Changing map freezes the picture until it's ready. Add a loading screen in the game's own style: the map's name and one photo-like view, a moving bar, a control tip, then a fade in. Load in the background and prepare shaders there (C2).
*Done when:* no frozen frame longer than 0.25 s between pressing Begin and playing.

**F2. The first ten minutes.** A fresh install goes: logo, a short setup (brightness, sound check, gore level, controller check), Boot Camp, first Survival run. Each step can be skipped.
*Done when:* someone who has never seen the game reaches wave 2 without asking a question. One of the cousins is a good test.

**F3. Controls.** Remapping, with a warning when two actions share a button. Presets: default, left-handed, bumper-jumper. Button pictures that match the controller (Xbox, PlayStation, Switch).
*Done when:* every action can be moved, and every prompt in the game shows the new button.

**F4. Options people expect.** Brightness with a reference picture, vibration (E1), camera motion (E2), subtitle size and background, colour choices for the hit markers and enemy marks, larger HUD text, hold or toggle for aim, sprint and crouch, a safe area for the camera cutout. Every option shows its effect live.
*Done when:* each screen is readable at arm's length on the 720p phone, and the game can be finished with the sound off.

**F5. Death, and back in.** The seconds after a death decide whether someone plays again. A short slow fall, what killed you and from where, the run in five numbers, your best so far, and Restart under the thumb.
*Done when:* death to playing again takes under six seconds, and Restart is one press.

**F6. Between waves.** The drop and terminal screens look good and are dense. Animate cards in one after another, compare the new item with what it replaces in plain words, and play a preview of what an active does.
*Done when:* a new player can say what each card does without opening details.

**F7. Consistency sweep.** Every button, back action, focus sound, wording and unit on every screen, checked against one page of rules.
*Done when:* B always goes back one level, nothing traps the cursor, and the same thing has the same name everywhere.

---

## 9. Phase G: worlds and people

**G1. Bring environments up to the guns.** The best guns (AUG, SPAS-12, bolter) are traced from photos and hold up close. Walls, counters, crates and doors don't. Take the 20 surfaces and props the player stands closest to on each map, and redo their materials at a consistent sharpness: edge wear, dirt in corners, wetness, decals where things meet.
*Done when:* on ten random screenshots per map, nothing within 5 m looks blurred or untextured.

**G2. Break up repetition.** Hotel corridors, dock sheds and jungle trees repeat visibly. Add landmarks, signs, light changes and damage, so a player always knows where they are.
*Done when:* a player can say which corridor they're in from one screenshot.

**G3. Life in the background.** Steam, flags, hanging signs, moths at lamps, birds that leave when a gun fires, rain on the player's gun, ripples. Small, cheap and always moving.
*Done when:* no five-second still view is completely static.

**G4. The damage a fight leaves.** Splinters, dust, cracked tiles, broken bottles and lamps that go out, so a room looks fought over. Lamps that break must not change what enemies can see.
*Done when:* before and after shots of one room tell the story of the wave.

**G5. Faces and cloth.** The twelve men are good at 10 m and stiff at 2 m, where the Clinch happens. Add blinking, pain and fear faces, eyes that follow you, and a little movement in jackets and hair.
*Done when:* a Clinch capture holds up on a full screen.

**G6. Music that goes further.** Three synthesized layers carry every fight on every map. Add one theme per map, an ending phrase when a wave clears, and a low-health layer.
*Done when:* 40 minutes of play doesn't repeat an obvious loop.

---

## 10. How each item is checked

1. A before/after capture from the A5 set, or a sound strip, sent to the owner.
2. The numbers it promised, from the phone where the item says so.
3. The gameplay lock: the tests for weapons, ballistics, movement, enemies and Survival pass unchanged, and the diff touches no value in `data/weapons`, `data/enemies`, `data/run` or the movement config, apart from fields that only affect looks or sound.
4. One pull request per phase or smaller. PR #104 changed 384 files at once, which made it impossible to accept one half and send back the other.

## 11. What the review could and couldn't check

**Checked:** the full diff of PR #103 and #104; matching before/after captures on all maps, the HUD and the menus, rendered with the Mobile renderer in the cloud; loudness, length and likeness of the changed sounds; the CI history and logs.

**Not checked:** anything on the phone (frame rate, heat, controller feel, speaker), sound by ear, and long play sessions. Every cost in milliseconds above is a limit to test against, not a measurement.
