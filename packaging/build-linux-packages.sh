#!/bin/sh
# Build the release binary and Linux packages inside Ubuntu 20.04 so the
# resulting glibc floor (2.31) runs on older distros such as Slackware 15.0.
# Requires docker and a sibling tui checkout at ../tui (the Alire path pin).
# Usage: packaging/build-linux-packages.sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
PARENT=$(CDPATH= cd -- "$ROOT/.." && pwd)

[ -d "$PARENT/tui" ] || {
   echo "missing sibling tui checkout at $PARENT/tui" >&2
   exit 1
}

OWNER=$(id -u):$(id -g)

exec docker run --rm \
   -e OWNER="$OWNER" \
   -v "$PARENT/tui:/work/tui:ro" \
   -v "$ROOT:/work/tui-du" \
   -w /work/tui-du \
   ubuntu:20.04 \
   bash /work/tui-du/packaging/docker-build-packages.sh
