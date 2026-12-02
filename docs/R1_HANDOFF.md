# R1 source handoff

Checked: 2026-12-02. R1 remains open: all five live acceptance tasks in the
[roadmap](ROADMAP.md#r1--v413-live-contract) are unfinished. The public foundation
and evidence tools are ready, but they cannot substitute for runtime evidence.

## What is available

- Upstream `main` at
  [`bb0816c`](https://github.com/fabriziodee/3r1-Native-Metal/commit/bb0816c48f772b710c1ccf11af71eb5a27c2bad5)
  includes merged PR #3's source archive and PR #4's static build audit.
- The V41 typed-view files (`native/N41BufferViews.h` and `.m`) and V41.2,
  V41.3.4 and V41.4.1 patches are now public on main. Their bytes match
  `research/v41-live-contract`; that branch's earlier unpublished-bundle note
  is historical. The archive and build-audit branches are already merged.
- The V41.3.4 patch confirms the four N4134 marker strings below, zero-based
  view-slot enumeration, descriptor-key rechecks and the observation/refusal
  split. This source review does not prove which revision ran live or resolve
  allocation lifetime and cross-shadow aliasing.
- The [V42 checkpoint](V42_BAREMETALVI.md) supplies a separate BareMetalVI base
  revision and exact V42.5.3 memory-table patch. That native ARM64 host can be
  built and its address tests run without game inputs. It does not complete
  the historical V41 hybrid contract.
- The [Graphics reference](GRAPHICS_REFERENCE.md) remains a separate runtime.
  The remaining V41 inputs are the exact base, any V41.3.4-to-V41.3.5 delta,
  bridge/service provenance and a compatible launch configuration.

## Maintainer update — 2026-12-02

Local V41.3.5 was built with Rust 1.100.0 using `cargo build --offline --release --target x86_64-pc-windows-gnu -p victory --features diagnostics -j 4`. Candidate SHA-256: `8976291d743a3481b8aac1dd24234ca0d65e4b046b79dd380dc401550be00374`. This is a reconstructed build procedure, not proof of the original V41.2 flags.

Local cumulative V41.3.4 patch SHA-256: `5a415b82e204d5bbe6c8e2ce1d970bfa91880070fae57e8d1739659d13fc7f45`. The patch bytes and V41 typed-view source are now published and their archive hashes verify. The full base revision, any subsequent candidate delta and bridge/service provenance still require confirmation.

Target shader: `7de0f9db96ddd295`. Observation is after successful binding in the compute dispatch path. Root table 0, three UAV slots at byte offsets 0/32/64, CBV at 96. Sampling hits 0–7, 256, 1024, 4096 (job = hit + 1). Actual marker families:

- `N4134 OBSERVED job=... slots=... cbv=... descriptor_stable=true same_shadow_overlap=false`
- `N4134 VIEW job=... slot=... allocation=... generation=... format=... elements=... offset=... range=... backing=...`
- `N4134 CONSTANT job=... allocation=... offset=... size=... host_size=...`
- `N4134 REFUSED job=... original_path=true`

Generation is descriptor generation, not backing allocation generation. Allocation identity and overlap checks are scoped to the runtime shadow; distinct-shadow aliasing and Metal resource identity are unresolved. Do not equate these markers with the N412 fixture grammar or treat refusal as admission.

Maintainer reports five minutes of gameplay and intentional exit; 11 refusals, zero accepted contracts. Original dispatch preserved for this target. V41.4.1 reason-coded diagnostic source is now archived, but its build and live evidence remain separate from this V41.3.5 report. No R1 completion or R2 import claim.

## Minimum handoff needed

| Input | Needed detail | What we can do locally |
| --- | --- | --- |
| Reproducible candidate source | Base repository and full revision; ordered patches or a complete committed branch containing the V41 typed-view code and V41.2 diagnostic hook; required bridge/service sources or exact dependencies and interfaces | Review the changes, build an isolated candidate and record its digest |
| Build procedure | Toolchain versions, target, features, flags, dependency revisions and build commands for the candidate and changed bridge/service components | Reproduce the build and record the actual local outputs; do not assume they match the maintainer's binary |
| Reference launch procedure | Reviewable launcher/configuration, runtime versions, required environment settings and how the candidate, bridge and service are selected; use placeholders for private paths | Preserve the working reference and create a separately versioned candidate launcher |
| Diagnostic contract | Target shader identifier and descriptor slot, actual marker syntax, logging limit, observation point relative to descriptor staging/mirroring, and allocation/generation/aliasing semantics | Adapt the evidence parser to the real hook and review whether the observed fields justify admission |

A source branch plus build instructions can replace delivery of a prebuilt
candidate. A locally built executable gets its own identity and evidence; it
must not be described as the maintainer's original compiled artifact. Game
content and the game executable do not provide these development inputs.

The current marker examples are generated fixtures. Their passing checks do not
establish that the published hook was loaded in a particular runtime, or that
its identity fields prove allocation lifetime and cross-shadow alias safety.

## Work after receipt

1. Review the source and build inputs, build an isolated candidate, and record
   source revision, applied patch digest, executable digest and launcher digest.
   Keep the working reference available.
2. Verify the actual loaded executable, bridge and service in a candidate
   session. Hashing files on disk alone does not establish what was loaded.
3. Collect bounded `N4134 OBSERVED`, `N4134 VIEW`, `N4134 CONSTANT` and
   `N4134 REFUSED` records for the documented V41.3.5 candidate during a live
   free-roam session. Confirm concrete field encodings and any schema changes
   with the exported hook. Keep the original dispatch enabled. Review them with
   the [N4134 diagnostic tool](REPRODUCE.md#n4134-live-diagnostic-review), not the
   older N412 fixture preflight. Eleven refusals remain zero admitted contracts.
4. Resolve the actual shader, descriptor type, format, element count, byte
   interval, backing allocation, view generation, CBV layout and aliases after
   the relevant descriptor updates. Missing ownership or identity evidence
   remains an unresolved contract, even if a parser accepts the records.
5. Implement and verify the admission rule against that reviewed contract.
   Unsupported or changing fields retain the original dispatch. Complete R1
   only when the live contract and its evidence have been reviewed.

The handoff enables implementation and testing; it does not guarantee that the
live contract will pass. Resource import and output comparison remain R2 work.

An independent M4 Max test has been offered in the
[handoff request](https://github.com/fabriziodee/3r1-Native-Metal/pull/1#issuecomment-7337785856).
The public source archive now supplies the selected patch bytes. Still needed:
the full base revision, any V41.3.4-to-V41.3.5 delta, matching bridge/service
code and provenance, compatible launch configuration, and small sanitized
examples tied to the exact candidate. No direct reply to the M4 Max request
has been received at this checkpoint.

## Maintainer request template

We have reproduced the public synthetic Metal workloads on an Apple M4 Max and
prepared local provenance and bounded-marker review tools. We would like to
continue with the V41.3 live-contract gate, retaining the original dispatch.

The selected V41 source and patch files are now public. Could you confirm their
exact base revision and patch order, any V41.3.4-to-V41.3.5 delta, and the required
PE/Unix bridge and ARM64 service versions? We also need a sanitized reference
launcher/configuration and a small N4134 sample tied to that candidate. These
remaining integration inputs are needed to reproduce the documented candidate. We can build our own executable from
source; no game files, extracted shaders, proprietary binaries or private logs
are needed for this source handoff.

## If the source cannot be shared

An independently implemented diagnostic path on public VIctory source is a
possible alternative. It needs its own defined target, instrumentation,
descriptor and allocation tracking, bridge/service selection, and live launch
validation. It would be a new candidate, not a reconstruction certified to match
V41.2. The R1 exit conditions still apply; relabeling historical code or passing
more synthetic fixtures would not complete them.
