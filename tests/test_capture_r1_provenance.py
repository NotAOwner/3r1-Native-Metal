"""Tests for local R1 candidate provenance capture."""
import tempfile
import unittest
from pathlib import Path

from tools.capture_r1_provenance import build_manifest


class CaptureProvenanceTests(unittest.TestCase):
    def test_captures_digests_without_absolute_paths(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            patch = root / "candidate.patch"
            executable = root / "candidate.exe"
            launcher = root / "reference-launcher.exe"
            patch.write_bytes(b"patch")
            executable.write_bytes(b"candidate")
            launcher.write_bytes(b"launcher")

            manifest = build_manifest("8f3c9a12", patch, executable, launcher)

        self.assertEqual(manifest["source_revision"], "8f3c9a12")
        self.assertEqual(manifest["artifacts"]["patch"]["name"], "candidate.patch")
        self.assertNotIn("path", manifest["artifacts"]["candidate"])
        self.assertEqual(len(manifest["artifacts"]["reference_launcher"]["sha256"]), 64)

    def test_rejects_invalid_source_revision(self):
        with tempfile.TemporaryDirectory() as directory:
            file = Path(directory) / "artifact"
            file.write_bytes(b"x")
            with self.assertRaises(ValueError):
                build_manifest("not-a-revision", file, file, file)


if __name__ == "__main__":
    unittest.main()
