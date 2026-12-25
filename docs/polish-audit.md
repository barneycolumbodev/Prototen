# GRAFT polish audit

The shared training yard was the largest visible quality gap. The weapon wheel was the largest avoidable memory cost we measured. Both matter in a player's first session. This pass also covers first-person models, bullet feedback, sound, controls and Android packaging.

**Scope.** The comparison starts at `69a9009` on Godot 4.7.2. The target is the 4 GB Moto G 5G (2025) at 1604 × 720. The measurements here come from Linux, with software Vulkan for Mobile renderer captures. Sustained frame rate, phone thermals and native Android behavior still need a device run.

**Combat boundary.** Damage, ballistics, recoil, shot timing, spread, enemy decisions, weapon capacity and hit reactions retain their original tuning. The two weapon resource changes select audio banks. The nine Survival additions are descriptions. The training yard retains its collision geometry and ballistic materials. The impact changes read the hit the game already resolved.

[Range comparison](previews/polish/range.jpg) · [Weapon comparison](previews/polish/weapons.jpg) · [Impact sequence](previews/polish/impact.jpg) · [Pause screens](previews/polish/pause.jpg) · [Survival kit](previews/polish/kit.jpg) · [Listen to seven weapons](previews/polish/reports.ogg)

## Performance

| Finding | Change | Evidence |
|---|---|---|
| Browsing a gun without equipping it retained threaded loads. | Collect skipped requests and keep the latest preview. Count picked-up rigs against the existing three-rig limit. | Across 17 choices, outstanding requests fell from 27 to 0. Static memory dropped from 582.8 to 310.6 MiB at the final selection and 564.5 to 253.1 MiB after player removal. |
| Rebuilding a loadout left a GX-4 under the camera. | Release the previous rig and reuse compatible merged geometry while it is live. | After 12 rebuilds the camera had 125 descendants, down from 761. |
| Repeated enemy texture requests survived map changes. | Share in-flight work, collect unused results and clear references when leaving. | Checked repeated bomber requests, the pilot's shared textures and a transition with an unused enforcer. |
| Rigid mesh assembly repeatedly copied packed data. | Pack each material once. Keep animated skeletons and material overrides separate. | Median assembly times fell 56–75% across 13 models with matching surface data. |
| Ejected brass, hulls and heads submitted individually. | Batch the three materials. Preserve motion, timing and bounces. | In isolation, 24 brass cases plus 10 hulls went from 44 to 3 draws. Matching images and 600 simulated ticks. |
| Game speed skewed frame estimates. An interrupted benchmark could leave its cap active. | Measure elapsed time on a monotonic clock. Restore the cap and render scale after interruption. | Restored 40 fps and 80% scale in a map change. Results include p95 GPU time, draw counts, frame buckets and the slowest 1% of frames. |
| Dormant blood effects kept submitting geometry. | Stop drawing expired bursts and drops. Restart at the current game clock. | Exercised pool limits, time dilation, clearing, restart and Gore off. |
| Red Teak exported a normal array its daylight shader never samples. | Exclude the unused array from Android and keep the source for authoring. | Roughly 11.9 MB smaller package. Retained albedo, ORM, lightmaps and the separate water effect. |

See [performance measurements and reproduction steps](performance-pass.md). Static memory excludes GPU allocations. The timings above cover specific work and cannot predict Android FPS.

## Art and feedback

**Range 7 and Boot camp.** Replaced the grid and blank boxes with a weathered concrete yard, painted routes, numbered stations, marked cover, a control tower and service structures beyond the perimeter. The new 7,018-triangle shell uses one surface. The 27 rigid faces and supports of the penetration lane share a batch. Each layer and witness card still records its own hits. The expansion is scenery outside the playable boundary.

| Matched camera at 1280 × 720 | Draws before | Draws after |
|---|---:|---:|
| Spawn | 167 | 130 |
| Mezzanine | 183 | 129 |
| Penetration lane | 107 | 53 |
| Overview | 187 | 133 |
| Bench | 139 | 116 |
| Panel | 140 | 102 |
| Boot camp | 160 | 123 |

The richer scene costs geometry and texture memory. Spawn rose from 170,812 to 182,450 submitted primitives and reported graphics memory from 199 to 201 MiB. All seven sampled views now fit the provisional 150-draw target. A Survival fight is a separate measurement.

**M14/P.** The rear aperture and adjustment hardware are close to the camera. They now have depth, marked dials and a clear sight picture. The ventilated handguard, magazine, receiver and suppressor also gained detail. The mesh went from 7,324 to 14,944 triangles with one atlas and four surfaces. The original part transforms remain intact.

**KB-1, Chinese cleaver and fire axe.** Added worn edges, surface grain, stamps and roughness variation. Material counts fell from 10 to 9, 13 to 11 and 14 to 11 respectively. The three finishes add about 1.17 MiB of ETC2 textures. The hand pivots and blade surfaces used by blood effects remain in place.

**Bullet impacts.** A broad 150 ms entry spray and a narrower exit spray separate into falling beads. Only a penetrating round gets an exit. The shader follows the shot in world space and runs on game time. One 24-instance batch handles the bursts. Existing drop counts and collision checks stay bounded. The marker gives a short energy-dependent pulse, uses square corners on armor and keeps the strongest result when pellets or pass-throughs generate several hits. The marker works with Gore off. The [six frames](previews/polish/impact.jpg) are a side camera on the same M14/P shot in slow motion.

## Audio and recording gaps

[17-second listening strip](previews/polish/reports.ogg) in order of playback. Start at low volume. The strip demonstrates the edited effects, independent of the in-game acoustics.

| Start | Weapon | Recording and caveat |
|---|---|---|
| 0 s | MP5/SD-L | MP5A3 on a film set, firing blanks. Suppression added in the mix. |
| 2 s | Uzi | Uploader identifies an Uzi burst. Ammunition unspecified. Enemy and pickup use matching edits. The old Type 85 gameplay data stays intact. |
| 4 s | MP40 | U.S. Army film from 1944. The soundtrack has limited high frequencies. |
| 6 s | MG42/A | A layered MG42 recording. The in-game 7.62 conversion is unconfirmed. |
| 8 s | Saiga-12K | Recorded 00 buck. Alternate loads reuse that report. |
| 10 s | SPAS-12 | Recorded SPAS-12 report. The separate pump comes from a Remington 870. |
| 13 s | Model 629 | Recorded .44 Magnum. The model is unidentified. |

The Five-seveN slide now comes from a Five-seveN recording. The firing sound still uses a suppressed P226. The snatched Type 56, Uzi and Ithaca 37 have dedicated decays, and the Ithaca no longer plays a second pump over the animation. Player and positional shot pools skip adjacent duplicate takes when possible. The mounted gun uses the same selector. Effects volume covers both direct and filtered sounds independently from speech and music.

**Eight muzzle reports still use a substitute.** A verified recording with redistribution rights is needed for each. The [recording inventory](design.md#414-gun-sounds-from-real-recordings-owner-2026-11-27) and [credits](../CREDITS.md) describe the source and edits. The recording labeled Five-seveN by mnslugger20 is a recreation and was excluded.

| In game | Current substitute |
|---|---|
| FN Five-seveN | Suppressed SIG P226 plus the genuine slide |
| Suppressed M14/P | Tikka T3 in .30-06 with suppressor processing |
| Glock 22 | Walther PPQ and Glock 19X in 9 mm |
| Steyr AUG | 5.56 mm AR-15 |
| Henry-pattern Governor | Marlin 336 plus Mosin-Nagant |
| M32A1 | Other 40 mm launchers |
| Type 56 | AK-47 |
| Mossberg 500 (the Ithaca 37 until 2026-12-25) | Benelli Nova and Mossberg; the pump is two real Mossbergs |

The 53 affected PCM files regenerate byte for byte at 44.1 kHz. All have signal and no sample clipping. The affected set is 3,929,170 bytes, down from 7,049,804 bytes. Pause → Sound credits offers nine playable entries with links and edit notes. Sources for the CC BY material include [Lubini](https://freesound.org/people/Lubini/sounds/338242/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and [dcsimon](https://freesound.org/people/dcsimon/sounds/139979/) under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The listening strip sequences the edited reports and their decays.

## Controls and player experience

| Player problem | Change and check |
|---|---|
| The first screen could show diagnostics or leave a phone player unsure how to start. | The overlay defaults off on fresh profiles. Existing preferences are preserved. The title indicates when a pad is needed. |
| Settings required cycling forward through a long list. | Start opens tabs. LB/RB switches pages. Left and right adjust values. The menu explains restart requirements and shows the active values. |
| Returning to the title or quitting could lose a session. | The confirmation starts on Cancel and restores focus when dismissed. |
| Losing the controller or switching apps could leave the player exposed. | Active mobile sessions pause and wait for explicit resume. An existing terminal, pause or end card retains control. |
| A camera cutout could hide health, ammo and reload timing. | Simulated 91 px left and 85 px right insets at 1604 × 720, with vertical margins. The readouts moved and the reticle kept the full viewport. |
| Missing and overlapping Survival kit explanations made choices hard to compare. | Added nine active descriptions and improved layout. A 63-case sweep at 1280 × 720 kept the lowest line at or above y=696. |
| The themed Android icon used the engine mascot. | Added foreground, background and monochrome layers of the GRAFT mark. Inspected the exported Android resources. |

## Remaining work by priority

**Verification.** Godot validated 385 scripts. All 251 targeted tests across 32 files passed with 3,593 assertions. GUT logged deprecated frame waits and one remaining ObjectDB instance at exit. The arm64 preview passed ZIP integrity checks on all 4,348 entries, 16 KB native library alignment checks and APK v2/v3 signature verification. The 53 changed recordings match the imported project files.

**Preview install.** The app is called GRAFT Preview and has a separate package ID, `dev.barneycolumbo.graft.preview`. It starts with a clean profile and can coexist with the regular build. The main project's package ID is unchanged. Android's resource inspector warns about a spare themed icon reference in the export template. The launcher points to the populated icon XML, which includes the new monochrome layer.

### Before public distribution

- **Recording authenticity and rights.** Replace the eight substitutes and verify the .44 model, live MP5 / suppressor, MG42 variant and Uzi source. Resolve the Uzi mirror's conflicting 522544 and 522545 links against the original. Keep the license and an unedited reference with each replacement. Check mono playback, headphones and speaker distortion in sustained fire.
- **Sustained performance.** On the Moto, repeat the same route at 100%, 80% and 70% fixed scale. Compare p95 GPU time to frame time, then test adaptive resolution. Run a dense wave with automatic fire, weapon changes and visible effects for 20 minutes. Check 16.7, 25 and 33.3 ms pacing for the 60, 40 and 30 fps caps, 1% lows and the 1.2 GB memory budget. Record any thermal drop.
- **Install and interruption.** Test an arm64 clean install, the normal update path with existing saves, Bluetooth reconnect, background and return, both landscape orientations and a real cutout. Confirm the session stays paused, focus returns correctly and no action fires on resume. Use a private distribution key for publication. The preview uses the project's development key.
- **Automation.** Run the full CI suite before merging. Investigate the GUT shutdown warnings about remaining ObjectDB instances and migrate deprecated frame waits. Measure actual node and memory counts across repeated maps before attributing shutdown warnings to gameplay.

### Next quality pass

- **Lighting and foliage.** Check batched brass crossing two local lights at the docks. Compare a dense Red Teak canopy to open ground with similar triangle counts to isolate foliage overdraw. Review repeated hotel hallway landmarks, bright lamps and the contrast between Chinatown interiors and the street at the lowest render scale.
- **Model consistency.** Compare the dropped and held blades at pickup distance. Carry the new wear and stamps into third-person meshes where readable. Review the shared glove palms and first-person augment transitions in slow motion.
- **Voice coverage.** The six enemy voice folders contain 330 of 708 possible voice and line pairs. The 18 Handler situations have 24 written variants and only radio effects on disk. Prioritize key boss and wave warnings, keep subtitles and verify the fallback for every missing clip. Distinct boss casting may need fewer than six takes per line.
- **Accessibility.** Try alternate controller glyphs and remapping, scalable callouts, and a non-color distinction between kills and headshots. Verify every screen at both supported aspect ratios with the longest labels, large text and no audio.
- **Downloads.** Measure first install, update size and map loading on a low-storage phone. Profile the large character scenes and texture arrays before lowering their resolution. Verify adaptive and monochrome icon masks on a real launcher.
