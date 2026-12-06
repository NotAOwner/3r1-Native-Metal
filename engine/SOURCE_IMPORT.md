# Native Metal V48.0 source snapshot

Derived from BareMetalVI under GPL-3.0.

Upstream: https://github.com/BareMetalVI/BareMetalVI

Base: 31ec834e583b49942413437665aba5c0834a07a7

Includes the published V48.0 cumulative changes.
Not an independently verified V48.1 build.

24 synthetic DXIL test fixtures restored with exact Git blob verification.

- crates/baremetal-formats/src/bcpack-tables.bin

## Building the source snapshot

Requirements: Apple Silicon, Xcode CLT and Rust 1.98.1.

    cd engine
    rustup run 1.98.1 cargo check --locked -p baremetal
    rustup run 1.98.1 cargo build --locked -p baremetal

BCPack tables are external resources.
BAREMETAL_BCPACK_TABLES must point to an authorized
local table file when BCPack functionality is needed.

Compilation requires no game data.
Runtime functionality requires separate validation.

## Verified source regression

Apple Silicon ARM64 - 2026-12-06.

- Native executable build: PASS.
- Shader regression: 674 passed, 0 failed, 3 ignored.
- GPU regression: 1022 passed, 0 failed, 18 ignored.
- Total: 1696 passed, 0 failed.
- Synthetic DXIL fixtures: 24.
- Publication guard: PASS.

The fixtures originate from BareMetalVI and are
restricted by exact path and Git blob hash.

BCPack tables remain external and are not distributed.

These results do not establish gameplay compatibility
or sustained gameplay performance.
