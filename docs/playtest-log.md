# Playtest log

One entry per milestone build (CLAUDE.md §12): the APK tested, what was tried, what felt right or wrong, and numbers measured on the phone.

<!-- Template
## M? — YYYY-MM-DD — build <commit>
- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:
-->

## M0 — 2026-11-01 — first build (waiting for the owner)

What's in the APK:
- Test room: two levels (mezzanine + ramp), cover crates, 1.0/1.5/2.0 m ledges, a wall-run wall, a doorway. Greybox grid shows scale.
- Controller movement: walk, sprint (click L3; ends when you stop pushing forward), crouch (hold B), jump (A). Look on the right stick with a radial deadzone, response curve and turn acceleration when you hold full tilt.
- Debug overlay (top left) and pause menu (Menu button).

Please try, then send a screenshot of the overlay:
1. Walk around for a minute. Is the look speed too fast/slow? Try the three look curves (pause → Look curve).
2. Pause → Run benchmark. Don't touch the controller for 20 s.
3. Pause → Renderer → Compatibility. Close the app fully, open it, run the benchmark again.
4. Screenshot the overlay: it shows both benchmark results side by side.
5. Leave it running 20 minutes; note if it gets hot or the FPS drops.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## M1a — 2026-11-01 — core gunplay (waiting for the owner)

What's in the APK:
- Suppressed Five-seveN: 20+1, semi-auto with a trigger buffer. **Hold LT** to aim down the sights, **RT** to fire, **X** reload (tactical keeps the chambered round; empty is longer and releases the slide), **Y** or a trigger pull cancels a reload. Firing out of a sprint drops the sprint first.
- Rounds are real projectiles from your eye: drop, drag, travel time, penetration by material and energy, ricochets off steel at shallow angles.
- Recoil is moderate: the view kicks ~1° and springs back; a little climb stays. Slide cycles, shells fly, flash/light/smoke, layered suppressed shot with a room tail, hit/headshot/kill confirms, hit-stop on headshots and kills, rumble.
- Range in the test room: steel poppers (one on the mezzanine at 25 m), four 13-zone dummies (readout shows zone, damage, THROUGH), a penetration lane (drywall, plywood, car door, pine timber, concrete block, AR500) with witness cards and counters, a drywall wall and a plank fence that shoot apart, cans/bottles/crates.
- Pause → **Gun tuning**: live sliders for recoil, springs, ADS, accuracy, ballistics, hit-stop and aim assist. Saved on the phone. **Copy values** puts them on the clipboard.

Please try:
1. Shoot the poppers from spawn, hip and aimed. Does aimed fire feel dead-on? Is recoil moderate enough?
2. Put a tight group into the drywall wall and the fence until they break open, then shoot the dummy behind through the hole.
3. Fire a few rounds through each lane panel and read the signs: which ones let rounds through?
4. Headshot a dummy: is the hit-stop too long, too short, or right?
5. Tactical reload, then cancel a reload by pulling the trigger. Empty the gun and do an empty reload.
6. Tune anything that feels off (pause → Gun tuning), then Copy values and paste them back to me.
7. Screenshot the overlay: the range line shows shots, hit %, headshot % and time between shots.

- Device / renderer / settings: Moto G 5G (2025), controller.
- Measured: —
- Notes from the owner: "Feels good." The way the gun is held looks wrong: the crosshair sits above it and looks weird. Gun tuning could be highlighted but not opened. Stick look is a bit too sensitive, hard to aim (first time playing a mobile FPS on a controller).
- Follow-ups: all three fixed in M1a.1 (see docs/m1-gunplay-plan.md, "Playtest 1").

## M1a.1 — 2026-11-01 — MG42 + playtest fixes (waiting for the owner)

Build: `dev-latest` from branch `claude/mg42-light-gun-gu416b` @ 3fad758, CI run #5 (manual run). 117 MB: the MG42's 4K textures ship in both ETC2 and ASTC. Throwaway signing key, so uninstall the old APK first.

What's new in the APK:
- **MG42/A**: press **Y** to switch between the pistol and the MG42. Chrome and black steel, 7.62×51, 1,200 rpm, 150-round belt, tracer every third round. You move slower with it out, hip fire sprays (the cone grows the longer you hold the trigger), aimed fire (hold LT) is tight. **X** reloads the belt: the feed cover opens, the box comes off and on, the cover slams shut.
- Pistol and MG42 sit lower right; the crosshair is clear of the gun and thinner.
- Pause menu: **A** presses, **B** goes back. Gun tuning opens and tunes the gun in your hands (switch with Y to tune the other one).
- Look is about 30 % slower. Pause → **Look speed** (press left/right on it) from 50 % to 150 %.

Update (same day): the pistol model was rebuilt to the MG42's standard, olive finish kept (`docs/previews/pistol_57_v2.png`). New APK on `dev-latest`.

Please try:
1. Pause → Look speed. Find a speed you like and tell me the number.
2. Switch to the MG42 (Y). Hold RT on the drywall wall and the plank fence. Do they come apart fast enough?
3. Hip fire vs aimed (hold LT) at the poppers. Is hip fire too loose, or not loose enough?
4. Walk and sprint with it out vs the pistol. Is the slowdown noticeable but fair?
5. Reload the MG42 (X). Does the cover/box animation read?
6. Watch the overlay FPS while firing long bursts. Does it hold 60?
7. Pause → Gun tuning with the MG42 out, tune anything, Copy values and send them back.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## M1a.2 — 2026-11-02 — Saiga-12K (waiting for the owner)

Build: `dev-latest` from branch `claude/saiga-12k-shotgun-r43ntd` @ d06aaba, CI run #8 (manual run). `graft-debug.apk`, 175 MB (the Saiga's 4K textures ship in both ETC2 and ASTC, like the MG42's). Not playtested yet.

What's new in the APK:
- **Saiga-12K**: **Y** now cycles pistol → MG42 → Saiga. Semi-auto 12-gauge, 10+1, milled black steel, curved magazine, vertical foregrip, folding stock.
- **Shell types on the D-pad**: right = next, left = previous: **00 Buck** (red tape on the magazine), **Slug** (green), **Dragon's Breath** (orange). The HUD shows `00 BUCK > SLUG` while it's coming. Tap twice quickly to skip one. The gun swaps the magazine and racks the old shell out (you'll see it fly).
- **Slugs mount the PSO-style 1x optic.** Hold LT to look through it: illuminated chevron, small holdover marks for 100/200/300 m, rangefinder curve lower left.
- **Dragon's Breath** throws a jet of burning embers about 50 m. Dummies catch fire and burn down, and the crates and wooden fence catch small fires.

Please try:
1. Buck at the dummies from 5 m, 15 m and 30 m. Does the pattern feel right? Too tight, too loose?
2. Switch to slugs (D-pad right) and shoot the steel plates through the optic. Does the scope view work for you, or would you rather keep the gun model visible?
3. Dragon's Breath at a dummy and at the wooden fence. Is the flame big enough? Does the burn feel good?
4. Swap loads mid-fight: tap D-pad, then pull the trigger before the new magazine is in (it should fire the old shell), and again after (it should fire the new one).
5. Recoil: buck vs slug vs Dragon's Breath. Too much, too little?
6. Watch the overlay FPS while firing Dragon's Breath at the fence. Does it hold 60?
7. Should the optic be on the gun for every load, or only with slugs as now?
- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## M1a.3 — 2026-11-02 — RC-6 "Lance" rail carbine

Build: `dev-latest` from branch `claude/rail-carbine-weapon-a4bxsa`, CI run #9 (manual run). This replaces the Saiga-12K build that was on `dev-latest` (branch `claude/saiga-12k-shotgun-r43ntd`, PR #3); the two branches haven't been merged together yet.

What's new in the APK:
- **RC-6 Lance**: press **Y** twice from the pistol (pistol → MG42 → rail carbine). A bullpup railgun: 7 g tungsten slug at 2,600 m/s (≈24 kJ). It goes through steel plate, walls and bodies; one torso hit kills; every shot leaves a blue-white trail.
- **Capacitor:** after each shot the gun recharges (rising whine, then a tone; the glow strips and the HUD bar fill). Fire fast and each shot has less energy (quieter, less kick); wait ¾ s for the full hit.
- **Heat:** spam RT and the rails overheat: three beeps, the top shroud lifts and steams, and it can't fire for 1.6 s. Reloading still works while it vents.
- **Aim (hold LT):** reflex sight with a ring reticle, 1.6× zoom.
- **Reload (X):** the top magazine slides back and off.
- Pause → Gun tuning with the rail carbine out has a **Railgun** section (charge time, power when fired early, heat, vent time, trail).

Please try:
1. Switch to the rail carbine and put a slug through the steel panel in the penetration lane, then through a dummy behind cover.
2. Tap fast vs pace your shots: can you feel and hear the difference in power? Is ¾ s to full charge right?
3. Spam until it overheats. Is the vent too punishing, or not enough?
4. Aim at the poppers: is the ring reticle clear? Is 1.6× too much zoom?
5. Look at the gun: P90 + Halo 4 railgun + Tau, does it read? Colours (light ceramic, graphite, cyan glow) OK?
6. Does it sound unique? Which part do you like least: the crack, the thwack, the charge whine, the tail?
7. Watch FPS while firing quickly (trails and impact effects are new).

Owner (2026-11-02): "The carbine looks good." Asked for a weapon wheel to carry both the shotgun and the rail carbine, a circle reticle for the shotgun (a dot with slugs), seaglass reticles that turn crimson over an enemy, and an M14-style battle rifle (see M1a.4).

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## M1a.4 — 2026-11-02 — Weapon wheel, reticles, M14/P (waiting for the owner)

Build: `dev-latest` from branch `claude/rail-carbine-weapon-a4bxsa` (manual CI run). The Saiga-12K branch is merged in, so this APK has all five guns.

What's new in the APK:
- **Weapon wheel:** hold **Y** — time slows, push the **right stick** toward a gun, let go of Y to draw it. A quick **tap of Y** swaps back to the gun you had before.
- **Five guns:** Five-seveN, MG42, Saiga-12K (D-pad left/right for buck / slug / Dragon's Breath), RC-6 rail carbine, and the new **M14/P**.
- **Reticles:** seaglass green-blue, **crimson** when you're looking at a dummy. The Saiga's reticle is a **circle** the size of its spread, a **dot** with slugs. The PSO scope and the rail carbine's red-dot ring change colour the same way.
- **M14/P:** black polymer M14 with a pistol grip, stubby foregrip and a suppressor. 7.62×51, semi-auto, 20+1, heavy kick. Aim (LT) through the rear aperture to the front post.

Please try:
1. Hold Y and pick each gun. Is the slow-down (30 %) right, or should the wheel not slow time at all? Is 0.2 s the right hold before it opens?
2. Tap Y to flick between two guns. Does it go where you expect?
3. Sweep the reticle across the dummies: does the crimson read instantly? Is seaglass easy to see on the bright range?
4. Saiga: buck circle vs slug dot. Does the circle size match where the pellets land?
5. M14/P: fire fast at the plates, aim through the aperture. Recoil too much or too little? Does it sound suppressed but still powerful?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## M1b + M1c — 2026-11-04 — Triad enemies, gore, ragdolls, AI, waves, movement (waiting for the owner)

Build: `dev-latest` from branch `claude/m1-gore-enemies-fkq87x` @ 339cd0c, CI run #11 (manual run, GUT 168/168). `graft-debug.apk`, 300 MB. Same five guns as M1a.4.

What's new in the APK:
- **Triad members on the range:** the four target spots hold triad members — Gunmen (black jackets, Type 56), an Enforcer (olive jacket, plate carrier, pump shotgun) and a Red Pole (burgundy jacket, SMG). They turn to face you and react to every hit, but on the range they never fire. A new one walks up 9 s after a kill; bodies stay.
- **Locational damage:** 17 zones. Head and neck kill; legs make them stumble, limp and crawl; a hit to the gun hand often knocks the gun away (and they may put their hands up); gut shots double them over; wounds that go through bleed.
- **Gore** (Pause → Gore: Off / Standard / **Maximum**, Maximum by default): wounds open on the body where each round went in and out, blood sprays out of exits onto the wall behind, mist on head shots, drips, pools under bodies. At Maximum, heavy hits take heads, forearms and shins off: the rail carbine does it in one shot, buck does it up close, and the MG42 chews limbs off.
- **Ragdolls:** they fall the way they were shot and freeze once they settle (at most three move at once).
- **Plates:** the Enforcer's chest plates stop pistol rounds and buck (you'll see sparks and an armour marker); go for the head or use the rail carbine.
- **Wave mode:** Pause → Wave mode: start. Waves come in from the edges of the room, take cover behind the crates, peek and fire bursts (only three shoot at you at once; the first rounds go wide). Near misses make them hide; casualties, gore and you getting close break them: they run, cower, fire blind over cover or surrender. Callouts show as subtitles. You have 200 health that comes back after 3 s out of fire; red arcs show where hits came from. Dying restarts at wave 1. Pause → Wave mode: stop brings the range back.
- **Movement:** B while sprinting **slides** (A out of it hops); jump at a wall while pushing forward to **wall-run** along it (A jumps off); A at a ledge (the three blocks on the west wall: 1, 1.5, 2 m) **mantles** onto it.

Please try:
1. Range: shoot a Gunman in the chest with the pistol, then the arm. Do the wounds read? Shoot one in the hand: does he drop the gun?
2. Rail carbine to a head, then to a forearm (Maximum gore). Too much? Not enough?
3. MG42 at a target's legs. Saiga buck at 3 m.
4. Enforcer: pistol to the chest (plate), then the head.
5. Wave mode: play three waves. Are they too accurate or too passive? Does cover-peeking read? Do the callouts help?
6. Slide into a crowd, wall-run along the free-standing wall on the west side, mantle the blocks.
7. Watch the overlay with 8–12 enemies and a few bodies: does it hold 60?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## M1d — 2026-11-04 — Chinatown docks map (waiting for the owner)

Build: `dev-latest` from branch `claude/chinatown-docks-map-d2ojwh` @ 2d6ebea, CI run #13 (manual run, GUT 176/176). `graft-debug.apk`, 356 MB. The game now starts on the new map; the old test range is still there under Pause → Map.

Rebuilt 2026-11-05: the 356 MB APK wouldn't install on the owner's phone ("problem parsing the package"). The file on GitHub verified fine, so the phone's copy was most likely incomplete. `dev-latest` is now branch `ccr-0ed172e0-34bgbk` @ b245573, CI run #15 (GUT 176/176), **222 MB**: the four 4K guns are capped to 2K on import (looks the same at 720p). Two flaky tests fixed on the way, one of them a real bug: an arriving enemy could be nudged into view at a doorway.

What's new in the APK:
- **Chinatown docks at night, in the rain.** A city block on the harbour: the quay with a moored fishing boat (you can board it over the gangplank), a pier, containers and a crane; the Pier 3 cold store; the fish market hall with stalls of fish on ice under red lamps; Harbour Street with lanterns strung overhead, neon and bilingual shop signs, a paifang gate at one end; the Sea View restaurant (walk in the front, through the kitchen and out the back); a narrow alley and the back alley behind the shops; a tenement gallery you can reach by the stairs on the quay side.
- **Enemies on a rolling clock:** 8 triad members at the start; whenever fewer than 4 are still fighting, 3 more arrive. They always come in somewhere you can't see (doorways, alley ends, the boat, the cold room, behind the containers), at least 14 m away, and they know roughly where you are. The HUD shows kills and how many are still hostile. Pause → Enemies turns them off and on.
- **Look and sound:** baked night lighting (every lamp, lantern, neon sign and lit window lights its surroundings), wet streets with puddles and ripples, rain that stops under roofs, steam from drains and kitchen vents, a lit skyline across the bay, light streaks on the water. Rain, harbour water, a ship's horn, neon hum, an extractor fan and a little radio in the restaurant.

Please try:
1. Walk the whole map once with enemies off (Pause → Enemies: off). Anything that looks wrong, broken, floating, too dark or too bright? Which spot do you like most?
2. Turn enemies on and play for ten minutes. Do they ever appear in front of you? Is 8 → "3 more under 4" the right pace?
3. Fight through the market (low cover), the restaurant (close range) and the street (long sight lines). Which works best, which worst?
4. Watch the overlay: FPS on the street looking down its length, in the market, and on the quay looking at the boat. Does it hold 60?
5. Does the rain feel right (too much, too little)? Are the streets wet enough?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## M1d playtest — 2026-11-05 — owner's notes on the Chinatown build

Owner (paraphrased from voice notes): tried the MG42, pistol and railgun earlier; this time the shotgun and the M14 too: "they're both great." Loves the PSO reticle on the slug Saiga: "a scoped slug thrower like that, wielded by an augmented operative... looks fucking awesome." Problems:
- **29 fps on the Chinatown map** (28–29 consistently); the range was buttery smooth, so the map is the cost. Don't reduce fidelity; optimise how the world is loaded and drawn for this phone. The environment has a PS2 / early-2000s PC vibe (black sky) next to detailed weapons; acceptable if it runs well, but polish and a cohesive style are welcome.
- Shooting kept playing **the range's metal clinking sound**.
- **No audio for enemies dying.**
- **Enemies look small** on the phone screen and **don't stand out** from the environment ("think Halo CE").
- **Movement doesn't feel smooth**; "it feels weird interacting with the world." The character should feel like a supremely dexterous super soldier.
- Start the **augmentation foundation**: the base player model (a black synth suit / carapace, like the suit Lex Luthor wears under the mech in Injustice); passives and actives change the look.
- First active: **time slowdown on LB**, press on / press off or until the points run out; the points refill over time like health. No holding.

## M1e / M2 start — 2026-11-05 — Playtest fixes, RX-9 time slowdown, the operative (waiting for the owner)

Build: `dev-latest` from branch `claude/chinatown-playtest-feedback-l1tyox` @ 5c79483, CI run #16 (manual run, GUT passed). `graft-debug.apk`, 225 MB. GUT 197/197 in the cloud.

What's new in the APK:
- **Faster Chinatown.** The sky no longer rebuilds its lighting every frame (and isn't black any more: a rain-cloud deck lit amber and violet by the city); the map is cut into small cells so the phone skips what's off-screen or behind buildings; the water, puddle and steam effects are much cheaper; bloom drops its most expensive pass. **Resolution: auto** (pause menu) lowers the 3D resolution only when the phone can't hold 60, and climbs back when it can.
- **Map cost test** (pause menu): stand still for ~40 s; it times the map with everything on and then with each effect off, and shows a table. **Please screenshot it** — those numbers tell me exactly what to cut or keep next.
- **Sounds:** the metal clink was ricochets playing the range's steel ping (concrete ricochets at shallow angles, so most misses on the street did it) and bollards/lamp posts using the range-target metal. Now: the surface's own impact plus a short ricochet whine; posts sound like heavy steel; brass casings are quieter. **Enemies die out loud:** screams, choking on neck/chest hits, a last breath on some head shots, groans when they bleed out or crawl.
- **Enemies:** 8 % bigger, lighter role colours, and a cool rim light that grows with distance so they outline against the dark.
- **Movement:** curbs, door sills and stair treads no longer stop you; the camera eases over them. **Full tilt forward sprints by itself** (L3 still works).
- **LB: RX-9 Reflex Overclock (time slowdown).** Tap LB: the world drops to 30 % while you move, shoot and reload at 65 % (2.2× faster than everyone else); looking stays at full speed. Colour drains, sound muffles and drops, hits throw bodies harder. Tap LB again to drop out, or it ends when the bar (above your health) is empty. The bar refills after 2 s.
- **View button: body status.** The operative, your base body in the black carapace (first pass), on a turntable, with the installed parts, mass, power, heat, capacity and stats.

Please try:
1. Chinatown with the overlay on: FPS in the street, the market and the quay, with enemies. Then **Pause → Map cost test** and screenshot the result.
2. Shoot along the street and at a bollard: any metal clink left?
3. Kill a few enemies with head, neck and body shots; set one on fire; leg one and let him crawl. Do the voices work, or do they sound synthetic in a bad way?
4. Are enemies easier to see now? Big enough?
5. Run along the street onto the sidewalks, up the gallery stairs, through doorways. Does movement feel better? Is auto-sprint welcome or annoying?
6. RX-9: is 30 %/65 % the right feel? 8 s too long or short? Does the refill rate feel like health?
7. Press View: what do you think of the suit as a starting point?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## M2 — 2026-11-05 — The operative, second pass (waiting for the owner)

Owner on the first pass: "technically viable, but it has zero artistic inspiration... meant to be this sleek, baseline, polymer, badass look for the soldier that we can build on top of, but instead it looks like a crash test dummy."

What changed (design §3.4a; previews `docs/previews/operative.png`, `operative_helmet.png`, `body_status.png`):
- **Silhouette:** heroic proportions instead of the blobby egg-headed dummy: broad shoulders and traps, V-taper, narrow ribbed waist, thick neck in a high collar.
- **Helmet:** faceted faceplate with a V jaw and keel, recessed chevron visor with a lit lower lip, ear pods, nape guard, respirator, crown panel lines.
- **Two blacks:** matte graphite polymer suit (seams, ribbed flex zones, striated flanks) under gloss-black faceted plates (breastplate and sternum keel, chevron abdominal lames, hip band, layered pauldrons, keeled forearms and shins, diamond knees, armoured boots, six-node spine). Light only in small accents; the rings round the wrists, waist and neck are gone.
- **Status screen:** relaxed stance (elbows bent, fingers curled), a studio sky that the gloss plates reflect, softer lights so the suit reads black. RX-9's hardware moved to the back of the collar and the nape guard (it was buried inside the new collar and helmet).
- Asset: one skinned mesh, one material, 34.4k triangles, 2K baked textures (ETC2/ASTC). Cloud: GUT passes; screenshots are from the compatibility renderer (no Vulkan in the cloud container).

Please try: press View and turn the operative with your eyes on the phone, not just the previews. Is this the right starting point for the baseline soldier? What would you push further: more armour or more bare suit, glossier or more matte, more or less light?

- Device / renderer / settings:
- Notes from the owner:
- Follow-ups: first-person arms in the same suit (the gloves are still the older olive-sleeve set).

## M2 — 2026-11-05 — The operative, third pass: undersuit (waiting for the owner)

Owner on the second pass: much better, but it reads as 80s Star Wars (Death Troopers). Wanted: sleek and modern, substantially less armour, an undersuit that augments and armour load on top of (like Halo's techsuit under the Mjolnir); the helmet a little smaller with the same design; a polarized visor.

What changed: all the carapace plates are gone except a slim collar, low spine nodes and the boots. The suit carries the look with satin compression panels over the muscle groups on a matte black base. Flat gunmetal hardpoint pads (shoulders, forearms, thighs, sternum) mark where parts dock. Helmet at 93 %, same design; the visor is now a dark violet-tinted mirror. 22.9k triangles. Previews: `docs/previews/operative.png`, `operative_hero.png`, `operative_helmet.png`, `body_status.png`.

- Notes from the owner:
- Follow-ups: first-person arms in the same suit.

## 2026-11-07 — APK "package appears to be invalid"

Owner: the latest APK (CI run #17, 7a0f3e7) wouldn't install: "App not installed as package appears to be invalid".

Cause: not the file. The release copy verifies (zip intact, v1/v2/v3 signatures, versionCode 17, sha256 matches GitHub's digest), and the phone's installer read the name and icon from it, so the download was complete. CI's run annotation says the keystore secrets aren't set, so every run signed with a newly generated key; Android refuses an update whose signature differs from the installed copy.

Fix: CI now signs with one fixed debug key committed at `tools/android/graft-debug.keystore` (debug only). **One last time:** uninstall GRAFT, then install. After that, new builds install over the old one.

## 2026-11-07 — Map cost results, the ding, slide knockback, three actives, GX-4 Gauss arm (waiting for the owner)

Owner's notes on the last build: "the game felt genuinely satisfying to kill enemies for the first time." Map cost test (screenshot, Moto G, resolution auto had dropped to 60 %): all on GPU 17.9 ms / frame 21.5 ms; bloom off −3.2 ms GPU (frame 18.4); reflections, water streaks, ripples, rain, steam, fog each within ±0.3 ms (noise). Average ~46 fps in play; the picture looked grainier (the auto resolution sitting at its 60 % floor). Still dings on every shot. Wants: a longer slide with a moderate knockback into enemies; three actives on LB, picked with the D-pad; the next active, a prosthetic arm that transforms into a Gauss cannon (10 shots, spiral gore, loud, overpenetrates).

What changed:
- **Bloom off by default** (Pause → Bloom to compare). Cloud captures of Chinatown with and without it are nearly identical; on the phone it was 3.2 ms of 17.9. With that headroom the auto resolution should climb back up, which is what the grain was. The world shader also uses the cheaper diffuse model (its lighting is baked, so nothing visible changes). The map cost test now also times "gun hidden" and the map at 100 % and 70 % resolution, so the next screenshot shows how much the frame depends on pixels.
- **The ding:** every shot ejects a casing, and its bounce was a pure 3–6 kHz ring, so each shot was followed by a "ting". Casings now tick once, quietly and dull; shutter and steel-post hits are a dead thwack and rattle instead of a clang; thin metal is a flat tsk; ricochets are a short hiss and only 40 % of them are heard.
- **Slide:** a tap of B runs the whole slide (~18 m from a sprint); B again, A or stick back ends it. Sliding into an enemy shoves him ~1.5 m and staggers him (scales with mass × strength × speed).
- **Actives:** D-pad left/down/right picks which active LB uses (RX-9 on left, GX-4 on down). Shell type moved to D-pad up. RB is free.
- **GX-4 Gauss arm** (design §3.4): select with D-pad down, LB. Gun down, open hand up, fist, the fist splits into a fork, forearm opens, rails and coils slide out, fins up (1.6 s). RT fires; 10 rounds on the forearm LEDs and the HUD; goes through everyone in line; corkscrew beam and blood spiral, the bodies electrocuted. LB folds it away; empty, it folds by itself; rounds come back while folded.

Build: `dev-latest` from branch `claude/map-cause-perf-combat-nt6g7g` @ 40ff0de, CI run #19 (manual run, GUT passed), `graft-debug.apk` 249 MB. GUT 209/209 in the cloud. Installs over the previous build (same fixed debug key).

Cloud evidence: GUT (new: slide distance, B cancels, slide shove, knockback scaling; arm deploys and stows the gun, transforms fully, a slug kills two men in line, empty → folds and the gun returns, LB early keeps rounds, RX-9 and the arm together). Captures: `docs/previews/gx4_gauss_arm_sequence.png` (Blender), `gx4_gauss_arm_ingame.png` (in game, software renderer, daylight test range).

Please try:
1. Pause → Map cost test in Chinatown again and screenshot it. Does FPS hold nearer 60 with bloom off? Does the picture look sharper? Flip Bloom on and off: can you see a difference?
2. Shoot along the street, at shutters and posts: any ding left?
3. Slide (tap B) into an enemy. Is the slide length right? Is the shove too weak or strong?
4. D-pad down, LB: watch the arm transform. Too slow or too fast? Fire through a group. Is the beam and the corkscrew readable at night? Is the shot loud enough?
5. RX-9 (D-pad left, LB), then the arm (D-pad down, LB) while time is slowed.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the arm's materials are flat colours (no baked textures yet); first-person suit arms for the guns; the arm on the full body (body-status screen).

## 2026-11-08 — Passive augments: core stats, the library, the loadout screen (waiting for the owner)

Owner: hasn't played the GX-4 build yet. Asked for the passive system: core stats (mobility, melee, gun proficiency by type, hitbox size, slide knock power from momentum and strength), a large library of grounded passives that each trade one thing for another, stat requirements and stat effects on actives (connectivity for drones and their range), a few parts with finished looks and neutral placeholders for the rest.

What changed (design §3.6):
- **Core stats:** about 35, in eight groups, each read by gameplay: movement (speed, agility, jump, slide, wall-run, climb), strength and structure, melee, firearms (recoil, aim, reload, handling, stability, proficiency for handguns, shotguns, rifles, heavy weapons), signature (silhouette, signature, noise: enemies see and hear you by them), neural (processing, connectivity, perception), power and heat.
- **Relationships:** load = mass ÷ usable strength slows heavy bodies; strength is capped by structure; slide and melee impact come from mass × strength × impact; heat raises your signature and stops regen when full; an empty power reserve stops powered actives.
- **37 passives** in 15 body locations, each with a tradeoff; some need stats from others (HM-5 muscle needs a reinforced skeleton, the FC-1 link needs connectivity, the spinal bus needs processing). Parts that don't meet their requirements go offline.
- **Actives read stats:** RX-9 needs processing (SA-2) and gets faster and longer with more; GX-4 needs structure (TL-3) and kicks less on a stronger frame, recharges faster with spare power.
- **R3 strike** (new): a lunge and a blow; how hard depends on strength, mass, impact and melee power.
- **Loadout screen** (View): browse parts per body location, the body and every number preview them, A installs, X removes, presets at the top (Operator, Ghost, Juggernaut, Marksman), LT zooms, right stick turns, B applies. Saved between sessions.
- **Finished hardware:** CT-7 trauma plating, HS-5 heat sinks, NL-3 cortical uplink, KD-2 dampers (baked textures). The rest are gunmetal placeholders.
- **The default loadout changed** to the Operator: TL-3 skeleton, SA-2, EM-2 myofibrils, HS-5, RX-9, GX-4. With EM-2 you run about 10 % faster than the last build.

Please try:
1. View → browse the Torso row to CT-7, then the presets. Does the body look right? Are the numbers readable on the phone?
2. Play each preset in the wave mode. Do they feel different? Juggernaut: slide into enemies (should break them), hip-fire the MG42. Ghost: can you get close before they notice?
3. R3 near an enemy: does the strike land and feel heavy?
4. Take SA-2 out: RX-9 should show OFFLINE on the HUD.

- Device / renderer / settings:
- Notes from the owner:
- Follow-ups: finished hardware for more parts; first-person arms showing forearm parts (HS-5 fins, EM-2 vents); a drone active using connectivity.

## 2026-11-09 — Passive hardware: 17 more finished parts (waiting for the owner)

Owner: "replace the placeholder assets, at least a decent amount of them, with new assets that are in line with all the other ones... that match the passive augmentation."

What changed (design §3.6, "Finished hardware"):
- **16 more passives modelled, baked and mounted** (20 of 37 now), plus the **RX-9** module: EM-2, TL-3, SA-2, DL-1, HM-5, TN-9, FC-1, VS-1, PC-3, SP-6, KS-2, RP-2, OB-5, MR-1, CM-1, DG-3. Same pipeline and look as CT-7/HS-5/NL-3/KD-2: Blender generators, modelled on the operative, HIGH → LOW bake into 1024² base colour / ORM / normal / emission, mounted on the bones.
- **Every preset is now fully finished**: Operator, Ghost, Juggernaut and Marksman show no placeholders. Parts in the same preset were built around each other (DL-1 over CT-7, RX-9 between the NL-3 blades, five forearm parts sharing the forearm).
- The 9 remaining placeholders are minor parts (ER-2, TG-6, IR-3, NW-4, AB-1, SR-3, GP-1, LF-8, SB-2); 8 internal parts have nothing to show.
- RP-2's text now says shoulders and sternum (it had said forearms; the forearms are taken by the arm parts).
- Gameplay numbers are unchanged.

Cloud evidence: GUT 235/236 in the cloud (the one failure is the existing pistol camera-kick test, which samples the peak frame by frame and missed its lower bound by about 1 %; it passed on rerun; no stats changed). The passive asset test now covers all 20 parts (bones, triangle budget 300–6000, baked textures, VRAM compression) and checks every preset part with hardware uses a finished model. Previews: `docs/previews/passives_overview.png` (Blender close-ups) and `docs/previews/<id>.png`; in game: `docs/previews/passives_ingame.png` (the four presets on the loadout screen, cloud software renderer).

Please try:
1. View → Presets: look at each of the four builds, front and back (right stick turns, LT zooms). Do any pieces look wrong, float, or clip the suit?
2. Which three parts look best and which look worst? That decides what gets a second pass.
3. Juggernaut: turn to the back. Does the DL-1 frame and the ammo chute read as a machine-gun mount?

- Device / renderer / settings:
- Notes from the owner:
- Follow-ups: the 9 remaining placeholders; first-person arms showing forearm and hand parts (EM-2, HS-5, TL-3, FC-1, DG-3, KS-2, TN-9); a second pass on whatever the owner flags.

## 2026-11-10 — Seven active parts and the colour customizer (waiting for the owner)

Owner: "it's time to instantiate the ability keys, the active augmentations. Mono filament razor whip, shoulder launcher suicide drone, ultra prehensile nanotech mesh arm thing that grabs and can throw enemies. I also want a full part by part color customizer for my character. I need at least 4 more active augmentations added in this pass... with animations and models and stuff."

What changed (design §3.4b, §3.7):
- **Seven new actives**, nine in all, any three on the D-pad (the order you install them: left, down, right). Each needs stats from the passives and changes with them:
  - **MW-7 Monofilament Whip** (right arm; needs processing ×1.10): LB draws it. Hold LT and the right stick swings it; RT lashes across the crosshair. It cuts what it crosses.
  - **NT-5 Prehensile Mesh Arm** (left arm; strength ×1.15, structure ×1.20): RT grabs the man under the crosshair and holds him in front of you; RT again throws him.
  - **BW-6 Bulwark Fan Shield** (left arm; structure ×1.15): stops rounds from the front until its integrity is gone; R3 becomes a shield bash.
  - **SD-3 Shrike Drone Pod** (back; connectivity 3): fly it from its camera, RT detonates. Range = connectivity × 40 m.
  - **AD-2 Arc Projector** (back; 600 W supply): LB fires a chaining arc from a shoulder emitter; the gun stays up. 18 kJ of reserve per arc.
  - **KR-5 Ram Thrusters** (back; structure ×1.30): a dash through people; the hit scales with mass, strength and impact.
  - **TC-4 Thermoptic Shroud** (skin; 420 W cooling): invisible beyond 3 m; firing breaks it; it traps heat.
- **Two parts at once by hand**: the whip or the Gauss arm in the right hand with the shield or the mesh arm on the left. The gun goes away while either hand is busy.
- **Three new presets**: Reaper (whip, shield, ram), Handler (drone, arc, RX-9), Wraith (shroud, mesh arm).
- **Colours page** (View, then LB): every suit piece and every installed part's hardware and lights; a palette plus hue / saturation / brightness / finish sliders. The first-person arms follow it.
- Models: five first-person models with deploy clips (the whip arm, the braided mesh arm, the fan shield, the shoulder emitter, the drone) and baked hardware on the body for all seven. 42 new sounds.

Cloud evidence: `tools/check.sh` passes, 258 tests (22 new: `tests/scene/test_actives.gd` plays each part in the test room: a lash cuts a man, the arm seizes, holds and throws one who dies where he lands, the shield stops a round from the front and not from behind and breaks, the drone kills with its warhead and the view comes back, the link drops out of range, the arc chains to a second man and takes 18 kJ, the ram goes through a man, the shroud hides and a shot breaks it, whip and shield run together; `tests/unit/test_actives_data.gd` covers slots, mounts, requirements, colours and the region maps). The pistol camera-kick test (frame-timing sensitive, noted on 2026-11-09) failed once while Blender bakes were using the CPU and passed on an idle machine. Captures with the Mobile renderer on the cloud's software Vulkan: `docs/previews/actives_ingame.png` (each part in the test room: lash, grab, throw, shield, drone view, detonation, arc, ram, shroud), `docs/previews/colours_ingame.png` (the Colours page, the painted operative seen from the drone, painted first-person arms), `docs/previews/actives_loadout.png` (the three new presets and the Actives row), `docs/previews/<id>_hero.png` (the first-person models' deploy clips), `docs/previews/<id>_body.png` (the hardware on the body). Not checked in the cloud: how any of it feels on a controller, sound levels, frame time on the phone (the drone view adds the operative's full body, about 35k triangles plus parts, while you fly).

Please try (View → Presets has a build for each):
1. **Reaper**: D-pad to the whip, LB. Hold LT and sweep the right stick through a group; then RT lashes without LT. Does steering it feel right, or should the stick move it faster or further? Is the filament easy enough to see?
2. **Reaper**: shield up (LB on its slot) with the whip out. Walk into fire. Then R3 someone with the shield up, then the ram thrusters through a group.
3. **Wraith**: raise the shroud, walk round a squad, grab one with the mesh arm (RT) and throw him at another (RT). Does the held body sit in a good place on screen?
4. **Handler**: launch the Shrike. Is it flyable (speed, turning)? Is 22 s enough? Then the arc projector into a group.
5. **Colours**: View → LB. Paint a few pieces. Do the plates take colour the way you expect? Anything that should be its own piece and isn't?
6. Which of the seven is weakest? That one gets the next pass.

- Device / renderer / settings:
- Notes from the owner:
- Follow-ups: left/right and pattern options for colours; forearm hardware on the first-person gun arms; enemies that react to the drone; RX-9 knocking living enemies into ragdolls; heat and barrel changes for the MG42 (M3).

## 2026-11-11 — Movement overhaul, Soldier of Fortune gore, loadout grid (waiting for the owner)

Owner: "an overhaul of movement... smooth and buttery... how much control the player has... It still feels a little bit jank"; "the gore system implemented in the detailed way in which it was supposed to... Soldier of Fortune, with decapitations, dismemberments, gibbing, but like based on ballistic impact and location"; "fix the menu... set it up as a menu where all the options are laid out and you can just click on the one you want... if it tells you, oh, you need this, you can just go look and click on it real quick."

What changed:
- **Movement** (design §5.7): the camera is drawn between physics ticks, so it moves evenly when the frame rate dips; turns keep their speed (they used to lose about 30 % through 90°); starts and stops ease; speed from a slide-hop, wall jump or dash carries after landing instead of being braked away; air steering without losing speed; tap A for a short hop, hold for full height; sprint holds while strafing forward; B just before landing slides on touchdown; mantles keep your speed; smoother wall-run entry; landing dip, sprint and slide FOV, slight strafe lean. Every value is on Pause → Tuning (Movement section) and copies out with "Copy values".
- **Gore** (design §5.5, Maximum only): the body comes apart at the joint nearest where the round lands: head, arm at the upper arm, forearm, hand, leg above the knee, shin. What it takes depends on the energy the round leaves plus what it arrives with. A pistol round never takes a limb off by itself; a rail round takes any limb it passes through; buckshot does it up close, not at range; MG42 and M14 fire saw limbs off over a few rounds. Way past the threshold, the piece is destroyed instead of flying off. **Changed:** at Maximum, the GX-4 into a torso now bursts the man instead of leaving the electrocuted corpse; say if you'd rather keep the arcs. A Gauss slug to the torso, a drone blast up close, or a corpse under sustained fire bursts the whole body: head and limbs, ribs, spine, organs and gut fly, blood goes over everything near. Losing a leg puts him on the ground crawling; losing an arm makes him cower or run; stumps spurt.
- **Loadout screen** (design §3.6): every part is a tile on one screen, grouped by body location, with presets and the nine actives at the top. D-pad or tap to select (the body and numbers preview it); A or a second tap installs or removes; X moves an active's D-pad slot. When a part needs a stat it doesn't have, the card names every part that supplies it (tap one to go there), those tiles get an amber outline, and **RB** jumps straight to the one that fixes it. The HUD's OFFLINE line names them too, and View opens on the offline part.

Cloud evidence: `tools/check.sh` passes, 291 tests; new tests in `tests/unit/test_movement_config.gd`, `tests/scene/test_movement.gd`, `tests/scene/test_gore.gd`, `tests/scene/test_loadout.gd`. Captures: `docs/previews/loadout_grid.png`, `docs/previews/loadout_grid_fix.png` (phone resolution 1604×720), `docs/previews/gore_lineup*.png`, `docs/previews/gore_burst.png`, `docs/previews/gibs.png`. The gore captures and `loadout_grid_fix.png` use the Mobile renderer on software Vulkan; in the cloud, the test room with five dismembered bodies and a burst in view drew 197 draw calls (budget 150), so frame rate after bursts is the thing to watch. Not checked in the cloud: how movement feels on the controller, and frame time on the phone with several bursts in view (up to 32 gibs, one draw call each).

Please try:
1. **Movement** in Chinatown: sprint and snap 90° turns, slide-hop and keep running, wall-run and jump off, vault a ledge at a run. Smoother? Too slippery or too twitchy anywhere? If something's off, change it under Pause → Tuning → Movement and send the copied values.
2. **Gore** in the range (gore on Maximum): rail carbine into an upper arm, a thigh and a neck; Saiga at arm's length to a forearm; MG42 on a corpse; the Gauss arm into a chest. Does what comes off match where you hit? Too much or too little?
3. **Loadout**: View, take SA-2 out, select RX-9, press RB. Did it go straight to the fix? Can you read the tiles on the phone?
4. Frame rate in the range after a few bursts.

- Device / renderer / settings:
- Notes from the owner:
- Follow-ups: the burst's red mist is strong on the Mobile renderer, so say if it's too much; gore on the player's own melee and the whip (they use the same cuts already; tune blade_factor by feel); torso halves (a waist cut) if wanted; vertex-coloured gib pieces could get baked textures.

## 2026-11-11 — Gore second pass: pieces come off with every gun, blood as drops (waiting for the owner)

Owner, after playing the first gore pass: "The recent gore additions don't seem to have taken effect in the gameplay, they do cower or crawl away sometimes, but no heads, arms, or anything else is coming off, also the blood is very simple and not simulate accurately, rather but obnoxious light red clouds."

What was wrong:
- **Nothing came off** because the thresholds were set so only the rail carbine and the Gauss slug could reach them. A rifle round going through a man only loses ~300 J in him, and the first pass counted little more than that. The cowering and crawling you saw came from wounds, not from cuts.
- **The blood** was flat, unlit particle sprites plus big soft "mist" sprites, which the Mobile renderer drew as pale red clouds.

What changed (design §5.5):
- **Dismemberment retuned**, measured by shooting every gun at every body part at 3 m and 8 m:

  | Gun | What it takes |
  |---|---|
  | Five-seveN | Nothing in one round. 2–3 rounds take a hand, a forearm or a shin; about 4 an arm |
  | Saiga buckshot | At 3 m one shell takes the head, an arm or a leg. At 8 m a hand or the head |
  | M14 / MG42 | One round through a limb takes it (arm at the upper arm, leg above the knee in two). One to the head breaks it apart |
  | RC-6 rail carbine | Any limb or head in one round |
  | GX-4 slug | Bursts the whole body (still the only one-shot burst) |

  A neck hit takes the head off whole; a hit on the head itself breaks it into skull, jaw and chunks.
- **Blood is drops, not clouds.** Each drop flies on its own path under gravity and air drag (fine spray stops in half a metre and sinks; heavy drops arc across the room), lit by the scene and streaked when fast. Where they come down they leave stains that match how they hit: round drops falling straight, long drops with tails at an angle, spatter where the gout from an exit wound hits the wall behind, runs down walls, smears behind a crawling man. Stains start wet red and dry dark. A cut-off limb's stump pumps a stream in heartbeats that weakens and stops. Slow motion slows all of it.
- **Two new sliders**, Pause → Tuning → Gore: *Body toughness* (higher = harder to take apart) and *Blood amount*. "Copy values" includes them.
- CI fix carried over from PR #15, which wasn't merged: the camera-kick test no longer fails on a slow runner (it had failed again in this run).

Cloud evidence: `tools/check.sh` passes, 311 tests (new: `tests/scene/test_blood.gd`, `tests/unit/test_blood_drops.gd`, and 6 more in `tests/scene/test_gore.gd`). Captures with the Mobile renderer on software Vulkan: `docs/previews/gore_burst.png`, `gore_lineup_left.png`, `gore_lineup_close.png` (0.27 s after six men are shot with the M14, MG42, pistol, buckshot, M14 to the head and the Gauss arm), `gore_lineup.png`, `blood_wall.png`, `blood_floor.png` (after it all lands), `blood_stains.png` (the stain shapes). Not checked in the cloud: how the blood reads at night in Chinatown on the phone, and frame time with a lot of blood in the air (up to 320 drops in one draw call; stains add one more).

Please try (gore on Maximum):
1. In Chinatown, shoot arms, legs and heads with the Five-seveN and the M14. Do they come off often enough now, or too often? Move *Body toughness* until it feels right and send the copied values.
2. Shotgun to the head and to a leg up close.
3. Look at the walls and floor after a fight. Does the blood look like blood, and is there too much or too little? (*Blood amount*.)
4. Frame rate during a big fight with a lot of blood about.

- Device / renderer / settings:
- Notes from the owner:
- Follow-ups: the pale grey puffs in the captures are concrete dust from rounds hitting the wall behind (impact effects, not blood); say if those read as clouds too. Gore on the player's melee and the whip still uses the same cuts (tune blade_factor by feel).

## 2026-11-11 — Triad wardrobe, tattoos and spoken callouts (waiting for the owner)

Owner: "The enemies are really hard to see and they lack a lot of detail, they also are quite small and don't stand out against the environment. Without fucking up the gore system you just implemented, fix it so that the triad members actually look good. They need tattoos. They also need clothes they can wear that are randomly selected from a bank, also I can't hear the actual voices of them in the game."

What changed (design §5.6, §6):
- **New triad body**, muscled and sculpted (the old one was a blobby man in one jacket), and a **wardrobe bank of 24 items**: singlet, tee, camp shirt (buttoned or open), bomber, hoodie, track top, leather jacket; cargos, jeans, track pants, shorts, slacks; sneakers, boots; four haircuts or bald; cap, beanie; sunglasses, chain, watch. Each man draws an outfit for his role (Gunmen: street or summer clothes; Enforcers: hoodies and track tops under the plate carrier; the Red Pole: printed shirts, leather, gold), then colours, sometimes a print (Hawaiian, camo, check, cloud brocade), skin tone and stubble or a goatee. Of 60 Gunmen, 57 come out in different clothes before colours are counted.
- **Tattoos**: dragon and koi sleeves, tiger stripes, 忠義 and other characters on forearms, chest, ribs, neck and knuckles, in three sets; each man shows a random mix of them on whatever skin his clothes leave bare.
- **Easier to see**: 1.12 scale (about 1.96 m, was 1.08), a soft fill light on their fronts so they don't sink into the dark streets, a stronger distance rim (1.0, was 0.8), and mostly light and bright clothes (black is rare on tops now).
- **Gore is unchanged** and every garment comes apart with the body: an arm comes off in its sleeve, a head with its hair, cap and glasses, a shin with its shoe. A man is still one draw call before and after cuts. All 20 gore tests pass.
- **They talk.** Every callout is now spoken as well as subtitled, in six different voices (a voice per man): contact, reloading, man down, the Red Pole down, pinned by fire, lost him, push him, fleeing, the Red Pole yelling at runners, surrender, cowering, gut shot, legs gone, an arm gone, burning, grabbed by the mesh arm. Their voices come from their own heads and gunfire can't cut them off anymore. That was also why death screams got lost: every impact sound used to steal from the same 16 sound slots.

Cloud evidence: `tools/check.sh` passes, 324 tests; new tests `tests/scene/test_wardrobe.gd` (bank, looks, one mesh, a severed arm takes its sleeve), `tests/scene/test_enemy_voice.gd` (spoken with subtitle, from the head, not cut off by 40 impacts, squad spacing), `tests/unit/test_voice_lines.gd` (all 276 clips load). Every clip was transcribed by Whisper in the session: 275 of 276 come back as written. Captures (Mobile renderer, software Vulkan): `docs/previews/triad_wardrobe*.png` (eight men in the range, front, back, close, from 11 m), `docs/previews/triad_face.png` (a face up close), `docs/previews/triad_chinatown.png` (three men at 9, 17 and 28 m from the player start in the fish market), `docs/previews/triad_tattoos.png`, `docs/previews/triad_poses.png`, `docs/previews/triad_split.png` (the pieces, clothes included), `docs/previews/gore_lineup*.png` (redone with the new men). Not checked in the cloud: how the voices sound through the phone's speaker or headphones, and frame time with 12 dressed men in view (each man is now about 13k triangles instead of 10k; the overlay is in the captures).

Please try:
1. Chinatown: can you pick the men out of the street now at 20–30 m? Too bright, too gaudy, or still too dark?
2. Get close to a few. Do the clothes, faces and tattoos look good? Anything that looks wrong (a sleeve poking through, a bald patch, a floating cap)?
3. Listen in a fight: do you hear the callouts over the guns? Do the voices sound like angry men or like a computer? Too loud, too quiet, too chatty?
4. Gore on Maximum: shoot arms and legs off. Do the sleeves, trouser legs and shoes go with them?

- Device / renderer / settings:
- Notes from the owner:
- Follow-ups: Cantonese callouts would need a Cantonese voice model (not available in the session); a few more garments (vests, tank tops with prints, suit jackets) and face shapes are easy to add to the bank.

## 2026-11-12 — Performance pass: no hitches on cuts and spawns, LODs for the men (waiting for the owner)

Owner: "The latest build has slightly worse performance averaging around 45 frames per second even on 70 percent and variable resolution. Optimize it without compromising fidelity."

Build: `dev-latest` from branch `ccr-1f8f82b9-ssbn8k` @ c6b6df0, CI run #28 (manual run, GUT passed), `graft-debug.apk` 210,921,731 bytes. Installs over the previous build.

What was measured (cloud; the phone's GPU can't be measured here):
- A new probe (`-- --perf=15` on Chinatown) plays the map with the rolling spawns and a bot shooting men with the M14, and times every frame on the CPU. Eight men fighting cost ~0.55 ms a frame plus ~1.3 ms per physics tick on the cloud's CPU, so steady game logic isn't what holds the phone at 45.
- **The hitches were mesh merges on the main thread.** Each man is one mesh of his body and clothes, merged when he spawns (5–10 ms) and merged again into all his pieces at his first cut (8–15 ms), on the cloud's CPU, roughly 3× that on the phone, plus a GPU readback per piece. Every spawn of three and every first limb off dropped one or two frames.
- **The merged men had no LODs.** Godot's importer makes LODs for the glTF's own meshes, not for meshes built at runtime, so a man 30 m away drew all ~12.5k triangles, and up to 12 men plus 10 bodies can be in view.
- **The HUD's red and dark edge vignette** (hurt or under fire) drew 40 stacked translucent strips at the phone's native 1604×720. Native resolution, so lowering the render scale never touched it: about five full screens of blending in every firefight.

What changed (no visual change intended anywhere):
- **Men's meshes are built on a worker thread** (`src/ai/triad_mesh_baker.gd`), ahead of time: the spawner picks each man's clothes a spawn or two early, so his intact mesh, the mesh after his first cut and the piece each first cut throws are ready before he appears. In the cloud the worst first cut went from 10–15 ms to 1–3 ms, the worst spawn from 10 ms to 3–6 ms.
- **LODs for every man and body**: about 12.5k → 6k → 3k → 1.4k triangles with distance; Godot switches only when the difference is under 2 pixels. The cut mesh's LODs never join two pieces, so nothing stretches when a limb comes off (tested). Ten men round the player: +38.5k triangles without LODs, +13.3k with. A/B at 3× zoom: `docs/previews/triad_lod_ab.png` (top LODs, bottom full detail; the only differences are rain and gun sway).
- **The vignette** is four gradient strips (a tenth of the pixels), matched to the old stacked strips within 4 % (`tests/unit/test_perf_tuning.gd`).
- **Men's shader** skips its wound/blood/char noise (16 hash functions a pixel) on men who have none of those. Identical result.
- **Auto resolution** only lowers the render scale when the GPU timer says the GPU is busy. Before, any missed frame lowered it, even when the misses were the CPU's, which only made the picture grainier.
- **Map cost test** (Pause): new rows "+10 men" and "+10 men, no LODs" (ten men placed round the spot), "HUD hidden" and "50 % res"; new columns: render-CPU ms (rcpu), triangles and draw calls.

Cloud evidence: `tools/check.sh` passes, 333 tests; new tests `tests/scene/test_mesh_baker.gd` (baked mesh = the old merge, has LODs, no LOD triangle spans two pieces, baked gibs match, spawns get LODs, a man spawned without a prefetch gets them swapped in) and `tests/unit/test_perf_tuning.gd`. Not checked: anything on the phone's GPU. I can't tell yet whether 45 fps is the GPU, the CPU or frame pacing, so the next screenshot decides the next step.

Please try:
1. Play Chinatown with the overlay on through a few waves, shooting limbs off. Any hitch when a limb comes off or men arrive? What fps in a fight?
2. **Pause → Map cost test** (~80 s, don't touch the controller) and screenshot the table. That tells me exactly where the 45 comes from: if *frame* is well above *gpu*, it's the CPU or pacing; if *gpu* barely changes between 100/70/50 %, it's vertices or fixed passes, not pixels.
3. Look at men at a distance: anything popping or changing shape as they walk away?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: if the CPU side is the limit, try rendering on its own thread (needs a crash-safe toggle); spawns still cost 3–6 ms in the cloud (building the animation tree and hitboxes), so pooling men is next for those.

## 2026-11-12 — MP5/SD-L: run-and-gun SMG with a red dot and a green laser (waiting for the owner)

Owner's ask: "a very detailed mp5, with a red dot sight, suppressor, under barrel green laser ... great hipfire spread ... high mobility run and gun, contained hipfire, which is accurate to the green laser, even while moving, jumping, or walk running." Details in design §4.6.

What's in the build:
- The MP5 is the sixth gun on the weapon wheel (hold Y). Full auto, 800 rpm, 30 + 1, suppressed 9 mm, about two torso hits per gunman.
- **Fire on the run:** with the MP5, RT doesn't stop a sprint. You keep sprint speed and the gun comes up out of the sprint pose while you fire. LT still ends the sprint. Other guns are unchanged.
- **The laser is the reticle:** at the hip the crosshair disappears while the green dot is on something; rounds go to the dot (within a cone about a fist wide at 10 m). Walking, running and jumping don't move the dot; whipping the view round makes it lag a touch and settle, and the rounds follow it.
- No weight penalty, fast draw (0.3 s), fast to the sights (0.14 s) through the red dot.
- Empty reloads end with the HK slap: the cocking handle stays back until the reload slaps it home.

Cloud evidence: `tools/check.sh` passes, 348 tests; `tests/scene/test_mp5.gd` (14 tests). Measured there: a 15-round burst while strafing and jumping stayed within 0.47° of the laser line; on a wall 28 m off, strafing and jumping, every round landed within 0.40 m of the dot; a running gunman at 10 m went down in 2 rounds. In-game screenshots: `docs/previews/mp5_ingame_hip.png`, `mp5_ingame_ads.png`, `mp5_ingame_burst.png`. Not checked: how it feels on the controller, the sounds by ear, and the phone's frame rate with it out (the laser adds two draw calls and no light).

Please try:
1. Sprint with the MP5 and hold RT while running and jumping across the range. Does the dot stay where the rounds go? Is the cone tight enough, or too tight?
2. Flick the view quickly while firing. Is the dot's lag nice, or annoying? (It follows 60 % of the gun's sway; Pause → Tuning → Laser "Dot follows gun sway" changes it live, 0 pins it to the screen centre.)
3. Is the laser easy to see: dot size, beam brightness? Do the sounds read as a suppressed MP5?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## Optimization Phase 1 — 2026-11-13 — free wins (waiting for the owner)

What's in the APK (details in `optimization overhaul.md` §12): no change to the picture is intended.
- The gun is drawn before the men and the map, so the map isn't shaded under it.
- Cheaper shaders: rain work only on wet ground, wounds only near wounds, plainer filtering on the arms.
- Augment arms, the drone and the knife draw in 6–8 calls instead of 29–107; enemy guns in one call each, all contact shadows in one.
- The HUD redraws only when something on it changes; frozen corpses stop running code; steam shares its materials and fades when you're inside a puff.
- After a hitch, at most 3 physics steps in one frame (was 8).
- Pause → Frame cap now has 40 (three refreshes of the 120 Hz screen).
- Pause → **Frame pacing** (applies after restarting the app): "fixed" never lowers the frame rate by itself; "auto" is what the game used until now.

Please try:
1. A Chinatown fight with the overlay on. Screenshot the overlay. Does it feel steadier than the last build?
2. Pause → Frame pacing → fixed. Close and reopen the app. Fight again: steadier or worse?
3. Deploy the GX-4 and the fan shield in a fight: any hitch when they come out?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## Impact feedback and RX-9 — 2026-11-13 (waiting for the owner)

Owner: slow the world a little more under the RX-9 without slowing the operative; more feedback the moment a round hits ("a solid little wound... without that pattern"); in slow motion, clearly see the round go in, come out and throw a brutal but restrained splatter onto what's behind (Brutal Doom, Soldier of Fortune); cheap.

What's in the APK (design §3.4 RX-9 and §5.5 "The moment of impact"):
- RX-9: the world at 24 % (was 30 %); you still move, shoot and reload at 65 % of real time.
- Wounds: solid shapes, no noise pattern. Black hole, hard rim, a soaked patch that spreads for 3 s and runs down. Exits are torn and bigger. Drawn bigger than life so they read at fighting distance.
- The moment of impact: a burst of blood at the entry, a fan of jets out of the exit, more drops, bits of tissue, a bigger splatter on the wall behind with spines and runs.
- In slow motion your rounds leave a thin wake, so you see each one go in and come out the back.
- Bug fixed: every bullet-impact particle (dust, sparks, splinters, glass) was drawn about a metre wide. That was the big pale puff on walls; it hid the blood. They're now their real few centimetres, which also costs less.
- Cost: two more draw calls at most (bursts, wakes); wound shading is cheaper than before (no noise).

Please try:
1. Shoot a man standing in front of a wall with the Five-seveN, normal speed. Do you see a hit land? Is the wall splatter the right size?
2. Same with the RX-9 on. Do you see the round go in and come out? Too much, too little, too slow?
3. Is the wound on his clothes readable at fighting distance? Does it look like a wound or a sticker?
4. Does the RX-9 feel slower for them and the same for you?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## SX-8 Urticating Setae — 2026-11-13 (waiting for the owner)

Owner: a new active, nanotech: vents on the side of the arm that grow long razor-thin nanite hairs; a dead-eye where you mark up to 4 or 5 targets; the fire button throws the hairs, which harden in the air and leave cavitation wounds that wipe most enemies out. "Our AoE." A badass throwing animation.

What's in the APK (design §3.4c):
- Loadout screen (View): the SX-8 is an orange tile among the actives. It takes the left forearm (it replaces the NT-5 or BW-6) and runs on the Operator as it is. Install it and it goes on D-pad right.
- LB: the gun goes down, the left arm comes forward, 48 fibres grow out of 24 ports, the world slows almost to a stop (colour drained, a heartbeat, amber edges).
- LT marks the body part under the crosshair (it snaps to the nearest head or chest if you're close). 4 marks, 5 with OB-5 or TG-6 eyes. Several on one man are allowed. 5 s to mark (more with more processing).
- RT: the arm whips across, the fibres leave as needles, time comes back. Head marks lose the head, limb marks lose the limb, torso marks burst the body (Maximum gore). Needles that go through stick in the wall.
- LB while marking folds it and keeps the throw. One throw; it regrows in about 12 s.

Please try:
1. Wave mode or the docks: mark four men, throw. Does it feel like a finishing move? Is the throw animation strong enough?
2. Is 5 s of marking right? Is ×0.06 too slow or not slow enough?
3. Are the needles readable in flight? Do you see them reach each man?
4. Too strong? It kills four men every 12 s. Options: longer regrowth, fewer marks, or torso marks that only kill.
5. Is LT for marking natural, or would you rather mark by holding RT and release to throw?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:


## LC-6 Lorentz Catcher — 2026-11-14 (waiting for the owner)

Owner (2026-11-13): an active like the catch-and-return hand from a giant-robot shooter: hold LB and it collects the rounds fired at you; let go, or the timer runs out, and it releases a cloud of them over a large area where you're aiming. It can only shoot back as many as it caught.

What's in the APK (design §3.4d):
- Loadout screen (View): the LC-6 is an orange tile among the actives. It takes the left forearm (it replaces the NT-5, BW-6 or SX-8) and runs on the Operator as it is (it needs the HS-5's cooling). Install it and it goes on D-pad right.
- Hold LB: the gun goes down, eight coil petals swing forward round the left hand. Rounds fired at you from the front stop in the air and hang, glowing, in front of the palm. CAUGHT n / 40 at the bottom; the amber ring at the crosshair is where they'll go.
- Let go of LB (or hold for 6 s, or run hot): the hand punches forward and every caught round goes back out over that ring, some steered onto the men inside it. Nothing caught, nothing thrown.
- Catching heats you (a rifle round is about 0.7 kJ of the 30 kJ heat store): hold too many and it lets go on its own.

Cloud evidence: `tools/check.sh` passes, 376 tests (8 new in `tests/scene/test_catcher.gd`: online on the Operator and offline without the HS-5; catches 12 rifle rounds from the front with no damage taken; rounds from behind get through; holds 40 and lets the rest fly on; letting go throws back exactly the 18 it caught, at the crosshair, and they kill the man there; a tap with nothing caught just folds; the hold time and overheating both force the release; a PC-3 raises the hold to 58 and OB-5 eyes steer more of the spread). In-game captures with the Mobile renderer on the cloud's software Vulkan: `docs/previews/lc6_lorentz_catcher_ingame.png` (deploy, 13 caught, 34 caught, the release, the hits). Model previews: `lc6_lorentz_catcher_hero.png`, `lc6_lorentz_catcher_body.png`. Not checked in the cloud: how holding LB feels on the controller, the sounds by ear, and the phone's frame rate with a full cloud (two extra draw calls for the cloud, one for the field).

Please try:
1. On the docks: walk into a squad's fire holding LB, then let go with the ring on them. Does catching and throwing back feel powerful? Is it readable which rounds you caught?
2. Is 40 rounds and 6 s right? Is the 3 m area too wide or too tight?
3. Do you want the returned rounds to hit harder (faster than they came in), or as now (a little slower)?
4. Holding means you can't shoot while catching. Good, or should RT also throw early?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## M32A1 grenade launcher — 2026-11-14 (waiting for the owner)

Owner (2026-11-14): "look around the code base and find a well-defined artistic task ... add something that you feel is missing." Claude's pick: nothing in the arsenal was explosive, nothing arced, nothing reached a man behind cover, and the only blast in the game (the drone's) was a few tiny particles. So: a six-shot 40 mm revolver grenade launcher, and a real look for every blast.

What's in the APK (design §4.8):
- **Hold Y**: the M32A1 MGL is the eighth gun on the wheel. Olive-grey frame, black six-chamber cylinder, a fire-control sight with a laser rangefinder, a fuze setter ring at the muzzle.
- **From the hip**, rounds fly an arc (a level shot lands about 40 m out). A diamond in the HUD shows where the round will land and how far; it reads SAFE when the round would still be unarmed there (the fuze arms after 9 m).
- **Hold LT**: the sight lases whatever is under the dot (RNG at the side of the sight). Aim at the top edge of the wall a man is hiding behind (AIRBURST +1.5 m) and the round goes just over it and bursts above him. Aim at a man (IMPACT) and it bursts on him.
- **Close in** (under 9 m) the round doesn't go off: it hits like a brick and bounces away.
- **The burst**: fireball, rising smoke, dust thrown along the floor, a scorch with embers; the shake and, close by, your hearing goes muffled with a ringing. Real fragments: they go through the men they reach, and cover stops them. A man a few metres out usually goes down; further out they get hit in an arm or a leg and limp or drop their aim.
- **X**: the cylinder swings out to the right, the empty cases fall, rounds go in one at a time; RT shuts it and fires with whatever's in.

Cloud evidence: `tools/check.sh` (22 new tests in `tests/unit/test_grenade_data.gd` and `tests/scene/test_m32.gd`; list in design §4.8). In-game captures with the Mobile renderer on the cloud's software Vulkan: `docs/previews/m32_ingame.png` (aimed, the burst, reload, hip marker) and `m32_ingame_blast.png` (an airburst over a wall, side-on). The tuning menu (Pause → Tuning) has a Launcher section for the arming distance, airburst offset, blast and fragments. Model previews `docs/previews/m32_*.png`. Not checked in the cloud: how the blast reads at night on the phone, the sounds by ear, and frame time with several bursts on screen.

Please try:
1. On the docks: fire from the hip at a squad behind a car or a stall. Then do the same aimed, on the top edge of their cover. Does the airburst feel like the right answer to men hiding?
2. Is 9 m of arming right? Too short makes it a point-blank cannon; too long makes it useless in the alleys.
3. Is the blast big enough? Too big? Does the smoke get in the way?
4. Does reloading a round at a time feel good, or should X fill all six in one go?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## Main menu and the slide launch — 2026-11-14 (waiting for the owner)

Owner (2026-11-14): open on a main menu with the operative leaning on a wall outside a Chinese restaurant in Chinatown, helmet off, smoking; customize options and the loadout there, with the loadout changing how he looks in the scene; then load in. And: the slide should work like Dishonored's (slide into a man and knock him into the air, no damage, for traversal and skill shots), and be shorter ("it gives it a really arena shooter vibe").

What's in the APK:
- **The game opens on the menu.** He leans on the window of the Sea View restaurant under the red lanterns, right boot on the wall, smoking: every ~10 s the cigarette goes to his lips, the ember flares and lights his face, then he breathes the smoke out. Menu on the left: **Begin**, **Loadout**, **Map** (◀ ▶: Chinatown docks / test range), **Options**, **Quit**. View also opens the loadout; Menu opens Options.
- **Loadout** opens the same loadout screen as in the game, over the scene; the camera moves so he stands on the left, wearing whatever the cursor is on. B saves it and goes back; Begin plays with it. Y still takes the helmet on and off.
- **Begin** fades to black and starts on the docks right there. **Pause → Main menu** goes back to it.
- **Slide**: about 7 m from a sprint now (was about 18). Slide into a man and he goes up in front of you (about 1.2 m, a second in the air) with a short slow-motion beat; no damage; he can't shoot until he's landed and recovered. Shoot him in the air and he flies on as a ragdoll.
- If you had saved gun tuning before, your saved slide friction and boost are dropped once so the shorter slide reaches your phone; everything else you tuned is kept.

Cloud evidence: `tools/check.sh` with the new `tests/scene/test_main_menu.gd` (opens on the menu with no player; the filter is on his lips during a drag and the ember flares; boots on the pavement and the wall; browsing a preset dresses him and applying it keeps it; Begin starts the game on the same map; Options shows only settings), the slide tests in `tests/scene/test_movement.gd` and `tests/unit/test_stats_system.gd`. Captures (compatibility renderer on the cloud's software GL): `docs/previews/main_menu.png`, `main_menu_drag.png`, `main_menu_loadout.png` (the Juggernaut preset on him), `slide_launch.png` (top: what you see; bottom: from the side). Not checked in the cloud: frame rate of the menu scene on the phone, how the smoke reads at night on the real screen, and the slide by feel.

Please try:
1. Does he read as your character at a glance? Is the pose right, and is the smoking too fast, too slow, too often?
2. In Loadout, flip through the presets. Is it clear on him what changes?
3. Slide into a gunman, then shoot him in the air. Is he up long enough? Too high or too low? (Pause → Tuning → Movement: "Slide launch: up" and "along".)
4. Is 7 m the right length for the slide, or should it be shorter still?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## S1 Survival foundation — 2026-11-15 (waiting for the owner)

Owner (2026-11-15): the action base is there, but there are no rules or progression; the main mode is wave-based survival. Pick a baseline character, one gun (Five-seveN, MP5 or Saiga) and one active, tuned down; get harder waves and, after each, a drop or a choice of two; be able to steer a run toward a build; bosses later. Keep today's mode. Design: `docs/design.md` §8.

What's in the APK:
- **Main menu: SURVIVAL** first. Today's mode is now **SANDBOX** (Loadout and Map still go with Sandbox).
- **Kit screen** (D-pad ▲▼ row, ◀ ▶ change, A deploy, B back): **doctrine** (Ghost, Reaper, Juggernaut, Marksman, Handler: the baseline body, and what the drops favour), **gun**, **active at Mk I** (only the ones that doctrine's body can run). He wears the doctrine's body in the scene as you flip through.
- **Waves** on the docks: wave 1 is 3–5 men, mostly the new **Blue Lantern** recruits (SMG, poor aim, panic early) and Gunmen; Enforcers from wave 2, a Red Pole from wave 3. They come in out of sight; the banner shows the wave and how many are left.
- **After every wave**: health and active charges refill, then the **supply drop** (the game pauses): a choice of two (◀ ▶, A) or one item delivered. Guns go on the wheel, parts into the body (the card says if something comes out or if it won't come online yet).
- **Every fifth wave** is a lieutenant wave (two Red Poles leading) standing in for a boss; it ends with a gold **boss drop**: your active goes up a mark (Mk I → II → III), or a new active.
- **Death ends the run**: the run-over screen, then A for the menu. The loadout screen (View) shows your body but can't change it.

Cloud evidence: `tools/check.sh` with `tests/unit/test_run_marks.gd`, `test_run_state.gd`, `test_survival_waves.gd`, `tests/scene/test_survival.gd`, `test_survival_menu.gd`. Captures (compatibility renderer, software GL): `docs/previews/survival_kit.png`, `survival_kit_juggernaut.png`, `survival_drop.png`, `survival_boss_drop.png`, `survival_run_over.png`. Not checked in the cloud: how it plays and how fast it gets hard, frame rate in late waves.

Please try:
1. A few runs with different doctrines. Which wave do you reach? Does it get hard too fast, too slow, or about right?
2. Do the Mk I actives feel weak enough that the upgrade means something, without feeling useless? (RX-9 Mk I: 4 s, SX-8 Mk I: 2 marks.)
3. Do the drops feel like decisions? Is a choice of two the right amount, and how often should it be one item?
4. Could you tell your doctrine was steering the drops?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## S1 The Hatchet Man — 2026-11-15 (waiting for the owner)

Owner (2026-11-15): "start work on the Hatchet Man melee focused enemy." Design: `docs/design.md` §8.8a.

What's in the APK:
- **The Hatchet Man**: a triad man with a hand hatchet or a Chinese cleaver (one or the other per man), no gun. Fast (6.8 m/s sprint), 95 health, no armour, hard to scare.
- **Far out** he sprints from cover to cover, each one nearer you and out of your sight, swinging round toward your side, and crouches a moment behind each.
- **Inside about 9 m** he charges, weaving if you're looking straight at him, and **vaults** anything waist-high in the way instead of running round it.
- **The chop**: about 3 m out the blade goes up high over his shoulder (that's your warning) and comes down about half a second later. It hits for about 40 on the bare suit (less with armour) and shoves you.
- **How to beat it**: sidestep, slide or jump past him while the blade is up (he can't turn fast enough), kill him first, hit him twice with the Five-seveN in the windup to stagger him, knife him (R3, one cut), or raise the fan shield (BW-6) and let it ring off the front.
- **Where**: Survival from **wave 4**. Sandbox on the docks: about one in six arrivals.

Cloud evidence: `tools/check.sh` with the new `tests/scene/test_hatchet_man.gd` (he carries a blade; runs 8 m in and the chop lands for the armour-scaled damage; a sidestep in the windup makes him miss; two quick rounds in the windup break it off; he vaults the 1 m crate but not the 2.4 m one; he crosses the crate to reach you and strikes; the flank point is 75° off your facing) and `test_actives.gd` (the fan shield turns a blade from the front, not from behind). Captures: `docs/previews/hatchet_man.png` (top: your eyes; bottom: from the side; sprint, vault over the crate, the blade up, the blow), `hatchet_man_poses.png` (the new animations), `enemy_melee.png` (the two blades). Not checked in the cloud: how the timing feels with a controller, how many at once is fair, frame rate with several on the docks.

Please try:
1. Survival to wave 4 or later, or Sandbox on the docks. Can you see the chop coming in time? Is half a second right?
2. Does dodging feel fair, and does staggering him with gunfire feel good?
3. Does he come from the side often enough, or does he just run straight at you?
4. Is about 40 damage per hit right, and are three at once in a wave too many?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## S1 The Incense Master, the first boss — 2026-11-15 (waiting for the owner)

Owner (2026-11-15): "It's time for the first boss of the triad map... he should spawn on wave 5... a massive triad enforcer with a bald head, a leather jacket, and a gold and diamond necklace... a powerful prosthetic arm that he uses both in ground pound and melee attacks, but can also launch something similar to the gauss cannon... the boss drop should be a gauss cannon upgrade or the original item... if you use the active that lets you hold projectiles it should work... a badass very short cutscene... when his health goes to zero, instead of dying he falls to one knee... a prompt to hit the right bumper... a first person execution... brutal head punches that ends up gibbing his head... examines his bloody fist and shakes off the blood." Design: `docs/design.md` §8.7a, §8.7b.

What's in the APK:
- **Wave 5 in Survival is his.** It opens with a 4-second entrance: he drops out of the sky in front of you, lands in a crouch with his fist in the street, rises, flexes the Gauss arm as it lights up, spreads his arms and roars; his name comes up. Then it's your eyes again, facing him. His escorts start arriving a few seconds later (about half a normal wave).
- **Him**: about 2.4 m, bald, goatee, tattoos, an open black leather jacket on a bare chest, a gold medallion with diamonds on a heavy chain, and a Gauss prosthetic where his right arm was (copper coils lit blue, rails, a gold knuckle duster). His name and a gold health bar across the top.
- **Close: the haymaker.** The arm cocks back by his side, then swings across at head height (about 48 and a big throw). Sidestep, slide or back off while it's cocked.
- **Close for a while: the ground pound.** Both fists go up over his head with a scream, then the arm goes into the ground: a shockwave out to 8 m (up to 55, and you're thrown). **Jump as it lands** and it misses you. It throws his own men too.
- **Far: the Gauss shot.** He plants and raises the arm; it charges for 1.5 s with a whine and a thin blue line pointing at you, which stops following you just before he fires. A real slug: about 64, and it goes through thin cover. Below half health he fires two.
- **The LC-6 catches it.** Hold LB in front of the shot: the slug hangs in the field as a fat blue-glowing rod; let go and it goes straight back at him. A Gauss slug staggers him (so does a lot of damage at once).
- **At zero he goes down on one knee** and stays there; the wave doesn't end until you finish him. Walk up and look at him: **RB EXECUTE**. You grab his collar, punch him in the face three times, the fourth (in slow motion) takes his head apart, he goes over backwards; then you lift the bloody fist, look at it, and shake the blood off.
- **His drop**: the GX-4 Gauss Arm at Mk I, or its next mark if you have it. If it would push out one of your actives (the whip is on the same arm, or your D-pad is full), you get a choice of it or the usual boss drop.

Cloud evidence: `tools/check.sh` with the new `tests/scene/test_incense_master.gd` (his hardware and bald, leathered, chained look; the haymaker lands for its armour-scaled damage and a sidestep makes him miss; the pound hurts on the ground and misses in the air; the Gauss shot is one Ballistics round that took 64 off the operative; the LC-6 holds his slug as a Gauss slug and throwing it back hurts and staggers him; at zero he kneels and gunfire, bursting and severing don't finish him; the execution needs you close and facing him, lands four punches, takes the head, counts the kill, shakes off the blood, hands control back and ends the slow motion; the rage; the entrance lands him in front of you and hands back control), `tests/scene/test_survival.gd` (wave 5 brings him with his entrance and escorts, the wave holds while he kneels, executing him and clearing the escorts brings the GX-4 boss drop, and it goes on the body), `test_run_state.gd` (his drop: the arm, then Mk II, then Mk III, then the usual drop; a choice when it would cost the whip), `test_survival_waves.gd`. Captures: `docs/previews/incense_master_intro.png` (the entrance), `incense_master_moves.png` (your eyes and from the side: standing, the shot charging and firing, fists up and the pound, the haymaker, on his knee), `incense_master_execution.png` (the grab, a punch, the head, the fist examined and shaken), `incense_master_arm.png` (the hardware). Not checked in the cloud: how the fight feels and how long it lasts with each starting gun, whether 1.5 s of charge is readable on the phone, frame rate on the docks with him and his escorts, how the sounds sound (synthesized, never listened to).

Please try:
1. Reach wave 5 with each gun. How long does he take? Too tanky, too soft, about right (he has 2,600)?
2. Can you read each attack in time: the arm cocked back, the fists up, the blue line?
3. With the LC-6: catch a slug and throw it back. Does it feel like it should?
4. The entrance and the execution: too long, too short, anything you'd add?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:

## S1 They come to you: the hunt, pin and flank, the last-hostile marker — 2026-11-16 (waiting for the owner)

Owner (2026-11-16): "They need to come to me... when there is one more enemy, I need them marked like with an arrow... once they realize where I'm at, they're coordinating together and they need to pin me down and kill me." Design: `docs/design.md` §5.6a.

What's in the APK:
- **No more hunting for the last man.** Two causes, both fixed: men who lost you used to stand down and wait where they were; and 8 of the docks' 20 spawn points had no walkable way out (tenement stairwells, the boat, the gallery, the cold room), so a man who arrived there was stuck for good. Those spawn points now sit on the nearest ground that connects, and a man who's stuck for 6 s anyway is moved somewhere you can't see.
- **They always know roughly where you are.** If nobody has seen you for 5 s, lookouts phone it in (within about 7 m) and they all come, running. Down to the last two: every 2 s, within 2 m.
- **They work together once they find you.** Up to two pin you (stay in cover, and when you duck they keep shooting at your cover for a few seconds), up to two run round to your side, the rest move up cover by cover every 5 s or so. You'll hear "Covering fire!", "Flank him!", "Move up!".
- **The last one runs out of places to hide**: with two or fewer left, men who ran away turn back.
- **LAST HOSTILE**: with one man left in a wave, a red arrow at the screen edge points at him (with the distance), or a red marker sits over him when he's on screen, through walls.

Cloud evidence: `tools/check.sh` (468 tests pass) with the new `tests/scene/test_squad_hunt.gd`: a straggler who forgot about you finds you; lookout tips land within 7 m of you and everyone heads there; with five men, contact makes 2 pinners and 2 flankers and the flank point is round your side; a flanker runs for his spot; a pinner fires at where you ducked and stops after 3.5 s, a man with no role doesn't; the last man stops running; every docks spawn point has a path to the player start; a man put on the boat is moved off it; the marker shows only for the last man, low-left for a man behind-left, over his head when he's ahead. Capture: `docs/previews/hunt_marker.png`. Not checked in the cloud: how hard the pressure feels in a real run (it may be too much on early waves), the new voice lines' sound (rendered with the same voice pipeline, not transcribed this time), frame cost on the phone (small: a role pass once a second).

Please try:
1. Survival to wave 3 or 4. When you break contact and hide, do they come looking within a few seconds? Too fast, too slow?
2. Do you feel pinned: rounds hitting your cover while someone comes round the side? Can you tell from the callouts what they're doing?
3. Is the LAST HOSTILE arrow easy to read? Should it start at two left instead of one (one number in `data/enemies/hunt.tres`)?
4. Is it too hard now? The knobs: how many pin, how many flank, how often they push.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the docks' navmesh islands (boat gangway, gallery stair, stairwell thresholds) should be fixed in the map itself on its next rebuild.

## Movement: stepping, not gliding — 2026-11-17 (waiting for the owner)

Owner (2026-11-17): "I want it to feel like someone is smoothly, buttery, creamy, smooth stepping, almost like the movement in the reboot 2019 Modern Warfare game, but instead it just feels like a camera is kind of gliding. The only movement that has the quality of feel I'm going for is the slide... I want the other movements to be creamy and crisp as well, so that I can rely on them and not play the game like just an arena shooter." Design: `docs/design.md` §5.7a.

What's in the APK:
- **You take steps.** Each stride of ground is a heel strike: the head dips onto that foot, nods, shifts over it and rolls onto it, then settles. Faster means longer strides and a slightly quicker cadence (about 2.5 steps a second walking, 3.2 sprinting). Half as much crouched, 30 % aimed.
- **Weight.** Push off and the view rocks back a touch; stop and it pitches forward over your feet; strafe and it leans in, then sways back when you stop.
- **The gun has weight too**: it rides the stride a beat behind your head, lags back and to the side as you get going, carries on over a stop, sinks as you jump and floats as you fall. The MG42 swings most, the pistols least.
- **Footsteps**: heavy boots on concrete, metal, wood or dirt (whatever you're on), the suit's kit rattling at a run, a thump when you land, a push-off when you jump.
- **Crisper on your feet**: stops plant in about 0.15 s instead of creeping, the first step builds and then arrives at speed firmly, a sharp turn costs a moment of speed and a sprint turns wider than a walk. **The slide and slide-hops are unchanged.**

Cloud evidence: `tools/check.sh` with the new `tests/unit/test_gait.gd` (one step per stride of ground, left-right alternating; cadence rises from walk to sprint; no steps in the air or standing; the head is lowest at the heel strike and dips after it; pushing off rocks back, stopping pitches forward, a strafe leans in; heavier guns lag more; everything settles when you stand; landing nods; footstep banks per surface), the updated `tests/unit/test_movement_config.gd` (a 90° turn costs some speed but recovers within 0.5 s; momentum above a sprint still carves; stops finish in 0.08–0.22 s with at most 3 ticks under 1 m/s; the first tick pushes less than the stride after it) and `test_walking_takes_steps_and_the_head_rides_them` in the test room. Traces from the game code: `docs/previews/gait_trace.png`. Not checked in the cloud: the feel itself on the controller, and how the footsteps sound through the phone speaker or headphones.

Please try:
1. Walk, stop, strafe left-right, sprint and stop in Chinatown. Does it feel like stepping now? Too much head motion, or too little?
2. Footsteps: too loud, too quiet, too samey? (Pause → Tuning → Gait: "Footstep volume".)
3. Snap turns and strafe switches: reliable and planted, or sluggish? (Movement: "Turn plant", "Turn rate".)
4. If something's off, the Gait sliders are: step sharpness, head bob height, sway, roll, heel-strike dip, nod and bounce, weight shift pitch/roll/speed, gun lag, gun tilt, gun heel-strike share, bob left aimed. Copy the values and send them.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the augment arms (`arm_rig.gd`) and the knife still have their own simple bob; move them onto the gait if the gun's feels right.

## Map 2, the Golden Dragon hotel; the Governor; the SL-9 Slagger — 2026-11-18 (waiting for the owner)

Owner (2026-11-18): "time for map 2 ... a luxurious Chinese 5 star hotel lobby, abandoned ofc but still fully lit ... waves spawn in elevators that release into the lobby and also enter from outside ... tight corridors that wind around a central lobby atrium ... the long sitelines of the massive atrium ... to stalk my foes", plus two guns: "The Governor", a tactical black polymer .45-70 lever action, and the first energy weapon, a makeshift welder-pistol that charges a ball of plasma. Design: `docs/design.md` §7.2 (map), §4.9 (guns).

What's in the APK:
- **The hotel** (Main menu → Map ◀ ▶ Golden Dragon hotel, then Begin or Survival; Pause → Map). A 15 m marble atrium with the fountain, chandeliers, reception, lounges and twin grand stairs up to a mezzanine gallery with a glass balustrade you shoot over; winding red-damask corridors (drywall: the Governor goes through them) round it, the Dragon Bar, restrooms, offices, tea lounge, ballroom foyer, a back stair in each wing, the lift hall, a staff service corridor, the entrance hall and the porte-cochère with the hotel car. Abandoned and fortified: dust, papers, sandbags, toppled sofas, luggage carts. Ceiling speakers still play.
- **Where they come from:** the six lifts (the floor lantern lights, a chime, the brass doors roll open and out they come; the doors close when the car's empty) and the street, through the glass doors. Same rolling rule as Chinatown in Sandbox; Survival waves the same way.
- **The Governor** (the wheel): 6+1 rounds of .45-70. Each shot is answered by the lever: thrown down and up, the case flying, the bolt and hammer moving, a two-part clunk in your ears and both rumble motors. A trunk hit kills and throws the man; limbs come off; it shoves a survivor off his feet. X loads round by round through the gate on the right.
- **The SL-9 Slagger** (the wheel): hold RT to charge (2.75 s to full: the ball of plasma at the emitter swells, the field bands strain, the gun trembles and the controller rumbles harder), let go to fire. Tap = fizzle. Hold 3 s past full = overload in your hands. A graze sets a man alight and he runs blind, screaming, dropping his gun; a charged hit to the body burns a hole you can see through and the bolt goes on into the next man; an arm or leg comes off cauterised and burning, a full charge burns it to charred chunks; it bursts on walls in a splash of fire that lights up anyone standing there.

Cloud evidence: `tools/check.sh` (515+ tests; new `tests/scene/test_hotel.gd`: indoors, six lifts, spawns only in the cars and on the drive, the player starts standing, the grand stair is a walkable ramp at the right height, the navigation reaches the gallery, shut doors hide a car and a spawn in it chimes and opens it; `test_governor.gd`: 6+1, the lever throws and the hammer cocks, round-by-round reload to 7, a chest hit kills, a thigh hit takes the leg; `test_slagger.gd`: hold and release fires with the charge built, 2.75 s to full, a tap fizzles, holding past full overloads, a full charge burns through the chest, a graze sets him alight and running, a charged arm hit takes it off with no bleeding). Screenshots of the hotel from the capture cameras and of both guns (lever thrown, gate loading, the charge at 85 %, the field straining past full, bolt hits on the range). Not checked in the cloud: the frame rate on the Moto G (the hotel is ~75k triangles, 98 meshes; the atrium is the busiest view), the sounds and rumble on the controller, and how fast the plasma bolt feels.

Added after the first build: the gallery's glass balustrade and the glass front break (shoot a pane out and knock a man through it), fire spreads from a burning man to the men he runs into, and the Tuning screen has Lever and Plasma sections (Pause → Tuning with the gun out).

Please try:
1. Hotel, Sandbox: hold the gallery and stalk across the atrium, then fight through the corridors. Do the lifts feel like the place they come from? Too dark or too bright anywhere? Lost anywhere?
2. The Governor: does the lever clunk feel right (timing 0.16 s after the shot, 0.42 s stroke)? Recoil too much or too little?
3. The Slagger: charge time, how big the ball gets, how strong the recoil is at full, the bolt speed (58 m/s at full). Does a graze read? Do the holes and burning limbs read?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the right hand stays on the grip while the lever swings (the M14/P arms are one mesh): split the arms and move the hand with the lever if it reads badly. The Slagger has no HUD charge meter (the ball is the meter). Lightmap tuning from the phone.

## The Steyr AUG A1 — 2026-11-20 (waiting for the owner)

Owner (2026-11-20): "I think there's an automatic rifle, like an assault rifle niche that needs filled ... a really awesome AUG model. It's super realistic. If you need to look at reference pictures and superimpose them, do that." Design: `docs/design.md` §4.10.

What's in the APK:
- **The AUG A1** (the weapon wheel; Survival drops from wave 2). The Austrian Army StG 77: olive stock, black receiver and carry handle, the 1.5x scope, the folding foregrip, the clear 30-round magazine.
- **The model was traced from photos of a real StG 77**, not drawn from memory, then rendered on top of the photo to check it (`docs/previews/aug_overlay.png`: the red line is the model's outline over the photo).
- **Trigger:** squeeze RT part way for single shots, pull it all the way for automatic (680 rpm), like the real AUG's two-stage trigger.
- **LT** goes through the scope: 1.5x, the StG 77's circle reticle (aim at its centre).
- **The magazine is see-through:** the rounds you fire disappear from the stack and the follower rides up; a new magazine comes up full. An empty reload pulls the cocking handle on the left.

Cloud evidence: `tools/check.sh`, 528 tests passed, including the new `tests/scene/test_aug.gd` (6 tests: 5.56×45 at 1.77 kJ, 680 rpm, 30 + 1; a full pull fires automatic, a light pull one round, then squeezing through goes automatic; LT ends in the scope view at 1.5x and the viewmodel steps aside; the clear magazine shows 25 rounds after 5 shots and the follower moves up, 30 after a reload; an empty reload works the handle) and `test_weapon_assets.gd` (parts, the shell, rounds and follower ride on the magazine, 30 slot-coded rounds, 15.5k triangles, compressed textures). In-game captures (software Vulkan): `docs/previews/aug_ingame.png` (hip, a burst with 19 left in the clear magazine, the scope, the reload). Renders: `aug_beauty.png`, `aug_side.png`, `aug_left_side.png`, `aug_receiver.png`, `aug_front.png`, `aug_mag.png`, `fp_arms_aug.png`. Not checked in the cloud: the frame rate on the Moto G (15.5k triangles with the rounds, one transparent shell), the sounds and rumble on the controller, where the second stage of the trigger feels right on your controller (85 % travel, `full_auto_pull` in `data/weapons/aug.tres`).

Please try:
1. Light pull vs full pull on RT: does the switch to automatic land where it should?
2. The scope: is the circle the right size? The zoom (1.5x) and how long it takes to get behind it (0.24 s)?
3. The hip view: the bullpup puts the stock close to your face; is it too big on screen?
4. Recoil and sound against the MP5 and the M14/P.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the reload is a pose and a magazine drop (the hands don't move off the grips), as on the other guns.

## The SPAS-12 — 2026-11-20 (waiting for the owner)

Owner (2026-11-20): "do the same thing for the SPAS 12 ... the stock folded up ... one-to-one with the actual SPAS 12 ... exclusively pump ... after every shot, almost like the old Doom games ... raise the barrel and do the pump ... more damage and a little more range ... a slightly tighter spread ... a smaller reticule ... It also needs a boom." Design: `docs/design.md` §4.11.

What's in the APK:
- **The SPAS-12** (the weapon wheel; Survival drops from wave 2), stock folded over the top with the hook up.
- **Traced from a studio photo of a real one, folded**, at its real size (810 mm), and checked by laying the model's side view over the photo (`docs/previews/spas12_overlay.png`: top, the model in orange over the photo; bottom, where they differ in red and blue).
- **Pump only:** after every shot the gun comes up, your left hand racks the pump back (the red hull flies out) and slams it home, and the gun goes back down. 0.74 s a shot, against the Saiga's 0.16.
- **Against the Saiga's buck:** about 38 % more damage a shell, 190 m range instead of 160, a tighter pattern (2.6° against 3.4°) and a ring about 23 % smaller, the same shape.
- **LT** shoulders it; the folded stock covers the sights, so the ring stays on screen, smaller.
- **X** loads a shell at a time (8 + 1); RT with a shell in stops and fires.
- **Sound:** a new layered stereo shot (crack, bark, chest punch, sub boom, steel), a long rolling tail, and a heavy "shuck ... CHUNK" pump.

Cloud evidence: 537 tests pass (212 unit, 325 scene), including `tests/scene/test_spas12.gd` (7) and the SPAS checks in `test_weapon_assets.gd` (parts, 810 mm, budget, the support arm, 2K VRAM-compressed textures on the phone). In-game captures: `docs/previews/spas12_ingame.png` (hip, the shot, raised with the pump back and the hull flying, pump home, aimed, reloading). Renders: `spas12_beauty.png`, `spas12_side.png`, `spas12_left_side.png`, `spas12_rear.png`, `spas12_stock.png`, `spas12_pump.png`, `fp_arms_spas12.png`. Not checked in the cloud: how the sounds actually sound (they were checked by meter and spectrogram, not by ear), rumble, frame rate on the Moto G (17.9k triangles plus 7.8k for the arms).

Please try:
1. The rhythm: is 0.74 s between shots right? (Pause → Gun tuning → Pump: start delay, stroke time.)
2. The raise: too much, too little? Does it block your view of the target too long?
3. The boom: on the phone speaker and on headphones, against the Saiga and the Governor.
4. Aiming: the gun drops low with the hook under the ring. Keep it, or bring the gun up more?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the reload pose rolls the gun but doesn't show the loading port well; the hands don't move to load shells (as on the Governor).

## The .44 Magnum — 2026-11-23 (waiting for the owner)

Owner (2026-11-23): "the revolver, a wheel gun ... a beautiful looking 44 Magnum with ... reflective stainless steel chrome, maybe a nice wooden handle ... really, really punchy recoil and a nice smoke effect smoking from the barrel ... jump out of your hand almost ... modeled after a real picture of one ... blowing people's fucking heads off ... another real sound." Design: `docs/design.md` §4.12.

What's in the APK:
- **Smith & Wesson Model 629**, .44 Magnum, 6" barrel, polished stainless, red wood target grips with checkered panels. In the weapon wheel under **Pistols**; Survival drops from wave 2.
- **Traced from a photo of a real one** (a stainless 6" 629 with wood target grips, CC0 on Wikimedia Commons), at its real size (295 mm), checked by drawing the model's outline over the photo (`docs/previews/magnum44_overlay.png`).
- **The leap:** every shot the gun is thrown about 38° up out of your grip and hauled back down in a quarter second, with a hard camera kick, a view shake, a field-of-view punch and both rumble motors. Back on target for the next pull (0.3 s).
- **Smoke:** a cloud out of the muzzle every shot, jets from the cylinder gap, and the barrel keeps smoking for a couple of seconds (longer after several shots).
- **Heads come off:** a hollow point to the head bursts it (tested at 15 m); one to the chest does about 140, more than any triad can take.
- **Six rounds, speedloader:** X swings the cylinder out, the ejector throws all six cases, a speedloader puts six back at once, the cylinder snaps shut. 1.9 s.
- **Sound from real recordings:** a real revolver's shot over a big-bore .45's range boom (the loudest gun in the game on a phone speaker), a range tail, and a real latch, ejector, speedloader, snap shut and dry fire. Listen: `docs/previews/magnum44_sound_preview.wav` (three shots, a reload, a shot).

Cloud evidence: `tests/scene/test_magnum44.gd` (4: the gun, the leap/smoke/cylinder, the speedloader reload, head and chest kills) and the 629 checks in `test_weapon_assets.gd` pass. In-game captures: `docs/previews/magnum44_ingame.png` (hip, the leap, the barrel smoking, aimed, swung out, the speedloader going in). Renders: `magnum44_beauty_left.png`, `magnum44_beauty.png`, `magnum44_cylinder.png`.

Please try:
1. The leap: too much, too little, too slow to come back? (Pause → Gun tuning → Hand cannon.)
2. The smoke: enough? Too much in your face after a few shots?
3. The shot on the phone speaker and on headphones, against the SPAS-12 and the Governor.
4. Aiming: the shared pistol hands; can you see the sights well enough?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the hands are the shared pistol hands and don't move during the reload (the speedloader floats in on its own), as on the other guns; a real reload goes muzzle down, but these hands would then hide the cylinder.

## The MP40 — 2026-11-29 (waiting for the owner)

Owner (2026-11-29): "another gun ... in the submachine gun category ... an MP40 ... the same procedure you used with the other guns where you traced the outline of it, of a real picture ... real sounds ... a little bit of a slower firing, but more damaging submachine gun that rewards aiming down the sights and good shot placement more than running and spraying and praying. But still a submachine gun. Make it pretty close to how an actual MP40 would perform." Design: `docs/design.md` §4.13.

What's in the APK:
- **MP40**, stock folded, in the weapon wheel under **SMGs** (D-pad right from the MP5); Survival drops from wave 2.
- **Traced from a photo of a real one** (a 1943 Erma MP40, Wikimedia Commons), at its real size (614 mm folded). The photo was slightly bent by the camera, so it was straightened first; the model's outline drawn over it: `docs/previews/mp40_overlay.png`.
- **Works like the real gun:** it fires from an open bolt, so the cocking handle on the left runs forward and back with every shot; 32 rounds and no "+1". Run it dry and the bolt stays forward: the empty reload is longer (2.9 s against 2.25) and ends with the handle pulled back.
- **Slower, harder hitting:** 522 rounds a minute (the MP5: 800). Each round does about 1.35× the MP5's (measured: 91 against 68 to a gunman's chest at 10 m): one doesn't drop a gunman, two always do.
- **Aim it:** on the irons a burst stays tight even on the move (0.33° after a long burst); from the hip it is loose and gets looser the longer you hold the trigger (6° walking at the end of a long burst). Recoil climbs steadily, mostly straight up, little sideways. No firing on the sprint; slightly slower to the sights than the MP5.
- **Sights:** the classic picture, the post in its ring hood sitting in the rear leaf's V.
- **Sound from real recordings:** I found no clean, free recording of an MP40 (Freesound's search couldn't be run from the cloud; the only free MP40 recording found is a 1944 film soundtrack), so the shot is a Carl Gustav m/45, a Swedish 9 mm submachine gun of the same years that works the same way (open bolt, blowback); the magazine and cocking sounds are cut from a real pistol's handling, pitched down. Listen: `docs/previews/mp40_sound_preview.wav` (a ten-round burst, then a reload).

Cloud evidence: `tests/scene/test_mp40.gd` (4) and the MP40 checks in `test_weapon_assets.gd` and `test_weapon_wheel.gd` pass. In-game captures: `docs/previews/mp40_ingame.png` (hip, a burst with the bolt forward, on the irons, the magazine out, run dry with the bolt home, the cocking). Renders: `mp40_beauty.png`, `mp40_beauty_right.png`, `mp40_receiver.png`, `mp40_left.png`.

Please try:
1. Is it slow enough and hard-hitting enough against the MP5? Too punishing from the hip?
2. The sight picture: clear enough on the phone? Is the back of the receiver too big under the sights?
3. The shot on the phone speaker and on headphones, against the MP5 and the AUG.
4. The bolt running with every shot: visible enough from the hip?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the shot is a close cousin (Carl Gustav m/45), not an MP40; if a free, clean MP40 recording turns up it can replace it. The hands don't move during the reload, as on the other guns.

## The adaptive score and stingers — 2026-11-27 (waiting for the owner)

Asked (2026-11-27): "Adaptive Industrial Combat Score & Event Stingers" — a music director with three layers that follow the fight, RX-9 dropping the score under water, the hotel's jazz ducking in combat, and short stingers for the big moments.

What's in the APK:
- **Music in every fight**, silent on the menu. Survival, the waves in the range, and Sandbox on both maps.
- **Three layers** that fade with the fight: a dark sub-bass and distant-metal **Tension Pulse** while nobody is shooting; a syncopated industrial **Combat Drive** that comes in when men engage you (or you get hit) and stays 7 s after; a low-brass and heavy-drum **Boss Threat** while the Incense Master is up.
- **RX-9**: the score sinks into a muffled, slower, lower throb while time is dilated.
- **Golden Dragon**: the lobby and bar jazz drops back and goes muffled during a wave or a fight, and swells back between waves.
- **Stingers**: wave start, wave cleared, supply drop (instead of the old click), an active reaching Mk III, the boss going down on one knee, and death.
- **Pause → Music**: Full / Medium / Low / Off.

Listen before playing: `docs/previews/music_preview.mp3` (72 s, mixed offline from the game's own files): tension → wave start → combat → RX-9 at 0:20 → boss at 0:31 → kneel → wave cleared → supply drop → Mk III → run over.

Cloud evidence: `tests/unit/test_music.gd` (4: files and the 6 MB budget, layers following the fight, the RX-9 filter and pitch, the lounge ducking and swelling) passes. A headless run of the hotel captured the Music bus mixing (combat adds about 5 dB over tension) and the Lounge bus at −16 dB with men engaged. I can't hear the music; the spectrograms look as intended, but how it sounds is your call.

Please try:
1. Is the music too loud or too quiet against the guns? (Pause → Music, and tell me which step felt right.)
2. Does Combat Drive come in at the right moment, and does it drop out too soon or too late after a fight?
3. RX-9: does the under-water sound feel heavy, or just muddy?
4. The stingers: any that annoy after a few waves?
5. In the hotel: does the jazz come back nicely between waves?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the Straw Sandal (next boss) gets the Boss Threat layer automatically; a theme of his own could come later.

## The Clinch's throw and Launch; the music and the real gun sounds actually in — 2026-11-30 (waiting for the owner)

Owner (2026-11-30): "tune the newly developed clinch system so the throwing is better ... more of an animation showing you, like, use your arm and your body to throw them. But if that doesn't seem feasible to do in a way that's convincing, then don't ... when you throw the enemy, I don't need to enter the dive fire stance, but when I launch off an enemy, I do ... the launch needs to have more of an arc. I need to have more of a chance to get shots off ... verify whether the gun sounds have all been fixed and if the music is currently in the game, because I'm not hearing either of those." Design: `docs/design.md` §5.7c, §6.1, §4.14.

Why you heard neither: the music (2026-11-27, branch `ccr-e99aeb41-mzt5vf`) and the gun-sound pass (2026-11-27, branch `ccr-0e9432fa-ebu2d2`) were finished and pushed, but no pull request was ever opened for either, so they never reached main. Each push rebuilds `dev-latest`, so the Clinch and MP40 builds after them replaced those APKs with builds that had neither. Both are merged into this build.

What's in the APK:
- **Music**: the adaptive score plays in Survival and in Sandbox on both maps (silent on the main menu and in boot camp drills). Pause → Music: Full / Medium / Low / Off. Details in the 2026-11-27 entry above.
- **Gun sounds**: every firearm's shot and tail is cut from a real recording (the table in design §4.14). Not firearms, so still synthesized: the RC-6 rail carbine, the SL-9 Slagger, the GX-4 Gauss arm.
- **The throw** (RB while holding a man): a short wind-up, then the heave. Your shoulders turn and he's swung across and lifted off his heels; then your body unwinds, you step into it, the left prosthetic arm shoots out after him with the hand opening, and the sidearm swings out of the way. He flies toward the crosshair. **No dive**: you stay on your feet, and your own gun comes back 0.45 s later. A tap throws after the 0.17 s wind-up; hold RB for the Overcharge as before (it coils deeper).
- **The Launch** (A while holding): a much higher, floatier arc that hangs at the top right over him, about 2.8 m up and 2 s in the air (it was about 1.7 m and 1 s), less push backwards so you stay over him, and 0.9 s of slow motion after the push (was 0.5). He stays face-down 3.2 s, the whole flight. A in the air is still the dropkick.
- Pause → Tuning → Clinch has new sliders: throw wind-up, follow-through, step; Launch gravity, apex hang, slow-motion length. Older saved Clinch tuning is dropped so these numbers apply.

Cloud evidence: every one of the 46 firearm sound files the gun-sound pass makes was rebuilt here from the real recordings and is byte-identical to the game's; the MP40, the .44, the SPAS-12 and the MG42 (their own real-recording builders, 36 files) too. The music: `tests/unit/test_music.gd` (4) and `tests/unit/test_audio_feedback.gd` (5) pass, and headless runs of the real maps show the score starting and the combat layer coming in: Survival on the docks (armed at wave 1, combat drive in by 4 s), Sandbox on the docks and in the hotel. The Clinch: `tests/scene/test_clinch.gd` (7) and `test_dropkick.gd` (8) pass; the throw test now checks the wind-up comes first, there is no dive, and the body and arm go out after him; the Launch test checks over 2.2 m and over 1.6 s in the air. Captures: `docs/previews/clinch_throw.png` (holding him, wind-up, release, arm out, tumble, the wall), `docs/previews/clinch_launch.png` (the knee, off his back, rising, firing down, the top, coming down; 14 rounds fired before landing at a scripted 10 a second). The capture demo measured the Launch at 2.79 m and 1.96 s.

Please try:
1. Music: do you hear it now? Too loud or quiet against the guns?
2. Gun sounds: any that still sound fake or wrong?
3. The throw: does the wind-up feel physical, or does 0.17 s make RB feel laggy? (Pause → Tuning → Clinch → Throw wind-up.)
4. The Launch: enough time to get shots off now? Too floaty, too high indoors in the hotel?

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the throw's body motion is procedural camera, arm and gun movement in first person; the operative's full body isn't animated for it (nothing shows it in first person). Tests can't hear the music or the guns: that's for your ears.

## Map 3, Red Teak (紅柚木), the first day map — 2026-12-01 (waiting for the owner)

Owner (2026-12-01): "another map ... an illegal mining / logging site run by the triads in some place in like Vietnam or Thailand ... blood on rice paddies ... a sense of scale with the background and skybox ... very important that this one is during the day ... a central camp structure with a cabin ... a campfire, food ... spawn points all over the place, a lot of them in the woods, out of sight ... a little navigable section of the woods ... use trees as cover ... poke, disengage, run in, drop kick, throw, shoot ... disengage, come back, hunt another pack." Design: `docs/design.md` §7.3.

What's in the APK:
- **Red Teak** (Main menu → Map ◀ ▶ Red Teak camp, then Begin or Survival; Pause → Map). You start on the longhouse verandah looking south over the camp, the paddies and the valley. A clearing of red laterite: the stilt longhouse (ramps front and west, a verandah, a main room behind half walls you shoot over with the mahjong and count tables, a bunk room), the blue cook tarp with food, the campfire with smoke, the generator, the water tower, a spirit house, motorbikes. East: the log yard (teak stacks for cover, the triad's red seal on the ends), the sawmill and a loaded logging truck on the road out. South-west: the open mine pit with a ramp, a mud pond, a sluice, a pump and an excavator. South: four flooded paddy terraces with rice, dikes and a field hut, a fence at the drop. North and west: the woods, rising, with big buttressed trees, bamboo, bananas, ferns, fallen logs and boulders.
- **The view:** terraced rice down the hillside to a valley 60 m below (paddies, a river, hamlets) and 37 limestone karst towers out to 1.4 km in the haze, cumulus overhead.
- **Daylight:** baked sun and sky with the canopy's dappled shade; the sun lights your gun and the men, and your gun goes dark under the verandah or the trees. Leaves sway; the paddies carry the sky.
- **Enemies** from 22 spawns, 15 of them in the woods. Sandbox: 8, then 3 at a time; more hatchet men, dogs and flamers than the docks. Survival: the usual waves.
- **Sound:** cicadas, birds and a far gibbon, the generator, the campfire, a radio bolero in the longhouse, frogs in the paddies, the mine pump.

Cloud evidence: `tests/scene/test_jungle.gd` (5 tests: daylight map with every mesh kind and a sun, the player standing on the verandah, the ground solid at the camp, the pit floor and the north slope, paths from the camp to the woods, the west, the paddies and the pit floor, spawns kept and mostly in the woods); the Chinatown, hotel and menu tests pass with the shared changes. Screenshots from ten capture cameras, a line-up of three men in the camp, and a Sandbox run with spawns on (7 men in, firing). Lavapipe (software) counts in the views: 85–190 draw calls, 110k–255k triangles. Not checked in the cloud: the frame rate on the Moto G. The leaves are alpha-cut cards, which is the real cost on a Mali GPU (overdraw), worst looking up in the woods. Pause → Map cost test now has a "sun_shadows" row.

Please try:
1. Sandbox on Red Teak: poke from the treeline, fall back into the woods, run in. Do the woods work as cover? Too dark or too bright anywhere (the longhouse inside, under the canopy)? Can you read men in the trees?
2. Does it feel like day, and like the place you described? Does the vista sell the scale?
3. Frame rate in the woods, in the camp, and looking out over the paddies.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: blood stains baked into the paddies' dikes and the field hut (now only the gore system's own); a shallow-water splash for shots into the paddies (they hit the mud under them); a lower-cost foliage setting if the woods are heavy on the phone.

## Red Teak & cross-map transition optimization pass — 2026-12-01 (waiting for the owner)

Owner (2026-12-01): Red Teak ran at ~20 fps at the same settings where Chinatown and Golden Dragon hold 55–60 fps, and returning to the Test Range afterwards in the same session ran ~20 fps worse than before.

What was fixed:
- **Red Teak (Part A):**
  - **No phantom Chinatown reflection probes:** `NightAtmosphere._build_probes()` fell back to Chinatown's 8 hardcoded probes when a map had no `"probe"` markers, rendering 48 cubemap faces on load and running multi-probe IBL on every lit pixel (`-38 MB VRAM`). Day maps now use the sky radiance directly unless they list their own probes.
  - **No 125k-tri real-time sun shadow pass:** `jungle_day.tres` now disables `sun_shadows` (eliminating 45 shadow-only proxy meshes and an alpha-tested foliage shadow pass); a lightweight single sun-direction ray from the camera smoothly darkens the operative's gun under the verandah, cabin roof or cook tarp at zero GPU cost.
  - **Unshaded baked daylight shaders + mipmapped lightmaps:** `world_jungle.gdshader`, `terrain.gdshader` (top-2 height-blended splat with explicit `textureGrad`), and `paddy_water.gdshader` (analytical sun glint) now run `unshaded, shadows_disabled`, eliminating Mobile PBR lighting/IBL overhead and skipping `jungle_normal.webp` (`-25 MB VRAM`). `foliage.gdshader` and `far.gdshader` moved lighting, translucency (`pow` -> `x²·x²`), vertex tint, and fade scissor threshold into `vertex()`, leaving foliage `fragment()` as 1 texture fetch + multiply + scissor. All map lightmaps (`world`, `world_dry`, `world_jungle`, `terrain`) now use `filter_linear_mipmap`.
  - **Early-Z draw order, occlusion, distance culling & cell merging:** draw priorities now put gun (0) -> men (1) -> near/mid/far opaque world & terrain (2..5) -> water (6) -> alpha-cut foliage & grass (7) -> far vista (8). Added conservative occluders for the longhouse walls/roof, trucks, and buried hillside cores; added `visibility_range_end = 42 m` on grass and `lod_bias = 0.45` on far karst hills; pruned ~358 unreachable border-wall colliders outside `PLAY`; reused physics query objects in `Squad.build_cover()`. `raw_assets/levels/jungle/optimize_cells.py` (hooked into `bake.py`) merged tiny outer cells (206 -> 81 meshes) and deterministically thinned stacked unreachable border-wall (-9,161 cards, remaining scaled 1.18×) and high-canopy (-2,193 cards, 1.10×) foliage while preserving 100% of undergrowth, mid canopy, rice paddies and distant hill blobs.
  - Disabled accidental `create_shadow_meshes=true` on 8 newer weapon/augment/arm `.gltf.import` files.
- **Cross-map transitions & Test Range (Part B):**
  - **Autoload cleanup on `scene_changed`:** `Gore`, `Fx` (including `ExplosionFx` idle uniform skip), `Ballistics`, `Grenades`, `PlasmaBolts`, `TimeControl`, `Sfx` (3D voices + muffle/concussion), `DebugOverlay`, `TuningMenu`, and `RagdollBudget` now clear cleanly on every map switch instead of carrying active blood decals/drops/gibs, bullet holes, debris, shells, particles, slow-mo, and audio filters into the next map.
  - **`AdaptiveResolution` reset + 1.5 s load grace:** switching maps now restores native `max_scale` (`1.0`) immediately and ignores the first 1.5 s of pipeline/upload frames so a slow map (or a load hitch) cannot leave the Test Range stuck at 60% scale with Mobile Vulkan's extra upscale pass.
  - **Tripo cache release between maps:** `EnemyBody.clear_caches()` and `TriadMeshBaker.clear_ready()` release unreferenced Tripo skins/merged meshes on `scene_changed` so switching back to Test Range returns to baseline VRAM (~161 MB vs ~200 MB before).
  - **Test Range shadows & async safety:** `TestRoom` Sun now uses single-cascade `SHADOW_ORTHOGONAL` instead of 4-split PSSM; guarded `ChinatownMap` async navmesh/spawn callbacks and aligned navmesh voxel heights to remove engine warnings.

Cloud evidence (Vulkan Mobile llvmpipe, 0 enemies):
- **Red Teak (960×540 uncontended):** `active` 104 -> 64 draws, 211k -> 148k tris, GPU 577 -> 243 ms (**2.4×**); `cam_camp` 152 -> 73 draws, 238k -> 150k tris, GPU 504 -> 337 ms (**1.5×**); `cam_jungle` 126 -> 71 draws, 233k -> 134k tris, GPU 1601 -> 333 ms (**4.8×**); `cam_paddies` 172 -> 84 draws, 227k -> 162k tris; `cam_cabin` 155 -> 76 draws, 253k -> 164k tris; VRAM **240 -> 178 MB** (-62 MB). Side-by-side screenshots confirm identical daylight look, canopy lushness, verandah gun shade, water reflections, and zero occlusion pop-in.
- **Map transition (`TestRoom -> Red Teak (combat) -> TestRoom`, 320×180 Vulkan):** VRAM returns to baseline (`162.0 -> 223.9 -> 160.9 MB`; previously leaked `+46 MB` to `199.9 MB`), with 0 carried-over gore/fx/ballistics state and 0 orphans.
- **Validation & tests:** `validate_scripts.gd` 289/289 clean; `tools/check.sh` passes on `test_map_transition`, `test_jungle`, `test_chinatown`, `test_hotel`, `test_test_room`, `test_perf_tuning`, `test_texture_sizes`, `test_gore`, `test_blood`, `test_ballistics`, `test_time_dilation`, `test_menus`, `test_mesh_baker`, `test_music`, `test_audio_feedback`, `test_m32`, `test_slagger`, `test_gauss_arm`, `test_range`, `test_squad_hunt`, `test_main_menu`.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups:


## Triad weapons traced from photos, the Grenadier and the revolver Enforcer — 2026-12-01 (waiting for the owner)

Owner (2026-12-01, after the cousins' Thanksgiving playtest): turn the triads' weapons into real models from photos, the way the AUG and the SPAS-12 were made (the Hatchet Man's too); a Grenadier with the grenade launcher and a black Gears-style bandana; an Enforcer, "powerful, sturdy, fast, and aggressive", who uses cover and a revolver. Not in the weapon wheel.

What changed (design §5.6c, §8.8d, §8.8e):
- Gunmen carry a traced Type 56, the Bruiser (the old pump-gun Enforcer) an Ithaca 37 riot gun, the Red Pole and Blue Lanterns an Uzi, the Hatchet Man a real Plumb half-hatchet or a Chinese cleaver. The Enforcer has the .44 Magnum, the Grenadier the M32.
- The Grenadier lobs real 40 mm rounds over cover at you or where you were; a red ring shows where each lands. He backs off if you get inside 11 m. His blast hurts his own men.
- The Enforcer runs cover to cover at you (6.2 m/s, 150 health, plates) and stands and shoots inside 6 m.
- All three maps spawn Bruisers and Grenadiers; Survival from waves 2 and 3.

Cloud evidence: `tests/scene/test_triad_arms.gd` (6 tests: every weapon one textured draw under 5k triangles with compressed maps; a lob lands where aimed and flattens under a ceiling; the Grenadier lobs at the operative, marks it and it hurts; he doesn't fire inside his arming range and backs off; the Enforcer carries the .44 and closes in; the maps spawn every role); `test_enemies`, `test_clinch`, `test_flamer`, `test_attack_dog`, `test_survival_waves`, `test_wardrobe`, `test_tripo_bodies`, `test_hatchet_man`, `test_rigid_merge` pass. Photo matches `docs/previews/triad_arms_*_overlay.jpg`; in the game `triad_arms_ingame*.jpg`.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: the rig's left hand is baked at one place for every gun (cups the Uzi's barrel nut, sits just behind the Ithaca's forend, round the .44's muzzle); a one-handed revolver stance and per-gun hand poses would need new clips. The Grenadier has no "Grenade!" callout yet (needs a new voice line).


## Plan 2026 W1–W2: Stealth/Drone Fixes, HUD Telemetry & Survival 2.0 Field Terminal — 2026-12-11 (waiting for the owner)

Plan: `Plan 2026.md` Workstreams **W1** and **W2** (W3+ intentionally untouched for the next session). Design: `docs/design.md` §8.2–§8.5, §8.10, §8.12.

What's in the build:
- **Stealth & Drone fixes (W1):**
  - Wave lookouts (`Squad._lookout_tip`) now pause while cloaked (`TC-4`) and widen uncloaked scatter for low-signature builds; `AttackDog` drops visual lock beyond close scent range and slows to a search trot against cloaked operatives.
  - Remote blasts (`EventBus.blast_heard`: Shrike Drone detonations, grenades, Flamer can ruptures > 2.5 m away) no longer break `TC-4` cloak or drain charge; enemies investigate the blast location rather than the hidden operative. Suppressed fire under `TC-4` costs substantially less charge and reveal time; piloting a Shrike while cloaked halves active cloak heat and cloaks the operative stand-in.
  - Enemies now spot, react to, scatter from (< 6 m, morale drop), and shoot down flying `SD-3` Shrike drones (25 HP hitbox).
  - Unaware / cloaked-flank shots deal `1.35×` ambush damage and rattle nearby witnesses; R3 stealth back-takedowns deal `2.5×` quietly; RB Clinch bypasses Brace on unaware targets.
  - Combat HUD adds low-overdraw **Power Reserve** and **Stored Heat** micro-bars beneath the health bar (dimmed at rest, flagging `BROWNOUT` and `OVERHEAT — NO REGEN`), plus a gold **Overshield** overlay bar.
  - Added dedicated `Voice` and `Radio` audio buses (with Pause menu volume sliders) and `VoiceBank` preloading so enemy callouts never hitch on synchronous `load()`.
  - `KitScreen` displays the active map name and personal bests; `RunOverScreen` adds **RETRY RUN** alongside **MAIN MENU**.
- **Survival 2.0 — Requisition Tracks, Creds Economy & 4-Tab Field Terminal (W2):**
  - **6 Requisition Tracks** (`Phantom`, `Velocity`, `Reaper`, `Siege`, `Marksman`, `Handler`), each with its baseline frame, ordered `core_chain`, recommended weapons, and UI accent color (`tools/run/gen_pool.py` → `data/run/survival.tres`).
  - **4-tab Between-Wave Field Terminal** (`TerminalScreen`, replacing `DropScreen`):
    1. **Requisition:** Always 3 targeted cards (`TRACK`/`PREREQ`/`PIN`, `SYNERGY`, `WILDCARD`) with live stat deltas and amber `NEEDS +N CAP` badges; 1st pick FREE, 2nd card buyable (`120–180c`), Reroll (`50c`, `+35c`/reroll), Scrap Free Drop (`60 + 10×wave`), and Wishlist Pin (`Y`) that chains missing prerequisites automatically.
    2. **Upgrade Bench:** Direct Active Mark Upgrades (`Mk I → II` `160c` W3+, `Mk II → III` `280c` W6+/Boss, or free Boss Salvage token), Passive Overclock (`140c`, `+20%` stats / `-25%` mass & heat), permanent Frame Capacity Expansion (`+2` up to 4×: `110/170/240/320c`), and Track Pivot (`100c`, W4+).
    3. **Surgical Bay:** Live body telemetry, free D-pad active reordering, and hardware uninstalls (`+45c` starters / `40%` refund) with amber dependency warnings + confirm when removing an active's prerequisite.
    4. **Field Supplies:** Full Ammo Resupply (`45c`), Full Med-Patch (`55c`), Emergency Armor Plates (`+50` overshield for next wave, `75c`), and Carried Weapon drop (`+40c`).
  - **Creds economy & attrition (Survival only; Sandbox untouched):** Base wave clear (`80 + 25×wave`) + Boss bonus (`+180 + 30×wave`) + itemized style bonuses (Headshots `+5c`, Clinch/Snatch `+12c`, Stealth `+15c`, Tactical `+20c`, Clean Wave `+40c`, Speed `+30c`). Guns equip finite reserves in Survival with magnetic `AmmoPouch` drops (`35%` base, `75%` under `30%` ammo; Snatch weapons remain zero-reserve). Between waves, actives refill `100%` and HP heals `+45%` of max HP (regen paused inside Terminal).
  - **Boss Hardware Core:** Defeating a Boss opens a gold banner above Tab 1 — either install the boss active with a **Built-In Frame Adapter** (runs online regardless of build, or `+1` Mark if owned) or **Salvage Core** for `+1` Free Mark Token + `200c`.
  - **RunProfile (`user://profile.cfg`):** Persists per-map and per-Track best wave/kills/Wave-20 time and 4 milestone cosmetic Suit Paint Finishes (`Brushed Titanium`, `Blood-Stained Matte`, `Carbon Weave Gold`, `Red Teak Camo`).

Cloud evidence:
- `validate_scripts.gd`: `318/318` clean (0 failed).
- Full `tests/unit/` suite: **34 scripts, 240/240 tests, 5,050 asserts** (including `test_survival_tracks` 8/8, `test_run_state` 12/12, `test_run_marks` 5/5, `test_survival_waves` 8/8, `test_stats_system` 19/19).
- Scene suites (16 suites, **110/110 tests** passing): `test_terminal_flow` (2/2, 40 asserts via `tools/check.sh`), `test_survival` (5/5), `test_survival_menu` (2/2), `test_stealth_drone` (6/6, verified 10/10 consecutive runs), `test_main_menu` (7/7), `test_menus` (2/2), `test_body_status` (5/5), `test_player_weapon` (6/6), `test_actives` (14/14), `test_clinch` (7/7), `test_snatch` (6/6), `test_squad_hunt` (11/11), `test_attack_dog` (7/7), `test_enemies` (16/16), `test_enemy_voice` (5/5), `test_incense_master` (9/9).
- Previews (cloud, `gl_compatibility` OpenGL3): `docs/previews/survival_terminal_boss_core.png`, `survival_terminal_bench.png`, `survival_terminal_surgical.png`, `survival_terminal_supplies.png`, `survival_hud_finite_ammo.png`.

Please try:
1. Phantom track (`TC-4` or `SD-3`) on Chinatown or Red Teak: cloak and fly a Shrike Drone into a pack — verify cloak holds through detonation, enemies spot/scatter/shoot at the drone, and ambush shots/takedowns feel rewarding.
2. Play 5+ waves in Survival 2.0: check the Field Terminal on controller (`LB/RB` tabs, `D-pad`, `A` buy, `X` reroll, `Y` pin, `Start` deploy), test finite ammo + Ammo Pouches + Snatch synergy, partial `+45%` heal vs. Med-Patch/Armor Plates, and the Wave 5 Boss Hardware Core banner.
3. Check the Power Reserve and Stored Heat micro-bars under the health bar during heavy active use (RX-9 / TC-4 / GX-4) and the Pause menu `Voice` / `Radio` sliders.

- Device / renderer / settings:
- Measured:
- Notes from the owner:
- Follow-ups: W3 will add the 11 new passives and 8 new actives to fill out the Track `core_chain`s (e.g., `vj4_vector_thrusters`, `ps2_acoustic_lure`, `sr1_spotter_drone`, `ad9_adrenal_overdrive`); W4 will wire `RadioDirector`, Handler comms, and reactive enemy callout lines (e.g., `drone_spotted`); cloud software-Vulkan screenshot capture (`tools/screenshot.sh` default `mobile` renderer) timed out in this VM so captures used `gl_compatibility`.


## 2026-12-12 — W3 field hardware, first pass

The first pass introduced 11 passives and eight actives. The revision below supersedes this loadout. See [the controller guide](design.md#38-field-hardware-plan-2026-w3-2026-12-11) for controls and combinations.

- **First run.** In Sandbox equip FR-2 rails, KD-4 knees, VJ-4 thrusters and GL-2 grapple. Select VJ-4 and tap LB with a sideways stick, then B to slide. Select GL-2, aim at the mezzanine, tap LB and press A during the pull to dive.
- **Phantom.** Try a suppressed shot under TC-4 with SB-4 installed. Send Argus to hold over a doorway and pilot a Shrike while the tags stay up.
- **Heat.** Use AD-9 with SA-2, CB-4 and TV-6. Vent above 75% and check the steam against a bright backdrop.
- **Cloud checks.** Godot 4.7.2 validated 339 scripts. The final focused check passed 67 tests with 2,206 assertions. The earlier 261-test run reported three failures affecting the drone witness, squad composition and the wrapped torso grid. All three passed on focused reruns. The larger run also logged shutdown resource warnings. No Android device or APK verification yet.
- **Mobile renderer captures.** [Thrusters](previews/w3_vj4_vector_thrusters.png) · [Argus](previews/w3_argus.png) · [Grapple](previews/w3_reel.png) · [Purge](previews/w3_cloud.png)

## 2026-12-12 — Survival active revision

After playing the first pass, the owner found that the dash made it hard to keep a target in view, the other new parts mostly felt passive and the default R3 swing was hard to see. The revised pool keeps the dash and lure alongside Piledriver, Crosswire and Breakwater. [Controller guide](design.md#38-field-hardware-plan-2026-w3-2026-12-11)

- **Velocity** starts with VJ-4. Strafe out and back while tracking the same target. Repeat under RX-9. Taking the first free Track card each wave brings KD-4, FR-2 and then PD-6.
- **Reaper** can start with PD-6. Land a dropkick, then press LT with the fist out during the rebound to dive into the slam. A Clinch finisher with the fist stowed should put the pressure readout at 3/3.
- **Handler** can pair CW-7 with PS-2. Lay a wire across the path to the lure. Try attaching one end to a runner. Tap LB again to burst both ends.
- **Siege** can start with BL-8. Fire through the screen, let it catch several hits and push it forward before overload.
- **Surgical Bay** keeps RX-9 on Left. Swap Down and Right, check which part a Boss Core would replace and try spending a salvage token on any one of the three.
- **R3** should show the blade on the way in, through contact and on the left during recovery. Check this at close range with the phone's usual field of view.
- **Cloud checks** covered all 21 starters and their free Track picks through wave three. The range recording used the Godot mobile renderer with software Vulkan. Godot reported resource cleanup warnings at shutdown. Android performance and controller feel remain unverified on hardware.

## 2026-12-12 — SCAR-UH Fenrir refinish (waiting for the owner)

The owner said the SCAR-UH's gameplay is "literally the best yet". The model was wrong, though: orange accents, wolf symbols, a cartoony look. They want a real SCAR-H's materials, with no wolf and the orange turned to chrome or a suitable synthetic. A flat-dark-earth pass came first. The owner stopped it: "not ... tan ... a more mineral dark tactical mil-sci color ... gunmetal and chrome ... sage or dark worn olive". See design §4.16.

- **Look for:** the gunmetal upper and the olive lower and stock under the map lights. Check that the stainless muzzle collar and the handle's strip read as metal and not as paint. Check the green bead on the 10 gauge.
- **Cloud checks:** the studio renders ([side](previews/fenrir_side.png) · [beauty](previews/fenrir_beauty.png) · [detail](previews/fenrir_detail.png)) and the test-room captures ([hip](previews/fenrir_ingame_hip.png) · [red dot](previews/fenrir_ingame_ads.png) · [bead](previews/fenrir_ingame_bead.png)) were taken with the compatibility renderer. The mobile renderer failed to start under software Vulkan. `test_weapon_assets.gd` (24) and `test_fenrir.gd` (6, sight alignment included) passed. Nothing has been checked on the phone yet.
- **Alternative:** gunmetal over sage is one flag away (`--finish=sage`).
- Notes from the owner:

## 2026-12-13 — MW-7 Monofilament Whip

- Equip Reaper in Sandbox. Deploy MW-7 at the starting line and hold X for [practice](previews/mw7_practice.png). Compare taps with held RT. Check whether you can time the next press from the ticks alone.
- Hold LT and draw a figure eight. Start a [diagonal lash](previews/mw7_diagonal.png) with RT, then redirect it through a second pad. Release LT at full tilt and check the camera handoff. Raise BW-6 and switch between arms during a drill.
- The cloud regression covers 54 centred lashes across three marks, three distances, both sides and 30, 40 and 60 fps. It also checks reach, cover, free steering, buffering and trigger ownership.
- Reproduce the CPU sample with `godot --headless --fixed-fps 60 res://src/levels/test_room.tscn -- --demo=active:mw7_monofilament_whip --whip-bench`. After 60 warmup frames, 600 frames of lashes and free steering produced 29 contacts. Simulation averaged 139 µs per frame with p95 of 416 µs. Draw preparation averaged 65 µs with p95 of 121 µs. These headless timings exclude GPU work. For a visual check, use `--whip-debug` in a debug build.
- The practice capture used the mobile renderer under software Vulkan. The diagonal used Compatibility. Android frame pacing, controller feel, rumble and the full drill sequence still need a hands-on pass.

## 2026-12-15 — W4 enemy callouts and Handler radio

- Start Survival on the docks, at the hotel or in the camp. Each map has its own opening transmission. Check that the [comms strip](previews/w4_handler.png) leaves the reticle clear. Pause during a line and listen for music recovery, then resume.
- Break sight with the cloak or send up a drone. Listen for one nearby reaction. The six existing voices keep their 330 recordings. The 51 new enemy lines and 24 Handler lines use subtitles, spatial chirps and radio sounds until recordings arrive.
- Finish a wave low on ammo. The warning should continue at the [Field Terminal](previews/w4_terminal.png) even though the game pauses. On wave five, look for the [Incense Master’s subtitle](previews/w4_incense.png) in the lower black bar. The Handler should wait until the entrance and execution are over.
- Cloud checks used Godot 4.7.2 and 1280 × 720 Compatibility captures. All 353 scripts validated. Across the initial checks and focused reruns, 125 tests in 20 files passed. The offline generators reproduced the line bank, manifest and four cues byte for byte. Wave five still reports the same eight orphaned nodes as the unchanged build. Android audio balance, readability and frame pacing still need a phone playtest.

## 2026-12-15 — Survival wave 20 and Endless (W5)

**Cloud build.** Godot 4.7.2. Staged Chinatown captures from the Mobile renderer under software Vulkan show [Straw Sandal in the shroud](previews/w5_straw_sandal.png), [White Paper Fan and Overwatch](previews/w5_white_paper_fan.png), [Vanguard’s closed plate](previews/w5_vanguard.png) and [the wave-20 choice](previews/w5_victory.png). They use the existing character rigs with new equipment.

**Checks run**

- Before rebasing onto W4, `tools/check.sh` validated 362 scripts. All 97 targeted tests passed across 14 suites, including `test_bosses.gd`, `test_counter_enemies.gd`, `test_survival_waves.gd`, the Incense Master, Terminal flow and augment regressions.
- Accelerated Hotel runs before and after the W4 rebase cleared all 20 waves, recorded four bosses, offered GX-4, TC-4, SD-3 and LC-6 in order, and entered wave 21. The harness skipped entrances and dispatched enemies automatically. It checked progression and rewards. A separate test executed Vanguard, extracted and reloaded the saved wave-20 record.
- On the W4 base all nine combinations of new bosses and maps showed the correct entrance line and returned control. The nine new boss lines use W4’s subtitle and chirp fallback pending recordings. The Handler waits until the player chooses Endless to open the shop channel. All six objective centres were within 0.21 m of the navigation mesh. Both objectives are optional, with a flat 120 Cred bonus each. The tests cover interrupted holds, skipped objectives and single payment.
- The planned SR-1, EJ-4 and BA-2 are absent from this build. Interference affects the SD-3 link and SV-3 optics. SX-8 marks and IR-3 reveal the assassin, AD-2 and SD-3 can drop Overwatch, and reflected rounds can breach Vanguard’s plate.
- Godot reported remaining objects at exit and the capture process reported texture handles on shutdown. Check repeated runs for memory growth on device. There was no local Android SDK or APK export in this session.

**Phone playtest**

- Compare the Marksman’s 0.85 s warning on the Hotel mezzanine and in the trees at Red Teak. Check whether the blue EMP ring and the 3.5 s lockout are easy to read. Try pulling the Shield Man’s rim with MW-7 while a Bruiser follows.
- On wave 12, leave the jammer intact for a few seconds to check recharge, then destroy it. On wave 16, step out and back into the drop zone and check the cumulative timer. Check both rewards on the Terminal.
- Sidestep Straw Sandal’s throw, break Overwatch during its paint and watch the escort, then try Vanguard with and without LC-6. Check whether his 2.3 s vent is long enough to punish on a controller. Confirm both end choices with the D-pad and A. Balance, frame pacing and controller feel still need a handset pass.

## 2026-12-22 — More blood at Maximum (waiting for the owner)

The owner asked for "way more blood splatters and spurts since the game currently looks pretty tame even in maximum gore". See design §5.5, "Splatter and spurts". [Before and after](previews/gore_splatter.jpg).

- **Look for:** red blood on the docks and in the hotel, where it had been near black. Wounds that pump after the hit, more so under RX-9. Splashes on the floor behind a man, runs down walls, pools under bodies and stumps.
- **Check the frame rate** in a crowded wave with the MG42 or the Saiga. More drops are in the air than before, and the phone hasn't been measured. Pause → Tuning → Gore has *Splatter at Maximum* and *Spurts at Maximum* to turn it up or down.
- **Cloud checks:** 420 scripts validated. 81 tests in 8 files passed: blood, drops, wound tracks, gore, dogs, menus, Chinatown and hotel. The full suite runs in CI.
- Notes from the owner:

## 2026-12-22 — Polish plan, first part (waiting for the owner)

What's built and what isn't: [`polish-plan.md`](polish-plan.md), "Status".

- **Pause → Benchmark.** Leave the controller alone for about 5 minutes. The results are copied: paste them into the chat. They replace the guesses in `CLAUDE.md` §8.
- **XS-4 Switchback:** install it on the loadout screen (Arms). Hold LB to mark a man, let go to trade places. No marker at any other time.
- **Piloted HK-09:** RT fires at once, with the sound. Enemy ones still charge.
- **At 120 Hz,** pan slowly past a running man: he should move as smoothly as the view.
- **Listen,** on the speaker and on headphones: reloads and dry fire of different guns, then shots into steel, wood, glass, water and concrete.
- **Vibration and Camera motion** are new under Pause → Preferences.
- Notes from the owner:

## 2026-12-22 — Guns no longer clip into walls (waiting for the owner)

Design §5.7e. [Before and after](previews/wall_clip.jpg).

- **Try:** walk straight into a wall with the Kestrel, MG42 and SPAS-12, then slide and wall-run along one, aim, fire and reload there. The whole gun should stay in view. The same goes for the actives' arms.
- **Look for** anything that now shows in front when it shouldn't: a hand over an enemy you're holding, a blade over a man you cut.
- **Also fixed:** on the big maps the enemies' walking map was sometimes never taken in, which left them without paths and no HK-09 for the whole match. Found through a hotel test that failed in CI. The setup that failed 2 runs in 6 then passed all 18.
- Notes from the owner:

## 2026-12-22 — HK-12 heavy destroyer, softer Hunter-Killers (waiting for the owner)

Design §8.8k. [In the game](previews/hk12_ingame.jpg) · [Piloting it](previews/hk12_requisition.jpg).

- **See it without waiting:** the test range, Pause → Hunter-Killer drill, until the label says HK-12 / Heavy. You take it over with the Mk III, or disconnect (LB) and fight it.
- **Fighting it:** move across the cannon, back out of the sweep, jump the slam. Is the hammer's warning (the white glow and the thruster) long enough? Is it too tough at 1,900 HP?
- **Rarity:** about one machine in six in Sandbox, from wave 13 in Survival. Too rare, or not rare enough?
- **All hostile Hunter-Killers hit 15% softer.** Yours don't. The saw struggle still kills if you lose it.
- **Cloud checks:** walked out of all 18 hotel spawns, hunted the player down on the docks and at Red Teak. Not measured on the phone.
- **Noticed, not changed:** on the docks every Hunter-Killer is nearly a black silhouette away from the lamps.
- Notes from the owner:

## 2026-12-23 — Fewer stutters in a fight (waiting for the owner)

[`performance-pass.md`](performance-pass.md). Meant to look and play exactly as before.

- **Try:** Pause → Benchmark first, about 5 minutes, then paste the results into the chat.
- **Watch for** a stutter when men arrive, when a limb comes off, and at the first dog, flamer or MG42.
- **Red Teak:** are the leaves' edges smooth and the leaves all there? They changed for the phone's graphics chip.
- **Listen:** in a crowded fight, can you tell what is about to hurt you (a chop, a machine gun, a boss) from the rest? [Sample](previews/polish3/d2_mix.ogg).
- **If it's slow:** Pause → Display → Edge smoothing off, and say whether that helps.
- Notes from the owner:

## 2026-12-23 — The polish plan, finished (waiting for the owner)

What changed is in [`polish-plan.md`](polish-plan.md) under "Status". Nothing about how the game plays was meant to change.

- **First:** install, open, and wait out the first start. It prepares the graphics once and no longer freezes in the cloud; does it on the phone, and how long does it take?
- **Then:** Pause → Benchmark on each map, and paste the results into the chat. They decide what the defaults should be.
- ~~**Pause → Display → Steady frames:** does it feel smoother than before?~~ No: it held the game at 30 fps. Deleted, 2026-12-30.
- **Listen,** on the phone's speaker and then with headphones (Pause → Preferences → Listening on): are the shots and steps clear? Are the three maps' themes any good?
- **Look at:** a man's face in the Clinch; the hotel's rooms and corridors; the docks' alleys; a lamp you shoot out; birds at your first shot on Red Teak.
- **Say if** anything looks worse, plays differently or stutters.
- Notes from the owner:
## 2026-12-23 — The flamethrower (waiting for the owner)

Design §4.18. [On the docks](previews/flamethrower_docks.jpg) · [Poured cold, then lit](previews/flamethrower_wet.jpg) · [Sound](previews/flamethrower_sound_preview.ogg).

- **Get it:** hold Y, point to Special, D-pad right past the bolter. In Survival it can drop from wave 5.
- **Try:** a short burst across three men. A doorway set alight while they're coming. Fire banked along a wall into a room.
- **Then D-pad up:** pour a line across a street, wait for them to stand in it, hold LT and tap RT. A grenade or Dragon's Breath lights it too.
- **Watch the frame rate** with a street on fire, on the docks in the rain most of all. This is the first thing I'd cut back.
- **Feel:** is it too strong? Is 7.5 s a tank right? Does your own fire hurt you enough, or too much? Is it too heavy?
- **Listen:** does the roar sit well with voices and music over it?
- Notes from the owner:

## 2026-12-23 — The Ironstave warbow (waiting for the owner)

Design §4.19. [Pinned](previews/ironstave_pin.jpg) · [Unfolding](previews/ironstave_unfold.jpg) · [Sound](previews/ironstave_sound_preview.ogg).

- **Get it:** hold Y, point to Special, D-pad right past the flamethrower. In Survival it can drop from wave 4.
- **Try:** a full draw at a man with a wall behind him, while his friends watch. Then three or four arrows in different men, and press X.
- **Up close:** tap RT instead of holding it. Is it enough to stay alive with?
- **Heads (D-pad up):** RHINO through a line of men or into a Hunter-Killer. BREAKER in a doorway, then X. WINCH into a man near another man, or into a wall and wait.
- **Feel:** is the draw heavy but not slow? Does the clunk at full draw land? Is the kick enough?
- **Too strong?** The Call can keep the quiver full. If it never runs dry, say so.
- Notes from the owner:

## 2026-12-24 — SCAR-UH Hati (waiting for the owner)

Design §4.20. [The gun](previews/hati_beauty.jpg) · [Close](previews/hati_flank.jpg) · [In the game](previews/hati_ingame.jpg) · [Sound](previews/hati_sound_preview.ogg).

- **Get it:** take the Fenrir (hold Y, Rifles), then hold D-pad up. Hold it again to go back. A tap on the Fenrir is still the 10 gauge.
- **The look:** the first one was a toy. Is this one a real, used gun? If yes, the same finish can go on the others.
- **Try:** sprint a lap with it, then with the Fenrir. Snap to the sights and fire twos and threes. Dump the magazine from the hip.
- **Feel:** is the kick punchy or only annoying? Is it too fast on its feet, or not enough? Does it make the Fenrir pointless?
- **The sight:** can you read the ring as your ammunition in a fight? Too busy?
- **Listen:** does the suppressed shot still sound like it hurts?
- Notes from the owner:

## 2026-12-24 — Deep Water, map 4 (waiting for the owner)

Design §7.4. Main menu → Map ▶ Deep Water, then Begin or Survival. Same day: every model rebuilt in Blender, light rebaked with Cycles; the places, spawns and rules are the same.

- **Do this first:** get seen, run into the House (the white one with the turquoise roof), close a door behind you by just walking on, and crouch. Wait. They come to the doors and shout. When the prompt turns amber (BREACH), press R3.
- **Then try** leaving by another door while they're still shouting at that one. The men searching the house shouldn't know.
- **Shoot out through a whole window,** then look at how they answer.
- **The trap door** is among the rocks past the service yard, north-east. Stand near it, not on it.
- **Watch the frame rate** on the palm drive looking at the House, and from the roof terrace: the longest views. Pause → Benchmark includes the island. The rebuilt island draws about twice the triangles of the first one: if it drops below 60, say where.
- **Feel:** are they too slow to find you, or too quick? Does the kick land? Do doors open early enough when you run?
- Notes from the owner:

## 2026-12-24 — The Uzi, the Type 56 and the Slagger, graphized (waiting for the owner)

Design §5.6c. [Uzi](previews/uzi_graphized.jpg) and [Type 56](previews/type56_graphized.jpg), before and after. Design §4.9: [Slagger](previews/slagger_graphized.jpg).

- **Get the Uzi:** Sandbox, a Red Pole. Knock it out of his hands and take it with RB.
- **Look down the sights** (LT). There's a real peep sight now, with a hole a bit bigger than the real gun's. Can you see your man through it in a fight? Too much metal in the way?
- **Watch the knob on top** when you fire: it starts at the back and slams forward, like the real one.
- **On him:** does it read as an Uzi at ten metres, in the dark?
- **Get the Type 56:** Sandbox, any Gunman; the same way.
- **The sights:** they were too high to see before. Now the post stands in its ring, inside the notch. Easy enough to find in a fight?
- **The wood and the steel:** still the photo you liked, on the phone's screen?
- **The Slagger:** Sandbox, weapon wheel. It's rebuilt, not repainted: hold RT and watch the needle on the back climb to 100 with the plasma. Is the dial easy to read in a fight?
- **Aim it.** The dial sits right under the sights. Too much gun in the way?
- **The colour:** ochre paint now, not bright yellow. Still the Slagger to you?
- Notes from the owner:

## 2026-12-25 — Piloting the hunter-killers (waiting for the owner)

Design §8.8j. [From the seat, before and after](previews/hk_pilot_view.jpg).

- **Fly the HK-09F:** Range → the Hunter-Killer drill, RK-8 at Mk II or III. Go flat out, dive, strafe, turn hard. Does anything of the machine ever get in the way?
- **Too bare?** You only see the gun now, low on the left. Do you still feel like you're in a machine?
- **The rail gun:** hold RT, then tap it. Is three a second what you meant by almost semi-automatic? Is it too strong?
- **The HK-12:** cannon and hammer sit clear of the view too, and men now glow in it like in the others.

## 2026-12-25 — The stolen shotgun is now a Mossberg 500 (waiting for the owner)

Design §5.6c. [Before and after](previews/mossberg500_graphized.jpg). The first try, a police Remington 870 with a folded stock, looked too much like the SPAS-12 (owner, same day).

- **Get it:** Sandbox, a Bruiser (the man with the shotgun). Knock it out of his hands and take it with RB. Six shells, then it's gone.
- **The look:** black, pistol grip, no stock. Different enough from the SPAS-12 now?
- **Rack it:** new sounds from real Mossbergs, a short beat at the rear, a harder slam home, a rumble at each end. Satisfying? Too slow, too loud?
- **Aim it** (LT): put the brass bead on the man, inside the ring. There's no drawn reticle any more. Easy to find in the dark?
- Notes from the owner: 2026-12-25: "it looked good and had a great sight picture ... that's the model that I want the player to be able to wield". Done, below.

## 2026-12-25 — The Saiga-12K, graphized and kitted out (waiting for the owner)

Design §4.3. [Before and after](previews/saiga12k_graphized.jpg).

- **Get it:** the weapon wheel, Shotguns, or Survival's first gun. It handles, hits and sounds as before: only the look changed.
- **The kit:** slotted handguard, rails, a light, a folding tube stock, a ribbed magazine, a toothed brake. Too much, about right, or do you want more on it?
- **Is it still the Saiga to you,** or has it become another black rifle?
- **Aim it** with buckshot: there's an amber dot on the front post now. Easier to find in a fight?
- **Slugs** (D-pad up): the scope sits on top of the rail now. Does it look right going on and off?
- **The light doesn't shine.** Do you want it to? It would cost one of the four lights the phone can afford.
- Notes from the owner:

## 2026-12-25 — The Saiga-12K, with its bulk back (waiting for the owner)

Design §4.3, "The bulk". [Before and after](previews/saiga12k_bulk.jpg).

- **Fire it from the hip, one shell at a time.** Is that what was missing? If not quite: is it still too small, too quiet or too light?
- **Watch the right side:** the handle slams back and the shell comes out over the top. Can you follow it on the phone?
- **Then hold a rhythm** as fast as it goes. Is the shake heavy, or does it get tiring?
- **With slugs** (D-pad up) from the hip: does the scope get in the way when it kicks?
- **In a fight:** does the bigger gun hide men on the right?
- Notes from the owner: 2026-12-25: "I want the characters to wield a version of the Saiga ... I don't like that gun very much". Done, below.

## 2026-12-25 — The Mossberg is yours, the Saiga is theirs (waiting for the owner)

Design §4.21, §8.8e. [In the hands, and the Bruiser with his](previews/mossberg500_ingame.jpg).

- **The Mossberg 500:** hold Y, Shotguns, next to the SPAS-12; or start a Survival run with it. Same gun, same sights, same pump as the one you stole.
- **Its shells:** D-pad up for slugs and Dragon's Breath. The old shells drop out and the new ones go in one by one. Is the swap too slow in a fight?
- **Next to the SPAS-12:** a reason to pick each?
- **The Bruiser** has the Saiga: two or three quick shells, then a pause. Fair? Knock it loose and take it with RB: ten shells of buck.
- Notes from the owner:

## 2026-12-26 — The knife, at last (waiting for the owner)

Design §3.6, §5.7c. [The stab and the clinch kill](previews/knife_stab.png).

- **It was missing from the APK, not from the game.** The build threw the knife's animation away, so your phone never made one; here it always showed. The build now checks itself for that.
- **R3 on a man:** do you see it? The fist comes up with the blade out of the bottom of it, stabs him in the chest, holds, and tears out red.
- **R3 while you hold a man (RB first):** the same grip, into the side of his neck.
- **Speed:** the hit lands exactly as fast as before; the knife stays up about a tenth of a second longer. Too slow, too fast, right?
- **How long it stays in him:** longer, for more weight? Shorter, to get your gun back sooner?
- **In a loud fight:** warning shouts and boss wind-ups should now come through over the gunfire. That was lost the same way.
- Notes from the owner:

## 2026-12-27 — Throwing people (waiting for the owner)

Design §5.7c, §5.7f. [Wall smash](previews/throw_smash.jpg), [into a group](previews/throw_pack.jpg), [a kick into four](previews/tumble_group.jpg), [the hole he leaves](previews/throw_dents.jpg).

- **Where to try it:** the Golden Dragon or Deep Water for plaster, Chinatown for brick and tin.
- **RB to grab, then look around before you press it again:** the ring names the throw. Is it the one you wanted? Up to a wall, at two men, up, down off a ledge, and while turning fast.
- **Head into plaster:** does the hole read on the phone? Does he stay in it long enough, or too long?
- **Out of a window** on Deep Water, or over the gallery rail in the hotel: does it feel like you did it?
- **Brick:** he should drop and stay down, with RB to finish him. Too easy, now that a plain throw leaves him alive for it?
- **Hold RB for the Overcharge:** that one kills. Worth the wait?
- **Dropkick or throw a man into three:** do they fall like people?
- **Smoothness:** does anything jump between the wind-up and him leaving your hand?
- **Frame rate** with four or five men going over at once (the overlay): this is the part I can't measure here.
- Notes from the owner:

## 2026-12-27 — A real scope on the AUG (waiting for the owner)

Design §4.10. [Before and after](previews/aug_scope_before_after.jpg), [three maps](previews/aug_scope.jpg), [the scope itself](previews/aug_scope_model.png).

- **Hold LT:** does it feel like looking through a scope? The middle is sharp, the edges are the real world at normal size, blurred.
- **Someone walking in from the side:** do you catch him in the blur? Too blurred, not enough, too dark?
- **D-pad up** throws it between 1.5x and 4x. Is 4x what you'd pick, or more? Does the click feel right?
- **The reticle:** red ring and dot up close, the fine black scale at 4x. Is the dot easy to find on the phone's screen? The black lines get lost on dark clothes at night, as they do on the real one.
- **It no longer changes colour on an enemy**, it only glows brighter. Miss it?
- **Moving and firing:** the scope sways and kicks around the dot. Enough, too much?
- **Frame rate** while aiming, on Red Teak and Deep Water (the overlay): this is the part I can't measure here.
- Notes from the owner:

## 2026-12-27 — No crosshair at the sights (waiting for the owner)

Design §4.7, §4.19. [The bow, before and after](previews/ironstave_sight_before_after.jpg).

- **The bow, LT:** the ring round the pins and the little pointer are gone. Three pins, and the top one's fibre lights up as you draw. Can you still tell when it's at full draw?
- **Every other gun, LT:** only its own sight. Does any gun still show you a crosshair while aiming? Say which.
- **The flamethrower, LT:** it has no sights, so its crosshair now stays, like the SPAS-12's. Better, or take it away again?
- Notes from the owner:

## 2026-12-28 — Performance compared with build 482

The update uses the regular GRAFT app. Keep the same picture settings, resolution and frame cap for both runs. The [cloud comparison](performance-optimization.md) covers loading, fights and image checks. Phone results are still open.

- **Pause → Benchmark** runs all five maps in about nine minutes and copies the results. A cool start and the same graphics settings make the runs easier to compare.
- **Busy fights** are the most useful check. Watch for pauses when several enemies arrive, the first limb comes off or the flamethrower fills the view. Compare aim movement and the appearance of rain, clothing, wounds and fire.

## 2026-12-29 — Map fights with the weapon update

The owner reported about 30 FPS and long frames during fights. [The full change list and cloud measurements](performance-map-fights.md) use PR #132 as the starting point, including the new weapon finishes and sights.

- **Pause → Benchmark** runs a fight on each map and copies the report. Compare cool starts with the same cap, Auto setting and anti-aliasing. Look at slowest 1%, frames over 33.4 ms, GPU time, measured scale and the new distant geometry line. The first few seconds have a separate worst-frame reading.
- **In a fight**, check the first corner with wet reflections, the next pack of dogs, several close kills and a quick change from the MP40 to the MG42. Watch for hesitation as a new model appears.
- **Against the HK-09**, approach during the rail charge and watch the scanner dip and the saw unfold. The arm should track you smoothly even after a long fight.
- **On Deep Water**, lead a squad towards the house and turn back. The men should keep closing in and change direction with you. One pursuit from the east used to stop more than 40 m short.
- **With the AUG**, track someone while you turn and switch magnification. Check the world outside the scope for lag and watch the lanterns on the docks as you approach.
- **While aiming**, check the Five-seveN triangle and the Lance dot over distant enemies. Watch for disappearing lights or sharp jumps in detail on the street, in the hotel, through the jungle, by the island house and across the ship's deck.
- Phone results pending.

## 2026-12-29 and 30 — The polish plan in, out, and back without Steady frames

- **Build 500** (`e4b1f41`, the plan's second half): moving and aiming feel "weird and stilted and slow and not explosive and crisp"; about 26 fps in fights, 30 at times in the test range. The owner had PR #114 taken out (PR #134).
- **Then, on that same build with Steady frames off:** "like 50 frames a second ... the vast majority of the time it's either 40 or 50 something", with drops to 26 and even 15; "it's crazy how much I'm enjoying the exact same version of the game just without that setting". So the setting was the fault, not the rest.
- **Next day** (build not said): "about 55 fps in low intensity situations and drops down to 30 or so sometimes in fights but sometimes stay high". Decision: PR #114 back, without Steady frames.

Measured on the phone with build 500, on Deadweight (a screenshot of the overlay and of Pause → Map cost test):

- **Standing still, no enemies:** 30 fps, frame 32.9 ms, GPU 14.8, render CPU 3.4, 96 draws, 144k triangles, 626 MB of video memory, scale 0.70, **cap 30**. `FramePacer` had lowered the cap, and only raised it when the heaviest recent frame fitted in 13.3 ms.
- **Cost test at 60 % resolution, uncapped:** all on, bloom included, GPU 15.7 ms and frame 19.9; bloom off, GPU 12.5 and frame 15.7. Ten more men +1.0 GPU, HUD hidden -0.7, gun hidden +0.3; reflections, streaks, ripples, rain, steam and fog show no saving.
- **100 / 70 / 50 % resolution:** GPU 23.9 / 20.3 / 18.0. Most of the cost doesn't follow resolution. The 50 % row is dearer than the 60 % one measured a minute earlier, so the chip had slowed down in between: compare rows with care.

Still open, for the performance work:

- What is on screen when a fight drops to 30, or to 15? A short hitch, or low for seconds?
- An overlay screenshot during a long drop, and Pause → Benchmark's report.
- Notes from the owner:

## 2026-12-31 — HK-50 Ravager (waiting for the owner)

Design §8.8l. [In the game](previews/hk50_ingame.jpg) · [From the seat](previews/hk50_pilot.jpg) · [Executions](previews/hk50_kills.jpg).

- **See it at once:** test range, Pause → Hunter-Killer drill, until it says HK-50 / Ravager. In Sandbox: enemies → Robots → HK-50 on its own. You need the RK-8 installed (Mk II or III to drive it).
- **As it's meant to come:** Survival from wave 9, or Sandbox with men, RK-8 installed: let yourself be buried for 5 s. It roars, you press LB.
- **Try:** L3 and hold forward to gallop; A then A for the Superman punch; RB to pick a man up, RT to hit him, RB at a wall; hold A for the great leap; R3 with a man in hand.
- **Please say:** does the gallop have weight now, and does it sound heavy (the sounds were only checked by measurement and a listening model, no person has heard them)? **The roar is new**: a real gorilla, chimpanzee and baboons through the machine. Too much animal, or too much machine? Is it too rare, or not rare enough? Which throws never come up?
- Nothing about it is measured on the phone yet: watch the frame rate while it hurls men into walls.

- Notes from the owner:
- Follow-ups:

## 2026-12-31 — Spin Cycle, the laundry (waiting for the owner)

What's in the APK: **Spin Cycle**, on the main menu and under Pause → Map, in Sandbox and Survival (design §7.6). In the cloud it passed the plan's own checks (paths, sightlines, places out of sight, what a cart and a machine stop), and both modes ran. Nobody has played it with a controller, and it hasn't run on the phone.

Please try:

1. **The turn.** From the counter go up the lane on the left of machine 02 and round its far end. Is there time to swap guns before you see who's there? Then the other way round.
2. **Changing guns.** Do you swap with rounds left, or only when dry? Try starting Survival with each of the three guns.
3. **Dispatch.** Shoot a man behind a wooden cart with the AUG, then with the MP5. Is it clear which cover stops what?
4. **Do they ever appear in front of you?** Listen for the shutters.
5. **The first boss (wave 5).** He should come round a wall, not out of the roof.
6. **Dark corners.** Can you make the men out behind the walls, at your usual brightness?
7. **Frame rate** in a fight here against the hotel, and Pause → Benchmark if there's time (it has a sixth map now, about 12 minutes).
8. **Sound.** Everything in the room is synthesized and nobody has listened to it yet. Anything annoying after five minutes?

- Notes from the owner:

## 2026-12-31 — the other three hunter-killers redesigned (waiting for the owner)

Design §8.8h, §8.8i, §8.8k. [Before and after](previews/hk_redesign_before_after.jpg) · [All of them](previews/hk_lineup.jpg) · [HK-09](previews/hk09_ingame.jpg) · [HK-09F](previews/hk09f_ingame.jpg) · [HK-12](previews/hk12_ingame.jpg).

- **See them at once:** test range, Pause → Hunter-Killer drill steps through all four. Or Sandbox, enemies → Robots.
- **What changed:** only how they look, and the HK-12's health (1,900 → 2,600). How they move, aim, hit and break is the same.
- **Please say:** which of the three is the weakest now? Can you tell the HK-09 from the HK-09F at a glance, far off and in the dark? Does the HK-12 take the right amount of killing?
- Not measured on the phone, but cheaper on paper: armed, the HK-09 goes from 46,900 triangles to 38,000, the HK-09F from 56,500 to 37,000 and the HK-12 from 52,800 to 43,600, with the same number of draw calls. Their weapons and the wings have textures now, which they didn't before.

- Notes from the owner:
- Follow-ups:


## 2027-01-01 — the K-40 Splinter, and the HK-09 as something you drive (waiting for the owner)

Design §4.22 (the gun), §8.8h (his arm), §8.8j (piloting). [From the seat](previews/hk09_splinter_pilot.jpg) · [The arm gun](previews/hk09_splinter.jpg) · [Yours](previews/splinter_ingame.jpg).

- **See it at once:** the K-40 is on the weapon wheel, Special, last one. For the robot: test range, Pause → Hunter-Killer drill until it says HK-09, or Sandbox with the RK-8 (Mk II or III) and enemies → Robots.
- **Buttons in the HK-09:** RT shards (hold), LT sights, **R3 punch**, **A quick step**, RB saw, B stomp, L3 sprint, LB out. The stomp was on LT and the saw also on R3.
- **Please say:**
  1. Is 9.2 m/s right, or too much on the docks and in the laundry? Does it stop where you want it to?
  2. Can you get on a man with LT now? Is the pull too strong?
  3. Is the punch crisp: does it land when you press it, and do they go far enough?
  4. The K-40 against the RC-6: is there a reason to take each?
  5. A hostile HK-09 now fires a burst of five. Fairer than the one slug, or worse?
  6. Every new sound was made by script and nobody has listened to them yet.
- Not measured on the phone. On paper the arm gun is 1,700 triangles more than the one it replaces (the HK-09 is about 39,700 armed); a man cut up by the K-40 uses the same skin shader as a man with a hole through him, so watch the frame rate with several of them on screen.

- Notes from the owner:
- Follow-ups:

## 2027-01-01 — the K-40 Splinter, graphized (waiting for the owner)

Owner: "Use the graphify skill on the new k40 splinter." Design §4.22. [Before and after](previews/splinter_graphized.jpg).

- Only the look changed. Damage, rate of fire, sights, hands, reload and sounds are as they were.
- **Please say:**
  1. Does it still read as a toy anywhere? Which part?
  2. Down the sights: are the blades in the magazine clear enough to count by?
  3. The HK-09's arm gun is still the first version. Should it get the same?
- Lighter for the phone: about 12,700 triangles, from 15,100. Same four textures at the same size.

- Notes from the owner (same day, from the pictures): "Make the optic in the sight smaller and more of a dot or maybe a small complex shape, badass".
- Follow-ups: the red ring is gone. The mark is a dot with three blades closing on it from below, 32 pixels across instead of 81; they jump open with each shot. [Picture](previews/splinter_sight.jpg). To hear: is the dot big enough to find in a hurry on the phone?

## 2027-01-02 — the HK-12's hammer, from the seat (waiting for the owner)

Design §8.8k. [Watch it, with sound](previews/hk12_hammer.mp4) · [Frame by frame](previews/hk12_hammer.jpg).

- **See it at once:** test range, Pause → Hunter-Killer drill until it says HK-12. Better: Sandbox in the Golden Dragon with the RK-8 (Mk II or III) and enemies → Robots. It has windows, plaster, carpet and a drop.
- **Buttons, as before:** RB or R3 sweep, LT slam. It now steps up to two metres into either and turns with the man you pressed it for. Only while you're flying it: one that's hunting you is the same as ever.
- **Please say:**
  1. Do you start moving sideways first, to line a man up with a wall or a window? That's what it's for. If not, what's in the way?
  2. Is the reach right? From rest it gets a man 4.45 m off with a sweep, 4.1 m with a slam.
  3. Does it follow the man you meant, and does it ever feel like it's driving for you?
  4. Do you last longer in it now, or do they still shoot you to bits on the way in? The gun, the walking speed and the armour weren't touched.
  5. A slam nods the view down so you see it land. Good, or in the way?
  6. The new sounds (the boot, the catch, the stop after a miss) were made by script. Too loud, too quiet?
- **Not measured on the phone.** A slam puts at most one crater, one ring of dust and one burst man on the screen. If the first slam of a session stutters, say so.

- Notes from the owner:
- Follow-ups:

## 2027-01-02 — the RK-8's three marks (waiting for the owner)

Owner: "stage one just turns enemies on your side for 30 seconds. Mark 2 let's you control them for 45 seconds. Mark 3 lets you control them until they go down or you back out with no time limit." Design §8.8j.

- **See it at once:** Mk III is what Sandbox and the Hunter-Killer drill give you. Mk I and II only exist in Survival.
- **Please say:**
  1. In Survival, clearing the wave still puts you back on foot for the supply drop and the machine is gone. Should a Mk III machine come with you into the next wave?
  2. The Anti-Augment Specialist's EMP ring still throws you out of a Mk III. Keep it?
  3. Is a machine with no clock too strong? It repairs itself when nobody hits it for a while.

- Notes from the owner:
- Follow-ups:
