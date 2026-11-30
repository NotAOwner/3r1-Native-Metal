# Architecture

## Existing graphics path

Xbox x86-64
-> VIctory HLE
-> Wine/Rosetta
-> D3D12
-> D3DMetal
-> Metal
-> Apple GPU

## Experimental native path

VIctory dispatch router
-> PE/Unix bridge
-> XPC transport
-> ARM64 Metal engine
-> Metal command queue
-> Apple GPU

## Shared resources

IOSurface-backed RG16Float and RGBA16Float textures
were validated in isolated D3D12 interoperability tests.

## Validated consumer shader

Identifier: 811d22a5c9d794db

- Input 0: RG16_FLOAT, 256x256
- Input 1: RGBA16_FLOAT, 256x256
- Output 2: RG16_FLOAT, 256x256
- Output 3: RGBA16_FLOAT, 256x256
- Dispatch groups: 256x1x1
- Threads per group: 1x256x1

Shader binaries are not included.

## Correctness requirements

- Explicit resource ownership and lifetime.
- Valid GPU completion ordering.
- Exact descriptor bindings.
- No unverified game dispatch suppression.
- Preserve the original rendering fallback.
- Validate correctness before performance claims.

## Current limitations

CPU-assisted completion synchronization remains.
V35 comparisons use the V32 native replay reference.
The original capture discrepancy for pair 06 is open.
Live native dispatch replacement is not yet validated.
