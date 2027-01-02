# TUI capture and screen comparison tools

Small dependency-free Python tools used to compare terminal output visually (dust vs tui-du, layout
regressions, color and text evidence).

Shared tooling lives in the sibling `tui-support` repository pinned at signed tag `v0.1.1`
(`38cf060b48e501497f4b889c5f3d83d329574e34`). `ansi_screen.py`, `pty_capture.py`,
`apply_gnatdoc_theme.py`, `fix_gnatdoc_links.py`, `gen_docs.sh`, `py_check.sh`, `c_audit.sh` and the
shared tests are relative symlinks into `../../tui-support/tools/` (see
`../tui-support/tools/README.md`). Running them from this repository requires the sibling
`tui-support` checkout at `../tui-support`; CI checks out the pinned commit SHA as a sibling
directory. `tools/README.md` is specific to tui-du.

- `pty_capture.py`: runs a command on a fresh pty with a fixed window size and records the raw ANSI
  stream. Interactive commands are stopped after `--seconds` with `q` and Ctrl-C; one-shot commands
  such as tui-du exit on their own and the capture finishes immediately without sending exit keys.
  With `--stats` it also prints `capture_bytes`, `elapsed_ms`, the child peak RSS as `maxrss_bytes`
  (Linux: sampled from the child's `/proc/<pid>/status` VmHWM because `ru_maxrss` includes the
  Python parent; macOS: `ru_maxrss` bytes) and the child `exit_status`.
- `ansi_screen.py`: replays a raw capture (CUP/CHA/VPA, relative moves, ED/EL, ICH/DCH, save/restore
  cursor, SGR ignored) into the final text grid. Glyphs are single cells; colors are not shown.
- `py_check.sh`: shared strict Python gate (`just py-check`); `compare_dust.py` and its property
  test `test_compare_dust_properties.py` live in this repository.
- `test_ansi_screen.py`: deterministic parser checks, run in CI
  (`python3 tools/test_ansi_screen.py`).
- `make_visual_fixture.sh`: creates the deterministic fixture tree used for dust vs tui-du captures.
  It replaces DEST and writes byte-exact content: `.hidden` 500 bytes, `alpha.txt` 4000, `beta.bin`
  12000, `other/eps.txt` 1000, `sub/gamma.log` 7000, `sub/deep/delta.dat` 2000.
- `compare_dust.py`: deterministic text comparison of dust 1.2.7 against a built tui-du binary.
  Requires `dust` 1.2.7 on PATH; pass `--tui-du PATH` (default `$TUI_DU` or `bin/tui_du`). It
  creates the fixture tree in a fresh `tempfile.mkdtemp()` directory, removes it in a `finally`
  block, runs the option matrix with `-P` and `-c` on dust, prints one PASS/FAIL line per case,
  compares stdout bytes and exit status, and exits nonzero on any failure. Current result: 47
  comparison cases, 0 failures, via `python3 tools/compare_dust.py --tui-du bin/tui_du`. Known
  deterministic deviations are listed at the end of the run and are not compared: default row limit
  without `-n`, explicit `-n 0`, top-level symlink arguments, strict parser errors, `-w 10`, and
  color palette/`--dim` SGR differences.

## Fixture and compare dust and tui-du

From the tui-du repo root (`dust` 1.2.7 on PATH; build tui-du with
`nix build . --no-link --print-out-paths` and use `$out/bin/tui_du`, or `bin/tui_du` after
`alr build`):

    sh tools/make_visual_fixture.sh /tmp/tui-du-fixture

    python3 tools/pty_capture.py --cols 80 --rows 24 --seconds 1 --stats \
      --out /tmp/dust.raw -- dust -P -c -s -w 80 /tmp/tui-du-fixture
    python3 tools/ansi_screen.py --cols 80 --rows 24 /tmp/dust.raw \
      > /tmp/dust.txt

    python3 tools/pty_capture.py --cols 80 --rows 24 --seconds 1 --stats \
      --out /tmp/tui-du.raw -- bin/tui_du -c -s -w 80 /tmp/tui-du-fixture
    python3 tools/ansi_screen.py --cols 80 --rows 24 /tmp/tui-du.raw \
      > /tmp/tui-du.txt

    diff -u /tmp/dust.txt /tmp/tui-du.txt

Use `-P` with dust so its progress clear prefix is suppressed in the pty stream. For color captures
replace `-c` with `-C` (and optionally add `--dim`) on both commands and inspect the raw `.raw`
files: the text grid drops SGR. For the no-bars variant add `-b` to both commands.

Reference captures from this procedure live in `docs/visual-parity/` (`dust-80x24.txt`,
`tuiding-80x24.txt`, `dust-vs-tuiding-80x24.diff`, the `-nobars` pair, and raw color captures). The
method, results, palette mapping and deterministic deviations are in `docs/dust-visual-parity.md`;
the feature tracker is `docs/parity.md`. For color-accurate tui-du snapshots see the text and SVG
goldens in `tests/snapshots/tui-du/` (`alr test` or `UPDATE_SNAPSHOTS=1 alr test`).

Run `just py-check` from the repository root for the full strict gate (ruff, format check, mypy,
bandit, tests and property tests); `just py-fmt` formats with ruff.
