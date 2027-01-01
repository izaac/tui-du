# Distribution pipeline for tui-du

Status (2026-12-31): the packaging script, pty smoke, package-install CI, APT repo script, Nix flake
and release/apt workflows are in place. The Nix flake builds on macOS with gnat + gprbuild and
installs `tui_du` plus the `tui-du` and `tdu` symlinks. The tarball and Slackware staging path is
checked locally on macOS (`tar tzf` shows `usr/bin/tui_du` and both symlinks). Linux packages are
built in an Ubuntu 20.04 container (glibc 2.31 floor) and smoke-installed in `debian:stable`,
`ubuntu:24.04`, `rockylinux:9` and `aclemons/slackware:current`; v0.1.0 is the first published
release. The first gh-pages deploy (needs the APT_GPG_KEY secret) and arm64 builds are still to do.

Decisions: static libgnat on Linux is the default (ldd shows only glibc); Flatpak is a non-goal (a
TUI in its sandbox has no controlling tty).

## Executable names and aliases

Every package, tarball and installer ships the canonical binary `/usr/bin/tui_du` (or `bin/tui_du`
in the macOS tarball) and two symlinks in the same directory:

- `tui-du` -> `tui_du` (hyphenated package and man page name)
- `tdu` -> `tui_du` (short alias)

Nothing is installed as `du` or `dust`; those names are never shadowed. The smoke script checks the
canonical binary and verifies each alias that exists prints the same `tui-du 0.1.1` version line.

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
| RHEL/Fedora/Rocky | fpm -t rpm + rpmbuild    | Same staged tree; Requires glibc; License MIT, Group utils. Install smoke in CI.                 |
| Slackware         | tar + install/slack-desc | No fpm target; script packs .tgz, installpkg in CI.                                              |
| Tarball           | tar.gz                   | usr/ tree only, with aliases preserved as symlinks.                                              |
| macOS tarball     | tar.gz                   | bin/tui_du plus bin/tui-du and bin/tdu symlinks, README, LICENSE, docs.                          |
| Arch (optional)   | makepkg PKGBUILD         | Easy add later.                                                                                  |
| Nix               | flake packages.default   | gnat + gprbuild, generated alr config projects; installs binary plus aliases, docs and man page. |

Every format includes the man page at `usr/share/man/man1/tui-du.1` (Nix installs and compresses it
to `$out/share/man/man1/tui-du.1.gz`), so `man tui-du` works after install.

## Tested pipeline pieces

- `packaging/package.sh`: deb, rpm, slackware, tarball; idempotent (cleans old outputs first);
  stages the two alias symlinks.
- `packaging/smoke-pty.sh`: runs the installed `/usr/bin/tui_du` under `script(1)`, strips ANSI
  escapes, asserts tree/bar glyphs and the percent column, checks the version line and any
  `tui-du`/`tdu` aliases next to the binary.
- `packaging/build-linux-packages.sh` + `packaging/docker-build-packages.sh`: runs the Linux build
  and packaging in `ubuntu:20.04` with Alire's GNAT toolchain and fpm, chowns outputs back to the
  runner user; used by both the Packages and Release workflows.
- `.github/workflows/packages.yml`: builds packages, then installs and smoke-checks them in
  `debian:stable`, `ubuntu:24.04`, `rockylinux:9` and `aclemons/slackware:current` containers
  (Slackware current's glibc runs the glibc 2.31-built binary; Slackware 15.0 also works).
- `packaging/apt-repo.sh` + `.github/workflows/apt.yml`: signed static APT repo (dpkg-scanpackages +
  apt-ftparchive + gpg clearsign), published to gh-pages. Needs repo secret APT_GPG_KEY (armored
  private key), optional APT_GPG_KEY_ID; enable Pages for gh-pages. The APT workflow is
  `workflow_dispatch` only, matching tui-ping.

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

tui-du has `flake.nix` (`packages.default` + dev shell) pinned to `github:izaac/tui/v0.2.1`
(non-flake input). The package installs `$out/bin/tui_du`, symlinks `$out/bin/tui-du` and
`$out/bin/tdu`, `$out/share/doc/tui-du/README.md`, `LICENSE-MIT` and `$out/share/man/man1/tui-du.1`.
Later submit to nixpkgs once stable.

## Release flow

- Tag `vX.Y.Z` matching alire.toml version.
- release.yml: build static binaries, package, checksums, GitHub Release assets; macOS tarball
  includes the aliases.
- Optional later: COPR for RPM, Alire index entries, Arch.

## Security and hygiene

- Packages contain only the binary, symlinks, docs, and license; no build artifacts.
- Publish checksums with every asset. Do not run untrusted PR artifacts.
- Version comes from one source: alire.toml; workflows read it.
