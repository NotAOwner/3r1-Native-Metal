<h1 align="center">3r1 Native Metal</h1>

<p align="center"><strong>Native ARM64, direct Metal and unified memory research</strong><br>
ARM64 · Metal · BareMetalVI</p>

<p align="center">
  <a href="docs/REPRODUCE.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-374151?style=flat-square" alt="Platform: Apple Silicon"></a>
  <a href="docs/V45_V48_SHADER_CHECKPOINT.md"><img src="https://img.shields.io/badge/Source-V48.0-0f766e?style=flat-square" alt="Source: V48.0"></a>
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
> We do not support piracy. No game files, game executables, extracted assets, keys or unauthorized downloads will ever be distributed here. Users must provide their own legally obtained and authorized copy.
>
> See our [Security Policy](SECURITY.md).

## V48.0 — Unified Engine · December 6, 2026

Experimental ARM64 and direct Metal engine derived from [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI), focused on Apple Silicon and unified memory research. The buildable source is now in [engine/](engine/) on main ([PR #7](https://github.com/fabriziodee/3r1-Native-Metal/pull/7)). This is not an installer or a complete native port.

| Validation | Result |
| --- | ---: |
| Engine files at PR #7 merge | 733 |
| Mach-O ARM64 build and CLI | Local PASS |
| Shader regressions | 674 passed / 3 ignored |
| GPU-crate regressions | 1,022 passed / 18 ignored |
| Total | **1,696 passed, 0 failed** |
| Synthetic DXIL fixtures | 24, hash-verified |
| PR #7 public checks | 8/8 PASS |

Independent ARM64 Rust CI is under validation in PR #8. Local tests do not certify every shader on physical Metal hardware or gameplay. BCPack tables are not distributed and require authorized external resources.

## Quick start

Requirements: Apple Silicon Mac, macOS 15+ (upstream minimum), Xcode Command Line Tools, Git, Python 3.9+ and Rust 1.98.1 via rustup. No game data is needed to compile.

    git clone https://github.com/fabriziodee/3r1-Native-Metal.git
    cd 3r1-Native-Metal
    rustup toolchain install 1.98.1 --profile minimal
    cd engine
    rustup run 1.98.1 cargo build --locked -p baremetal
    target/debug/baremetal --help

**[Full build and testing tutorial](docs/TUTORIAL_V48.md)** · [Source provenance and limits](engine/SOURCE_IMPORT.md) · [Contributing](CONTRIBUTING.md)

## Technical status

| Area | Evidence | Limitation |
| --- | --- | --- |
| V45.1 shader translation | 25,781/25,985 (99.21%) | Offline catalog, 204 refusals |
| Combined experimental coverage | 25,976/25,985 (99.97%) | Not runtime compatibility |
| Geometry shaders | 195/195 conversions and Metal loads | Draw integration open |
| Offline sampler recovery | 54/57 (94.74%) | Semantic equivalence unverified |
| Lane masks | 0/20 pairs recovered | Open research |
| Descriptor batching | 37,053,175 valid comparisons, zero differences | Sampled evidence |
| Original V48.0 gameplay | Local free roam, one 3.49 HUD FPS sample | Public snapshot gameplay unverified |

Percentages refer to individual experimental measurements, not port completion. Catalog counts remain the V45.1 measurement. Original V48.0 HUD sample: 16.38 GB app and 13.80 GB Metal; median 269.40 ms over the last 120 heavy samples, not a controlled benchmark. [Full technical evidence](docs/V45_V48_SHADER_CHECKPOINT.md).

## Roadmap

| Priority | Goal | Status |
| --- | --- | --- |
| P0 | Source publication and local regression | V48.0 complete |
| P1 | Independent CI and tester reproduction | Under validation |
| P2 | V48.1: geometry, sampler, lane-mask and barrier integration | Open |
| P3 | GPU correctness and repeated session compatibility | Open |
| P4 | Sustained 15 then 30 FPS on M1 Max 32 GB | Not achieved |
| P5 | Scaling toward 60 FPS on higher-end hardware | Research goal |

[Engineering roadmap](docs/ROADMAP.md) · [Benchmark rules](docs/BENCHMARK_TEMPLATE.md)

## Explore the project

| Resource | Purpose |
| --- | --- |
| [engine/](engine/) | V48.0 engine, Rust, Metal backend, fixtures and tests |
| [Architecture](docs/ARCHITECTURE.md) | Native and historical hybrid paths |
| [Checkpoint](docs/CHECKPOINT.md) | Current status and next gates |
| [Validation](docs/VALIDATION.md) | Evidence and limitations |
| [Project structure](docs/PROJECT_STRUCTURE.md) | Source organization |
| [Archive](docs/SOURCE_ARCHIVE.md) · [native/](native/) | Historical snapshots |
| [GPL source delta](baremetal/README.md) | Patches and upstream provenance |
| [Changelog](CHANGELOG.md) | Version history |

The active native path is separate from historical V41 hybrid experiments. Independent M4 Max reproduction concerned V42.5.3, not V48.0: [PR #2](https://github.com/fabriziodee/3r1-Native-Metal/pull/2). No result certifies a complete port or sustained 30 FPS.

## Licensing and collaboration

The engine derives from GPL-3.0 BareMetalVI; see the [engine license](engine/LICENSE), [project license](LICENSE) and [source provenance](engine/SOURCE_IMPORT.md). Proprietary data is not included. Independent research, not affiliated with Rockstar Games or Apple.

Related projects: [MetalBridge](https://github.com/fabriziodee/3r1-MetalBridge) · [MetalX](https://github.com/fabriziodee/3r1-MetalX). PayPal support is voluntary.
