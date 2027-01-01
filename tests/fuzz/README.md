# Fuzzing

Pure Ada stdin harnesses for the CLI parser and numeric core. They compile the app sources directly
without the `tui` dependency using validation switches
(`-gnat2022 -gnatwa -gnatwe -gnato -gnatVa -gnata -gnaty3 -gnatyM79 -gnaty`), so every Pre/Post
contract and assertion runs on every call.

## Harnesses

- `fuzz_du_cli`: decodes LF or NUL separated tokens (up to 32 arguments of 128 bytes) and calls
  `Du_CLI.Parse`, checking the `Bad_Args` and `Run` Post conditions, mutually exclusive only-dir and
  only-file, and version and help text. Seeds cover every short and long flag, attached and `=`
  values, grouped booleans, missing values, invalid numbers, sizes and formats.
- `fuzz_du_calc`: feeds raw bytes and size/format strings to the `Du_Calc` core. It derives values
  inside every Precondition range, including saturation and overflow boundaries for sizes, signed
  stat values and formatting, and checks Postconditions and key result ranges for `Parse_Size`,
  `Parse_Format`, `Format_Size` (every format), `Percent_Rounded`, `Bar_Solid`, `Add_Saturating`,
  `Block_Bytes`, costs, `Shade_For_Depth`, `Extent_Growth`, `Digit_Count`, all layout positions and
  budgets, truncation, padding, field width and depth shift.

## Seeds and dictionaries

`seeds/<harness>/` holds CLI flag combinations and errors, size suffixes and overflow edges, format
names, binary byte cycles, crafted boundary groups and long digit strings. `dicts/<harness>.dict`
holds AFL++ tokens for the same grammars.

## Running

    sh tests/fuzz/run_fuzz.sh --smoke
    sh tests/fuzz/run_fuzz.sh --seconds 20 --afl-out fuzz-out
    sh tests/fuzz/run_fuzz.sh --dumb --seconds 20
    sh tests/fuzz/run_fuzz.sh --harness fuzz_du_calc --no-build

Options are `--seconds N` (default 20 per harness), `--harness NAME`, `--afl-out DIR`, `--dumb`,
`--smoke` and `--no-build`. On Linux the default runs `afl-fuzz -Q` (coverage-guided AFL++ QEMU
mode); `--dumb` runs `afl-fuzz -n` (dumb mutation mode, no QEMU or `afl-qemu-trace` requirement).
Both set `AFL_SKIP_CPUFREQ`, `AFL_I_DONT_CARE_ABOUT_MISSING_CRASHES` and `AFL_NO_UI`, print
`edges_found`, `bitmap_cvg`, `crashes` and `hangs` from `fuzzer_stats`, and fail on crashes, hangs
or AFL failures. Output goes to a temporary directory that is cleaned on exit unless `--afl-out` is
given. On macOS, `--smoke` runs every seed and empty input through the binaries without AFL, and
`--dumb` falls back to the same smoke run. `just fuzz` wraps the script.

## CI

`.github/workflows/fuzz.yml` runs on pushes to main, pull requests, workflow dispatch and a weekly
schedule on `ubuntu-latest`. It installs Nix and runs the script with `gnat`, `gprbuild` and
`aflplusplus` using `--dumb` for 20 seconds per harness, because the AFL++ QEMU fork server fails on
the GitHub runner while coverage-guided QEMU mode remains the local Linux/plex default. Output is
tarred to `fuzz-artifacts.tgz` and uploaded as a single artifact.
