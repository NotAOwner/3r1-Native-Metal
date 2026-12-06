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

APPROVED_TEST_FIXTURES = {'engine/crates/baremetal-metal/tests/affine.dxil': 'f3513e9102aea3046f1850d02bc5d540523ae6e2', 'engine/crates/baremetal-metal/tests/fixtures/heap_ps.dxil': '6a6f12d12270f1356f4afcea1141d2e2cf7242ad', 'engine/crates/baremetal-metal/tests/fixtures/heap_rw.dxil': '9c9733c32cf19af6b94e5fcc07265203c3c1c0aa', 'engine/crates/baremetal-metal/tests/fixtures/mesh_exec_ms.dxil': '62349933bedff4487ce1905a5e8e15234cf0f95d', 'engine/crates/baremetal-metal/tests/fixtures/mesh_fullscreen_ms.dxil': '98f9a32e6e6d1fcdb5b733ca0bee6ccdf2de73d4', 'engine/crates/baremetal-metal/tests/fixtures/mesh_limit_ms.dxil': '06dfcb7a8005c955eb6a4f6c3b1f4190b90ed71d', 'engine/crates/baremetal-metal/tests/fixtures/mesh_limit_ps.dxil': '78fe5a13693b385405d38aec629a45d3cd9da9d4', 'engine/crates/baremetal-metal/tests/fixtures/mesh_over_ms.dxil': '57fbe413e41b14568d0748555a133cc1e99e6792', 'engine/crates/baremetal-metal/tests/fixtures/mesh_part_ms.dxil': '2b7ddd8a603e7cff461d92a85f8c538168950720', 'engine/crates/baremetal-metal/tests/fixtures/mesh_part_right_ms.dxil': '0823ec31a8fd43867187996f47aad404f7d289cd', 'engine/crates/baremetal-metal/tests/fixtures/mesh_ps.dxil': '9d48bb307f03b684d1fc3bee3bf343e16d77230c', 'engine/crates/baremetal-metal/tests/fixtures/mesh_solid_ps.dxil': '866382523157b30e2942a557fb17489bf984cd54', 'engine/crates/baremetal-metal/tests/fixtures/sample2d.dxil': '6cc504e097aef7862944e12dddc7c1ac28bd41c8', 'engine/crates/baremetal-metal/tests/fixtures/sample2d_grad.dxil': '25d9957790bf1eaf794549a93b55f02ea3979ee9', 'engine/crates/baremetal-metal/tests/fixtures/sample2darray.dxil': 'b9c2dfee32c43f0d83a8dd538713064982072a43', 'engine/crates/baremetal-metal/tests/fixtures/sample3d.dxil': '4ea600e3adfd9ed8b81b22b14db354a5ca3f6267', 'engine/crates/baremetal-metal/tests/fixtures/tex_fill.dxil': '48f0f395eadfe24633aba39ec3ec6439cd4d79f8', 'engine/crates/baremetal-metal/tests/fixtures/tri_as.dxil': '9c61984dbeb9dc563c3f179e2ef665f1d6852664', 'engine/crates/baremetal-metal/tests/fixtures/tri_ms.dxil': '0ede64553adce6d5c3f2e78878b00ab481ea6c36', 'engine/crates/baremetal-metal/tests/fixtures/tri_ms_payload.dxil': 'ab203dc9714e090f4da053d28eb426d0db7b5fd7', 'engine/crates/baremetal-metal/tests/fixtures/tri_ps.dxil': '5fcc9a8b6dace40a35216b40f8357bd4f33aef3a', 'engine/crates/baremetal-metal/tests/fixtures/tri_vs.dxil': '24a264ee0bde193040c33e9e3ec0f516bb348b07', 'engine/crates/baremetal-metal/tests/fixtures/uint_fill.dxil': '1af2c459245b7015af7abb1ac73901f309fcdaf0', 'engine/crates/baremetal-metal/tests/fixtures/water_minmax_fill.dxil': 'b531b02fe4a0987bc131be2f912683c7e01996bc'}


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
        if path in APPROVED_TEST_FIXTURES:
            if sha != APPROVED_TEST_FIXTURES[path]:
                failures.append((path, "fixture hash mismatch"))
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
