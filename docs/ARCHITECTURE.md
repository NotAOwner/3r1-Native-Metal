# Architecture — V41.2 checkpoint

## Active V42 architecture — separate ARM64 AOT experiment

V42 uses upstream [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI), pinned to `31ec834e583b49942413437665aba5c0834a07a7`, rather than the hybrid bridge described below.

```text
Locally lifted ARM64 title modules
    -> ARM64 BareMetalVI host / Rust HLE
    -> native descriptor and memory-table preparation
    -> direct Metal backend / command queues
    -> display
```

Full pool residency is opt-in on the M1 Max 32 GB. Descriptor batching is experimental. V42.5.3 proposes faster contiguous page-run reconstruction, not an incremental table or a proven speedup. See [V42 evidence](V42_BAREMETALVI.md). No claim of complete compatibility, end-to-end zero-copy or 30 FPS. The following architecture documents the historical V41 hybrid path; its integration gates remain open.

## Current buffer integration

V41 adds an ARM64 typed-view cache for existing shared Metal buffers (RGBA16Uint / RGBA32Uint). V41.2 adds a separate Rust diagnostic hook to resolve a target UAV view through the existing shadow-buffer path. These components compile but are not yet connected by a verified live import. The view resolver may select a different backing allocation; descriptor staging, mirroring and generation must be respected.

Do not cast D3D12 resources into Metal objects or infer sharing from UMA. Validate exact backing allocation and layout, Metal alignment and usage, aliasing, lifetime and cross-queue visibility. A recorded pointer is not a durable identity. The default path keeps the original dispatch.

## Scope

The reference runtime reaches free roam. The native graphics effort is a selective compute backend, not a complete ARM64 game port. Wine/Rosetta and D3DMetal remain in the path for unhandled work.

## Execution path

VIctory draw/dispatch routing → PE/Unix bridge → persistent XPC → ARM64 Metal service → native queue → IOSurface-backed staging outputs → ordered D3D12 GPU writeback.

V36.5.3 used shadow execution: original dispatch remained authoritative, GPU outputs were read back for an independent live comparison. V36.6 introduced execute-only mode. V36.6.1 wrote native outputs back while retaining the original. V36.7 omitted only eligible original consumer dispatches. V36.8.1 merged the synthetic recording gate and coalesced writeback completion with the next same-queue fence. V36.9 reused a connection and three argument/descriptor buffers.

## Resource contract

| Pipeline | Identifier | Groups | Threads per group | Inputs | Outputs | Extra constants |
| --- | --- | --- | --- | --- | --- | --- |
| Producer | ddff4833d895caf0 | 1×256×1 | 256×1×1 | RG32Float | RGBA16Float, RG16Float | 112 bytes |
| Consumer | 811d22a5c9d794db | 256×1×1 | 1×256×1 | RG16Float, RGBA16Float | RG16Float, RGBA16Float | None in current contract |

All listed textures are 256×256, one mip, array slice and sample in the accepted contract. Producer and consumer resources must be matched by actual identity and dependency, not by matching sizes or shader identifiers alone.

Producer constants originate from a deferred descriptor fill; the proposed V37.1 path reads them after submission, while the scratch allocation remains owned. Do not read uninitialized record-time memory or reuse historical constants as live input.

## Synchronization and safety

- Check descriptor type, format, dimensions, ownership and state before admission.
- Preserve original dispatch when admission fails.
- Record pre-dispatch staging copies; ensure GPU inputs are complete before native execution.
- Require native GPU completion acknowledgement before writeback.
- Retain command allocator, shared resources and job objects through their covering fence.
- Do not remove real title waits; synthetic boundaries must be distinguishable and satisfied.
- Failure after dispatch omission is fail-closed in the current experimental candidate, not a transparent fallback. A five-second caller timeout does not cancel already-running GPU work.
- Serialize reuse of Metal buffers until their prior GPU commands complete.

## Remaining overhead and risks

The path still involves CPU-assisted synchronization, XPC, per-job shared staging allocations and GPU copies. It is not zero-copy end-to-end. The bounded experiment does not demonstrate indefinite resource reuse, all shader variants, correctness across scenes, or stable throughput. The older pair-06 original-capture discrepancy remains open. Unsupported 64-bit atomic operations and graphics shader compatibility remain research tasks.

## Next design

Resolve the live typed-buffer contract and verify import before comparing independent outputs. Preserve the original dispatch. For pipeline fusion, prove intervening reads, writes, barriers, aliases, constants and resource lifetimes. Expand only to measured candidates and compare end-to-end frame time before scaling offload.

## V42 BareMetalVI path

V42 runs through the upstream ARM64 host, Rust HLE and direct Metal backend. The V42.5.3 delta changes the native GPU page-table builder. It fills runs of 64 KiB pages that share the same pool pair and address bias. The address tests compare the generated table and pair state against the original implementation. See [the V42 checkpoint](V42_BAREMETALVI.md) for the upstream revision and evidence.

Il percorso V42 usa l’host ARM64 e il backend Metal di BareMetalVI. La patch V42.5.3 raggruppa pagine contigue nelle ricostruzioni della tabella e verifica l’output contro l’algoritmo originale.
