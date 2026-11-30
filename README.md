# 3r1 Native Metal

## V39 local development update — November 30, 2026

- V37.5: 4/4 live pairs, 16/16 byte-exact comparisons, 8/8 successful writebacks.
- V38.1: 156 native dispatches completed. A/B/A diagnostic samples: 0.8/1.2/1.2 FPS; no causal performance improvement established.
- V39: one of three targeted shader libraries located with reflection/log artifacts; two remain missing. No game restart, shader recapture or rebuild in this checkpoint.
- Rough roadmap estimate: 55–60% (subjective engineering estimate, not gameplay readiness or measured code completion). 30 real gameplay FPS remains unachieved.

These are developer-reported local checkpoints, not independently reproduced results. This documentation update does not publish V39 source or binaries. Earlier results below are retained as historical evidence.


**Experimental ARM64-native Metal graphics backend for Apple Silicon, developed alongside VIctory.**

[Italiano](README.it.md) · [Roadmap](docs/ROADMAP.md) · [Architecture](docs/ARCHITECTURE.md) · [Validation](docs/VALIDATION.md) · [Changelog](CHANGELOG.md)

![Status](https://img.shields.io/badge/status-experimental-orange)
![Platform](https://img.shields.io/badge/platform-Apple%20Silicon-black)
![Backend](https://img.shields.io/badge/backend-Metal%20ARM64-blue)
![Checkpoint](https://img.shields.io/badge/checkpoint-V39-555)

## Development update — November 30, 2026

**V36.9: live consumer replacement validated in a bounded experiment. V37: two-pipeline native engine compiled. V37.1: live producer integration pending validation.**

The reference runtime has reached free roam. The project is now focused on graphics compatibility and performance, rather than title boot. Selected game compute dispatches have been omitted from D3DMetal, executed by an ARM64 Metal service and written back into the live host resources in queue order.

| Milestone | Evidence |
| --- | --- |
| V35 native replay | 6/6 jobs; 24/24 textures exact against V32 replay |
| V36.3 live routing | 12/12 accepted routes |
| V36.5.3 live shadow | 4/4 jobs; 8/8 output textures byte-exact against live D3DMetal |
| V36.6.1 ordered writeback | 4/4 completed; original dispatch retained |
| V36.7 native replacement | 4/4 original dispatches omitted and native writebacks completed |
| V36.8.1 fence coalescing | 4/4 shared-fence completions |
| V36.9 persistent engine | 4/4 replacements, one XPC connection, three reusable Metal buffers |
| V37 multi-pipeline | ARM64 service and x86-64 Unix bridge compiled |
| V37.1 live producer | Integration proposed; build and live result pending |

These are developer-reported local results, not independently reproduced CI results. The four-job cap is deliberate; continuous native rendering is not yet implemented.

## Architecture

```mermaid
flowchart LR
    A[VIctory / Wine / Rosetta] --> B{Eligible compute dispatch?}
    B -->|No| C[D3D12 / D3DMetal]
    B -->|Yes| D[Ordered command-list boundary]
    D --> E[PE / Unix bridge]
    E --> F[Persistent XPC]
    F --> G[ARM64 Metal service]
    G --> H[IOSurface outputs]
    H --> I[Ordered GPU writeback]
    I --> J[Subsequent game commands]
    C --> J
```

The current path uses shared staging textures and GPU copies. It is not a fully zero-copy or fully native game port. Wine, Rosetta and D3DMetal still handle the rest of the runtime.

## Performance

Reference device: **Apple M1 Max, 32 GB unified memory**. Graphics V5 is preserved as the reference configuration.

V36.9 recorded a median of approximately **3.05 FPS** in 12 selected high-draw samples, with pipelines/textures still preparing. These are diagnostic samples, not a stable benchmark. Native consumer GPU execution averaged about 0.109 ms; this is not a frame time. No overall FPS improvement is claimed.

| Target | Frame budget | Status |
| --- | ---: | --- |
| 15 real FPS | 66.67 ms | Not achieved |
| 30 real FPS | 33.33 ms | Not achieved |
| 60 real FPS | 16.67 ms | Long-term research target |

The next objective is correctness of the producer, then dependency-safe fusion, broader pipeline coverage and controlled benchmarks. Scaling synchronous per-dispatch offload without measuring cost may reduce FPS.

## Repository and reproduction

- [Architecture](docs/ARCHITECTURE.md): execution, resources and synchronization.
- [Development checkpoint](docs/CHECKPOINT.md): exact verified vs pending state.
- [Roadmap](docs/ROADMAP.md): engineering gates and goals.
- [Validation report](docs/VALIDATION.md): measurements and limitations.
- [Reproduction guide](docs/REPRODUCE.md): evidence collection and local requirements.
- [Contributing](CONTRIBUTING.md): report quality and publication rules.
- [Machine-readable status](reports/validation-summary.json).
- [Historical source snapshots](native/): earlier experimental native components.

**Source availability:** this update records the newer local milestones. The historical source snapshots and source manifest are retained; the exact V36.5.3–V37 local source revisions and patches have not yet been synchronized to this repository. This is not a standalone build distribution or a playable release.

No game files, extracted shader binaries, proprietary runtime binaries, keys, or game assets should be distributed here. Use legally obtained inputs and review third-party licensing before publication. See [upstream notices](upstream-notices/).

Independent experimental research; not affiliated with Rockstar Games, Apple, or the VIctory maintainers.
