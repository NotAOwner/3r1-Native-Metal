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

## 2. Get the exact source

Run the following in a fresh local workspace outside cloud synchronization. The command stops if the destination exists; choose a fresh name consistently if necessary. The cumulative V48.0 patch is applied once to the pinned GPL-3.0 upstream, not on top of V42.5.3 or another patch.

```bash
bash <<'SH'
set -euo pipefail

ROOT="$HOME/Developer/native-metal-v48-tutorial"
test ! -e "$ROOT"
mkdir -p "$ROOT"

git clone https://github.com/fabriziodee/3r1-Native-Metal.git "$ROOT/3r1-Native-Metal"
git clone https://github.com/BareMetalVI/BareMetalVI.git "$ROOT/BareMetalVI"

PATCH="$ROOT/3r1-Native-Metal/baremetal/patches/v48.0-unified-engine.patch"
printf '%s  %s\n' \
  '6f791f6378ece96d0770832772a9e52d31c644b99a359f97d4bad469a5429e3e' \
  "$PATCH" | shasum -a 256 -c

cd "$ROOT/BareMetalVI"
git checkout --detach 31ec834e583b49942413437665aba5c0834a07a7
git apply --check "$PATCH"
git apply "$PATCH"
git diff --check
git status --short
SH
```

## 3. Build and validate the ARM64 host

```bash
bash <<'SH'
set -euo pipefail
ROOT="$HOME/Developer/native-metal-v48-tutorial"
test "$(uname -m)" = arm64
cd "$ROOT/BareMetalVI"

rustup toolchain install 1.98.1 --profile minimal
unset CARGO_BUILD_TARGET
export CARGO_TARGET_DIR="$ROOT/build"
export CARGO_BUILD_JOBS=2
export CARGO_INCREMENTAL=0

rustup run 1.98.1 cargo test --locked --release -p baremetal-shader --lib
rustup run 1.98.1 cargo test --locked --release -p baremetal-gpu --lib -- --test-threads=1
rustup run 1.98.1 cargo build --locked --release -p baremetal

ENGINE="$CARGO_TARGET_DIR/release/baremetal"
file "$ENGINE"
lipo -archs "$ENGINE"
shasum -a 256 "$ENGINE"
"$ENGINE" --help
"$ENGINE" run --help
SH
```

Reference local results: **674 shader tests passed + 1,022 GPU-crate tests passed, zero failures**. Ignored tests do not count as passed. GPU-crate unit tests are not proof that every shader runs correctly on physical Metal hardware. Build hashes may differ with compiler and environment; the published patch hash must match exactly. The new executable should report ARM64.

## 4. Verify the public archive

```bash
cd "$HOME/Developer/native-metal-v48-tutorial/3r1-Native-Metal"
python3 tools/check_public_content.py
python3 tools/sync_source_archive.py verify
python3 -m unittest discover -s tests
```

These are the public source-only checks. The historical synthetic Metal validator (`python3 tools/validate_native.py`) tests the public V31 engine separately; it is not the V48.0 gameplay validator.

## 5. Optional local runtime testing

A compiled host alone cannot start a title: the ARM64 AOT path requires compatible, locally generated modules for lawfully obtained, authorized inputs. Consult the [pinned upstream recompiler guide](https://github.com/BareMetalVI/BareMetalVI/blob/31ec834e583b49942413437665aba5c0834a07a7/docs/recompiler.md) and [native host guide](https://github.com/BareMetalVI/BareMetalVI/blob/31ec834e583b49942413437665aba5c0834a07a7/docs/native-host.md) for the applicable preparation and run requirements. Keep generated modules and inputs outside both Git checkouts. Do not disable system security or bypass access controls.

The observed V48.0 session used a Series S profile, requested 1280×720 output, upscaler 6, direct UMA reads, a 150 MiB/s texture scanner and descriptor batching. Fence-on-barrier and completion-wake experiments were disabled. This is a research reference, not a universal preset or a guarantee of playability.

## 6. Report useful evidence

Record chip, unified memory, macOS and converter versions, exact source revision and patch hash, architecture, test totals, session stage, observed HUD FPS, frame-time distribution, refusal counts and memory pressure. Compare the same scene and workload before claiming a speedup. If a test fails, preserve the working baseline and the error locally; do not enable speculative shader recovery to force a pass.

Open a [GitHub issue](https://github.com/fabriziodee/3r1-Native-Metal/issues) with a sanitized summary only. Never upload title files, shader bytes, AOT code, caches, raw dumps, private paths or credentials.

The next priorities are geometry draw integration, sampler semantics, lane masks and barrier correctness. See the [roadmap](ROADMAP.md). The tutorial follows the reported local build commands and pinned source; a fresh independent V48.0 reproduction remains to be confirmed.
