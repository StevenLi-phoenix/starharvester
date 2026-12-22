#!/usr/bin/env python3
"""Writes every SVG in assets/. Run after editing the drawings; commit the output."""
import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import buildings  # noqa: E402
import items  # noqa: E402
import ui_icons  # noqa: E402

ASSETS = Path(__file__).resolve().parents[2] / "assets"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if assets/ is out of date")
    args = parser.parse_args()
    files = {**items.build(), **buildings.build(), **ui_icons.build()}
    stale = []
    for name, content in files.items():
        path = ASSETS / name
        if path.exists() and path.read_text() == content:
            continue
        if args.check:
            stale.append(name)
            continue
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)
    if stale:
        print("stale art: " + ", ".join(stale), file=sys.stderr)
        return 1
    print(f"{len(files)} drawings ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
