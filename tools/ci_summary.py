#!/usr/bin/env python3
"""Sum up the parallel test jobs for the release notes (docs/polish-plan.md, A1).

  tools/ci_summary.py <count> <folder>

<folder> holds one folder per job ("tests-1" ...) with check.sh's logs. Prints
Markdown, failures first. Exits 1 if anything failed or a job never finished.
"""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

LIMIT = 25


def tidy(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip().replace("`", "'")[:160]


def main() -> int:
    count, folder = int(sys.argv[1]), Path(sys.argv[2])
    failures: list[str] = []
    unfinished: list[str] = []
    passed = 0
    slowest = 0.0
    for i in range(1, count + 1):
        found = sorted(folder.glob(f"tests-{i}/**/junit.xml"))
        output = "\n".join(p.read_text(errors="replace") for p in folder.glob(f"tests-{i}/**/check.out"))
        if not found:
            why = re.search(r"TIMED OUT.*", output)
            unfinished.append(f"Group {i} gave no result" + (f": {tidy(why.group())}" if why else ""))
            continue
        root = ET.parse(found[0]).getroot()
        seconds = 0.0
        bad = 0
        for suite in root.iter("testsuite"):
            name = Path(suite.get("name", "")).stem
            for case in suite.iter("testcase"):
                seconds += float(case.get("time", 0))
                fault = case.find("failure")
                if fault is None:
                    passed += 1
                    continue
                bad += 1
                said = tidy(fault.text or fault.get("message", ""))
                failures.append(f"`{name}` › {case.get('name', '').removeprefix('test_').replace('_', ' ')}: {said}")
        slowest = max(slowest, seconds)
        if "CHECK FAILED" in output and not bad:
            # A script error or a file that didn't load doesn't fail a test case.
            line = re.search(r".*(SCRIPT ERROR|Parse Error|Ignoring script|Nothing was run|^FAIL|import stalled).*", output, re.M)
            unfinished.append(f"Group {i}: {tidy(line.group()) if line else 'check.sh failed, see the log'}")
    total = passed + len(failures)
    if not failures and not unfinished:
        print(f"**All {total} tests passed.** Longest group: {slowest / 60:.1f} min.")
        return 0
    print(f"**{len(failures)} of {total} tests failed.**" if failures else "**The tests didn't finish.**")
    for line in (unfinished + failures)[:LIMIT]:
        print(f"- {line}")
    if len(unfinished) + len(failures) > LIMIT:
        print(f"- and {len(unfinished) + len(failures) - LIMIT} more (see the run)")
    return 1


if __name__ == "__main__":
    sys.exit(main())
