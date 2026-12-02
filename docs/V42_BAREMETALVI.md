# V42 — BareMetalVI ARM64 AOT research checkpoint

Updated 2026-12-02. **V42.5.3 is archived from the exact locally applied source. V42.5.2 remains the last reported gameplay candidate.** The V42.5.3 address tests were reproduced from a clean copy of pinned upstream. Historical HUD observations come from the maintainer’s local sessions.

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
| V42.5.3 | Applied contiguous-page-run builder optimization and reference equality tests in native/addr.rs | ARM64 release build and 11 address tests reproduced; gameplay benchmark pending |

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

## V42.5.3 applied source and verification

The [recovered patch](../baremetal/patches/v42.5.3-memory-table.patch) matches
the local Git diff byte for byte. It applies to upstream revision
`31ec834e583b49942413437665aba5c0834a07a7`. The [earlier
proposal](../baremetal/proposals/v42.5.3-memory-table.patch) is a different
patch and remains available for historical reference.

The builder groups contiguous 64 KiB pages that share the same pair index
and address bias. Runs end at the mapping, pool, chunk, level-2 block or
40-bit address boundary. The test-only reference checks table words, pair
identities and epochs, including pool release and reuse.

The local checkpoint logs record a successful release build and 11 passed
address tests. An isolated checkout reproduced the 11 tests and built a
Mach-O ARM64 release host with Rust 1.98.1.
No V42.5.3 gameplay measurements are available. The archive work reused no
game-derived inputs and compiled only the synthetic test suite and host.

From the upstream source at the pinned revision:

```sh
git apply --check /path/to/3r1-Native-Metal/baremetal/patches/v42.5.3-memory-table.patch
git apply /path/to/3r1-Native-Metal/baremetal/patches/v42.5.3-memory-table.patch
rustup run 1.98.1 cargo test --locked --release -p baremetal-gpu --lib native::addr:: -- --test-threads=1
rustup run 1.98.1 cargo build --locked --release -p baremetal
```

## M4 Max reproduction — 2 December 2026

A fresh checkout of the pinned BareMetalVI revision plus the exact applied
patch was built on Apple M4 Max, 128 GiB, macOS 27.2.1, with native Rust 1.98.1.
The resulting working diff matched the published patch byte for byte
(SHA-256 `c588adf8e5877d8b767130eb62692079fc09d446650c64469efb6ee42b20334a`).

- Serial release address tests: **11 passed, 0 failed, 0 ignored**;
  1,026 other tests were filtered out and were not run.
- Release host build passed. `file` and `lipo -archs` identify a Mach-O ARM64
  executable; `--help` and `run --help` both exit successfully.
- Host SHA-256:
  `53a4a597c958e77c22b2fc35b5798b473334ba75f73f53b9bb78b2b5b1c39f61`.
- Existing compiler warnings remain. These initial host/address checks alone
  do not establish a clean lint run, GPU-output equality, gameplay or a speedup.
  The subsequent local module and rendering checks are recorded below.

The commands above were run with `CARGO_BUILD_TARGET=aarch64-apple-darwin`,
`CARGO_BUILD_JOBS=4`, a separate output directory and the pinned toolchain's
`bin` first on `PATH`. No game-derived inputs or Apple converter files were
needed for these host/address checks.

### M4 Max module build and bounded startup

A subsequent local check used the runtime-recognized Series 1.0.2.1 input and
isolated saves/cache. Inputs, generated code, libraries and raw logs remain
outside Git; only aggregate observations are recorded here.

- AOT translation reported **453,783 functions, zero stubs**, across 17 input
  images. All 332 objects compiled and all **18 libraries** (including the
  shared runtime) linked and were verified as Mach-O ARM64. This is a build
  result, not proof of semantic correctness for every translated function.
- Apple-signed Metal Shader Converter 3.0 and 4.0 beta 3 each passed
  `triangle_offscreen` and `mesh_triangle_direct_and_indirect_read_title_memory`
  from `baremetal-metal`, with `BAREMETAL_REQUIRE_GPU=1` and one test thread:
  **four passed, zero failed or ignored**. Other GPU tests were not run.
- A non-executing load check completed successfully: seven required title DLLs
  mapped; the main executable bound 53 HLE, 325 host and 209 title imports,
  with zero stubs and no missing title DLLs.
- With converter 3.0, Series S, requested 1280x720/upscaler 6, and explicit
  `BAREMETAL_LOG=info`, a 150-second headless run reached **logged frame 2,624**.
  The last native draw sample reported **38,488 recorded and encoded draws**,
  with zero missing pipelines, missing textures or dropped draws in that sample.
- Shader preparation reported 2,833 containers: 2,823 cached, one translated,
  nine newly refused and zero damaged, in 59 seconds. The cached count included
  22 cached refusals: 31 refused containers at that warm-up, not nine total.
- The timed stop returned the host's expected code 143 after 150.214 seconds,
  with zero GPU work left queued, no fatal fault logged and no missing-function
  exit. Earlier checks inherited a warnings-only filter, so their missing frame
  logs cannot establish whether frames were produced.
- A clean unpatched reference host at the same pinned revision was also built
  as ARM64 and passed `--help`; no matched gameplay comparison has been run.

The observed frames may include startup, menus or movies. Their visual contents
and free-roam gameplay were not inspected, and the frame count is not an FPS
measurement or a demonstrated improvement over the reference.

A subsequent windowed check used manual input with a ten-minute limit. macOS
confirmed the window was present, and the tester observed a grey background
with start/account controls. The 600.449-second run ended with expected code
143, zero GPU work left and no fatal fault. Its highest logged frame was
11,840; the last sample recorded and encoded 110,239 draws, with no missing
pipelines/textures or dropped draws. This establishes visible startup UI and
a clean bounded stop, not gameplay or a performance result. That session did
not establish progression past the start/account screen.
That run's preparation covered 3,013 containers: 3,003 cached (60 cached
refusals), two newly translated, eight newly refused and zero damaged, in
74 seconds. These are different observed container sets, not a before/after
regression comparison. An early cache inventory found 68 stored refusal records:
66 descriptor-as-data refusals and two uneven lockstep-barrier refusals.
A later inventory during the run found 138 records (136 descriptor-as-data
and two uneven-barrier), as additional programs were encountered.
Cache records may include translation-option variants. Both categories arise
in the GFX10-to-DXIL translator before Apple Metal Shader Converter; changing
converter version alone cannot resolve those translation guards.

### M4 Max character screens and refusal audit

In a later manual session the tester reported reaching the character screens.
Progression to the next screen and free-roam gameplay remain unverified. The
recorded run reached its requested 600-second limit and stopped cleanly after
600.226 seconds, with zero GPU work queued and no fatal fault logged. Its highest
logged frame was 7,168; the last sample recorded and encoded 67,349 draws with
zero missing pipelines/textures or dropped draws. No runtime refusal/work-drop
events were found in that log. These counters do not establish correct output
for every effect or identify why progression may fail. The next local manual
test has a 30-minute limit; a longer limit does not fix shader translation.

The startup count of 205 cached refusals grew as the runtime encountered more
programs. A subsequent audit identified **256 refused shaders among 21,565
observed containers**, using the exact translator build identity, encoding and
native options. Container identities and refusal-record BLAKE3 checksums
verified, with no missing entries or checksum failures. This is an observed
corpus count, not a whole-game compatibility percentage or a regression against
the earlier, smaller inventories.

| Refusal category | Observed count |
| --- | ---: |
| Descriptor read only as ordinary data | 179 |
| Lane-mask join with an untracked data value | 47 |
| Mask read as a number after a vector instruction | 26 |
| Barrier not proven uniform across console waves | 4 |
| **Total** | **256** |

All 256 reproduced with **the same refusal messages** on BareMetalVI snapshot
[`a6c654dc`](https://github.com/BareMetalVI/BareMetalVI/commit/a6c654dcede065cd56d280fcc2a7682aea5d76c1).
Of those results, 245 used unmodified upstream; the remaining 11 used temporary
diagnostic printing without changes to lowering decisions. The original
verified translation cache supplies the pinned `31ec834e` baseline. A redundant
uncached baseline sweep was stopped before completion and is not reported as a
passing or completed test. The diagnostic edits were removed from the source
checkout afterward; no production shader change was installed.

Representative diagnostics point to sampler-descriptor words read as data and
to whole-quad pixel masks entering a numeric-mask path. These observations cover
representatives, not every shader in those categories. All four categories are
refused before Apple Metal Shader Converter; no converter-version workaround or
compatibility fix has been validated. Next work needs original synthetic cases
for the missing descriptor/mask semantics, proof of barrier convergence, and
before/after corpus plus native-rendering checks for any proposed fix. Shader
inputs, derived outputs, diagnostics and raw logs remain private; this record
contains only aggregate observations.

For upstream `tools/macos/lift-all.sh`, unset `CARGO_BUILD_TARGET`: that script
expects its tools under the target directory's native `release/` folder. Keep
`BAREMETAL_NO_HANG_WATCHDOG=1`, `BAREMETAL_UPSCALER=6` and
`BAREMETAL_OUTPUT=1280x720` consistent between lifting and running. This build
used four compiler workers, then six with completed objects preserved and the
original compiler flags and input hashes rechecked. Runtime checks used the
shared game lock and a clean SIGTERM stop, with all outputs outside the repo.

## Next gates

1. Confirm progression beyond the character screens and validate gameplay; investigate the four refusal categories before drawing conclusions about missing rendering. Then run a matched V42.5.3 gameplay comparison under the same settings, route and workload.
2. Descriptor and allocation-generation reuse without stale aliases; reduce global lock contention without removing ordering guarantees.
3. Profile expensive GPU passes and improve actual execution; CPU-only optimization cannot meet the 33.3 ms budget.
4. Verify sustained 10, 15 and 30 displayed gameplay FPS with frame-time distribution, responsiveness, visual review and memory pressure.
5. Review source/license and publish only permitted source changes and sanitized evidence.

Keep V41 and Graphics macOS fallback paths unchanged. R1–R4 for the historical hybrid integration remain separate and open. No public binary, save, shader dump, derived game code or Apple converter is distributed. Respect upstream GPL-3.0 and applicable licenses.

## Sintesi italiana

Host ARM64 AOT di BareMetalVI compilato e scena free roam visibile su M1 Max 32 GB. Picco HUD osservato 5,9 FPS; non una media stabile. La V42.5.2 è un esperimento di batching, non un miglioramento prestazionale dimostrato. La patch effettiva V42.5.3 raggruppa le pagine contigue. La build release dell’host ARM64 e gli 11 test sono stati ripetuti in una copia isolata. La misura in gioco resta da eseguire. Obiettivo 30 FPS reali, non raggiunto. Il percorso V41 ibrido e Graphics macOS restano separati.
