# V42 — BareMetalVI ARM64 AOT research checkpoint

Updated 2026-12-02. **Latest proposed change: V42.5.3 (local patch procedure supplied; compilation and tests pending). Latest running candidate reported: V42.5.2.** All results below are maintainer-reported local terminal/HUD observations, not independent CI or a public playable release.

## Provenance and architecture

- Apple M1 Max, 32 GiB unified memory; upstream [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI) pinned at [31ec834e](https://github.com/BareMetalVI/BareMetalVI/tree/31ec834e583b49942413437665aba5c0834a07a7); Rust 1.98.1.
- V42 uses upstream's experimental ARM64 AOT path with a Mach-O ARM64 host, Rust HLE and direct Metal backend. It is separate from the V41 hybrid Wine/D3DMetal experiment and [Graphics macOS](https://github.com/fabriziodee/3r1-Graphics-macOS). Do not attribute upstream work to 3r1.
- Local host and lifted modules compiled; the AOT output was verified as ARM64. This is not an official native game port or proof that all game instructions, graphics effects and resources are correct. No end-to-end zero-copy claim.
- Local inputs, derived executable modules, save data and caches stay outside Git. No game data or proprietary binaries are published.

## Development history

| Checkpoint | Evidence | Status |
| --- | --- | --- |
| V42.1 | ARM64 host compiled | Local build passed |
| V42.2.1 | 18 ARM64 dylibs, including shared runtime; AOT completed | Local build passed |
| V42.3 | Initial black output, then visible opening sequence | Partial rendering |
| V42.3.2 | Increased per-process file descriptor limit; zero subsequent "Too many open files" errors reported | Observed |
| V42.3.5–6 | Offline prewarm: 4,670 containers, 4,664 already cached, 1 translated, 5 refused, 0 damaged; 28.3 s; zero mesh pairs | Local run completed; cached results can include refusals |
| V42.3.6 | Existing local 3% story save copied with checksum verification; free-roam scene visible, HUD 2.0 FPS / 508.5 ms | Local visual evidence |
| V42.4.2 | Full pool residency opt-in; HUD 3.9 FPS / 254 ms | Observed, uncontrolled comparison |
| V42.5 | Native frame profiler enabled; four HUD samples 5.9, 3.9, 3.9, 4.0 FPS | Peak 5.9, not sustained |
| V42.5.1 | Upstream descriptor batch check mode: 30 displayed submission summaries, 197,228 comparisons, 0 differences, 0 invalidations | Sampled descriptor equality, not full renderer proof |
| V42.5.2 | Descriptor batch acceleration requested, runtime reached world; 15 recent profiler intervals analyzed | Running local experiment; no controlled gain established |
| V42.5.3 | Proposed contiguous-page-run builder optimization and reference equality tests in native/addr.rs | Pending local build, tests and benchmark |

## Performance and memory

Output target configured at 1280x720, Series S profile, upscaler setting 6. These are configuration values, not an independently verified internal render resolution. HUD samples were not matched A/B runs; shader warm-up, scene workload and background activity differed.

| Metric | V42.5.2, 15 recent intervals |
| --- | --- |
| Wall-time median | 370.5 ms |
| GPU busy-union median (lagged interval accounting) | 144.5 ms |
| Lock acquisitions | about 12,600–13,100 per interval |
| Descriptor remirroring | 59.7–83.8 ms |
| Memory table rebuild | 0–58.6 ms |
| GPU utilization (system snapshot) | 80% |
| Swap used (snapshot) | 1,405.44 MiB |
| memory_pressure available indicator | 17% |

Timers overlap; never add them as independent stages. Lock wait accumulates across threads. GPU union refers to earlier present boundaries, not the current wall sample. The later workload had more draws than the preceding run. No controlled speedup is established for descriptor batching. Full residency can increase wired memory pressure on 32 GiB systems; monitor it and revert to heap-only if required.

## V42.5.3 proposed change

The [proposed source patch](../baremetal/proposals/v42.5.3-memory-table.patch) is archived against the pinned upstream revision. It is not a verified export of the locally applied patch; build and tests are still pending.

Upstream [addr.rs](https://github.com/BareMetalVI/BareMetalVI/blob/31ec834e583b49942413437665aba5c0834a07a7/crates/baremetal-gpu/src/native/addr.rs) rebuilds the two-level 64 KiB page table on mapping changes. The proposed local change groups contiguous pages with identical pair index and address bias, stopping at mapping, pool, 2 GiB chunk, level-2 block and 40-bit address boundaries. Preserve pair allocation order, epoch, null entries and immutable in-flight table lifetimes. Retain the reference builder under tests and compare entire output vectors, pair identities and epochs, including boundary cases and pool release/reuse. This accelerates full rebuilds; it is **not** an incremental table implementation.

Acceptance: source matches pinned upstream before patch; backup source and host; run original and new Rust tests serially; build ARM64 host only; preserve AOT and cache; rollback on failure; then compare same save/route/settings with profiler off for FPS and on for diagnostics. No verified V42.5.3 test, build, patch digest or FPS result is available yet. Do not mark complete.

## Next gates

1. V42.5.3 exact tests, ARM64 host build, local provenance and matched comparison.
2. Descriptor and allocation-generation reuse without stale aliases; reduce global lock contention without removing ordering guarantees.
3. Profile expensive GPU passes and improve actual execution; CPU-only optimization cannot meet the 33.3 ms budget.
4. Verify sustained 10, 15 and 30 displayed gameplay FPS with frame-time distribution, responsiveness, visual review and memory pressure.
5. Review source/license and publish only permitted source changes and sanitized evidence.

Keep V41 and Graphics macOS fallback paths unchanged. R1–R4 for the historical hybrid integration remain separate and open. No public binary, save, shader dump, derived game code or Apple converter is distributed. Respect upstream GPL-3.0 and applicable licenses.

## Sintesi italiana

Host ARM64 AOT di BareMetalVI compilato e scena free roam visibile su M1 Max 32 GB. Picco HUD osservato 5,9 FPS; non una media stabile. La V42.5.2 è un esperimento di batching, non un miglioramento prestazionale dimostrato. V42.5.3 propone il raggruppamento delle pagine contigue, con confronto esatto contro l'algoritmo originale: build e test ancora da confermare. Obiettivo 30 FPS reali, non raggiunto. Il percorso V41 ibrido e Graphics macOS restano separati.