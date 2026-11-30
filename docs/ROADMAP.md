# Native Metal roadmap

## Verified foundation (bounded local experiments)

- [x] V31 persistent ARM64 Metal engine
- [x] V32–V33 selected native shader execution and shared resources
- [x] V34.6–V34.8 Wine PE/Unix bridge, allocation discovery, IOSurface interoperability
- [x] V34.9.3 nonblocking queue wait in isolated probe
- [x] V35 6/6 jobs and 24/24 textures against V32 replay
- [x] V36.3 12/12 accepted live routes
- [x] V36.4 four live resource sets
- [x] V36.5.3 live consumer shadow: 8/8 exact output textures
- [x] V36.6 execute-only native service
- [x] V36.6.1 ordered live writeback
- [x] V36.7 selective original-dispatch omission
- [x] V36.8.1 synthetic gate merge and shared fence
- [x] V36.9 persistent XPC, preloaded service and reusable buffers
- [x] V37 multi-pipeline service and bridge compilation

## Current work — V37.1–V37.3

- [ ] V37.1 producer live shadow comparison, 112-byte constants and RG32Float import
- [ ] V37.2 producer substitution only after correctness gate
- [ ] V37.3 prove producer/consumer dependency and fuse eligible passes
- [ ] Synchronize reviewed local sources and patches to the public repository
- [ ] Investigate unresolved pair-06 original capture discrepancy where relevant

## V38 — Scheduling and sustained execution

- [ ] Identify hot pipelines using reliable GPU timestamps or trace attribution
- [ ] Bounded reusable IOSurface pool with explicit ownership
- [ ] Batched native dispatch, fewer cross-process round trips
- [ ] Reduce staging copies and CPU-assisted synchronization
- [ ] Measure cold and warm latency separately
- [ ] Test sustained execution and controlled A/B free-roam frame times

## V39–V40 — Broader graphics coverage

- [ ] Expand compute and graphics shader bindings, vertex/fragment compatibility
- [ ] Address unsupported operations including i64 atomics
- [ ] Optimize descriptor churn, texture residency and resource barriers
- [ ] Validate visual fidelity, stability and memory pressure across scenes
- [ ] Package only redistributable source and dependencies after license review

## Acceptance targets

- [ ] 15 real gameplay FPS (66.67 ms/frame)
- [ ] 30 real gameplay FPS (33.33 ms/frame)
- [ ] 60 real gameplay FPS (16.67 ms/frame; aspirational)

Use reproducible warm free-roam runs, matched scene/settings and real present/frame metrics. No date or hardware-independent guarantee is implied.
