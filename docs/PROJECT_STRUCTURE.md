# Project structure and continuity

## Public repository

```text
README.md / README.it.md
CHANGELOG.md
CONTRIBUTING.md
docs/             architecture, roadmap, validation, reproduction
engine/           materialized V48.0 engine, Rust crates, Metal backend and tests
baremetal/        pinned upstream deltas and provenance
archive/          historical archive index
native/           historical experimental source snapshots
reports/          sanitized evidence and source manifest
tools/            offline marker inspection
tests/            synthetic tool tests
.github/          contribution templates, funding and CI workflows
upstream-notices/ third-party notices
```

Existing versioned source paths are retained to avoid breaking references and provenance. The public tree is deliberately smaller than the local workspace. The active V48.0 source builds directly from engine/; the archived patch is retained for provenance, not required for compilation.

## Local Project Master

Suggested local root: `~/Developer/3r1-Native-UMA`, on the internal SSD outside iCloud. The December 1 local inventory reported 79 development directories, 19 component links and two detected Git repositories.

```text
3r1-Native-UMA/
  builds/                      versioned experiments and candidates
  Project-Control/
    START-HERE.md              current handoff
    Locations/                 links to local dependencies
    Repositories/              links to local Git worktrees
    Checkpoints/<timestamp>/   checkpoint, patch and selected report copies
    Inventory/                 build and location indexes
```

The local master is an index, not a self-contained backup. Links point to existing files and must not be mistaken for relocated or independently copied components. Do not move runtime/bottle/toolchain folders without updating absolute references. Do not publish the local inventory, raw paths, linked game content or checkpoint binaries.

## Checkpoint protocol

For each milestone record the version, exact source revision or patch, candidate digest, build configuration, reference settings, observed validation, limitations and next acceptance gate. Preserve the last working launcher/runtime. Keep local diagnostics separate from the sanitized public report. Do not repeat earlier experiments without a specific regression.

## Export

Review only selected source files and small aggregate reports. Check provenance and licensing, remove machine-specific paths, credentials and proprietary inputs, then update the source manifest. A successful local compile does not certify that the public source tree reproduces the same binary. No blanket sync of the local master or Git add of linked content.
