#!/usr/bin/env python3
"""Read-only local source inventory. Output is a review manifest, never a publish list."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import stat

EXTENSIONS = {
    ".c", ".h", ".cc", ".cpp", ".hpp", ".m", ".mm", ".metal", ".rs",
    ".py", ".sh", ".command", ".patch", ".diff", ".toml", ".cmake",
}
SKIP_DIRS = {
    ".git", ".cache", "__pycache__", "target", "node_modules", "runs",
    "logs", "cache", "caches", "input", "inputs", "game", "games",
    "storage", "saves", "captures", "shader-dumps", "native-shaders",
    "external", "venv", ".venv", "bin", "output", "outputs",
}
MAX_BYTES = 4 * 1024 * 1024

def skip_dir(name):
    n = name.casefold()
    return (n in SKIP_DIRS or n.endswith((".app", ".framework", ".dylib"))
            or "baremetal-v42-aot" in n or n.startswith("gta6")
            or "icloud" in n or "cloudstorage" in n
            or n in {"mobile documents", "cloud docs"})

def candidate(name):
    n = name.casefold()
    if any(x in n for x in ("credential", "secret", "token", "private_key", ".env")):
        return False
    return Path(n).suffix in EXTENSIONS or n in {"makefile", "cmakelists.txt", "license", "copying"}

def scan(label, root):
    rows, errors = [], []
    if root.is_symlink() or not root.is_dir():
        return {"label": label, "status": "missing_or_symlink", "files": [], "errors": []}
    def err(exc):
        errors.append({"kind": type(exc).__name__})
    for base, dirs, files in os.walk(root, followlinks=False, onerror=err):
        here = Path(base)
        dirs[:] = sorted(d for d in dirs if not skip_dir(d) and not (here / d).is_symlink())
        for name in sorted(files):
            if not candidate(name):
                continue
            p = here / name
            rel = p.relative_to(root).as_posix()
            try:
                st = p.lstat()
                if not stat.S_ISREG(st.st_mode) or st.st_size > MAX_BYTES:
                    continue
                with p.open("rb") as f:
                    data = f.read(MAX_BYTES + 1)
                if len(data) > MAX_BYTES or b"\x00" in data:
                    continue
                data.decode("utf-8")
                rows.append({"path": rel, "bytes": len(data),
                             "sha256": hashlib.sha256(data).hexdigest(),
                             "review_status": "not_reviewed"})
            except (OSError, UnicodeError) as exc:
                errors.append({"path": rel, "kind": type(exc).__name__})
    return {"label": label, "status": "partial" if errors else "scanned",
            "files": rows, "errors": errors}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("roots", nargs="+", metavar="LABEL=LOCAL_DIRECTORY")
    args = parser.parse_args()
    roots = []
    labels = set()
    for arg in args.roots:
        label, sep, path = arg.partition("=")
        if not sep or not re.fullmatch(r"[A-Za-z0-9_-]+", label) or not path or label in labels:
            parser.error("Use a unique LABEL=LOCAL_DIRECTORY")
        labels.add(label)
        roots.append(scan(label, Path(path).expanduser()))
    report = {
        "schema_version": 1,
        "scope": "local source candidates for manual license, privacy and provenance review",
        "complete_source_history_verified": False,
        "automatic_upload": False,
        "roots": roots,
        "candidate_count": sum(len(r["files"]) for r in roots),
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))

if __name__ == "__main__":
    main()
