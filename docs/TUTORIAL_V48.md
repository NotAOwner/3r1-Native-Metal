# V48.0 — Build and testing tutorial

[Italiano](TUTORIAL_V48.it.md) · [Home](../README.md) · [Technical checkpoint](V45_V48_SHADER_CHECKPOINT.md)

> [!IMPORTANT]
> V48.0 is a source-only experimental research checkpoint, not an installer or a finished native port. The ARM64 build and local free roam were observed on an M1 Max with 32 GiB UMA. Shader refusals, visual limitations and low frame rates remain. Do not obtain or distribute unauthorized game data, derived binaries, saves, shader containers or proprietary tools.

## 1. Requirements

- Apple Silicon Mac, macOS 15 or newer (upstream minimum), a native ARM64 Terminal, and sufficient SSD space. Reserve at least 20 GB for host development; AOT generation, local inputs and caches may need substantially more. 16 GiB gameplay is not validated.
- Xcode Command Line Tools: check with `xcode-select -p`; install with `xcode-select --install` if absent.
- Git, Python 3.9+, and [rustup](https://rustup.rs/). Use the pinned Rust 1.98.1 toolchain.
- For Metal conversion tests that require it, obtain [Apple Metal Shader Converter](https://developer.apple.com/metal/shader-converter/) from Apple. Upstream requires 3.0 or newer; record the exact version used.

No game input is needed for the source archive checks or the initial host build and ordinary regression suites.

## 2. Obtain the published source

Clone the repository once, or update an existing clean checkout. The engine directory already contains the GPL-3.0 base and V48.0 delta; do not reapply the patch. Record the revision.

    git clone https://github.com/fabriziodee/3r1-Native-Metal.git
    cd 3r1-Native-Metal
    git rev-parse HEAD

See [source provenance](../engine/SOURCE_IMPORT.md) and [archived delta](../baremetal/README.md).

## 3. Build and validate

From the repository root in an ARM64 Terminal:

    test "$(uname -m)" = arm64
    rustup toolchain install 1.98.1 --profile minimal
    cd engine
    rustup run 1.98.1 cargo build --locked -p baremetal
    file target/debug/baremetal
    lipo -archs target/debug/baremetal
    target/debug/baremetal --help
    rustup run 1.98.1 cargo test --locked -p baremetal-shader --lib
    rustup run 1.98.1 cargo test --locked -p baremetal-gpu --lib -- --test-threads=1

Published V48.0 local baseline: 674 shader and 1,022 GPU-crate tests passed, zero failed, 21 ignored. All 24 synthetic fixtures are included; GPU-crate tests do not certify gameplay. BCPack tables are not distributed: BCPack functionality requires an authorized external resource as documented in the engine.

## 4. Verify the public archive

```bash
cd ..
python3 tools/check_public_content.py
python3 tools/sync_source_archive.py verify
python3 -m unittest discover -s tests
```

These are the public source-only checks. The historical synthetic Metal validator (`python3 tools/validate_native.py`) tests the public V31 engine separately; it is not the V48.0 gameplay validator.

## 5. Optional local runtime testing

A compiled host alone cannot start a title: the ARM64 AOT path requires compatible, locally generated modules for lawfully obtained, authorized inputs. Consult the [pinned upstream recompiler guide](https://github.com/BareMetalVI/BareMetalVI/blob/31ec834e583b49942413437665aba5c0834a07a7/docs/recompiler.md) and [native host guide](https://github.com/BareMetalVI/BareMetalVI/blob/31ec834e583b49942413437665aba5c0834a07a7/docs/native-host.md) for the applicable preparation and run requirements. Keep generated modules and inputs outside the Git checkout. Do not disable system security or bypass access controls.

The observed V48.0 session used a Series S profile, requested 1280×720 output, upscaler 6, direct UMA reads, a 150 MiB/s texture scanner and descriptor batching. Fence-on-barrier and completion-wake experiments were disabled. This is a research reference, not a universal preset or a guarantee of playability.

## 6. Report useful evidence

Record chip, unified memory, macOS and converter versions, exact source revision and patch hash, architecture, test totals, session stage, observed HUD FPS, frame-time distribution, refusal counts and memory pressure. Compare the same scene and workload before claiming a speedup. If a test fails, preserve the working baseline and the error locally; do not enable speculative shader recovery to force a pass.

Open a [GitHub issue](https://github.com/fabriziodee/3r1-Native-Metal/issues) with a sanitized summary only. Never upload title files, shader bytes, AOT code, caches, raw dumps, private paths or credentials.

The next priorities are geometry draw integration, sampler semantics, lane masks and barrier correctness. See the [roadmap](ROADMAP.md). The tutorial follows the reported local build commands and pinned source; a fresh independent V48.0 reproduction remains to be confirmed.
