"""Unit tests for the repository guard scripts. Run: python3 -m unittest discover tests"""
from __future__ import annotations

import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


net = load("check_no_network", ROOT / "tests/check_no_network.py")
spdx = load("spdx_inventory", ROOT / "tools/spdx_inventory.py")


class NetworkScanTest(unittest.TestCase):
    def scan_text(self, text: str, suffix: str = ".gd") -> list[str]:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / f"x{suffix}").write_text(text, encoding="utf-8")
            net.ROOT = root
            return net.scan(root, {suffix}, net.GODOT_TOKENS)

    def test_detects_http_request(self) -> None:
        self.assertEqual(len(self.scan_text("var r := HTTPRequest.new()\n")), 1)

    def test_detects_shell_open(self) -> None:
        self.assertEqual(len(self.scan_text('OS.shell_open("https://example.com")\n')), 1)

    def test_ignores_similar_names(self) -> None:
        self.assertEqual(self.scan_text("var my_HTTPRequestCount := 1\n"), [])

    def test_repository_is_clean(self) -> None:
        net.ROOT = ROOT
        self.assertEqual(net.main(), 0)


class SpdxTest(unittest.TestCase):
    def test_rejects_gpl_in_shipped_app(self) -> None:
        deps = {"components": [{"name": "X", "version": "1", "license": "GPL-3.0-only",
                                "shipped": True, "source": "https://example.com"}]}
        _, errors = spdx.build(deps)
        self.assertEqual(len(errors), 1)

    def test_allows_gpl_tool_not_shipped(self) -> None:
        deps = {"components": [{"name": "X", "version": "1", "license": "GPL-3.0-only",
                                "shipped": False, "source": "https://example.com"}]}
        _, errors = spdx.build(deps)
        self.assertEqual(errors, [])

    def test_document_is_spdx_2_3(self) -> None:
        deps = {"components": [{"name": "Godot Engine", "version": "4.8", "license": "MIT",
                                "shipped": True, "source": "https://example.com"}]}
        doc, _ = spdx.build(deps)
        self.assertEqual(doc["spdxVersion"], "SPDX-2.3")
        self.assertEqual(doc["packages"][0]["SPDXID"], "SPDXRef-Godot-Engine")


if __name__ == "__main__":
    unittest.main()
