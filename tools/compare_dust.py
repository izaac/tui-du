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

from __future__ import annotations

import argparse
import difflib
import os
import shutil
import subprocess  # nosec B404
import tempfile
from pathlib import Path
from typing import TYPE_CHECKING, Final, NoReturn

if TYPE_CHECKING:
    from collections.abc import Sequence

DUST_VERSION: Final = "Dust 1.2.7"
DEFAULT_WIDTH: Final = 80
RUN_TIMEOUT_SECONDS: Final = 60
VERSION_TIMEOUT_SECONDS: Final = 10
EXPECTED_CASES: Final = 47
KNOWN_DEVIATIONS: Final = (
    "default row limit without -n (tui-du uses terminal height, dust uses max(20, height - 10))",
    "explicit -n 0 (tui-du shows no non-root rows, dust warns and still accepts it)",
    "top-level symlink argument not followed (tui-du does not follow it, dust does)",
    "strict parser errors vs dust warnings or panics (for example -z bad, -T 0, -w 0)",
    "-w 10 narrow clip vs dust panic",
    (
        "color palette and --dim SGR differences (dust pseudo-random red size cells "
        "and SGR 90 bars, tui-du fixed palette and SGR 2)"
    ),
)


def fatal(message: str) -> NoReturn:
    """Exit nonzero with a deterministic error message."""
    text = f"error: {message}"
    raise SystemExit(text)


def write_file(root: Path, rel: str, size: int, byte: bytes) -> None:
    """Write a deterministic fixture file under root/rel."""
    path = root / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(byte * size)


def build_fixture(base: Path) -> Path:
    """Create the deterministic fixture tree under base/fixture.

    The fixture keeps the total displayed row count at or below dust's default
    20-row limit so the default case (no -n) is comparable. File bytes and
    sizes are fixed; no wall-clock or random content is used.
    """
    root = base / "fixture"
    root.mkdir()

    write_file(root, ".hidden", 500, b"h")
    write_file(root, "alpha.txt", 4000, b"a")
    write_file(root, "beta.bin", 12000, b"b")
    write_file(root, "other/eps.txt", 1000, b"e")
    write_file(root, "sub/gamma.log", 7000, b"g")
    write_file(root, "sub/deep/delta.dat", 2000, b"d")
    write_file(root, "tie/a.txt", 3000, b"t")
    write_file(root, "tie/b.txt", 3000, b"u")

    (root / "empty").mkdir()

    # Nested symlink: both programs must not follow it in the walk.
    (root / "sub" / "link_alpha").symlink_to("../alpha.txt")

    # Deep directory chain with a small fixed-size leaf.
    chain = root / "chain"
    (chain / "level1" / "level2").mkdir(parents=True)
    write_file(root, "chain/level1/level2/leaf.dat", 1234, b"y")

    return root


def make_cases(root: Path) -> list[tuple[str, list[str]]]:
    """Return (name, argv suffix) pairs. Every case includes -c (text mode)."""
    root_str = str(root)

    def c(*args: str, width: int = DEFAULT_WIDTH, root_path: str = root_str) -> list[str]:
        """Build a text-mode case argv with fixed width and root path."""
        return ["-c", "-s", "-w", str(width), *args, root_path]

    single_file = str(root / "alpha.txt")
    other = str(root / "other")
    tie = str(root / "tie")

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
    cases.extend(
        (f"output format -o {fmt}", c("-o", fmt))
        for fmt in ("si", "b", "k", "m", "g", "kb", "mb", "gb", "tb")
    )
    cases.extend((f"width -w {width}", c(width=width)) for width in (40, 60, 120))
    cases += [
        ("combo -c -s -b -w 60", ["-c", "-s", "-b", "-w", "60", root_str]),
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
        ("blocks -c -w 80", ["-c", "-w", "80", root_str]),
        ("blocks -c -w 80 -b", ["-c", "-w", "80", "-b", root_str]),
        ("blocks -c -w 80 -R", ["-c", "-w", "80", "-R", root_str]),
        ("blocks -c -w 80 -n 3", ["-c", "-w", "80", "-n", "3", root_str]),
        ("blocks -c -w 80 --skip-total", ["-c", "-w", "80", "--skip-total", root_str]),
    ]
    return cases


def tool_commands(
    dust_bin: str,
    tui_bin: str,
    tui_args: list[str],
) -> tuple[list[str], list[str]]:
    """Build the dust and tui-du argv lists for one comparison case."""
    return [dust_bin, "-P", *tui_args], [tui_bin, *tui_args]


def check_dust() -> str:
    """Validate the dust version on PATH and return its resolved path."""
    dust = shutil.which("dust")
    if dust is None:
        fatal("dust 1.2.7 not found on PATH (install dust 1.2.7 and retry)")
    try:
        result = subprocess.run(  # nosec B603
            [dust, "--version"],
            capture_output=True,
            text=True,
            timeout=VERSION_TIMEOUT_SECONDS,
            check=False,
        )
    except (OSError, subprocess.SubprocessError) as exc:
        fatal(f"could not run dust: {exc}")
    version = result.stdout.strip()
    if version != DUST_VERSION:
        fatal(
            f"dust 1.2.7 required, found {version!r}; this harness compares against {DUST_VERSION}"
        )
    return dust


def check_tui_du(path: str) -> str:
    """Validate the tui-du executable path and return it absolute."""
    candidate = Path(path)
    if not candidate.is_file() or not os.access(path, os.X_OK):
        fatal(f"tui-du binary not found or not executable: {path}")
    return str(candidate.resolve())


def run(command: list[str]) -> subprocess.CompletedProcess[bytes]:
    """Run one comparison command with captured bytes and a timeout."""
    return subprocess.run(  # nosec B603
        command,
        capture_output=True,
        timeout=RUN_TIMEOUT_SECONDS,
        check=False,
    )


def report_case(
    name: str,
    dust_bin: str,
    tui_bin: str,
    tui_args: list[str],
) -> bool:
    """Run and report one comparison case, returning True on exact match."""
    dust_cmd, tui_cmd = tool_commands(dust_bin, tui_bin, tui_args)
    try:
        dust_res = run(dust_cmd)
        tui_res = run(tui_cmd)
    except (OSError, subprocess.SubprocessError) as exc:
        print(f"FAIL  {name} (run error: {exc})")
        return False
    same = dust_res.returncode == tui_res.returncode and dust_res.stdout == tui_res.stdout
    if same:
        print(f"PASS  {name}")
        return True
    print(f"FAIL  {name} (dust exit {dust_res.returncode}, tui-du exit {tui_res.returncode})")
    dust_text = dust_res.stdout.decode("utf-8", errors="replace").splitlines()
    tui_text = tui_res.stdout.decode("utf-8", errors="replace").splitlines()
    for line in difflib.unified_diff(
        dust_text, tui_text, fromfile="dust", tofile="tui-du", lineterm=""
    ):
        print("  " + line)
    if dust_res.stderr:
        print("  dust stderr: " + dust_res.stderr.decode("utf-8", errors="replace").strip())
    if tui_res.stderr:
        print("  tui-du stderr: " + tui_res.stderr.decode("utf-8", errors="replace").strip())
    return False


def main(argv: Sequence[str] | None = None) -> int:
    """Run the dust comparison harness command line."""
    repo_root = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(
        description="Compare dust 1.2.7 and tui-du stdout bytes and exit codes."
    )
    parser.add_argument(
        "--tui-du",
        default=os.environ.get("TUI_DU", str(repo_root / "bin" / "tui_du")),
        help="path to the tui-du binary (default: $TUI_DU or bin/tui_du)",
    )
    args = parser.parse_args(argv)

    dust_bin = check_dust()
    tui_bin = check_tui_du(args.tui_du)

    passed = 0
    failed = 0
    with tempfile.TemporaryDirectory(prefix="tui-du-compare-") as tmp:
        root = build_fixture(Path(tmp))
        cases = make_cases(root)
        for name, tui_args in cases:
            if report_case(name, dust_bin, tui_bin, tui_args):
                passed += 1
            else:
                failed += 1

    print("known deviations (not compared):")
    for item in KNOWN_DEVIATIONS:
        print("- " + item)
    print(f"cases={passed + failed} pass={passed} fail={failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
