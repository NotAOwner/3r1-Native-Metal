#!/usr/bin/env python3
"""Reject incomplete or overclaimed public synthetic validation reports."""
import argparse
import json
import math
from pathlib import Path
import re
import sys


SCOPE = "public V31 synthetic Metal validation; no game integration or FPS claim"
SOURCE_FILES = {"NativeEngine.h", "NativeEngine.m", "validate.m",
                "resource-contract.m", "ordering-contract.m"}
STEPS = {"python-tests", "toolchain", "build", "metal", "resource-contract-build",
         "resource-contract", "ordering-contract-build", "ordering-contract"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def validate_report(report):
    require(isinstance(report, dict), "report must be an object")
    require(type(report.get("schema_version")) is int and report["schema_version"] == 2,
            "expected schema version 2")
    require(report.get("status") == "passed", "report status is not passed")
    require(report.get("scope") == SCOPE, "report scope is not the public synthetic scope")

    provenance = report.get("source_provenance")
    require(isinstance(provenance, dict), "source provenance is missing")
    count = provenance.get("manifest_entries")
    require(type(count) is int and count >= len(SOURCE_FILES), "manifest count is incomplete")
    hashes = provenance.get("source_sha256")
    require(isinstance(hashes, dict) and set(hashes) == SOURCE_FILES,
            "source hashes must cover every compiled source")
    require(all(isinstance(value, str) and re.fullmatch(r"[0-9a-f]{64}", value)
                for value in hashes.values()), "invalid source digest")

    compilation = report.get("compilation")
    require(compilation == {"v31": "passed", "resource_contract": "passed",
                            "ordering_contract": "passed"},
            "compilation evidence is incomplete")

    output = report.get("synthetic_output")
    require(isinstance(output, dict), "synthetic output evidence is missing")
    exact = output.get("v31_exact_words")
    require(isinstance(exact, dict) and exact == {"matched": 256, "total": 256}
            and all(type(value) is int for value in exact.values()),
            "V31 exact output evidence is incomplete")
    require(output.get("resource_contract") == "passed", "resource contract is not passed")
    require(type(output.get("resource_contract_iterations")) is int
            and output["resource_contract_iterations"] == 32,
            "resource contract iteration count is incomplete")

    synchronization = report.get("synchronization")
    require(isinstance(synchronization, dict)
            and synchronization == {"ordering_contract": "passed", "intermediate_cpu_waits": 0}
            and type(synchronization["intermediate_cpu_waits"]) is int,
            "synchronization evidence is incomplete")
    require(report.get("metal_api_validation") is True, "Metal API validation is missing")
    timings = report.get("timing_seconds")
    require(isinstance(timings, dict) and set(timings) == STEPS, "timing evidence is incomplete")
    require(all(type(value) in (int, float) and value >= 0
                and (type(value) is int or math.isfinite(value))
                for value in timings.values()), "invalid step duration")
    steps = report.get("steps")
    require(isinstance(steps, list) and len(steps) == len(STEPS), "step evidence is incomplete")
    seen = set()
    for step in steps:
        require(isinstance(step, dict), "step must be an object")
        name = step.get("name")
        require(isinstance(name, str) and name in STEPS and name not in seen,
                "unknown or duplicate step")
        seen.add(name)
        require(step.get("status") == "passed" and type(step.get("returncode")) is int
                and step["returncode"] == 0, "step did not complete successfully")
        require(type(step.get("seconds")) in (int, float)
                and step["seconds"] == timings[name], "step timing does not match summary")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path, help="schema v2 summary.json to validate")
    args = parser.parse_args(argv)
    try:
        report = json.loads(args.report.read_text(encoding="utf-8"))
        validate_report(report)
    except (OSError, ValueError, TypeError, json.JSONDecodeError) as error:
        print("INVALID: " + str(error), file=sys.stderr)
        return 1
    print("VALID: public synthetic validation evidence only")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
