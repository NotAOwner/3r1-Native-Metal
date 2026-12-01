# 3r1 Native Metal

**Experimental ARM64 Metal graphics backend for Apple Silicon and VIctory.**

[Italiano](README.it.md) · [Current status](docs/CHECKPOINT.md) · [Architecture](docs/ARCHITECTURE.md) · [Roadmap](docs/ROADMAP.md) · [Contributing](CONTRIBUTING.md)

![Status](https://img.shields.io/badge/status-research-orange)
![Platform](https://img.shields.io/badge/platform-Apple%20Silicon-black)
![Backend](https://img.shields.io/badge/backend-Metal%20ARM64-blue)
![Local checkpoint](https://img.shields.io/badge/local%20checkpoint-V41.2-555)
![Stars](https://img.shields.io/github/stars/fabriziodee/3r1-Native-Metal?style=flat)

## Where we are — December 1, 2026

The reference GTA VI research runtime has reached free roam. We are investigating native Metal execution, resource ownership, descriptor reuse and synchronization on an Apple M1 Max with 32 GB of unified memory.

**V41.2 is a successfully compiled local runtime candidate, not a playable release or a complete native port.** The new buffer contract and dispatch hook are compiled; live binding, actual Metal resource import and performance gains remain unverified.

| Milestone | Local evidence | Status |
| --- | --- | --- |
| V36.5.3 | Four shadow jobs, eight byte-exact live output textures | Bounded validation |
| V36.7–V36.9 | Four native replacements, ordered writeback, persistent XPC and reusable buffers | Bounded validation |
| V37.5 | Four live pairs, 16 exact comparisons and eight writebacks reported | Bounded validation; not independent original-output proof |
| V38.1 | 156 native dispatch completions reported | No controlled FPS improvement |
| V39.2–V39.7.3 | Three DXIL inputs recovered locally; two conversion failures remain; ARM64 assembler positive control passed | Partial shader compatibility |
| V40 | Persistent buffer experiments; full GPU capture abandoned after incomplete attempts | Research |
| V41 | ARM64 typed-buffer view library compiled | Compile-only |
| V41.2 | Rust runtime candidate compiled in 86 seconds, original dispatch retained | Compile-only |

All measurements are developer-reported local results. They are not independently reproduced CI GPU results.

## Architecture

```text
VIctory / Wine / Rosetta
  |
  +-- Default route --> D3D12 / D3DMetal --------------------+
  |                                                         |
  +-- Eligible validated dispatch                           |
  |     --> PE / Unix bridge --> Persistent XPC             |
  |     --> ARM64 Metal service                             |
  |     --> Ordered staging and writeback ------------------+
  |                                                         |
  |                                                   Game rendering
  |
  +-- V41.2 contract hook (compile-only)
        --> Typed buffer binding research
        ..> ARM64 Metal service (import / synchronization pending)
```

The solid routes above describe the default and bounded experimental execution paths; the dotted connection (`..>`) is not yet validated live.

The current experimental path still relies on Wine, Rosetta, D3DMetal, CPU-assisted synchronization and GPU copies. Unified memory does not automatically make resources shareable across APIs or processes.

## Performance

| Goal | Frame budget | Status |
| --- | ---: | --- |
| 15 real gameplay FPS | 66.67 ms | Not achieved |
| 30 real gameplay FPS | 33.33 ms | Not achieved |
| 60 real gameplay FPS | 16.67 ms | Long-term research goal |

The latest retained V38.4.1 diagnostic sample set has a median of 2.3 FPS (five samples). Older V36.9 samples reported 3.05 FPS under different workloads. Neither is a controlled comparison. No sustained FPS improvement is claimed, and no completion percentage is presented as measured readiness.

## Explore the project

| Resource | Purpose |
| --- | --- |
| [Checkpoint](docs/CHECKPOINT.md) | Current state and next engineering gate |
| [Architecture](docs/ARCHITECTURE.md) | Runtime, native service and resource contracts |
| [Roadmap](docs/ROADMAP.md) | Evidence-based development milestones |
| [Validation](docs/VALIDATION.md) | Results, benchmark rules and failed experiments |
| [Project structure](docs/PROJECT_STRUCTURE.md) | Public tree and local Project Master layout |
| [Reproduction](docs/REPRODUCE.md) | Requirements and local validation workflow |
| [Source catalog](native/README.md) | Historical source and publication boundaries |
| [Machine-readable status](reports/current-checkpoint.json) | Latest local checkpoint |
| [Changelog](CHANGELOG.md) | Historical progression |
| [Contributing](CONTRIBUTING.md) | Contribution and review standards |

Related project: [3r1 Graphics macOS](https://github.com/fabriziodee/3r1-Graphics-macOS) is the reference graphics/runtime optimization effort. Native Metal investigates a separate ARM64 execution path; it is not a renamed build of Graphics V5.

## Availability and responsible research

The repository contains historical native source snapshots, development documentation and local log-analysis tools. The exact newer V41/V41.2 sources and runtime patches have not yet been exported and reviewed. A clone alone is not a runnable build. No game executable, extracted shader binary, proprietary runtime, keys or assets are provided. Use legally obtained inputs; retain applicable third-party notices and review redistribution rights.

Independent research, not affiliated with Rockstar Games, Apple or the VIctory maintainers. Thank you to everyone following, testing and contributing.
