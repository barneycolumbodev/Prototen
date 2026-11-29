# The Clinch (RB) — proposal

**Status: built 2026-11-28, reworked 2026-11-29** after the owner played it (the hold is now a human shield with the sidearm over his shoulder; throws tumble and break men; A is the Launch off his back; X fires an M32 shell into him and kicks him off; the gut shot, one-handed heavy guns and RT-with-the-M32 are gone). Design §5.7c is current; the proposal below is history. **Built 2026-11-28** (owner: "fully implement the clinch mechanic as outlined"). What was built, with the numbers as they shipped, is design §5.7c in [`docs/design.md`](design.md); differences from this plan: the decision window has its own time scale (`TimeControl.set_window`) instead of a hit-stop, so it ends with the throw; 30 % of his mass goes on the load (the full mass put every build but the Juggernaut at the maximum load penalty); a dog is punted automatically at the end of a 0.8 s beat. Original proposal (owner, 2026-11-28): It merges two pitches the owner asked for (Claude's "Clutch" and another model's "Clinch"), with the owner's addition that every throw out of the grab puts the operative in the dropkick's Max Payne / John Woo dive-fire stance (§4). It will be built in one full pass, not in slices (§10).

---

## 1. The idea

Everything in GRAFT throws men: the slide launches them, the dropkick knocks them into each other, the ram thrusters, the Gauss slug, the grenades and the mesh arm fling them. Nothing catches them. **The Clinch is the catch.** It's how a launched man becomes the next link in a kill chain, and once a man is caught, he's a launchpad, a projectile or a bomb.

It's a beat, not a stance. The grab lasts about a second: catch him, choose, he's gone, and you're moving again (usually through the air with your gun up, §4). That's what keeps it from being the human-shield cliché (stab, a pistol over his shoulder, throw him down), which the owner rejected.

**Button:** RB (`execute`, `JOY_BUTTON_RIGHT_SHOULDER` in `src/core/input/input_bindings.gd`). In combat RB is only used today for the boss execution, and that becomes part of the Clinch (§6). **The KB-1 knife stays on R3** (`melee`). It works there; the owner hadn't been able to use it because the docs listed it under RB. In the grip, R3 becomes the knife kill (§3).

## 2. Hardware (no magic)

The GS-2 prosthetic hands (design §3.4a) get an **MR clutch** in the finger joints. It's magnetorheological fluid, which stiffens when a magnetic field hits it, so once the hand closes on a collar it locks without needing muscle to hold. The forearm actuators provide the lift, and that's the strength stat. When the clutch locks, the hand's lit collar flashes, there's a hard servo *chunk*, and his gun clatters to the floor. The Clinch uses the **left hand** (`Player.claim_hand`), so the gun stays in the right.

## 3. The gate: Grip against Brace

- **Grip** = `BodyModel.usable_strength()`. The real tiers: about 0.90–1.00 (Ghost, Marksman, Handler), 1.15 (Operator, Reaper, Wraith), about 1.63 (Juggernaut, with HM-5).
- **Brace** = a new `EnemyConfig` value (`clinch_brace`, Clinch group) times modifiers. Starting values:

| Enemy | Brace | Who can grab him from the front, unhurt |
|---|---|---|
| Flamer | 1.00 | Every build except the lightest |
| Gunman, Blue Lantern | 1.05 | Operator and above |
| Hatchet Man | 1.10 | Operator and above (and anyone, in his wind-up) |
| Red Pole | 1.20 | Juggernaut, or anyone after a wound |
| Enforcer | 1.55 | Juggernaut only; anyone else wounds or launches him first |
| Incense Master | 99 | Nobody, until he's on one knee (§6) |

**Modifiers** (multiplied, all in the config):
- **wounded:** × (0.35 + 0.65 × health fraction). This is the owner's "wound him first, then you can."
- **staggered or crippled** (a leg gone, limping, crawling): × 0.6
- **from behind** (more than 110° off his facing): × 0.6
- **burning, panicking or surrendered:** × 0.5
- **in the air** (launched by the slide, dropkick, ram, a blast, a domino hit or the alley-oop): **0**. Anything airborne can be caught, whatever its size.
- **in the Hatchet Man's chop wind-up** (the 0.46 s tell): **0**. This is the **parry-clinch**: catch his wrist, his hatchet spins away, and your next throw is +35 %.

**Collar Check.** RB on a man whose Brace is above your Grip is a 0.28 s stiff-arm. It knocks his gun off-line (he loses his aim for 0.6 s), staggers him, and cuts his Brace by 0.25 for 1.2 s. Against a man just above your Grip, that's enough, and a second RB clinches him. A much stronger man has to be shot, burned or launched first. RB is never a whiff.

**Reach.** 2.2 m and a 30° cone, plus a short lunge (like the R3 strike's). Aerial catches get 3.0 m, because a launched man is hard to meet exactly.

**HUD** (`combat_hud.gd`, under the crosshair, Halo-style readability): white **CLINCH** when RB would grab, red **BRACED** with a small bar showing his Brace against your Grip that shrinks as you hurt him, and amber **CATCH** on an airborne man in reach.

## 4. The hold, and the throw-dive

**The hold:**
- **Decision window.** Time drops to 60 % for 0.6 s, longer with the processing stat (the same curve as RX-9's). Under RX-9 the window simply runs on RX-9's slow motion.
- **Then full speed, up to 2.5 s in all.** He kicks and claws (the living ragdoll from `Enemy.seize`, the mesh arm's). His mass is added to your load (design §3.6), so a light build slows down holding a big man, and the Juggernaut barely notices.
- **His squad holds fire for 0.5 s, then shoots through him.** It's a cheap AI read and the simulation at work, and it stops the hold being a free shield. Rounds hit his body with full locational damage. Only an **Enforcer's real plates** (`EnemyBody._plates`) stop them, so the only real shield is one you earned.
- At 2.5 s with no input, you drop him: dazed, stunned 1 s, at your feet.

**The throw-dive (owner, 2026-11-28).** Every throw out of the grab (the Launch, the Overcharge and the Alley-oop) throws the operative into the air in the **dropkick's dive-fire stance**. The operative heaves the man and the reaction carries them up and back. It's the same Newton's-third-law rebound the dropkick uses (design §5.7b), so the Clinch hands straight into the Max Payne / John Woo moment:

- **Direction from the left stick:**
  - **neutral:** up and back (`rebound_up` 3.3, `rebound_back` 4.2)
  - **sideways:** a side dive across the throw
  - **forward:** a chase dive after the thrown man
  - **back:** a long backward dive
- **The gun goes straight into the canted pose.** It's already in the right hand, so there's no holster tuck. The left hand comes back off the throw onto the gun, and the gun goes into `dive_cant_deg` (20°, by weapon class). Airborne spread drops to 20 %, movement spread to 45 %, at 0.68 gravity scale. That's the dropkick's numbers; one shared stance, not a copy.
- **A short beat.** 55 % slow motion for 0.35 s with a hit-stop on release, unless RX-9 is running (then RX-9 carries it, with no double stall, as with the dropkick).
- **The dropkick is still live.** The throw-dive counts as airtime, so **A** during it is the dropkick (one per airtime). That allows throw one man, dive, dropkick the next, rebound, shoot both in the air.
- **Landing:** the dropkick's 0.30 s braking skid with the gun live, which a jump can cancel.
- **Code:** turn the dropkick's dive state (`Player._dk_dive`, `dropkick_gun_dive()`, `dropkick_roll_sign()`, the dive branch in `PlayerWeapon`) into one **air stance** that both the dropkick and the Clinch enter (`Player.enter_dive_stance(source, roll_sign)`). The Clinch's dive values (`[Dive]` in `data/player/clinch_default.tres`) default to the dropkick's.

The Spike and the Slide-surf don't dive: you stay over him, or on him.

## 5. The inputs while holding

**RT is always the trigger. Where you aim picks the throw.**

| Input | Move | What happens |
|---|---|---|
| **RB, aiming level** (−25° to +25°) | **Launch** → throw-dive | He's thrown along your view at 14 m/s × usable strength ÷ 1.15 × √impact, plus your own velocity (sprint, slide, wall-run, ram). The rest is the dropkick's `Enemy.launch` and `_bowl_over`: he knocks men over like bowling pins, 13 m/s or more is lethal to the men he hits, he slams off walls (+30, the blood stays on the wall), and in the hotel he goes through the `GlassPanes` balustrade into the atrium. |
| **Hold RB 0.35 s** | **Overcharge** → throw-dive | The same throw ×1.6, for 2.5 kJ of heat. A wall hit past 19 m/s bursts the body (the gore model's gibbing). |
| **RB, aiming high** (above +25°) | **Alley-oop** → throw-dive | A slow, high toss (about 3 m up, with the slide launch's lighter gravity). It's a target: shoot him in the air from the dive, or press A and dropkick him into the pack (×1.6 launch on a body you threw yourself). |
| **RB, aiming low** (below −25°) | **Spike** | A head-first floor slam, 0.4 s. It kills an unaugmented man and makes the men within 3.5 m flinch. In the air it's a **Meteor**: you ride him down, damage grows with the fall, and a 3.5 m ring staggers whoever's around. Off a ledge or the hotel mezzanine, he goes first. |
| **A** | **Springboard** | Kick off his chest: 1.25× a normal jump, the air dropkick back, wall-runs in reach. He's driven down, stunned and launched slightly back. |
| **B** | **Slide-surf** | Drop into a slide riding him face-down along the ground as a ram. The slide hit applies to the men in front of him (they're launched, design §5.7). A during it vaults off his back. Ends when the slide does, and leaves him wrecked. |
| **RT** | **Fire** | Pistols (Five-seveN, Glock 22, .44), the MP5 and the Slagger fire one-handed from the hip. Two-handed guns fire one **gut shot**: the muzzle is jammed into him, and the round goes through him into whoever's behind (full penetration). At usable strength 1.5 or more the heavy guns (SPAS-12, Governor, MG42, AUG) fire one-handed, with the recoil the strength formulas already give. The **M32** stuffs a live, armed shell into his vest instead, with a *thoonk* and a beep: a human mortar. It bursts 1.2 s later, or when he lands, wherever you threw him, which gets round the 9 m minimum. |
| **R3** | **Knife** | A quiet kill in the grip (the KB-1 into the neck). He drops; nobody nearby hears. On a **Flamer** the blade punctures the can instead: it hisses for 1.2 s (`FlamerBrain.schedule_cookoff`), and you throw the fireball into his friends. |
| **LB** | The active | See §7. |
| **Nothing** | Drop | At 2.5 s he falls dazed at your feet. |

Each kill out of the Clinch reads as an event (`EventBus`) for the HUD's hitmarker and for Survival's future stats.

## 6. The boss: the execution becomes the top of the Clinch

The Incense Master's Brace is 99 until he goes down on one knee, where it's 0, and RB plays the existing `BossExecution` (design §8.7b) unchanged. The prompt is now the Clinch's ("RB EXECUTE" replaces CLINCH on him), so there's one rule: brace zero, the grab is yours. Later bosses inherit this.

While he's staggered (after the ground pound, after a dropkick shove), a build with Grip 1.5 or more can **wrench the Gauss arm** during the charged shot. RB turns the arm about 60° and the shot goes into whatever it's now pointing at, his escorts included. He throws you off after 0.8 s, with no hold and no throw.

## 7. With the actives

The Clinch takes the left hand. With a left-arm active deployed (the NT-5 mesh arm, the BW-6 fan shield, the SX-8 setae, the LC-6 catcher), RB does what that part already gives it (the shield bash stays on R3) or nothing. Folding the part frees the hand.

| Active | With the Clinch |
|---|---|
| **NT-5 mesh arm** | A seized man reeled to you goes straight into the grip with no Brace check (he's already limp). The mesh arm's ranged grab hands into the close Clinch. |
| **KR-5 ram thrusters** | LB while holding: a **rocket spear**. He's carried on the front of the 27 m/s burn, and the impact is the ram's × his mass. |
| **AD-2 arc projector** | The arc jumps through the man you hold (+1 jump) and he arcs and spasms in your grip. |
| **RX-9** | Runs the decision window on its slow motion and carries the throw-dive's beat. |
| **GX-4 Gauss arm** | RT fires it point-blank through him: 12 kJ bursts him and carries on through the men behind. |
| **HV-3 hive** | The hive's iris is in the palm that's holding his collar. LB while holding vents the swarm straight into him: he's stripped in your grip in 0.7 s, the 38 % health comes back, and the next throw flings the flayed body. |
| **MW-7 whip, SD-3 drone, TC-4 shroud** | No special interaction. The whip takes the right hand, so it can't run while the Clinch holds a man and the gun at once. |

## 8. Dogs

Dogs aren't `Enemy` in code (design §8.8b), so they get their own path. A leaping dog has Brace 0, and RB in its leap is a **catch-and-punt**: by the scruff, a beat, thrown (Launch and Spike only; no springboard, no alley-oop). It needs the slide launch and a basic ragdoll or flail for the dog, both listed as "Not yet" in design §8.8b.

## 9. Tuning, look and sound

- **Tuning:** `data/player/clinch_default.tres` (a `ClinchConfig`, like `DropkickConfig`): reach, cone, lunge, window, hold, throw speeds, throw-dive (defaults from the dropkick), Collar Check, spike, springboard, slide-surf, overcharge heat, gut shot, M32 fuse. Brace and its modifiers go in each `EnemyConfig`. Add a Pause → Tuning → Clinch page with the main sliders, as the dropkick has.
- **First person:** the left prosthetic hand from the execution (`exec_grab` from `assets/characters/fp_execution/`) reaches out and takes the collar; the camera pulls in 0.1 s with a 6° field-of-view punch. The left arm is split off the gun arms for the grip (a `support_arm` in `ViewmodelRig`) so there's never a second left hand on screen. Each throw gets a heave and release pose, then the hand returns to the gun for the dive.
- **The man:** a living ragdoll from the mesh arm's seize; kinematic while held, then `Enemy.launch` on release. That adds no ragdoll beyond the budget's three.
- **Sound** (synthesized, `raw_assets/audio/build_clinch_sfx.py`): the clutch lock *chunk*, the cloth grab, the Collar Check thud, the heave, the spike crunch, the springboard kick, the surf's scrape, the knife-in-throat, the can's hiss, the M32's *thoonk* and beep. Voice reactions use the triad callouts (a choke on the grab, "Man down!" from the squad).
- **Rumble:** a lock pulse on the grab, the throw's heave, the spike's hit.

## 10. Building it (one pass)

The owner wants it all in one effort, not split up. Everything in §§3–9 goes in at once, in this order inside the work: the air stance shared with the dropkick → the gate, grab and HUD → the hold and the squad read → the throws and the throw-dive → the Spike, Springboard and Slide-surf → the parry-clinch → RT, R3 and the M32 → the actives → the boss execution and wrench → dogs → tuning page, sound, the docs. One APK at the end.

**New files (expected):** `src/player/player_clinch.gd`, `src/player/clinch_config.gd`, `data/player/clinch_default.tres`, `raw_assets/audio/build_clinch_sfx.py` and its `assets/audio/sfx/clinch_*.wav`, `tests/scene/test_clinch.gd`, a `-- --demo=clinch` capture.

**Changed:** `player.gd` (the air stance, hands, load), `player_weapon.gd` (one-handed fire, gut shot, the shared dive), `enemy.gd` and `enemy_config.gd` (Brace, held state, wrist parry), `melee_brain.gd` (the parry window), `flamer_brain.gd` (knife cook-off), the M32's round (the stuffed shell), `mesh_arm.gd` (hand-off), the KR-5 and AD-2 (rocket spear, arc), `boss_execution.gd` and `boss_brain.gd` (prompt, wrench), `src/ai/dog/` (catch), `combat_hud.gd`, `viewmodel_rig.gd`, `tuning_menu.gd`, `input_bindings.gd` (RB becomes `clinch`; the boss execution moves under it), design §9.4 controls, `CREDITS.md` if any outside sound is used.

**Tests** (lean, what a player meets):
- the gate (Operator grabs a Gunman, not a fresh Enforcer; a wounded or airborne Enforcer, yes; the Collar Check opens a near miss)
- the Launch knocks men over and lands the operative in the dive stance with the tight spread
- the M32 shell bursts on landing
- the knife on a Flamer cooks off the can
- the boss on one knee still executes through RB

**Evidence:** cloud captures of the grab, a Launch into a dive, the alley-oop dropkick and a hotel glass throw.

## 11. Open

- The numbers in §§3–5 are starting values for the owner's playtests.
- Whether the Clinch belongs in boot camp (design §8.11) as a tenth step, and whether Survival gets a first-time tip for it.
- Whether a doctrine or passive should be built round it (a Brawler body, a clutch upgrade in drops). Survival progression isn't decided, so not now.
