import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from tools.check_validation_report import validate_report


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "tools/check_validation_report.py"


class ReportValidatorTests(unittest.TestCase):
    def valid_report(self):
        return {
            "schema_version": 2,
            "status": "passed",
            "scope": "public V31 synthetic Metal validation; no game integration or FPS claim",
            "source_provenance": {
                "manifest_entries": 63,
                "source_sha256": {name: "a" * 64 for name in (
                    "NativeEngine.h", "NativeEngine.m", "validate.m",
                    "resource-contract.m", "ordering-contract.m")},
            },
            "compilation": {
                "v31": "passed",
                "resource_contract": "passed",
                "ordering_contract": "passed",
            },
            "synthetic_output": {
                "v31_exact_words": {"matched": 256, "total": 256},
                "resource_contract": "passed",
                "resource_contract_iterations": 32,
            },
            "synchronization": {
                "ordering_contract": "passed",
                "intermediate_cpu_waits": 0,
            },
            "metal_api_validation": True,
            "timing_seconds": {name: 0.2 for name in (
                "python-tests", "toolchain", "build", "metal", "resource-contract-build",
                "resource-contract", "ordering-contract-build", "ordering-contract")},
            "steps": [{"name": name, "status": "passed", "returncode": 0, "seconds": 0.2}
                      for name in ("python-tests", "toolchain", "build", "metal",
                                   "resource-contract-build", "resource-contract",
                                   "ordering-contract-build", "ordering-contract")],
        }

    def test_valid_synthetic_report_is_accepted(self):
        with tempfile.TemporaryDirectory() as directory:
            report = Path(directory) / "summary.json"
            report.write_text(json.dumps(self.valid_report()))
            result = subprocess.run([sys.executable, str(SCRIPT), str(report)],
                                    text=True, stdout=subprocess.PIPE,
                                    stderr=subprocess.STDOUT)
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("VALID", result.stdout)

    def test_non_object_and_incomplete_provenance_are_rejected(self):
        for value in (None, [], "passed", 1):
            with self.subTest(value=value), self.assertRaises(ValueError):
                validate_report(value)
        for value in ({}, {"validate.m": "abc"}, {"validate.m": "a" * 64}):
            report = self.valid_report()
            report["source_provenance"]["source_sha256"] = value
            with self.subTest(hashes=value), self.assertRaises(ValueError):
                validate_report(report)
        for value in (0, -1, True, 63.0):
            report = self.valid_report()
            report["source_provenance"]["manifest_entries"] = value
            with self.subTest(count=value), self.assertRaises(ValueError):
                validate_report(report)

    def test_wrong_numeric_types_and_overclaims_are_rejected(self):
        mutations = (
            ("schema_version", 2.0), ("status", "failed"), ("scope", "live gameplay"),
            ("metal_api_validation", False), ("metal_api_validation", 1),
        )
        for field, value in mutations:
            report = self.valid_report()
            report[field] = value
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                validate_report(report)
        for field, value in (("v31_exact_words", {"matched": 256.0, "total": 256}),
                             ("resource_contract_iterations", 32.0)):
            report = self.valid_report()
            report["synthetic_output"][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                validate_report(report)
        report = self.valid_report()
        report["synchronization"]["intermediate_cpu_waits"] = False
        with self.assertRaises(ValueError):
            validate_report(report)

    def test_missing_failed_duplicate_or_inconsistent_steps_are_rejected(self):
        for mutation in ("missing", "failed", "duplicate", "returncode", "timing"):
            report = self.valid_report()
            if mutation == "missing":
                report["steps"].pop()
            elif mutation == "duplicate":
                report["steps"].append(dict(report["steps"][0]))
            elif mutation == "failed":
                report["steps"][0]["status"] = "failed"
            elif mutation == "returncode":
                report["steps"][0]["returncode"] = 1
            else:
                report["steps"][0]["seconds"] = 0.3
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                validate_report(report)

    def test_missing_or_invalid_timings_are_rejected(self):
        for value in ({}, {"metal": 0.2}):
            report = self.valid_report()
            report["timing_seconds"] = value
            with self.subTest(timing=value), self.assertRaises(ValueError):
                validate_report(report)
        for value in (True, -1, float("nan"), float("inf"), "0.2"):
            report = self.valid_report()
            report["timing_seconds"]["metal"] = value
            with self.subTest(value=value), self.assertRaises(ValueError):
                validate_report(report)

    def test_invalid_cli_input_fails_without_traceback(self):
        with tempfile.TemporaryDirectory() as directory:
            report = Path(directory) / "summary.json"
            for content in ("null", "[]", '{"status":', "true"):
                report.write_text(content)
                result = subprocess.run([sys.executable, str(SCRIPT), str(report)],
                                        text=True, capture_output=True)
                with self.subTest(content=content):
                    self.assertNotEqual(result.returncode, 0)
                    self.assertNotIn("Traceback", result.stderr)


if __name__ == "__main__":
    unittest.main()
