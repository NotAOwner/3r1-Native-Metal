"""Tests for the bounded V41.2 local evidence contract."""
import unittest

from tools.check_live_contract import parse_record, summarize


TARGET = "N412 TARGET job=7 shader=8f3c9a12 descriptor=UAV resource=allocation-7"
SLOT = "N412 SLOT job=7 slot=2 format=R32_UINT elements=256 offset=0 range=1024 backing=4096 generation=3"
CBV = "N412 CBV job=7 offset=0 size=256"
MAX_U64 = (1 << 64) - 1


class LiveContractTests(unittest.TestCase):
    def test_accepts_one_complete_sanitized_job(self):
        report = summarize([
            "N412 TARGET job=7 shader=8f3c9a12 descriptor=UAV resource=allocation-7",
            "N412 SLOT job=7 slot=2 format=R32_UINT elements=256 offset=0 range=1024 backing=4096 generation=3",
            "N412 CBV job=7 offset=0 size=256",
        ])
        self.assertEqual(report["admitted_jobs"], [7])
        self.assertEqual(report["rejected_jobs"], [])
        self.assertFalse(report["native_replacement_verified"])

    def test_rejects_conflicting_or_unsafe_contracts(self):
        report = summarize([
            "N412 TARGET job=8 shader=8f3c9a12 descriptor=UAV resource=allocation-8",
            "N412 SLOT job=8 slot=2 format=R32_UINT elements=256 offset=0 range=8192 backing=4096 generation=3",
            "N412 CBV job=8 offset=0 size=256",
            "N412 CBV job=8 offset=0 size=512",
        ])
        self.assertEqual(report["admitted_jobs"], [])
        self.assertEqual(report["rejected_jobs"], [8])
        self.assertEqual(report["unsafe_jobs"], [8])
        self.assertEqual(report["conflicting_jobs"], [8])

    def test_malformed_markers_cannot_hide_beside_complete_jobs(self):
        cases = [
            "N412", "N412 TARGET", "N412 SLOT ", "N412 CBV\t",
            "N412 UNKNOWN job=7", "N412 target job=7", "N412TARGET job=7",
            CBV + " size=256", CBV + " pointer=0x1234", CBV + " extra",
            "N412 CBV job=7 offset=0", CBV.replace("size=256", "size="),
            CBV.replace("size=256", "size==256"), TARGET.replace("shader=", "shader=0x"),
            TARGET.replace("allocation-7", "/private/resource"),
            SLOT.replace("R32_UINT", "R32-UINT"),
        ]
        for line in cases:
            with self.subTest(line=line):
                result = summarize([TARGET, SLOT, CBV, line])
                self.assertEqual(result["malformed_marker_count"], 1)

    def test_all_numeric_fields_use_unsigned_64_bit_decimal(self):
        for original in (TARGET, SLOT, CBV):
            for token in original.split():
                if "=" not in token:
                    continue
                key, value = token.split("=")
                if not value.isdecimal():
                    continue
                for bad in ("-1", "+1", "1_0", "1.0", "0x10", "١", str(MAX_U64 + 1), "9" * 5000):
                    with self.subTest(key=key, bad=bad[:25]):
                        line = original.replace(token, f"{key}={bad}")
                        with self.assertRaises(ValueError):
                            parse_record(line)

    def test_positive_fields_reject_zero(self):
        for original, token in ((TARGET, "job=7"), (SLOT, "elements=256"),
                                (SLOT, "range=1024"), (SLOT, "backing=4096"), (CBV, "size=256")):
            with self.subTest(token=token):
                with self.assertRaises(ValueError):
                    parse_record(original.replace(token, token.split("=")[0] + "=0"))

    def test_uint64_endpoints_and_cbv_addition(self):
        kind, record = parse_record(f"N412 CBV job={MAX_U64} offset={MAX_U64 - 1} size=1")
        self.assertEqual((kind, record["offset"] + record["size"]), ("CBV", MAX_U64))
        with self.assertRaises(ValueError):
            parse_record(f"N412 CBV job=7 offset={MAX_U64} size=1")
        safe = SLOT.replace("offset=0 range=1024 backing=4096",
                            f"offset={MAX_U64 - 1} range=1 backing={MAX_U64}")
        self.assertEqual(summarize([TARGET, safe, CBV])["admitted_jobs"], [7])
        unsafe = safe.replace(f"offset={MAX_U64 - 1}", f"offset={MAX_U64}")
        self.assertEqual(summarize([TARGET, unsafe, CBV])["unsafe_jobs"], [7])

    def test_duplicate_order_and_timestamp_do_not_change_evidence(self):
        expected = summarize([TARGET, SLOT, CBV])
        for lines in ([CBV, SLOT, TARGET], [TARGET, SLOT, CBV] * 4,
                      ["[12:30:59] " + line for line in (TARGET, SLOT, CBV)]):
            with self.subTest(lines=lines):
                self.assertEqual(summarize(lines), expected)
        self.assertIsNone(parse_record("ordinary diagnostic line"))

    def test_each_record_kind_detects_conflicting_repetition(self):
        for changed in (TARGET.replace("allocation-7", "allocation-8"),
                        SLOT.replace("generation=3", "generation=4"), CBV.replace("size=256", "size=512")):
            with self.subTest(changed=changed):
                report = summarize([TARGET, SLOT, CBV, changed])
                self.assertEqual(report["conflicting_jobs"], [7])
                self.assertEqual(report["admitted_jobs"], [])

    def test_missing_record_kinds_are_incomplete(self):
        for lines in ([TARGET, SLOT], [TARGET, CBV], [SLOT, CBV]):
            with self.subTest(lines=lines):
                report = summarize(lines)
                self.assertEqual(report["incomplete_jobs"], [7])
                self.assertEqual(report["rejected_jobs"], [7])


if __name__ == "__main__":
    unittest.main()
