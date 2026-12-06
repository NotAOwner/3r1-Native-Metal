# V45–V48 shader-first research checkpoint

Date: 2026-12-06. Developer-reported local evidence on Apple M1 Max (32 GiB UMA), native ARM64 AOT host and direct Metal via BareMetalVI. This is a research status report, not a public runnable release or independent GPU certification.

## V48.0 unified engine — merged source checkpoint

A new ARM64 release build passed 674 shader tests and 1,022 GPU tests, with zero failures. Local free roam was observed at 3.49 Metal HUD FPS in one screenshot, with 16.38 GB application memory and 13.80 GB Metal memory. The last 120 heavy samples reported a median wall time of 269.40 ms; this is not a controlled speedup or sustained presentation rate. No runtime traps were reported in the sampled session. The earlier V45.1 catalog counts are retained until a fresh catalog scan is performed.

The exact cumulative source delta (107,120 bytes, GPL-3.0) is archived on main via [PR #6](https://github.com/fabriziodee/3r1-Native-Metal/pull/6), with [SHA-256 manifest](../reports/sync-v48.0.json). The three PR workflows passed; those workflows check the public archive, content guard and validation tools, not full physical GPU correctness. Geometry draw integration and speculative sampler semantics remain incomplete. The V45.1 executable is preserved as fallback.

The materialized source was subsequently merged in [PR #7](https://github.com/fabriziodee/3r1-Native-Metal/pull/7): [engine/](../engine/), with a separate local ARM64 build and 1,696 passing regression tests. This public source snapshot has not been independently verified in gameplay. See [source import notes](../engine/SOURCE_IMPORT.md).

## Shader translation

| Scope | Result | Validation boundary |
| --- | ---: | --- |
| V45.1 offline catalog | 25,781 / 25,985 translated (99.2149%) | 204 refused; not a GPU correctness test |
| V45.1 recognized vertex, pixel, compute, mesh stages | 25,781 / 25,787 (99.9767%) | 6 barrier refusals |
| V45.6 geometry experiment | 195 / 195 emitted DXIL, converted and loaded on Metal | No geometry draw or gameplay integration verified |
| Combined experimental coverage of the same offline catalog | 25,976 / 25,985 (99.9654%) | 9 remaining; not the production runtime |
| V46.2b sampler experiment, runtime-derived compute targets | 54 / 57 Metal compute pipelines created | Offline only; semantic equivalence not proven |
| V46.4 lane-mask experiment, runtime-derived graphics pairs | 0 / 20 recovered | Open |

V45.1 shader regression: 665 passed, 0 failed, 3 ignored; local ARM64 release build passed. Its preserved binary is identified locally by SHA-256 `d9f387d474aacd12e5ebbd602c1aa62fc36f8616b3f0fb46767f035d321355c6`. The binary is not distributed.

V45 introduced bounded Boolean decision diagram memoization and translation progress reporting. V45.1 added conservative cross-block uniformity analysis. The six remaining barrier refusals were retained rather than weakening synchronization. Geometry research covered primitive/signature decoding, LDS input and output layouts, stream events, DXIL lowering and Metal converter reflection. Two observed geometry layout families were tested; all 195 geometry targets passed conversion and Metal library loading in an isolated experiment. Geometry pipeline/draw integration and semantic validation remain open. Three other catalog entries remain unclassified.

The sampler experiment was explicitly limited to offline translation and temporary source changes; 54 recovered compute pipeline creations are not production fixes. Three sampler targets still refused, and 20 graphics pairs with lane-mask refusals remain open. Runtime-derived targets and the offline catalog have different scope and must not be added together. The earlier 21,565-container audit is not directly comparable to the later 25,985-container scan.

## Native runtime and performance

The preserved V45.1 executable reached visible story-mode free roam locally, without Wine or CrossOver. Local observations are not full game compatibility, proof of every draw, or independent reproduction.

V47.4.3 is the functioning configuration reference: direct UMA reads, reduced texture scanner rate (150 MiB/s), active descriptor batching. V47.4.2 check mode reported 25,238 submissions, 37,053,175 valid argument-word comparisons, zero differences, 4,395 invalidated comparisons and 5,777,573 ordered slots. This does not certify every scene or GPU output.

V47.7 additionally experiments with fence-on-barrier scheduling. In a retrospective comparison of 530 one-to-one samples matched within 10% on draw and dispatch counts:

| Metric (median) | V47.4.3 | V47.7 |
| --- | ---: | ---: |
| Frame time | 300.75 ms | 268.75 ms |
| CPU union | 227.15 ms | 216.10 ms |
| GPU union | 126.55 ms | 122.35 ms |
| Preparation | 93.10 ms | 89.35 ms |
| Submission lock hold | 102.95 ms | 101.45 ms |
| Draw calls | 6,650 | 6,158 |
| Compute dispatches | 2,858.5 | 2,890.5 |

The observed median frame-time reduction is 10.64%; draw counts still differ by 7.4%. This is not a controlled identical-scene benchmark or causal speedup. Reciprocal median times correspond to 3.33 and 3.72 FPS, not measured sustained presentation rates. No sustained 5, 15 or 30 FPS claim. V47.7 is experimental; absence of explicit barriers alone does not establish independence.

The earlier V48 scheduler profiling was configuration-only. The later V48.0 unified-engine build is distinct and compiled. The proposed completion-wake experiment remains unvalidated. Further scheduler experimentation is paused to prioritize shaders.

## Publication boundary and next gates

- Preserve the working binary and configuration; review the local source delta against its actual pinned upstream revision.
- Publish only reviewed, redistributable source changes and synthetic tests with provenance; distinguish stable changes from temporary experiments and reproduce builds.
- Prioritize geometry draw integration, sampler data semantics, lane-mask lowering, the six barrier refusals and three unclassified containers; verify actual GPU outputs and gameplay.
- Resume controlled performance profiling after shader correctness; 30 FPS on M1 Max remains a research target.

The V48.0 cumulative source delta is synchronized; temporary research probes and complete historical source coverage are not implied. CI does not certify local gameplay results. No game files, extracted shader containers, proprietary binaries, keys, saves, caches or raw dumps are included. Historical source archives remain unchanged. See [security policy](../SECURITY.md).
