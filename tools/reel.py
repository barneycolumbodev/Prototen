#!/usr/bin/env python3
"""Cuts filmed executions into one captioned video.

Film them first (`--demo=cinema --reel --moves=...` with Godot's
`--write-movie <dir>/<name>.avi`, the log beside it as `<name>.txt`), then:
    tools/reel.py <dir> <order.txt> <out.mp4> [crf]

order.txt, one line each:
    # SECTION
    move_id | small line | big line
"""
import re
import subprocess
import sys
from pathlib import Path

FPS = 30
BOLD = "/usr/share/fonts/opentype/inter/Inter-Bold.otf"
THIN = "/usr/share/fonts/opentype/inter/Inter-Medium.otf"


def ff(args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args], check=True)


def esc(s):
    return s.replace("\\", "\\\\").replace("'", "\u2019").replace(":", "\\:").replace("%", "\\%")


def main():
    src, order, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    crf = sys.argv[4] if len(sys.argv) > 4 else "23"
    clips = {}
    for log in sorted(src.glob("*.txt")):
        for m in re.finditer(r"^reel: (\S+) (\d+) (\d+)", log.read_text(errors="replace"), re.M):
            clips[m[1]] = (log.with_suffix(".avi"), int(m[2]) + 2, int(m[3]) - 1)
    work = src / "cut"
    work.mkdir(exist_ok=True)
    parts, missing = [], []
    lines = [l.strip() for l in order.read_text().splitlines() if l.strip()]
    total = sum(1 for l in lines if not l.startswith("#"))
    n = 0
    enc = ["-c:v", "libx264", "-preset", "veryfast", "-crf", "14", "-pix_fmt", "yuv420p", "-r", str(FPS),
           "-c:a", "pcm_s16le", "-ar", "48000", "-ac", "2"]
    for i, line in enumerate(lines):
        p = work / f"{i:03d}.mkv"
        if line.startswith("#"):
            text = esc(line.lstrip("# "))
            ff(["-f", "lavfi", "-i", f"color=c=0x0b0d10:s=1280x720:r={FPS}:d=1.1", "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo", "-shortest",
                "-vf", f"drawtext=fontfile={BOLD}:text='{text}':fontsize=64:fontcolor=white:x=(w-tw)/2:y=(h-th)/2,"
                       "drawbox=x=(iw-120)/2:y=ih/2+56:w=120:h=5:color=0xd8392b:t=fill,fade=in:0:5,fade=out:28:5", *enc, str(p)])
            parts.append(p)
            continue
        n += 1
        move, small, big = [x.strip() for x in line.split("|")]
        if move not in clips:
            missing.append(move)
            continue
        avi, a, b = clips[move]
        dur = (b - a) / FPS
        vf = (f"trim=start_frame={a}:end_frame={b},setpts=PTS-STARTPTS,"
              f"drawtext=fontfile={BOLD}:text='{esc(big)}':fontsize=30:fontcolor=white:x=36:y=15:shadowcolor=black@0.8:shadowx=2:shadowy=2,"
              f"drawtext=fontfile={THIN}:text='{esc(small)}':fontsize=20:fontcolor=0xffb8a8:x=(w-tw)/2:y=21:shadowcolor=black@0.8:shadowx=2:shadowy=2,"
              f"drawtext=fontfile={THIN}:text='{n}/{total}':fontsize=22:fontcolor=white@0.7:x=w-tw-36:y=20:shadowcolor=black@0.8:shadowx=2:shadowy=2")
        af = (f"atrim=start={a / FPS:.4f}:end={b / FPS:.4f},asetpts=PTS-STARTPTS,"
              f"afade=in:d=0.03,afade=out:st={dur - 0.12:.3f}:d=0.12")
        ff(["-i", str(avi), "-vf", vf, "-af", af, *enc, str(p)])
        parts.append(p)
    listing = work / "list.txt"
    listing.write_text("".join(f"file '{p.resolve()}'\n" for p in parts))
    ff(["-f", "concat", "-safe", "0", "-i", str(listing), "-c:v", "libx264", "-preset", "slow", "-crf", crf, "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", str(out)])
    print(f"{out}: {len(parts)} parts, {out.stat().st_size / 1e6:.1f} MB; missing: {', '.join(missing) or 'none'}")


if __name__ == "__main__":
    main()
