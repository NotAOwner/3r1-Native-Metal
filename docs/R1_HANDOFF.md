# R1 source handoff

Checked: 2026-12-02. R1 remains open: all five live acceptance tasks in the
[roadmap](ROADMAP.md#r1--v413-live-contract) are unfinished. The public foundation
and evidence tools are ready, but they cannot substitute for runtime evidence.

## What is available

- Native Metal upstream is at
  [`fffe22d74d8bdb6bff790e6bef2f1f7f8b2f8948`](https://github.com/fabriziodee/3r1-Native-Metal/commit/fffe22d74d8bdb6bff790e6bef2f1f7f8b2f8948).
  Its only published branch is `main`; the branch/tag, release, pull-request and
  issue listings contained no candidate handoff at the time checked.
- The pinned [README](https://github.com/fabriziodee/3r1-Native-Metal/blob/fffe22d74d8bdb6bff790e6bef2f1f7f8b2f8948/README.md#availability-and-responsible-research)
  explicitly says the exact V41/V41.2 source and runtime patches have not been
  exported. The [source catalog](https://github.com/fabriziodee/3r1-Native-Metal/blob/fffe22d74d8bdb6bff790e6bef2f1f7f8b2f8948/native/README.md)
  describes historical snapshots, not a unified current build.
- Graphics macOS is at
  [`fb5a5ed453b235850a942bbdd6e85a60d933496f`](https://github.com/fabriziodee/3r1-Graphics-macOS/commit/fb5a5ed453b235850a942bbdd6e85a60d933496f).
  Its Graphics V5 build procedure provides a separate reference runtime, not
  the Native Metal V41.2 diagnostic candidate.
- The local Project Master has no candidate handoff, and searches of the
  relevant local Graphics/VIctory source checkouts found no V41.2/V41.3 or
  `N412` hook. This is a scoped search, not a claim about every file on the host.

## Maintainer update — 2026-12-02

Local V41.3.5 was built with Rust 1.100.0 using `cargo build --offline --release --target x86_64-pc-windows-gnu -p victory --features diagnostics -j 4`. Candidate SHA-256: `8976291d743a3481b8aac1dd24234ca0d65e4b046b79dd380dc401550be00374`. This is a reconstructed build procedure, not proof of the original V41.2 flags.

Local cumulative V41.3.4 patch SHA-256: `5a415b82e204d5bbe6c8e2ce1d970bfa91880070fae57e8d1739659d13fc7f45`. Patch bytes, full base revision, V41 source and bridge/service provenance still require export and review.

Target shader: `7de0f9db96ddd295`. Observation is after successful binding in the compute dispatch path. Root table 0, three UAV slots at byte offsets 0/32/64, CBV at 96. Sampling hits 0–7, 256, 1024, 4096 (job = hit + 1). Actual marker families:

- `N4134 OBSERVED job=... slots=... cbv=... descriptor_stable=true same_shadow_overlap=false`
- `N4134 VIEW job=... slot=... allocation=... generation=... format=... elements=... offset=... range=... backing=...`
- `N4134 CONSTANT job=... allocation=... offset=... size=... host_size=...`
- `N4134 REFUSED job=... original_path=true`

Generation is descriptor generation, not backing allocation generation. Allocation identity and overlap checks are scoped to the runtime shadow; distinct-shadow aliasing and Metal resource identity are unresolved. Do not equate these markers with the N412 fixture grammar or treat refusal as admission.

Maintainer reports five minutes of gameplay and intentional exit; 11 refusals, zero accepted contracts. Original dispatch preserved for this target. Next: reason-coded admission diagnostics, then reviewed source export and live identity verification. No R1 completion or R2 import claim.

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
establish that the unpublished hook emits the same grammar, or that its numeric
and identity fields have the semantics assumed by the evidence checker.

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
Still needed: the full base revision and patch bytes (including any V41.3.4 to
V41.3.5 delta), matching bridge/service code and provenance, compatible launch
configuration, and small sanitized examples confirming the value encodings.
No source archive, private-channel invitation or runtime package has been
received as part of this request.

## Maintainer request template

We have reproduced the public synthetic Metal workloads on an Apple M4 Max and
prepared local provenance and bounded-marker review tools. We would like to
continue with the V41.3 live-contract gate, retaining the original dispatch.

Could you publish a reviewable V41/V41.2 source branch or ordered patch set with
its base revision, build commands/toolchain, and required PE/Unix bridge and
ARM64 service versions? We also need a sanitized reference launcher/configuration
and the diagnostic target/slot plus actual N412 field definitions and observation
points. The current public checkout contains historical snapshots, so we cannot
reproduce the documented candidate yet. We can build our own executable from
source; no game files, extracted shaders, proprietary binaries or private logs
are needed for this source handoff.

## If the source cannot be shared

An independently implemented diagnostic path on public VIctory source is a
possible alternative. It needs its own defined target, instrumentation,
descriptor and allocation tracking, bridge/service selection, and live launch
validation. It would be a new candidate, not a reconstruction certified to match
V41.2. The R1 exit conditions still apply; relabeling historical code or passing
more synthetic fixtures would not complete them.
