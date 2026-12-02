# BareMetalVI track — V42

Upstream: [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI), pinned to `31ec834e583b49942413437665aba5c0834a07a7` (GPL-3.0). Upstream supplies the native host, HLE, shader translator and AOT path. Retain its license and attribution.

- [V42.5.3 proposed source patch](proposals/v42.5.3-memory-table.patch): archived from the proposed development procedure against the pinned upstream source. The patch text has been retrieved from GitHub after publication; it has not been compiled or run on a Mac by the publisher. The exact local applied patch, binary and test evidence remain pending.
- [Technical checkpoint](../docs/V42_BAREMETALVI.md): performance observations and milestones.

The proposal groups contiguous 64 KiB pages within the same pair and table block. It retains a test-only reference implementation and compares the entire table and pair state. It is not incremental table rebuilding. Do not apply it to a different upstream revision.

Before testing in an isolated upstream checkout, verify the upstream revision, retain a clean backup, run `git apply --check` with the patch and run the existing and new address tests serially. Do not rebuild game-derived AOT modules solely for this host-only experiment unless ABI compatibility requires it.

This folder is an archive of original research proposals, not a standalone launcher or a playable release. No derived game code, assets, save files, extracted shader containers or Apple converter binaries belong in it. The V41 hybrid track remains separate.
