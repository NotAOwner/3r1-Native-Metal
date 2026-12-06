# BareMetalVI track — V48.0

Upstream [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI/tree/31ec834e583b49942413437665aba5c0834a07a7)
supplies the native host, HLE, shader translator and AOT path.
Revision `31ec834e583b49942413437665aba5c0834a07a7` is the GPL-3.0 base for the
patches. See the [GPL text](../upstream-notices/LICENSE).

- [V48.0 unified engine source delta](patches/v48.0-unified-engine.patch) supersedes the earlier checkpoint as a cumulative patch against the same pinned upstream. Do not stack it on V42.5.3. 107,120 bytes; SHA-256 `6f791f6378ece96d0770832772a9e52d31c644b99a359f97d4bad469a5429e3e`. See [archive manifest](../reports/sync-v48.0.json) and [PR #6](https://github.com/fabriziodee/3r1-Native-Metal/pull/6). Local ARM64 build and free roam observed; geometry draw integration and sampler semantics remain open.
- [Actual V42.5.3 patch](patches/v42.5.3-memory-table.patch) was recovered from
  the local checkpoint dated 2026-12-02 and matches the working Git diff
  byte for byte. It is 5,537 bytes. SHA-256:
  `c588adf8e5877d8b767130eb62692079fc09d446650c64469efb6ee42b20334a`.
- [Earlier V42.5.3 proposal](proposals/v42.5.3-memory-table.patch) is the
  separately archived proposed implementation. It is 9,718 bytes. SHA-256:
  `675a90826911b54e5afa857f920ef5bff0301f77439946264335ba7acc228116`.
- [Technical checkpoint](../docs/V42_BAREMETALVI.md) records build and test
  evidence and prior performance observations.

For normal V48.0 builds, use [engine/](../engine/) and the [source-first tutorial](../docs/TUTORIAL_V48.md). Do not apply the cumulative patch again to that tree.

For historical patch reconstruction only: in a clean checkout of the pinned upstream, use `git apply --check` with the
actual patch, then apply it and run the address tests serially under Rust 1.98.1.
This host-only memory-table change can be tested using synthetic inputs.
