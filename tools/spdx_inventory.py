#!/usr/bin/env python3
"""Writes an SPDX 2.3 JSON inventory from tools/dependencies.json and fails if
a shipped component has a licence outside the KAT-003 s19 allowlist.

Usage: tools/spdx_inventory.py [output.spdx.json]
"""
from __future__ import annotations

import json
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHIPPED_ALLOWED = {"MIT", "Apache-2.0", "BSD-2-Clause", "BSD-3-Clause", "OFL-1.1", "Zlib"}


def spdx_id(name: str) -> str:
    return "SPDXRef-" + "".join(c if c.isalnum() else "-" for c in name)


def build(deps: dict, commit: str = "unknown") -> tuple[dict, list[str]]:
    errors: list[str] = []
    packages = []
    for comp in deps["components"]:
        if comp["shipped"] and comp["license"] not in SHIPPED_ALLOWED:
            errors.append(f"{comp['name']}: licence {comp['license']} is not allowed in the shipped app")
        packages.append({
            "SPDXID": spdx_id(comp["name"]),
            "name": comp["name"],
            "versionInfo": comp["version"],
            "downloadLocation": comp["source"],
            "licenseConcluded": comp["license"],
            "licenseDeclared": comp["license"],
            "copyrightText": "NOASSERTION",
            "filesAnalyzed": False,
            "comment": "shipped in app" if comp["shipped"] else "development and CI only",
        })
    doc = {
        "spdxVersion": "SPDX-2.3",
        "dataLicense": "CC0-1.0",
        "SPDXID": "SPDXRef-DOCUMENT",
        "name": f"KaToonT-{commit}",
        "documentNamespace": f"https://github.com/akinyemioyeniyi9-netizen/KaToonT/spdx/{commit}",
        "creationInfo": {
            "created": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "creators": ["Tool: tools/spdx_inventory.py"],
        },
        "packages": packages,
    }
    return doc, errors


def main() -> int:
    import os
    deps = json.loads((ROOT / "tools/dependencies.json").read_text(encoding="utf-8"))
    doc, errors = build(deps, os.environ.get("GITHUB_SHA", "local")[:12])
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/katoont.spdx.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {out} ({len(doc['packages'])} packages)")
    for e in errors:
        print("FAIL:", e)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
