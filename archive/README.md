# Historical source recovery — V0–V30

Preserve the original source files and relative paths when available. Existing public snapshots remain in [native/](../native/); do not duplicate or relocate them just to fill version numbers.

The historical [manifest](../reports/source-manifest.json) catalogs 63 entries; [archive index](../reports/source-archive-index.json) adds the recovered V41 files and V42 proposal. This does not prove complete coverage from V0. Missing versions are not fabricated.

Use [read-only inventory](../tools/inventory_local_sources.py) on explicit local development roots to locate remaining source candidates and their SHA-256 digests. The inventory excludes obvious runtime and game-data directories and never uploads anything. Every source candidate still needs review for licensing, secrets, private paths, generated game code and embedded proprietary material. Publish only verified, redistributable source, retaining upstream notices. No force pushes, binary or cache copies, or removal of existing history.
