# Visual parity with dust

Baseline: dust 1.2.7 (local `dust --version` reports `Dust 1.2.7`, checked 2026-12-31). tui-du 0.1.2
was built with `nix build . --no-link --print-out-paths` and run from `$out/bin/tui_du`.

Captures use the deterministic fixture created by `tools/make_visual_fixture.sh`: `.hidden` 500
bytes, `alpha.txt` 4000, `beta.bin` 12000, `other/eps.txt` 1000, `sub/gamma.log` 7000 and
`sub/deep/delta.dat` 2000, with fixed byte content (`a`, `b`, `e`, `g`, `d`, `h` repeated). Fixture
path in the captures below: `/tmp/visual-fixture`.

## Method

`tools/pty_capture.py` runs the command on a fresh pty with a fixed window size (80x24), captures
the raw ANSI stream until the child exits (one-shot commands exit immediately; the tool now reports
`exit_status` and no longer waits for a quit key when the child has already exited), and can print
`capture_bytes`, `elapsed_ms`, `maxrss_bytes` and `exit_status` with `--stats`.
`tools/ansi_screen.py` replays the raw stream into the final text grid, ignoring SGR. Raw captures
keep SGR for color inspection. The deterministic CLI comparison matrix is separate:
`python3 tools/compare_dust.py --tui-du bin/tui_du` checks stdout bytes and exit codes; its result
is 47 comparison cases, 0 failures (known deterministic deviations are printed and excluded).

Fixture setup and plain captures (run from the tui-du repo root):

    sh tools/make_visual_fixture.sh /tmp/visual-fixture
    python3 tools/pty_capture.py --cols 80 --rows 24 --seconds 1 --stats \
      --out docs/visual-parity/dust-80x24.raw -- \
      dust -P -c -s -w 80 /tmp/visual-fixture
    python3 tools/pty_capture.py --cols 80 --rows 24 --seconds 1 --stats \
      --out docs/visual-parity/tuiding-80x24.raw -- \
      $out/bin/tui_du -c -s -w 80 /tmp/visual-fixture
    python3 tools/ansi_screen.py --cols 80 --rows 24 \
      --out docs/visual-parity/dust-80x24.txt docs/visual-parity/dust-80x24.raw
    python3 tools/ansi_screen.py --cols 80 --rows 24 \
      --out docs/visual-parity/tuiding-80x24.txt docs/visual-parity/tuiding-80x24.raw
    diff -u docs/visual-parity/dust-80x24.txt docs/visual-parity/tuiding-80x24.txt

`dust -P` (no progress) is used so the pty stream has no progress clear prefix and the raw output is
the rendered tree only. The variant capture adds `-b` (no percent bars) to both commands and writes
`{dust,tuiding}-80x24-nobars.{raw,txt}`. Color captures use `-C` or `-C --dim` instead of `-c` and
write `{dust,tuiding}-80x24-color.raw` and `{dust,tuiding}-80x24-dim-color.raw`.

## Results

| Capture                             | dust 1.2.7                                     | tui-du 0.1.2                                      | Diff                                                                                |
| ----------------------------------- | ---------------------------------------------- | ------------------------------------------------- | ----------------------------------------------------------------------------------- |
| 80x24 plain `-c -s -w 80`           | `dust-80x24.txt`, 1224 bytes raw, exit 0       | `tuiding-80x24.txt`, 1224 bytes raw, exit 0       | empty (`dust-vs-tuiding-80x24.diff`, 0 bytes); raw streams identical (`cmp` exit 0) |
| 80x24 no bars `-c -s -w 80 -b`      | `dust-80x24-nobars.txt`, 291 bytes raw, exit 0 | `tuiding-80x24-nobars.txt`, 291 bytes raw, exit 0 | empty                                                                               |
| 80x24 color `-C -s -w 80`           | `dust-80x24-color.raw`, 1313 bytes, exit 0     | `tuiding-80x24-color.raw`, 1277 bytes, exit 0     | SGR bytes differ; plain text identical                                              |
| 80x24 dim color `-C -s --dim -w 80` | `dust-80x24-dim-color.raw`, 1403 bytes, exit 0 | `tuiding-80x24-dim-color.raw`, 1437 bytes, exit 0 | SGR bytes differ; plain text identical                                              |

Both plain captures render the same ten rows (nine entries plus the total root row) with the same
`26Ki`, `11Ki`, `9.0Ki` sizes, shaded bars, two-space separator padding, and percentages. The nobars
variant renders the same ten name rows without bars or percentages.

The raw plain captures are byte-for-byte identical, including the CRLF line endings the pty adds to
LF output: both programs emit LF-terminated rows and the pty line discipline converts them. The
color captures have identical plain text once SGR sequences are stripped.

## Color palette mapping

The text grid drops SGR; compare the raw captures and the table below. tui-du's palette is fixed in
`src/du_render.ads`. Dust's red size cells are selected pseudo-randomly (in these captures rows 2,
5, 7, 9 and 10 had red size cells, while row 1 and rows 3, 4, 6 and 8 did not), so dust's color
bytes are not a stable contract.

| Cell or span                                                | dust 1.2.7 observed                                                          | tui-du 0.1.2                                                                                                                    | SGR difference                                                                     |
| ----------------------------------------------------------- | ---------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| Directory name cell, including padding to the bar separator | Bold blue over the padded name span (`ESC[1;34m...ESC[0m`)                   | Bold blue over the padded name span (`ESC[1;34m...ESC[0m`)                                                                      | same mapping; root directory and nested directories match                          |
| Root total row size cell, including leading size padding    | Red on some rows; root row red in capture (`ESC[31m 26KiESC[0m`)             | Always red on the root total row size cell including padding (`ESC[31m 26KiESC[0m`)                                             | tui-du deterministic; only root size is red                                        |
| Other size cells                                            | Red pseudo-randomly on a subset of rows                                      | Default style                                                                                                                   | tui-du never colors non-root sizes                                                 |
| File, symlink and other name cells                          | Default                                                                      | Default                                                                                                                         | same                                                                               |
| Tree connectors, bar separators, bars, percent column       | Default                                                                      | Default                                                                                                                         | same default style; no SGR run around them                                         |
| Bars with `--dim`                                           | SGR `90m` grey over the bar field only (`ESC[90m...ESC[0m`), percent default | SGR `2m` dim over the bar interior field including padding, and over the percent column (`ESC[2m...ESC[0m`), separators default | tui-du uses SGR 2 and also dims the percent cell; dust uses SGR 90 on the bar only |
| Trailing spaces                                             | Not emitted (rows end at the last non-space glyph or reset)                  | Not emitted; styled runs reset with `ESC[0m` before LF                                                                          | same visible text                                                                  |

Raw color capture notes:

- Plain `-C` dust: `500B` default; `1000B` red; `1.1Ki` default; `3.9Ki` default; `2.0Ki` red;
  `2.0Ki` default; `6.8Ki` red; `9.0Ki` default; `11Ki` red; `26Ki` red. Directories `other`,
  `deep`, `sub` and the fixture root `visual-fixture` are wrapped as
  `ESC[1;34mname + paddingESC[0m`.
- Plain `-C` tui-du: only the root total row `26Ki` is red (`ESC[31m 26KiESC[0m`); directories
  `other`, `deep`, `sub` and the fixture root are `ESC[1;34mname + paddingESC[0m`; every other cell
  is default.
- `--dim` dust: each bar field from the first bar cell through the padding is `ESC[90m...ESC[0m`;
  the percent column is default. `--dim` tui-du: the bar interior field and the percent column are
  each `ESC[2m...ESC[0m`; the bar separators `│` stay default.

## Deterministic deviations from dust

- Default row limit without `-n` is the terminal height; dust uses `max(20, height - 10)`. Explicit
  `-n 0` shows zero non-root rows; dust warns and accepts it.
- Top-level symlink argument is not followed; dust follows top-level symlinks. Nested symlinks are
  never followed in both.
- Colors are deterministic as in the palette table: dirs bold blue padded, root size red, other text
  default, `--dim` SGR 2 on bar interior and percent. Dust selects red size cells pseudo-randomly
  and uses SGR 90 bars for `--dim`.
- Strict parser: invalid `-z`, `-T 0` and `-w 0` exit 2 with a message; dust warns, accepts or
  panics in some cases. Duplicate options keep the last value.
- No progress indicator; `-P` is accepted as a no-op. Dust prints and clears a progress line unless
  `-P` is passed.
- Narrow widths clip best effort (`-w 10`); dust panics.

## Reproduce

From the repo root with `dust` on PATH and a built `$out/bin/tui_du` (or `bin/tui_du`):

    sh tools/make_visual_fixture.sh /tmp/visual-fixture
    python3 tools/pty_capture.py --cols 80 --rows 24 --seconds 1 --stats \
      --out /tmp/dust.raw -- dust -P -c -s -w 80 /tmp/visual-fixture
    python3 tools/pty_capture.py --cols 80 --rows 24 --seconds 1 --stats \
      --out /tmp/tui-du.raw -- $out/bin/tui_du -c -s -w 80 /tmp/visual-fixture
    python3 tools/ansi_screen.py --cols 80 --rows 24 /tmp/dust.raw > /tmp/dust.txt
    python3 tools/ansi_screen.py --cols 80 --rows 24 /tmp/tui-du.raw > /tmp/tui-du.txt
    diff -u /tmp/dust.txt /tmp/tui-du.txt

The feature-level tracker is `docs/parity.md`; tool usage is in `tools/README.md`.
