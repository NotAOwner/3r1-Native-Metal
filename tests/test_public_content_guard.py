"""Original synthetic tests for the publication guard (no game inputs)."""
import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location(
    "check_public_content", Path(__file__).resolve().parents[1] / "tools/check_public_content.py")
guard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)

class PublicationGuardTests(unittest.TestCase):
    def test_paths(self):
        for path in ("game.RPF", "nested/a.exe", "secrets/.env", "id_ed25519", "save.sav", "data.zip"):
            self.assertTrue(guard.blocked_path(path), path)
        for path in ("README.md", "src/probe.m", "tools/check_public_content.py", "docs/evidence.json"):
            self.assertFalse(guard.blocked_path(path), path)

    def test_signatures(self):
        for header in (b"RPF9", b"MZ", b"\x7fELF", b"\xcf\xfa\xed\xfe",
                       b"PK\x03\x04", b"version https://git-lfs.github.com/spec/v1"):
            self.assertTrue(guard.blocked_bytes(header + b"synthetic"))
        self.assertTrue(guard.blocked_bytes(b"\0" * 512 + b"msft-xvd"))
        self.assertFalse(guard.blocked_bytes(b"# Original synthetic research source\n"))

if __name__ == "__main__":
    unittest.main()
