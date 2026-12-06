# Current research checkpoint — V48.0

Date: 2026-12-06. See [shader-first V45–V48 checkpoint](V45_V48_SHADER_CHECKPOINT.md) for the latest local evidence, including V45.1 stable translation coverage, V45.6 experimental geometry conversion, V46 offline sampler work and V47 gameplay profiles. V48.0 is a new locally built ARM64 executable with observed free roam. V45.1 remains a fallback; V47.7 is an experimental configuration. The exact [V48.0 source delta](../baremetal/patches/v48.0-unified-engine.patch) is merged on main via [PR #6](https://github.com/fabriziodee/3r1-Native-Metal/pull/6). Local regression totals: 674 shader and 1,022 GPU tests passed, zero failures. Prioritize geometry draw integration, sampler semantics and lane-mask correctness before further scheduler experiments.

## Public V48.0 source baseline

PR #7 merged on 2026-12-06 (commit `c2a5bfa`): [engine source](../engine/), 733 files including 24 synthetic fixtures. A separate local build from the published source produced an ARM64 executable and passed 674 shader and 1,022 GPU-crate tests, zero failures, 21 ignored. Eight hosted public checks passed; the new independent Rust CI is under validation. This is not a gameplay test of the public snapshot. BCPack tables are external and V48.1 has not been synchronized.

Next: [active roadmap](ROADMAP.md) and [tester tutorial](TUTORIAL_V48.md).

## Historical V42.5.3 checkpoint

Date: 2026-12-02. See [V42 BareMetalVI ARM64 AOT checkpoint](V42_BAREMETALVI.md) for the historical V42 evidence. V42.5.2 is the last reported gameplay candidate. The archived V42.5.3 delta passed a local release build and 11 address tests. The observed 5.9 FPS HUD peak comes from the earlier V42.5 session. The next V42 gate is a matched gameplay benchmark. The V41 hybrid gates remain open separately.

## Historical V41.2 checkpoint

Date: 2026-12-01. Reference: M1 Max / 32 GB UMA, Graphics V5, recovery candidate V38.4.1. Free roam reached in the reference runtime.

## Verified locally

- V41: Mach-O ARM64 typed-buffer view library compiled; supports RGBA16Uint and RGBA32Uint, 64 cached entries and conservative 64 MiB retention accounting.
- V41.1: existing shadow-buffer resolver and descriptor generation/copy paths identified.
- V41.2: isolated x86-64 Windows PE runtime candidate compiled, 12 warnings, 86 seconds, no build errors. Original Graphics V5 hash and V38.4.1 preserved by the local build procedure.
- V41.2 adds a bounded shader-specific hook recording candidate view format, element count, offset, range, backing size and CBV contract. No dispatch suppression added for this target.
- Project Master: 79 development directories inventoried, 19 component links and two local Git repositories identified; no heavy-file relocation. See [structure](PROJECT_STRUCTURE.md).

## Not verified

- V41.2 execution in gameplay; actual selected format and backing identity; exact host descriptor after staging/mirroring.
- Import of the actual host buffer into the ARM64 service, lifetime and cross-queue synchronization.
- Native execution or byte-exact output for the new buffer target; sustained frame-rate improvement.
- Exact latest local source synchronization to GitHub.

## Historical next gate — V41.3

Launch the isolated candidate using a versioned copy of the reference launcher; confirm the intended executable is loaded. Collect the bounded N412 TARGET, N412 SLOT and N412 CBV markers in free roam. Resolve host view layout and ownership before any native replacement. A shadow lookup is not proof of actual host slot contents. A pointer is not a persistent resource identifier. Preserve original dispatch and do not add unsynchronized payload access.

Only after a real resource import and a correct fenced comparison should selective execution be considered. Stop if the resource contract is unsupported. No further full gpucapture runs; the previous attempts were incomplete. Keep development local, outside cloud-synced storage, and update the checkpoint after each milestone.

## Public vs local

[Source catalog](../native/README.md) lists historical code. [Current checkpoint JSON](../reports/current-checkpoint.json) describes local work, not a public binary. Do not present an unreviewed local snapshot as a public release.
