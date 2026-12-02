"""Tests for the sanitized R1 preflight report validator."""
import unittest

from tools.check_r1_preflight_report import validate_report


def valid_report():
    return {
        "schema_version": 1,
        "scope": "local R1 contract-review preflight; no runtime integration claim",
        "provenance": {
            "valid": True,
            "mismatches": [],
            "native_replacement_verified": False,
        },
        "markers": {
            "admitted_jobs": [7],
            "rejected_jobs": [],
            "incomplete_jobs": [],
            "conflicting_jobs": [],
            "unsafe_jobs": [],
            "malformed_marker_count": 0,
            "native_replacement_verified": False,
        },
        "ready_for_contract_review": True,
        "candidate_launch_verified": False,
        "native_replacement_verified": False,
    }


class R1PreflightReportTests(unittest.TestCase):
    def test_accepts_complete_sanitized_evidence(self):
        validate_report(valid_report())

    def test_rejects_wrong_scope_or_overstated_runtime_result(self):
        for field, value in (
            ("scope", "runtime integration passed"),
            ("candidate_launch_verified", True),
            ("native_replacement_verified", True),
        ):
            with self.subTest(field=field):
                report = valid_report()
                report[field] = value
                with self.assertRaisesRegex(ValueError, "scope|launch|replacement"):
                    validate_report(report)

    def test_rejects_incomplete_or_rejected_marker_evidence(self):
        for field, value in (
            ("admitted_jobs", []),
            ("rejected_jobs", [7]),
            ("malformed_marker_count", 1),
        ):
            with self.subTest(field=field):
                report = valid_report()
                report["markers"][field] = value
                with self.assertRaisesRegex(ValueError, "marker"):
                    validate_report(report)

    def test_rejects_non_object_and_missing_sections(self):
        for report in (None, [], "report", 1, True):
            with self.subTest(report=report):
                with self.assertRaises(ValueError):
                    validate_report(report)
        for section in valid_report():
            report = valid_report()
            del report[section]
            with self.subTest(missing=section):
                with self.assertRaises(ValueError):
                    validate_report(report)

    def test_rejects_invalid_nested_sections_and_missing_fields(self):
        for section in ("provenance", "markers"):
            for bad in (None, [], "section", True, 1):
                report = valid_report()
                report[section] = bad
                with self.subTest(section=section, bad=bad):
                    with self.assertRaises(ValueError):
                        validate_report(report)
            for field in valid_report()[section]:
                report = valid_report()
                del report[section][field]
                with self.subTest(section=section, field=field):
                    with self.assertRaises(ValueError):
                        validate_report(report)

    def test_rejects_boolean_and_float_integer_fields(self):
        for field, values in (("schema_version", (True, 1.0, "1")),
                              ("malformed_marker_count", (False, 0.0, "0", -1))):
            for value in values:
                report = valid_report()
                target = report if field == "schema_version" else report["markers"]
                target[field] = value
                with self.subTest(field=field, value=value):
                    with self.assertRaises(ValueError):
                        validate_report(report)

    def test_admitted_jobs_are_sorted_unique_positive_uint64_ids(self):
        for jobs in ([True], ["7"], [7.0], [0], [-1], [1 << 64], [7, 7], [8, 7], [{}], None, "7"):
            report = valid_report()
            report["markers"]["admitted_jobs"] = jobs
            with self.subTest(jobs=jobs):
                with self.assertRaises(ValueError):
                    validate_report(report)
        report = valid_report()
        report["markers"]["admitted_jobs"] = [1, (1 << 64) - 1]
        validate_report(report)

    def test_rejects_all_failure_categories_and_undocumented_fields(self):
        for field in ("rejected_jobs", "incomplete_jobs", "conflicting_jobs", "unsafe_jobs"):
            report = valid_report()
            report["markers"][field] = [7]
            with self.subTest(field=field):
                with self.assertRaises(ValueError):
                    validate_report(report)
        for section in (None, "markers", "provenance"):
            report = valid_report()
            target = report if section is None else report[section]
            target["raw_payload"] = "unexpected data"
            with self.subTest(section=section):
                with self.assertRaises(ValueError):
                    validate_report(report)


if __name__ == "__main__":
    unittest.main()
