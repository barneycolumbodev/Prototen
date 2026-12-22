"""Record the V4 edit's takes with the game in this checkout (Linux)."""
import argparse
import os
import shutil
import subprocess
import sys

from timeline import BUILD, FPS, HERE, TAKES, check_take, cuts

GAME = HERE.parent
NAMES = list(dict.fromkeys(c.src for c in cuts if c.src))


def prepare(work):
    # Import in the real checkout so there's only one set of game resources.
    if not (GAME / ".godot/global_script_class_cache.cfg").is_file():
        raise SystemExit("Run godot --headless --editor --import in the repository root first.")
    work.mkdir(parents=True, exist_ok=True)
    for name in [".godot", "addons", "assets", "data", "src", "icon.svg", "icon.svg.import"]:
        link = work / name
        if not link.is_symlink() and not link.exists():
            link.symlink_to(GAME / name)
        if link.resolve() != (GAME / name).resolve():
            raise SystemExit(f"Check the existing path {link}")
    for name in ["take.gd", "take.tscn"]:
        shutil.copyfile(HERE / "production" / name, work / name)

    # The staging script uses dynamic actors. Relax strict typing only in this
    # disposable project and inherit the checkout's autoloads and graphics.
    config = (GAME / "project.godot").read_text().splitlines()
    config = [line for line in config if not line.startswith("gdscript/warnings/")]
    if "[editor]" not in config:
        config.extend(["", "[editor]"])
    config.insert(config.index("[editor]") + 1, "movie_writer/mjpeg_quality=0.97")
    (work / "project.godot").write_text("\n".join(config) + "\n")


def capture(name, args):
    dst = TAKES / (name + ".avi")
    if dst.exists() and not args.replace and not args.simulate:
        print(f"Keeping {dst.name} (pass --replace to retake)", flush=True)
        return
    # Keep the last good take if Godot fails or the recording is interrupted.
    work = BUILD / "production"
    home = BUILD / "home"
    home.mkdir(exist_ok=True)
    env = {**os.environ, "HOME": str(home)}
    for key, directory in [("DATA", "data"), ("CACHE", "cache"), ("CONFIG", "config")]:
        env[f"XDG_{key}_HOME"] = str(home / directory)
    log = BUILD / (name + (".simulation.log" if args.simulate else ".log"))
    temp = BUILD / (name + ".partial.avi")
    cmd = ["godot", "--audio-driver", "Dummy", "--disable-vsync", "--fixed-fps", str(FPS),
           "--quit-after", "240"]
    if args.simulate:
        cmd.append("--headless")
    else:
        temp.unlink(missing_ok=True)
        cmd.extend(["--write-movie", str(temp)])
    if args.renderer:
        cmd.extend(["--rendering-method", args.renderer])
    cmd.extend(["res://take.tscn", "--", "--nospawn", "--god", name])
    print("Simulating" if args.simulate else "Recording", name, flush=True)
    with log.open("wb") as stream:
        result = subprocess.run(cmd, cwd=work, env=env, stdout=stream, stderr=subprocess.STDOUT)
    report = log.read_text(errors="replace")
    if result.returncode or "SCRIPT ERROR" in report or "Failed to load" in report:
        raise SystemExit(f"Godot failed on {name}. See {log}")
    if "ERROR:" in report:
        print(f"Godot reported engine diagnostics. Review {log}", file=sys.stderr)
    if not args.simulate:
        check_take(name, temp)
        temp.replace(dst)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("takes", nargs="*", help="take names in cues.csv")
    parser.add_argument("--all", action="store_true", help="capture in edit order, skipping existing takes")
    parser.add_argument("--list", action="store_true", help="list the required takes")
    parser.add_argument("--replace", action="store_true", help="replace existing takes on success")
    parser.add_argument("--simulate", action="store_true", help="exercise staging headlessly without video")
    parser.add_argument("--renderer", choices=["gl_compatibility", "mobile", "forward_plus"],
                        help="override the game renderer (V4 used gl_compatibility)")
    args = parser.parse_args()
    if args.list:
        print("\n".join(NAMES))
        return
    if args.all == bool(args.takes) or not set(args.takes) <= set(NAMES):
        parser.error("Use --all or one or more take names from --list.")
    prepare(BUILD / "production")
    TAKES.mkdir(exist_ok=True)
    for name in NAMES if args.all else args.takes:
        capture(name, args)


if __name__ == "__main__":
    main()
