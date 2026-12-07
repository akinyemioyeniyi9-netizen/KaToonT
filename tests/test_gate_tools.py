"""Unit tests for the PR-08 gate-evidence tools. Run: python3 -m unittest discover tests"""
from __future__ import annotations

import copy
import importlib.util
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


gates = load("gate_evidence", ROOT / "tools/gate_evidence.py")
strace = load("check_strace_network", ROOT / "tools/check_strace_network.py")
size = load("measure_size", ROOT / "tools/measure_size.py")


class GateEvidenceTest(unittest.TestCase):
    def test_committed_file_is_valid_and_lock_is_blocked(self) -> None:
        doc = gates.load()
        self.assertEqual(gates.validate(doc), [])
        ok, blockers = gates.lock_verdict(doc)
        self.assertFalse(ok)
        self.assertEqual(len(blockers), 10)

    def test_pass_without_evidence_is_rejected(self) -> None:
        doc = copy.deepcopy(gates.load())
        doc["gates"][0]["status"] = "PASS"
        errors = gates.validate(doc)
        self.assertTrue(any("G01: PASS needs 'device_os'" in e for e in errors))
        self.assertTrue(any("cannot list missing" in e for e in errors))

    def test_not_tested_must_say_what_is_missing(self) -> None:
        doc = copy.deepcopy(gates.load())
        doc["gates"][2]["missing"] = []
        self.assertTrue(any("G03: NOT TESTED must say" in e for e in gates.validate(doc)))

    def test_g10_cannot_pass_first(self) -> None:
        doc = copy.deepcopy(gates.load())
        g = doc["gates"][9]
        g["status"] = "PASS"
        g["missing"] = []
        for k in gates.PASS_FIELDS:
            g[k] = "x"
        self.assertTrue(any("G10 cannot pass" in e for e in gates.validate(doc)))

    def test_all_pass_unblocks_lock(self) -> None:
        doc = copy.deepcopy(gates.load())
        for g in doc["gates"]:
            g["status"] = "PASS"
            g["missing"] = []
            for k in gates.PASS_FIELDS:
                g[k] = "x"
        self.assertEqual(gates.validate(doc), [])
        self.assertTrue(gates.lock_verdict(doc)[0])


class StraceTest(unittest.TestCase):
    def test_unix_and_loopback_are_fine(self) -> None:
        log = (
            'connect(3, {sa_family=AF_UNIX, sun_path="/tmp/.X11-unix/X99"}, 20) = 0\n'
            'connect(4, {sa_family=AF_INET, sin_port=htons(80), sin_addr=inet_addr("127.0.0.1")}, 16) = 0\n'
            'connect(5, {sa_family=AF_INET6, sin6_port=htons(80), sin6_addr=inet_pton(AF_INET6, "::1"), sin6_scope_id=0}, 28) = 0\n'
        )
        self.assertEqual(strace.violations(log), [])

    def test_public_address_is_caught(self) -> None:
        log = 'connect(4, {sa_family=AF_INET, sin_port=htons(443), sin_addr=inet_addr("93.184.216.34")}, 16) = -1\n'
        self.assertEqual(len(strace.violations(log)), 1)

    def test_unparseable_inet_line_fails_closed(self) -> None:
        self.assertEqual(len(strace.violations("sendto(3, ..., {sa_family=AF_INET, ...}, 16) = 5\n")), 1)


class SizeTest(unittest.TestCase):
    def test_report_and_budget(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            pkg = Path(tmp) / "app.apk"
            with zipfile.ZipFile(pkg, "w", zipfile.ZIP_DEFLATED) as z:
                z.writestr("assets/big.bin", b"\0" * 5_000_000)
                z.writestr("small.txt", "hi")
            report = size.measure(pkg)
            self.assertEqual(report["uncompressed_bytes"], 5_000_002)
            self.assertEqual(report["largest"][0]["name"], "assets/big.bin")
            self.assertTrue(size.within_budget(report))
            report["uncompressed_bytes"] = size.BUDGET_BYTES + 1
            self.assertFalse(size.within_budget(report))


if __name__ == "__main__":
    unittest.main()
