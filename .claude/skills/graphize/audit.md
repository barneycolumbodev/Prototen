# Weapon audit

Update a gun's row when you graphize it. The verdicts are Claude's, from `tools/gun_lineup.sh` pictures on 2026-12-24 ([all of them](../../../docs/previews/weapon_lineup_2026-12-24.jpg)); the owner has only named the Slagger. Look again before acting on one.

**Shared cause.** Most guns show the same faint scratches on every material because of the runtime layer (skill, step 4). With it off, the AUG, MP5 and MG42 look cleaner and more real at once, then a little too smooth: they need their own surface in its place.

| Order | Weapon | Verdict | What gives it away | Character to aim for |
|---|---|---|---|---|
| 4 | .44 Magnum `magnum44` | **Finish** | The wood is corrugated orange stripes; the stainless looks like zinc sheet | The showpiece: brushed stainless, dark figured wood, spotless. 0.15 |
| 5 | MP40 `mp40` | **Finish** | The bakelite is mottled red velvet | Deep wartime bluing, near-black brown bakelite. 0.35 |
| 6 | MG42 `mg42` | **Finish** | A brick-red grip; the sheet steel has no pressing or weld marks | Dark, oily, stamped. 0.45 |
| 7 | Fire axe, snatched `fire_axe_fp` | **Finish** | Red with yellow stripes and an emblem | Chipped enamel over forged steel, no graphics. 0.6 |
| 8 | Ithaca 37, snatched `ithaca37_fp` | **Finish**, a few parts | A bare box of a receiver: no port, pins or engraving | Plain old bluing. 0.4 |
| 9 | M32 `m32` | **Finish** | The cylinder's brushing looks like wood grain; brown plastic | Anodised, matte, issued. 0.3 |
| 10 | Bolter `bolter` | **Finish** (it may be cut) | Even grey mottling everywhere; scratches across the black window | Heavy cast steel. 0.4 |
| 11 | Five-seveN `pistol_57` | **Finish**, small | The suppressor looks like concrete | Clean, professional. 0.2 |
| – | AUG, MP5, Glock 22, SPAS-12, Governor, M14/P, Fenrir, Kestrel | **Leave**, or a light finish | Right shapes; only the shared layer. The Governor's receiver is nearly black: bluing should catch the light | |
| – | Flamethrower, Ironstave, knife, cleaver | **Leave** | | |
| – | RC-6 Lance, Hati, Slagger, Uzi and Type 56 (the snatched and the enemy's) | **Done** | Redone 2026-12-21 (the owner) and 2026-12-24 | |
| – | Saiga-12K `saiga12k` | **Done** | Rebuilt 2026-12-25 with modern kit (the owner asked by name) | A duty gun, cleaned but not babied. 0.34 |

**Learned on the Saiga (2026-12-25).**
- `VIEWS=right tools/gun_lineup.sh ...` shows the port side, and `HIDE=optic` leaves off a part the game hides.
- A long chain of boolean cuts (19 rail slots) fails now and then and leaves a slab sticking out. Build a rail tooth by tooth, and check each part's reach after its cuts (`checked()` in the Saiga's `build.py`).
- Noise finer than a texel turns into squares once the texture is compressed. On a small part keep it above about 4 mm.
- A real surface isn't the whole job. A big gun also has to *move* like one: hold it closer, let a bright part run with the bolt, throw the case where the player sees it, jolt the view at both ends of the stroke (`slide_slam`, `slam_*`, `eject_at_rear`). See design §4.3, "The bulk".
