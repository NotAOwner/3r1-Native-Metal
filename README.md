<h1 align="center">3r1 Native Metal</h1>

<p align="center"><strong>Native ARM64, direct Metal and unified memory research</strong><br>
ARM64 · Metal · BareMetalVI</p>

<p align="center">
  <a href="docs/REPRODUCE.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-374151?style=flat-square" alt="Platform: Apple Silicon"></a>
  <a href="docs/V45_V48_SHADER_CHECKPOINT.md"><img src="https://img.shields.io/badge/Local%20research-V48.0-0f766e?style=flat-square" alt="Local research: V48.0"></a>
  <a href="docs/ROADMAP.md"><img src="https://img.shields.io/badge/Status-Experimental-b45309?style=flat-square" alt="Status: Experimental"></a>
  <a href="https://paypal.me/fabri115i"><img src="https://img.shields.io/badge/Support%20via-PayPal-0070BA?style=flat-square&amp;logo=paypal&amp;logoColor=white" alt="Support via PayPal"/></a>
</p>
<p align="center">
  <a href="https://github.com/fabriziodee/3r1-Native-Metal/actions/workflows/source-archive.yml"><img src="https://github.com/fabriziodee/3r1-Native-Metal/actions/workflows/source-archive.yml/badge.svg?branch=main" alt="Source archive checks"></a>
  <a href="https://github.com/fabriziodee/3r1-Native-Metal/actions/workflows/no-game-data.yml"><img src="https://github.com/fabriziodee/3r1-Native-Metal/actions/workflows/no-game-data.yml/badge.svg?branch=main" alt="No Game Data"></a>
  <a href="https://github.com/fabriziodee/3r1-Native-Metal/stargazers"><img src="https://img.shields.io/github/stars/fabriziodee/3r1-Native-Metal?style=flat-square&color=64748b" alt="GitHub stars"></a>
</p>

<p align="center"><a href="README.it.md">Italiano</a> · <a href="docs/TUTORIAL_V48.md">Tutorial</a> · <a href="docs/CHECKPOINT.md">Status</a> · <a href="docs/ARCHITECTURE.md">Architecture</a> · <a href="docs/ROADMAP.md">Roadmap</a> · <a href="CONTRIBUTING.md">Contributing</a> · <a href="https://github.com/fabriziodee/3r1-Native-Metal/actions">CI</a></p>
<p align="center">Companion project: <a href="https://github.com/fabriziodee/3r1-MetalBridge">MetalBridge</a> · <a href="SECURITY.md">Security</a></p>

> [!IMPORTANT]
> **Anti-piracy policy.** This project is dedicated to lawful interoperability and graphics engineering research.
>
> We do not support piracy. No game files, executables, extracted assets, keys or unauthorized downloads will ever be distributed here. Users must provide their own legally obtained and authorized copy.
>
> See our [Security Policy](SECURITY.md).

## V48.0 — Native Metal Unified Engine (December 6, 2026)

<p align="center">
  <img src="docs/assets/native-metal-progress-v48.0-r1.svg" width="100%" alt="Measured Native Metal research progress on M1 Max: shader translation, geometry, sampler, regression tests and equivalent FPS">
</p>

| Area | Measured result | Remaining work |
| --- | ---: | --- |
| Shader translation — V45.1 | **99.21%** (25,781/25,985) | 204 refusals in reference build |
| Combined experimental coverage | **99.97%** (25,976/25,985) | 6 barriers and 3 unclassified containers |
| Geometry shader conversion / Metal load | **100%** (195/195) | Draw integration and GPU correctness |
| Offline sampler recovery | **94.74%** (54/57) | 3 refusals and semantic validation of recovered targets |
| Lane-mask graphics | **In research** | 20 targeted pipeline pairs; none recovered yet |
| V48.0 regression | **674 shader + 1,022 GPU**, 0 failed | Further correctness tests |
| Descriptor batching | **37,053,175** valid comparisons, 0 differences | More scenes and GPU output validation |
| Native ARM64 / direct Metal | Local free roam | Full compatibility and independent reproduction |
| Boot, movies and menus | Boot reaches story locally | Systematic media, menu and input validation |
| Story mode | Character control and free roam reported | Full campaign and progression |
| Stability | 0 runtime traps in sampled V48.0 session | Soak testing and other crash/hang modes |
| Memory on M1 Max 32 GiB | 16.38 GB app / 13.80 GB Metal (single V48.0 HUD sample) | Peak usage and UMA pressure across workloads |
| Memory on 16 GiB systems | Not verified | Dedicated 16 GiB hardware tests |
| World scenery and streaming | Interior and outdoor scenes observed | Area coverage and visual fidelity |
| Characters and animation | Character rendered and controlled | Model, animation and material fidelity audit |
| Lighting, shadows and effects | Visible rendering, partial validation | Systematic fidelity comparisons |
| Audio and input | Character control reported | Audio and peripheral compatibility |
| V48.0 performance | **3.49 HUD FPS**, 269.40 ms median (3.71 equivalent FPS) | Sustained 30 FPS and controlled benchmark |
| V48.0 source | **[PR #6 merged](https://github.com/fabriziodee/3r1-Native-Metal/pull/6)** | V48.1 shader integration |

Percentages measure the stated individual targets, not overall port completion.

Native ARM64 free roam is reported locally. Geometry draw integration, sampler semantics and lane-mask lowering remain open. The combined coverage is not production gameplay correctness. V47.7 is experimental; its 530 matched sample pairs still differ in draw counts. V48.0 is a new ARM64 build with local free-roam evidence; the [exact GPL-3.0 source delta](baremetal/patches/v48.0-unified-engine.patch) is published on main. Catalog coverage remains the V45.1 measurement, not a fresh V48.0 audit.

[Full shader-first checkpoint and validation boundaries](docs/V45_V48_SHADER_CHECKPOINT.md). Shader correctness is the next priority; sustained 30 FPS remains unachieved.

## Tutorial — V48.0 build and testing

**[Full English tutorial](docs/TUTORIAL_V48.md)** · [Guida in italiano](docs/TUTORIAL_V48.it.md)

Apple Silicon requirements, exact source patch, ARM64 build, shader/GPU tests, archive verification and local testing guidance. This tutorial is not an installer and includes no game files.

## Historical evidence at a glance

| Evidence | Result |
| --- | --- |
| M1 Max · 32 GB | Visible free roam; 2.0–5.9 HUD FPS across sessions |
| M4 Max · 128 GiB | Independent build and selected GPU tests; free roam not verified |
| V42.5.3 | Local build and 11 address tests passed; gameplay benchmark pending |

These results do not establish sustained 30 FPS on M1 Max or full compatibility. CI does not certify gameplay. [MetalWatch VI](https://metalwatch-vi.github.io/) is an external assessment, not a project benchmark.

## Earlier development — V42.5.3 (December 2, 2026)

**ARM64 AOT host running with direct Metal via upstream [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI).** Local M1 Max (32 GB) free-roam rendering observed at 2.0–5.9 HUD FPS across different sessions. Peak 5.9 FPS is not sustained or a controlled speedup. Wine-free V42 is separate from the historical hybrid V41 track.

| Version | Status |
| --- | --- |
| V42.2.1 | ARM64 AOT build passed locally |
| V42.3.6 | Free-roam scene visible; shader prewarm completed |
| V42.4.2 | Full UMA pool residency enabled; 3.9 HUD FPS observed |
| V42.5 | Native profiling; 5.9 HUD FPS peak |
| V42.5.1 | 197,228 sampled descriptor comparisons, zero differences / invalidations |
| V42.5.2 | Experimental descriptor batching; running, no controlled gain established |
| V42.5.3 | Exact applied patch archived; local release build and 11 address tests passed; gameplay benchmark pending |

[Full V42 technical checkpoint](docs/V42_BAREMETALVI.md) · [Source archive and workflow](docs/SOURCE_ARCHIVE.md). The 30 FPS target remains open; no public playable release or end-to-end zero-copy claim.

## Independent M4 Max reproduction and public validation — 3 December 2026

[PR #2](https://github.com/fabriziodee/3r1-Native-Metal/pull/2) by dev-erik is merged. On M4 Max (128 GiB), the V42.5.3 ARM64 AOT host and 11 selected address tests passed; the build reported 453,783 functions, zero stubs, 332 objects and 18 ARM64 libraries. Four selected GPU-required triangle/mesh tests passed using Metal Shader Converter 3.0 and 4.0 beta 3. Startup rendering and character screens were reported; progression beyond them and free-roam performance are not verified on that machine.

The shader audit reproduced 256 refusals in 21,565 observed containers: 179 descriptor-data, 47 mixed lane-mask, 26 numeric vector-mask and 4 unproven uniform barriers. No production shader fix is claimed. The public N4134 diagnostic summary keeps native admission/replacement claims false; 94 Python tests, 91 archived paths and 63 public manifest entries were verified on the contributor's reported revision. Hosted [Actions](https://github.com/fabriziodee/3r1-Native-Metal/actions) check public tools and hashes, not gameplay or physical GPU execution.

[Detailed reproduction and limits](docs/V42_BAREMETALVI.md). The M1 Max 30 FPS target remains open.

## Historical hybrid track — V41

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

## December 2 live update — V41.3.5

The maintainer reports approximately five minutes of free-roam gameplay on M1 Max (32 GB), followed by an intentional exit. Initial black output improved as the scene loaded; observed peak was approximately 5 FPS. Diagnostic recording-rate estimates rose from roughly 1.4 to 3.5 FPS; these are not displayed-frame measurements or a controlled speedup.

The new target shader observation hook (N4134) emitted 11 refusals and no accepted contracts. Original dispatch remains enabled. R1 is open; native resource import and replacement for this target are not validated. V41.4.1 admission diagnostics and placed-buffer support are proposed local work, not a verified build.

PR #1 by dev-erik was merged after local M1 Max synthetic validation: 76 Python tests, 256/256 exact words, resource and ordering tests 32/32 each. These are synthetic results, not gameplay acceleration.

The separate BareMetalVI investigation has progressed to V42; see the [V42 checkpoint](docs/V42_BAREMETALVI.md). The historical hybrid checkpoint remains a fallback.

## Architecture

### V42 · Native ARM64 (active research)

1. Locally lifted ARM64 modules
2. BareMetalVI ARM64 host / Rust HLE
3. Native descriptor and memory-table preparation
4. Direct Metal backend and command queues
5. Display

This experimental path uses upstream [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI), without Wine or CrossOver. Full compatibility, end-to-end zero-copy and sustained 30 FPS remain unverified. [V42 technical evidence](docs/V42_BAREMETALVI.md).

### V41 · Historical hybrid path

**Default route:** VIctory / Wine / Rosetta, then D3D12 / D3DMetal, then game rendering.

**Eligible native dispatch:**

1. PE / Unix bridge
2. Persistent XPC
3. ARM64 Metal service
4. Ordered staging and writeback
5. Game rendering

**V41.2 research (compile-only):** the contract hook and typed-buffer binding are compiled; live resource import into the ARM64 service and synchronization remain unverified.

The historical path still relies on Wine, Rosetta, D3DMetal, CPU-assisted synchronization and GPU copies. Unified memory does not automatically make resources shareable across APIs or processes.

[Detailed architecture](docs/ARCHITECTURE.md)

## Performance

| Goal | Frame budget | Status |
| --- | ---: | --- |
| 15 real gameplay FPS | 66.67 ms | Not achieved |
| 30 real gameplay FPS | 33.33 ms | Not achieved |
| 60 real gameplay FPS | 16.67 ms | Long-term research goal |

The historical V38.4.1 diagnostic sample set has a median of 2.3 FPS (five samples). Older V36.9 samples reported 3.05 FPS under different workloads. Neither is a controlled comparison. No sustained FPS improvement is claimed, and no completion percentage is presented as measured readiness.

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

Related project: [3r1 MetalBridge](https://github.com/fabriziodee/3r1-MetalBridge) is the reference graphics/runtime optimization effort. Native Metal investigates a separate ARM64 execution path; it is not a renamed build of Graphics V5.

## Availability and responsible research

The repository contains historical native source snapshots, development documentation and local log-analysis tools. Five original V41 source/patch files have been copied to `main` from [research/v41-live-contract](https://github.com/fabriziodee/3r1-Native-Metal/tree/research/v41-live-contract), with identical Git blob hashes. The [applied V42.5.3 patch](baremetal/patches/v42.5.3-memory-table.patch) and the [earlier proposal](baremetal/proposals/v42.5.3-memory-table.patch) have separate provenance and hashes. The [source manifest](reports/recovered-sources.json) maps exact historical bytes to checkpoints and dependencies. Complete V0–V42 source history is not yet verified. A clone alone is not a runnable build. No game executable, extracted shader binary, proprietary runtime, keys or assets are provided. Use legally obtained inputs; retain applicable third-party notices and review redistribution rights.

Independent research, not affiliated with Rockstar Games, Apple or the VIctory maintainers. Thank you to everyone following, testing and contributing.

## Support Development

If you appreciate our work on Metal graphics engineering, Apple Silicon optimization and open-source research, consider supporting our development.

Your support helps fund hardware testing, performance research and continued development.

[![Support via PayPal](https://img.shields.io/badge/Support%20via-PayPal-0070BA?style=flat-square&logo=paypal&logoColor=white)](https://paypal.me/fabri115i)

All contributions are voluntary and greatly appreciated.

## Native engine source

The V48.0 native engine is available directly in [engine/](engine/),
with upstream GPL-3.0 attribution.

### Build on Apple Silicon

    cd engine
    rustup run 1.98.1 cargo build --locked -p baremetal

### Local validation

- ARM64 executable: PASS
- Shader regression: 674 passed
- GPU regression: 1022 passed
- Total: 1696 passed, 0 failed, 21 ignored
- Synthetic test fixtures: 24

See [build documentation](engine/SOURCE_IMPORT.md).
No game data is distributed.
Gameplay and external BCPack resources require separate validation.
