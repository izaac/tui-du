#!/bin/sh
# Stage and package tui_du from an already-built bin/tui_du.
# Usage: packaging/package.sh <version> <arch> <deb|rpm|slackware|tarball|appimage>
# Tools: dpkg-deb for deb, fpm for rpm, tar for slackware/tarball,
# appimagetool for appimage (set APPIMAGETOOL to its path; optional
# APPIMAGE_RUNTIME points at a pinned type2 runtime for --runtime-file).
set -eu

VERSION=${1:?version required}
ARCH=${2:?arch required}
FORMAT=${3:?format required: deb, rpm, slackware, tarball, appimage}

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BIN="$ROOT/bin/tui_du"
STAGE="$ROOT/packaging/.stage"
ICON="$ROOT/packaging/icons/tui-du.png"
trap 'rm -rf "$STAGE"' EXIT

[ -x "$BIN" ] || { echo "missing $BIN (run alr build first)" >&2; exit 1; }

# Map the machine arch to package names.
case "$ARCH" in
   amd64|arm64) ;;
   x86_64) ARCH=amd64 ;;
   aarch64) ARCH=arm64 ;;
   *) ;;
esac
# RPM uses the canonical architecture names, not Debian's.
case "$ARCH" in
   amd64) RPM_ARCH=x86_64 ;;
   arm64) RPM_ARCH=aarch64 ;;
   *) RPM_ARCH=$ARCH ;;
esac

rm -rf "$STAGE"
mkdir -p "$STAGE/usr/bin" "$STAGE/usr/share/doc/tui-du" \
   "$STAGE/usr/share/man/man1"
cp "$BIN" "$STAGE/usr/bin/tui_du"
chmod 755 "$STAGE/usr/bin/tui_du"
ln -s tui_du "$STAGE/usr/bin/tui-du"
ln -s tui_du "$STAGE/usr/bin/tdu"
cp "$ROOT/README.md" "$ROOT/LICENSE-MIT" "$STAGE/usr/share/doc/tui-du/"
cp "$ROOT/docs/parity.md" "$ROOT/docs/distribution.md" \
   "$STAGE/usr/share/doc/tui-du/"
cp "$ROOT/docs/tui-du.1" "$STAGE/usr/share/man/man1/tui-du.1"
chmod 644 "$STAGE/usr/share/man/man1/tui-du.1"

case "$FORMAT" in
   deb)
      rm -f "$ROOT/tui-du_${VERSION}_${ARCH}.deb"
      mkdir -p "$STAGE/DEBIAN"
      cat > "$STAGE/DEBIAN/control" <<EOF
Package: tui-du
Version: $VERSION
Section: utils
Priority: optional
Architecture: $ARCH
Depends: libc6
Maintainer: Izaac Zavaleta <izaac@linux.com>
Homepage: https://github.com/izaac/tui-du
Description: Dust-style disk usage viewer for the terminal in Ada.
 Shows a size-sorted tree with percent bars, built on the tui library.
EOF
      dpkg-deb --build --root-owner-group "$STAGE" \
         "$ROOT/tui-du_${VERSION}_${ARCH}.deb"
      ;;
   rpm)
      rm -f "$ROOT"/tui-du-*.rpm
      mkdir -p "$ROOT/dist"
      fpm -s dir -t rpm -n tui-du -v "$VERSION" --architecture "$RPM_ARCH" \
         --maintainer "Izaac Zavaleta <izaac@linux.com>" \
         --url "https://github.com/izaac/tui-du" \
         --license MIT --category utils \
         --description "Dust-style disk usage viewer for the terminal in Ada" \
         --depends glibc \
         -C "$STAGE" usr
      ;;
   slackware)
      rm -f "$ROOT/tui-du-${VERSION}-${ARCH}-1.tgz"
      mkdir -p "$STAGE/install"
      cat > "$STAGE/install/slack-desc" <<'EOF'
tui-du: tui-du (dust-style disk usage viewer)
tui-du:
tui-du: Dust-style disk usage viewer for the terminal written in Ada,
tui-du: showing a size-sorted tree with percent bars, built on the tui
tui-du: terminal UI library. Install aliases: tui-du and tdu.
tui-du:
tui-du:
tui-du:
tui-du:
tui-du:
tui-du:
EOF
      (cd "$STAGE" && tar czf \
         "$ROOT/tui-du-${VERSION}-${ARCH}-1.tgz" usr install)
      ;;
   tarball)
      rm -f "$ROOT/tui-du-${VERSION}-${ARCH}.tar.gz"
      tar czf "$ROOT/tui-du-${VERSION}-${ARCH}.tar.gz" -C "$STAGE" usr
      ;;
   appimage)
      if [ "$ARCH" != amd64 ]; then
         echo "appimage format supports x86_64 only (got $ARCH)" >&2
         exit 2
      fi
      [ -f "$ICON" ] || { echo "missing icon $ICON" >&2; exit 1; }
      TOOL=${APPIMAGETOOL:-appimagetool}
      tool=$(command -v "$TOOL" 2>/dev/null || true)
      [ -n "$tool" ] || {
         echo "appimagetool not found: $TOOL (set APPIMAGETOOL)" >&2
         exit 1
      }
      if [ -n "${APPIMAGE_RUNTIME:-}" ] && [ ! -f "$APPIMAGE_RUNTIME" ]; then
         echo "APPIMAGE_RUNTIME not found: $APPIMAGE_RUNTIME" >&2
         exit 1
      fi
      OUT="$ROOT/tui-du-${VERSION}-x86_64.AppImage"
      # AppDir root: icon, .DirIcon, desktop entry and AppRun next to usr/.
      cp "$ICON" "$STAGE/tui-du.png"
      cp "$ICON" "$STAGE/.DirIcon"
      chmod 644 "$STAGE/tui-du.png" "$STAGE/.DirIcon"
      mkdir -p "$STAGE/usr/share/applications" \
         "$STAGE/usr/share/icons/hicolor/256x256/apps"
      cp "$ICON" "$STAGE/usr/share/icons/hicolor/256x256/apps/tui-du.png"
      cat > "$STAGE/tui-du.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=tui-du
Comment=Dust-style disk usage viewer for the terminal
Exec=tui-du
Icon=tui-du
Terminal=true
Categories=Utility;
EOF
      cp "$STAGE/tui-du.desktop" "$STAGE/usr/share/applications/tui-du.desktop"
      if command -v desktop-file-validate >/dev/null 2>&1; then
         desktop-file-validate "$STAGE/tui-du.desktop"
      fi
      cat > "$STAGE/AppRun" <<'EOF'
#!/bin/sh
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "$HERE/usr/bin/tui-du" "$@"
EOF
      chmod 755 "$STAGE/AppRun"
      set -- "$STAGE" "$OUT"
      if [ -n "${APPIMAGE_RUNTIME:-}" ]; then
         set -- --runtime-file "$APPIMAGE_RUNTIME" "$@"
      fi
      set -- --no-appstream "$@"
      # An appimagetool AppImage cannot rely on FUSE in containers; run it
      # extracted. Native binaries (magic not "AI") are called directly.
      if [ "$(dd if="$tool" bs=1 skip=8 count=2 2>/dev/null)" = "AI" ]; then
         set -- --appimage-extract-and-run "$@"
      fi
      rm -f "$OUT"
      ARCH=x86_64 "$tool" "$@"
      [ -f "$OUT" ] || { echo "appimagetool did not create $OUT" >&2; exit 1; }
      ;;
   *)
      echo "unknown format: $FORMAT" >&2
      exit 2
      ;;
esac

rm -rf "$STAGE"
echo "packaged tui-du $VERSION ($ARCH, $FORMAT)"
