#!/usr/bin/env python3
"""Deterministic dust 1.2.7 vs tui-du comparison harness.

Builds a fresh fixture tree in a temporary directory, runs dust and tui-du
over the same argument matrix (stdout bytes plus exit code), prints one
PASS/FAIL line per case, removes the fixture tree in a finally block, and
exits nonzero if any compared case fails.

Usage:
    python3 tools/compare_dust.py [--tui-du PATH]

dust 1.2.7 must be on PATH and a built tui-du binary is used (--tui-du
defaults to $TUI_DU or bin/tui_du). The harness creates a deterministic fixture
tree in a fresh temp directory, removes it in a finally block, runs a fixed
argument matrix, and exits nonzero on any mismatch; its current result is 47
comparison cases, 0 failures, via python3 tools/compare_dust.py. Known
deterministic deviations (default row limit without -n, explicit -n 0,
top-level symlink arguments, strict parser errors, -w 10, color palette and
--dim SGR) are listed by the harness and are not compared.
"""

import argparse
import difflib
import os
import shutil
import subprocess
import sys
import tempfile

DUST_VERSION = "Dust 1.2.7"

# Known deterministic deviations that are intentionally not compared.
KNOWN_DEVIATIONS = [
    "default row limit without -n (tui-du uses terminal height, dust uses max(20, height - 10))",
    "explicit -n 0 (tui-du shows no non-root rows, dust warns and still accepts it)",
    "top-level symlink argument not followed (tui-du does not follow it, dust does)",
    "strict parser errors vs dust warnings or panics (for example -z bad, -T 0, -w 0)",
    "-w 10 narrow clip vs dust panic",
    "color palette and --dim SGR differences (dust pseudo-random red size cells and SGR 90 bars, tui-du fixed palette and SGR 2)",
]


def write_file(root, rel, size, byte):
    path = os.path.join(root, rel)
    parent = os.path.dirname(path)
    if parent:
        os.makedirs(parent, exist_ok=True)
    data = byte * size
    with open(path, "wb") as handle:
        handle.write(data)


def build_fixture(base):
    """Create the deterministic fixture tree under base/fixture.

    The fixture keeps the total displayed row count at or below dust's default
    20-row limit so the default case (no -n) is comparable. File bytes and
    sizes are fixed; no wall-clock or random content is used.
    """
    root = os.path.join(base, "fixture")
    os.makedirs(root)

    write_file(root, ".hidden", 500, b"h")
    write_file(root, "alpha.txt", 4000, b"a")
    write_file(root, "beta.bin", 12000, b"b")
    write_file(root, "other/eps.txt", 1000, b"e")
    write_file(root, "sub/gamma.log", 7000, b"g")
    write_file(root, "sub/deep/delta.dat", 2000, b"d")
    write_file(root, "tie/a.txt", 3000, b"t")
    write_file(root, "tie/b.txt", 3000, b"u")

    os.makedirs(os.path.join(root, "empty"))

    # Nested symlink: both programs must not follow it in the walk.
    os.symlink("../alpha.txt", os.path.join(root, "sub", "link_alpha"))

    # Deep directory chain with a small fixed-size leaf.
    chain = os.path.join(root, "chain")
    os.makedirs(os.path.join(chain, "level1", "level2"))
    write_file(root, "chain/level1/level2/leaf.dat", 1234, b"y")

    return root


def make_cases(root):
    """Return (name, argv suffix) pairs. Every case includes -c (text mode)."""

    def c(*args, width=80, root_path=root):
        return ["-c", "-s", "-w", str(width)] + list(args) + [root_path]

    single_file = os.path.join(root, "alpha.txt")
    other = os.path.join(root, "other")
    tie = os.path.join(root, "tie")

    cases = [
        ("default -c -s -w 80", c()),
        ("depth -d 0", c("-d", "0")),
        ("depth -d 1", c("-d", "1")),
        ("depth -d 2", c("-d", "2")),
        ("lines -n 1", c("-n", "1")),
        ("lines -n 3", c("-n", "3")),
        ("full paths -p", c("-p")),
        ("no percent bars -b", c("-b")),
        ("bars on right -B", c("-B")),
        ("min size -z 5000", c("-z", "5000")),
        ("min size -z 1K", c("-z", "1K")),
        ("skip total --skip-total", c("--skip-total")),
        ("only dir -D", c("-D")),
        ("only file -F", c("-F")),
        ("ignore hidden -i", c("-i")),
        ("reverse -r", c("-r")),
        ("screen reader -R", c("-R")),
        ("screen reader -R --skip-total", c("-R", "--skip-total")),
        ("filecount -f", c("-f")),
    ]
    for fmt in ("si", "b", "k", "m", "g", "kb", "mb", "gb", "tb"):
        cases.append(("output format -o " + fmt, c("-o", fmt)))
    for width in (40, 60, 120):
        cases.append(("width -w " + str(width), c(width=width)))
    cases += [
        ("combo -c -s -b -w 60", ["-c", "-s", "-b", "-w", "60", root]),
        ("combo -c -s -B -r", c("-B", "-r")),
        ("combo -p -R", c("-p", "-R")),
        ("combo -b --skip-total", c("-b", "--skip-total")),
        ("combo -D -r", c("-D", "-r")),
        ("combo -f -n 3", c("-f", "-n", "3")),
        ("combo -z 5000 -r", c("-z", "5000", "-r")),
        ("combo -s -w 100 -p", c("-p", width=100)),
    ]
    # Two-path roots and a single-file argument.
    cases += [
        ("two paths root", ["-c", "-s", "-w", "80", tie, other]),
        ("two paths -p", ["-c", "-s", "-w", "80", "-p", tie, other]),
        ("single file arg", ["-c", "-s", "-w", "80", single_file]),
    ]
    # Default block mode (no -s), including a few option variants.
    cases += [
        ("blocks -c -w 80", ["-c", "-w", "80", root]),
        ("blocks -c -w 80 -b", ["-c", "-w", "80", "-b", root]),
        ("blocks -c -w 80 -R", ["-c", "-w", "80", "-R", root]),
        ("blocks -c -w 80 -n 3", ["-c", "-w", "80", "-n", "3", root]),
        ("blocks -c -w 80 --skip-total", ["-c", "-w", "80", "--skip-total", root]),
    ]
    return cases


def check_dust():
    dust = shutil.which("dust")
    if dust is None:
        sys.exit("error: dust 1.2.7 not found on PATH (install dust 1.2.7 and retry)")
    try:
        result = subprocess.run(
            [dust, "--version"], capture_output=True, text=True, timeout=10
        )
    except (OSError, subprocess.SubprocessError) as exc:
        sys.exit("error: could not run dust: %s" % exc)
    version = result.stdout.strip()
    if version != DUST_VERSION:
        sys.exit(
            "error: dust 1.2.7 required, found %r; this harness compares against %s"
            % (version, DUST_VERSION)
        )
    return dust


def check_tui_du(path):
    if not os.path.isfile(path) or not os.access(path, os.X_OK):
        sys.exit("error: tui-du binary not found or not executable: %s" % path)
    return os.path.abspath(path)


def run(command):
    return subprocess.run(command, capture_output=True, timeout=60)


def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    parser = argparse.ArgumentParser(
        description="Compare dust 1.2.7 and tui-du stdout bytes and exit codes."
    )
    parser.add_argument(
        "--tui-du",
        default=os.environ.get("TUI_DU", os.path.join(repo_root, "bin", "tui_du")),
        help="path to the tui-du binary (default: $TUI_DU or bin/tui_du)",
    )
    args = parser.parse_args()

    dust_bin = check_dust()
    tui_bin = check_tui_du(args.tui_du)

    base = tempfile.mkdtemp(prefix="tui-du-compare-")
    passed = 0
    failed = 0
    try:
        root = build_fixture(base)
        cases = make_cases(root)
        for name, tui_args in cases:
            dust_cmd = [dust_bin, "-P"] + tui_args
            tui_cmd = [tui_bin] + tui_args
            try:
                dust_res = run(dust_cmd)
                tui_res = run(tui_cmd)
            except (OSError, subprocess.SubprocessError) as exc:
                failed += 1
                print("FAIL  %s (run error: %s)" % (name, exc))
                continue
            same = (
                dust_res.returncode == tui_res.returncode
                and dust_res.stdout == tui_res.stdout
            )
            if same:
                passed += 1
                print("PASS  %s" % name)
                continue
            failed += 1
            print(
                "FAIL  %s (dust exit %d, tui-du exit %d)"
                % (name, dust_res.returncode, tui_res.returncode)
            )
            dust_text = dust_res.stdout.decode("utf-8", errors="replace").splitlines()
            tui_text = tui_res.stdout.decode("utf-8", errors="replace").splitlines()
            for line in difflib.unified_diff(
                dust_text, tui_text, fromfile="dust", tofile="tui-du", lineterm=""
            ):
                print("  " + line)
            if dust_res.stderr:
                print(
                    "  dust stderr: "
                    + dust_res.stderr.decode("utf-8", errors="replace").strip()
                )
            if tui_res.stderr:
                print(
                    "  tui-du stderr: "
                    + tui_res.stderr.decode("utf-8", errors="replace").strip()
                )
    finally:
        shutil.rmtree(base, ignore_errors=True)

    print("known deviations (not compared):")
    for item in KNOWN_DEVIATIONS:
        print("- " + item)
    print("cases=%d pass=%d fail=%d" % (passed + failed, passed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
