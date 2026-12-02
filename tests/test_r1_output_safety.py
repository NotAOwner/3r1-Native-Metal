"""Exercise the two evidence writers with real files and a deterministic race."""
import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from tools import capture_r1_provenance, r1_preflight


class EvidenceOutputSafetyTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        artifacts = [self.root / name for name in ("candidate.patch", "candidate.exe", "launcher")]
        for artifact in artifacts:
            artifact.write_bytes(b"generated fixture, never executed")
        manifest = self.root / "manifest.json"
        manifest.write_text(json.dumps(capture_r1_provenance.build_manifest("abcdef12", *artifacts)))
        markers = self.root / "markers.log"
        markers.write_text(
            "N412 TARGET job=7 shader=abcdef12 descriptor=UAV resource=allocation-7\n"
            "N412 SLOT job=7 slot=2 format=R32_UINT elements=256 offset=0 range=1024 backing=4096 generation=3\n"
            "N412 CBV job=7 offset=0 size=256\n"
        )
        common = ["--source-revision", "abcdef12", "--patch", str(artifacts[0]),
                  "--candidate", str(artifacts[1]), "--launcher", str(artifacts[2])]
        self.commands = [
            (capture_r1_provenance, common),
            (r1_preflight, common + ["--manifest", str(manifest), "--marker-log", str(markers)]),
        ]

    def call(self, module, arguments, output):
        with patch("sys.argv", [module.__name__, *arguments, "--output", str(output)]), \
                contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            try:
                return module.main()
            except SystemExit as error:
                return error.code

    def test_new_reports_are_created(self):
        for module, arguments in self.commands:
            with self.subTest(writer=module.__name__):
                output = self.root / (module.__name__ + ".json")
                self.assertEqual(self.call(module, arguments, output), 0)
                self.assertIsInstance(json.loads(output.read_text()), dict)

    def test_destination_created_after_existence_check_is_preserved(self):
        for module, arguments in self.commands:
            with self.subTest(writer=module.__name__):
                output = self.root / (module.__name__ + ".json")
                output.write_text("previous evidence")
                with patch.object(Path, "exists", return_value=False):
                    result = self.call(module, arguments, output)
                self.assertNotEqual(result, 0)
                self.assertEqual(output.read_text(), "previous evidence")

    def test_dangling_output_symlink_does_not_create_target(self):
        for module, arguments in self.commands:
            with self.subTest(writer=module.__name__):
                target = self.root / (module.__name__ + ".target")
                output = self.root / (module.__name__ + ".json")
                output.symlink_to(target)
                self.assertNotEqual(self.call(module, arguments, output), 0)
                self.assertTrue(output.is_symlink())
                self.assertFalse(target.exists())


if __name__ == "__main__":
    unittest.main()
