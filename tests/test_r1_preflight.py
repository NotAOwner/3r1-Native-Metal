"""Tests for the local R1 provenance and marker-evidence preflight."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from tools.capture_r1_provenance import build_manifest
from tools.r1_preflight import run_preflight


class R1PreflightTests(unittest.TestCase):
    def test_accepts_matching_artifacts_and_complete_markers(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            patch = root / "candidate.patch"
            candidate = root / "candidate.exe"
            launcher = root / "reference-launcher.exe"
            patch.write_bytes(b"patch")
            candidate.write_bytes(b"candidate")
            launcher.write_bytes(b"launcher")
            manifest = build_manifest("8f3c9a12", patch, candidate, launcher)
            report = run_preflight(manifest, "8f3c9a12", patch, candidate, launcher, [
                "N412 TARGET job=7 shader=8f3c9a12 descriptor=UAV resource=allocation-7",
                "N412 SLOT job=7 slot=2 format=R32_UINT elements=256 offset=0 range=1024 backing=4096 generation=3",
                "N412 CBV job=7 offset=0 size=256",
            ])

        self.assertTrue(report["ready_for_contract_review"])
        self.assertFalse(report["native_replacement_verified"])

    def test_rejects_changed_artifact(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            patch = root / "candidate.patch"
            candidate = root / "candidate.exe"
            launcher = root / "reference-launcher.exe"
            patch.write_bytes(b"patch")
            candidate.write_bytes(b"candidate")
            launcher.write_bytes(b"launcher")
            manifest = build_manifest("8f3c9a12", patch, candidate, launcher)
            candidate.write_bytes(b"changed")
            report = run_preflight(manifest, "8f3c9a12", patch, candidate, launcher, [])

        self.assertFalse(report["ready_for_contract_review"])
        self.assertFalse(report["provenance"]["valid"])

    def test_cli_rejects_marker_logs_from_multiple_sessions(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            patch = root / "candidate.patch"
            candidate = root / "candidate.exe"
            launcher = root / "reference-launcher.exe"
            manifest_path = root / "r1-provenance.json"
            first_log = root / "first.log"
            second_log = root / "second.log"
            patch.write_bytes(b"patch")
            candidate.write_bytes(b"candidate")
            launcher.write_bytes(b"launcher")
            manifest_path.write_text(json.dumps(
                build_manifest("8f3c9a12", patch, candidate, launcher)
            ))
            first_log.write_text("N412 TARGET job=7 shader=8f3c9a12 descriptor=UAV resource=allocation-7\n")
            second_log.write_text("N412 CBV job=7 offset=0 size=256\n")
            result = subprocess.run([
                sys.executable,
                "tools/r1_preflight.py",
                "--manifest", str(manifest_path),
                "--source-revision", "8f3c9a12",
                "--patch", str(patch),
                "--candidate", str(candidate),
                "--launcher", str(launcher),
                "--marker-log", str(first_log),
                "--marker-log", str(second_log),
            ], cwd=Path(__file__).resolve().parents[1], capture_output=True, text=True)

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("exactly one marker log", result.stderr)

    def test_cli_writes_a_sanitized_report_without_overwriting_evidence(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            patch = root / "candidate.patch"
            candidate = root / "candidate.exe"
            launcher = root / "reference-launcher.exe"
            manifest_path = root / "r1-provenance.json"
            marker_log = root / "one-session.log"
            output_path = root / "r1-preflight.json"
            patch.write_bytes(b"patch")
            candidate.write_bytes(b"candidate")
            launcher.write_bytes(b"launcher")
            manifest_path.write_text(json.dumps(
                build_manifest("8f3c9a12", patch, candidate, launcher)
            ))
            marker_log.write_text("\n".join([
                "N412 TARGET job=7 shader=8f3c9a12 descriptor=UAV resource=allocation-7",
                "N412 SLOT job=7 slot=2 format=R32_UINT elements=256 offset=0 range=1024 backing=4096 generation=3",
                "N412 CBV job=7 offset=0 size=256",
            ]))
            result = subprocess.run([
                sys.executable,
                "tools/r1_preflight.py",
                "--manifest", str(manifest_path),
                "--source-revision", "8f3c9a12",
                "--patch", str(patch),
                "--candidate", str(candidate),
                "--launcher", str(launcher),
                "--marker-log", str(marker_log),
                "--output", str(output_path),
            ], cwd=Path(__file__).resolve().parents[1], capture_output=True, text=True)

            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(json.loads(result.stdout), json.loads(output_path.read_text()))
            report = json.loads(result.stdout)
            self.assertEqual(report["schema_version"], 1)
            self.assertEqual(
                report["scope"],
                "local R1 contract-review preflight; no runtime integration claim",
            )
            self.assertTrue(report["ready_for_contract_review"])
            original_report = output_path.read_text()
            repeat = subprocess.run([
                sys.executable,
                "tools/r1_preflight.py",
                "--manifest", str(manifest_path),
                "--source-revision", "8f3c9a12",
                "--patch", str(patch),
                "--candidate", str(candidate),
                "--launcher", str(launcher),
                "--marker-log", str(marker_log),
                "--output", str(output_path),
            ], cwd=Path(__file__).resolve().parents[1], capture_output=True, text=True)

            self.assertNotEqual(repeat.returncode, 0)
            self.assertIn("refusing to overwrite", repeat.stderr)
            self.assertEqual(output_path.read_text(), original_report)


if __name__ == "__main__":
    unittest.main()
