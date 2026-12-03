#!/usr/bin/env python3
"""Reject common game payloads, compiled binaries and secret-file names in Git's index.

This is a preventive, source-only publication check, not a copyright or secret audit.
"""
import subprocess
import sys
from pathlib import PurePosixPath

BLOCKED = set("""
.rpf .ttpf .xvd .xvc .xex .msixvc .iso .nsp .xci .pak .sav .save
.exe .dll .dylib .so .a .o .obj .bin .lib .pdb .metallib .air
.dxil .dxbc .fssm .spv .spvasm .dds .bk2 .awc .r9modeldata .glb
.ogg .wav .zip .7z .rar .tar .gz .bz2 .xz .zst .trace .gputrace
.dmp .core .pem .key .p12 .pfx .mobileprovision
""".split())
MAGICS = (
    b"RPF9", b"9FPR", b"TTPF", b"RSC7", b"RSC8", b"RSCC",
    b"XBCH", b"FSSM", b"DXBC", b"DDS ", b"ADAT", b"TADA",
    b"OggS", b"KB2", b"BIK", b"glTF",
    b"\x03\x02\x23\x07", b"\x07\x23\x02\x03",
    b"\x7fELF", b"\xfe\xed\xfa\xce", b"\xce\xfa\xed\xfe",
    b"\xfe\xed\xfa\xcf", b"\xcf\xfa\xed\xfe",
    b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca",
    b"\xca\xfe\xba\xbf", b"\xbf\xba\xfe\xca",
    b"!<arch>\n", b"PK\x03\x04", b"PK\x05\x06",
    b"7z\xbc\xaf\x27\x1c", b"Rar!\x1a\x07",
    b"\x1f\x8b", b"BZh", b"\xfd7zXZ\x00", b"\x28\xb5\x2f\xfd",
    b"version https://git-lfs.github.com/spec/v1",
)

def blocked_path(path):
    name = PurePosixPath(path).name.lower()
    return (PurePosixPath(name).suffix in BLOCKED
            or name == ".env" or name.startswith(".env.")
            or name in {"id_rsa", "id_ed25519", "credentials.json"})

def blocked_bytes(data):
    return (data.startswith(MAGICS)
            or data.startswith(b"MZ")
            or data[0x200:0x208] == b"msft-xvd"
            or data[257:262] == b"ustar"
            or (data.startswith(b"RIFF") and data[8:12] == b"WAVE"))

def git(*args):
    return subprocess.check_output(["git", *args])

def main():
    failures = []
    records = git("ls-files", "--stage", "-z").split(b"\0")
    for record in records:
        if not record:
            continue
        meta, raw_path = record.split(b"\t", 1)
        mode, sha, stage = meta.decode("ascii").split()
        path = raw_path.decode("utf-8", "surrogateescape")
        if stage != "0" or mode not in {"100644", "100755"}:
            failures.append((path, "unsupported index entry"))
            continue
        if blocked_path(path):
            failures.append((path, "blocked file name or extension"))
            continue
        # Read the staged Git blob, not a possibly modified worktree file.
        data = git("cat-file", "blob", sha)
        if blocked_bytes(data):
            failures.append((path, "blocked file signature"))
    for path, reason in failures:
        print(f"{path!r}: {reason}")
    print(f"Source-only publication check: {len(failures)} blocked entries.")
    return int(bool(failures))

if __name__ == "__main__":
    sys.exit(main())
