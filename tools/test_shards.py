#!/usr/bin/env python3
"""Split the GUT test files into evenly timed groups (docs/polish-plan.md, A1).

  tools/test_shards.py 2/4        prints group 2 of 4 as GUT's -gtest argument
  tools/test_shards.py --learn a.xml b.xml   updates tests/timings.json from JUnit reports

Files without a recorded time count as 5 s.
"""
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TIMINGS = ROOT / "tools" / "test_timings.json"


def files() -> list[str]:
    return sorted(str(p.relative_to(ROOT)) for p in (ROOT / "tests").rglob("test_*.gd"))


def groups(count: int) -> list[list[str]]:
    known = json.loads(TIMINGS.read_text()) if TIMINGS.exists() else {}
    out: list[list[str]] = [[] for _ in range(count)]
    load = [0.0] * count
    for f in sorted(files(), key=lambda f: (-known.get(f, 5.0), f)):
        i = load.index(min(load))
        out[i].append(f)
        load[i] += known.get(f, 5.0)
    return out


def learn(reports: list[str]) -> None:
    known = json.loads(TIMINGS.read_text()) if TIMINGS.exists() else {}
    for report in reports:
        for suite in ET.parse(report).getroot().iter("testsuite"):
            name = suite.get("name", "").removeprefix("res://")
            seconds = sum(float(c.get("time", 0)) for c in suite.iter("testcase"))
            if name:
                known[name] = round(seconds, 1)
    present = set(files())
    TIMINGS.write_text(json.dumps({k: known[k] for k in sorted(known) if k in present}, indent=1) + "\n")


if __name__ == "__main__":
    if sys.argv[1] == "--learn":
        learn(sys.argv[2:])
    else:
        index, count = map(int, sys.argv[1].split("/"))
        print("-gtest=" + ",".join("res://" + f for f in groups(count)[index - 1]))
