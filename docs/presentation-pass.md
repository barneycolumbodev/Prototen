# GRAFT lighting and presentation

[Market comparison](previews/polish/market.jpg) · [Harbour comparison](previews/polish/harbour.jpg) · [Hotel comparison](previews/polish/hotel.jpg) · [Menus](previews/polish/interface.jpg) · [19 seconds of Foley](previews/polish/foley.ogg)

The comparisons start at `5054b09`. Godot 4.7.2 rendered these views on Linux using the Mobile renderer with software Vulkan. The three men at the fish market use the same outfits and positions in both shots. Their distances are 9, 17 and 28 metres. The in-game `--line-up` capture option reproduces this view.

## Lighting and visibility

| Location | What to look for |
|---|---|
| Chinatown Docks | Detail beneath the market awning, warm pools around lamps and broken reflections on wet asphalt. From the boat, look across the water for a second row of buildings and rippled reflections. |
| Golden Dragon Hotel | The shaded corridor wall retains its pattern. Framed ink landscapes and brass interrupt the long runs of wallpaper. Compare the burgundy and jade wings, then check the lift doors and the Dragon Bar. |
| Red Teak | The canopy moves in gusts. The cookfire burns below the hanging pot. Moving between a clearing and a roof should give the weapon time to adapt to the shade. |
| Range 7 and Boot camp | Sunlight warms the exposed concrete while open shade keeps a cooler tint. Check targets against both surfaces. |

Baked surfaces get the most extra illumination where their existing light is weakest. Moving actors get a separate key and a cool rim that widens at distance, fades on death and respects concealment. Ground contact shadows use the last movement step's floor normal. The maps share a single batch for those contacts. Lamp halos use a separate batch with depth testing. These effects add no shadow-casting lights.

## Handling, movement and feedback

- Nineteen enemy clips changed. The walks share a footfall phase for diagonal motion. The stumble blends the weapon back into the guard pose. The attack dog faces its travel direction on release.
- All 17 firearms use calibrated hand positions and reload poses. Watch the support hand track the magazine, the MP5 charging handle and the MG42 feed cover. The Five-seveN has modeled rear hardware. The optics, metal, polymer and prosthetic surfaces share a consistent finish.
- Paired shots can show simultaneous flashes. A small crown of gas stays visible down the bore. Sparks and fragments follow their direction of flight, while smoke and dust face the camera.
- Menus, training prompts, the weapon wheel and the loadout studio share controller hints, focus colors and a condensed display typeface. The studio supports right-stick scrolling for long stat lists.
- Audio changes cover 98 revised effects and 29 additions. The sample moves from wheel and menu cues through footsteps, a slide and landing, two reloads, nine impact materials and four hit cues. It is an isolated listening mix. The gun reports, score and voices are unchanged. See [source credits](../CREDITS.md).

## Verification and limits

The presentation work retains weapon timings, recoil settings, damage rules and AI decisions. Animated bones also drive hit zones. The melee charge kept its original transition and the idle was corrected after repeated shot checks revealed a shift. A cleaver test places its dummy off the precise aiming ray to consistently exercise the torso sweep. Its assertions and the in-game targeting code are unchanged.

Script validation passed for 419 scripts. The focused integration run passed 50 tests across the maps, transitions, player weapons and ballistics, plus 24 tests for impacts and the Saiga. The slow-motion tests measure elapsed wall time and were checked without a fixed frame rate. Additional targeted runs covered the animation rigs, active hardware, equipment, menus, HUD and sound. UI checks included 1280 × 720 and 1604 × 720 layouts with simulated cutouts. Some headless runs reported objects remaining at shutdown, and some capture runs reported texture handles at shutdown.

The Android preview uses the arm64 release template with the project's development signature and the separate package ID `dev.barneycolumbo.graft.preview`. The regular app ID is unchanged. Device checks still include sustained frame time with a crowded wave, transitions after a long session, visibility at low screen brightness, controller feel and the mix on a phone speaker.

The signed preview passed APK v2 and v3 verification, 16 KB native library alignment and ZIP integrity checks across 4,749 entries. All 127 imported effects matched the source project cache. Android's resource inspector reported a spare themed-icon reference in the Godot template. The launcher uses the populated `res/mipmap-anydpi-v26/icon.xml`. Two of the offscreen Chinatown capture processes needed to be stopped after saving their screenshots. No physical-device run was available.
