#!/usr/bin/env python3
"""Deterministic Hypothesis property tests for compare_dust helpers."""

from __future__ import annotations

import sys
from datetime import timedelta
from pathlib import Path
from typing import Final

from hypothesis import given, settings
from hypothesis import strategies as st

sys.dont_write_bytecode = True
TOOLS_DIR: Final = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))

import compare_dust  # noqa: E402

MAX_EXAMPLES: Final = 20
DEADLINE: Final = timedelta(milliseconds=1000)
SETTINGS: Final = settings(
    max_examples=MAX_EXAMPLES,
    deadline=DEADLINE,
    derandomize=True,
)


class PropertyFailureError(RuntimeError):
    """Raised when a property check fails."""


def expect(condition: bool, message: str) -> None:
    """Raise PropertyFailureError when a property check fails."""
    if not condition:
        raise PropertyFailureError(message)


@SETTINGS
@given(root_name=st.text(alphabet="abc-_ 0123456789", min_size=1, max_size=20))
def property_make_cases(root_name: str) -> None:
    """Keep the case matrix fixed size with unique names and deterministic argv."""
    root = Path("case-root") / root_name
    cases = compare_dust.make_cases(root)
    expect(
        len(cases) == compare_dust.EXPECTED_CASES,
        f"expected {compare_dust.EXPECTED_CASES} cases, got {len(cases)}",
    )
    names = [name for name, _ in cases]
    expect(len(names) == len(set(names)), "case names must be unique")
    expect(all(name for name in names), "case names must be non-empty")
    expect(
        all(args and all(isinstance(arg, str) for arg in args) for _, args in cases),
        "every case must have string argv arguments",
    )
    again = compare_dust.make_cases(root)
    expect(cases == again, "case matrix must be deterministic")


@SETTINGS
@given(
    dust_bin=st.text(min_size=1, max_size=30),
    tui_bin=st.text(min_size=1, max_size=30),
    args=st.lists(st.text(max_size=15), max_size=8),
)
def property_tool_commands(
    dust_bin: str,
    tui_bin: str,
    args: list[str],
) -> None:
    """Keep the -P prefix and shared arguments in tool commands."""
    dust_cmd, tui_cmd = compare_dust.tool_commands(dust_bin, tui_bin, args)
    expect(dust_cmd == [dust_bin, "-P", *args], "dust command mismatch")
    expect(tui_cmd == [tui_bin, *args], "tui-du command mismatch")


PROPERTIES: Final = (
    property_make_cases,
    property_tool_commands,
)


def main() -> int:
    """Run every property test."""
    for prop in PROPERTIES:
        prop()
    print(f"PROPERTY PASS: {len(PROPERTIES)} properties")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
