---
name: graphize
description: Use when the owner says "graphize" (a weapon, several, or all), or says a gun looks cartoony, plastic, flat or like a toy. Judges the weapons in the phone's renderer, then gives the ones that fail real shapes and photographic materials (steel, polymer, wood, paint from CC0 scans) without making them all battered, and without breaking hands, sights or moving parts.
---

# Graphize a weapon

To graphize a weapon is to make it look **photographed**: a real object, made of real materials, in the light of the scene. It's the owner's word (2026-12-24), after the SCAR-UH Hati was rebuilt from "it looks like a toy gun" into something real:

> "I don't want every weapon to look all worn up and beat up and specced out and like harshly utilitarian. I just want them to look photographically like real and textured with genuine materials and not look like something cartoonish."

So copy the Hati's **method**, never its look. A cared-for revolver, a new polymer rifle and a home-made plasma pistol should all look real and all look different.

- `graphize <weapon>`: do that weapon.
- `graphize` alone: audit all of them (step 1), send the owner the sheet and your verdicts, then start on the worst. One weapon at a time, each finished and committed before the next. The owner thinks most guns are fine: expect to change a few.

**Leave alone unless asked by name:** the RC-6 Lance (`rail_carbine`; the owner redid it himself) and the Hati. Never change how a gun handles, its stats or its sounds here: this is only what it looks like.

Read the `blender-assets` skill as well. Notes from the last audit: [`audit.md`](audit.md). They age, so look for yourself first.

## 1. Look, in the right renderer

```
tools/gun_lineup.sh <scratch>/before                      # every gun the player holds: side, eye, close + sheets (about 3 min; run it in the background)
tools/gun_lineup.sh <scratch>/before slagger magnum44     # or some (under a minute)
SHOT_TIMEOUT=170 CAPTURE_ARGS="--capture-weapon=SL-9_Slagger --capture-only=active" tools/screenshot.sh res://src/levels/test_room.tscn <scratch>/ingame
```

The second command takes the gun's `display_name` from `data/weapons/<gun>.tres`, `_` for spaces, and shows it in the hands (about 80 s, in the background). Do both: a gun can pass on the stage and still look like a water pistol in daylight. The snatched guns and axe are in `assets/weapons/snatched/*_fp.gltf`; give the lineup the path. In the hands: `--capture-weapon=type56` (their ids: `smg`, `type56`, `pump`, `magnum44`, `m32`). Sight panes in pink or orange in the lineup are placeholders the game replaces.

Both need the Mobile renderer: the log must say `Forward Mobile`. If `mesa-vulkan-drivers` is missing, Godot falls back to another renderer without a word and every brightness you pick will be wrong (`apt-get update && apt-get install -y mesa-vulkan-drivers`).

**What the player sees is the back end and the top**, small, at 720p. Spend shape and texture there first; the far side of the muzzle comes last.

### The verdict

Put each gun in one of three groups, and say why in a line, from the pictures:

| Verdict | When |
|---|---|
| **Leave** | It reads as a real object at a glance. Small flaws don't matter. |
| **Finish** | The shape is right, the surface is wrong: one flat colour, one even sheen, the same texture on every material, wood like stripes, steel like cloth. |
| **Rebuild** | The shape itself is a toy: slabs and boxes, parts stuck on, evenly spaced slots, fat round edges, nothing that explains how it's made or held together. **A new finish can't save it.** This was tried on the Slagger: real paint and copper on the old shape was still a toy. |

Signs of a toy, worst first: a big empty slab facing the player; a loud pure colour; parts that float or have no fixings; the same bevel on every edge; rows of identical slots or stripes; bright outlines on every edge; lettering that's too big; emblems.

## 2. Collect the real thing

Find photos before touching a script (WebSearch, then the maker's site, Wikimedia Commons or auction houses; auction photos are the best for how finishes really age). At least one full side view, one of the rear or top, one close-up of each main material. Read them. Write down in the build script's header what you learned: dimensions, how the parts are joined, what each is made of.

- A real gun: the one the script is already traced from. Keep its trace.
- An invented gun: find the real objects it would be made from and copy *those*. For the Slagger, which the owner described as "a hybrid of a pistol frame and some kind of industrial welder": plasma cutter torches, portable welder cases, contactor coils, crimped cable lugs. Every part must have a job, a fixing and a seam.
- Photos stay out of the repository. Nothing is copied from another game.

Then write a **character sheet** of four lines, at the top of `finish.py`: who owned it, how it's kept, what each part is made of, and its `CONDITION`:

| CONDITION | Means |
|---|---|
| 0.1 | Out of the box. Real only through material and light. |
| 0.3 | Owned and looked after: sheen on the grip, a little bright metal at the holster edges. The default. |
| 0.5 | Carried on duty. |
| 0.8 | A hard life. The Hati is here, and it should stay nearly alone. |

Neighbours on the weapon wheel shouldn't share a character.

## 3. Rebuild the shape (only for "Rebuild")

Work in `raw_assets/weapons/<gun>/build.py`, never on the exported file. `--preview` without `--out` renders without baking.

- **Fixed points:** the grip and where both hands go, the bore axis and origin, the sight line, the muzzle, the magazine's path, every part's name and pivot (`PART_IDS`). The arms, animations and `data/weapons/<gun>.tres` depend on them. Rebuild around them.
- Rebuilding from a side photo: `raw_assets/_lib/gunkit.py` works in the photo's pixels and makes the player's and the enemy's version from one script (the Uzi is the example). Two skins less than 3 mm apart bake as worn edges: cut away what lies under a lid or a plate.
- Real sizes: 21 mm rail with 5.35 mm slots every 10 mm; sheet steel 1 to 1.5 mm; screws M3 to M6; edges broken 0.3 to 0.8 mm. Different processes give different edges: stamped is rounded, milled is crisp, moulded has a draft and a parting line.
- Break up slabs with what would really be there: a lid with its screws, a folded seam, a weld bead, a vent that lets something out. Not with panels, chevrons or slashes.
- Vary spacing where a person would have. Nothing decorative.
- Keep the triangles inside the gun's budget in `tests/unit/test_weapon_assets.gd` (under about 15k).

Check the fit after every export:

```
python3 tools/gun_parts.py <gun>        # parts, pivots, boxes and triangles against the last commit
```

It exits 1 when something moved. A moved outer edge may be the point of the rebuild; a moved pivot, a lost part or a renamed material is a bug.

## 4. Give it a real surface

Each gun gets its own `finish.py`, run over maps that bake once. Changing the look then takes a minute, not a rebuild.

1. Copy [`finish_template.py`](finish_template.py) to `raw_assets/weapons/<gun>/finish.py`. Set `GUN`, `CONDITION`, `MATERIALS` (the names in the gun's `build.py`; the script prints any you missed) and `touch`. If the game lights parts of the gun, carry their emission over in `glow`.
2. In `build.py`, swap the bake call. It returns the same thing, so the rest stays:

   ```python
   # was: tex = bakeutil.bake_textures(high, low, MATERIALS, args.tex, tex_dir, "<gun>", cage=..., ray=..., ...)
   tex = bakeutil.bake_finished(high, low, MATERIALS, args.tex, tex_dir, "<gun>", os.path.join(HERE, "finish.py"),
                                args.maps, spread=EXPLODE.values(), cage=..., ray=...)
   ```

   Add a `--maps` argument (a scratch folder; maps are never committed). Keep the old `cage` and `ray`. Leave `spread` out if the script has no `EXPLODE`. Remove code that resizes `tex["emission"]` afterwards.
3. Bake once (30 s for the Slagger at 2048; several minutes at 4096, in the background), then loop: `python3 raw_assets/weapons/<gun>/finish.py --maps <scratch>/maps --out assets/weapons/<gun>/textures`, `godot --headless --import`, `tools/gun_lineup.sh`. `--fast` halves the size for a quick look.
4. **Turn down the shared scratch layer.** At runtime `src/body/equipment_finish.gd` lays one tiled pattern of scratches over every gun, on steel, rubber and wood alike. It's a main reason they look alike and unreal. A graphized gun has its own surface: add it to `PAINTED` there with about 0.12. Try values first with `WEAR=0.12 tools/gun_lineup.sh ...`. Don't change the shader's default: guns without their own finish still need it.

### What makes a surface look photographed

In order of how much it matters:

1. **Sheen that varies.** Real surfaces differ in roughness much more than in colour. If only one map gets attention, make it this one.
2. **Materials that differ from each other.** Steel, polymer, wood and rubber must be told apart with the colours removed.
3. **Relief from how it was made:** pebbled polymer, blasted phosphate, drawn steel, orange peel in paint.
4. **Believable values** (linear, before light):

| Material | Colour | Roughness | Metal | Remember |
|---|---|---|---|---|
| Blued steel | .04 .045 .055 | .22–.35 | 1 | Deep and glossy; thins to silver at the muzzle and holster edges |
| Phosphate (parkerized) | .055 .058 .055 | .50–.60 | .65 | Drinks oil: darker and smoother where handled |
| Hard anodised aluminium | .025 .025 .026 | .42–.50 | .55 | Chips small and bright, only at corners |
| Stainless | .55 .54 .52 | .25–.40 | 1 | Brushing has a direction and it follows the part |
| Bare steel | .33 .32 .31 | .30–.40 | 1 | |
| Moulded polymer | .018–.03 | .50–.65 | 0 | Never wears to bright; it goes shiny where it's held |
| Oiled walnut | a colour scan, about .10 .05 .025 | .35–.50 | 0 | One plank: grain follows the blank, with pores; never even stripes, never orange |
| Bakelite | .045 .016 .011 | .30–.40 | 0 | Dark brown-red with a faint swirl, not red |
| Brass | .60 .42 .18 | .25–.40 | 1 | Dulls brown away from where it rubs |
| Rubber | .015 | .80–.90 | 0 | |
| Industrial paint | keep the strongest channel under about .35 | .40–.60 | 0 | Real "safety yellow" outdoors is ochre with dirt in it |

5. **Dirt only where a cloth can't reach**, and wear only where something touches. No bright line round every edge: that's the cartoon.
6. **Small lettering**, engraved or stamped, at real size.

For wood, leather or a cast surface, fetch a CC0 scan: `https://ambientcg.com/api/v2/full_json?type=Material&q=Wood&limit=20&sort=popular` lists the names, `https://ambientcg.com/get?file=<id>_1K-JPG.zip` is the file. Crop and shrink it into `raw_assets/_lib/scans/` (under 700 KB each) and log it in `CREDITS.md`. `gun.scan(name, width, turn)` lays it on at a real size in metres; colour files come back in colour. Unzip into an empty folder of its own.

If two guns need the same recipe, move it into `raw_assets/_lib/fieldwear.py` instead of copying it.

## 5. Judge it honestly

Put before and after side by side (`eye`, `close` and the in-game shot) and look. Then answer, in writing, to yourself:

- Would it pass for a photo at phone size? What gives it away first? Fix that, and look again. Expect three to six rounds.
- Cover the colour: can you still name each material?
- Does it still have the character on its sheet, or has it become another Hati? If it looks beaten up and the sheet doesn't say so, lower `CONDITION`.
- Is it still the same gun to someone who has played with it?

Look at it aiming, too, and in a dark map: `--capture-ads`, or `res://src/levels/chinatown/chinatown.tscn` in the command above.

## 6. Everything that hangs on the model

- [ ] `tools/gun_parts.py <gun>` is clean, or each line is explained and `data/weapons/<gun>.tres` (`ads_eye`, `muzzle_point`) and `OCULARS` in `equipment_finish.gd` follow it.
- [ ] Keep the textures' names and `.import` files (compressed, mipmaps, 2048 limit; `test_weapon_assets` checks). A nearly black gun needs `compress/high_quality=true` on its base colour, or it shows blocks.
- [ ] New outline: wheel icon, `tools/blender.sh raw_assets/ui/weapon_icons/build.py --out assets/ui/weapon_icons --only <gun>`.
- [ ] `m32`, `magnum44`, `m14p` and `glock22` are also what enemies carry: rebuild those with `raw_assets/weapons/triad_arms/build.py --only m32|magnum44|m14|glock` (its header has the full command). The snatched Ithaca comes from the same script with `--fp`; the Uzi and the Type 56 (both versions of each) from `raw_assets/weapons/uzi/build.py` and `raw_assets/weapons/type56/build.py`; the axe and cleaver from `raw_assets/weapons/snatched/build_melee_fp.py`.
- [ ] Tests, only what's touched: `tools/check.sh -gselect=test_weapon_assets.gd`, the gun's own test, `test_weapon_wheel.gd`, and `test_operative_pose.gd` if the grip changed.
- [ ] Before/after picture in `docs/previews/`, a line in the gun's section of `docs/design.md`, an entry in `docs/playtest-log.md`, `CREDITS.md` for new scans, and the gun's row in `audit.md`.
- [ ] Send the owner the before/after. They're on a phone: one picture, a sentence on what changed, no jargon.
- [ ] Commit and push that weapon, check CI, then start the next.

Paid tools (Tripo, Meshy) aren't needed. If you think one is, ask first.
