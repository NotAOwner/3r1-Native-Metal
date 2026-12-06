# Changelog

## v48.0 (2026-12-06)

- Merge the materialized native engine source in PR #7 (`c2a5bfa`): 733 engine files, pinned GPL-3.0 upstream and 24 hash-verified synthetic fixtures.
- Externalize BCPack tables; no proprietary table file is distributed.
- Validate the public source locally: ARM64 build and CLI, 674 shader and 1,022 GPU-crate tests passed, zero failures, 21 ignored; PR #7 public checks 8/8.
- Consolidate bilingual README, source-first tutorials and active roadmap; add ARM64 build CI in PR #8 (result pending verification).
- Archive the V48.0 unified engine source delta; local ARM64 build and gameplay observed, experimental shader paths remain incomplete.

## Shader-first research checkpoint — 2026-12-06

- V45–V45.1: local bounded BDD memoization, conservative uniformity analysis, 25,781 of 25,985 unique offline containers translated; 665 shader tests passed.
- V45.6: all 195 geometry targets converted and loaded on Metal in an isolated experiment; draw integration remains open.
- V46: 54 of 57 runtime-derived compute targets made offline with experimental sampler recovery; semantic equivalence unproven. Lane-mask recovery remains open.
- V47: native free roam, direct UMA reads, texture scanner tuning and descriptor batching; 37,053,175 valid descriptor word comparisons with zero differences.
- V47.7: experimental fence-on-barrier profile, 530 retrospectively matched sample pairs with observed median frame time 300.75 → 268.75 ms; not a controlled identical-scene benchmark.
- V48 scheduler research paused; no validated new build. Shader correctness and eligible source synchronization are the next gates.
- At the time of this earlier checkpoint, the update was documentation and aggregate evidence only. The V48.0 delta and materialized source were subsequently published in PRs #6 and #7; no game binary or extracted shader data is distributed. See [checkpoint](docs/V45_V48_SHADER_CHECKPOINT.md).

## Public validation and independent reproduction — 2026-12-03

- Merge dev-erik's PR #2: separate N4134 refusal diagnostics, reject mixed N412/N4134 inputs, add hosted Python validation on macOS and Ubuntu.
- Record independent M4 Max V42.5.3 build, 11 selected address tests, four selected GPU tests and bounded startup/character-screen rendering; no free-roam confirmation on M4 Max.
- Record 256 reproduced shader refusals in 21,565 observed containers; no production lowering fix or matched FPS improvement.
- Contributor revision: 94 Python tests, 91 archive paths and 63 public manifest entries verified.

## Source recovery — 2026-12-02

- Recover original Native UMA, bridge, texture, shader, execution and typed-buffer source alongside a standalone structural test.
- Archive the exact applied V42.5.3 BareMetalVI patch and its build and test evidence. Preserve the earlier proposal.
- Add SHA-256 verification, CI and a reviewed workflow for future archive updates.

All entries describe experimental local development. A compiled component is not necessarily validated in gameplay, and a checkpoint is not a packaged release.

## 2026-12-02 — V42.1–V42.5.3 (local research)

- V42.1–2.1: upstream BareMetalVI ARM64 host and AOT modules built locally.
- V42.3.2–6: file descriptor limit fix, offline shader prewarm (4,670 containers), existing local save imported and free-roam scene visible.
- V42.4.2: opt-in full pool residency; 3.9 HUD FPS observed.
- V42.5: native profiler, peak HUD 5.9 FPS; not sustained.
- V42.5.1: 197,228 sampled descriptor comparisons without differences or invalidations.
- V42.5.2: experimental batch acceleration; no matched speedup demonstrated.
- V42.5.3: exact applied contiguous-page-run patch archived; local release build and 11 selected address tests passed. Matched gameplay benchmark pending. Not an incremental table implementation.
- See [technical checkpoint](docs/V42_BAREMETALVI.md); no proprietary files, derived title code or binaries published.

## 2026-12-01 — V41.2 local checkpoint and public project organization

- V41 ARM64 typed-buffer view library compiled; bounded cache for shared-buffer views.
- V41.1 existing shadow buffer and descriptor mapping paths identified.
- V41.2 isolated Rust runtime build succeeded in 86 seconds with 12 warnings. Original dispatch and reference runtime retained; live binding and FPS gain pending.
- Created local Project Master inventory and continuity checkpoint without relocating heavy files.
- Updated bilingual documentation, architecture, roadmap, reproduction and public status. Historical sources retained; newer local source export still pending.

## 2026-11-30 — V37.5–V40 research

- Bounded paired live execution and persistent scheduling experiments; 156 native dispatch completions reported in V38.1. No controlled FPS gain established.
- V39.2 recovered three shader inputs locally. V39.7.3 ARM64 assembler positive control passed; two target conversion failures remain.
- Persistent buffer research progressed; full Metal capture attempts were incomplete and are not being repeated.

## 2026-11-30 — V37 development update

### V37 / V37.1
- Compiled the ARM64 service and x86-64 Unix bridge with producer and consumer pipeline support.
- Added RG32Float support and transport/decoding for the producer's 112-byte constant payload.
- Proposed V37.1 Rust integration with separate producer and consumer job IDs, producer original-output comparisons and existing consumer replacement. Pending compilation/live evidence.

### V36.9
- Persistent XPC connection, service preloading, three reusable Metal buffers.
- Four successful replacement jobs; first enqueue 10.784 ms in the reported run (not a controlled A/B).
- No sustained FPS gain verified.

### V36.8 / V36.8.1
- Coalesced writeback fence with subsequent same-queue submission; first V36.8 run stayed synchronous.
- V36.8.1 merged four synthetic gates and reported four shared-fence completions.
- Preserved retained resources until completion.

### V36.7
- Omitted four original consumer dispatches and completed four native replacements.
- Admission fallback before suppression; fail-closed after suppression.

### V36.6 / V36.6.1
- Added execute-only mode and bounded completion acknowledgement.
- Four ordered writebacks validated while the original dispatch remained active.

### V36.5.1–V36.5.3
- Compiled native service, integrated Rust live shadow and repaired missing reference-path configuration through embedded fallback.
- Four live GPU shadow jobs, eight exact output textures (3 MiB compared).

### V31–V36.4
- Native engine, replay and resource interoperability; isolated queue synchronization; V35 replay comparison; live routing and four live resource sets.
- Historical source and original validation caveats preserved.
