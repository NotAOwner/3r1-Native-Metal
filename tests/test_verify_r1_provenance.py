"""Tests for verifying local R1 candidate provenance."""
import tempfile
import copy
import unittest
from pathlib import Path

from tools.capture_r1_provenance import build_manifest
from tools.verify_r1_provenance import verify_manifest


class VerifyProvenanceTests(unittest.TestCase):
    def test_malformed_manifest_types_fail_closed(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "fixture"
            path.write_bytes(b"x")
            valid = build_manifest("8f3c9a12", path, path, path)
            cases = [None, [], "manifest", True, dict(valid, schema_version=True),
                     dict(valid, schema_version=1.0), dict(valid, raw_payload="unexpected")]
            for value in (True, 1.0):
                malformed = copy.deepcopy(valid)
                malformed["artifacts"]["candidate"]["bytes"] = value
                cases.append(malformed)
            for manifest in cases:
                with self.subTest(manifest=manifest):
                    report = verify_manifest(manifest, "8f3c9a12", path, path, path)
                    self.assertFalse(report["valid"])

    def test_accepts_matching_artifacts(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            patch = root / "candidate.patch"
            candidate = root / "candidate.exe"
            launcher = root / "reference-launcher.exe"
            patch.write_bytes(b"patch")
            candidate.write_bytes(b"candidate")
            launcher.write_bytes(b"launcher")
            manifest = build_manifest("8f3c9a12", patch, candidate, launcher)

            report = verify_manifest(manifest, "8f3c9a12", patch, candidate, launcher)

        self.assertTrue(report["valid"])
        self.assertEqual(report["mismatches"], [])

    def test_rejects_changed_candidate(self):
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

            report = verify_manifest(manifest, "8f3c9a12", patch, candidate, launcher)

        self.assertFalse(report["valid"])
        self.assertEqual(report["mismatches"], ["candidate"])


if __name__ == "__main__":
    unittest.main()
