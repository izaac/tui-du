# Distribution pipeline for tui-du

Status (2026-12-31, current release 0.1.3): the packaging script, pty smoke, package-install CI, APT
repo script, Nix flake, AppImage packaging, and release/APT workflows are in place. The Nix flake
builds on macOS with gnat + gprbuild and installs `tui_du` plus the `tui-du` and `tdu` symlinks. The
tarball and Slackware staging path is checked locally on macOS (`tar tzf` shows `usr/bin/tui_du` and
both symlinks). Linux packages, including the x86_64 AppImage, are built in an Ubuntu 20.04
container (glibc 2.31 floor) and smoke-installed in `debian:stable`, `ubuntu:24.04`, `rockylinux:9`
and `aclemons/slackware:current` containers pinned by OCI index digest (resolved 2027-01-01); the
AppImage is smoke-run on `ubuntu-latest`. Releases publish deb, rpm, Slackware tgz, tarball,
AppImage and macOS assets with `SHA256SUMS`; v0.1.0 was the first published release. The APT
workflow is `workflow_dispatch` only; still to do are the first gh-pages deploy (needs the
`APT_GPG_KEY` secret and Pages enabled) and arm64 builds.

Decisions: static libgnat on Linux is the default (ldd shows only glibc); Flatpak is a non-goal (a
TUI in its sandbox has no controlling tty).

## Executable names and aliases

Every package, tarball, AppImage and installer ships the canonical binary `/usr/bin/tui_du` (or
`bin/tui_du` in the macOS tarball) and two symlinks in the same directory:

- `tui-du` -> `tui_du` (hyphenated package and man page name)
- `tdu` -> `tui_du` (short alias)

Nothing is installed as `du` or `dust`; those names are never shadowed. The smoke script checks the
canonical binary and verifies each alias that exists prints the same `tui-du <version>` line
(version format checked, not hardcoded). In the AppImage the desktop entry launches `tui-du`; the
alias symlinks live in `usr/bin` inside the AppDir and are usable after extraction with
`--appimage-extract`.

## Build once, package many

1. CI matrix {x86_64, aarch64} on Linux runners plus native macOS runners.
2. Toolchain from Alire (gnat_native + gprbuild) on the runner.
3. Static link on Linux: `alr build --release`; `ldd bin/tui_du` must not list libgnat/libgnarl (nix
   gnat yields this automatically; fallback `gprbuild -P tui_du.gpr -static`). macOS stays dynamic.
   Linux packages build inside Ubuntu 20.04 (`packaging/build-linux-packages.sh`) so the binary
   needs at most glibc 2.31 and runs on Slackware 15.0 (glibc 2.33) and newer; building on the
   ubuntu-latest runner produced GLIBC_2.38 symbols and failed the Slackware pty smoke.
4. Smoke the binary under the pty harness before packaging (`alr test`).
5. Package from a staged tree (`usr/bin/tui_du` plus `usr/bin/tui-du` and `usr/bin/tdu` symlinks,
   `usr/share/doc/tui-du/` with README, LICENSE-MIT, parity and distribution docs, and
   `usr/share/man/man1/tui-du.1`), per format.

## Formats

| Target            | Tool                     | Notes                                                                                            |
| ----------------- | ------------------------ | ------------------------------------------------------------------------------------------------ |
| Debian/Ubuntu     | dpkg-deb                 | Package tui-du, Version, Architecture amd64/arm64, Depends libc6. Install smoke in CI.           |
| RHEL/Fedora/Rocky | rpmbuild (pinned Nix)    | Same staged tree; Requires glibc; License MIT, Group utils. Install smoke in CI.                 |
| Slackware         | tar + install/slack-desc | Script packs .tgz with tar; installpkg in CI.                                                    |
| Tarball           | tar.gz                   | usr/ tree only, with aliases preserved as symlinks.                                              |
| AppImage          | appimagetool             | Linux x86_64 only; AppDir with AppRun, desktop entry and icons. Smoke-run FUSE-free in CI.       |
| macOS tarball     | tar.gz                   | bin/tui_du plus bin/tui-du and bin/tdu symlinks, README, LICENSE, docs.                          |
| Arch (optional)   | makepkg PKGBUILD         | Easy add later.                                                                                  |
| Nix               | flake packages.default   | gnat + gprbuild, generated alr config projects; installs binary plus aliases, docs and man page. |

Every format includes the man page at `usr/share/man/man1/tui-du.1` (Nix installs and compresses it
to `$out/share/man/man1/tui-du.1.gz`), so `man tui-du` works after install.

## AppImage (Linux x86_64)

`packaging/package.sh <version> amd64 appimage` stages the same tree as an AppDir and runs
appimagetool, writing `tui-du-<version>-x86_64.AppImage` to the repo root. AppImage is x86_64 only;
the script exits 2 on any other arch. The AppDir contains:

- `usr/bin/tui_du` plus the `usr/bin/tui-du` and `usr/bin/tdu` alias symlinks
- `usr/share/doc/tui-du/` (README, LICENSE-MIT, parity and distribution docs) and
  `usr/share/man/man1/tui-du.1`
- `usr/share/applications/tui-du.desktop` and `usr/share/icons/hicolor/256x256/apps/tui-du.png`
- AppDir root: `AppRun`, `tui-du.desktop`, `tui-du.png` (256x256) and `.DirIcon`

`AppRun` resolves its own directory and execs `usr/bin/tui-du`. The desktop entry uses
`Exec=tui-du`, `Icon=tui-du`, `Terminal=true` and `Categories=Utility;`, so a desktop launcher opens
a terminal. The stage directory is removed after packaging.

Environment variables: `APPIMAGETOOL` selects the tool (default `appimagetool` from `PATH`);
`APPIMAGE_RUNTIME` is optional and, when set, is passed as `--runtime-file` to embed a pinned type2
runtime. When the tool file has the AppImage magic (`AI` at offset 8) the script invokes it with
`--appimage-extract-and-run --no-appstream`, so an appimagetool AppImage runs without FUSE or a
native glibc match. Native binaries and stub scripts (no AppImage magic) are called directly with
`--no-appstream`. `desktop-file-validate` runs when available.

Pinning: packaging scripts are thin wrappers around the shared implementation in the sibling
`../tui-support/packaging/` checkout; app-specific names, aliases, docs, desktop/slack text, icons,
man page and smoke checks stay here (`packaging/app.conf`). Shared packaging pins (Ubuntu 20.04
digest, Alire 2.0.2 version/SHA-256, AppImage tool/runtime continuous URLs and SHA-256 digests) live
once in `../tui-support/packaging/pins.sh` and are documented in
[`tui-support/docs/development.md`](https://github.com/izaac/tui-support/blob/v0.1.3/docs/development.md#packaging-and-distribution-notes).
Packaging is native with no Ruby/fpm: `dpkg-deb` builds the deb, `rpmbuild` from the pinned nixpkgs
revision in `../tui-support/tools/pins.sh` builds the rpm, `tar` builds Slackware/tarball, and
pinned `appimagetool` builds the AppImage. The shared `build-linux-packages.sh` (also used by
Packages, Release and APT) requires Nix, mounts `/nix/store` read-only with the pinned `RPMBUILD`
binary, and mounts the sibling `tui` and `tui-support` checkouts at `/work/`, giving the AppImage
and other Linux packages the glibc 2.31 floor from the pinned Ubuntu 20.04 image. The shared
`docker-build-packages.sh` downloads the AppImage tooling into `/tmp/appimage-tools` and verifies
sha256 before packaging. Upstream continuous assets fail the sha256 check loudly if rebuilt; update
URL, version note and hash together in `tui-support/packaging/pins.sh`. The runtime is passed
through `APPIMAGE_RUNTIME` so the build does not download it again or use a moving runtime.

FUSE: AppImages normally mount through FUSE. Where FUSE is unavailable (containers, some distros,
NixOS), run `./tui-du-<version>-x86_64.AppImage --appimage-extract-and-run <path>` or use
`appimage-run` on NixOS. On NixOS a generic dynamically linked AppImage fails direct execution with
a stub-ld error, so use `appimage-run` or `--appimage-extract-and-run` inside an FHS sandbox. The
`--appimage-extract` option unpacks `squashfs-root/` without FUSE, exposing `usr/bin/tui-du` and
`usr/bin/tdu` aliases alongside the canonical `usr/bin/tui_du`.

Release assets: `SHA256SUMS` includes `tui-du-*.AppImage`; the release workflow uploads
`tui-du/tui-du-*.AppImage`, and the Packages workflow uploads it as an artifact and runs
`appimage-smoke` on `ubuntu-latest`: `--appimage-extract-and-run --version`, a fixture render with
`-c -s -w 80`, and an extraction check for the aliases, desktop entry, man page and icon.

## Tested pipeline pieces

- `packaging/app.conf`: per-app metadata (package and binary names, the `tui-du`/`tdu` aliases,
  section, summaries, desktop and slackware text, smoke command and checks) consumed by the shared
  support scripts.
- `packaging/package.sh`: thin wrapper sourcing `../tui-support/packaging/package.sh`; native
  deb/rpm/slackware/tarball/appimage packaging (idempotent outputs, alias symlinks staged, rpm spec
  metadata and install paths, AppImage staging adds AppRun, desktop entry and icons).
- `packaging/smoke-pty.sh`: thin wrapper sourcing the shared pty smoke plumbing and app.conf hooks;
  runs the installed `/usr/bin/tui_du` under `script(1)`, strips ANSI escapes, asserts tree/bar
  glyphs and the percent column, checks the version line and any `tui-du`/`tdu` aliases next to the
  binary.
- `packaging/build-linux-packages.sh` + `packaging/docker-build-packages.sh`: thin wrappers around
  the shared support scripts that run the Linux build and native packaging in the pinned Ubuntu
  20.04 container with Alire's GNAT toolchain, pinned nixpkgs `rpmbuild` mounted from `/nix/store`
  and the pinned AppImage toolkit; no Ruby/fpm or distro rpm package, mounting the sibling `tui` and
  `tui-support` checkouts and chowning outputs back to the runner user; used by Packages, Release
  and APT.
- `packaging/icons/tui-du.png`: 256x256 PNG used for the AppDir icon, `.DirIcon` and hicolor theme.
- `.github/workflows/packages.yml`: builds packages, then installs and smoke-checks them in
  `debian:stable`, `ubuntu:24.04`, `rockylinux:9` and `aclemons/slackware:current` containers pinned
  by OCI index digest in the workflow matrix / container images (resolved 2027-01-01) (Slackware
  current's glibc runs the glibc 2.31-built binary; Slackware 15.0 also works). Smoke jobs install
  only the built package (`dpkg -i`, `rpm -i` or `installpkg`) with no apt/dnf package installs, run
  pty smoke unconditionally in the pinned images, and smoke-run the AppImage in `appimage-smoke`
  with `--appimage-extract-and-run` (no FUSE).
- `packaging/apt-repo.sh` (thin wrapper around shared support script) + `.github/workflows/apt.yml`:
  signed static APT repo (dpkg-scanpackages + apt-ftparchive + gpg clearsign), published to
  gh-pages. Needs repo secret APT_GPG_KEY (armored private key), optional APT_GPG_KEY_ID; enable
  Pages for gh-pages. The APT workflow is `workflow_dispatch` only, matching tui-ping.

## APT repo (free via GitHub Pages)

1. Add repo secret APT_GPG_KEY (a dedicated signing key, not the YubiKey).

2. Run the APT Repo workflow manually; it pushes the repo to the gh-pages branch.

3. Enable Pages for gh-pages (<https://izaac.github.io/tui-du>).

4. Users:

       sudo install -Dm644 key.asc /etc/apt/keyrings/tui-du.asc
       echo 'deb [signed-by=/etc/apt/keyrings/tui-du.asc] https://izaac.github.io/tui-du stable main' | sudo tee /etc/apt/sources.list.d/tui-du.list
       sudo apt update && sudo apt install tui-du

The package installs `tui_du`, `tui-du` and `tdu`. Cloudsmith free tier is a zero-ops fallback.

## Nix

tui-du has `flake.nix` (`packages.default` + dev shell) pinned to `github:izaac/tui/v0.4.0`
(non-flake input). Its `flake.lock` pins nixpkgs to `cdaea047fcab9e534ffff5011e32872ec500665d`,
unified with `tui-ping`, `tui-top` and the support `tools/pins.sh` revision. The package installs
`$out/bin/tui_du`, symlinks `$out/bin/tui-du` and `$out/bin/tdu`, `$out/share/doc/tui-du/README.md`,
`LICENSE-MIT` and `$out/share/man/man1/tui-du.1`. Later submit to nixpkgs once stable.

## Release flow

- Tag `vX.Y.Z` matching alire.toml version.
- release.yml: build static binaries, package (including the x86_64 AppImage), checksums, GitHub
  Release assets; macOS tarball includes the aliases.
- Optional later: COPR for RPM, Alire index entries, Arch.

## Security and hygiene

- Packages contain only the binary, symlinks, docs, and license; no build artifacts.
- Publish checksums with every asset. Do not run untrusted PR artifacts.
- Dependabot (`github-actions`, weekly grouped) and `dependency-review.yml` run without secrets;
  Dependency Graph and Dependabot security updates are enabled on all five suite repositories.
- Version comes from one source: alire.toml; workflows and packaging scripts read it, tests and the
  pty driver read the generated crate config. README, man page and parity docs are updated on
  release.
