# Historical native source catalog

These versioned folders are experimental source snapshots retained at their original paths. They are not a unified buildable backend. See [source manifest](../reports/source-manifest.json) for the actual recorded files and [upstream notices](../upstream-notices/) for retained notices.

| Area | Existing snapshot families |
| --- | --- |
| Execution and shader binding | V16, V20–V22, V31–V32 |
| Resource interoperability | V33, V34 resource foundation and allocation adapter, V34.7–V34.8 |
| Wine interface and synchronization | V34.4, V34.9–V34.9.3 |
| Real shader offload and live routing | V35, V36, V36.5 |

Newer local experiments (V37–V41.2) are documented in [checkpoint](../docs/CHECKPOINT.md) and [validation](../docs/VALIDATION.md). Exact local revisions have not been reviewed and exported in this update. No reconstructed replacement source is passed off as the compiled local revision.

When exporting future code, preserve historical paths, update the manifest and document build inputs, ownership, synchronization, licensing and validation status. Do not include proprietary payloads, compiled game-derived shaders or runtime binaries.
