#!/bin/sh
# Create the deterministic fixture tree used by the dust vs tui-du visual
# captures. Byte-exact fixed content, fixed apparent sizes:
#   .hidden 500, alpha.txt 4000, beta.bin 12000, other/eps.txt 1000,
#   sub/gamma.log 7000, sub/deep/delta.dat 2000.
# Usage: tools/make_visual_fixture.sh DEST
# DEST is created fresh; an existing DEST is replaced.
set -eu

DEST=${1:?destination directory required}

rm -rf "$DEST"
mkdir -p "$DEST/sub/deep" "$DEST/other"

write_bytes() {
   path=$1
   count=$2
   char=$3
   : > "$path"
   i=0
   while [ "$i" -lt "$count" ]; do
      printf '%s' "$char" >> "$path"
      i=$((i + 1))
   done
}

write_bytes "$DEST/alpha.txt" 4000 a
write_bytes "$DEST/beta.bin" 12000 b
write_bytes "$DEST/sub/gamma.log" 7000 g
write_bytes "$DEST/sub/deep/delta.dat" 2000 d
write_bytes "$DEST/other/eps.txt" 1000 e
write_bytes "$DEST/.hidden" 500 h

wc -c "$DEST/.hidden" "$DEST/alpha.txt" "$DEST/beta.bin" \
   "$DEST/other/eps.txt" "$DEST/sub/gamma.log" \
   "$DEST/sub/deep/delta.dat" >/dev/null
