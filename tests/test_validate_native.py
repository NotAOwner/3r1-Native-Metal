"""Runner failure checks use synthetic files and real short-lived subprocesses."""
import contextlib
import hashlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

from tools import validate_native as runner


class ValidationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="native validation ")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.steps = []
        stack = contextlib.ExitStack()
        self.addCleanup(stack.close)
        stack.enter_context(contextlib.redirect_stdout(io.StringIO()))
        stack.enter_context(contextlib.redirect_stderr(io.StringIO()))

    def manifest(self, payload=b"original"):
        (self.root / "native").mkdir()
        (self.root / "native/source.m").write_bytes(payload)
        (self.root / "reports").mkdir()
        (self.root / "reports/source-manifest.json").write_text(json.dumps([
            {"path": "native/source.m", "bytes": 8,
             "sha256": hashlib.sha256(b"original").hexdigest()}
        ]))

    def test_manifest_matches(self):
        self.manifest()
        self.assertEqual(runner.verify_manifest(self.root), 1)

    def test_changed_source_is_rejected(self):
        self.manifest(b"modified")
        with self.assertRaisesRegex(runner.ValidationError, "source.m"):
            runner.verify_manifest(self.root)

    def test_missing_source_is_rejected(self):
        self.manifest()
        (self.root / "native/source.m").unlink()
        with self.assertRaises(runner.ValidationError):
            runner.verify_manifest(self.root)

    def test_empty_manifest_is_rejected(self):
        self.manifest()
        (self.root / "reports/source-manifest.json").write_text("[]")
        with self.assertRaises(runner.ValidationError):
            runner.verify_manifest(self.root)

    def step(self, code, timeout=5):
        return runner.run_step("probe", [sys.executable, "-c", code],
                               self.root, self.root, self.steps, timeout)

    def test_success_preserves_output(self):
        output = self.step("print('synthetic output')")
        self.assertIn("synthetic output", output)
        self.assertEqual(self.steps[0]["status"], "passed")
        self.assertEqual((self.root / "probe.log").read_text(), output)

    def test_nonzero_exit_cannot_pass_even_with_pass_text(self):
        with self.assertRaises(runner.ValidationError):
            self.step("print('PERSISTENT EXECUTION: PASS'); raise SystemExit(7)")
        self.assertEqual(self.steps[0]["returncode"], 7)
        self.assertEqual(self.steps[0]["status"], "failed")

    def test_timeout_keeps_partial_output(self):
        with self.assertRaisesRegex(runner.ValidationError, "timed out"):
            self.step("import time; print('started', flush=True); time.sleep(10)", 1)
        self.assertEqual(self.steps[0]["status"], "failed")
        self.assertIn("started", (self.root / "probe.log").read_text())

    def test_missing_executable_is_failure(self):
        with self.assertRaises(runner.ValidationError):
            runner.run_step("missing", [str(self.root / "absent")], self.root,
                            self.root, self.steps, 5)
        self.assertEqual(self.steps[0]["status"], "failed")

    def test_existing_output_directory_is_not_overwritten(self):
        previous = self.root / "summary.json"
        previous.write_text("previous evidence")
        self.assertEqual(runner.main(["--output-dir", str(self.root)]), 1)
        self.assertEqual(previous.read_text(), "previous evidence")

    def test_unsupported_host_saves_failed_report(self):
        output = self.root / "results"
        with patch.object(runner.sys, "platform", "linux"):
            self.assertEqual(runner.main(["--output-dir", str(output)]), 1)
        report = json.loads((output / "summary.json").read_text())
        self.assertEqual(report["status"], "failed")
        self.assertEqual(report["steps"], [])
        self.assertIn("Apple Silicon", report["error"])

    def test_native_output_requires_exact_result_and_completion(self):
        for output in ("", "PERSISTENT EXECUTION: PASS\n",
                       "BYTE-EXACT WORDS: 255/256\nPERSISTENT EXECUTION: PASS\n"):
            with self.subTest(output=output), self.assertRaises(runner.ValidationError):
                runner.check_native_output(output)
        runner.check_native_output("BYTE-EXACT WORDS: 256/256\nPERSISTENT EXECUTION: PASS\n")

    def test_resource_contract_requires_all_markers(self):
        with self.assertRaises(runner.ValidationError):
            runner.check_resource_contract_output("RESOURCE CONTRACT: PASS\n")
        runner.check_resource_contract_output(
            "RESOURCE ADMISSION: PASS\n"
            "INVALID INPUTS: PASS\n"
            "INJECTED DEPENDENCIES: PASS\n"
            "ENGINE RELEASE: PASS\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "RESOURCE CONTRACT: PASS\n"
            "ITERATIONS: 32/32\n")

    def test_resource_contract_requires_all_iterations(self):
        incomplete = (
            "RESOURCE ADMISSION: PASS\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "RESOURCE CONTRACT: PASS\n"
            "ITERATIONS: 31/32\n")
        with self.assertRaises(runner.ValidationError):
            runner.check_resource_contract_output(incomplete)

    def test_resource_contract_requires_invalid_input_marker(self):
        missing = (
            "RESOURCE ADMISSION: PASS\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "ITERATIONS: 32/32\n"
            "RESOURCE CONTRACT: PASS\n")
        with self.assertRaises(runner.ValidationError):
            runner.check_resource_contract_output(missing)

    def test_resource_contract_requires_injected_dependency_marker(self):
        incomplete = (
            "RESOURCE ADMISSION: PASS\n"
            "INVALID INPUTS: PASS\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "ITERATIONS: 32/32\n"
            "RESOURCE CONTRACT: PASS\n")
        with self.assertRaises(runner.ValidationError):
            runner.check_resource_contract_output(incomplete)

    def test_resource_contract_requires_engine_release_marker(self):
        incomplete = (
            "RESOURCE ADMISSION: PASS\n"
            "INVALID INPUTS: PASS\n"
            "INJECTED DEPENDENCIES: PASS\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "ITERATIONS: 32/32\n"
            "RESOURCE CONTRACT: PASS\n")
        with self.assertRaises(runner.ValidationError):
            runner.check_resource_contract_output(incomplete)

    def test_resource_contract_report_requires_accepted_output(self):
        report = {}
        accepted = (
            "RESOURCE ADMISSION: PASS\n"
            "INVALID INPUTS: PASS\n"
            "INJECTED DEPENDENCIES: PASS\n"
            "ENGINE RELEASE: PASS\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "ITERATIONS: 32/32\n"
            "RESOURCE CONTRACT: PASS\n")
        runner.accept_resource_contract(report, accepted)
        self.assertEqual(report["resource_contract"], "passed")
        self.assertEqual(report["resource_contract_iterations"], 32)

    def test_ordering_contract_requires_both_handoffs(self):
        self.assertTrue(hasattr(runner, "check_ordering_contract_output"))
        incomplete = (
            "SAME-QUEUE ORDERING: PASS\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "ORDERING CONTRACT: PASS\n")
        with self.assertRaises(runner.ValidationError):
            runner.check_ordering_contract_output(incomplete)

    def test_ordering_contract_report_requires_accepted_output(self):
        self.assertTrue(hasattr(runner, "accept_ordering_contract"))
        report = {}
        accepted = (
            "SAME-QUEUE ORDERING: PASS\n"
            "SHARED-EVENT HANDOFF: PASS\n"
            "INTERMEDIATE CPU WAITS: 0\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "ITERATIONS: 32/32\n"
            "FAILURE GATES: PASS\n"
            "ORDERING CONTRACT: PASS\n")
        runner.accept_ordering_contract(report, accepted)
        self.assertEqual(report["ordering_contract"], "passed")

    def test_ordering_contract_requires_all_iterations(self):
        incomplete = (
            "SAME-QUEUE ORDERING: PASS\n"
            "SHARED-EVENT HANDOFF: PASS\n"
            "INTERMEDIATE CPU WAITS: 0\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "ITERATIONS: 31/32\n"
            "ORDERING CONTRACT: PASS\n")
        with self.assertRaises(runner.ValidationError):
            runner.check_ordering_contract_output(incomplete)

    def test_ordering_contract_requires_failure_gate_evidence(self):
        incomplete = (
            "SAME-QUEUE ORDERING: PASS\n"
            "SHARED-EVENT HANDOFF: PASS\n"
            "INTERMEDIATE CPU WAITS: 0\n"
            "BYTE-EXACT WORDS: 256/256\n"
            "ITERATIONS: 32/32\n"
            "ORDERING CONTRACT: PASS\n")
        with self.assertRaises(runner.ValidationError):
            runner.check_ordering_contract_output(incomplete)

    def test_evidence_sections_keep_claim_types_separate(self):
        self.assertTrue(hasattr(runner, "add_evidence_sections"))
        report = {
            "verified_manifest_entries": 3,
            "source_sha256": {"validate.m": "abc"},
            "exact_words": {"matched": 256, "total": 256},
            "resource_contract": "passed",
            "resource_contract_iterations": 32,
            "ordering_contract": "passed",
            "steps": [
                {"name": "build", "status": "passed", "seconds": 0.3},
                {"name": "metal", "status": "passed", "seconds": 0.4},
                {"name": "ordering-contract", "status": "passed", "seconds": 0.5},
            ],
        }
        runner.add_evidence_sections(report)
        self.assertEqual(report["schema_version"], 2)
        self.assertEqual(report["source_provenance"]["manifest_entries"], 3)
        self.assertEqual(report["synthetic_output"]["v31_exact_words"]["matched"], 256)
        self.assertEqual(report["synchronization"]["ordering_contract"], "passed")
        self.assertEqual(report["timing_seconds"]["ordering-contract"], 0.5)


if __name__ == "__main__":
    unittest.main()
