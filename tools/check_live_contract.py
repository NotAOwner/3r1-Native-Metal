#!/usr/bin/env python3
"""Validate bounded, sanitized V41.2 marker evidence kept on the local machine."""
import argparse
import json
import re
from collections import defaultdict
from pathlib import Path


RECORD_FIELDS = {
    "TARGET": {"job", "shader", "descriptor", "resource"},
    "SLOT": {"job", "slot", "format", "elements", "offset", "range", "backing", "generation"},
    "CBV": {"job", "offset", "size"},
}
MARKER_START = re.compile(r"\bN412")
MARKER = re.compile(r"N412[ \t]+(TARGET|SLOT|CBV)[ \t]+(.+)")
MAX_U64 = (1 << 64) - 1
NUMERIC_FIELDS = {"job", "slot", "elements", "offset", "range", "backing", "generation", "size"}
DECIMAL = re.compile(r"[0-9]{1,20}")
IDENTIFIER = re.compile(r"[a-z][a-z0-9-]{0,63}$")
SHADER = re.compile(r"[0-9a-f]{8,128}$")
UPPER_TOKEN = re.compile(r"[A-Z][A-Z0-9_]{1,63}$")


def parse_record(line):
    """Return a sanitized N412 record, or None for a non-marker line."""
    if re.search(r"\bN4134", line):
        raise ValueError("N4134 diagnostics cannot be used as N412 fixture evidence")
    start = MARKER_START.search(line)
    if start is None:
        return None
    match = MARKER.fullmatch(line[start.start():].rstrip("\r\n"))
    if match is None:
        raise ValueError("marker is truncated or has an unknown record kind")
    kind, tail = match.groups()
    fields = {}
    for token in tail.split():
        if token.count("=") != 1:
            raise ValueError("marker token is not key=value")
        key, value = token.split("=", 1)
        if not key or not value or key in fields:
            raise ValueError("marker has an empty or duplicate field")
        fields[key] = value
    if set(fields) != RECORD_FIELDS[kind]:
        raise ValueError("marker fields do not match the bounded contract")
    for key in NUMERIC_FIELDS & fields.keys():
        if not DECIMAL.fullmatch(fields[key]):
            raise ValueError("numeric marker field must be an unsigned uint64 decimal")
        fields[key] = int(fields[key], 10)
        if fields[key] > MAX_U64:
            raise ValueError("numeric marker field is outside uint64 range")
    if fields["job"] <= 0:
        raise ValueError("job must be positive")
    if kind == "TARGET":
        if not SHADER.fullmatch(fields["shader"]):
            raise ValueError("shader must be a lowercase hexadecimal digest")
        if not UPPER_TOKEN.fullmatch(fields["descriptor"]):
            raise ValueError("descriptor must be a bounded uppercase token")
        if not IDENTIFIER.fullmatch(fields["resource"]):
            raise ValueError("resource must be a sanitized stable identifier")
    elif kind == "SLOT":
        if fields["slot"] < 0 or fields["elements"] <= 0 or fields["offset"] < 0:
            raise ValueError("slot layout fields are invalid")
        if fields["range"] <= 0 or fields["backing"] <= 0 or fields["generation"] < 0:
            raise ValueError("slot bounds fields are invalid")
        if not UPPER_TOKEN.fullmatch(fields["format"]):
            raise ValueError("format must be a bounded uppercase token")
    elif fields["offset"] < 0 or fields["size"] <= 0:
        raise ValueError("CBV bounds fields are invalid")
    elif fields["offset"] > MAX_U64 - fields["size"]:
        raise ValueError("CBV bounds exceed uint64 range")
    return kind, fields


def summarize(lines):
    """Summarize only complete, internally consistent marker records.

    Admission means the local evidence has the required bounded fields. It does
    not prove the candidate loaded, imported a Metal resource, or replaced work.
    """
    records = defaultdict(lambda: defaultdict(list))
    malformed = 0
    for line in lines:
        try:
            parsed = parse_record(line)
        except ValueError:
            malformed += 1
            continue
        if parsed:
            kind, fields = parsed
            records[fields["job"]][kind].append(fields)

    admitted, rejected, incomplete, conflicting, unsafe = [], [], [], [], []
    for job, job_records in records.items():
        target = {tuple(sorted(record.items())) for record in job_records["TARGET"]}
        cbv = {tuple(sorted(record.items())) for record in job_records["CBV"]}
        slots = {}
        slot_conflict = False
        for record in job_records["SLOT"]:
            previous = slots.setdefault(record["slot"], record)
            if previous != record:
                slot_conflict = True
        has_complete_shape = len(target) == 1 and len(cbv) == 1 and bool(slots)
        is_conflicting = len(target) > 1 or len(cbv) > 1 or slot_conflict
        is_unsafe = any(
            record["offset"] + record["range"] > record["backing"]
            for record in slots.values()
        )
        if not has_complete_shape:
            incomplete.append(job)
        if is_conflicting:
            conflicting.append(job)
        if is_unsafe:
            unsafe.append(job)
        if has_complete_shape and not is_conflicting and not is_unsafe:
            admitted.append(job)
        else:
            rejected.append(job)
    return {
        "admitted_jobs": sorted(admitted),
        "rejected_jobs": sorted(rejected),
        "incomplete_jobs": sorted(incomplete),
        "conflicting_jobs": sorted(conflicting),
        "unsafe_jobs": sorted(unsafe),
        "malformed_marker_count": malformed,
        "native_replacement_verified": False,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("logs", nargs="+", type=Path)
    args = parser.parse_args()

    def lines():
        for path in args.logs:
            with path.open(encoding="utf-8", errors="replace") as handle:
                yield from handle

    result = summarize(lines())
    print(json.dumps(result, indent=2))
    return int(bool(
        result["malformed_marker_count"]
        or result["rejected_jobs"]
        or not result["admitted_jobs"]
    ))


if __name__ == "__main__":
    raise SystemExit(main())
