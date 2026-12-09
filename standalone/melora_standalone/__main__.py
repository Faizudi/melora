"""CLI entry point for Melora Standalone."""

import sys

from . import __version__
from .app import run

HELP_TEXT = f"""Melora Standalone v{__version__}

Usage: melora-standalone [OPTIONS]

Options:
  --toggle           Show or hide the floating widget (single-instance)
  --show             Show the floating widget
  --player <name>    Target a specific MPRIS player (e.g. spotify)
  --quit             Quit the running Melora instance
  -h, --help         Show this help message and exit
"""


def main() -> int:
    if "-h" in sys.argv[1:] or "--help" in sys.argv[1:]:
        print(HELP_TEXT, end="")
        return 0
    return run(sys.argv)


if __name__ == "__main__":
    raise SystemExit(main())
