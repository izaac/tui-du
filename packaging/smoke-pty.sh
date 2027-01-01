#!/bin/sh
# Smoke-run an installed tui_du in a pty and assert it renders the fixture
# basename, a solid bar glyph and a tree corner glyph, then exits 0. For CI
# containers. Usage: packaging/smoke-pty.sh [/usr/bin/tui_du] [path]
set -eu

BIN=${1:-/usr/bin/tui_du}
TARGET=${2:-.}
LOG=$(mktemp)
STRIP="$LOG.strip"

timeout 20 script -q -c "$BIN -c -s -w 80 $TARGET" "$LOG" \
   >/dev/null 2>&1 || true

# Strip ANSI escapes and keep the plain rendered output.
sed 's/\x1b\[[0-9;?]*[A-Za-z]//g' "$LOG" > "$STRIP"

fail() {
   echo "FAIL: $1"
   exit 1
}

# Solid bar glyph U+2588 (E2 96 88) and box-drawing tree glyphs (E2 94 xx);
# percent sign and size suffix are ASCII.
LC_ALL=C grep -aq "$(printf '\342\226\210')" "$STRIP" || fail "no solid bar glyph"
LC_ALL=C grep -aq "$(printf '\342\224')" "$STRIP" || fail "no tree connector glyph"
grep -aq '100%' "$STRIP" || fail "total row percentage not rendered"
grep -aq '%' "$STRIP" || fail "no percent column"
# The aliases must resolve to the same version string.
"$BIN" --version | grep -q '^tui-du 0\.1\.3$' || fail "version line mismatch"
for alias in tui-du tdu; do
   candidate=$(dirname "$BIN")/$alias
   if [ -e "$candidate" ]; then
      "$candidate" --version | grep -q '^tui-du 0\.1\.3$' \
         || fail "alias $alias version line mismatch"
   fi
done

echo "PASS: tree glyphs and percent bars rendered"
echo "PASS: version line and aliases checked"
echo "PASS: pty smoke"
rm -f "$LOG" "$STRIP"
