#!/bin/sh
# Root test action: pure AUnit suite, then build tui_du and drive it through
# a pty against the checked-in fixture tree.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

# Compile the tui library with its validation profile so checks and contracts
# run in the library code exercised by these tests.
TUI_PROFILE=validation
export TUI_PROFILE

echo "== AUnit suite (tests) =="
alr -n -C "$ROOT/tests" run

echo "== Build subject (tui_du) =="
alr -n -C "$ROOT" build --validation

echo "== Build pty driver (tests/interactive) =="
alr -n -C "$ROOT/tests/interactive" build

echo "== Pty integration (tui_du fixture tree) =="
"$ROOT/tests/interactive/bin/pty_driver" \
  "$ROOT/bin/tui_du" "$ROOT/tests/fixtures/tree"
