#!/usr/bin/env python3
"""Summarize one local session's marker evidence. No network or uploads."""
import argparse
import json
import re
from pathlib import Path

PATTERNS = {
    "omitted": r"N367 ORIGINAL DISPATCH OMITTED job=(\d+)",
    "completed": r"N(?:367|368) NATIVE REPLACEMENT COMPLETE job=(\d+)",
    "coalesced": r"N368 COALESCED FENCE COMPLETE job=(\d+)",
    "xpc_requests": r"N369 XPC REQUEST COMPLETE job=(\d+)",
    "producer_pass": r"N371 PRODUCER LIVE PASS job=(\d+)",
    "producer_fail": r"N371 PRODUCER LIVE FAIL job=(\d+)",
    "native_ack": r"N366 NATIVE EXEC ACK job=(\d+) PASS",
}

def summarize(lines):
    jobs = {key: set() for key in PATTERNS}
    outputs = {}
    fatal = set()
    for line in lines:
        for key, pattern in PATTERNS.items():
            for match in re.finditer(pattern, line):
                jobs[key].add(int(match.group(1)))
        for m in re.finditer(r"N371 PRODUCER OUTPUT job=(\d+) slot=(\d+) bytes=(\d+) (PASS|FAIL)", line):
            job, slot, size = map(int, m.groups()[:3])
            outputs.setdefault((job, slot), set()).add((size, m.group(4)))
        if re.search(r"N\d+\s+FATAL|GPU FAILURE|\bpanicked at\b", line, re.I):
            fatal.add(line.strip())
    producer_exact = {
        j for j in jobs["producer_pass"] - jobs["producer_fail"]
        if outputs.get((j, 1)) == {(524288, "PASS")}
        and outputs.get((j, 2)) == {(262144, "PASS")}
    }
    result = {k: sorted(v) for k, v in jobs.items()}
    result["matched_consumer_replacements"] = sorted(jobs["omitted"] & jobs["completed"] & jobs["native_ack"])
    result["matched_coalesced_replacements"] = sorted(set(result["matched_consumer_replacements"]) & jobs["coalesced"])
    result["producer_exact_markers"] = sorted(producer_exact)
    result["fatal_marker_count"] = len(fatal)
    result["fps_gain_verified"] = False
    return result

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
    return int(bool(result["fatal_marker_count"] or result["producer_fail"]))

if __name__ == "__main__":
    raise SystemExit(main())
