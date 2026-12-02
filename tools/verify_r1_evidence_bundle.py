#!/usr/bin/env python3
"""Recheck an R1 evidence bundle without launching its candidate."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

if __package__ in {None, ""}:
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from tools.check_r1_preflight_report import validate_report
from tools.r1_preflight import run_preflight


SCHEMA_VERSION = 1
SCOPE = "local R1 evidence-bundle review; no runtime integration claim"


def review_result(issues):
    return {
        "schema_version": SCHEMA_VERSION,
        "scope": SCOPE,
        "valid": not issues,
        "issues": sorted(set(issues)),
        "candidate_launch_verified": False,
        "native_replacement_verified": False,
    }


def verify_bundle(manifest, source_revision, patch, candidate, launcher,
                  marker_lines, saved_report):
    """Recompute review status; matching summaries do not authenticate a run."""
    issues = []
    try:
        validate_report(saved_report)
    except ValueError:
        issues.append("report")
    if not isinstance(manifest, dict):
        return review_result(issues + ["provenance"])
    try:
        rebuilt = run_preflight(
            manifest, source_revision, patch, candidate, launcher, marker_lines
        )
    except (OSError, ValueError):
        return review_result(issues + ["provenance"])
    if not rebuilt["provenance"]["valid"]:
        issues.append("provenance")
    markers = rebuilt["markers"]
    if (not markers["admitted_jobs"] or markers["rejected_jobs"]
            or markers["malformed_marker_count"]):
        issues.append("markers")
    if saved_report != rebuilt:
        issues.append("bundle_mismatch")
    return review_result(issues)


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate JSON field")
        result[key] = value
    return result


def reject_constant(value):
    raise ValueError("non-finite JSON value")


def read_evidence(args):
    """Hash the same bytes used for review; report only fixed role names."""
    values, digests, issues = {}, {}, []
    for role, path, issue in (
        ("manifest", args.manifest, "provenance"),
        ("marker_log", args.marker_log[0], "markers"),
        ("preflight_report", args.report, "report"),
    ):
        try:
            raw = path.read_bytes()
            digests[role] = hashlib.sha256(raw).hexdigest()
            text = raw.decode("utf-8")
            values[role] = text if role == "marker_log" else json.loads(
                text, object_pairs_hook=unique_object, parse_constant=reject_constant
            )
        except (OSError, ValueError, RecursionError):
            issues.append(issue)
    if issues:
        report = review_result(issues)
    else:
        report = verify_bundle(
            values["manifest"], args.source_revision, args.patch, args.candidate,
            args.launcher, values["marker_log"].splitlines(), values["preflight_report"],
        )
    report["evidence_sha256"] = digests
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--manifest", required=True, type=Path)
    parser.add_argument("--source-revision", required=True)
    parser.add_argument("--patch", required=True, type=Path)
    parser.add_argument("--candidate", required=True, type=Path)
    parser.add_argument("--launcher", required=True, type=Path)
    parser.add_argument("--marker-log", required=True, action="append", type=Path)
    parser.add_argument("--report", required=True, type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if len(args.marker_log) != 1:
        parser.error("provide exactly one marker log from one launch session")
    if args.output and (args.output.exists() or args.output.is_symlink()):
        parser.error("refusing to overwrite an existing bundle report")
    report = read_evidence(args)
    encoded = json.dumps(report, indent=2)
    if args.output:
        try:
            # Exclusive creation also rejects a file or symlink appearing after the check.
            with args.output.open("x", encoding="utf-8") as handle:
                handle.write(encoded + "\n")
        except FileExistsError:
            parser.error("refusing to overwrite an existing bundle report")
        except OSError:
            parser.error("cannot write bundle report")
    print(encoded)
    return int(not report["valid"])


if __name__ == "__main__":
    raise SystemExit(main())
