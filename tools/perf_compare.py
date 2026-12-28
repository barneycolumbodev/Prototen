#!/usr/bin/env python3
"""Compare two Linux release builds in paired, headless runs of the docks probe.

    python3 tools/perf_compare.py before/game.x86_64 after/game.x86_64 results

Each executable needs its own matching .pck beside it. Use a fresh output
directory. Each side gets two logical CPUs and private user data. The sides
trade CPUs every pair. A full swap measures each build on both CPU groups.
This measures CPU work and scheduling on this host.
Use Pause → Benchmark on the phone for graphics, frame pacing and heat.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
from statistics import geometric_mean, median
import subprocess


def measure(executable, folder, cpus, seconds, calm):
    folder.mkdir()
    env = dict(os.environ, GRAFT_FIXED_FPS="60")
    for key in ("DATA", "CONFIG", "CACHE"):
        env[f"XDG_{key}_HOME"] = str(folder / key.lower())
    command = [
        "taskset", "-c", cpus, str(executable), "--headless", "--audio-driver",
        "Dummy", "--fixed-fps", "60", "--", f"--perf={seconds}",
    ]
    if calm:
        command.append("--perf-calm")
    path = folder / "probe.log"
    # Godot can flush a buffered JSON line after printing a shutdown
    # warning. Keep stderr separate until stdout is complete.
    with path.open("wb") as log:
        result = subprocess.run(command, cwd=executable.parent, env=env, stdout=log,
                                stderr=subprocess.PIPE, timeout=max(900, seconds * 6))
        if result.stderr:
            log.write(b"\n" + result.stderr)
    text = path.read_text(errors="replace")
    rows = [line[6:] for line in text.splitlines() if line.startswith("perf: {")]
    if result.returncode or "ERROR:" in text or len(rows) != 1:
        raise RuntimeError(f"Invalid run. Inspect {path}")
    data = json.loads(rows[0])
    if data["frames"] < seconds * 59 or data["main_thread_cpu_ms"] <= 0:
        raise RuntimeError(f"Missing samples or CPU timing. Inspect {path}")
    return {
        "cpu": data["main_thread_cpu_ms"],
        **{key: data["frame_ms"][key] for key in ("avg", "p50", "p95", "worst1%")},
        "frames": data["frames"],
        "nodes": data["nodes"],
        "enemies": data["peak"].get("enemies", 0),
        "ragdolls": data["peak"].get("ragdolls_active", 0),
        **{key: data[key] for key in ("gibs", "drops", "stains")},
    }


def summarize(pairs):
    summary = {}
    for key in pairs[0]["before"]:
        values = [(p["before"][key], p["after"][key]) for p in pairs]
        old, new = (median(side) for side in zip(*values))
        reductions = [100 * (a - b) / a for a, b in values if a > 0]
        summary[key] = {
            "before": old, "after": new, "pairs": len(values),
            "paired_median_pct": median(reductions) if reductions else None,
            "fewer": sum(b < a for a, b in values),
        }
        if key not in ("cpu", "avg", "p50", "p95", "worst1%"):
            continue
        # Comparing only runs on different cores can credit a faster CPU
        # group to the build on it. Cancel a fixed speed difference by
        # combining the time ratios from both halves of each swap.
        ratios = [b / a for a, b in values]
        swaps = [geometric_mean(ratios[i:i+2]) for i in range(0, len(ratios), 2)]
        summary[key].update(
            balanced_pct=100 * (1 - geometric_mean(swaps)),
            swap_pct=[100 * (1 - r) for r in swaps],
        )
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--seconds", type=int, default=35)
    parser.add_argument("--pairs", type=int, default=8)
    parser.add_argument("--calm", action="store_true", help="steady group without the M14 bot")
    args = parser.parse_args()
    if args.pairs < 2 or args.pairs % 2 or args.seconds < 1:
        parser.error("use a positive even number of pairs and positive duration")
    if not hasattr(os, "sched_getaffinity") or len(os.sched_getaffinity(0)) < 4:
        parser.error("requires Linux and four available logical CPUs")
    cpus = sorted(os.sched_getaffinity(0))[-4:]
    groups = [f"{cpus[0]},{cpus[1]}", f"{cpus[2]},{cpus[3]}"]
    builds = {"before": args.before.resolve(), "after": args.after.resolve()}
    for path in builds.values():
        if not path.is_file() or not os.access(path, os.X_OK):
            parser.error(f"missing or non-executable build at {path}")
    out = args.out.resolve()
    if out.exists() and (not out.is_dir() or any(out.iterdir())):
        parser.error(f"choose an empty directory for results, {out} is in use")
    out.mkdir(parents=True, exist_ok=True)
    pairs = []
    with ThreadPoolExecutor(max_workers=2) as pool:
        for index in range(args.pairs):
            folder = out / f"pair-{index + 1:02d}"
            folder.mkdir()
            jobs = {side: pool.submit(measure, exe, folder / side, group, args.seconds, args.calm)
                    for (side, exe), group in zip(builds.items(), groups)}
            pair = {side: job.result() for side, job in jobs.items()}
            pair.update(id=index + 1, cores=groups, calm=args.calm, seconds=args.seconds)
            pairs.append(pair)
            (out / "pairs.json").write_text(json.dumps(pairs, indent=2) + "\n")
            print(f"Pair {index + 1}/{args.pairs}  CPU ms  {pair['before']['cpu']} → {pair['after']['cpu']}", flush=True)
            groups = groups[::-1]
    stats = summarize(pairs)
    (out / "summary.json").write_text(json.dumps(stats, indent=2) + "\n")
    print("Medians in ms per frame. Positive percentages mean less time after balancing CPU groups.")
    for key in ("cpu", "avg", "p50", "p95", "worst1%"):
        r = stats[key]
        print(f"{key:8} {r['before']:7.3f} → {r['after']:7.3f}   "
              f"{r['balanced_pct']:+6.2f}%   lower in "
              f"{sum(v > 0 for v in r['swap_pct'])}/{len(r['swap_pct'])} swaps")


if __name__ == "__main__":
    main()
