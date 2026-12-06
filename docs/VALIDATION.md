# Validation and performance evidence

## Current public source evidence — December 6, 2026

| Scope | Result | Boundary |
| --- | --- | --- |
| Published V48.0 source | ARM64 build and CLI PASS | Local, no game data required |
| Shader suite | 674 passed, 3 ignored | Local regression |
| GPU-crate suite | 1,022 passed, 18 ignored | Local regression, not full physical GPU certification |
| Publication | 24 synthetic fixtures, 8/8 hosted public checks on PR #7 | No Game Data, Python tools and source hashes; not gameplay |
| Independent ARM64 Rust CI | Under validation | PR #8 |
| Public snapshot gameplay | Unverified | Original local V48.0 session is separate |

[Source details](../engine/SOURCE_IMPORT.md) · [Original local shader-first evidence](V45_V48_SHADER_CHECKPOINT.md).

## Historical local evidence — December 1, 2026

| Checkpoint | Observation | Limitation |
| --- | --- | --- |
| V37.5 | Four live pairs, 16 exact comparisons, eight writebacks reported | Same native-reference comparison is not independent original-output proof |
| V38.1 | 156 native dispatch completions; A/B/A diagnostic samples 0.8 / 1.2 / 1.2 FPS | Different workloads; no causal performance gain |
| V38.4.1 | Five retained samples: 1.9, 2.3, 2.4, 2.4, 2.1 FPS; median 2.3 | Diagnostic, not controlled |
| V39.2 | 420 target dispatch observations in six command streams; three DXIL inputs recovered, two conversion failures | Frequency does not establish GPU cost |
| V39.7.3 | ARM64 assembler positive control passed; zero of two refused pipelines recovered | No GPU correctness or live integration proven |
| V40.7 | Full Metal capture incomplete: zero of one frames; process crashed or disconnected with disk space remaining | Memory pressure or runtime/service failure not established |
| V41 | ARM64 typed-view library compiled | No real-resource import proven |
| V41.2 | Rust PE candidate compiled in 86 seconds, 12 warnings, original dispatch retained | Not launched or validated in gameplay |

No new shader payload, game data or raw capture is published. At this historical checkpoint the exact local source was not yet synchronized. The native import and live correctness gates remain open.

### Current benchmark rule

Report warm matched free-roam runs with identical settings and scene, repeated baseline/candidate samples, frame-time percentiles, memory pressure, pipeline/texture backlog and visual integrity. Separate loading-screen FPS, output/present counters, individual kernel time and gameplay FPS. A compilation or a bounded dispatch comparison cannot establish sustained performance.

## Historical evidence (November 30, V37-era)

Date: 2026-11-30. Local developer-reported logs on Apple M1 Max / 32 GB UMA. No independent replay of these logs or CI GPU execution is asserted.

## Correctness evidence

| Checkpoint | Observed result | Interpretation |
| --- | --- | --- |
| V35 | 6/6 jobs, 24/24 textures | Exact vs V32 replay, not an independent original capture |
| V36.3 | 12/12 accepted routes | Live routing, not native shader execution |
| V36.5.3 | 4/4 shadow jobs, 8/8 exact outputs, 3 MiB compared | Live consumer correctness for sampled jobs |
| V36.6.1 | 4/4 writeback completions | Original dispatch retained |
| V36.7 | 4/4 omitted and completed | Selected native dispatch substitution |
| V36.8 | 4/4 synchronous completions | Coalescing markers absent |
| V36.8.1 | 4/4 synthetic gate merges and shared-fence completions | Coalesced completion path activated |
| V36.9 | 4/4 replacements; one XPC initialization; one buffer-pool creation and three reuse events | Bounded persistent engine |
| V37 | Service and bridge compiled | No live producer result yet |
| V37.1 | Proposed integration at this historical checkpoint | Superseded by later local work |

## Native timing

All numbers in milliseconds. Warm averages exclude job 1. GPU kernel time, service time, enqueue time and complete writeback time have different measurement boundaries.

| Checkpoint | Metric | Job 1 | Job 2 | Job 3 | Job 4 | Warm mean |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| V36.6.1 | Complete writeback | 221.308 | 3.381 | 4.040 | 2.740 | 3.387 |
| V36.7 | Complete replacement | 93.220 | 5.114 | 4.266 | 3.570 | 4.317 |
| V36.8 | Complete replacement | 87.622 | — | — | — | 3.029 (reported; individual warm times not reverified) |
| V36.8.1 | Writeback enqueue | 79.602 | 2.167 | 2.037 | 2.194 | 2.133 |
| V36.9 | Writeback enqueue | 10.784 | — | — | — | 2.399 (reported) |

V36.8.1 GPU times: 0.1094, 0.1097, 0.1102, 0.1061 ms. V36.9 reported approximately 0.109 ms. The enqueue metric excludes the final covering fence, unlike complete replacement. Neither the first-job reduction nor the warm averages demonstrate an FPS gain.

## Gameplay diagnostic snapshot

V36.9, 12 samples selected with at least 10,000 draws/frame: median 3.05 FPS, 327.45 ms/frame, 242.9 ms reported GPU time and 10,605 draws/frame. Pipelines and textures were still preparing; not a stable free-roam benchmark.

The subsequent V37 expansion report found no samples passing its zero-pending-pipeline filter and no nonzero per-command shader timings. Pipeline costs therefore remain unranked. The producer is selected for its known dependency contract, not a measured hotness ranking.

## Benchmark acceptance

Keep reference settings, resolution, location, camera and warm-up consistent. Report sample count, median and percentile frame time, GPU and CPU time, draw counts, shader compilation and texture pending counts, memory pressure, visual errors and crashes. Compare an original baseline and candidate over repeated matched free-roam runs. Do not equate present counter, loading-screen FPS or individual shader latency with real gameplay FPS.

Record exact version, binary hash and local build provenance without publishing private paths or game assets. The V48.0 source baseline is published; later local runtime revisions must still be reviewed and synchronized.
