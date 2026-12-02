#!/usr/bin/env python3
"""Validate a sanitized R1 preflight report without making runtime claims."""
import argparse
import json
from pathlib import Path


SCHEMA_VERSION = 1
SCOPE = "local R1 contract-review preflight; no runtime integration claim"
MAX_U64 = (1 << 64) - 1


def require(condition, message):
    if not condition:
        raise ValueError(message)


def validate_report(report):
    """Require complete R1-review evidence and explicit non-runtime boundaries."""
    require(isinstance(report, dict), "report must be an object")
    require(set(report) == {
        "schema_version", "scope", "provenance", "markers", "ready_for_contract_review",
        "candidate_launch_verified", "native_replacement_verified",
    }, "report fields do not match schema")
    require(type(report.get("schema_version")) is int
            and report["schema_version"] == SCHEMA_VERSION, "report schema is unsupported")
    require(report.get("scope") == SCOPE, "report scope is not the R1 review scope")

    provenance = report.get("provenance")
    require(isinstance(provenance, dict), "provenance evidence is missing")
    require(set(provenance) == {"valid", "mismatches", "native_replacement_verified"},
            "provenance fields do not match schema")
    require(provenance.get("valid") is True, "provenance evidence is not valid")
    require(provenance.get("mismatches") == [], "provenance evidence has mismatches")
    require(
        provenance.get("native_replacement_verified") is False,
        "provenance cannot verify native replacement",
    )

    markers = report.get("markers")
    require(isinstance(markers, dict), "marker evidence is missing")
    require(set(markers) == {
        "admitted_jobs", "rejected_jobs", "incomplete_jobs", "conflicting_jobs",
        "unsafe_jobs", "malformed_marker_count", "native_replacement_verified",
    }, "marker fields do not match schema")
    admitted = markers.get("admitted_jobs")
    require(isinstance(admitted, list) and admitted, "marker evidence has no admitted jobs")
    require(all(type(job) is int and 0 < job <= MAX_U64 for job in admitted),
            "marker evidence has invalid job identifiers")
    require(admitted == sorted(set(admitted)), "marker jobs must be sorted and unique")
    for field in ("rejected_jobs", "incomplete_jobs", "conflicting_jobs", "unsafe_jobs"):
        require(markers.get(field) == [], f"marker evidence contains {field}")
    require(type(markers.get("malformed_marker_count")) is int
            and markers["malformed_marker_count"] == 0, "marker evidence is malformed")
    require(
        markers.get("native_replacement_verified") is False,
        "marker evidence cannot verify native replacement",
    )

    require(
        report.get("ready_for_contract_review") is True,
        "report is not ready for contract review",
    )
    require(
        report.get("candidate_launch_verified") is False,
        "candidate launch must remain unverified",
    )
    require(
        report.get("native_replacement_verified") is False,
        "native replacement must remain unverified",
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    try:
        report = json.loads(args.report.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        parser.error(f"cannot read preflight report: {error}")
    try:
        validate_report(report)
    except ValueError as error:
        parser.error(str(error))
    print("VALID: sanitized R1 contract-review evidence only")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
