# GRAFT gameplay trailer · V4

[GRAFT-Gameplay-Trailer-v4.mp4](GRAFT-Gameplay-Trailer-v4.mp4) is the finished V4 web export. It runs for 83.533 seconds at 1280 × 720, 30 fps, with 48 kHz stereo sound. Use it as a visual reference and as the audio source for a graphics refresh.

The cut has **38 Godot Movie Maker takes and 47 cues**. [cues.csv](cues.csv) maps each cue to a take and its source frames, starting at zero. Edit [production/take.gd](production/take.gd) for staging and camera moves, [timeline.py](timeline.py) for cuts and speed changes, and [picture.py](picture.py) for titles, transitions and grading. Run `python3 trailer/timeline.py` to update the cue sheet after a timing change.

## Render with the current game

Run these commands from the repository root on Linux. Use Godot 4.7.2 (`godot` on PATH), a working graphics display, FFmpeg with libx264, Python 3.10+ and the Debian font packages `fonts-urw-base35` and `fonts-dejavu-core`. The font paths are in `picture.py`.

```sh
python3 -m venv trailer/.venv
. trailer/.venv/bin/activate
python3 -m pip install -r trailer/requirements.txt
godot --headless --editor --import
python3 trailer/recapture.py --all
python3 trailer/picture.py
```

Open **`trailer/build/GRAFT.mp4`**. The encode uses fresh video and copies the V4 audio stream without recompression. The original export stays untouched. All generated files live in the ignored `trailer/build/` directory. The raw AVIs and large master are excluded from Git. To re-edit original footage from the V4 edit kit, place the named AVIs in `trailer/build/takes/` and run the picture step directly.

## Iterate on selected takes

```sh
python3 trailer/recapture.py --list
python3 trailer/recapture.py --simulate takeover breach-5
python3 trailer/recapture.py --replace takeover takeover-3 breach-5 breach-8 breach-6
python3 trailer/picture.py --stills
python3 trailer/cover.py
```

- Use `--simulate` to run the staging headlessly. It writes logs only. Review the AVIs for camera framing, contacts and timing after recording.
- Existing recordings are kept by default, so an interrupted capture can resume with `--all`. Use **`--all --replace`** for a complete refresh after changing graphics. Check logs in `trailer/build/` for shot, hit and animation events.
- Capture inherits the checkout's renderer, quality settings and autoloads. Pass `--renderer gl_compatibility` to use the V4 renderer. Reimport after updating game assets. The recording project links those imports, relaxes typing diagnostics for the staging script and uses an isolated settings profile.
- The stills pass requires all takes. Review frames are written to `build/stills/`. The cover uses `optic.avi` and writes `build/GRAFT-Cover.jpg`.

## Optional audio remix

For picture-only changes keep the V4 audio. To change timing or rebuild effects, supply a local copy of the original recording, Yeah Yeah Yeahs, *Heads Will Roll (A-Trak Remix Radio Edit)*. The standalone track is excluded from Git. Confirm music clearance before distribution.

```sh
python3 trailer/sound.py /path/to/track.mp3
python3 trailer/picture.py --remix
```

The mixer uses the captured game audio and `assets/audio/sfx/`. It writes `music.wav`, `effects.wav` and the limited stereo `master.wav` under `trailer/build/`. The two stems start at frame zero. Review the music splice and beat offsets in `sound.py` when changing the duration.

## Original performance

The V4 capture used game revision `5b338cc1` and retained nine inserts from `397c148b` (`skyline`, `dog`, `wall`, `spray-2`, `spin-2`, `hk`, `ambush`, `optic` and `boss`). The launcher uses the game in the current checkout. Physics, AI and graphics changes can shift individual actions.

The staging script directs movement, aim and lighting, enables invulnerability, hides the standard HUD, keeps the pilot optics and stages some abilities directly. The thermal dive camera hides its own robot to avoid clipping. The game drives movement, combat, impact effects and animation.

## Timing notes

- The first downbeat falls at 0.368 s. The soundtrack runs at 132 BPM. The only splice removes 16 beats at beat 15. The title appears only on the end card.
- 00:02.20 — Street to first person. The opening run uses the new suit. Black armor, red arm plates, red lights, and a red visor are painted with the game’s own loadout channels in `paint_suit()`. The saved game profile is untouched.
- 00:04.90 — RX-9. The close-ups intercut separate attacks under overclock. The glass shot follows exit spray onto the shopfront. The shotgun blast is a second angle on the street.
- The hotel shield banks at source frames 42 and 53, then strikes at 59 and 68. The rooftop throw targets two airborne Kites. The clinch grenade follows the grab, pin and kick.
- The straight NT-5 throw leads into the waterfront combo. In combo-25 the blade is armed during the grab. Overclock activates at 49, the arm releases at 59 and the horizontal swipe severs at 69.
- 00:33.33 — Jet trooper landing. The trooper follows the ruptured jet pack. The cut at source frame 40 in landing-2 shows the player opening fire on the trooper from over the shoulder.
- 00:36.73 — SCAR-UH. A swing from behind the player to the muzzle shows the moving action. The time window slows at source frame 43.
- 00:41.27 — The Hunter Killers advance. The approach, brace, vents and optical close-up use a continuous in-game performance.
- 00:53.10 — The saw struggle. The tenth counter at source frame 77 throws the hunter back. The RK-8 is activated at 101. The operator presses the device, then the side camera follows the actual nanite transfer into the chassis. The handoff ends in the pilot’s scanner.
- 00:58.10 — The first ground shot uses the native thermal view. Both discharges use the updated HK-09 rail sound, with music dips on beats 130 and 134. The second is a matched pair. The external view from breach-8 cuts to the thermal view in breach-6 during the same recoil. Neither target damage nor the projectile is composited. Both railgun encounters use in-engine slow motion to hold the actual tracer on screen.
- 01:02.20 — The separate aerial encounter uses HK-09F salvo and dive controls. Impact is frame 71 of plunge-4. The ground and air takes are staged with the level-three link already established.
- 01:10.37 — The MW-7 severs on source frame 40 of wire, which maps to frame 2111 on “head”. The SPAS-12 follow-up in kick comes after the launch.
