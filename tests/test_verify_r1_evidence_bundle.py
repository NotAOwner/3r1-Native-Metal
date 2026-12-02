"""Exercise bundle review with generated files; no runtime is executed."""
import copy
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

from tools.capture_r1_provenance import build_manifest
from tools.r1_preflight import run_preflight
from tools.verify_r1_evidence_bundle import verify_bundle
from tools import verify_r1_evidence_bundle as bundle_tool


class EvidenceBundleTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.patch = self.root / "candidate.patch"
        self.candidate = self.root / "candidate.exe"
        self.launcher = self.root / "launcher"
        for path in (self.patch, self.candidate, self.launcher):
            path.write_bytes(b"generated fixture, never executed")
        self.lines = [
            "N412 TARGET job=7 shader=8f3c9a12 descriptor=UAV resource=allocation-7",
            "N412 SLOT job=7 slot=2 format=R32_UINT elements=256 offset=0 range=1024 backing=4096 generation=3",
            "N412 CBV job=7 offset=0 size=256",
        ]
        self.manifest = build_manifest("8f3c9a12", self.patch, self.candidate, self.launcher)
        self.saved = run_preflight(
            self.manifest, "8f3c9a12", self.patch, self.candidate, self.launcher, self.lines
        )
        self.manifest_path = self.root / "manifest.json"
        self.marker_path = self.root / "session.log"
        self.report_path = self.root / "preflight.json"
        self.manifest_path.write_text(json.dumps(self.manifest), encoding="utf-8")
        self.marker_path.write_text("\n".join(self.lines), encoding="utf-8")
        self.report_path.write_text(json.dumps(self.saved), encoding="utf-8")

    def verify(self, **overrides):
        arguments = dict(
            manifest=self.manifest, source_revision="8f3c9a12", patch=self.patch,
            candidate=self.candidate, launcher=self.launcher, marker_lines=self.lines,
            saved_report=self.saved,
        )
        arguments.update(overrides)
        return verify_bundle(**arguments)

    def cli(self, *extra):
        script = Path(__file__).resolve().parents[1] / "tools/verify_r1_evidence_bundle.py"
        return subprocess.run([
            sys.executable, str(script), "--manifest", str(self.manifest_path),
            "--source-revision", "8f3c9a12", "--patch", str(self.patch),
            "--candidate", str(self.candidate), "--launcher", str(self.launcher),
            "--marker-log", str(self.marker_path), "--report", str(self.report_path),
            *map(str, extra),
        ], cwd=self.root, capture_output=True, text=True, timeout=10)

    def test_accepts_matching_bundle_without_runtime_claims(self):
        result = self.verify()
        self.assertTrue(result["valid"])
        self.assertEqual(result["issues"], [])
        self.assertEqual(result["schema_version"], 1)
        self.assertEqual(result["scope"], "local R1 evidence-bundle review; no runtime integration claim")
        self.assertIs(result["candidate_launch_verified"], False)
        self.assertIs(result["native_replacement_verified"], False)

    def test_changed_or_missing_artifact_invalidates_bundle(self):
        self.candidate.write_bytes(b"changed")
        self.assertIn("provenance", self.verify()["issues"])
        self.candidate.unlink()
        self.assertIn("provenance", self.verify()["issues"])

    def test_malformed_markers_are_rejected(self):
        result = self.verify(marker_lines=self.lines + ["N412 CBV job=7 offset=0 size=bad"])
        self.assertFalse(result["valid"])
        self.assertIn("markers", result["issues"])

    def test_changed_valid_summary_is_a_bundle_mismatch(self):
        saved = copy.deepcopy(self.saved)
        saved["markers"]["admitted_jobs"] = [8]
        self.assertEqual(self.verify(saved_report=saved)["issues"], ["bundle_mismatch"])

    def test_bad_report_scope_and_runtime_claims_are_rejected(self):
        for field, value in (("scope", "gameplay passed"), ("candidate_launch_verified", True),
                             ("native_replacement_verified", True)):
            with self.subTest(field=field):
                saved = dict(self.saved, **{field: value})
                result = self.verify(saved_report=saved)
                self.assertIn("report", result["issues"])
                self.assertFalse(result["valid"])

    def test_cli_writes_matching_summary_and_input_hashes(self):
        output = self.root / "bundle.json"
        result = self.cli("--output", output)
        self.assertEqual(result.returncode, 0, result.stderr)
        report = json.loads(result.stdout)
        self.assertEqual(report, json.loads(output.read_text()))
        for key, path in (("manifest", self.manifest_path), ("marker_log", self.marker_path),
                          ("preflight_report", self.report_path)):
            self.assertEqual(report["evidence_sha256"][key], hashlib.sha256(path.read_bytes()).hexdigest())
        self.assertNotIn(str(self.root), result.stdout + result.stderr)
        self.assertNotIn("allocation-7", result.stdout)

    def test_cli_preserves_existing_reports_and_symlink_targets(self):
        output = self.root / "bundle.json"
        output.write_bytes(b"keep existing evidence")
        link = self.root / "link.json"
        link.symlink_to(output)
        absent = self.root / "absent.json"
        dangling = self.root / "dangling.json"
        dangling.symlink_to(absent)
        for path in (output, link, dangling, self.marker_path):
            with self.subTest(kind=path.name):
                before = self.marker_path.read_bytes()
                result = self.cli("--output", path)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("refusing to overwrite", result.stderr)
                self.assertEqual(output.read_bytes(), b"keep existing evidence")
                self.assertEqual(self.marker_path.read_bytes(), before)
        self.assertFalse(absent.exists())

    def test_cli_returns_safe_failure_categories(self):
        self.candidate.write_bytes(b"changed")
        result = self.cli()
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("provenance", json.loads(result.stdout)["issues"])
        self.assertNotIn(str(self.root), result.stdout + result.stderr)

    def test_cli_rejects_multiple_logs(self):
        result = self.cli("--marker-log", self.marker_path)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("exactly one marker log", result.stderr)

    def test_cli_read_errors_do_not_echo_paths_or_contents(self):
        self.marker_path.unlink()
        result = self.cli()
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("markers", json.loads(result.stdout)["issues"])
        self.assertNotIn(str(self.root), result.stdout + result.stderr)
        self.assertNotIn("Traceback", result.stderr)

    def test_cli_rejects_malformed_json_and_shapes_without_disclosing_input(self):
        invalid_json = (
            "{private-invalid-json", "null", "[]", '"private-string"',
            '{"scope":"private-secret","scope":"duplicate"}',
            '{"value":NaN}', '{"value":Infinity}',
        )
        for path, issue in ((self.manifest_path, "provenance"), (self.report_path, "report")):
            original = path.read_bytes()
            for content in invalid_json:
                with self.subTest(role=issue, content=content):
                    path.write_text(content, encoding="utf-8")
                    result = self.cli()
                    self.assertEqual(result.returncode, 1, result.stderr)
                    self.assertIn(issue, json.loads(result.stdout)["issues"])
                    self.assertNotIn("private-", result.stdout + result.stderr)
                    self.assertNotIn(str(self.root), result.stdout + result.stderr)
                    self.assertNotIn("Traceback", result.stderr)
            path.write_bytes(original)

    def test_cli_rejects_invalid_utf8_and_truncated_marker(self):
        for suffix in (b"\n\xff", b"\nN412 TARGET", b"\nN412"):
            with self.subTest(suffix=suffix):
                self.marker_path.write_bytes("\n".join(self.lines).encode() + suffix)
                result = self.cli()
                self.assertEqual(result.returncode, 1, result.stderr)
                self.assertIn("markers", json.loads(result.stdout)["issues"])

    def test_output_creation_race_cannot_replace_existing_file(self):
        # Simulate another reviewer creating the destination after the existence check.
        output = self.root / "race.json"
        output.write_bytes(b"other review")
        argv = [
            "verify_r1_evidence_bundle.py", "--manifest", str(self.manifest_path),
            "--source-revision", "8f3c9a12", "--patch", str(self.patch),
            "--candidate", str(self.candidate), "--launcher", str(self.launcher),
            "--marker-log", str(self.marker_path), "--report", str(self.report_path),
            "--output", str(output),
        ]
        with mock.patch.object(sys, "argv", argv), mock.patch.object(Path, "exists", return_value=False), \
             mock.patch.object(Path, "is_symlink", return_value=False), mock.patch("sys.stderr"):
            with self.assertRaises(SystemExit) as caught:
                bundle_tool.main()
        self.assertEqual(caught.exception.code, 2)
        self.assertEqual(output.read_bytes(), b"other review")

    def test_changed_marker_metadata_is_fingerprinted_even_when_summary_matches(self):
        before = json.loads(self.cli().stdout)
        self.marker_path.write_text("\n".join(self.lines).replace("generation=3", "generation=4"))
        after = json.loads(self.cli().stdout)
        self.assertTrue(after["valid"])
        self.assertNotEqual(before["evidence_sha256"]["marker_log"], after["evidence_sha256"]["marker_log"])

    def test_documented_cli_sequence_with_generated_artifacts(self):
        tools_dir = Path(__file__).resolve().parents[1] / "tools"
        manifest_path = self.root / "captured.json"
        report_path = self.root / "captured-preflight.json"
        artifact_args = ["--source-revision", "8f3c9a12", "--patch", str(self.patch),
                         "--candidate", str(self.candidate), "--launcher", str(self.launcher)]
        steps = [
            ("capture_r1_provenance.py", [*artifact_args, "--output", str(manifest_path)]),
            ("verify_r1_provenance.py", [*artifact_args, "--manifest", str(manifest_path)]),
            ("r1_preflight.py", [*artifact_args, "--manifest", str(manifest_path),
                                 "--marker-log", str(self.marker_path), "--output", str(report_path)]),
            ("check_r1_preflight_report.py", [str(report_path)]),
            ("verify_r1_evidence_bundle.py", [*artifact_args, "--manifest", str(manifest_path),
                                             "--marker-log", str(self.marker_path),
                                             "--report", str(report_path)]),
        ]
        for script, args in steps:
            with self.subTest(script=script):
                result = subprocess.run([sys.executable, str(tools_dir / script), *args],
                                        cwd=self.root, capture_output=True, text=True, timeout=10)
                self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(json.loads(result.stdout)["valid"])


if __name__ == "__main__":
    unittest.main()
