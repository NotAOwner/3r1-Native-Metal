#!/usr/bin/env python3
"""Verify local R1 candidate artifacts against a sanitized provenance manifest."""
import argparse
import json
from pathlib import Path
import sys

if __package__ in {None, ""}:
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from tools.capture_r1_provenance import REVISION, artifact


SCOPE = "local R1 candidate provenance; no runtime integration claim"
ARTIFACT_NAMES = ("patch", "candidate", "reference_launcher")


def verify_manifest(manifest, source_revision, patch, candidate, launcher):
    """Return a fail-closed comparison without exposing artifact paths."""
    mismatches = []
    normalized_revision = source_revision.lower() if isinstance(source_revision, str) else ""
    if not REVISION.fullmatch(normalized_revision):
        mismatches.append("source_revision")
    if not isinstance(manifest, dict):
        mismatches.append("manifest")
        manifest = {}
    if (set(manifest) != {"schema_version", "scope", "source_revision", "artifacts"}
            or type(manifest.get("schema_version")) is not int
            or manifest.get("schema_version") != 1 or manifest.get("scope") != SCOPE):
        mismatches.append("manifest")
    if manifest.get("source_revision") != normalized_revision:
        mismatches.append("source_revision")
    supplied = {
        "patch": patch,
        "candidate": candidate,
        "reference_launcher": launcher,
    }
    expected_artifacts = manifest.get("artifacts")
    if not isinstance(expected_artifacts, dict):
        mismatches.append("manifest")
        expected_artifacts = {}
    if set(expected_artifacts) != set(ARTIFACT_NAMES):
        mismatches.append("manifest")
    for name in ARTIFACT_NAMES:
        try:
            actual = artifact(supplied[name])
        except (ValueError, OSError):
            mismatches.append(name)
            continue
        expected = expected_artifacts.get(name)
        if (not isinstance(expected, dict) or type(expected.get("bytes")) is not int
                or expected != actual):
            mismatches.append(name)
    mismatches = sorted(set(mismatches))
    return {
        "valid": not mismatches,
        "mismatches": mismatches,
        "native_replacement_verified": False,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", required=True, type=Path)
    parser.add_argument("--source-revision", required=True)
    parser.add_argument("--patch", required=True, type=Path)
    parser.add_argument("--candidate", required=True, type=Path)
    parser.add_argument("--launcher", required=True, type=Path)
    args = parser.parse_args()
    try:
        manifest = json.loads(args.manifest.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        parser.error(f"cannot read provenance manifest: {error}")
    report = verify_manifest(
        manifest, args.source_revision, args.patch, args.candidate, args.launcher
    )
    print(json.dumps(report, indent=2))
    return int(not report["valid"])


if __name__ == "__main__":
    raise SystemExit(main())
