# Graphics V5 reference boundary

[3r1 Graphics macOS](https://github.com/fabriziodee/3r1-Graphics-macOS) is the
reference runtime and launcher effort for this research. It records a pinned
VIctory/CrossOver/D3DMetal configuration, local build manifests, launcher
preflight checks, and matched gameplay measurement practice. Native Metal is a
separate experimental backend; Graphics V5 evidence does not prove a Native
Metal integration result.

## What R1 may reuse

| Graphics V5 evidence | R1 use | Does not establish |
| --- | --- | --- |
| Pinned runtime revision and local manifest | Identify the baseline launcher and environment | Native candidate provenance |
| Launcher preflight | Confirm the reference route before a candidate run | Candidate executable, bridge, or service loaded |
| Matched scene/settings record | Define a later baseline for R4 | Live resource import or output correctness |
| Sanitized diagnostics | Keep public reports free of proprietary inputs | Metal resource ownership or synchronization |

## R1 handoff

1. Retain the known-good Graphics V5 launcher and its recorded environment.
2. Capture the V41.2 candidate source revision, patch, candidate binary and
   reference launcher with `capture_r1_provenance.py`.
3. Verify the same artifacts immediately before launch with
   `verify_r1_provenance.py`.
4. Confirm the candidate executable, bridge and service loaded; this is a
   separate observation from a successful Graphics launcher preflight.
5. Collect only bounded `N412 TARGET`, `N412 SLOT` and `N412 CBV` records.
   Validate them locally with `check_live_contract.py`.
6. Preserve the original dispatch until resource identity, view layout,
   allocation ownership, lifetime and queue visibility are proven.

## Boundaries

Use only authorized local installations and dependencies. Do not copy game
content, extracted shaders, runtime binaries, raw logs, captures, keys or
machine-specific inventories into this repository or its Project Master.

Graphics V5 performance measurements must remain attributed to Graphics V5.
Native Metal may report gameplay measurements only after R1–R3 have passed and
the matched-run requirements in `BENCHMARK_TEMPLATE.md` are met.
