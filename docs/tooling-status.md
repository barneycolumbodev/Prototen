# Tooling status

Checked 2026-11-01 in the first cloud session (CLAUDE.md §1 step 5, §10.4). Update this file when something changes.

| Tool | Status | Evidence / notes |
|---|---|---|
| Godot 4.7.2 (headless) | ✅ Works | `godot --version` → `4.7.2.stable.official.ed1daf0bf`. The environment setup script was not configured for this session, so Godot came from the same GitHub URL the script uses; `session_start.sh` now does this as a fallback. |
| `tools/check.sh` (import, script validation, GUT 9.7.1) | ✅ Works | 4/4 tests pass. Negative test: an untyped script makes it fail. Note: GUT exits 0 when a test file fails to parse, so `check.sh` also scans the log. |
| `tools/screenshot.sh`, Mobile renderer | ✅ Works | Xvfb + Mesa lavapipe (software Vulkan). Smoke scene captured from a fixed camera in a few seconds. |
| `tools/screenshot.sh`, Compatibility renderer | ✅ Works | Same scene through OpenGL (llvmpipe). |
| `godot --doctool` | ✅ Works | Dumped 810 class files for 4.7.2. |
| Blender binary 5.2.3 | ❌ Blocked | `download.blender.org` is not in this environment's network allowlist (proxy refuses the connection). |
| Blender via `bpy` 5.2.3 from PyPI | ✅ Works (fallback) | `tools/blender.sh raw_assets/_smoke/test_render.py out.png`: Cycles CPU render of a bevelled cube in ~2 s, glTF export OK. Setup script and SessionStart hook install it when the binary is missing. Limits: no Blender UI (none needed); MPFB still needs `extensions.blender.org` (untested). |
| Godot Agent Loop MCP (`@beremaran/godot-agent-loop@2`) | ❌ Not found | npm returns 404 for the package; the GitHub repo is not reachable from this session. `.mcp.json` keeps the entry from §10.2, but the server cannot start. Screenshots use `tools/screenshot.sh` meanwhile; scripted-input scenarios can be done as GUT scene tests. |
| GitHub Actions CI | ✅ Works | Builds an APK for every pull request, every push to any branch and on manual dispatch (2026-11-12; see CLAUDE.md §11). Before that it only ran on pushes to `main`: the fix was written in three sessions (`7a3d50a`, `b87065f`, `e743636`) but none of those branches was merged, so new sessions kept starting from the old workflow and repeating "main only". Run #1 on `main` (2026-11-01, ~90 s): 21 scripts validated, 32/32 GUT tests, signed arm64 debug APK (28 MB) published to the `dev-latest` release. Signed with the fixed debug key in `tools/android/graft-debug.keystore` until the keystore secrets are set (until 2026-11-07 a new throwaway key per run, which made Android reject every update as "package appears to be invalid"). 2026-11-11: the APK had grown to 390 MB, mostly because Godot stores `.ctex` textures uncompressed, and two downloads of it failed on the phone with "There was a problem parsing the package" (the file on GitHub checked out as valid). CI now deflates them with `tools/android/shrink_apk.py`, re-aligns and re-signs with the same key, runs `apksigner verify` and `aapt2 dump badging`, and writes the exact byte size into the release notes. |
| Android SDK in the session | ❌ Blocked | `dl.google.com` is not reachable. Not needed: Android exports run in CI (§10.1). |
| SessionStart hook | ✅ Works | `tools/session_start.sh` prints versions and setup errors when `CLAUDE_CODE_REMOTE=true`, silent otherwise. |
| `.claude/settings.json` permission allowlist | ⚠️ Not added | The session's safety check refused a settings file that pre-approves commands for Claude. Only the SessionStart hook is configured. The owner can add an allowlist if prompts get in the way. |
| On-phone debug overlay | ✅ Built (cloud-verified) | FPS, frame/GPU/CPU time, draw calls, primitives, memory, VRAM, enemy/ragdoll/decal counts, controller name, benchmark results. Needs a phone run. |
| Benchmark + renderer switch | ✅ Built (cloud-verified) | Pause menu → Benchmark: the same 90 s fight on each map (`BenchFight`, 2026-12-22), or `-- --bench-fight=<s>` on one map's scene. The old camera sweep: `-- --bench=<s>`. Renderer switch writes `user://settings_override.cfg`; after a restart the game ran on Compatibility/OpenGL. Lavapipe frame times are meaningless; phone numbers decide. |
| Bug-report button, input recording | ⏳ Later | Not started; planned after M0. |

## Session 2 notes (2026-11-01)

- This session had no setup script again: Godot came from the SessionStart fallback; `mesa-vulkan-drivers` had no install candidate, so `tools/screenshot.sh` fell back to the Compatibility renderer (OpenGL/llvmpipe) for all M1a screenshots. Looks are comparable; Mobile-renderer frame times still need the phone.
- `pip install bpy` failed (pypi.org didn't resolve from the background install). Not needed for M1a: the pistol's moving parts were split from the existing glTF with `split_parts.py` (plain Python).

## Session 3 notes (2026-11-01)

- `bpy` 5.2.3 installed fine this session (`/opt/bpy-venv`), so the MG42 and its arms were modelled and baked with Cycles on the CPU (MG42: 4K maps, ~20 min per bake on 4 cores).
- `scipy` wasn't installed for the system Python; `pip install scipy` worked (needed by `raw_assets/audio/*.py`).
- The Godot Agent Loop MCP server failed to connect again (package still missing); screenshots use `tools/screenshot.sh` with the new `--demo=hip|ads|burst` and `--weapon=<index>` capture args.

## Session 5 notes (2026-11-04, M1b/M1c)

- No setup script again: Godot from the SessionStart fallback. No Vulkan driver in the container (`VK_KHR_surface` missing), so screenshots use the Compatibility renderer.
- `bpy` 5.2.3 worked; Pillow had to be installed into `/opt/bpy-venv` for preview sheets, and scipy into the system Python for the sound scripts (`pip install pillow` / `pip install scipy`).
- `extensions.blender.org`, `static.makehumancommunity.org`, `quaternius.com`, Poly Haven and ambientCG are still blocked, so the triad enemy is fully procedural (no MPFB, no Quaternius animations).
- The Godot Agent Loop MCP server still fails to connect. Gameplay was checked with GUT scene tests, headless debug runs and `tools/screenshot.sh` with `--demo=gore` / `--waves --god`.

## Session 6 notes (2026-11-04, Chinatown docks map)

- Fonts: GitHub raw downloads are blocked for repos outside this session, but npm works: Noto Serif/Sans TC came from `@fontsource/*` packages (OFL).
- Blender's compositor (OIDN denoise) needs a GPU/EGL context in background mode and hangs; the lightmap is smoothed with a coverage-aware blur instead (`bake.py`).
- Pillow's WebP encoder drops colour under alpha = 0 unless `exact=True` (the albedo array keeps its emission mask in alpha).
- The glTF exporter flips V on every UV set, including the custom data channel: `envkit` writes `1 - wet` so the shader reads `wet`.
- Final lightmap bake: 4096², 128 samples, 412 lights, about 11 minutes on 4 CPU cores. Re-exporting with `--nobake` reuses the lightmap (the unwrap is deterministic; checked).
- Screenshots are still Compatibility/llvmpipe only (no Vulkan in the container), so the Mobile renderer's reflection probes (wet-street reflections) are unverified until the phone.

## 2026-11-10: this session's container

- The setup script had not run in this session's container: no Blender (binary or `bpy` module), no `mesa-vulkan-drivers`, no scipy. Installed by hand: `/opt/bpy-venv/bin/pip install bpy==5.2.3 numpy` (about a minute), `apt-get update && apt-get install -y mesa-vulkan-drivers libvulkan1`, `pip install scipy`. If a session starts with "Blender: bpy module (no binary)" but `tools/blender.sh` fails on `import bpy`, do the same.
- With `mesa-vulkan-drivers` installed, `tools/screenshot.sh` renders with **the Mobile renderer on lavapipe** (the overlay says `mobile/vulkan llvmpipe`), about 4 fps. Without it Godot silently falls back to Compatibility. Features that only exist in Mobile (per-instance effects, the paint shader's arrays) should be checked this way.
- `rm -rf` on a path built from shell variables is refused by the harness; scratch directories are created per run instead (`mkdir -p`), never cleaned from scripts.

## 2026-11-12: performance tooling

- `src/core/debug/perf_probe.gd` (`-- --perf=<s>` on Chinatown) measures CPU cost per frame headless; see the perf-budget skill. Headless Godot sleeps 6.9 ms every frame (it can't draw), so frame times there mean nothing unless the probe zeroes `OS.low_processor_usage_mode_sleep_usec`, which it does.
- `--no-lod` on Chinatown draws every mesh at full detail (capture A/B for LODs).
- The Map cost test runs in the cloud with `-- --sweep` under xvfb + lavapipe: its GPU times are meaningless there, its triangle and draw counts are exact.

## What the owner can fix in the environment settings (claude.ai/code)

1. **Network access → Custom**, keep the defaults, add the hosts in CLAUDE.md §10.1 (at least `download.blender.org`, `extensions.blender.org`, `api.polyhaven.com`, `dl.polyhaven.org`, `ambientcg.com`).
2. **Setup script**: paste `tools/setup_env.sh`.
3. **Repository secrets** (GitHub → Settings → Secrets → Actions) for a stable APK signature: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEYSTORE_ALIAS`. Without them CI signs with the committed debug key `tools/android/graft-debug.keystore` (alias and password `graftdebug`), so builds install over each other. Setting the secrets changes the signature once: uninstall the old APK that one time. The committed key is for debug builds only, never a release.

## 2026-11-11

- After a container restart, `/opt/bpy-venv` existed without `bpy` (the setup script's fallback install had failed silently), and `mesa-vulkan-drivers` was missing (screenshots fell back to the Compatibility renderer). Fixed in the session with `/opt/bpy-venv/bin/pip install bpy==5.2.3 pillow numpy` and `apt-get install -y mesa-vulkan-drivers`. The triad generator's preview sheets need Pillow; `tools/setup_env.sh` now installs it with the bpy fallback.
- Headless GUT has a 0×0 window and stretches the root viewport, so synthetic mouse events must go through `Viewport.push_input` in window coordinates (`get_final_transform() * canvas position`); see `tests/scene/test_loadout.gd`.
- Text-to-speech without Hugging Face (blocked here): npm mirrors work. `kokoro-q8-shards` 1.0.0 holds Kokoro-82M's `model_quantized.onnx` in six parts (sha256 `fbae9257e1e05ffc727e951ef9b9c98418e6d79f1c9b6b13bd59f5c9028a1478` after joining) and `kokoro-js` 1.2.1 ships the voice vectors (`voices/*.bin`, float32 510×256). `pip install kokoro-onnx soundfile scipy` in a venv runs them; `raw_assets/audio/build_callout_voices.py` does the fetching (`npm pack`) and caching itself.
- To check speech without listening: Whisper small (CTranslate2 int8) is on npm as `@skillninja/shortmovie-telop-model-p0..p3` (join `model.bin.part0..3`, sha256 in `model.sha256`), run with `pip install faster-whisper`. Pass audio as a 16 kHz numpy array: its `av`-based file decoding broke with the installed PyAV (`metadata_errors`).
- `mesa-vulkan-drivers` needed `apt-get update` first this time ("no installation candidate" without it).
- The triad generator at `--tex 4096` takes about 45 minutes on 4 cores (each 4096² emission bake ~3 min, plus one AO bake per garment); `--tex 1024 --ao-samples 8` takes 90 s and is enough to test changes in Godot.
- 2026-11-12 (twice, the second in the Glock remodel session): `/opt/bpy-venv` again held a broken `bpy` (no `libsycl.so.8` in `bpy/lib`, no Pillow) and the system lacked `libtbb.so.12`. Fixed in the session with `apt-get update && apt-get install -y libtbb12`, `/opt/bpy-venv/bin/pip install --force-reinstall --no-deps bpy==5.2.3` and `pip install pillow` (under a minute). The MP5 at `--tex 4096`: about 6 minutes to build and bake on 4 cores, plus ~1 minute per preview render.
- 2026-11-14 (M32A1 session): the same broken `bpy` again (`libtbb.so.12`, then `libsycl.so.8` missing) and no scipy in the system Python. Same fix: `apt-get update && apt-get install -y libtbb12`, `/opt/bpy-venv/bin/pip install --force-reinstall --no-deps bpy==5.2.3`, `/opt/bpy-venv/bin/pip install pillow numpy`, `pip install scipy`. The M32 at `--tex 2048`: about 3 minutes to build and bake, about 1 minute per preview render.
- 2026-11-15 (Hatchet Man session): the same broken `bpy` (`libtbb.so.12`); same fix. To add or change triad animation clips without the 45-minute texture build: run `raw_assets/characters/triad/build.py --fast --tex 512 --out <scratch>/triad.gltf` (under a minute) and copy only `triad.gltf` and `triad.bin` into `assets/characters/triad/`. Checked against the committed file before changing anything: positions, normals, UVs and weights came out identical; only the triangle order of a few head faces differed. Leave the textures and `triad_wardrobe.*` alone.
- 2026-11-15 (Incense Master session): the same broken `bpy` (`libtbb.so.12`) and no `mesa-vulkan-drivers`; same fix (`apt-get update && apt-get install -y libtbb12 mesa-vulkan-drivers libvulkan1`, `/opt/bpy-venv/bin/pip install --force-reinstall --no-deps bpy==5.2.3`, `pip install pillow numpy scipy`). The triad clips again went in with the animation-only rebuild (45 s). Boss captures: `-- --demo=boss` and `-- --demo=boss-intro` on the test room with `--fixed-fps 60` under xvfb (about 5 and 3 minutes on lavapipe). The test room's capture setup turns the operative after a demo's `_ready`, and a new Camera3D added to the room can become current: demos set the view and `make_current()` again when the action starts.
- The light baker of the hotel (`raw_assets/levels/_lib/lightbake.py`) needs `embreex` and `scipy` beside `bpy`: `/opt/bpy-venv/bin/pip install embreex scipy pillow`. On two threads the hotel takes 13 minutes at 4096² and 2.5 GB of memory.
- 2026-12-24 (Hati session): `mesa-vulkan-drivers` was missing again, and the first in-game pictures came out of the Compatibility renderer without a warning. The log's first lines say which it is (`Forward Mobile` or `OpenGL API`). A white object looks far brighter in Compatibility, so check before tuning colours. A demo that turns `render_loop_enabled` off in `_ready` hangs on lavapipe: let ten physics frames pass first (`hati_demo.gd`).
- 2026-12-24 (Deep Water session): neither Godot nor Blender in the session, and no package installs. Geometry, bake and export ran in numpy and C (`raw_assets/levels/island/`: `build.py` 50 s, `navcheck.py` checks that every spawn, door and room connects, `bake.py` 25 min at 4096² on 2 cores or 50 s with `--quick`, `render.py` previews any camera). The game itself was checked with the Views workflow: change `tools/views/request.sh`, push, then `git fetch origin ci-views`. CI artifacts can't be downloaded from the session (the storage host isn't on the allowlist); branches can.
- 2026-12-24 (Deep Water rebuilt in Blender): `bpy` 5.2.3 worked; `mesa-vulkan-drivers` was missing again, and without it `tools/views.sh` quietly falls back to OpenGL, whose pictures are far darker (`apt-get install -y mesa-vulkan-drivers`; the log must say "Forward Mobile"). `opencv-python-headless`, `numba` and `scipy` go into `/opt/bpy-venv`. Now: `tools/blender.sh raw_assets/levels/island/build.py` (about 75 s), then `bake.py` (14 min at 4096² on 4 cores; `--quick` for a draft), `cyc.py cam_house` renders a capture camera in Cycles in 7 s. `render.py` is gone.
