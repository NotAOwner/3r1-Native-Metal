#!/usr/bin/env python3
"""Summarize one N4134 diagnostic log without admitting any live contract."""
import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path
import re
import sys


SCOPE = "N4134 diagnostic records only; no live contract admission"
FIELDS = {
    "OBSERVED": {"job", "slots", "cbv", "descriptor_stable", "same_shadow_overlap"},
    "VIEW": {"job", "slot", "allocation", "generation", "format", "elements",
             "offset", "range", "backing"},
    "CONSTANT": {"job", "allocation", "offset", "size", "host_size"},
    "REFUSED": {"job", "original_path"},
}
START = re.compile(r"(?<![\w=])N4134(?![a-z0-9_.-])")
FAMILY_START = re.compile(r"(?<![\w=])(N41[0-9]+)(?=[ \t]|$)")
MARKER = re.compile(r"N4134[ \t]+(OBSERVED|VIEW|CONSTANT|REFUSED)[ \t]+(.+)")
FIELD_START = re.compile(r"(?<!\S)([A-Za-z_][A-Za-z0-9_]*)=")
JOB = re.compile(r"[0-9]{1,20}")
BOOLEAN_FIELDS = {"descriptor_stable", "same_shadow_overlap", "original_path"}


def parse_record(line):
    """Check published field names; retain unconfirmed value encodings opaquely.

    Only job IDs (positive uint64 decimals) and explicit true/false flags are
    interpreted. No allocation identity, layout, lifetime or alias inference
    is made from the other values. None of those values enters the summary.
    """
    start = START.search(line)
    if start is None:
        return None
    match = MARKER.fullmatch(line[start.start():].rstrip("\r\n"))
    if match is None:
        raise ValueError("unsupported or truncated N4134 record")
    kind, tail = match.groups()
    fields = {}
    starts = list(FIELD_START.finditer(tail))
    if not starts or tail[:starts[0].start()].strip():
        raise ValueError("invalid field prefix")
    for index, field in enumerate(starts):
        end = starts[index + 1].start() if index + 1 < len(starts) else len(tail)
        key, value = field.group(1), tail[field.end():end].strip(" \t")
        if key in fields or not value or len(value) > 256 or not value.isprintable():
            raise ValueError("invalid or duplicate field")
        fields[key] = value
    if set(fields) != FIELDS[kind]:
        raise ValueError("unexpected field set")
    if not JOB.fullmatch(fields["job"]) or not 0 < int(fields["job"]) < 1 << 64:
        raise ValueError("invalid job identifier")
    fields["job"] = int(fields["job"])
    for key in fields.keys() & BOOLEAN_FIELDS:
        if fields[key] not in {"true", "false"}:
            raise ValueError("invalid boolean")
        fields[key] = fields[key] == "true"
    return kind, fields


def summarize(lines):
    counts = Counter({kind: 0 for kind in FIELDS})
    records = defaultdict(dict)
    conflicting, unstable, overlaps, original_false = set(), set(), set(), set()
    malformed = other_family = 0
    for line in lines:
        # Inspect the record prefix only, never family-like text inside a value.
        first = FAMILY_START.search(line)
        if first and first.group(1) != "N4134":
            other_family += 1
            continue
        try:
            parsed = parse_record(line)
        except ValueError:
            malformed += 1
            continue
        if parsed is None:
            continue
        kind, fields = parsed
        job = fields["job"]
        counts[kind] += 1
        key = (kind, fields.get("slot"))
        previous = records[job].setdefault(key, fields)
        if previous != fields:
            conflicting.add(job)
        if kind == "OBSERVED":
            if not fields["descriptor_stable"]:
                unstable.add(job)
            if fields["same_shadow_overlap"]:
                overlaps.add(job)
        if kind == "REFUSED" and not fields["original_path"]:
            original_false.add(job)

    kinds = {job: {key[0] for key in entries} for job, entries in records.items()}
    detail_kinds = {"OBSERVED", "VIEW", "CONSTANT"}
    return {
        "schema_version": 1,
        "scope": SCOPE,
        "diagnostics_valid": bool(records) and not any((
            malformed, other_family, conflicting, original_false)),
        "record_counts": dict(counts),
        "observed_jobs": sorted(job for job in kinds if "OBSERVED" in kinds[job]),
        "refused_jobs": sorted(job for job in kinds if "REFUSED" in kinds[job]),
        "missing_observation_family_jobs": sorted(
            job for job, present in kinds.items()
            if present & detail_kinds and not detail_kinds <= present),
        "conflicting_jobs": sorted(conflicting),
        "descriptor_unstable_jobs": sorted(unstable),
        "same_shadow_overlap_jobs": sorted(overlaps),
        "original_path_false_jobs": sorted(original_false),
        "malformed_marker_count": malformed,
        "other_family_marker_count": other_family,
        "admitted_jobs": [],
        "ready_for_contract_review": False,
        "candidate_launch_verified": False,
        "native_replacement_verified": False,
    }


class SafeArgumentParser(argparse.ArgumentParser):
    def error(self, message):
        self.print_usage(sys.stderr)
        self.exit(2, "invalid arguments; use --help for usage\n")


def main(argv=None):
    parser = SafeArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("log", type=Path, help="one local UTF-8 session log")
    parser.add_argument("--output", type=Path, help="new summary file; never overwritten")
    args = parser.parse_args(argv)
    try:
        with args.log.open(encoding="utf-8") as handle:
            result = summarize(handle)
    except (OSError, UnicodeError):
        parser.exit(2, "cannot read N4134 log as UTF-8\n")
    encoded = json.dumps(result, indent=2) + "\n"
    if args.output:
        try:
            with args.output.open("x", encoding="utf-8") as handle:
                handle.write(encoded)
        except FileExistsError:
            parser.exit(2, "refusing to overwrite an existing diagnostic report\n")
        except OSError:
            parser.exit(2, "cannot write diagnostic report\n")
    print(encoded, end="")
    return int(not result["diagnostics_valid"])


if __name__ == "__main__":
    raise SystemExit(main())
