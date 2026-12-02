#!/usr/bin/env python3
"""Verify the archive or prepare a release from an explicitly reviewed source list."""

import argparse
from datetime import date
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import sys

from inventory_local_sources import MAX_BYTES, candidate, scan, skip_dir


CANONICAL = "https://github.com/fabriziodee/3r1-Native-Metal"
ARCHIVE_DIRS = {"archive", "native", "baremetal", "patches", "tools", "launchers", "tests", "benchmarks"}
EXTRA_SUFFIXES = {".inc", ".inl", ".ps1", ".swift", ".hh", ".md"}
RESTRICTED = re.compile(
    r"/(?:Users|Volumes|private/tmp|var/folders|Library/Application Support)/"
    r"|-----BEGIN [A-Z ]*PRIVATE KEY-----"
    r"|(?:gh[pousr]_|github_pat_|sk-(?:proj-)?)[A-Za-z0-9_-]{20,}|AKIA[A-Z0-9]{16}"
    r"|(?i:password|client_secret|api_key|access_token)\s*[:=]\s*['\"][^'\"\s]{6,}"
    r"|(?i:\b[0-9a-f]{256,}\b)|[A-Za-z0-9+/]{256,}"
)


def git(repo, *args, capture=True):
    return subprocess.run(
        ["git", "-C", str(repo), *args], check=True,
        stdout=subprocess.PIPE if capture else None,
    ).stdout


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def relative(value):
    path = PurePosixPath(value)
    if (path.is_absolute() or path.as_posix() != value or not path.parts
            or ".." in path.parts or "\\" in value or any(ord(char) < 32 for char in value)):
        raise ValueError(f"Invalid relative path: {value!r}")
    return path


def within(root, value):
    path = root / relative(value)
    if any(entry.is_symlink() for entry in (path, *path.parents) if root in entry.parents):
        raise ValueError(f"Symbolic link in path: {value!r}")
    return path


def checksum(data):
    return hashlib.sha256(data).hexdigest()


def verify(repo):
    rows = read_json(repo / "reports/source-manifest.json")
    archive = read_json(repo / "reports/recovered-sources.json")
    rows += archive["verified_existing_index"]
    rows += [row for item in archive["snapshots"] for row in item["files"]]
    for report in sorted((repo / "reports").glob("sync-*.json")):
        rows += read_json(report)["files"]
    checked = set()
    for row in rows:
        path = within(repo, row["path"])
        data = path.read_bytes()
        if len(data) != row["bytes"] or checksum(data) != row["sha256"]:
            raise ValueError(f"Checksum mismatch: {row['path']}")
        checked.add(row["path"])
    print(f"Verified {len(checked)} archived paths.")


def safe_text(data):
    return (bool(data) and len(data) <= MAX_BYTES
            and all(byte >= 32 or byte in {9, 10, 13} for byte in data)
            and not RESTRICTED.search(data.decode("utf-8")))


def reviewed_source(root, row):
    src = relative(row["source"])
    dest = relative(row["destination"])
    if (dest.parts[0] not in ARCHIVE_DIRS or len(dest.parts) < 2
            or any(skip_dir(part) or part.startswith(".") for part in dest.parts[1:-1])
            or any(ord(char) > 126 for char in str(dest))
            or dest.name.startswith(".")
            or not (candidate(dest.name) or dest.suffix in EXTRA_SUFFIXES)):
        raise ValueError(f"Unsupported publication path: {dest}")
    if src.name != dest.name and src.suffix != dest.suffix:
        raise ValueError(f"Source and destination formats differ: {dest}")
    path = within(root, row["source"])
    info = path.stat()
    if not stat.S_ISREG(info.st_mode) or info.st_size > MAX_BYTES:
        raise ValueError(f"Unsupported input: {src}")
    with path.open("rb") as handle:
        data = handle.read(MAX_BYTES + 1)
    if checksum(data) != row["sha256"] or not safe_text(data):
        raise ValueError(f"Content or SHA-256 check failed: {src}")
    return data


def verify_outgoing(repo):
    base = git(repo, "merge-base", "origin/main", "HEAD").decode().strip()
    changed = git(repo, "diff", "--diff-filter=ACMRT", "--name-only", "-z", base, "HEAD")
    for value in changed.decode().split("\0"):
        if not value:
            continue
        path = within(repo, value)
        eligible = (candidate(path.name) or path.suffix in EXTRA_SUFFIXES | {".json", ".yml", ".yaml", ".lock"})
        if not eligible or not path.is_file() or path.stat().st_size > MAX_BYTES or not safe_text(path.read_bytes()):
            raise ValueError(f"Outgoing content check failed: {value}")


def prepare(repo, root, review, apply):
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,62}", review["checkpoint"]):
        raise ValueError("Invalid checkpoint")
    checkpoint = review["checkpoint"]
    summary = review["changelog"]
    if not summary.strip() or len(summary.splitlines()) != 1 or RESTRICTED.search(summary):
        raise ValueError("Use one public changelog line")
    known = {}
    for value in git(repo, "ls-files", "-z").decode().split("\0"):
        if value:
            path = within(repo, value)
            if path.is_file():
                known.setdefault(checksum(path.read_bytes()), value)

    result = []
    additions = {}
    destinations = set()
    if not isinstance(review["files"], list) or not review["files"]:
        raise ValueError("Review must list files")
    for row in review["files"]:
        name = row["destination"]
        if name in destinations:
            raise ValueError(f"Repeated destination: {name}")
        destinations.add(name)
        license_id = row["license"]
        evidence = row["license_evidence"]
        if row.get("approved") is not True or not license_id.strip():
            raise ValueError(f"Redistribution review is required: {name}")
        proof = within(repo, evidence)
        if not proof.is_file() or not git(repo, "ls-files", "--", evidence).strip():
            raise ValueError(f"License evidence must be tracked: {name}")

        path = within(repo, name)
        data = reviewed_source(root, row)
        digest = checksum(data)
        if path.exists() and (not path.is_file() or path.read_bytes() != data):
            raise ValueError(f"Destination already exists with different content: {name}")
        canonical = known.get(digest)
        if canonical is None:
            canonical = name
            ignored = subprocess.run(
                ["git", "-C", str(repo), "check-ignore", "--quiet", "--", name], check=False
            ).returncode
            if ignored != 1:
                raise ValueError(f"Git ignore check rejected: {name}")
            additions[name] = data
            known[digest] = name
        result.append({"path": canonical, "intended_path": name, "bytes": len(data),
                       "sha256": digest, "license": license_id, "license_evidence": evidence})

    report = {"schema_version": 1, "checkpoint": checkpoint, "files": result}
    print(json.dumps(report, indent=2))
    if not apply:
        return

    branch = git(repo, "branch", "--show-current").decode().strip()
    if not branch.startswith("archive/") or git(repo, "status", "--porcelain").strip():
        raise ValueError("Prepare from a clean archive/ branch")
    changelog = within(repo, "CHANGELOG.md")
    original = changelog.read_bytes()
    title, separator, body = original.decode("utf-8").partition("\n")
    if not separator or not title.startswith("# "):
        raise ValueError("Expected a Markdown changelog")
    update = f"{title}\n\n## {checkpoint} ({date.today().isoformat()})\n\n- {summary}\n\n{body.lstrip()}"

    report_path = f"reports/sync-{checkpoint}.json"
    additions[report_path] = (json.dumps(report, indent=2) + "\n").encode()
    if any(within(repo, name).exists() for name in additions):
        raise ValueError("An archive destination already exists")
    head = git(repo, "rev-parse", "HEAD").decode().strip()
    git(repo, "update-ref", f"refs/archive-backups/{head}", head)
    written = []
    temporary_path = changelog.with_name(".source-archive-CHANGELOG.tmp")
    temporary_created = False
    try:
        for name, data in additions.items():
            dest = within(repo, name)
            dest.parent.mkdir(parents=True, exist_ok=True)
            with dest.open("xb") as file:
                written.append(dest)
                file.write(data)
        with temporary_path.open("xb") as file:
            temporary_created = True
            file.write(update.encode())
        os.replace(temporary_path, changelog)
    except BaseException:
        for dest in written:
            dest.unlink()
        if temporary_created and temporary_path.is_file():
            temporary_path.unlink()
        raise
    print(f"Prepared {len(additions) - 1} unique files. Backup: refs/archive-backups/{head}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[1])
    modes = parser.add_subparsers(dest="mode", required=True)
    modes.add_parser("verify")
    inventory = modes.add_parser("inventory")
    inventory.add_argument("source_root", type=Path)
    for name in ("plan", "prepare"):
        mode = modes.add_parser(name)
        mode.add_argument("source_root", type=Path)
        mode.add_argument("review", type=Path)
    modes.add_parser("publish")
    options = parser.parse_args()
    repo = options.repo.resolve(strict=True)
    try:
        if options.mode == "verify":
            verify(repo)
        elif options.mode == "inventory":
            print(json.dumps(scan("local", options.source_root.absolute()), indent=2))
        elif options.mode in {"plan", "prepare"}:
            prepare(repo, options.source_root.resolve(strict=True),
                    read_json(options.review), options.mode == "prepare")
        else:
            branch = git(repo, "branch", "--show-current").decode().strip()
            remote = git(repo, "remote", "get-url", "--push", "origin").decode().strip()
            if remote not in {CANONICAL, CANONICAL + ".git"}:
                raise ValueError("Unexpected GitHub push remote")
            if not branch.startswith("archive/") or git(repo, "status", "--porcelain").strip():
                raise ValueError("Publish a committed archive/ branch from a clean checkout")
            verify(repo)
            verify_outgoing(repo)
            git(repo, "push", "--set-upstream", "origin", f"HEAD:refs/heads/{branch}", capture=False)
    except (ValueError, KeyError, TypeError, OSError, subprocess.CalledProcessError) as error:
        print(f"Archive operation failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
