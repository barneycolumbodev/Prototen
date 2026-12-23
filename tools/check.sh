#!/bin/bash
# Verify the project (CLAUDE.md §10.4): import, validate every script, run GUT.
# Exits non-zero on any parse error, typing warning (treated as error), or failing test.
# Usage: tools/check.sh [extra GUT args, e.g. -gselect=test_stick]
#   SHARD=2/4        run only that quarter of the test files (tools/test_shards.py)
#   STEPS="tests"    any of: import validate tests (default: all three)
#   LOG_DIR=<dir>    where the logs go
# Each run keeps its own user:// folder, so several can run at the same time.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
GODOT="${GODOT:-godot}"
LOG_DIR="${LOG_DIR:-/tmp/graft-check}"
STEPS="${STEPS:-import validate tests}"
mkdir -p "$LOG_DIR"
fail=0

if [[ " $STEPS " == *" import "* ]]; then
  echo "== import"
  # An import can stall on one texture. Give it a second go before giving up.
  for try in 1 2; do
    timeout "${IMPORT_TIMEOUT:-600}" "$GODOT" --headless --import >"$LOG_DIR/import.log" 2>&1
    status=$?
    [ $status -eq 124 ] || break
    echo "import stalled (try $try)"
  done
  [ $status -eq 124 ] && fail=1
  grep -E "SCRIPT ERROR|Parse Error|ERROR: Failed" "$LOG_DIR/import.log" && fail=1
fi

export XDG_DATA_HOME="$LOG_DIR/user"
mkdir -p "$XDG_DATA_HOME"

if [[ " $STEPS " == *" validate "* ]]; then
  echo "== validate scripts"
  timeout 300 "$GODOT" --headless -s res://tools/validate_scripts.gd >"$LOG_DIR/validate.log" 2>&1
  status=$?
  grep -E "^(OK|FAIL)|SCRIPT ERROR|Parse Error" "$LOG_DIR/validate.log" | grep -v "^OK" | head -40
  tail -n1 "$LOG_DIR/validate.log"
  [ $status -eq 0 ] || fail=1
fi

if [[ " $STEPS " == *" tests "* ]]; then
  echo "== GUT ${SHARD:-}"
  where=(-gdir=res://tests -ginclude_subdirs)
  # With -gtest, GUT must not read the folders in .gutconfig.json as well.
  [ -n "${SHARD:-}" ] && where=(-gconfig= "$(python3 tools/test_shards.py "$SHARD")")
  # GRAFT_HARVEST=<file.tres>: also note the shaders code makes (tools/shaders/).
  [ -n "${GRAFT_HARVEST:-}" ] && where+=(-gpre_run_script=res://tools/shaders/harvest_hook.gd)
  # A fixed time step: the result doesn't depend on how fast the machine is,
  # and quick tests don't wait for the clock (TimeControl.now_ms).
  GRAFT_FIXED_FPS=60 timeout "${TEST_TIMEOUT:-900}" "$GODOT" --headless --fixed-fps 60 -s addons/gut/gut_cmdln.gd "${where[@]}" -gexit \
    -gjunit_xml_file="$LOG_DIR/junit.xml" "$@" >"$LOG_DIR/gut.log" 2>&1
  status=$?
  sed -i 's/\x1b\[[0-9;]*m//g' "$LOG_DIR/gut.log"
  [ $status -eq 124 ] && echo "TIMED OUT after ${TEST_TIMEOUT:-900} s, in: $(grep -oE "res://tests/\S+\.gd" "$LOG_DIR/gut.log" | tail -1)"
  grep -E "^(Tests|Passing Tests|Failing Tests|Risky|Asserts|Time)|\[Failed\]|FAILED|---- " "$LOG_DIR/gut.log" | head -40
  # GUT exits 0 when a test file fails to load, so check the log as well.
  if [ $status -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|Nothing was run|Ignoring script|Could not find script" "$LOG_DIR/gut.log"; then
    grep -E "SCRIPT ERROR|Parse Error|Ignoring script|Nothing was run|Could not find script" "$LOG_DIR/gut.log" | head -20
    fail=1
  fi
fi

if [ $fail -ne 0 ]; then echo "CHECK FAILED (logs in $LOG_DIR)"; exit 1; fi
echo "CHECK PASSED"
