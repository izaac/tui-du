# tui-du development notes

## Build profiles

    alr build                # development
    alr build --release      # release binary bin/tui_du
    alr build --validation   # warnings as errors, style checks, validity checks

`just build`, `just validate`, `just test` and `just clean` wrap the Alire commands for this crate.

## C shim security audit

The only C in tui-du is the fixed-argument POSIX shim `src/du_posix_c.c` (lstat and isatty for
`Du_Posix`) and the test-only `tests/interactive/src/pty_bridge.c` shared with tui and tui-ping.
`just c-audit` runs the per-repo vendored copy `tools/c_audit.sh` (byte-identical to
`../tui/tools/c_audit.sh`; keep the copies in sync when changing the gate).
`.github/workflows/c-audit.yml` runs the same gate standalone with only its own SHA-pinned checkout;
the tools are apt-installed (not hermetic or pinned, a future hygiene stage).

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
`just py-fmt` and `just py-test`. The gate is shared through `tools/py_check.sh` and uses the pinned
nixpkgs revision from the nixos-config `flake.lock` (`cdaea047fcab9e534ffff5011e32872ec500665d`):
Python 3.14.11, ruff 0.17.6, mypy 2.4.1, bandit 1.9.4 and Hypothesis 6.168.1. No runtime third-party
Python packages are required; the scripts use only the standard library.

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
- `.github/workflows/python-audit.yml` runs `sh tools/py_check.sh check` on `ubuntu-latest` with
  `permissions: contents: read`, SHA-pinned checkout and nix-installer actions, and no secrets. The
  pty integration drivers still run inside the Ada test suite on both Darwin and Linux; the Python
  gate runs portable unit and property checks, including the ANSI screen parser.
- Bytecode is disabled for tests (`PYTHONDONTWRITEBYTECODE=1` and `sys.dont_write_bytecode`);
  `__pycache__/` and `*.pyc` are ignored in every repository.
