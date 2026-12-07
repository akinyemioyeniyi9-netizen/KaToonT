#!/usr/bin/env python3
"""Install-size report for gate G07 and AC-F13.7 (installed size <= 400 MB).

Usage: tools/measure_size.py <app.apk|app.ipa> [--json out.json]
Reports the package size, the uncompressed size (an upper bound for install
size), and the 15 largest entries. Fails when the uncompressed size is over
the 400 MB budget. A package is not an installed app: on-device install size
is still measured on a device.
"""
from __future__ import annotations

import json
import sys
import zipfile
from pathlib import Path

BUDGET_BYTES = 400 * 1024 * 1024


def measure(path: Path) -> dict:
    with zipfile.ZipFile(path) as z:
        infos = z.infolist()
    biggest = sorted(infos, key=lambda i: i.file_size, reverse=True)[:15]
    return {
        "package": path.name,
        "package_bytes": path.stat().st_size,
        "uncompressed_bytes": sum(i.file_size for i in infos),
        "entries": len(infos),
        "budget_bytes": BUDGET_BYTES,
        "largest": [{"name": i.filename, "bytes": i.file_size, "compressed": i.compress_size} for i in biggest],
    }


def within_budget(report: dict) -> bool:
    return report["uncompressed_bytes"] <= report["budget_bytes"]


def mb(n: int) -> str:
    return f"{n / 1048576:.1f} MB"


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__, file=sys.stderr)
        return 2
    report = measure(Path(argv[0]))
    print(f"{report['package']}: package {mb(report['package_bytes'])}, uncompressed {mb(report['uncompressed_bytes'])} "
          f"of {mb(BUDGET_BYTES)} budget, {report['entries']} entries")
    for e in report["largest"]:
        print(f"  {mb(e['bytes']):>10}  {e['name']}")
    if "--json" in argv:
        Path(argv[argv.index("--json") + 1]).write_text(json.dumps(report, indent=2), encoding="utf-8")
    if not within_budget(report):
        print("FAIL: over the 400 MB budget", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
