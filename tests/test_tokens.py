"""Tests for design-token checks. Run: python3 -m unittest discover -s tests"""
from __future__ import annotations

import importlib.util
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("check_tokens", ROOT / "tests/check_tokens.py")
ct = importlib.util.module_from_spec(spec)
sys.modules["check_tokens"] = ct
spec.loader.exec_module(ct)


class ContrastTest(unittest.TestCase):
    def test_black_on_white_is_21(self) -> None:
        self.assertAlmostEqual(ct.contrast("#000000", "#FFFFFF"), 21.0, places=2)

    def test_kat004_documented_ratios(self) -> None:
        self.assertAlmostEqual(ct.contrast("#F7F5FF", "#18152B"), 16.48, places=2)
        self.assertAlmostEqual(ct.contrast("#FFFFFF", "#FF6B5A"), 2.80, places=2)  # why coral never takes white text

    def test_all_token_pairs_pass(self) -> None:
        errors: list[str] = []
        ct.check_contrast(errors)
        self.assertEqual(errors, [])


class SpringTest(unittest.TestCase):
    def test_all_springs_settle_in_limit(self) -> None:
        errors: list[str] = []
        ct.check_springs(errors)
        self.assertEqual(errors, [])

    def test_underdamped_spring_is_slower_than_critical(self) -> None:
        self.assertGreater(ct.spring_settle_time(420, 0.3), ct.spring_settle_time(420, 0.9))


class HardCodedColourTest(unittest.TestCase):
    def test_pattern_catches_literals(self) -> None:
        for bad in ('var c = Color(1, 0, 0)', 'Color8(1,2,3)', 'Color.html("#fff")', 'x = "#6540C9"'):
            self.assertTrue(ct.HARD_CODED.search(bad), bad)

    def test_data_colour_exemption_is_narrow(self) -> None:
        self.assertTrue(ct.DATA_COLOUR.search("\treturn Color.html(hex)  # data-colour"))
        self.assertFalse(ct.DATA_COLOUR.search('\treturn Color.html("#FF0000")  # data-colour'))
        self.assertFalse(ct.DATA_COLOUR.search("\treturn Color.html(hex)"))

    def test_repository_has_none(self) -> None:
        errors: list[str] = []
        ct.check_hard_coded(errors)
        self.assertEqual(errors, [])


class StateContractTest(unittest.TestCase):
    def test_states_complete(self) -> None:
        errors: list[str] = []
        ct.check_states(errors)
        self.assertEqual(errors, [])


if __name__ == "__main__":
    unittest.main()
