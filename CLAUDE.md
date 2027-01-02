# CLAUDE.md

Working title: GRAFT (placeholder)

A single-player first-person shooter for Android, played with a controller. Military science fiction. The player is a heavily augmented soldier fighting unaugmented human soldiers. The owner works from a phone only. Claude Code does the engineering and makes the assets.

**Current phase: prototype.** The goal is to get the core systems working and feeling right: gunplay, movement, the damage simulation and the augment system. Story, world, progression and release plans are not decided. Don't build around assumptions about them.

Items marked *(proposal)* are Claude's suggestions and can change. Everything else was decided by the owner.

---

## 1. Working rules for Claude Code

### First session (done 2026-11-01; see `docs/tooling-status.md`)

1. Move sections 3–6 (the game design) into `docs/design.md` and leave a one-line pointer here. This file loads every session, so keep it short.
2. Scaffold the repository (§9.3).
3. Add the tooling: `.mcp.json`, `.claude/settings.json`, scripts in `tools/`, project skills (§10).
4. Add the CI workflow (§11).
5. Check every tool in §10.4. Report what works and what doesn't.
6. Start milestone M0 (§12).

Commit after each step.

### Always

- The owner only has a phone. They can't run commands, open an editor or read long diffs. Show progress with screenshots, test results, CI runs and APK builds.
- Don't say something works without evidence: a passing test, a screenshot you looked at, a CI log, or the owner's playtest notes.
- You make the assets (§7). Build each mechanic with simple shapes first so gameplay work isn't blocked, then replace them with finished assets.
- Tuning values (weapons, parts, enemies, gore, camera feel) go in `.tres` resource files, not in code.
- Tests: keep them lean (owner, 2026-11-21: usage). Write tests only for what a player meets or what the APK build needs, a few per feature, not dozens. Locally run only the test files the change touches (`tools/check.sh -gselect=<file>`); CI runs the full suite on every push.
- Typed GDScript. Treat static-typing warnings as errors.
- Paid APIs (Meshy, ElevenLabs, Tripo3D): ask the owner first and say roughly how many calls you'll make. Tripo: one generation per asset, no variants or retries unless the owner asks (owner, 2026-11-17); the free rig-check before a rig.
- Don't push git tags. The cloud GitHub proxy rejects them; CI creates release tags.
- When a decision changes, update the docs in the same commit.
- Tone: grounded military science fiction. Every ability comes from hardware. No magic, psychic powers, occult or religious-supernatural elements, and no anime styling.

---

## 2. The game

- **Player and enemies.** You are augmented. For now, enemies are ordinary unaugmented humans: triad members (owner, 2026-11-03), in waves in the test range and on a rolling clock on the Chinatown docks map (8 at the start, 3 more whenever fewer than 4 are fighting, out of sight; owner, 2026-11-04). Each is one of twelve photographic men made with Tripo3D and fitted to the triad rig (2026-11-17, owner: "remake them in Tripo"; design §5.6b; the procedural wardrobe bank of 2026-11-11 stays as a fallback), and speaks his callouts, mostly in Cantonese with English subtitles (owner, 2026-12-22; design §8.13). In wave modes they hunt you down, pin and flank together, and the last man of a wave is marked on the HUD (owner, 2026-11-16; design §5.6a). The first melee type, the Hatchet Man, came 2026-11-15 (design §8.8a); attack dogs (German shepherds) 2026-11-17 (design §8.8b); the Grenadier (M32 lobs, black bandana) and the .44 Enforcer who rushes cover to cover, 2026-12-01 (owner; design §8.8d, §8.8e; the old pump-gun Enforcer is now the Bruiser, with the Saiga-12K since 2026-12-25); the two-person MG42 team (Gunner + Ammo Bearer who carry out, set down on a tripod, and suppress open areas while stationary), 2026-12-05 (owner; design §8.8f); and the first boss, the Incense Master, on wave 5 (owner, 2026-11-15; design §8.7a, the execution §8.7b). The difference between you and them should show everywhere: speed, strength, durability, perception, what you can carry, and how they react to you. It's a power fantasy, but fights should still take skill.
- **Maps:** Chinatown docks (§7.1); from 2026-11-18 (owner) the Golden Dragon hotel: an abandoned, fully lit five-star lobby, all indoors, enemies from six lifts and the street, winding corridors round a central atrium with long sight lines (design §7.2); from 2026-12-01 (owner) Red Teak (紅柚木), the first day map: a triad logging and tin-mining camp in the Southeast Asian hills, a stilt longhouse, campfire, log yard, mine pit and rice paddies in a jungle clearing, enemies out of the woods, a valley of terraces and karst towers below for scale (design §7.3); from 2026-12-24 (owner) Deep Water (深水): a syndicate's private party island off Hainan by day, a courtyard house and other buildings to disappear into, doors you kick in on the men gathered outside, windows that hide you, enemies from a speedboat, a trap door and the shore, never inside (design §7.4); Deadweight, a freighter at night (design §7.5); from 2026-12-31 (owner) Spin Cycle: the Golden Dragon's laundry at 04:40, a poor Chinatown family's place, one close room in a figure of eight round banks of old washers, enemies from six bays behind the walls (design §7.6), the last map before 1.0. Mostly Blender, not Tripo (the Tripo balance was low); Deep Water and Spin Cycle all Blender.
- **Main mode: Survival** (owner, 2026-11-15; design §8). Waves on a map, getting harder. You start with a doctrine (a baseline body), one gun (Five-seveN, MP5 or Mossberg 500) and one active at Mk I, a tuned-down version; the actives as built are Mk III, the ceiling. After every wave a supply drop brings one item or a choice of two (guns, actives, passives, marks); the doctrine and what you already own steer the odds, so a run can aim at a build. A boss every fifth wave drops the active he carries or a mark for it. Many more enemy types per map, themed (triad on Chinatown), melee ones included. "A power fantasy that you have to earn." Death ends the run. Today's open mode (every gun and part, the loadout screen) stays as **Sandbox**.
- **Simulation.** Simulate as much as an immersive sim would (bodies, damage, ballistics, enemy behavior), but keep combat fast. Every system has to work at full speed, without menus or pauses.
- **Gunplay.** The goal is the best gunplay in any mobile shooter. References: Call of Duty for gun handling, Doom for speed and aggression, Halo for readable weapons and enemies, F.E.A.R. and Trepang2 for slow motion and hit reactions, S.T.A.L.K.E.R. for weapon weight, Soldier of Fortune for locational damage and gore.
- **Tone.** Warhammer 40,000's hardware and industrial scale without its supernatural side. Deus Ex's augmentation. Halo's military hardware. Soldier of Fortune's grounded, violent military action.
- **Visuals.** Realistic enough that weapons and violence look convincing. Beyond that, the look relies on color, lighting, atmosphere and effects more than on detailed geometry and textures.
- **Not decided yet:** story, world, factions, meta-progression between runs, release platform.

---

## 3–6. Game design

Augmentation (§3; the actives in §3.4, §3.4b, §3.4c, §3.4d, §3.4e and §3.4f, the passive library in §3.6, colours in §3.7), test loadouts (§4; the Governor and the Slagger plasma pistol §4.9, the Steyr AUG and its 1-8x28 scope §4.10, the SPAS-12 §4.11, the .44 Magnum §4.12, the MP40 §4.13, real gun sounds §4.14, the bolter §4.15, tuning `data/weapons/bolter.tres`; the flamethrower §4.18, tuning `data/weapons/ammo/thickened_fuel.tres`; the Ironstave warbow §4.19, tuning `data/weapons/ammo/ironstave_bow.tres`, `arrow_*.tres`; the SCAR-UH Hati §4.20, the Fenrir's second build, tuning `data/weapons/hati.tres`; the Mossberg 500 §4.21, which took the Saiga-12K's place and shells, tuning `data/weapons/mossberg500.tres`; the K-40 Splinter §4.22, tuning `data/weapons/splinter.tres`, what a blade does `ammo/splinter_shard.tres`), combat simulation (§5; the triad weapons traced from photos §5.6c, `raw_assets/weapons/triad_arms/`; the squad hunt §5.6a, tuning `data/enemies/hunt.tres`; the dropkick §5.7b; the Clinch §5.7c, tuning `data/player/clinch_default.tres`, its throws `data/player/throws/`; men off their feet and what walls do about it §5.7f, tuning `data/enemies/tumble_default.tres`; the Snatch mechanic & first-person melee weapons §5.7d, tuning `data/player/snatch_default.tres`, `data/weapons/snatched/`), art direction (§6; the adaptive music §6.1, tuning `data/audio/music.tres`), maps (§7; Red Teak §7.3, tuning `data/levels/jungle_look.tres`, `jungle_day.tres`; Deep Water §7.4: its doors `data/levels/breach.tres`, how a squad searches a house for you `data/enemies/house_search.tres`, the look `data/levels/island_look.tres`, `island_day.tres`; Spin Cycle §7.6: `data/levels/laundry_spawns.tres`, the look `laundry_interior.tres`) and the Survival mode (§8: runs, marks, drops, doctrines, waves, bosses, the enemy roster; boot camp and the first-time tips §8.11) live in [`docs/design.md`](docs/design.md). Survival tuning: `tools/run/gen_pool.py` → `data/run/survival.tres` (don't hand-edit the .tres).

---

## 7. Assets

The owner doesn't make assets. Claude makes them in the cloud session.

**Blender 5.2 LTS**, installed by the setup script and driven by Python. Every asset has a generator script in `raw_assets/`, so it can be rebuilt and adjusted.

- Weapons and augment hardware: hard-surface modeling with modifiers (bevel, boolean, mirror, array, weighted normals), built to real dimensions.
- Environment kits and props: modular pieces on a grid.
- Materials: procedural shaders baked to texture maps with Cycles on the CPU, then compressed for mobile.
- Guns must never look like toys (owner, 2026-12-24: "I feel like you default to like a slightly cartoony base, and I don't like that when it comes to the guns in this game"). Real proportions from photos, small edge breaks, no decorative panels, and surfaces from scans of real materials (`raw_assets/_lib/fieldwear.py`). **"Graphize"** is the owner's word for making a weapon look photographed: real, not necessarily worn (skill `graphize`, 2026-12-24).
- LODs, collision meshes, correct scale and pivots, glTF export.
- After each change, render a preview (turntable or four views) and look at it before committing. Send the important ones to the owner.

**Humans:** MPFB (MakeHuman for Blender, a free extension) generates rigged human bodies. Check and record the license of each asset pack you use. For animation, start from Quaternius's Universal Animation Library (CC0), retargeted, plus procedural layers for aiming, hit reactions and ragdoll.

**Textures and HDRIs:** Poly Haven and ambientCG, both CC0.

**Sound:** layered and processed. Use CC0 sources where they exist. ElevenLabs sound generation needs the owner's approval because it costs money.

**Optional, paid:** Meshy (text or image to 3D) for props and starting meshes. Tripo3D (`openapi.tripo3d.ai/v3`, key added by a network secret; image-to-model and the quadruped auto-rig made the attack dog, `raw_assets/characters/attack_dog/`). Its meshes beat the hand-built ones on organic shapes; review them as critically as your own Blender work. People: `raw_assets/characters/triad_tripo/` (concept image → image-to-model → `build.py` fits him to the triad rig with our own skeleton and weights, cuts him for dismemberment; design §5.6b). The first-person arms are prosthetic hands built in Blender (`raw_assets/_lib/prosthetic.py`, 2026-11-25, design §3.4a): the gun-arm scripts keep their poses, the actives' kit hand keeps its node names and pivots so the deploy clips don't change.

Log every third-party file and its license in `CREDITS.md`.

---

## 8. Target device and performance

Moto G 5G (2025): MediaTek Dimensity 6300, Mali-G57 MC2 GPU, 4 GB RAM, 720×1604 screen at 120 Hz.

Starting budgets. These are guesses: measure them on the phone in M0 and replace them.

| Budget | Start |
|---|---|
| Frame rate | 60 fps; locked 40 or 30 as fallback settings (40 added 2026-11-13, optimization overhaul P-02) |
| Render scale | 0.8–1.0 of 720p |
| Draw calls | ≤ 150 |
| Triangles on screen | ≤ 250k |
| Active enemies | ≤ 12 |
| Ragdolls simulating | ≤ 3 dead, frozen after about 2.5 s (5 for a moment, while still flying), plus ≤ 5 living men off their feet (2026-12-27, design §5.7f; not yet measured on the phone) |
| Blood stains | ≤ 112 large + 384 single drops and runs, oldest fade out; ≤ 768 drops in the air (one draw call). Raised 2026-12-22 for "way more blood"; not yet measured on the phone |
| Live particles | ≤ 1,500 |
| Dynamic lights | ≤ 4; only one casts shadows |
| RAM | ≤ 1.2 GB |
| Heat | No throttling below target after 20 minutes |

For the machine gun at 1,200 rpm: pooled hitscan, a tracer every few rounds, one shared muzzle light, a cap on decals per second, and a looping fire sound.

---

## 9. Tech

### 9.1 Stack

- Godot 4.7.2, the latest stable release as of 2026-11-01. 4.8 is in beta; consider moving once it's stable.
- Mobile renderer (Vulkan). Compare it with the Compatibility renderer in M0 by measured frame time.
- Typed GDScript, Jolt physics, GUT for tests.
- Android arm64, landscape, gamepad required.

### 9.2 Architecture *(proposal)*

- **Parts:** each part is a resource with the properties in §3.2. A body model adds up mass, power, heat and capacity. Stats are base values plus modifiers from parts. Data links connect parts that read and write shared values.
- **Appearance:** each part lists meshes and attachment points for the first-person arms and the full body. Changing the loadout rebuilds the character model.
- **Input contexts:** base FPS controls sit at the bottom of a stack. Each active part pushes its own control context and pops it when it ends.
- **Active part states:** idle, deploying, active, recovering, cooldown. Handles power and heat costs, interruptions (EMP, damage), and handing over the camera and HUD.
- **DamageInfo:** amount, type, penetration, impulse, zone, bone, point, normal, source, flags.
- **Time:** a global time scale for slowdown, with a separate scale for the player. Audio pitch follows.
- **Pools** for projectiles, decals, blood, gibs, sounds and ragdolls.
- **One event bus** autoload for combat events.

### 9.3 Repository layout

```
project.godot        # the repo root is the Godot project root
addons/              # GUT and other addons
src/
  core/              # event bus, pools, input contexts, settings
  body/              # parts system, stats, appearance
  player/            # movement, camera, first-person arms
  weapons/           # weapons, ballistics, feedback
  augments/active/   # one folder per active part
  ai/                # perception, squads, morale
  gore/              # damage zones, blood, decals, ragdolls, dismemberment
  vfx/ audio/ ui/ levels/
data/                # .tres resources: weapons, parts, enemies, surfaces, gore
assets/              # exported models, textures, audio
raw_assets/          # Blender generator scripts and sources (.gdignore)
tests/               # GUT tests
tools/               # setup, check, screenshot scripts (.gdignore)
docs/                # design, playtest log, credits notes (.gdignore)
.claude/skills/  .claude/settings.json  .mcp.json
.github/workflows/
```

Put an empty `.gdignore` file in `raw_assets/`, `tools/` and `docs/` so Godot doesn't import them.

### 9.4 Default controls (remappable)

| Input | Action |
|---|---|
| Left stick / L3 | Move / sprint |
| Right stick / R3 | Look / knife: a reverse-grip stab (2026-12-26, design §3.6; yields to RT while a snatched melee weapon is held). At a shut door on Deep Water: kick it (§7.4; sprinting, sliding or dropkicking into it does too) |
| LT (hold) / RT | Aim down sights / fire. With a snatched melee weapon (Fire Axe / Chinese Cleaver, §5.7d): tap RT for light combo, hold+release RT for power attack (embed/sever), press LT while embedded to wrench/rip free in a blood shower, or hold LT + press RT to throw the weapon |
| LB | The selected active part (tap on / tap off; the LC-6 catcher is held: hold to catch, let go to throw back, owner 2026-11-13; the XS-4 Switchback too: hold to mark a man, let go to trade places with him, an active you install since 2026-12-22, design §3.4f). While a part is out, RT and LT are its own (a piloted HK-09 takes the whole pad, design §8.8j; whip: LT + right stick steers, RT lashes; mesh arm: RT grabs, RT throws; drone: sticks fly, A/B climb/sink, RT detonates; setae: LT marks, RT throws) |
| RB | **Snatch** (owner, 2026-12-01, §5.7d) takes priority when a knocked-loose enemy weapon is airborne or pinned within reach: whips it straight into use (single-mag stolen firearm or true RT melee weapon; chains directly from one stolen weapon into the next). Otherwise **The Clinch** (owner, 2026-11-28; reworked 2026-11-29; throw and Launch retuned 2026-11-30; design §5.7c): grab the man in reach (Grip against his Brace; above it, a Collar Check, which can knock his weapon airborne) and hold him as a human shield, 5 s or more, your sidearm up on its own over his shoulder (only a sidearm fires; it reloads itself; LT for the sights). RB again throws by what's in front of you (2026-12-27; the ring names it): Throw, Wall Smash with a wall in reach, Sling while you turn, Into Them at a group, Toss aiming high, Spike or Over The Edge aiming low; held 0.35 s Overcharge; a throw is a wind-up and a heave (shoulders, a step, the arm out after him) and you stay on your feet. While holding: A Launch (boot in his knee, boot on his back, a high, slow arc back into the dive stance), X grenade (an M32 shell into his back, a kick), B slide-surf, R3 knife, LB the HV-3 or KR-5. Executes a boss down on one knee (2026-11-15, §8.7b) |
| A | Jump (wall-run on contact) |
| B | Slide (a tap runs it out) / crouch |
| X | Reload (hold to interact; the M32A1, the Governor, the SPAS-12 and the Mossberg 500 load a round at a time, RT stops and fires). With the Ironstave: calls every arrow back, or lets the string down while drawing (§4.19). In the Clinch: the grenade (§5.7c) |
| Y | Tap: discard active snatched weapon back to your gun, else previous weapon. Hold: weapon wheel (owner, 2026-11-02; the MG barrel change needs another input in M3). Since 2026-11-20 the wheel is GTA V style: the stick picks a category (pistols, SMGs, shotguns, rifles, heavy, special), D-pad left/right scrolls the guns in it (design §4.7). Snatched enemy weapons never enter the wheel |
| D-pad | Left / down / right: select active part 1 / 2 / 3 for LB, in the order they were installed (default: RX-9 / GX-4 arm / empty; 2026-11-10: any three of nine; 2026-11-13: of ten; 2026-11-14: of eleven; 2026-11-24: of twelve). Up cycles the Mossberg 500's shells or toggles the Fenrir 10 gauge (design §4.16; **held** 0.3 s, it swaps the Fenrir for the Hati and back, §4.20) or the flamethrower's igniter (§4.18), or the Ironstave's arrowhead (§4.19), or throws the AUG's scope between 1.5x and 4x (§4.10) |
| Menu / View | Pause / body status and loadout (in Survival the body can be viewed, not changed) (built 2026-11-05; loadout 2026-11-08; LB there: colours, 2026-11-10; 2026-11-11: every part on one grid, A installs or removes, RB jumps to the part that supplies a missing requirement) |

Aiming: response-curve presets, acceleration on full tilt, radial deadzones, aim assist in layers (slowdown near targets, slight pull while aiming down sights). Gyro aiming from the phone if the controller holds it.

---

## 10. Cloud setup and tooling

### 10.1 Environment (the owner sets this once at claude.ai/code)

Cloud sessions read this repo's `CLAUDE.md`, `.mcp.json`, hooks in `.claude/settings.json`, and `.claude/skills/`. They don't install plugins listed in settings. See the [cloud environment docs](https://code.claude.com/docs/en/cloud-environments.md).

1. **Network access:** Custom. Tick the option to include the default list, then add:

   ```
   download.blender.org
   extensions.blender.org
   static.makehumancommunity.org
   api.polyhaven.com
   dl.polyhaven.org
   ambientcg.com
   opengameart.org
   ```

   Add `api.meshy.ai` and `api.elevenlabs.io` only if you use those services. GitHub, npm, PyPI, Ubuntu packages and Docker Hub are already in the default list.

2. **Setup script:** paste the contents of [`tools/setup_env.sh`](tools/setup_env.sh). It installs the Xvfb/Vulkan packages, Godot 4.7.2 into `/opt/godot` and Blender 5.2.3 into `/opt/blender`, logs failures to `/opt/setup-errors.log`, and always exits 0.

3. **Environment variables:** only if you use paid services: `MESHY_API_KEY`, `ELEVENLABS_API_KEY`. Anyone who can use the environment can read these. Network secrets in the same dialog keep keys hidden from the session.

If something fails:

- The script logs failures to `/opt/setup-errors.log`, and the SessionStart hook prints them.
- If a GitHub download is blocked inside the session, do the download in a GitHub Actions workflow (Actions has open internet access) and commit the result or attach it to a release.
- If the script takes longer than about 5 minutes, the environment isn't cached. Move the Blender download into the SessionStart hook.

Cloud VMs have about 4 CPU cores, 16 GB RAM, 30 GB disk and no GPU. Android exports run in GitHub Actions.

### 10.2 MCP servers

`.mcp.json`:

```json
{
  "mcpServers": {
    "godot": {
      "command": "xvfb-run",
      "args": ["-a", "-s", "-screen 0 1280x720x24", "npx", "-y", "@beremaran/godot-agent-loop@2"],
      "env": { "GODOT_PATH": "/opt/godot/godot" }
    }
  }
}
```

- **Godot Agent Loop** ([releases](https://github.com/beremaran/godot-agent-loop/releases/tag/v2.0.0)) runs the game, takes screenshots, reads the scene tree, sends input, waits for conditions and runs tests. Its developer tests it on Linux under Xvfb with software rendering. 2.0.0 (August 2026) was the latest version checked; use the newest 2.x that works.
- Add Meshy (`npx -y @meshy-ai/meshy-mcp-server`) and ElevenLabs (`uvx elevenlabs-mcp`) entries only after their API keys are set. If an `.mcp.json` variable is unset, Claude Code can silently drop that server ([issue](https://claudeissues.com/issue/60513-stdio-mcp-server-silently-dropped-when-var-substitution-fails-docs-promise-fail)).

### 10.3 Blender tooling

Claude runs Blender directly: `blender -b --factory-startup --python script.py -- <args>`, or `tools/blender.sh script.py <args>`, which falls back to the `bpy` module from PyPI (same version, in `/opt/bpy-venv`) when the binary isn't installed. That covers modeling, materials, baking, rendering and export, so no Blender MCP is needed to start.

The official Blender Lab MCP server (v1.0.3, needs Blender 5.1 or newer) works through a Blender add-on and mainly targets an open Blender window. Its background-mode support is limited. Try it later if direct scripting hits a limit.

### 10.4 Verification

- `tools/check.sh`: import the project, validate scripts, run GUT (`godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`).
- `tools/screenshot.sh`: run a scene under Xvfb with software Vulkan and save PNGs. Budget about 30 seconds per shot. Use fixed camera positions in each test room (`capture_cameras` group).
- `tools/check_apk.sh <file.apk>`: what's inside the finished APK against the project (every value in `data/`, and that the player has his R3 knife). CI runs it on every build. The tests and cloud screenshots run on the project and can't see what an export loses: declare a packed list `@export var x: PackedFloat32Array = PackedFloat32Array()`, never `= []` (Godot 4.7.2 empties those in the APK).
- No Godot in the session: write what to run into `tools/views/request.sh` and push. The Views workflow runs it with Godot and software Vulkan and puts the pictures and logs on the branch `ci-views` (2026-12-24).
- `godot -- --bench=<seconds>` runs the frame-time benchmark at startup, prints JSON and quits.
- `godot --doctool <dir>` dumps the class reference for the installed version. Check APIs there instead of relying on memory.
- `blender --version` and a test render, to confirm Blender works.
- Godot Agent Loop scenarios: scripted input with assertions (enemy dead, ragdoll active, decal count under the cap).
- On the phone: a debug overlay (FPS, frame time, draw calls, memory, counts of enemies, ragdolls and decals); a bug-report button that saves logs, settings and loadout to a file the owner can share; input recording.

### 10.5 Skills

- Copy the relevant GodotPrompter skills (MIT, by jame581) into `.claude/skills/`: architecture, state machines, navigation, animation, input, performance, code review. Keep the license file. ([overview](https://www.sourcepulse.org/projects/31409234))
- Write project skills in M0: `godot-verify`, `blender-assets`, `weapon-feel`, `gore-and-ragdolls`, `perf-budget`, `asset-sources`. Since then: `graphize` (2026-12-24).

### 10.6 SessionStart hook

`tools/session_start.sh`: exit unless `CLAUDE_CODE_REMOTE=true`. Print the Godot and Blender versions and the contents of `/opt/setup-errors.log`. Import the project if `.godot/` is missing.

---

## 11. CI (GitHub Actions)

- **Every pull request builds an APK**, and so does every push to any branch and a manual dispatch (owner, 2026-11-11 and 2026-11-12). Not only `main`: never tell the owner a build waits for a merge to `main`. The newest build replaces `dev-latest`; its title has the build time and commit, its notes the branch and whether the tests passed.
- Jobs (2026-12-22): import (cached), then four test groups and the APK side by side, then publish; the release notes open with the failing tests. Steps: download and cache Godot 4.7.2 and its export templates; import; run GUT (a failure turns the run red but never stops the APK); export a debug APK (arm64) signed with a keystore from repository secrets, or, without them, the fixed debug key in `tools/android/` (never a new key per run: Android then rejects every update); publish it to a rolling `dev-latest` GitHub Release that the workflow creates.
- Run an explicit import before exporting. Headless exports have dropped resources in past Godot versions.
- Claude checks runs with REST commands (`gh run list`, `gh api repos/{owner}/{repo}/actions/runs`). GraphQL commands such as `gh pr` don't work through the proxy.
- Keep the release keystore in GitHub Secrets, and the owner keeps an offline backup.

---

## 12. Milestones

Each milestone ends with an APK on the owner's phone and an entry in `docs/playtest-log.md`.

1. **M0 – Foundation.** Repo, tools and CI producing an APK. A test room, controller movement and camera, the debug overlay, and the renderer comparison.
   Done when the APK installs from Releases, the test room runs at 60 fps on the Moto G, and cloud screenshots work.
2. **M1 – Pistol.** Built in slices, core gunplay first (owner decision 2026-11-01; see `docs/m1-gunplay-plan.md`). Suppressed Five-seveN with the full feedback list (§5.3). Saiga-12K with buck, slugs and Dragon's Breath (owner, 2026-11-02; design §4.3). Sprint, slide, wall-run, mantle. Locational damage, penetration, gore and ragdolls. Three enemy roles with awareness, suppression and morale. Wave mode. First finished assets: the Five-seveN, first-person arms, one enemy.
   Done when the owner wants to keep playing the wave mode. Status 2026-11-04: all slices built (M1a gunplay, M1b movement, M1c triad enemies, gore, ragdolls, AI, waves); waiting for the owner's playtest. Owner, 2026-11-04: M1 is more or less complete; next, polish and atmosphere, starting with the Chinatown docks map with rolling spawns (design §7, now the main scene; the test range is under Pause → Map).
   2026-11-14 (owner): the game opens on a main menu: the operative, helmet off, smoking against the restaurant front; the loadout screen dresses him in the scene; Begin starts the map (design §7.1). The slide is shorter (about 7 m) and launches men into the air instead of hurting them (design §5.7).
   2026-11-17 (owner: "smooth stepping... like Modern Warfare 2019", not "a camera gliding"): footfalls tied to ground covered, the head and gun riding the stride with weight shift, footstep sounds, planted starts, stops and turns; the slide unchanged (design §5.7a).
3. **M2 – Parts system.** Loadout screen. Power, heat, mass and capacity. At least 8 passives with visible changes. The drone, whip and time slowdown.
   Done when three different loadouts play noticeably differently.
   2026-11-08 (owner): the passive system: ~35 core stats with relationships (load, structure cap, momentum, link range, heat), 37 passives with tradeoffs and requirements, four presets, a loadout screen, the R3 strike; four parts with finished hardware (design §3.6).
   2026-11-10 (owner): seven more actives with models, deploy animations and sounds (the monofilament whip, the Shrike drone, the mesh arm that grabs and throws, plus ram thrusters, a thermoptic shroud, a fan shield and an arc projector: nine in all, any three on the D-pad), and the part-by-part colour customizer (design §3.4b, §3.7).
   2026-11-13 (owner): the SX-8 Urticating Setae, the AoE: a dead-eye that marks up to four or five body parts with LT, then throws nanite needles that leave cavitation wounds (design §3.4c). LT/RT while it's out: mark/throw.
   2026-11-14 (owner, asked 2026-11-13): the LC-6 Lorentz Catcher: hold LB and enemy rounds from the front are caught in a magnetic field in front of the left hand; let go (or run out of time or heat) and exactly those rounds go back out over a wide area at the aim point (design §3.4d).
   Started 2026-11-05 (owner): the parts system foundation, the operative's base body (the GS-2 graft suit; helmet on or off, with the owner's face; Y on the body-status screen) on a body-status screen, and the time slowdown (RX-9 on LB). See design §3.4, §3.4a. 2026-11-07: three actives on LB picked with the D-pad, and the second active, the GX-4 Gauss arm.
4. **M3 – Heavy weapons.** MG42-style machine gun with heat and barrel changes (the gun itself, its handling and a flat carry penalty were pulled into M1 by the owner on 2026-11-01; heat and barrel changes stay here). Heavy armor parts, two more actives, dismemberment (pulled forward and built 2026-11-11, design §5.5), machine-gunner and anti-augment enemies.
   Done when sustained fire tears up a room and the phone holds its frame rate.
   2026-11-14 (Claude's choice; owner: "find something missing and add it"): the M32A1 six-shot 40 mm grenade launcher, the first explosive gun. Rounds fly an arc, arm after 9 m, and burst on impact or, aimed, in the air past the point the fire-control sight lased (over cover). Real fragments that cover stops, a revolving cylinder that loads a round at a time, and a new look for every blast (fireball, smoke, dust ring, scorch), the drone's included (design §4.8).
5. **M4 – Look and sound.** Art direction applied to two or three test areas, lighting, an audio pass.
6. **S1 – Survival foundation** (owner, 2026-11-15: the direction for the main mode; design §8). Now the current focus.
   Built 2026-11-15: the design (§8); Mk I/II/III for all eleven actives; the run (doctrines as baseline bodies, supply drops with doctrine and affinity bias, threat-budget waves, lieutenant waves standing in for bosses); the Blue Lantern recruit; Survival on the main menu with the kit screen, the drop screen and the run-over screen. Today's mode is Sandbox.
   2026-11-15 (owner): the Hatchet Man, the first melee enemy: hatchet or cleaver, flanks from cover to cover, vaults low walls, a telegraphed chop to dodge, stagger or block (design §8.8a). Survival from wave 4; Sandbox spawns too.
   2026-11-15 (owner): the first boss, the Incense Master, on wave 5: a huge bald enforcer in black leather with a gold-and-diamond pendant and a Gauss prosthetic for a right arm; a haymaker, a ground pound to jump, a charged Gauss shot the LC-6 can catch and throw back. A short entrance cutscene; at zero he goes down on one knee and RB plays a first-person execution (punches, the head goes, the fist examined and shaken off). He drops the GX-4 or its next mark (design §8.7a, §8.7b).
   2026-11-17 (owner): attack dogs, German shepherds that gallop in, leap and bite; Chinatown spawns and Survival from wave 6. The first Tripo3D asset: generated, reduced, auto-rigged, animated in Blender (design §8.8b).
   2026-11-17 (owner: "remake the models you're not impressed by in Tripo"): every triad man and the Incense Master are now Tripo3D men on the triad rig, eleven looks plus the boss, the Blue Lantern in his own (design §5.6b).
   2026-11-18 (owner): map 2, the Golden Dragon Grand Hotel (design §7.2), and two guns with it (design §4.9): the Governor, a black polymer .45-70 lever action (the lever is thrown after every shot: bolt, case, hammer, a heavy clunk in sound and rumble), and the SL-9 Slagger, the first energy weapon, a welder-built plasma pistol (hold to charge, 2.75 s to full; grazes set men alight and panicking, a charged trunk hit burns a hole through, limbs come off cauterised and burning).
   2026-11-20 (owner: "an automatic rifle, like an assault rifle niche ... a very realistic Steyr AUG"): the AUG A1 (StG 77), traced from reference photos and checked against them by overlay; olive stock, 1.5x integral scope (aiming goes through it, circle reticle), progressive trigger (light pull single, full pull automatic), clear magazine showing the rounds left (design §4.10).
   2026-11-20 (owner: "the SPAS 12 ... stock folded up ... one-to-one with the actual SPAS 12"): the SPAS-12, traced from a studio photo with the stock folded and checked by overlay; pump only, and after every shot the gun comes up while the left hand racks the pump (Doom style); slower than the Saiga, more damage, a little more range, a tighter pattern and a smaller ring; a layered stereo boom (design §4.11).
   2026-11-21 (owner: the SPAS-12 "not nearly lethal enough ... birdshot", its sounds "an arcade game with coins"): far more damage per shell than the Saiga (game balance, not ballistics), kills throw men, hits stagger; the shot and pump replaced with real CC0 recordings (a Remington 870 rack; a Nova and a Mossberg on a range), design §4.11. The GTA-style category wheel of 2026-11-20 never reached a build (committed after its PR merged); it is in now.
   2026-11-21 (owner: enemies "all mass together"): the squad splits into packs of 3; only 2 packs hunt at once, the rest hold 22 m off on their own side; new packs spawn apart (design §5.6a). The SPAS-12 walked back about 17 % (design §4.11).
   2026-11-22 (owner: jump, press A again in midair to launch a brutal dropkick, knock enemies far into the air, and draw into a Max Payne / John Woo dive-fire stance): articulated first-person GS-2 legs and combat boots (`fp_legs`), magnetic lunge assist, high-arc knockback with wall-slam and domino collisions, Newton's-third-law backward rebound, holster-tuck to canted dive-firing gun stance with tightened airborne spread, RX-9 time-dilation synergy, synthesized dropkick SFX, and Pause → Tuning → Dropkick sliders (design §5.7b).
   2026-11-23 (owner: "the revolver, a wheel gun ... a beautiful looking 44 Magnum ... stainless steel chrome ... a nice wooden handle ... really, really punchy recoil ... smoke ... from the barrel ... modeled after a real picture"): the S&W Model 629, traced from a photo of a real stainless 6" 629 with wood target grips; six rounds and a speedloader; every shot the gun leaps out of the grip, the view shakes and punches, the barrel keeps smoking; hollow points that burst heads; shot and reload cut from real recordings (design §4.12).
   2026-11-23 (owner: "a triad enemy flamer... agile, fast-moving... aerosol and a lighter to spray fire... shoot and hit the can of aerosol in the enemy's hand, they will blow up... engulfed in a fireball, and can also potentially affect some enemies near them"): the Triad Flamer (`FlamerBrain`, `AerosolCan`, `FlameJet`, `data/enemies/flamer.tres`), reusing Tripo3D triad bodies with Blender-built red-and-yellow aerosol can and flip-top brass lighter + flickering pilot flame; sprints and strafes while spraying damaging fire + player afterburn, with a precision weak-point hitbox on the can that ruptures into an engulfing fireball and ignites nearby enemies (design §8.8c). Survival from wave 7; Sandbox spawns on Chinatown and Hotel.
   2026-11-24 (owner: "a self-heal... but also a life steal... a vent opens up on his hand and a swarm of tiny robotic flies... pick his skin clean... like the Colossal Titan... 35 to 40% of my max health... an emergency thing... brutal"): the HV-3 Harvester Hive, the twelfth active. LB sends a swarm of harvester microdrones out of an iris in the left palm at the man under the crosshair; he's out of the fight at once, stripped to the muscle in 0.7 s and drops flayed; the swarm docks and 38 % of max health comes back. Dogs too; a boss loses a third of his skin. One swarm, rebuilt in about 22 s (design §3.4e).
   2026-11-25 (owner: "the first-person hands ... significantly more high fidelity and convincing ... a sleek, prosthetic look", without redoing the actives' deploy animations): prosthetic hands on all eight gun-arm sets and on every active arm, the knife and the execution; gloss shells over a dark chassis, titanium knuckles, plated backs, a plated forearm with a lit collar; the deploy clips unchanged key for key (design §3.4a).
   2026-11-26 (owner: "Boot camp. A guided 3-minute range sequence ... then a small live wave. Add first-time prompts in Survival"): BOOT CAMP on the main menu (the cursor starts there until it's done): nine steps in the test range on a card in the top right (move, sprint, slide, shoot, knife, dropkick, the GX-4 on D-pad down + LB, the RX-9 on D-pad left + LB, four men who shoot back), Pause → Skip this step, an end card into Survival. In Survival, first-time tips, once each ever, never pausing (design §8.11).
   2026-11-27 (owner: "Adaptive Industrial Combat Score & Event Stingers"): the first music. `MusicDirector` (autoload) plays three synchronized synthesized stems (Tension Pulse, Combat Drive, Boss Threat) that follow the fight; RX-9 pulls the score under water (low-pass and a pitch/tempo bend); the hotel's lobby and bar jazz ducks during combat and swells back between waves; stingers for wave start, wave cleared, supply drop, Mk III, boss kneel and run over; Pause → Music (design §6.1).
   2026-11-27 (owner: "replace all the firearms that use Python to generate a synthetic sound ... real recordings"): every firearm's shot and tail, the enemies' included, cut from real CC0 recordings of the closest real gun (design §4.14); the rail carbine, Slagger and GX-4 aren't firearms and keep theirs.
   2026-11-28 (owner): the Clinch, a strength-gated RB grab that catches launched men and throws them, the operative diving into the dropkick's dive-fire stance; planned in [`docs/clinch-plan.md`](docs/clinch-plan.md), built in one pass the same day (design §5.7c): Grip against Brace with the Collar Check and the parry-clinch, the hold (decision window, squad holding fire, his weight on your legs), Launch, Overcharge, Alley-oop, Spike and Meteor, Springboard, Slide-surf, the gut shot, the M32 shell in his vest, the knife (a Flamer's can cooks off), the actives (NT-5 hand-off, KR-5 rocket spear, AD-2, GX-4, HV-3 vent), the boss's execution and the Gauss-arm wrench, catching leaping dogs, the HUD prompt, sounds, Pause → Tuning → Clinch. The knife stays on R3.
   2026-11-29 (owner, after playing the Clinch: throws "shoot out like a fastball", "they don't tumble", firing any gun with no change of stance; "the real key of this ability ... launching you in the air"): the Clinch reworked (design §5.7c). The grab is a human shield: he's spun round with his back to you, dragged down by the neck (a standing "choked" clip on the triad rig), your hand clamped on his neck, 5 s or more by Grip against Brace; the sidearm comes up on its own (WeaponData.sidearm), only it fires, over his shoulder, and reloads itself; the gun you had comes back after. His squad's rounds go through him for real and reach you weaker (plates stop them). RB throws at a man's speed (about 7.5 m/s), limp and tumbling, and the first wall or floor breaks him (a crunch, blood on it). A is the Launch: a boot in the back of his knee, a boot on his back, up and back into the dive stance while he lies face-down. X fires an M32 shell into his back and kicks him at his friends. The gut shot, one-handed heavy guns and RT-with-the-M32 are gone.
   2026-11-29 (owner: "an MP40 ... traced ... of a real picture ... real sounds ... a little bit of a slower firing, but more damaging submachine gun that rewards aiming down the sights and good shot placement"): the MP40, stock folded, traced from a photo of a real 1943 Erma gun (the camera's bend straightened first) and checked by overlay; an open bolt like the real one (the knob runs forward every shot, 32 and no +1, run dry the bolt rides home and the empty reload cocks it); 522 rpm, about 1.35x the MP5's damage a round, tight on the irons and loose from the hip; the shot from a real Carl Gustav m/45 (a wartime open-bolt 9 mm SMG), the reload from a real pistol's handling (design §4.13).
   2026-11-30 (owner: the throw needs "more physicality ... use your arm and your body"; no dive after a throw; the Launch "needs to have more of an arc ... more of a chance to get shots off"; are the gun sounds and the music in?): throws are a first-person wind-up and heave (the shoulders coil and swing him across, a step in, the prosthetic arm out after him with the hand opening, the sidearm swung clear) toward the crosshair, with no dive; the Launch flies a high, slow arc (about 2.8 m up and 2 s in the air, from 1.7 m and 1 s), the slow beat 0.9 s, the man down 3.2 s (design §5.7c). The music (11-27) and the real-recording gun sounds (11-27) had been finished on branches that never reached main, so no APK since had them; both are merged in now.
   2026-12-01 (owner: "another map ... an illegal mining / logging site run by the triads in ... Vietnam or Thailand ... blood on rice paddies ... very important that this one is during the day ... a central camp structure with a cabin ... a campfire, food ... spawn points ... in the woods, out of sight ... a navigable section of the woods ... use trees as cover"): Red Teak (紅柚木), map 3 (design §7.3). The camp on a hillside shelf: a stilt longhouse to walk through, a cook tarp, a campfire, a log yard and sawmill with a logging truck, an open-cast mine with a mud pond, four flooded paddy terraces with rice and a field hut, jungle north and west with buttressed trees, bamboo, bananas and ferns; below the drop, a terraced valley and 37 karst towers out to 1.4 km. Baked daylight (Cycles sky and sun; the canopy's dappled shade), a real-time sun with shadows on characters and guns, Poly Haven CC0 scans for the ground, bark and tin, painted leaves that sway, sky in the paddy water, a jungle soundscape. 22 spawns, mostly in the woods.
   2026-12-01 (owner, after the cousins' Thanksgiving playtest: "turn the triad weapons into real 3D models ... a grenadier ... a black bandana ... an enforcer ... uses cover and uses a revolver"): the triads' weapons traced from photos like the AUG (Type 56, Ithaca 37, Uzi, Plumb hatchet, Chinese cleaver; the M32 and .44 reduced from the player's), one draw each (design §5.6c); the Grenadier lobs 40 mm over cover with a red landing ring (§8.8d); the Enforcer re-armed with the .44, the Bruiser takes the Ithaca (§8.8e). Not in the weapon wheel.
   2026-12-01 (owner: "the snatch mechanic ... knock their weapon in the air ... press RB ... grab the weapon and start using it ... the axe and cleaver introduce an entire new weapon type, melee weapons that feature as true weapons fired with the right trigger ... power attacks ... sink into an enemy's shoulder blade ... press LT to wrench it out ... shower of blood ... melee weapons can be thrown by holding in LT ... then pressing RT"): **Snatch mechanic & first-person melee weapons** (`PlayerSnatch`, `SnatchableWeapon`, `PlayerMeleeWeapon`, `ThrownMelee`, `MeleeWeaponData`, `SnatchConfig`, design §5.7d). Disarm pops on Collar Check, arm hits, heavy stagger, chop interrupts, R3 strikes, dropkick/slide launches and close kills; RB prioritizes midair/pinned Snatch over Clinch with rapid weapon chaining. Snatched enemy firearms (Type 56, Ithaca 37, Uzi, .44 Magnum, M32A1) come with one full magazine, zero reserve, never enter the weapon wheel, and auto-discard when dry. Fire Axe & Chinese Cleaver act as true RT first-person melee weapons with light combos, hold-release Elder Scrolls power attacks scaling with strength and weapon weight, shoulder-blade/ribcage embed + LT wrench/rip-free blood-shower finishers, and LT+RT throwing (sticks into enemies or walls as retrievable pinned weapons). Upgraded triad weapon detail/baking (`pump`, `smg`, `hatchet`, `cleaver`), added multi-part `--fp` firearm exports and bespoke rigged FP melee models (`fire_axe_fp`, `cleaver_fp`), 38 synthesized SFX clips, HUD prompts, and Pause → Tuning → Snatch.
   2026-12-04 (owner: "new 3D models for the saiga and the governor ... an actual sample photo ... for the governor, use a photo of a Henry big boy tactical ... ensure it ACTUALLY has a lever"): both rebuilt from traced photos like the AUG and the SPAS-12, each checked by overlay. The Saiga-12K from a real исп. 030 (stock, receiver, grip, magazine, handguards, muzzle traced; the optic kept; no foregrip, the left hand on the handguard). The Governor is now a Henry Big Boy X Model traced from a real Henry Big Boy: a real large-loop lever that throws 52° and runs the bolt, the hammer, the gate, black synthetic furniture with M-LOK, fibre-optic sights; new arms with the fingers through the loop (design §4.3, §4.9).
   2026-12-05 (owner: "Add the two person Squad that one carries the MG42 out, the other carried the ammo, but they only start firing when they set it down. So they're a stationary target, but once they're set up and they start targeting you, they're meant to be a big way to add pressure into open areas"): **Two-person MG42 team** (`MgTeam`, `MgBrain`, `MgEmplacement`, `data/enemies/mg42_gunner.tres`, `mg42_loader.tres`, `data/enemies/weapons/mg42.tres`; Blender kit `raw_assets/weapons/enemy_mg42/build.py` → bare reduced `mg42.gltf`, carried `mg42_ammo_box.gltf`, grounded steel kneeling `mg42_tripod.gltf` + live 36-round brass belt MultiMesh; design §8.8f). Gunner and Loader spawn as one linked pack, march in formation without firing, plant the tripod and feed the belt (1.65 s), then become a stationary target pinning open areas with ~1,090 rpm 7.62×51mm bursts across a ±55° traverse sector (plus cover suppression, flank repack, ammo retrieval if the Loader dies before setup, slow solo reload if killed after setup, and Loader takeover if the Gunner drops while emplaced). Survival from wave 8; Sandbox spawns on all three maps.
   2026-12-05 (owner: "a realistic adaptation of a Belisarius Cawl pattern bolter ... perform exactly like a bolter does in 40K ... a difficult to wield weapon like the MG42, but probably even more ... based on my strength ... do the method where you do the tracing"; a novelty that may be cut): **the bolter** (design §4.15), on the wheel's Special wedge, Survival from wave 6. Bolts are rockets (`BoltRounds`, `BoltData`): thrown out at 240 m/s, a motor past 900, a mass-reactive fuse that fires them 12 cm inside what they hit (`Enemy.on_bolt_hit`: the zone is destroyed, a trunk bursts), behind thin cover, or on the face of thick cover, with a small blast and fragments. 20 + 1, about 316 rpm, a progressive trigger. `WeaponData.wield_strength`: a stock operative strains against it (recoil, sway, a tremor, slower sights and feet); myomers and a skeleton graft master it. Its design and name are Games Workshop's (§13).
   2026-12-05 (owner: "trace this like you did the other guns ... I want iron sights. I don't want the scope ... held with 2 hands"): the bolter remodelled from the owner's photo of a stockless boltgun replica (`raw_assets/weapons/bolter/trace.py` → `outline.json` → `build.py`; the photo stays out of the repository), checked by overlay (IoU 0.980): 0.64 m, scaled to a human hand on its grip, the winged skull traced from its gilt; no stock; iron sights (the front fin and an added rear notch, 113 mm over the bore) instead of the scope; both hands on it, the left under the slotted handguard (design §4.15).
   2026-12-12 (owner, on the SCAR-UH Fenrir: gameplay "the best yet", but the orange, the wolf and the cartoon look were wrong; "a more mineral dark tactical mil-sci color ... gunmetal and chrome ... dark worn olive"): refinished with a service SCAR-H's materials, a gunmetal upper, dark worn olive polymer, black steel and stainless where the orange was. The wolf and the painted lettering are gone; side rails and a ported brake were added. The traced shape, moving parts, sights and handling are unchanged (design §4.16).
   2026-12-14 (owner: the menu close-up made the face goofy; the first balaclava was "way too big and round"; cover "the weird shit on the neck, not the actual face", "a gray or military wool texture"): the menu operative wears a fitted open-face balaclava in grey rib-knit wool, built over his own bare head; neck, ears, jaw and hair covered, eyes to chin showing (design §3.4a). The close-up then took back the warm red tone of the wide menu before it (owner, same day).
   2026-12-22 (owner: "way more blood splatters and spurts since the game currently looks pretty tame even in maximum gore"): several gouts a wound, wounds that spurt, longer death sprays, bigger pools, at Maximum only and without touching damage. Blood and bodies now get the map's light on Chinatown and in the hotel, where they had been rendering black (design §5.5, "Splatter and spurts"). The same day (owner): the XS-4 Switchback became an active you install, and a piloted HK-09 fires without a charge.
   2026-12-22 (owner: "Fix guns clipping into walls permanently"): everything under the player's camera is drawn in front of the world (`FirstPersonDepth`, design §5.7e). A new shader used on held things needs `first_person.gdshaderinc`; `test_first_person_depth.gd` fails without it.
   2026-12-22 (owner: "do the full pass now, I want a lot of Cantonese phrases for authenticity but we will have subtitles for when they are used"): **ElevenLabs voices** for everyone (design §8.13): 20 enemy voices and the Handler, 1,654 takes. About two in three lines are Cantonese; the subtitle is English, in italics when it translates. Every man has his own pain, screams, burning, choking and last words. The script is `raw_assets/audio/voice_script.py`; changing it costs credits (ask first). The Kokoro voices are out of the game.
   2026-12-22 (owner: "a new hunter killer robot, the heavy destroyer, which rarely [spawns] ... a cyberpunk warhammer and a shoulder mounted auto cannon ... tune all NPC hunter [killers] to do slightly less damage while keeping player hijacked ones the same"): the **HK-12 heavy destroyer** (design §8.8k; `src/ai/hk12/`, tuning `data/enemies/hk12.tres`), about one machine in six in Sandbox, Survival from wave 13, third in the Range's Hunter-Killer drill. Hostile machines hit 15% softer (`npc_damage`); hijacked ones are unchanged.
   2026-12-23 (owner: finish the whole polish plan, and a performance pass for the Moto G "while not changing or reducing the polish or fidelity"): **the plan is built**; its status table says what is left ([`docs/polish-plan.md`](docs/polish-plan.md), [`docs/performance-pass.md`](docs/performance-pass.md)). To know when working here: the `Shaders` autoload runs first and makes every shader (`data/shaders/made.tres`); after adding a material or shader run `godot --headless -s tools/shaders/files.gd` and mind CI's "Shaders the APK doesn't have yet". A level's `build.py` and `bake.py` need `scipy fonttools brotli embreex` in `/opt/bpy-venv`. After rebuilding a gun's arms run `raw_assets/characters/fp_arms/share_skin.py`. New screens follow [`docs/ui-rules.md`](docs/ui-rules.md).
   2026-12-23 (owner: "Find a weapon that fits into a thematically relevant archetype that hasn't been added ... go all out and find something that truly adds to the game"): the **Type 1-1 flamethrower** (design §4.18; `FuelFire`, `FuelData`, `FuelHose`, `FuelFx`), Claude's choice, traced from a photo of the Japanese army's own. RT pours burning fuel that arcs, skids along walls, sticks to men and pools on the ground; men walk round it, you can't walk through it either. D-pad up shuts the igniter: soak first, light it later with LT or anything that burns. On the wheel's Special wedge, Survival from wave 5.
   2026-12-23 (owner: "an extremely powerful and badass futuristic tactical bow ... basically like a staff almost, and then ... it kind of hisses and like folds out of itself ... pins enemies to walls ... arrows to get stuck in people and wound them"; "the vibe is black not olive"): the **WB-4 Ironstave** (design §4.19; `src/weapons/bow/`), the last weapon for the sandbox. A hand-held ballista: rigid limbs on torsion drums, folding into a staff. Hold RT to draw, tap for a snap shot. Arrows are simulated bodies that go through, stick, wound, carry men onto walls and nail them there, dead or alive, and frighten whoever sees it. X is the Call, Claude's answer to "why would someone use it over any of the guns": every arrow tears itself out and flies back through whoever is in the way. Four heads on D-pad up (razor, armour-piercing, explosive, winch). On the wheel's Special wedge, Survival from wave 4.
   2026-12-24 (owner: "a cranked tactical variant of the scar uh ... space white and tungsten ... you select it by holding the up button on the dpad"; then, of the first model, "it looks like a toy gun ... a rugged, grimy, but professional killing machine"): the **SCAR-UH Hati** (design §4.20), the Fenrir's second build on the same slot and magazine. Ultra-short, suppressed, foregrip, a holographic sight whose ring counts the magazine; same damage, 382 rpm, 0.105 s to the sights, you run faster than with empty hands, and it kicks much harder. The finish is a new pipeline (scans of worn metal, `fieldwear.py`) meant for the other guns too.
   2026-12-24 (owner: "an outside map, a day map, but with more navigable interiors, on a small private island ... a party island ... lose your enemies and go inside and then kick the door open as they're gathered outside ... and breach ... that'll be the map name, Deep Water"): **Deep Water** (深水), map 4 (design §7.4; `src/levels/island/`, `raw_assets/levels/island/`). Doors that move (`BreachDoor`), whole windows that hide you, a squad that loses you in a building and comes to its doors (`HouseSearch`), a trap door (`TrapHatch`). First built in a session without Blender or Godot; the same day (owner: "rebuild the models and rebake the lighting in Blender") every model was remade in Blender and the daylight baked with Cycles, on the same layout, spawns and gameplay code. The Views workflow (§10.4) dates from it. The Handler's four lines are text until the owner approves recording them.
   2026-12-24 (owner: "a deep look at both the uzi, enemy ak, and the slagger and use the graphify skill to fix them"): all three **graphized**: rebuilt part by part from photos of the real things (design §5.6c; the Slagger from plasma cutters and welders, §4.9) and given real surfaces. The Slagger's back panel has a charge meter whose needle works.
   2026-12-25 (owner: "parts of his view model clip him ... make it really hard to fight"; "minus 25% the cooldown on the missile pods and minus 85% the cooldown on the railgun shots ... almost semi-automatic ... just for the player-controlled ones"): **piloting a hunter-killer** (design §8.8j). From the seat you no longer see the machine's own body, only its gun held clear of the view (`src/ai/hk09/pilot_view.gd`, `src/ai/hk12/pilot_view.gd`; before, full speed forward was a black screen). The piloted rail gun is ready again in 0.33 s, the pods in 3.4 s, and shots go where the sight is. Machines you don't pilot, a Mk I hijack included, are unchanged.
   2026-12-25 (owner: "a tactical Mossberg 500 with like a bead in the front as the sight ... a nice iron sight ... a satisfying pump"; "a pistol grip and no buttstock"): the Bruiser's Ithaca, and the one you snatch, is a **Mossberg 500** (design §4.21; `raw_assets/weapons/mossberg500/`): black, brass bead in a winged ghost ring, no reticle while aiming, its own pump timing (`WeaponData.pump_beats`, `pump_jolt`) and real Mossberg pump sounds. Same damage and rate of fire. A police Remington 870 with a folded stock, built first the same day, looked "way too similar" to the SPAS-12.
   2026-12-25 (owner: "Graphize the saiga and make it more tactical as well"): the **Saiga-12K** rebuilt with modern kit (an M-LOK handguard and rails, a white light, a folding tube stock, a ribbed magazine, a breaching brake, the slug scope on a top-rail mount) and its own real finish, in half the triangles; handling, stats, sounds and hands unchanged (design §4.3). The light is a prop.
   2026-12-25 (owner: the Saiga "has always been missing something that makes the gun impressive irl"): **bulk**: held closer, a fatter brake, a bolt handle you see slam back and forward, hulls that tumble up through the view, a jolt and a clunk at each end of the bolt's run (design §4.3; tuning `slam_*` and `eject_at_rear` in `data/weapons/saiga12k.tres`). Damage, rate of fire and aim unchanged.
   2026-12-25 (owner: "that's the model that I want the player to be able to wield", and the Saiga for the enemies, "because I don't like that gun very much"): the **Mossberg 500** is the player's own, next to the SPAS-12 on the wheel and a Survival starter (design §4.21): 6 + 1, buck, slugs or Dragon's Breath on D-pad up (the tube is tipped out and refilled). The **Saiga-12K** is the Bruiser's, and can be snatched.
   2026-12-26 (owner: "fix the quick melee once and for all ... I never ever see the knife come out ... I want one kind of like the COD Ghost one"): **the R3 knife was missing from every APK** (an export fault, §10.4; the hit worked, the knife was never made) and is now there, with a new move: reverse grip, stabbed into his chest, held, torn out red (design §3.6). In the Clinch it goes into the side of his neck and he dies as it comes out (§5.7c). The same fault had switched off part of the sound mix (warnings lifted over the fight, §4.14b).
   2026-12-27 (owner: "overhaul the physics behind players being thrown ... in the clinch"; "I want their head to full on dent that shit"): **the throws rebuilt** (design §5.7c, §5.7f). Six throws picked by where you look and what's there (`ThrowMove`, `data/player/throws/`), one unbroken motion from the wind-up into his flight. A launched man is a living ragdoll (`Tumble`): real contacts, muscles that brace, then he gets up, reels off the wall, or is left broken for an execution. Plaster keeps the shape of his head, wood splits, tin dishes, brick only takes his blood. A man thrown or dropkicked into others knocks each one over by where he hits them, and a shut door on Deep Water bursts with him.
   2026-12-27 (owner: "make a new scope for the aug ... realistic to what ... Force Recon Marines ... actually use as far as the reticule and the scope picture ... you can't even see anything in your peripheral around it"): **a new scope for the AUG** (design §4.10; `RifleScope`, tuning `data/weapons/optics/scope_1_8x28.tres`), modelled on the Marine Corps' Squad Common Optic, a 1-8x28: its reticle, 1.5x or 4x on D-pad up, and round the glass the world unmagnified, blurred and moving, with the scope's own body soft in between.
   2026-12-27 (owner: "when you aim down sights ... make the actual like drawn on crosshair disappear so that only like the gun sight is visible"): **no crosshair at the sights**, the bow included, whose ring and pointer are gone (design §4.7). Only guns with nothing to look down keep it: the SPAS-12, two Glocks, the flamethrower (`WeaponData.reticle_when_aimed`). A new gun needs a sight that works by itself, or that flag.
   2026-12-30 (owner: "polish plan part 2 commits back except for the damn steady frames"): PR #114 came in on 2026-12-29, went out the same day (PR #134) because the game felt slow and stilted, and is back whole but for **"Steady frames"** (`FramePacer`), which is deleted: it lowered the frame cap to 30 by itself and kept it there. **The frame cap is the player's; nothing may change it on its own.**
   2026-12-31 (owner: "a melee bruiser grappler focused hunter killer ... chimpanzee, spider monkey, gorilla ... throw this thing at the player only rarely ... yeah, you need to use the RK-8"; of the first animations, "he does need a lot of weight, even with that mobility"): the **HK Mark 50 "Ravager"** (design §8.8l; `src/ai/hk50/`, tuning `data/enemies/hk50.tres`, when it comes `data/enemies/hk50_arrival.tres`), an ape with no guns that comes only when you're being buried and carry the RK-8 (LB takes it out of its own hand). Every button does something, twice: hands free or with a man in them. Ten throws, seven executions; hurled men go into brick, hang there and fall out. It never turns back on you: its head burns out. **The face is the owner's favourite: eight lenses, coiled wire below. Don't change it.**
   2026-12-31 (owner: "take a look at the implementation plan for the spin cycle laundry map ... absolutely nail that ... a rustic Chinatown laundry aesthetic, like low income, ghetto, not this like orange and teal techno ... the final capstone on our initial 1.0 release of Graft as far as maps go"): **Spin Cycle**, the last map before 1.0 (design §7.6; `src/levels/laundry/`, `raw_assets/levels/laundry/`, `raw_assets/env/laundry/`). The plan's layout, checks and numbers ([`docs/spin-cycle/`](docs/spin-cycle/README.md)) with a new look: scanned brick, limewash and rusted enamel, hand-lettered signs, washing on lines, the family's things. A boss throws a shutter up and walks in. Robots picked in Enemy selection now come on maps that have none of their own.
   2026-12-31 (owner: "leveraging the underlying design ... and process that make the hk 50 the best design in the game ... without copying its specific design in any way ... one central theme"; of the first try, "TERRIBLE ... so much better and more menacing"): **the other three hunter-killers redesigned** (design §8.8h, §8.8i, §8.8k), gameplay untouched. HK-09, an executioner: hood, torn half-cape, black steel with ground edges, one red eye. HK-09F, a gunship with its own body now (`hk09f.tscn`). HK-12, a main battle tank standing up, 2,600 HP (was 1,900). Shared generators and what was learned: `raw_assets/characters/hunter_killer_shop/README.md`. **No rounded tin-man tubes, no mid-grey paint, no even rows of rivets.**
   2027-01-01 (owner: "I need to be able to move and change directions faster ... [the rail cannon is] so hard to aim ... a crisp punch ... that can send enemies flying ... the experimental [one] you outlined in your lore novel ... built into the land based normal hk arm ... a badass cqb ads ... also ... a player useable version"): the **K-40 Splinter** (design §4.22), a railgun cut short that throws 1.1 g tungsten blades at 4,200 m/s, 400 a minute: cuts that stay open, bleeding that adds up, limbs off whole, nothing burst. The player's is on the wheel's Special wedge, Survival from wave 5. The ground **HK-09** has one on its left arm (design §8.8h) and, piloted, is a different machine (§8.8j): 9.2 m/s, RT shards, LT sights, R3 punch, A quick step, RB saw, B stomp. It's `Executioner` on `HunterKiller` (`src/ai/hk09/executioner*.gd`, `data/enemies/hk09.tres`, `hk09_drive.tres`); the HK-09F is plain `HunterKiller` with `hk09f_body.tres` and keeps the rail cannon. Hostile machines move as before. The cloud's software Vulkan crashes on a man with a hole through him (old shaders too): take those pictures with OpenGL.
   2027-01-01 (owner: "use the graphify skill on the new k40 splinter"): the player's **Splinter graphized** (design §4.22): same layout, handling and hands; the toy parts replaced with real ones (core laminations, capacitors, a bus bar, a heat sink) and a real finish. The HK-09's arm gun is still the first version.
   2027-01-02 (owner: "adding some speed, dynamism, tracking ... to the hammer ... make the devastation the playable heavy can rend match its badass design"): **the HK-12's hammer, piloted** (design §8.8k; `HammerBlow`, `HammerContact` in `src/ai/hk12/`, tuning the *Piloted hammer* groups in `data/enemies/hk12.tres`). Mk II and III only; a hostile or Mk I heavy is unchanged. It steps up to 2 m into the blow (a sweep from 4.45 m, a slam from 4.1), turns the hull with the one man it was pressed for, never the sight, and commits at 70%. A sweep throws men along its arc into whatever is there; a slam drives the one under it down, breaks the floor and throws the rest up. Floors take marks now, and a map says where it has carpet (`SurfaceLibrary.laid`).
   2027-01-02 (owner): **the RK-8's marks** (design §8.8j): Mk I turns a hunter-killer to your side for 30 s, Mk II lets you drive it for 45 s, Mk III until it goes down or you let it go (`duration = inf`, `HunterKiller.untimed()`). EMP and a cleared wave still end it.
   Next: more triad types and bosses (the Straw Sandal next), theme waves (design §8.8), then tuning from the owner's runs.
   Done when a run has a difficulty curve the owner wants to replay and builds that play differently.

What comes after the prototype gets decided then.

---

## 13. Open questions

- Title.
- Does the controller hold the phone? That decides whether gyro aiming is worth building.
- ~~How far gore goes at the maximum setting.~~ Owner, 2026-11-11: Soldier of Fortune style: decapitation, dismemberment and gibbing, driven by ballistic impact and hit location (design §5.5).
- Real gun names (Five-seveN, MG42, SPAS-12) are fine in a prototype. Selling the game with them might need licenses, so decide before any release.
- The bolter (design §4.15) is Games Workshop's bolt rifle, name and look: it comes out, is redesigned and renamed (owner, 2026-12-05: "we probably will have to change the name"), or is licensed before any release. Its reference pictures are kept out of the repository.
- The AUG's scope (design §4.10) copies the shape and the reticle of a real product, without its name: the same question as the gun names before any release.
- Budget for Meshy and ElevenLabs, if any.
- Survival: meta-progression between runs, run length (endless or a final wave), health and ammunition between waves (design §8.10).
- Public or private repo.
