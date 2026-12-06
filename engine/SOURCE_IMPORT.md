# Native Metal V48.0 source snapshot

Derived from BareMetalVI under GPL-3.0.

Upstream: https://github.com/BareMetalVI/BareMetalVI

Base: 31ec834e583b49942413437665aba5c0834a07a7

Includes the published V48.0 cumulative changes.
Not an independently verified V48.1 build.

Excluded binary fixtures must be reviewed separately.

- crates/baremetal-formats/src/bcpack-tables.bin
- crates/baremetal-metal/tests/affine.dxil
- crates/baremetal-metal/tests/fixtures/heap_ps.dxil
- crates/baremetal-metal/tests/fixtures/heap_rw.dxil
- crates/baremetal-metal/tests/fixtures/mesh_exec_ms.dxil
- crates/baremetal-metal/tests/fixtures/mesh_fullscreen_ms.dxil
- crates/baremetal-metal/tests/fixtures/mesh_limit_ms.dxil
- crates/baremetal-metal/tests/fixtures/mesh_limit_ps.dxil
- crates/baremetal-metal/tests/fixtures/mesh_over_ms.dxil
- crates/baremetal-metal/tests/fixtures/mesh_part_ms.dxil
- crates/baremetal-metal/tests/fixtures/mesh_part_right_ms.dxil
- crates/baremetal-metal/tests/fixtures/mesh_ps.dxil
- crates/baremetal-metal/tests/fixtures/mesh_solid_ps.dxil
- crates/baremetal-metal/tests/fixtures/sample2d.dxil
- crates/baremetal-metal/tests/fixtures/sample2d_grad.dxil
- crates/baremetal-metal/tests/fixtures/sample2darray.dxil
- crates/baremetal-metal/tests/fixtures/sample3d.dxil
- crates/baremetal-metal/tests/fixtures/tex_fill.dxil
- crates/baremetal-metal/tests/fixtures/tri_as.dxil
- crates/baremetal-metal/tests/fixtures/tri_ms.dxil
- crates/baremetal-metal/tests/fixtures/tri_ms_payload.dxil
- crates/baremetal-metal/tests/fixtures/tri_ps.dxil
- crates/baremetal-metal/tests/fixtures/tri_vs.dxil
- crates/baremetal-metal/tests/fixtures/uint_fill.dxil
- crates/baremetal-metal/tests/fixtures/water_minmax_fill.dxil

## Building the source snapshot

Requirements: Apple Silicon, Xcode CLT and Rust 1.98.1.

    cd engine
    rustup run 1.98.1 cargo check --locked -p baremetal
    rustup run 1.98.1 cargo build --locked -p baremetal

BCPack tables are external resources.
BAREMETAL_BCPACK_TABLES must point to an authorized
local table file when BCPack functionality is needed.

Compilation requires no game data.
Runtime functionality and excluded fixtures require
separate validation.
