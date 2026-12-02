#!/usr/bin/env python3
"""Run the local, fail-closed R1 provenance and marker-evidence preflight."""
import argparse
import json
from pathlib import Path
import sys

if __package__ in {None, ""}:
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from tools.check_live_contract import summarize
from tools.verify_r1_provenance import verify_manifest


SCHEMA_VERSION = 1
SCOPE = "local R1 contract-review preflight; no runtime integration claim"


def run_preflight(manifest, source_revision, patch, candidate, launcher, marker_lines):
    """Admit evidence for R1 contract review without claiming runtime success."""
    provenance = verify_manifest(
        manifest, source_revision, patch, candidate, launcher
    )
    markers = summarize(marker_lines)
    marker_evidence_valid = bool(markers["admitted_jobs"]) and not any((
        markers["rejected_jobs"],
        markers["malformed_marker_count"],
    ))
    return {
        "schema_version": SCHEMA_VERSION,
        "scope": SCOPE,
        "provenance": provenance,
        "markers": markers,
        "ready_for_contract_review": provenance["valid"] and marker_evidence_valid,
        "candidate_launch_verified": False,
        "native_replacement_verified": False,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", required=True, type=Path)
    parser.add_argument("--source-revision", required=True)
    parser.add_argument("--patch", required=True, type=Path)
    parser.add_argument("--candidate", required=True, type=Path)
    parser.add_argument("--launcher", required=True, type=Path)
    parser.add_argument("--marker-log", required=True, action="append", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if len(args.marker_log) != 1:
        parser.error("provide exactly one marker log from one launch session")
    if args.output and (args.output.exists() or args.output.is_symlink()):
        parser.error(f"refusing to overwrite preflight report: {args.output.name}")
    try:
        manifest = json.loads(args.manifest.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        parser.error(f"cannot read provenance manifest: {error}")

    def marker_lines():
        with args.marker_log[0].open(encoding="utf-8", errors="replace") as handle:
            yield from handle

    try:
        report = run_preflight(
            manifest,
            args.source_revision,
            args.patch,
            args.candidate,
            args.launcher,
            marker_lines(),
        )
    except OSError as error:
        parser.error(f"cannot read marker logs: {error}")
    encoded_report = json.dumps(report, indent=2)
    if args.output:
        try:
            with args.output.open("x", encoding="utf-8") as handle:
                handle.write(f"{encoded_report}\n")
        except FileExistsError:
            parser.error("refusing to overwrite an existing preflight report")
        except OSError as error:
            parser.error(f"cannot write preflight report: {error}")
    print(encoded_report)
    return int(not report["ready_for_contract_review"])


if __name__ == "__main__":
    raise SystemExit(main())
