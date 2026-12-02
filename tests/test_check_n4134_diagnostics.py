"""Generated examples of the published field shapes, not captured runtime logs."""
import contextlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from tools.check_n4134_diagnostics import main, parse_record, summarize


OBSERVED = "N4134 OBSERVED job=1 slots=3 cbv=true descriptor_stable=true same_shadow_overlap=false"
VIEW = "N4134 VIEW job=1 slot=0 allocation=shadow-a generation=3 format=R32Uint elements=256 offset=0 range=1024 backing=4096"
CONSTANT = "N4134 CONSTANT job=1 allocation=shadow-c offset=0 size=256 host_size=4096"
REFUSED = "N4134 REFUSED job=1 original_path=true"
SCRIPT = Path(__file__).resolve().parents[1] / "tools/check_n4134_diagnostics.py"


class N4134DiagnosticTests(unittest.TestCase):
    def test_eleven_sampled_refusals_never_become_admissions(self):
        jobs = list(range(1, 9)) + [257, 1025, 4097]
        result = summarize(f"N4134 REFUSED job={job} original_path=true" for job in jobs)
        self.assertTrue(result["diagnostics_valid"])
        self.assertEqual(result["record_counts"]["REFUSED"], 11)
        self.assertEqual(result["refused_jobs"], jobs)
        self.assertEqual(result["admitted_jobs"], [])
        self.assertFalse(result["ready_for_contract_review"])
        self.assertFalse(result["candidate_launch_verified"])
        self.assertFalse(result["native_replacement_verified"])

    def test_all_observation_families_still_do_not_admit_a_contract(self):
        result = summarize([OBSERVED, VIEW, VIEW.replace("slot=0", "slot=1"), CONSTANT])
        self.assertTrue(result["diagnostics_valid"])
        self.assertEqual(result["observed_jobs"], [1])
        self.assertEqual(result["missing_observation_family_jobs"], [])
        self.assertEqual(result["record_counts"]["VIEW"], 2)
        self.assertEqual(result["admitted_jobs"], [])
        self.assertFalse(result["ready_for_contract_review"])

    def test_refusal_may_accompany_observation(self):
        result = summarize([OBSERVED, VIEW, CONSTANT, REFUSED])
        self.assertTrue(result["diagnostics_valid"])
        self.assertEqual(result["observed_jobs"], result["refused_jobs"])
        self.assertEqual(result["admitted_jobs"], [])

    def test_partial_observation_is_visible_without_requiring_details_for_refusals(self):
        for line in (OBSERVED, VIEW, CONSTANT):
            with self.subTest(line=line):
                self.assertEqual(summarize([line])["missing_observation_family_jobs"], [1])
        self.assertEqual(summarize([REFUSED])["missing_observation_family_jobs"], [])

    def test_instability_and_overlap_are_diagnostics_not_global_identity_proof(self):
        line = OBSERVED.replace("descriptor_stable=true", "descriptor_stable=false")
        line = line.replace("same_shadow_overlap=false", "same_shadow_overlap=true")
        result = summarize([line, REFUSED])
        self.assertEqual(result["descriptor_unstable_jobs"], [1])
        self.assertEqual(result["same_shadow_overlap_jobs"], [1])
        self.assertEqual(result["admitted_jobs"], [])

    def test_original_dispatch_false_is_flagged_and_fails_review(self):
        result = summarize([REFUSED.replace("true", "false")])
        self.assertEqual(result["original_path_false_jobs"], [1])
        self.assertFalse(result["diagnostics_valid"])

    def test_descriptor_changes_are_conflicts_without_lifetime_inference(self):
        for old, new in ((OBSERVED, OBSERVED.replace("slots=3", "slots=2")),
                         (VIEW, VIEW.replace("generation=3", "generation=4")),
                         (CONSTANT, CONSTANT.replace("size=256", "size=512")),
                         (REFUSED, REFUSED.replace("true", "false"))):
            with self.subTest(record=old):
                result = summarize([old, new])
                self.assertEqual(result["conflicting_jobs"], [1])
                self.assertFalse(result["diagnostics_valid"])

    def test_exact_duplicates_and_prefixes_preserve_unique_job_accounting(self):
        result = summarize(["[time] " + REFUSED, REFUSED, "ordinary runtime diagnostic"])
        self.assertTrue(result["diagnostics_valid"])
        self.assertEqual(result["refused_jobs"], [1])
        self.assertEqual(result["record_counts"]["REFUSED"], 2)

    def test_unconfirmed_values_remain_opaque_and_are_not_disclosed(self):
        changed = VIEW.replace("shadow-a", "0xPRIVATE_ALLOCATION").replace("R32Uint", "UnconfirmedFormat")
        changed = changed.replace("range=1024", "range=unconfirmed")
        result = summarize([OBSERVED, changed, CONSTANT])
        self.assertTrue(result["diagnostics_valid"])
        encoded = json.dumps(result)
        for token in ("PRIVATE_ALLOCATION", "UnconfirmedFormat", "unconfirmed"):
            self.assertNotIn(token, encoded)
        self.assertEqual(result["admitted_jobs"], [])

    def test_opaque_values_can_contain_spaces_and_equals_signs(self):
        line = VIEW.replace("shadow-a", "shadow=id").replace("range=1024", "range=[0, 1024)")
        kind, fields = parse_record(line)
        self.assertEqual(kind, "VIEW")
        self.assertEqual(fields["allocation"], "shadow=id")
        self.assertEqual(fields["range"], "[0, 1024)")
        self.assertTrue(summarize([OBSERVED, line, CONSTANT])["diagnostics_valid"])

    def test_family_like_values_and_module_names_are_not_foreign_records(self):
        lines = [OBSERVED, VIEW.replace("shadow-a", "N412-shadow"), CONSTANT,
                 "Loaded module N412.dll", "Loaded module N4134.dll"]
        result = summarize(lines)
        self.assertEqual(result["other_family_marker_count"], 0)
        self.assertTrue(result["diagnostics_valid"])
        self.assertEqual(result["record_counts"]["VIEW"], 1)

    def test_bad_records_cannot_hide_beside_valid_refusals(self):
        cases = ["N4134", "N4134 REFUSED", "N4134 ACCEPTED job=1", "N4134REFUSED job=1",
                 REFUSED + " job=1", REFUSED + " reason=unknown", REFUSED + " garbage",
                 REFUSED.replace("original_path=true", "original_path="),
                 REFUSED.replace("true", "1"), REFUSED.replace("true", "True"),
                 VIEW.replace("format=R32Uint", "format=" + "X" * 257)]
        for line in cases:
            with self.subTest(line=line):
                result = summarize([REFUSED, line])
                self.assertEqual(result["malformed_marker_count"], 1)
                self.assertFalse(result["diagnostics_valid"])

    def test_job_identifiers_are_bounded_ascii_decimals(self):
        for value in ("0", "-1", "+1", "1.0", "0x1", "١", str(1 << 64), "9" * 5000):
            with self.subTest(value=value[:25]), self.assertRaises(ValueError):
                parse_record(REFUSED.replace("job=1", "job=" + value))
        self.assertEqual(parse_record(REFUSED.replace("job=1", f"job={(1 << 64) - 1}"))[1]["job"],
                         (1 << 64) - 1)

    def test_empty_and_mixed_marker_families_fail_review(self):
        for lines in ([], ["ordinary line"], [REFUSED, "N412 TARGET job=1"],
                      [REFUSED, "N4135 REFUSED job=1 original_path=true"]):
            with self.subTest(lines=lines):
                self.assertFalse(summarize(lines)["diagnostics_valid"])

    def test_legacy_fixture_checker_cannot_ignore_live_refusals(self):
        from tools.check_live_contract import summarize as summarize_fixtures
        fixtures = [
            "N412 TARGET job=1 shader=abcdef12 descriptor=UAV resource=allocation-1",
            "N412 SLOT job=1 slot=0 format=R32_UINT elements=256 offset=0 range=1024 backing=4096 generation=3",
            "N412 CBV job=1 offset=0 size=256",
        ]
        self.assertEqual(summarize_fixtures(fixtures)["malformed_marker_count"], 0)
        result = summarize_fixtures(fixtures + [REFUSED])
        self.assertGreater(result["malformed_marker_count"], 0)

    def test_cli_writes_summary_and_preserves_input_and_existing_output(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            log, output = root / "session.log", root / "summary.json"
            log.write_text(REFUSED)
            with contextlib.redirect_stdout(io.StringIO()) as stdout:
                self.assertEqual(main([str(log), "--output", str(output)]), 0)
            self.assertEqual(json.loads(stdout.getvalue()), json.loads(output.read_text()))
            original = output.read_bytes()
            for destination in (output, log):
                with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                    main([str(log), "--output", str(destination)])
            self.assertEqual(output.read_bytes(), original)
            self.assertEqual(log.read_text(), REFUSED)
            missing = root / "missing"
            link = root / "link"
            link.symlink_to(missing)
            with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                main([str(log), "--output", str(link)])
            self.assertFalse(missing.exists())

    def test_cli_errors_do_not_echo_paths_or_input(self):
        with tempfile.TemporaryDirectory(prefix="private-input-") as directory:
            log = Path(directory) / "private.log"
            for payload in (None, b"private material\xff", b"N4134 REFUSED job=PRIVATE original_path=true"):
                if payload is not None:
                    log.write_bytes(payload)
                result = subprocess.run([sys.executable, str(SCRIPT), str(log)],
                                        cwd=directory, text=True, capture_output=True)
                self.assertNotEqual(result.returncode, 0)
                self.assertNotIn(directory, result.stdout + result.stderr)
                self.assertNotIn("PRIVATE", result.stdout + result.stderr)
                self.assertNotIn("Traceback", result.stderr)

    def test_cli_refuses_multiple_logs(self):
        private_paths = ["/private/FIRST/session.log", "/private/SECOND/session.log"]
        result = subprocess.run([sys.executable, str(SCRIPT), *private_paths],
                                text=True, capture_output=True)
        self.assertEqual(result.returncode, 2)
        for path in private_paths:
            self.assertNotIn(path, result.stderr + result.stdout)


if __name__ == "__main__":
    unittest.main()
