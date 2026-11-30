# Native Metal Roadmap

## Verified milestones

- [x] V31 - Persistent ARM64 Metal engine
- [x] V32 - Selected real shader execution
- [x] V33 - Cross-architecture Metal resources
- [x] V34.6 - Wine PE/Unix native interface
- [x] V34.7 - D3DMetal allocation discovery
- [x] V34.8 - Bidirectional IOSurface interoperability
- [x] V34.9.3 - Nonblocking queue wait
- [x] V35 - Real shader offload, 24/24 exact textures
- [x] V36.3 - Live routing, 12/12 accepted jobs
- [x] V36.4 - Live resource contract, four resource sets

## Current work

- [ ] V36.5 - Native GPU shadow on current gameplay data
- [ ] Validate original and native outputs byte for byte
- [ ] Confirm GPU completion and resource lifetime
- [ ] Resolve original capture discrepancy for pair 06

## V36.6 - Selective native dispatch replacement

- [ ] Verified resource ownership
- [ ] Correct submission ordering
- [ ] Safe fallback
- [ ] Persistent shared allocations

## V37 - Native graphics pipeline

- [ ] Extended compute support
- [ ] Vertex and fragment pipeline support
- [ ] Mesh shader compatibility
- [ ] Unsupported i64 atomic operations
- [ ] Resource barriers and descriptor management

## V38 - Performance scheduler

- [ ] Persistent resource cache
- [ ] Batched native submissions
- [ ] Reduced XPC overhead
- [ ] GPU-only synchronization where supported
- [ ] Controlled gameplay A/B benchmarks

## Real gameplay FPS targets

- [ ] 10 FPS
- [ ] 20 FPS
- [ ] 30 FPS
- [ ] 45 FPS
- [ ] 60 FPS

Targets are not guarantees or validated results.
