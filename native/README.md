# Historical native source catalog

These versioned folders are experimental source snapshots retained at their original paths. They are not a unified buildable backend. See [source manifest](../reports/source-manifest.json) for the actual recorded files and [upstream notices](../upstream-notices/) for retained notices.

| Area | Existing snapshot families |
| --- | --- |
| Execution and shader binding | V16, V20–V22, V31–V32 |
| Resource interoperability | V33, V34 resource foundation and allocation adapter, V34.7–V34.8 |
| Wine interface and synchronization | V34.4, V34.9–V34.9.3 |
| Real shader offload and live routing | V35, V36, V36.5 |

V37–V40 remain incompletely archived; see [checkpoint](../docs/CHECKPOINT.md) and [validation](../docs/VALIDATION.md). V41 typed-buffer interface and implementation plus three cumulative runtime patches were recovered byte-for-byte from `research/v41-live-contract` onto `main`. See [archive index](../reports/source-archive-index.json) for exact Git blob IDs. The [exact V42.5.3 patch](../baremetal/patches/v42.5.3-memory-table.patch) is archived against pinned upstream BareMetalVI. See the [recovery manifest](../reports/recovered-sources.json) for the additional native snapshots. Historical V0–V30 gaps are tracked in [archive](../archive/README.md). No reconstructed replacement source is passed off as the compiled local revision.

When exporting future code, preserve historical paths, update the manifest and document build inputs, ownership, synchronization, licensing and validation status. Do not include proprietary payloads, compiled game-derived shaders or runtime binaries.
