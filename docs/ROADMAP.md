# Engineering roadmap

Updated 2026-12-06 — active native ARM64 track, V48.0 source baseline.

## Active delivery gates

| Gate | State | Acceptance evidence |
| --- | --- | --- |
| Source baseline | Complete | PR #7, 733 engine files, upstream GPL provenance, 24 verified synthetic fixtures, 8/8 public checks |
| Local build and regression | Complete for V48.0 | Mach-O ARM64 and CLI, 674 shader + 1,022 GPU-crate tests passed, zero failures, 21 ignored |
| Independent build | In validation | ARM64 CI build, CLI and shader regression; physical GPU tests separately on a tester's Mac |
| V48.1 source integration | Open | Review exact local changes, update public source and provenance, rerun baseline tests |
| Geometry | Open | Draw-path integration; compare rendered output with reference on physical Metal hardware |
| Sampler, lane masks, barriers | Open | Semantic tests, independent output comparisons, explicit unsupported-path reporting |
| Runtime compatibility | Open | Authorized local inputs only; validate startup, input, visuals, streaming, stability; distinguish original local V48.0 from public snapshot |
| Performance | Open | Repeated matched free-roam benchmarks on M1 Max 32 GB; 15 FPS intermediate, 30 FPS target, 60 FPS aspirational on higher-end hardware |

## Performance acceptance

| Target | Frame budget | Status |
| --- | ---: | --- |
| 15 sustained displayed FPS | 66.67 ms | Not achieved |
| 30 sustained displayed FPS | 33.33 ms | Not achieved |
| 60 sustained displayed FPS | 16.67 ms | Aspirational |

Report frame-time median, P95/P99, 1% lows, memory pressure, scene and settings, texture/pipeline backlog and visual correctness. Use [benchmark template](BENCHMARK_TEMPLATE.md). No completion percentage or release date is inferred.

See [current checkpoint](CHECKPOINT.md), [source build tutorial](TUTORIAL_V48.md) and [technical evidence](V45_V48_SHADER_CHECKPOINT.md).

## Historical roadmap (V31–V42)

The following gates and results are retained for provenance. They describe earlier research, not current V48.0 release readiness.

## Public validation gates — 2026-12-03

- [x] Merge dev-erik's N4134 diagnostic tooling and public validation CI (PR #2).
- [x] Document M4 Max independent AOT build and bounded startup evidence, plus the 256-refusal audit.
- [ ] Resolve the four refusal categories with synthetic semantics and convergence tests; compare the observed corpus before/after without hiding refusals.
- [ ] Validate character-screen progression, then matched gameplay on physical hardware. Keep hosted Python/hash checks separate from GPU evidence.

## Historical V42 — BareMetalVI ARM64 AOT track (2026-12-02)

[Technical checkpoint and evidence](V42_BAREMETALVI.md). This is separate from the historical V41 R1–R4 hybrid research gates below. Upstream BareMetalVI supplies the native host, HLE, AOT and Metal backend; 3r1 is evaluating and optimizing this path on M1 Max 32 GB.

| Milestone | State | Exit evidence |
| --- | --- | --- |
| V42.1–2.1: ARM64 host / AOT | Local build passed | Mach-O ARM64 host and lifted modules |
| V42.3.6: free-roam rendering / prewarm | Local observation | Visible scene, 4,670 containers processed, save integrity |
| V42.4.2: UMA residency | Enabled experimentally | Confirmed pool residency mode, monitor memory |
| V42.5.1: descriptor validation | Sampled equality passed | 197,228 sampled comparisons, zero differences / invalidations |
| V42.5.2: descriptor acceleration | Local experiment running | Matched comparison still required |
| V42.5.3: contiguous page-run rebuild | Exact source archived; host/address checks reproduced; M4 Max AOT build and bounded startup rendering verified; character screens reported; refusal audit recorded | Validate next-screen progression and gameplay; resolve descriptor-data, mixed-mask, vector-mask and uneven-barrier refusals; matched gameplay benchmark against the built reference |
| Incremental memory tables | Planned | Preserve mappings, aliasing and immutable in-flight snapshots |
| Global lock / descriptor reuse | Planned | Correct ordering, lifetimes and reduced lock cost |
| GPU pass optimization | Planned | Same-output validation and measured GPU duration reduction |
| 10 / 15 / 30 sustained displayed FPS | Open | Matched route, frame-time distribution, responsiveness and visual review |

Observed peak: 5.9 HUD FPS, not a sustained benchmark. Latest V42.5.2 sample median wall time: 370.5 ms; lagged GPU busy-union median: 144.5 ms. No controlled gain claimed. Do not equate V42 with completion of the hybrid R1–R4 gates.

## Historical V41 hybrid track

Checkpoints describe evidence, not percentage of completion. All targets require
real gameplay measurements. The public source catalog and the local V41.2
candidate are different artifacts: this roadmap keeps their evidence separate.

## Delivery map

| Track | Milestone | Outcome | Present state | Exit evidence |
| --- | --- | --- | --- | --- |
| Public foundation | P0 — provenance and baseline | Public snapshots build and validate consistently | Complete on Apple M4 Max | Manifest verified; Python checks pass; V31 produces 256/256 exact words with Metal API validation |
| Public foundation | P1 — reusable resource contract | Tests define registration, replacement, duplicate rejection and resource lifetime | Complete | Repeated GPU runs, invalid-input tests and no leaked resource references |
| Public foundation | P2 — command ordering and synchronization | Explicit same-queue and shared-event ordering tests | Complete | Ordered results under stress; failure paths preserve the original work |
| Public foundation | P3 — structured evidence | Sanitized reports distinguish build, output equality, synchronization and performance | Complete | Reproducible report schema and documented benchmark procedure |
| Runtime integration | R1 — V41.3 live contract | Identify an actual target's descriptor, backing allocation, view, generation and CBV layout | Source published; candidate integration unverified | Sanitized marker evidence from the exact runtime; original dispatch retained |
| Runtime integration | R2 — imported resource shadow path | Import one admitted resource and compare native output while original rendering remains authoritative | Blocked on R1 | Independent byte-exact comparison and completed GPU fences |
| Runtime integration | R3 — guarded replacement | Bypass only a proven eligible dispatch with fail-closed recovery | Blocked on R2 | Repeated correct outputs, writeback completion and fallback evidence |
| Runtime integration | R4 — measured gameplay | Determine whether native work helps free-roam frame time | Blocked on R3 | Matched baseline/candidate runs, frame-time distribution, memory pressure and visual review |

## Historical V41 state

| Area | Completed | Remaining | What unblocks the next item |
| --- | ---: | ---: | --- |
| Public foundation | 4 / 4 | 0 | Nothing; P0–P3 are validated by the public synthetic runner. |
| Runtime integration | 0 / 4 | R1–R4 | Confirm the V41 base, candidate delta, bridge/service and launcher. |
| Gameplay measurement | 0 / 1 | Matched free-roam benchmark | R3 must preserve output and fences before a performance comparison is meaningful. |

The public foundation proves generated workloads on one local Metal device. It
does **not** establish a live D3D12-to-Metal import, a real title dispatch, or
any FPS result.

```mermaid
flowchart LR
    P0[P0: provenance<br/>complete] --> P1[P1: resources<br/>complete]
    P1 --> P2[P2: ordering<br/>complete]
    P2 --> P3[P3: evidence<br/>complete]
    V[V41 sources published<br/>integration inputs needed] --> R1[R1: live contract]
    R1 --> R2[R2: shadow import]
    R2 --> R3[R3: guarded replacement]
    R3 --> R4[R4: matched gameplay]
    P3 -. public validation supports .-> R1
```

## Public foundation plan

### P0 — Provenance and baseline (complete)

- [x] Retain the recorded historical source catalog and verify all manifest hashes before building.
- [x] Add a one-command runner for the public V31 synthetic Metal workload.
- [x] Run the result on Apple M4 Max: 27 Python checks passed and the native workload produced 256/256 exact words with Metal API validation enabled.
- [x] Verify that altered source, compiler failure, wrong GPU output and a successful process without required evidence are all reported as failures.

### P1 — Reusable resource contract (complete)

Scope is limited to `N31Engine` and generated buffers. No D3D12, game process,
shader payload or private runtime data is needed.

- [x] Add focused tests for duplicate identifiers, absent resource/pipeline lookup, zero-size dispatch and oversized-threadgroup rejection.
- [x] Add an injected foreign-device identity rejection test for resources and pipelines; it does not establish second-physical-device behavior.
- [x] Add a repeated execution test that creates, registers, runs and releases isolated engine instances across 32 iterations.
- [x] Add a deterministic resource replacement/reuse harness that proves output remains correct and that rejected registration leaves the original binding unchanged.
- [x] Treat nil resource/pipeline allocation results, unavailable command buffers and nil bind blocks as non-admission; verify engine release after every completed iteration.

Exit condition: each behavior has a synthetic test, the public runner passes, and the report identifies exact pass count, Metal device and any failed iteration. This proves only public-engine resource behavior, not D3D12-to-Metal sharing.

### P2 — Command ordering and synchronization (complete)

- [x] Exercise producer/consumer ordering across multiple command buffers on one queue, without intermediate CPU waits.
- [x] Exercise a shared-event handoff between two independently created queues using generated resources.
- [x] Introduce deterministic failure injection before encode, after submission and before validation; document ownership and recovery at each point.
- [x] Run a 32-iteration generated-resource stress loop with Metal API validation and retain only sanitized aggregate results.

Exit condition: every admitted job has a final completion check and exact output; every rejected job leaves no claimed native result. This does not prove cross-process synchronization with D3DMetal.

### P3 — Evidence and profiling discipline (complete)

- [x] Extend the local report schema with separate fields for source provenance, compilation, synthetic output equality, synchronization result and timing.
- [x] Add a report validator that accepts only complete public synthetic evidence and rejects any other scope.
- [x] Publish a benchmark template for later matched free-roam runs: location, settings, warm-up, sample count, frame-time percentiles, memory pressure, texture/pipeline backlog and visual errors.

Exit condition: a reviewer can reproduce every public claim from a command, log and sanitized report without access to game data.

## Historical runtime integration plan

These are the remaining tasks. They are sequential: a later gate must not be
started from synthetic evidence alone.

### R1 — V41.3 live contract

**Status:** selected source and patch files are published; the complete
candidate build and launch contract remains unverified.

Rechecked on 2026-12-02 against upstream `bb0816c`: merged PR #3 publishes
`native/N41BufferViews.h`, `native/N41BufferViews.m` and the V41.2, V41.3.4 and
V41.4.1 patches on main. These source files match the research branch; the
source archive also supplies the separate, pinned V42.5.3 patch. The V41
candidate's exact base revision, any V41.3.4-to-V41.3.5 delta, bridge/service
provenance and compatible launch configuration still need confirmation.
The N4134 diagnostic summary is ready for source review and sanitized samples;
its generated fixtures do not establish live admission. See the
[R1 source handoff](R1_HANDOFF.md). A candidate executable can be built locally
from a complete source handoff; a prebuilt binary is not a prerequisite.

- [x] Add a local fail-closed checker for sanitized bounded-marker evidence; it rejects malformed, incomplete, conflicting and out-of-bounds records.
- [x] Add a local provenance-manifest tool that records only artifact filenames, sizes and SHA-256 digests.
- [x] Add a local provenance verifier that rejects any changed, substituted, or missing artifact before candidate launch.
- [x] Document the Graphics V5 reference-runtime boundary and the R1 handoff requirements.
- [x] Add one local preflight that combines provenance verification with bounded marker-evidence admission.
- [x] Verify saved evidence bundles by rebuilding their preflight summary, rechecking artifact hashes and recording input-file digests.
- [x] Exercise malformed markers, numeric bounds, invalid JSON/report types, changed artifacts and safe report creation with generated fixtures.
- [x] Add a separate N4134 diagnostic summary using the published field names; keep refusals and observations out of contract admission, and leave unconfirmed value encodings opaque.
- [ ] Record the candidate source revision, patch digest, executable digest and reference launcher digest.
- [ ] Launch the versioned candidate and prove the intended executable, bridge and service were loaded.
- [ ] Collect the documented candidate's bounded `N4134 OBSERVED`, `VIEW`, `CONSTANT` and `REFUSED` diagnostics during free roam; confirm their value encodings against the exported hook.
- [ ] Resolve target shader identity, descriptor type, format, element count, offset, range, backing allocation, view generation and aliasing.
- [ ] Write an admission rule that retains the original dispatch whenever any field is unsupported or changes during the job.

**Exit evidence:** sanitized marker summary from the exact runtime and a
reviewed live-resource contract; the original dispatch remains authoritative.

The completed preparation tools do not complete the five live R1 tasks. The
remaining runtime checklist is R1: 5, R2: 5, R3: 4 and R4: 5 tasks (19 total).
See [bundle review and its limits](REPRODUCE.md#verify-the-r1-evidence-bundle).

Public foundation acceptance (2026-12-02): 76 Python tests passed;
V31 produced 256/256 exact words; resource and ordering workloads each passed
32/32 iterations with Metal API validation. Final review also added rejection
of mismatched queue/command-buffer devices, exclusive creation of provenance
and preflight reports, and complete synthetic-report provenance/step checks.

N4134 diagnostic follow-up: 94 Python tests passed, including 18 new tests for
the published marker shapes, refusal accounting, opaque values, output safety
and rejection of live records by the older N412 fixture checker. After merging
upstream `bb0816c`, all 94 tests and all 91 archived-path checks passed again.
Fresh M4 Max synthetic Metal validation produced 256/256 exact words and
32/32 resource and ordering iterations with Metal API validation enabled.

### R2 — Imported resource shadow path

- [ ] Import exactly one R1-admitted resource into the ARM64 service without casting D3D12 objects as Metal objects.
- [ ] Prove resource ownership, lifetime, access mode, queue visibility and covering fences for every shared allocation.
- [ ] Run native work as a shadow path while the original dispatch remains authoritative.
- [ ] Compare the independently produced output byte-for-byte after both sides have completed.
- [ ] Reject unsupported imports, lost generations, missing fences and mismatched output without claiming a native result.

**Exit evidence:** repeated independent byte-exact comparisons and completed GPU
fences for one real target.

### R3 — Guarded replacement

- [ ] Define a narrow per-dispatch eligibility predicate from the R1/R2 contract.
- [ ] Add an opt-in replacement switch that defaults to the original dispatch.
- [ ] Omit an original dispatch only after native completion, writeback and the covering fence are proven.
- [ ] Record fallback activation and preserve a fail-closed route on every rejected or failed job.

**Exit evidence:** repeated correct live outputs, ordered writeback completion
and a demonstrated fallback on unsupported inputs.

### R4 — Matched gameplay measurement

- [ ] Run the baseline and candidate with the same route, save, scene, settings, display configuration and warm-up.
- [ ] Collect enough repeated frame-time samples to report median, 1% low, 0.1% low, P95, P99 and maximum frame time.
- [ ] Record memory pressure, texture streaming, pipeline backlog, fallback count and GPU/fence failures.
- [ ] Review visual output for corruption, flicker and quality changes.
- [ ] Publish only sanitized aggregate results using the [benchmark template](BENCHMARK_TEMPLATE.md).

**Exit evidence:** matched baseline/candidate distributions and visual review.
This is the first gate that can support a gameplay performance claim.

## Established foundation (bounded local evidence)

- [x] V31–V35: ARM64 execution, resource interoperability, Wine bridge, replay comparisons.
- [x] V36.5.3: independent live consumer shadow comparison, eight exact outputs.
- [x] V36.7–V36.9: selected dispatch replacement, ordered writeback and persistent service.
- [x] V37: multi-pipeline native service compiled; V37.5 bounded paired execution reported.
- [x] V38.1: native runtime switch and bounded completions; no causal performance gain.
- [x] V39.2–V39.7.3: shader recovery and assembler positive control; two conversions still refused.
- [x] V41: typed-buffer view library compiled.
- [x] V41.2: buffer-contract hook compiled in isolated candidate.

## Historical milestone mapping

The R1–R4 checklists above are the actionable sequence. They replace the older
version labels with evidence gates while retaining this mapping for continuity.

| Earlier label | Current gate | Remaining intent |
| --- | --- | --- |
| V41.3 | R1 | Establish the live view, allocation and CBV contract. |
| V42 | R2 | Reuse a proven imported resource and remove only safe copies or waits. |
| V43–V44 | R3 | Admit and group only eligible dispatches; address residency, descriptor churn and unsupported shaders without reducing correctness. |
| V45 | R4 | Compare repeated matched free-roam runs for frame time, memory pressure and visual fidelity. |

The exact candidate revision still needs review and sanitization before any R1
work. Conversion failures and the earlier pair-06 discrepancy are investigation
items only if they are relevant to the R1 target.

Full gpucapture is not a prerequisite and is not scheduled for repetition. Use targeted instrumentation where it directly supports the next gate.

## Historical acceptance targets

- [ ] 15 real FPS (66.67 ms/frame).
- [ ] 30 real FPS (33.33 ms/frame).
- [ ] 60 real FPS (16.67 ms/frame), aspirational.

Version numbers are proposed engineering steps, not dates or guarantees. See [validation](VALIDATION.md) for measurement rules.
