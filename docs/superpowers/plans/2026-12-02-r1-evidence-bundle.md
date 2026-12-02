# R1 Evidence Bundle Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Verify a saved, sanitized R1 evidence bundle as a coherent local review artifact and strengthen the parsers that protect its boundaries.

**Architecture:** A new bundle command rebuilds the preflight result from supplied artifacts and one marker log, compares it to a saved preflight report, and emits only safe issue categories. Existing marker and report parsers gain deterministic boundary tests and fixed-width numeric checks; no candidate is launched or runtime state is inferred.

**Tech Stack:** Python 3 standard library, `unittest`, existing R1 provenance and marker tools, Apple Metal public validation runner.

---


## Completion record — 2 December 2026

All three tasks are complete. Implementation commits: `6607554` (bundle review)
and `917fa47` (parser boundaries). Final acceptance passed 68 Python tests and
the Apple M4 Max Metal runner: 256/256 exact words, resource and ordering
contracts each 32/32, with Metal API validation enabled. The saved schema-v2
report also passed its validator.

The verifier records input-file hashes; matching aggregate summaries cannot
authenticate log origin. Numeric and structural checks also required a small
fix to `verify_r1_provenance.py` and its tests so malformed manifests cannot
crash or accept booleans as byte counts. Slot ranges outside their backing
remain categorized as unsafe evidence; CBV arithmetic overflow is malformed.

The new command uses exclusive output creation instead of an existence check
followed by overwrite-capable writing. Unreadable/invalid inputs return safe
JSON issue categories with exit status 1; command/output errors use status 2.
The complete capture → preflight → review sequence is tested with generated
files. The public runner already includes the Python suite, so final acceptance
runs it once.

## File structure

- Create: `tools/verify_r1_evidence_bundle.py` — rebuild and compare a single sanitized R1 evidence bundle.
- Create: `tests/test_verify_r1_evidence_bundle.py` — generated-artifact unit and command tests for the bundle verifier.
- Modify: `tools/check_live_contract.py` — reject numeric fields outside unsigned 64-bit range and preserve fail-closed slot validation.
- Modify: `tests/test_check_live_contract.py` — table-driven parser boundary tests.
- Modify: `tools/check_r1_preflight_report.py` — reject malformed report shapes rather than treating values with Python truthiness as valid evidence.
- Modify: `tests/test_check_r1_preflight_report.py` — test malformed nested report sections.
- Modify: `docs/REPRODUCE.md` — document the verified bundle command sequence and scope boundary.
- Modify: `<project-master>/Project-Control/Checkpoints/R1-BASELINE-TEMPLATE.md` — add the final local review command after the report validator.

### Task 1: Bundle verifier

**Files:**
- Create: `tools/verify_r1_evidence_bundle.py`
- Create: `tests/test_verify_r1_evidence_bundle.py`

- [x] **Step 1: Write generated-artifact tests for a valid bundle and each safe failure category.**

```python
def test_accepts_matching_sanitized_bundle(self):
    report = verify_bundle(manifest, "8f3c9a12", patch, candidate, launcher,
                           complete_markers(), preflight_report)
    self.assertTrue(report["valid"])
    self.assertEqual(report["issues"], [])
    self.assertFalse(report["native_replacement_verified"])

def test_reports_safe_bundle_categories(self):
    for expected, mutate in (
        ("provenance", change_candidate),
        ("markers", add_malformed_marker),
        ("report", overstate_saved_report),
        ("bundle_mismatch", alter_saved_report),
    ):
        with self.subTest(expected=expected):
            report = mutate_and_verify(expected, mutate)
            self.assertFalse(report["valid"])
            self.assertIn(expected, report["issues"])
```

The test fixture creates patch, candidate and launcher files in
`TemporaryDirectory`, obtains the manifest with `build_manifest`, generates the
saved report with `run_preflight`, and never uses a real executable or log.

- [x] **Step 2: Run the new suite and verify it fails because the module is absent.**

Run: `python3 -m unittest tests.test_verify_r1_evidence_bundle -v`

Expected: import failure for `tools.verify_r1_evidence_bundle`.

- [x] **Step 3: Implement a fail-closed verifier with only safe issue categories.**

```python
SCHEMA_VERSION = 1
SCOPE = "local R1 evidence-bundle review; no runtime integration claim"

def verify_bundle(manifest, source_revision, patch, candidate, launcher,
                  marker_lines, saved_report):
    rebuilt = run_preflight(
        manifest, source_revision, patch, candidate, launcher, marker_lines
    )
    issues = []
    if not rebuilt["provenance"]["valid"]:
        issues.append("provenance")
    markers = rebuilt["markers"]
    if (not markers["admitted_jobs"] or markers["rejected_jobs"]
            or markers["malformed_marker_count"]):
        issues.append("markers")
    try:
        validate_report(saved_report)
    except ValueError:
        issues.append("report")
    if saved_report != rebuilt:
        issues.append("bundle_mismatch")
    return {
        "schema_version": SCHEMA_VERSION,
        "scope": SCOPE,
        "valid": not issues,
        "issues": issues,
        "native_replacement_verified": False,
    }
```

The command accepts `--manifest`, `--source-revision`, `--patch`,
`--candidate`, `--launcher`, exactly one `--marker-log`, one `--report`, and an
optional `--output`. It uses the same direct-script import bootstrap and
non-overwriting output policy as `tools/r1_preflight.py`. A non-valid result
exits 1 after printing JSON; unreadable files remain an argument error.

- [x] **Step 4: Run the new suite and command help.**

Run:

```sh
python3 -m unittest tests.test_verify_r1_evidence_bundle -v
python3 tools/verify_r1_evidence_bundle.py --help
```

Expected: all bundle tests pass and command help lists the seven inputs.

- [x] **Step 5: Commit the bundle verifier.**

```sh
git add tools/verify_r1_evidence_bundle.py tests/test_verify_r1_evidence_bundle.py
git commit -m "Verify sanitized R1 evidence bundles"
```

### Task 2: Marker and report parser boundaries

**Files:**
- Modify: `tools/check_live_contract.py`
- Modify: `tests/test_check_live_contract.py`
- Modify: `tools/check_r1_preflight_report.py`
- Modify: `tests/test_check_r1_preflight_report.py`

- [x] **Step 1: Write failing table-driven boundary tests.**

```python
class LiveContractTests(unittest.TestCase):
    def test_rejects_unbounded_numeric_marker_fields(self):
        for line in (
            "N412 CBV job=1 offset=18446744073709551616 size=1",
            "N412 SLOT job=1 slot=0 format=R32_UINT elements=1 offset=18446744073709551615 range=1 backing=18446744073709551615 generation=0",
        ):
            with self.subTest(line=line):
                with self.assertRaisesRegex(ValueError, "uint64|bounds"):
                    parse_record(line)

class R1PreflightReportTests(unittest.TestCase):
    def test_rejects_malformed_nested_evidence(self):
        for mutate in (
            lambda report: report.update({"provenance": []}),
            lambda report: report["markers"].update({"admitted_jobs": ["7"]}),
            lambda report: report["markers"].update({"malformed_marker_count": False}),
        ):
            with self.subTest(mutate=mutate):
                report = valid_report()
                mutate(report)
                with self.assertRaises(ValueError):
                    validate_report(report)
```

- [x] **Step 2: Run both focused suites and verify the new cases fail.**

Run:

```sh
python3 -m unittest tests.test_check_live_contract -v
python3 -m unittest tests.test_check_r1_preflight_report -v
```

Expected: new cases fail because numeric upper bounds and strict nested types
are not yet enforced.

- [x] **Step 3: Implement fixed-width numeric and strict evidence-shape validation.**

```python
MAX_U64 = (1 << 64) - 1
NUMERIC_FIELDS = {
    "job", "slot", "elements", "offset", "range", "backing", "generation", "size",
}

for key in NUMERIC_FIELDS & fields.keys():
    value = fields[key]
    if value < 0 or value > MAX_U64:
        raise ValueError("numeric marker field is outside uint64 range")
```

For reports, require each job list to contain positive `int` values, require
`malformed_marker_count` to have type `int` and be zero, and retain the existing
exact-empty checks for all rejection lists:

```python
def require_job_list(value, field, nonempty):
    require(isinstance(value, list), f"marker evidence has invalid {field}")
    require(all(type(job) is int and job > 0 for job in value),
            f"marker evidence has invalid {field}")
    if nonempty:
        require(bool(value), f"marker evidence has no {field}")
    else:
        require(value == [], f"marker evidence contains {field}")

require_job_list(markers.get("admitted_jobs"), "admitted_jobs", nonempty=True)
for field in ("rejected_jobs", "incomplete_jobs", "conflicting_jobs", "unsafe_jobs"):
    require_job_list(markers.get(field), field, nonempty=False)
require(type(markers.get("malformed_marker_count")) is int,
        "marker evidence has invalid malformed_marker_count")
require(markers["malformed_marker_count"] == 0, "marker evidence is malformed")
```

- [x] **Step 4: Run the focused suites.**

Run:

```sh
python3 -m unittest tests.test_check_live_contract -v
python3 -m unittest tests.test_check_r1_preflight_report -v
```

Expected: all parser and report-boundary tests pass.

- [x] **Step 5: Commit parser hardening.**

```sh
git add tools/check_live_contract.py tests/test_check_live_contract.py \
  tools/check_r1_preflight_report.py tests/test_check_r1_preflight_report.py
git commit -m "Harden R1 evidence parser boundaries"
```

### Task 3: Reproduction handoff and full validation

**Files:**
- Modify: `docs/REPRODUCE.md`
- Modify: `<project-master>/Project-Control/Checkpoints/R1-BASELINE-TEMPLATE.md`

- [x] **Step 1: Document the complete local evidence sequence.**

Add this command after preflight-report validation:

```sh
python3 tools/verify_r1_evidence_bundle.py \
  --manifest /path/to/r1-provenance.json \
  --source-revision <git-revision> \
  --patch /path/to/candidate.patch \
  --candidate /path/to/candidate.exe \
  --launcher /path/to/reference-launcher.exe \
  --marker-log /path/to/one-session-v412-markers.log \
  --report /path/to/r1-preflight.json \
  --output /path/to/r1-bundle-review.json
```

State that a passing bundle review proves only internally consistent,
sanitized R1-review evidence and does not prove candidate launch, resource
import, dispatch replacement, visual correctness or performance.

- [x] **Step 2: Run all public checks.**

Run:

```sh
python3 -m unittest discover -s tests -v
python3 tools/validate_native.py
```

Expected: all Python tests pass; the M4 Max public Metal runner reports
256/256 exact words, resource contract pass and ordering contract pass.

- [x] **Step 3: Review the diff and commit the documentation.**

```sh
git diff --check
git add docs/REPRODUCE.md
git commit -m "Document R1 evidence bundle review"
```

The WD_BLACK template is a local project-index artifact and is intentionally
not added to the repository.
