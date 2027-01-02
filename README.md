# tui-du

<p align="center"><img src="docs/icon.png?v=2" alt="tui-du icon" width="128"></p>

Dust-style disk usage viewer for the terminal, written in Ada 2022 on top of the `tui` terminal UI
library.

tui-du walks one or more paths, builds a size-sorted tree, and prints it with right-aligned sizes,
tree connectors, percent bars and percentages. It is a one-shot CLI: it scans, renders through
`Tui.Buffer` and the ANSI backend, writes the rows to stdout and exits. Dust 1.2.7 is the parity
baseline; text output matches dust byte-for-byte on the comparison fixture set, with a small set of
deliberate, deterministic deviations documented below and in [docs/parity.md](docs/parity.md).

## Status

Version 0.1.3. The implemented surface covers the dust 1.2.7 core: depth limits, line limits, full
paths, apparent sizes and disk blocks, reverse order, colors, percent bars, bar side, minimum size
filter, screen-reader output, total-row skip, file counts, hidden filter, terminal width, only-dir
and only-file views, output formats, and strict option parsing. Regex filters, file type and time
filters, JSON output, config files, files-from lists, collapse and filetime modes are tracked as
Planned in the parity tracker.

The numeric core (`Du_Calc`) is SPARK with contracts and is proved with `gnatprove --level=2` in CI
(see `prove.gpr` and the Prove workflow). See [docs/parity.md](docs/parity.md) for the proof notes.

Proof status (2026-12-31, `gnatprove --level=2`): 359 checks, all proved (186 run-time checks, 21
assertions, 96 functional contracts, 56 flow checks: 20 initialization and 36 termination), 0
unproved, 0 justified, no `pragma Assume`.

## Build and run

You need Alire with a GNAT Ada 2022 toolchain and sibling checkouts of the `tui` library pinned at
`../tui` (tag `v0.4.0`) and `tui-support` at signed tag `v0.1.3`
(`f1471131e8109ce74d516ffb589932c2bc0b499e`) for the symlinked tools and gates:

    git clone https://github.com/izaac/tui-du
    git clone --branch v0.4.0 https://github.com/izaac/tui
    git clone https://github.com/izaac/tui-support
    git -C tui-support checkout v0.1.3
    cd tui-du
    alr build
    alr run -- <path>
    bin/tui_du <path>

Or build with Nix:

    nix build
    ./result/bin/tui_du <path>

## Options

    tui-du [OPTIONS] [PATH]...

- `-d`, `--depth <DEPTH>`, `--depth=<DEPTH>`: depth to show, a nonnegative integer. Accepts `-d N`,
  `-dN`, `-d=N`, `--depth N` and `--depth=N`; duplicate options keep the last value.
- `-T`, `--threads <THREADS>`: accepted and ignored (must be a positive integer). The scanner is
  single-threaded.
- `-n`, `--number-of-lines <NUMBER>`: display the `n` largest entries. Without `-n`, the row limit
  is the terminal height. Explicit `-n 0` shows no non-root rows.
- `-p`, `--full-paths`: show full paths instead of short names.
- `-s`, `--apparent-size`: use file length (`st_size`) instead of disk blocks (`st_blocks * 512`).
- `-r`, `--reverse`: print the tree upside down, biggest first.
- `-c`, `--no-colors`: disable colors. Output has no escape bytes.
- `-C`, `--force-colors`: force colors even when stdout is not a terminal.
- `--dim`: dim the percent bars and percentage column with SGR 2.
- `-b`, `--no-percent-bars`: hide percent bars and percentages.
- `-B`, `--bars-on-right`: draw percent bars on the right side of the name field.
- `-z`, `--min-size <MIN_SIZE>`: minimum size to include. Accepts bytes or `K`/`KB`/`Ki`/`KiB` and
  `M`, `G`, `T` suffixes (binary with `i`, decimal without `i` where applicable).
- `-R`, `--screen-reader`: removes bars and adds a depth column.
- `--skip-total`: omit the total row.
- `-f`, `--filecount`: show directory `size` as the number of child files.
- `-i`, `--ignore-hidden`: hide hidden files and directories.
- `-w`, `--terminal-width <WIDTH>`: output width, overriding terminal detection (positive integer).
- `-P`, `--no-progress`: accepted, no-op; tui-du emits no progress indicator.
- `-D`, `--only-dir`: show only directories.
- `-F`, `--only-file`: show only files, flattened as the largest files. Rejected together with `-D`.
- `-o`, `--output-format <FORMAT>`: `si`, `b`, `k`, `m`, `g`, `t`, `kb`, `mb`, `gb` or `tb`.
- `-S`, `--stack-size <STACK_SIZE>`: accepted and ignored (deprecated in dust).
- `-h`, `--help`: print usage and options, then exit 0.
- `-V`, `--version`: print `tui-du 0.1.3` and exit 0.
- `--`: end of options; following arguments are paths even if they start with `-`.
- `PATH...`: one or more files or directories (default `.`). Multiple paths share one virtual total
  root.

Arguments are processed strictly left to right; the first help or version option wins, the first
invalid argument exits 2 with a message on stderr, and bool short flags may be grouped (`-csp`).
Value options accept attached (`-d1`), equals (`-d=1`, `--depth=1`) and separated forms. Exit status
is 0 on success, 1 when a path does not exist, and 2 on invalid command line arguments.

A man page is installed as `usr/share/man/man1/tui-du.1` by the packages and Nix package.

## Dust parity

Baseline: dust 1.2.7 (`dust --version`, `dust --help`, local run 2026-12-31). Text output matches
dust byte-for-byte on 47 comparison cases, 0 failures, via
`python3 tools/compare_dust.py --tui-du bin/tui_du` (see [tools/README.md](tools/README.md) for
usage and known excluded deviations). Feature status, evidence and open items live in
[docs/parity.md](docs/parity.md).

Deliberate deterministic deviations from dust 1.2.7:

- Default row limit without `-n` is the terminal height; dust uses `max(20, height - 10)`. Explicit
  `-n 0` shows zero non-root rows; dust warns and still accepts it.
- A top-level symlink argument is not followed; dust follows top-level symlinks. Nested symlinks are
  never followed in both.
- Colors are deterministic: directories are bold blue (SGR `1;34`) over the padded name cell, the
  root total size cell is red (SGR `31`), other text is default, and `--dim` uses SGR 2 on bar
  interior and percent. Dust picks red size cells pseudo-randomly and dims bars with SGR `90m`.
- The parser is strict: invalid `-z`, `-T 0` and `-w 0` exit 2; dust warns, accepts or panics in
  some cases.
- Duplicate options: last value wins.
- No progress indicator is drawn; `-P` is accepted as a no-op.
- Narrow widths clip best effort (`-w 10`); dust panics on the same width.

## Visual validation

Clean text captures at 80x24 and raw color captures live in `docs/visual-parity/`; the comparison
method, exact commands, palette table and diff results are in
[docs/dust-visual-parity.md](docs/dust-visual-parity.md). Reproduce with:

    sh tools/make_visual_fixture.sh /tmp/visual-fixture
    python3 tools/pty_capture.py --cols 80 --rows 24 --seconds 1 \
      --out /tmp/dust.raw -- dust -P -c -s -w 80 /tmp/visual-fixture
    python3 tools/ansi_screen.py --cols 80 --rows 24 /tmp/dust.raw > /tmp/dust.txt
    python3 tools/pty_capture.py --cols 80 --rows 24 --seconds 1 \
      --out /tmp/tui-du.raw -- bin/tui_du -c -s -w 80 /tmp/visual-fixture
    python3 tools/ansi_screen.py --cols 80 --rows 24 /tmp/tui-du.raw > /tmp/tui-du.txt
    diff -u /tmp/dust.txt /tmp/tui-du.txt

## Tests

Python tooling and the dust comparison harness are checked by `just py-check` (ruff, format, mypy
strict, bandit and Hypothesis property tests) using pinned nixpkgs tools; shared tools, the
test-only pty bridge/capture filter, fuzz support and packaging scripts come from the sibling
`../tui-support` checkout pinned at signed tag `v0.1.3`
(`f1471131e8109ce74d516ffb589932c2bc0b499e`). S3a shared files shipped in `v0.1.1`; the S3b shared
tools and composite actions shipped in `v0.1.2`; S3c shipped in `v0.1.3` with Nix-pinned C audit
tools and native packaging (no Ruby/fpm).

`alr test` runs `tests/run_all.sh`, which builds the `tests/` crate, runs the headless AUnit suite,
builds `bin/tui_du` with the validation profile, builds the pty driver in `tests/interactive/` and
drives the binary through a pty against `tests/fixtures/tree`. `TUI_PROFILE=validation` is exported
so the linked `tui` library runs with its validation profile and contracts enabled.

- AUnit suite: 5 cases, 31 test routines: `Test_Calc` (6), `Test_Cli` (10), `Test_Scan` (5),
  `Test_Tree` (5), `Test_Render` (5).
- Pty integration: 34 checks covering default colors and reset, `-c`, `-b`, `-w 60`, `-d 1`, `-C`,
  piped output, `--version`, `--help`, invalid flags and missing paths.
- Snapshot goldens: 10 view pairs in `tests/snapshots/tui-du/` (text and SVG for default, no bars,
  bars on right, reverse, screen reader, only files, only dirs, full paths, skip total and width
  40), checked by `Test_Render.Test_Snapshots`. Regenerate with `UPDATE_SNAPSHOTS=1 alr test`; a
  mismatch prints a line diff and fails.
- Tool self-test: `python3 tools/test_ansi_screen.py` checks the ANSI screen parser
  deterministically.
- CLI scenarios: `just bbt` builds `bin/tui_du` and runs `bbt docs/cli-tests.md`; install bbt with
  `alr install bbt` and put `~/.alire/bin` on `PATH`, or build it from source.
- C shim security audit: `just c-audit` runs the shared `tools/c_audit.sh` symlink from
  `../tui-support` (pinned at signed tag `v0.1.3`, `f1471131e8109ce74d516ffb589932c2bc0b499e`) over
  `src/du_posix_c.c` and `tests/interactive/src/pty_bridge.c` (strict C11 compile, analyzers,
  ASan/UBSan harnesses, Valgrind on Linux and CBMC); CI runs the standalone
  `.github/workflows/c-audit.yml` through the shared `c-audit` composite action, which provisions
  all audit tools from the pinned nixpkgs revision via Nix (no apt packages). See
  [docs/development.md](docs/development.md) for scope and the canonical support audit notes.

### Fuzzing

`tests/fuzz/` holds pure Ada stdin harnesses for `Du_CLI.Parse` and the `Du_Calc` core: size and
format parsing, formatting for every format, percentages, bars, saturation, block costs, shade and
extent growth, digit and layout arithmetic, truncation, padding and depth shift. They compile the
app sources directly with
`-gnat2022 -gnatwa -gnatwe -gnato -gnatVa -gnata -gnaty3 -gnatyM79 -gnaty`, so every Pre/Post
contract runs, and the harnesses check the CLI Post conditions and key result ranges. Seeds and
AFL++ dictionaries live in `tests/fuzz/seeds/` and `tests/fuzz/dicts/`.

`just fuzz` runs `tests/fuzz/run_fuzz.sh`, a thin wrapper around the shared runner in
`../tui-support/fuzz/` (harness list, seeds and dictionaries stay in `tui-du`), which builds the
harnesses with `gprbuild`. On Linux the default runs `afl-fuzz -Q` (coverage-guided AFL++ QEMU mode)
for 20 seconds per harness, printing `edges_found`, `bitmap_cvg`, crashes and hangs and failing on
any crash or hang; `--dumb` uses AFL++ dumb mutation mode (`-n`) without QEMU. On macOS use
`just fuzz --smoke`, which runs every seed and empty input through the binaries without AFL;
`--dumb` falls back to the same smoke run. The Fuzz workflow runs the script with `--dumb` on
`ubuntu-latest` with Nix `gnat`, `gprbuild` and `aflplusplus`, because the QEMU fork server fails on
the GitHub runner, and uploads the tarred `fuzz-artifacts.tgz` logs and crashes as a single
artifact.

## SPARK proof

`Du_Calc` holds all size, percent, bar, format and layout arithmetic with `SPARK_Mode On` and
Pre/Post contracts. `prove.gpr` is the standalone proof project for that unit; the Prove CI workflow
runs `gnatprove -P prove.gpr --level=2 -j8 --timeout=5` with GNAT 15 and z3/cvc5, writes the summary
to the job summary and uploads `prove.log`. Run it locally with the same Nix shell command shown in
the workflow.

## Install

### Nix

    nix run github:izaac/tui-du/v0.1.3 -- <path>
    nix profile install github:izaac/tui-du/v0.1.3

Or add the flake as an input and use `packages.<system>.tui-du`. The Nix package installs the
canonical `bin/tui_du` binary plus the `tui-du` and short `tdu` alias symlinks, README, license and
man page.

### AppImage (Linux x86_64, non-NixOS)

Download `tui-du-<version>-x86_64.AppImage` from the GitHub Release and check it against
`SHA256SUMS`:

    chmod +x tui-du-*.AppImage
    ./tui-du-*.AppImage <path>

The AppImage is built on Ubuntu 20.04 (glibc 2.31 floor) and bundles the binary, man page and docs.
The desktop entry runs `tui-du` in a terminal. Without FUSE (containers, some distros, NixOS), run
`./tui-du-*.AppImage --appimage-extract-and-run <path>` or use `appimage-run` on NixOS. To use the
`tui-du` or `tdu` aliases directly, extract with `./tui-du-*.AppImage --appimage-extract` and run
`squashfs-root/usr/bin/tui-du` or `squashfs-root/usr/bin/tdu`.

### From source

Install with Alire from a source checkout:

    alr build --release
    alr install

The release workflows build deb, rpm, Slackware tgz, tarball and AppImage packages plus macOS
tarballs; every package installs `usr/bin/tui_du` with `usr/bin/tui-du` and `usr/bin/tdu` symlinks
and the man page `usr/share/man/man1/tui-du.1` (aliases are inside the AppDir after extraction). See
[docs/distribution.md](docs/distribution.md) for the pipeline. None of the names shadows `du` or
`dust`.

## CLI tools using the tui library

The `tui` library is developed against real command-line tools, each in its own repository:

- [tui-ping](https://github.com/izaac/tui-ping): live ping monitor with a braille line graph and
  running statistics, full-screen terminal lifecycle built on `Tui.Terminal`.
- [tui-du](https://github.com/izaac/tui-du): this repository, a dust-style disk usage viewer built
  on `Tui.Buffer`, `Tui.Style` and the ANSI backend.
- [tui-top](https://github.com/izaac/tui-top): interactive process and system monitor built on
  `Tui.Buffer`, `Tui.Widgets`, `Tui.Input` and the ANSI backend.
- `examples/hello` in the `tui` repository: minimal full-screen demo of the Terminal loop.

## License

MIT. See LICENSE-MIT.
