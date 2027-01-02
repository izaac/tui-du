# tui-du local tools

Shared tooling and full usage notes (`pty_capture.py`, `ansi_screen.py`, `gen_docs.sh`,
`py_check.sh`, `c_audit.sh`, `md_check.sh`, `nix_pinned.sh`, `pins.sh` and the shared Python tests)
live in the sibling `tui-support` repository and are canonical in
[`tui-support/tools/README.md`](https://github.com/izaac/tui-support/blob/v0.1.3/tools/README.md)
and
[`tui-support/docs/development.md`](https://github.com/izaac/tui-support/blob/v0.1.3/docs/development.md).
This repository keeps relative symlinks under `tools/` into `../../tui-support/tools/`; local
development requires the sibling checkout at `../tui-support`, and CI checks out the pinned support
commit as a sibling directory. The current pin is signed tag `v0.1.3`
(`f1471131e8109ce74d516ffb589932c2bc0b499e`); S3a assets shipped in `v0.1.1`, S3b shared tools and
composite actions shipped in signed `v0.1.2`, and S3c (Nix-pinned C audit tools, hermetic smoke
containers, native packaging without Ruby/fpm) shipped in signed `v0.1.3`.

tui-du-specific tools and deltas:

- `make_visual_fixture.sh`: creates the deterministic fixture tree used for dust vs tui-du captures
  (`.hidden` 500 bytes, `alpha.txt` 4000, `beta.bin` 12000, `other/eps.txt` 1000, `sub/gamma.log`
  7000, `sub/deep/delta.dat` 2000). Usage: `sh tools/make_visual_fixture.sh /tmp/tui-du-fixture`.
- `compare_dust.py`: deterministic text comparison of dust 1.2.7 against a built tui-du binary.
  Requires `dust` 1.2.7 on PATH; pass `--tui-du PATH` (default `$TUI_DU` or `bin/tui_du`). It
  creates and removes a temporary fixture, runs the option matrix with `-P` and `-c`, compares
  stdout bytes and exit status, and prints one PASS/FAIL line per case. Current result: 47
  comparison cases, 0 failures, via `python3 tools/compare_dust.py --tui-du bin/tui_du`. Known
  deterministic deviations are listed at the end of the run.
- `test_compare_dust_properties.py`: Hypothesis properties for the comparison harness, run by
  `just py-check` through the shared gate; `pyproject.toml` keeps the strict config and overrides.

## Compare dust and tui-du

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

Reference captures live in `docs/visual-parity/` (`dust-80x24.txt`, `tuiding-80x24.txt`,
`dust-vs-tuiding-80x24.diff`, the `-nobars` pair, and raw color captures). The method, results,
palette mapping and deterministic deviations are in `docs/dust-visual-parity.md`; the feature
tracker is `docs/parity.md`. For color-accurate tui-du snapshots see the text and SVG goldens in
`tests/snapshots/tui-du/` (`alr test` or `UPDATE_SNAPSHOTS=1 alr test`). Run `just py-check` for the
strict Python gate.
