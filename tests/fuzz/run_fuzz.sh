#!/bin/sh
# Build the pure-logic fuzz harnesses and run AFL++ in QEMU mode on Linux.
# On macOS use --smoke to run the seeds through the harness binaries only;
# --dumb uses AFL++ dumb mode (-n, no QEMU or afl-qemu-trace) on Linux and
# falls back to --smoke on macOS.
#
# Per-app harness list and seeds stay here; the shared runner and stats
# helpers come from the sibling tui-support checkout.
set -eu

FUZZ_HARNESSES="fuzz_du_cli fuzz_du_calc"
FUZZ_TMP_PREFIX="tui-du-fuzz"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SUPPORT=${TUI_SUPPORT_DIR:-$SCRIPT_DIR/../../../tui-support}
[ -f "$SUPPORT/fuzz/fuzz_common.sh" ] || {
   echo "missing tui-support fuzz runner under $SUPPORT" >&2
   exit 1
}
# shellcheck disable=SC1091
. "$SUPPORT/fuzz/fuzz_common.sh"
# shellcheck disable=SC1091
. "$SUPPORT/fuzz/run_app_fuzz.sh"
