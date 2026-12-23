#!/usr/bin/env python3
"""Sort the function costs a `-d ... --perf-profile` run printed.

usage: tools/perf_functions.py <log> [rows] [--calls]
Times are milliseconds per frame, over the frames the run measured. --calls
sorts by the cost of one call instead: what makes a single frame slow.
"""
import json
import re
import sys

log = open(sys.argv[1], errors="replace").read()
by_call = "--calls" in sys.argv
rows = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2].isdigit() else 45
frames = max(json.loads(re.search(r"^perf: (\{.*\})", log, re.M)[1])["frames"], 1)
block = log[log.rindex("ACCUMULATED: total"):] if "ACCUMULATED: total: 0.0\n" not in log else ""
if not block:
    parts = re.split(r"^ACCUMULATED: ", log, flags=re.M)[1:]
    block = max(parts, key=len, default="")
out = []
for m in re.finditer(r"^\d+:(.+)\n\s*total: ([\d.e-]+)/\d+ %\s*self: ([\d.e-]+)/\d+ % tcalls: (\d+)", block, re.M):
    out.append((float(m[3]), float(m[2]), int(m[4]), m[1]))
out.sort(reverse=True)
print("%d frames, scripts %.3f ms a frame" % (frames, sum(o[0] for o in out) * 1000 / frames))
if by_call:
    out.sort(key=lambda o: o[1] / max(o[2], 1), reverse=True)
    for own, total, calls, name in out[:rows]:
        print("%7.2f ms a call, %7.2f of it own, %5d calls  %s" % (total * 1000 / max(calls, 1), own * 1000 / max(calls, 1), calls, name.replace("res://", "")))
    sys.exit()
for own, total, calls, name in out[:rows]:
    print("%7.3f own %7.3f total %7.2f calls  %s" % (own * 1000 / frames, total * 1000 / frames, calls / frames, name.replace("res://", "")))
