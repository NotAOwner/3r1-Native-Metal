#!/usr/bin/env python3
"""Create a local, sanitized provenance manifest for an R1 candidate."""
import argparse
import hashlib
import json
import re
from pathlib import Path


REVISION = re.compile(r"[0-9a-f]{7,64}$")


def artifact(path):
    if not path.is_file():
        raise ValueError(f"artifact is not a regular file: {path.name}")
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return {"name": path.name, "bytes": path.stat().st_size, "sha256": digest.hexdigest()}


def build_manifest(source_revision, patch, candidate, launcher):
    source_revision = source_revision.lower()
    if not REVISION.fullmatch(source_revision):
        raise ValueError("source revision must be a hexadecimal revision identifier")
    return {
        "schema_version": 1,
        "scope": "local R1 candidate provenance; no runtime integration claim",
        "source_revision": source_revision,
        "artifacts": {
            "patch": artifact(patch),
            "candidate": artifact(candidate),
            "reference_launcher": artifact(launcher),
        },
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-revision", required=True)
    parser.add_argument("--patch", required=True, type=Path)
    parser.add_argument("--candidate", required=True, type=Path)
    parser.add_argument("--launcher", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if args.output.exists() or args.output.is_symlink():
        parser.error("refusing to overwrite an existing manifest")
    try:
        manifest = build_manifest(args.source_revision, args.patch, args.candidate, args.launcher)
    except (ValueError, OSError) as error:
        parser.error(str(error))
    try:
        with args.output.open("x", encoding="utf-8") as handle:
            handle.write(json.dumps(manifest, indent=2) + "\n")
    except FileExistsError:
        parser.error("refusing to overwrite an existing manifest")
    except OSError:
        parser.error("cannot write provenance manifest")
    print(args.output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
