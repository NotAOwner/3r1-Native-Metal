"""Synthetic marker fixtures; no game or GPU execution."""
import unittest
from tools.check_live_markers import summarize

class MarkerTests(unittest.TestCase):
    def test_duplicate_markers(self):
        lines = [
            "N367 ORIGINAL DISPATCH OMITTED job=1",
            "N366 NATIVE EXEC ACK job=1 PASS",
            "N368 COALESCED FENCE COMPLETE job=1",
            "N368 NATIVE REPLACEMENT COMPLETE job=1",
        ]
        data = summarize(lines * 2)
        self.assertEqual(data["matched_consumer_replacements"], [1])
        self.assertEqual(data["matched_coalesced_replacements"], [1])
        self.assertFalse(data["fps_gain_verified"])

    def test_incomplete_job(self):
        data = summarize(["N367 ORIGINAL DISPATCH OMITTED job=1"])
        self.assertEqual(data["matched_consumer_replacements"], [])

    def test_producer_requires_both_outputs(self):
        lines = [
            "N371 PRODUCER LIVE PASS job=5",
            "N371 PRODUCER OUTPUT job=5 slot=1 bytes=524288 PASS",
        ]
        self.assertEqual(summarize(lines)["producer_exact_markers"], [])
        lines.append("N371 PRODUCER OUTPUT job=5 slot=2 bytes=262144 PASS")
        self.assertEqual(summarize(lines)["producer_exact_markers"], [5])
        lines.append("N371 PRODUCER LIVE FAIL job=5")
        self.assertEqual(summarize(lines)["producer_exact_markers"], [])

    def test_conflict_and_fatal(self):
        data = summarize([
            "N371 PRODUCER LIVE PASS job=5",
            "N371 PRODUCER OUTPUT job=5 slot=1 bytes=524288 PASS",
            "N371 PRODUCER OUTPUT job=5 slot=2 bytes=262144 PASS",
            "N371 PRODUCER OUTPUT job=5 slot=2 bytes=262144 FAIL",
            "N367 FATAL CUT REFUSED",
        ])
        self.assertEqual(data["producer_exact_markers"], [])
        self.assertEqual(data["fatal_marker_count"], 1)

if __name__ == "__main__":
    unittest.main()
