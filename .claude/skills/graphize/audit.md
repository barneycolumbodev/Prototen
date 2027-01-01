# Weapon audit

The owner called out the revolver on 2026-12-28. The review covered 26 held weapons in Forward Mobile, including the snatched ones, with the original [December 24 lineup](../../../docs/previews/weapon_lineup_2026-12-24.jpg) for context. The links in each row compare the two finishes in the same light.

**What to check next time.** Look over the back and top and check what each part reflects. Cycles blends adjacent material IDs even with EXTEND. Bake positions and IDs with zero margin, then pad the finished maps by nearest neighbour. This keeps light and wood off steel.

| Order | Weapon | Verdict | Finding or change | Character |
|---|---|---|---|---|
| 4 | [Model 629](../../../docs/previews/magnum44_graphized.jpg) `magnum44` | **Done** | Rolled the frame into the recoil shield and fitted a wide target hammer. Restored contrast on the polished cylinder in daylight. Seated the screws, latch and medallions. | Case-kept stainless and dark, oiled walnut. 0.15 |
| 5 | [MP40](../../../docs/previews/mp40_graphized.jpg) `mp40` | **Done** | Opened the cocking slot, shaped the rear cap, set the maker’s stamp into its crown and replaced the fuzzy red finish. | Fresh wartime bluing and wood-filled brown Bakelite. 0.10 |
| 6 | [MG42/A](../../../docs/previews/mg42_graphized.jpg) `mg42` | **Done** | Shaped the pressed cover and buffer plate, marked the welds and gave the box a stiffening bead. Repaired the enemy mesh and texture channels. | Oiled sheet steel, dark phenolic and worn olive paint. 0.45 |
| 7 | [Fire axe](../../../docs/previews/fire_axe_fp_graphized.jpg) `fire_axe_fp` | **Done** | Wrapped the cheek, spine, heel and haft in one finish. Removed the yellow bands and emblem. | Red enamel, bare steel and hickory. 0.60 |
| 9 | [M32A1](../../../docs/previews/m32_graphized.jpg) `m32` | **Done** | Separated the hardcoat, steel, rubber and paint. Repaired the player mesh and the asymmetric enemy model. | Anodised, matte, issued. 0.3 |
| 10 | [Bolter](../../../docs/previews/bolter_graphized.jpg) `bolter` | **Done** | Cleaned up the window, gave the cap a knurled rim and seated the pins and twin anchors in the rear plate. | Cast body, clean inset window and machined edges. |
| 11 | [Five-seveN SR](../../../docs/previews/pistol_57_graphized.jpg) `pistol_57` | **Done** | Set the micro reflex into the slide. Gave the ceramic suppressor turned grooves, cleaned up the trigger guard and separated the polymer and metal finishes. | Olive polymer, satin black can and green triangle. |
| – | AUG, Glock 22, M14/P | **Leave** | The silhouettes and current finishes hold up in the lineup. | |
| – | Fenrir, Kestrel, SPAS-12 | **Import** | Restored mipmaps on both rifles and marked the shotgun’s surface relief as a normal map. | Preserve the authored finishes. |
| – | [Cleaver](../../../docs/previews/cleaver_fp_graphized.jpg) `cleaver_fp` | **Done** | Unwrapped the spine and handle ends. Set the gold stamp into the hammered face and polished the cutting edge. | Black scale, bright regrind and turned hardwood. 0.45 |
| – | [KB-1](../../../docs/previews/knife_fp_graphized.jpg) `knife_fp` | **Done** | Gave the spine, jimping and end faces texture space. Kept the black finish and bright cutting edge. | Black phosphate and moulded rubber. 0.25 |
| – | [Lance](../../../docs/previews/rail_carbine_graphized.jpg) `rail_carbine` | **Done** | Replaced the tube, clamps and separate reticle mesh with a reflex built into the receiver. Kept the heat tint and the red point. | Swept guards, copper power runs and an open top. |
| – | [MP5/SD-L](../../../docs/previews/mp5_graphized.jpg) `mp5` | **Done** | Separated the enamel, phosphated hardware and suppressor finish. Set four screws into the optic and marked the sight drum. | Dark stamped steel, clean coated glass and fine turning lines. |
| – | [Governor](../../../docs/previews/governor_graphized.jpg) `governor` | **Done** | Polished the bluing lengthwise and gave the barrel a turned finish. Cut the hammer grooves, slotted the plugs and sealed the stock cut. | Dark bluing over steel, oiled bolt and stippled black polymer. |
| – | [K-40 Splinter](../../../docs/previews/splinter_graphized.jpg) `splinter` | **Done** | Rebuilt the toy parts as real ones (the owner asked by name, 2027-01-01): laminated stacks, screw-terminal capacitors, a bolted bus bar, a sawn heat sink, a folded magazine. Gone: shark fins, slashed windows, camouflage plate, orange plastic. | Blackened plate and bare milled steel, oiled every night. 0.30 |
| – | Flamethrower, Ironstave | **Leave** | The painted tanks, bow limbs and hardware already read as different materials | |
| – | Hati, Slagger, Uzi and Type 56 (the snatched and the enemy's), Mossberg 500 `mossberg500` (the player's since 2026-12-25) | **Done** | Redone 2026-12-21 (the owner), 2026-12-24 and 2026-12-25 | |
| – | Saiga-12K `saiga12k` (the Bruiser's and the snatched one since 2026-12-25) | **Done** | Rebuilt 2026-12-25 with modern kit (the owner asked by name) | A duty gun, cleaned but not babied. 0.34 |

**Learned on the Splinter (2027-01-01).**
- An invented gun gets real by swapping each part for the catalogue part that does its job. Then the printing, the torque paint and the clamps come with it for nothing.
- A chip scan at high contrast on dark plate turns into camouflage once it's compressed. Put the scan in the roughness and barely move the colour.
- Look for big hidden faces in the atlas before you judge sharpness: `gunkit.cull()` on LOW, and a small `closeup` factor for what stands behind something.
- A fully metallic flat part shows nothing but sky: navy blue in daylight. Dull the body (metal 0.5, rough) and keep the mirror for the ground edge (`round_blades`). glTF turns a UV's V over, so check which end is lit.
- Look at the gun nearly empty, down the sights (`--demo=...:aim_low`): the follower fills the middle of the picture.
- `bake_finished(..., shape_py=__file__)` keeps the baked maps while the build script is unchanged.

**Learned on the Saiga (2026-12-25).**
- `VIEWS=right tools/gun_lineup.sh ...` shows the port side, and `HIDE=optic` leaves off a part the game hides.
- A long chain of boolean cuts (19 rail slots) fails now and then and leaves a slab sticking out. Build a rail tooth by tooth, and check each part's reach after its cuts (`checked()` in the Saiga's `build.py`).
- Noise finer than a texel turns into squares once the texture is compressed. On a small part keep it above about 4 mm.
- A real surface isn't the whole job. A big gun also has to *move* like one: hold it closer, let a bright part run with the bolt, throw the case where the player sees it, jolt the view at both ends of the stroke (`slide_slam`, `slam_*`, `eject_at_rear`). See design §4.3, "The bulk".
