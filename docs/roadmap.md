# GRAFT — Roadmap to release *(proposal, 2026-12-10)*

| | |
|---|---|
| Status | Proposal. Nothing here is built. Waiting for the owner's decisions (§7). |
| Asked for | Owner, 2026-12-10: look at where GRAFT is, critically analyse the code base, name the highest-impact changes for the near future, and lay out a roadmap toward a release. |
| Release target | **Steam on PC**, eventually (owner, 2026-12-10). Until then development and stabilisation continue **on Android**, because the owner has no PC to playtest on, even if that limits graphical fidelity. |
| Owner's priorities | Survival "needs to be completely redone": the loot and gear grind, how upgrades are offered. Lock a player into an ideal upgrade path: a run-and-gun, high-mobility build needs a way to get the augments that suit it; a stealth build with the drone and invisibility needs to be supported. More actives, more passives, a better economy to balance them. More weapons later; "for now we're good on weapons." |

Everything below is Claude's proposal unless it quotes the owner.

---

## 0. In one screen

**The short version.** The combat is deep. Survival, the main mode, is not. A run today is one or two cards after each wave, a 45 % chance the card is forced on you, six loose tags nudging the odds, passives that only move numbers by 10–30 %, no currency, and full health and charges back after every wave. Nothing locks a build in, and nothing makes one build play differently from another. On top of that, the enemy AI tells every hunter where you are every 5 seconds, so a stealth build can't work however it's built.

**The eight changes with the most impact, in order:**

1. **Rebuild Survival around paths.** The doctrine you pick becomes a path with a keystone that changes the rules, ranks and set bonuses for staying on it, and guaranteed path picks at milestone waves (§3.2–3.4).
2. **Add rule-changing items ("firmware").** Software for the operative's co-processor: *a slide reloads a quarter of the magazine*, *an unaware kill doesn't alert his pack*. They need code and data but no 3D model, so they're the cheapest way to get the "more passives" you asked for and to make builds feel different (§3.6).
3. **An economy that pays you for your playstyle.** Kills pay scrip, and each path's own verbs pay extra (headshots for the Marksman, unaware kills for the Ghost, kills at speed for Velocity). Spend it between waves on rerolls, guns, repairs and upgrades. The economy itself teaches the build (§3.5).
4. **Fix the lookouts so stealth can exist.** A small AI change with a big effect: hunters lose track of you when you're unseen and quiet, and the stealth parts decide how fast that happens (§3.9).
5. **Every drop is a choice of three, and never forced.** No more auto-delivered parts pushing out the ones you chose (§3.4).
6. **Use the maps you already have.** Survival only runs on the Chinatown docks; the Golden Dragon and Red Teak are Sandbox-only (§3.11).
7. **Make every phone session count.** A "copy run report" button you paste into a Claude session (waves, picks, deaths, frame times), and saving the run between waves so Android closing the app doesn't eat it (§4, Phase 1).
8. **Start building the PC version in CI now.** A Windows and Linux build on every push costs almost nothing and keeps the port from rotting while you're on the phone (§4, Phase 6).

**And one thing to stop doing:** adding standalone mechanics and guns before the loop is fun. Since 2026-11-01, GRAFT has gained 15 guns, 12 actives, 11 enemy types, a boss, 3 maps, the Clinch, the Snatch, the dropkick and melee weapons, and most of their playtest entries still say "waiting for the owner". From here, new content should serve a path (§3.2).

**The phases** (details in §4):

| # | Phase | Size |
|---|---|---|
| 1 | Survival 2.0: paths, three-card requisition, scrip economy and terminal, firmware v1, all three maps, run report, save and resume | L |
| 2 | The two fantasies you named: stealth (AI rework, awareness HUD, two new actives) and run-and-gun mobility (momentum, two new actives, map traversal) | L |
| 3 | Breadth: actives for the other paths, active mods, bosses 2–5, enemy roster gaps, a 25-wave run | L |
| 4 | Replay: meta-progression (unlocks, never raw power), difficulty tiers, daily seeded run, objective waves | M |
| 5 | Release hardening on the phone: frame rate, heat, memory, crashes, settings, accessibility, onboarding | M |
| 6 | PC and Steam: desktop builds (from Phase 1), quality tiers, keyboard and mouse, Steamworks, Steam Deck, legal renames, store page | L |

Sizes: **S** = one session; **M** = a few sessions and one or two APKs; **L** = many sessions and several APKs.

---

## 1. Where GRAFT is (2026-12-10)

| What | Count |
|---|---|
| GDScript | 221 files, about 58,500 lines |
| Tests | 89 GUT files, about 12,300 lines; CI builds an APK on every push |
| Guns | 15 for the player, plus snatched enemy guns and two melee weapons |
| Actives | 12, each with a model, a deploy animation and sounds; Mk I–III tuning for each |
| Passives | 37 hardware passives on the body's locations; 20 with finished models |
| Enemies | 11 types (the MG42 team counts as two), 1 boss (the Incense Master) |
| Maps | 3 (Chinatown docks, Golden Dragon hotel, Red Teak) plus the test range |
| APK | 440 MB (`dev-latest`, 2026-12-06, all tests passing) |

**What's strong, and worth protecting:**

- **The combat simulation.** Locational damage, real ballistics and penetration, Soldier of Fortune gore, ragdolls, morale, the squad hunt. Few mobile shooters have this.
- **A physical body model.** Mass, power, heat, structure and strength already interact (`src/body/body_model.gd`): heavy armour needs muscle, and muscle needs bone. That's a better foundation for builds than most roguelites have.
- **Expressive verbs.** Slide launches, dropkick, the Clinch, the Snatch, and twelve actives that each change the controls.
- **Data-driven tuning.** Generators (`tools/run/gen_pool.py`, `tools/parts/gen_parts.py`) and `.tres` files, so balance can change without code.
- **The pipeline.** Blender generators per asset, photo-traced guns, CI producing a signed APK, cloud captures.

---

## 2. Critical review

### 2.1 Survival is a thin layer over Sandbox

The run itself is about 1,000 lines (`src/run/`) plus 500 lines of UI (`src/ui/survival/`). Specifically:

1. **Too few decisions.** One drop per wave. `choice_chance` is 0.55, so 45 % of drops after the first are one card you must take (`src/ui/survival/drop_screen.gd`: "A takes it"; there is no decline). A 15-wave run is about 15 drops and 3 boss drops: about 9 real choices, each between two cards. The pool has 64 items (15 guns, 12 actives, 37 passives), so a run shows you well under half of it and you can't plan around any of it.
2. **Steering leaks.** Six coarse tags (`mobility`, `stealth`, `heavy`, `precision`, `close`, `tech`), most items carrying two; the doctrine multiplies its tags by ×3 and ×2; affinity adds 35 % per owned item with a matching tag, guns included, capped at ×3 (`RunState.affinity`). The second card is drawn without the doctrine's bias on purpose. Everything pulls a little, so builds drift instead of committing.
3. **Forced cards can undo your build.** A delivered passive goes into its body location, and if the location is full it pushes out what was there (`RunState.take` → `BodyLoadout.install`). Only actives are protected (`RunState._fits`).
4. **Guns dilute the pool.** Guns are a quarter of the drop odds (`weapon_odds` 0.25), stop at four, and never get better. A gun card doesn't build toward anything.
5. **Actives only grow by numbers.** Mk I → Mk III changes tuning values only (§8.3 of the design). Marks come from bosses or at 6 % odds from wave 6 (`mark_odds`, `mark_from_wave`). An active can't be specialised.
6. **No economy, no attrition.** No currency, nothing to buy, reroll, sell or save for. Ammunition is unlimited; health and active charges refill completely after every wave (`SurvivalRun._refill`). There's no tension between waves and nothing to manage.
7. **Doctrines aren't identities.** Each is three passives and a tag bias (`tools/run/gen_pool.py`, `DOCTRINES`). Neither of the fantasies you named exists as one: there is no run-and-gun doctrine (the Reaper is close quarters plus mobility), and stealth with the drone and the cloak is split between the Ghost (cloak, no drone) and the Handler (drone, no cloak).
8. **One map, one boss, no end.** Survival only starts on Chinatown (`src/levels/chinatown/chinatown.gd`). Waves 10, 15 and 20 are lieutenant waves (two Red Poles), because only one boss exists. The run has no final wave.
9. **The run isn't saved.** If Android closes the app (a call, switching apps, low memory), the run is gone. Nothing handles the app being paused.

### 2.2 Builds don't feel different

All 37 passives are stat modifiers (`PartData.modifiers`) plus requirements. SP-6 Sprint Pistons is move speed ×1.15, jump ×1.25, slide ×1.1, noise ×1.4 (`tools/parts/gen_parts.py`). The `synergy` field is description text; nothing reads it. A 15 % sprint doesn't change how you play.

Roguelites live on items that change the rules (Hades' boons, Risk of Rain's items, Slay the Spire's relics): *when X happens, Y*. GRAFT has none. The good news is the hooks are mostly there: `EventBus.killed` already carries a `DamageInfo` with the zone, the source and flags, and there are signals for slide impacts, dropkicks, Clinch kills, snatches and melee hits (`src/core/event_bus.gd`).

### 2.3 The AI makes stealth impossible

In every wave mode the squad's lookouts phone in your position whenever nobody has eyes on you: within 7 m every 5 s, and within 2 m every 2 s once two or fewer are left (`Squad._lookout_tip`, `data/enemies/hunt.tres`). It ignores your signature, your noise and the thermoptic shroud. TC-4, CM-1 and KD-2 change how fast a man who can see you notices you, but the lookouts know anyway. So the stealth build you described can't exist until this changes.

This was the right call for the problem it solved (owner, 2026-11-16: no wandering an empty map for the last man). The fix keeps that (§3.9).

### 2.4 Mobility isn't rewarded

The movement is excellent: slide launches, wall-runs, the dropkick, the Clinch's Launch. Enemy aim error already grows with your speed (`Enemy._aim_error`: × (1 + speed ÷ 6)), and they spot a fast-moving operative twice as fast. But nothing in Survival pays for moving well, and no item builds on it.

### 2.5 Feature sprawl

- **Unfinished follow-ups.** Most systems end with a "Not yet" list (the dog's ragdoll and dismemberment; the Hatchet Man's voice and thrown hatchet; no enemy that resists the Hive; 9 passives with placeholder hardware). They're fine individually; together they're debt.
- **Control load.** RB is the Snatch, the Clinch and the execution; X and Y each mean one thing tapped and another held; the D-pad picks actives; while an active is out, RT and LT belong to it. Boot camp teaches nine steps but not the Clinch or the Snatch.
- **The feedback loop is broken.** About 30 playtest entries in `docs/playtest-log.md` are still "waiting for the owner", including the Survival foundation's four questions (2026-11-15). Nobody knows which wave a run reaches, which cards get picked, or what kills you.

### 2.6 Technical health

- **Large classes.** `src/ai/enemy.gd` 3,073 lines, `src/weapons/player_weapon.gd` 2,298, `src/player/player.gd` 1,821, `src/player/player_clinch.gd` 1,676, `src/ai/enemy_body.gd` 1,658. Each new feature has added to them. Rule-changing items would add special cases all through them unless a hook layer comes first (design §3.2: "New parts should plug into these quantities instead of adding special cases").
- **Performance isn't measured.** The last phone frame breakdown is from 2026-11-07. Phase 0 of the optimization plan was skipped; Red Teak was reported at about 20 fps on 2026-12-01 and its fix hasn't been measured on the phone.
- **Size.** The APK is 440 MB; `assets/` is 975 MB and `.git` is 1.9 GB. That doesn't matter on Steam, but it makes every phone download and every cloud session's clone slower.
- **No way to get data off the phone.** There's a debug overlay but no bug-report or run-report button (§10.4 of CLAUDE.md planned one).

### 2.7 Gaps for PC and Steam

These don't need work yet, but they shouldn't get harder:

- Keyboard and mouse are "for desktop testing only" (`src/core/input/input_bindings.gd`). There's no rebinding, although CLAUDE.md §9.4 says the controls are remappable. The menus are built for a controller.
- Graphics settings are render scale, bloom, a frame cap and FOV. There are no quality tiers, and the project uses the Mobile renderer.
- Real gun names (Five-seveN, MP5, AUG, SPAS-12, Model 629…) and the bolter (Games Workshop's design) need renaming or licences before a sale (CLAUDE.md §13).
- No save versioning, no achievements, no cloud saves.

---

## 3. Survival 2.0 *(proposal)*

### 3.1 Goals

From your message: lock a player into an ideal path; support named fantasies (run-and-gun mobility; stealth with the drone and invisibility); more actives and more passives; an economy to balance them. From the design so far: "a power fantasy that you have to earn" (§8); every ability is hardware; combat stays fast, with no menus in a fight.

Four rules follow from that:

1. **Commit early, pay off late.** A path is picked at the start and its rewards grow the longer you stay on it.
2. **Every card is a decision.** Three cards, nothing forced, rerolls cost money.
3. **The path pays for its own verbs.** Play the fantasy well, earn more, buy more of it.
4. **Rules beat numbers.** Every path has items that change what you do, not only how fast.

### 3.2 Paths: doctrines become builds

The kit screen keeps its three choices (doctrine, gun, active). The doctrine becomes a **path**. Six paths, two of them yours:

| Path | Fantasy | Keystone (rule change, installed at the start) | Actives in the path (new in bold) |
|---|---|---|---|
| **Velocity** *(new)* | Run and gun. Never stop moving. | **MC-1 Momentum Capacitor**: above 8 m/s their accuracy halves and the kinetic energy of slides and landings charges the power reserve | KR-5, RX-9, **GL-2 Grapple Line**, **JJ-3 Jump Jets** |
| **Ghost** *(reworked)* | Unseen. The drone scouts, the shroud hides, one shot kills. | **SG-0 Signal Ghost**: unseen and quiet for 3 s, the lookouts lose you; suppressed shots on unaware men do ×2 and their pack doesn't hear | TC-4, SD-3, **EP-2 Echo Pulse**, **CJ-5 Comms Jack** |
| **Juggernaut** | Walk through it. | **AF-9 Armour Frame**: hits under a threshold are ignored; you can't be staggered or knocked down; heavy guns hip-fire like rifles | BW-6, GX-4, LC-6, **BR-4 Brace Anchors** |
| **Marksman** | Every round placed. | **KC-3 Kill Chain**: headshots without a miss stack damage and RX-9 charge | RX-9, SX-8, **RS-1 Ricochet Solver** |
| **Reaper** | Up close and brutal. | **BL-2 Bloodletter**: melee, whip and Clinch kills heal 6 % and refund the knife at once | MW-7, NT-5, HV-3, **HG-6 Hydraulic Gauntlet** |
| **Handler** | Fights through machines. | **OL-4 Overlink**: each active used charges the others; drones and turrets share your targets | SD-3, AD-2, **ST-3 Sentry**, **EW-1 EMP Pulse** |

- **The Ghost owns the drone as a scout** (marking, quiet launches from under the shroud); **the Handler owns it as a weapon** (two in the air, chained arcs). Mods (§3.7) tell the two apart.
- Each path's **baseline body** is rebuilt so its starting actives come online. The Ghost needs connectivity 3 for the SD-3 and 420 W of cooling for the TC-4 (for example NL-3, OC-2 and CM-1; to be checked against the numbers). Velocity's might be EM-2, SP-6 and VS-1.
- Each path also has **two or three starting guns** of its own: Velocity the MP5, the Glock 22 or the AUG; the Ghost the Five-seveN or the M14/P; the Juggernaut the Saiga-12K or the SPAS-12.
- An active can sit in two paths. Owning it counts toward both.

### 3.3 Lock-in: ranks and milestones

- **Path rank.** Each path-tagged item you own (active, hardware, firmware) counts toward your path. **Rank II at 2 items, III at 4, IV at 6, V at 8.** Each rank is a reward: rank II one more firmware slot; rank III the path's capstones join the pool; rank IV the keystone is overclocked (a stronger version); rank V a unique capstone pick.
- **Milestone picks.** After waves 3, 6, 9, 12 and so on, the requisition is three path cards only, including items locked to your rank. This is the guaranteed lane, so a Velocity run always gets Velocity hardware.
- **Pivots stay possible but cost something.** At rank III a requisition can offer a **second doctrine** ("requisition priority", already proposed in design §8.5): its keystone and pool open up, your rank in it starts at zero.
- Off-path cards still appear (one in three, §3.4). Taking one is a real trade: it's strong now, but it doesn't grow your rank.

### 3.4 Requisition: after every wave

- **Three cards, pick one, never forced.** Cards one and two come from your path pool; card three is a wildcard from everything, leaning toward the tags you own. Skipping pays scrip instead.
- **Reroll** for scrip (40, then +20 each time in the same break).
- **What a card can be:** an active at Mk I, an active's next mark (rare), a hardware passive, firmware, an active mod. **Guns move out of the cards** and into the armoury at the terminal (§3.5).
- **Duplicates level up.** A firmware card you already own is offered at its next level (I → II → III), like Hades' boons. Staying on a path makes it stronger, not just wider.
- **Nothing replaces silently.** If a hardware passive needs a full location, the card says what comes out and you decide.
- **Boss waves** add the boss's own hardware card (as now) and salvage.

### 3.5 Economy

**Two currencies:**

- **Scrip.** The handler pays bounties. Every kill pays 10 × the man's wave cost (a Blue Lantern 10, a Gunman 20, an MG42 team 45). **Path verbs pay extra**, +50 % to +100 %:

| Path | What pays extra |
|---|---|
| Velocity | Kills while moving over 8 m/s, in the air, or off a slide, dropkick or wall-run |
| Ghost | Kills on unaware men; a wave cleared without being seen |
| Juggernaut | Damage soaked; kills with heavy weapons; Brace kills |
| Marksman | Headshots; kills past 30 m; kill chains |
| Reaper | Melee, whip, Clinch and Snatch kills; gory kills |
| Handler | Kills by drones, turrets and arcs; two actives running at once |

  Plus a wave bonus (50 + 10 × the wave number), a no-damage bonus and a fast-clear bonus.
- **Salvage.** Black-market cores from elites (Red Pole, MG42 team, later the anti-augment men) and bosses. It buys marks, firmware slots and capstones: the rare, run-defining things.

**The terminal** (between waves, after the requisition; nothing ever pauses a fight):

| Buy | Starting price |
|---|---|
| Reroll the requisition | 40 scrip, +20 per reroll in the same break |
| A fourth card | 60 scrip |
| Armour repair: 25 % health | 50 scrip |
| A gun from the armoury (a path-weighted shelf of three) | 150–400 scrip by class |
| Firmware from the shelf | 120–250 scrip |
| Next mark for an active | Mk II 2 salvage; Mk III 4 salvage |
| A firmware slot | 3 salvage |
| Sell a part, firmware or gun | 50 % refund |

**Attrition between waves** *(your call, §7)*: active charges still refill, but health refills only to 60 % (or +40 %). That gives the repair purchase, the regeneration passives and the Hive a job between waves. Ammunition stays unlimited for ordinary guns, as now; heavy or special ammunition (40 mm, bolts, Dragon's Breath) could become a purchase later.

**Rough flow of scrip** (from the current threat budgets, before style bonuses): about 110 for wave 1, 250 for wave 5, 460 for wave 10, about 2,800 in all by wave 10. That buys about one gun, a couple of firmware and a few rerolls by wave 10. These are starting points: a drop simulator (§6) tunes them before you play.

### 3.6 Firmware: passives that change the rules

The answer to "more passives". **Hardware passives** stay what they are: physical parts on body locations, with mass, power and heat, and finished models. **Firmware** is a new layer: software running on the operative's neural co-processor (grounded: no magic). Each is a trigger and an effect. No body location, no model: a card, an icon and code that listens to the event bus.

- **Slots:** 3 at the start, +1 at path rank II, +1 per 3 salvage, 6 at most.
- **Levels:** I to III, by picking the same card again.
- **Target:** about 8 per path plus 6 general ones, around 50 in all, built in batches.

Examples:

| Path | Firmware |
|---|---|
| Velocity | **Slide-Load**: a slide refills 25 % of the magazine. **Chain Runner**: each kill within 3 s of the last adds 5 % speed (5 stacks). **Hot Feet**: hip fire spread ×0.7 above 6 m/s. **Wall Kick**: jumping off a wall-run doubles the next dropkick's knockback. **Landing Gear**: landing from over 3 m knocks down men within 3 m. |
| Ghost | **Quiet Kill**: an unaware kill doesn't reveal you, even under the shroud. **Spotter Uplink**: the Shrike's camera marks every man it sees for 12 s, through walls. **Cold Launch**: a drone launched under the shroud doesn't break it, and flies silent. **Shroud Siphon**: unaware kills refill 2 s of shroud. **False Echo**: when a pack loses you, its next tip points at your drone. |
| Juggernaut | **Pain Engine**: damage taken charges your actives. **Unstoppable**: sprinting through men knocks them down. **Last Stand**: once per wave, at zero health you hold at 1 for 3 s. **Belt Discipline**: the MG42 doesn't overheat while you're braced. |
| Marksman | **Cold Bore**: the first shot after 2 s without firing does ×1.5. **Overpen Solver**: a round that kills goes on with all its energy. **Reflex Refund**: a headshot under RX-9 gives back 0.3 s of charge. **Weak-Point Overlay**: the Flamer's can, the MG42's ammo box and plate gaps are outlined. |
| Reaper | **Butcher's Rhythm**: each melee kill makes the next swing faster. **Quick Grip**: the Clinch's grab is twice as fast. **Two Mags**: snatched guns come with a second magazine. **Terror**: gory kills break nearby men's nerve twice as hard. |
| Handler | **Twin Pod**: two drones in the air, one flying itself. **Capacitor Dump**: the AD-2's arcs chain through your drone. **Overclock**: with the power reserve over 80 %, actives recharge ×1.3. **Shared Sight**: what your turret or drone sees, aim assist sees. |

### 3.7 Actives: deeper, then more

**Deeper first: active mods.** Each active gets **two mod sockets**. A mod changes how it works, not just its numbers: TC-4 *Predator Loop* (a melee kill doesn't drop the shroud); SD-3 *Spotter* (it marks instead of exploding; LB recalls it); KR-5 *Chain Ram* (a ram kill gives the burn back); RX-9 *Headshot Refund*; NT-5 *Meat Shield* (a held man soaks twice as much); HV-3 *Swarm Split* (two targets, half the heal each). Mods are cards and terminal items like firmware, and most reuse existing effects, so they're cheap.

**Then more.** Ten new actives, all hardware, sorted by path. Each is a model, a deploy animation, sounds and code (the existing ones are 150–1,100 lines each), so they come two at a time, the paths you named first:

| Active | Path | What it is | Priority |
|---|---|---|---|
| **GL-2 Grapple Line** | Velocity | A tungsten-tipped line and winch in the right wrist: pull yourself to a ledge or a wall, or yank a man to you straight into the Clinch | Phase 2 |
| **JJ-3 Jump Jets** | Velocity | Calf and lumbar thrusters: a second jump and a short hover in which the gun holds steady | Phase 2 |
| **EP-2 Echo Pulse** | Ghost | An ultrasonic ping from collarbone emitters: every man within 25 m outlined through walls for 6 s. Dogs hear it. | Phase 2 |
| **CJ-5 Comms Jack** | Ghost | A cranial radio intruder: for 8 s the triad radio net is yours: their lookouts report a false position and their callouts go silent | Phase 2 |
| **BR-4 Brace Anchors** | Juggernaut | Spikes from the heels into the ground: you become a turret (recoil ×0.2, frontal damage −40 %), and can't move | Phase 3 |
| **RS-1 Ricochet Solver** | Marksman | A ballistic computer: for one magazine, rounds that hit hard surfaces bank toward the nearest visible head | Phase 3 |
| **HG-6 Hydraulic Gauntlet** | Reaper | A piston fist: a punch that throws a man like a car would; breaks shields; chains into the Clinch | Phase 3 |
| **ST-3 Sentry** | Handler | A folding tripod gun dropped off the back hardpoint; its range set by connectivity | Phase 3 |
| **EW-1 EMP Pulse** | Handler | Kills radios, lights, laser sights and drones (yours too); stuns the bosses' prosthetics; answers the anti-augment men | Phase 3 |
| **SQ-2 Seismic Stomp** | Juggernaut / Reaper | Hydraulic legs: from a jump, slam down and throw everyone near you, like the Incense Master's pound | Later |

### 3.8 New hardware passives

A few, where a path needs a body part that doesn't exist: the keystones (§3.2) are hardware with a rule attached; **GK-4 Gecko Soles** (wall-run on any vertical surface, Velocity); **AC-2 Acoustic Baffles** (suppressed shots don't count as noise, Ghost); **TB-3 Thermal Bleed** (dumps stored heat on a kill, Ghost and Handler). Each new passive gets placeholder hardware first and a finished model later, as before.

### 3.9 Stealth that works

- **Losing contact.** The lookouts only phone you in while the squad has **contact**. Contact drops when nobody has seen you for 3 s (5 s on a big map) *and* your signature and noise are low enough. Shooting unsuppressed, being heard or being hit brings it back. With the stealth parts on, you can actually disappear.
- **Searching instead of knowing.** Without contact, packs sweep: they go to your last known position, then split to likely routes and cover, calling it out. The last two men of a wave still come for you, but now they **search** for you rather than walk to you. They get there; you get to set the ambush.
- **An awareness readout.** A small marker over each man who is starting to notice you, filling as he does, and a HUD state (HIDDEN / SEARCHING / CONTACT). Stealth needs to be readable at a glance on a phone screen.
- **Unaware kills.** Killing a man who hasn't seen you, quietly, doesn't tell his pack unless someone sees the body or hears the shot. The R3 knife on an unaware man from behind is a silent takedown with its own animation.
- **Tests:** a squad loses contact with a hidden, quiet operative; regains it on an unsuppressed shot; the last man still finds you.

### 3.10 Mobility that pays

- **Momentum** is shown, subtly (a speed band in the HUD), and the Velocity path builds on it: the keystone, the firmware, the bounties.
- **Fast is safer**, as now (enemy aim error × (1 + speed ÷ 6)); the keystone makes it a rule above 8 m/s.
- **Traversal pass on the three maps:** wall-run surfaces marked and checked, grapple points (lamp posts, gantries, the hotel's atrium rail, the longhouse beams), routes over the top of a fight. The docks' navmesh islands (the boat, the gallery; design §5.6a) get proper stairs and gangways.

### 3.11 Run structure

- **All three maps.** Pick the map on the kit screen. They share the triad roster; each map's spawn tables already exist.
- **A 25-wave run, then endless.** Five bosses at waves 5, 10, 15, 20 and 25. After wave 25 you can cash out (a win, and the run report) or keep going for a score.
- **The bosses already designed** (design §8.7): the **Straw Sandal** (wave 10, a knife fighter under a shroud, drops the TC-4: the Ghost path's boss), the **White Paper Fan** (wave 15, runs a spotter drone, drops the SD-3), the **Vanguard** (wave 20, bomb-suit armour and a belt-fed gun, drops the LC-6), the **Mountain Master** (wave 25, phases). Each needs a model, an entrance and an execution.
- **Roster gaps** (design §8.8): the **Marksman** (a scoped rifle, a glint), the **Shield man**, the **Dao swordsman**, the **Firebomber**, and the **Anti-augment specialist** (EMP grenades that stall your actives, a jammer that grounds the drone). The last one matters most: late waves need something that pushes back on a build, not just more men.
- **Elite affixes** for late waves: *veteran* (faster, better aim), *armoured*, *radioman* (restores contact for his pack). Cheap variety from existing men.
- **Objective waves** (design §8.1): hold the restaurant, stop the boat, recover a case. Later.

### 3.12 Meta-progression

Proposal, as in design §8.10: **unlocks that widen the pool, never raw power.** A finished run (or a boss kill, or a path's rank V) unlocks paths, firmware, starting guns and colours. Then **Notoriety tiers**: harder runs with modifiers you opt into, like Hades' Heat. And a **daily seeded run** (the seed is the date, so it works offline). On Steam these become achievements.

### 3.13 What stays

The body model, the hardware passives and their locations, Mk I–III, the boss drop of his own hardware, the threat-budget waves and the debut rule, the hunt, the last-hostile marker, the first-time tips. Sandbox stays as it is, with everything at full strength.

---

## 4. The roadmap

Each phase ends with an APK, an entry in `docs/playtest-log.md` with three or four questions, and evidence (tests, captures, run reports). Nothing is called done without them.

### Phase 1 — Survival 2.0, the loop (L)

Goal: a run where your path decides what you get, every card is a choice, and the money matters.

1. **Hook layer** (M). New `EventBus` signals for the verbs the firmware and the bounties need (slide started and ended, landed, wall-run, reload, active used, enemy alerted, contact lost and regained, wave started). A firmware host on the player that subscribes them. No gameplay changes, so Sandbox plays exactly as before.
2. **RunState v2 and saving** (M). Paths, ranks, scrip, salvage, firmware, mods. The run saves at the start of every break (`user://run.cfg`, versioned) and resumes from the main menu. Android pausing the app saves too.
3. **Drop simulator** (S). A headless tool that plays thousands of runs of the card logic (no combat) and reports: how often each path reaches rank III and V, scrip by wave, how often a card is useless. This is how the economy gets tuned without you playing a hundred runs.
4. **Requisition and the terminal** (M). The three-card screen and the terminal screen, controller-first (they'll take a mouse later).
5. **Six paths** (M). Keystones, baseline bodies, starting guns and actives, bounties. Velocity and the Ghost come first.
6. **Firmware v1** (M). About 24: four per path.
7. **Partial health between waves** (S), if you approve it.
8. **Survival on the hotel and Red Teak** (S–M).
9. **Run report** (S). Pause → "Copy run report" and the same button on the run-over screen: path, waves, cards offered and taken, scrip, what killed you, a frame-time summary. It goes to the clipboard; you paste it into a Claude session. The same for a short performance report.
10. **The lookouts' contact rule** (S). Only the part of §3.9 that makes stealth possible; the rest is Phase 2.
11. **Desktop builds in CI** (S). See Phase 6.

**Exit:** the simulator shows every path reaching rank III by wave 10 in most runs; tests cover saving and resuming, the three-card rule and a bounty per path; you play three runs on two paths and send the reports. *Your questions:* did the path feel like yours? Did you ever want to reroll and couldn't afford it? Which wave did you reach?

### Phase 2 — The two fantasies (L)

Goal: a run-and-gun run and a stealth run that play nothing alike.

- **Stealth:** searching instead of knowing, the awareness readout, unaware kills and the silent takedown (§3.9); EP-2 Echo Pulse and CJ-5 Comms Jack; the Ghost's firmware to eight; drone mods (Spotter, Cold Launch).
- **Mobility:** momentum in the HUD; GL-2 Grapple Line and JJ-3 Jump Jets; Velocity's firmware to eight; the traversal pass on all three maps.
- **Exit:** tests for losing and regaining contact and for the grapple's reach; captures of each new active; you play one Ghost run and one Velocity run. *Your questions:* could you clear a wave without being seen? Did Velocity feel faster than everything else, and fair?

### Phase 3 — Breadth (L)

- New actives for the other paths, two at a time (BR-4, RS-1, HG-6, ST-3, EW-1).
- Active mods for all twelve existing actives.
- Bosses 2–5 and the 25-wave run with endless after it.
- The roster gaps, the anti-augment specialist first; elite affixes.
- Firmware to about 50.
- **Exit:** every path has at least 15 items in its pool; a full 25-wave run in the simulator and on your phone.

### Phase 4 — Replay (M)

Unlocks, Notoriety tiers, the daily seeded run, objective waves, a codex of every part on the terminal. **Exit:** you want to start another run after finishing one.

### Phase 5 — Release hardening on the phone (M, and ongoing)

- **Measure first:** Phase 0 of `optimization overhaul.md` (a frame-time histogram, a longer cost test, the run report's numbers). Then fix what the phone shows, Red Teak first. Targets as written there: 99 % of frames under 16.7 ms in a 5-minute fight, the same after 20 minutes.
- **Memory and crashes:** a 25-wave run without a crash or a leak; logs on the device.
- **Code health, where the work touches it:** split `enemy.gd` (perception, combat, the special roles), `player_weapon.gd` and `player.gd` into components as features land in them, not in one big refactor.
- **Settings:** volume sliders, screen shake and hit-stop intensity, hold or toggle, subtitles for callouts, colour-blind-safe markers (the red ring, the last-hostile chevron), aim assist options.
- **Onboarding:** boot camp teaches the Clinch and the Snatch; first-time tips for each path's keystone.
- **APK diet:** find what fills 440 MB (audio, textures, unused assets in the export) and cut it.

### Phase 6 — PC and Steam (L; the CI part starts in Phase 1)

- **From Phase 1:** CI also exports Windows and Linux builds and runs a headless smoke test on them, so the desktop version never rots. You won't play them yet; they just have to keep working.
- **Steam Deck first.** It's controller-first, handheld and modest hardware, which is what GRAFT already is. It's the natural first PC target.
- **Quality tiers:** the Forward+ renderer on desktop, higher texture caps (the sources are larger than the 2K import cap), shadows, lights and particle budgets per tier.
- **Keyboard and mouse as first-class:** raw mouse look without aim assist, rebinding for every action, menus that work with a mouse.
- **Steamworks** (the GodotSteam plugin): achievements, cloud saves, Steam Input, the Deck's verification checklist.
- **Legal:** rename the real guns or license them; redesign or drop the bolter (CLAUDE.md §13); check the commercial terms for every Tripo3D and Meshy asset in `CREDITS.md`; a title.
- **Store page and trailer:** the page should go up months before release to collect wishlists.
- **Someone has to play it on a PC.** Options: a rented cloud Windows PC streamed to your phone with the controller, a friend's PC, or the cousins. Decide before this phase.

---

## 5. Release checklist (Steam)

What a release needs that doesn't exist yet. The phases above cover each.

- [ ] A run with an ending, and a reason to start another (Phases 1, 3, 4)
- [ ] Saves: settings, unlocks, a run in progress, versioned (Phase 1, 4)
- [ ] Options: graphics tiers, audio sliders, controls and rebinding, accessibility (Phases 5, 6)
- [ ] Performance targets met on the phone, then on a Steam Deck and a low-end PC (Phases 5, 6)
- [ ] No crash in a long run; logs to diagnose one (Phase 5)
- [ ] Keyboard and mouse as good as the controller (Phase 6)
- [ ] Steamworks: achievements, cloud saves, Steam Input (Phase 6)
- [ ] Every third-party asset's licence allows a sale; real gun names and the bolter resolved (Phase 6)
- [ ] A title, a store page, a trailer, the mature-content questionnaire (Phase 6)
- [ ] Credits screen (Phase 6)

---

## 6. How it gets built

- **Hook layer before content.** Firmware, bounties and mods subscribe to events; they don't add `if` branches to `player.gd` or `enemy.gd`. Where an event doesn't exist yet, it gets added in one place.
- **Data stays in generators.** Paths, firmware, mods, prices and bounties go in `tools/run/gen_pool.py` (or a sibling) → `data/run/*.tres`, like today. No hand-edited `.tres`.
- **The simulator tunes, you judge.** Odds and prices are tuned against the simulator's numbers; your runs and reports decide whether it's fun.
- **Lean tests** (owner, 2026-11-21): a few per feature, for what a player meets. For Survival 2.0: three cards and never forced; rank thresholds; a bounty per path; save and resume; contact lost and regained.
- **Docs in the same commit.** Design §8 is rewritten as each piece lands; this roadmap is kept current.

---

## 7. Decisions for you

1. **The path model.** Doctrines become locked paths with a keystone, ranks and milestone picks (§3.2–3.3). Or a softer version: stronger odds, no ranks.
2. **The six paths**, their names, and splitting the drone between the Ghost (scout) and the Handler (weapon).
3. **Health between waves.** Refill to 60 % *(proposal)*, +40 %, or full as now.
4. **Guns** move out of the cards and into the terminal's armoury *(proposal)*, or stay as drops.
5. **Run length.** 25 waves with five bosses, then endless *(proposal)*; or endless only.
6. **Meta-progression.** Unlocks and difficulty tiers only, never raw power *(proposal)*.
7. **The first two new actives.** Grapple Line and Echo Pulse *(proposal)*, or another pair from §3.7.
8. **The currency's name.** "Scrip" is a placeholder.
9. **Testing on PC** when Phase 6 comes: a cloud PC, a friend's machine, or the cousins.
