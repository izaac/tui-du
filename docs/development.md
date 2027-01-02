# tui-du development notes

## Build profiles

    alr build                # development
    alr build --release      # release binary bin/tui_du
    alr build --validation   # warnings as errors, style checks, validity checks

`just build`, `just validate`, `just test` and `just clean` wrap the Alire commands for this crate.

## Shared tools

`tools/` keeps relative symlinks into the sibling `../tui-support` checkout pinned at signed tag
`v0.1.1` (`38cf060b48e501497f4b889c5f3d83d329574e34`): `ansi_screen.py`, `pty_capture.py`,
`apply_gnatdoc_theme.py`, `fix_gnatdoc_links.py`, `gen_docs.sh`, `py_check.sh`, `c_audit.sh` and the
shared test files. Local development needs `tui-support` cloned next to `tui-du`; CI checks out
`izaac/tui-support` at the pinned commit SHA as a sibling directory. S3a also symlinks the shared
test-only `tests/interactive/src/pty_bridge.c`, `capture_filter.ads/.adb`, and
`tests/fuzz/src/fuzz_support.ads/.adb` from `../tui-support`, sources the shared fuzz helper/runner
from `../tui-support/fuzz/`, and delegates `packaging/` scripts to `../tui-support/packaging/` with
per-app metadata in `packaging/app.conf`. Those S3a files require the next signed support tag
`v0.1.1`; workflow pins use the v0.1.1 commit. `compare_dust.py`, `test_compare_dust_properties.py`,
`make_visual_fixture.sh` and `tools/README.md` stay repo-specific.

## C shim security audit

The only C in tui-du is the fixed-argument POSIX shim `src/du_posix_c.c` (lstat and isatty for
`Du_Posix`) and the test-only `tests/interactive/src/pty_bridge.c` (canonical copy in
`../tui-support/tests/interactive/src/`, symlinked here) shared with tui and tui-ping.
`just c-audit` runs the shared `tools/c_audit.sh` symlink into `../tui-support` (canonical runner
pinned at signed tag `v0.1.1`; `tui-support` owns gate changes). `.github/workflows/c-audit.yml`
checks out `tui-support` and `tui-du` as siblings at pinned commits and runs the same gate; the
tools are apt-installed (not hermetic or pinned, a future hygiene stage).

The gate covers strict C11 compile with `clang` and `gcc` (including `-fanalyzer`, `-Werror`,
`-fstack-protector-strong`, and `-O2 -D_FORTIFY_SOURCE=2` on Linux), `clang --analyze`,
`clang-tidy`, `cppcheck`, `flawfinder` level 3+, ASan+UBSan C harnesses (`tests/c/test_du_posix_c.c`
and `tests/c/test_pty_bridge.py`), Valgrind on Linux, and the CBMC harnesses in `tests/c/formal/`.

Findings fixed:

- High: `tui_du_lstat` dereferenced `kind`, `size` and `blocks` before checking them, so a null
  output pointer caused a NULL write and SEGV (CWE-476, reproduced with UBSan/ASan on the original
  source). It now returns -1 for null outputs without writing, and keeps output zeroing for null or
  failed paths. `tests/c/test_du_posix_c.c` covers null outputs, regular, directory, symlink, FIFO
  and missing entries plus `isatty`; CBMC proves the bounded contract including null rejection.
- Medium (shared pty bridge): `write_all` no longer spins on a zero-length write and rejects
  `n > len`; `now_ms` zero-initializes, checks `clock_gettime` and saturates its arithmetic;
  `child_pid` and signal handling use `volatile sig_atomic_t`, `errno` preservation and
  non-restarting `sigaction`; early error paths close the pty master; child setup checks `setsid`,
  `TIOCSCTTY` and `dup2`. Covered by ASan/UBSan, Valgrind and CBMC.
- Low: strict C11 needed `_XOPEN_SOURCE 700` for glibc `lstat`; added with a documented `NOLINT` for
  the feature-test macro. Added `src/du_posix_c.h` with prototypes and an ACSL contract for
  `tui_du_lstat`.

Suppressions and limitations match the family-wide list in
`../tui/docs/development.md#c-shim-security-audit`: `clang-tidy` excludes
`bugprone-easily-swappable-parameters`, `cert-err33-c` and the C11 Annex K buffer-handling check;
`gcc -fanalyzer` disables only the intentional stdio `dup2` leak warning on `pty_bridge`;
`flawfinder` reports levels 1 and 2 as reviewed static-buffer notes and blocks level 3+; CBMC bounds
are small fixed harness arrays; Frama-C is not used for this repo (CBMC covers the shim); Valgrind
app smoke on `bin/tui_du -c tests/fixtures/tree` is clean.

Tool versions recorded for this audit (2027-01-01): macOS Apple clang 21.0.0, clang-tidy 21.1.8,
cppcheck 2.23.0, flawfinder 2.0.20, gcc 16.2.0, CBMC 6.11.0, Python 3.15.3; Linux x86_64 NixOS
clang/clang-tidy 21.1.8, cppcheck 2.22.0, flawfinder 2.0.20, gcc 16.2.0, CBMC 6.11.0, Valgrind
3.27.1, Python 3.14.10. The script prints the exact versions at the start of each run, including
Ubuntu apt runs in CI.

## Python security audit

All Python scripts, shared tools, benchmark helpers and pty drivers are checked by `just py-check`,
`just py-fmt` and `just py-test`. The gate is shared through `tools/py_check.sh`, a symlink to the
canonical script in the sibling `../tui-support` checkout pinned at signed tag `v0.1.1`
(`38cf060b48e501497f4b889c5f3d83d329574e34`); `tui-support` owns the canonical tool sources, tests
and strict config. The script uses the pinned nixpkgs revision from the nixos-config `flake.lock`
(`cdaea047fcab9e534ffff5011e32872ec500665d`): Python 3.14.11, ruff 0.17.6, mypy 2.4.1, bandit 1.9.4
and Hypothesis 6.168.1. No runtime third-party Python packages are required; the scripts use only
the standard library.

- `pyproject.toml` enables ruff `select = ["ALL"]` with `target-version = "py311"` and line length
  100, ruff format, and mypy strict mode with `warn_unreachable`, redundant-expression, truthy-bool,
  possibly-undefined and unused-awaitable checks, plus `disallow_any_generics` and
  `no_implicit_optional`. Per-file ignores cover only test-style rules, standalone test scripts and
  the fixed-argv `subprocess` calls in the pty capture and comparison tools.
- All functions, methods and globals carry type hints and docstrings. Untrusted input is handled
  totally: ANSI parsing clamps cursor and edit parameters, malformed VmHWM and massif lines are
  ignored safely, and runtime contracts raise `ValueError` or `TypeError` with messages instead of
  using `assert`.
- Security controls: subprocess calls use list arguments with `shell=False` and explicit timeouts,
  pty children use `start_new_session=True`, temporary files use `TemporaryDirectory` or
  `TemporaryFile`, files specify `encoding="utf-8"`, and no `eval`, `pickle` or shell interpolation
  is used. Bandit runs over all scripts with inline `# nosec B404/B603` justifications only for the
  fixed-argv subprocess and pty tools.
- Hypothesis property tests cover the ANSI screen parser, CSI parameter parsing, winsize encoding,
  VmHWM parsing, GNATdoc link and theme helpers, massif parsing, report formatting, compare_dust
  case construction and pty bridge argument parsing, and pty driver pure helpers. Properties use
  fixed seeds (`derandomize=True`), bounded example counts and a 1 s deadline.
- `.github/workflows/python-audit.yml` checks out `izaac/tui-support` at signed tag `v0.1.1` (commit
  `38cf060b48e501497f4b889c5f3d83d329574e34`) and `tui-du` as sibling directories, then runs
  `sh tools/py_check.sh check` from `tui-du` on `ubuntu-latest` with `permissions: contents: read`,
  SHA-pinned checkout and nix-installer actions, `persist-credentials: false`, and no secrets.
  Coverage includes `compare_dust.py`, its property test and the `tests/c/` pty bridge tests plus
  the shared tools through the symlinks. The pty integration drivers still run inside the Ada test
  suite on both Darwin and Linux; the Python gate runs portable unit and property checks, including
  the ANSI screen parser.
- Bytecode is disabled for tests (`PYTHONDONTWRITEBYTECODE=1` and `sys.dont_write_bytecode`);
  `__pycache__/` and `*.pyc` are ignored in every repository.

## Supply chain and workflow hardening

- Actions: every `uses:` entry is pinned to a full commit SHA with a trailing `# vX` tag comment.
  Current pins are checkout v5.1.0, setup-alire v6, nix-installer-action v23, upload-artifact v7,
  download-artifact v8, action-gh-release v3, configure-pages v5.0.0, upload-pages-artifact v3.0.1,
  deploy-pages v4.0.5 and dependency-review v5.0.1 (where used). `.github/dependabot.yml` opens
  weekly `github-actions` update PRs; review the new SHA and tag comment before merging. No mutable
  branch or floating major refs are allowed. No repository has a Dockerfile or compose file, so
  Dependabot covers `github-actions` only; container image digests are refreshed manually.
- Permissions: top-level `permissions: contents: read` on every workflow. Write scopes exist only at
  job level where required: `apt.yml` (workflow_dispatch only) has job-level `contents: write` to
  push gh-pages and `release.yml` (tag pushes only) has job-level `contents: write` for asset
  uploads. The APT GPG secrets are referenced only in the dispatch-only job; no workflow that runs
  on `pull_request` references secrets.
- Checkouts: every `actions/checkout` sets `persist-credentials: false`. No workflow pushes with
  persisted checkout credentials; the APT job builds its push URL from an explicit `github.token` in
  the job environment.
- Dependency review: `.github/workflows/dependency-review.yml` runs
  `actions/dependency-review-action` v5.0.1 on pull requests with `contents: read` and no secrets.
  It covers supported lockfile ecosystems only, so Alire and Nix flake inputs are reviewed through
  manual bumps; Python tooling is standard-library only, so `pip-audit` and dependency review have
  no Python packages to scan.
- Downloads and tools: Linux packages build in the pinned Ubuntu 20.04 container digest
  `ubuntu:20.04@sha256:8feb4d8ca5354def3d8fce243717141ce31e2c428701f6682bd2fafe15388214` through the
  thin `packaging/build-linux-packages.sh` and `packaging/docker-build-packages.sh` wrappers, which
  delegate to `../tui-support/packaging/` and mount the sibling `tui-support` checkout at
  `/work/tui-support` (glibc 2.31 floor), so Packages, Release and APT all share one build path. The
  Ubuntu digest, Alire 2.0.2 version/SHA-256, `fpm` 1.18.0, and both AppImage tooling URLs and
  SHA-256 digests live once in `../tui-support/packaging/pins.sh`; per-app names, aliases, docs,
  slack/desktop text and smoke checks live in `packaging/app.conf`. CI downloads `rumdl` 0.4.4 with
  a per-platform SHA-256 pinned in `ci.yml` and runs `prettier` 3.9.10 via `npx` at a pinned
  version. The smoke containers use unpinned base tags by design and run no build code; the `bbt`
  and `sysinfo` sources are fetched at pinned commit SHAs.
- Version single source: `alire.toml` is the release version and the `tui` dependency is `~0.4.0`.
  The flake and generated `Tui_Config` use `0.4.0`, tests and the pty driver read
  `Tui_Du_Config.Crate_Version`, the packaging smoke script checks the version line format and alias
  equality instead of a literal, and packaging scripts read the version from `alire.toml`. Workflows
  pin `izaac/tui` at `v0.4.0` (`188e0e530abbb994773a363a1dd863d79b9ebebf`). README, man page and
  parity docs carry the current release version and are updated on release.
