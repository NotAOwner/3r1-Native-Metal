# Source recovery and future synchronization

The recovery was checked against public base
`fc989d3cf377d87d12ed64ce09828a2a51f965e0`. It includes 14 groups of historical
source, including an unnumbered UMA prototype and a separately numbered
structural test. The new files are 18 original source files, two Rust project
configuration files and one exact GPL-3.0 delta. All 63 entries of the historical
manifest and the seven entries of the prior archive index were checked. The
combined verifier covers 91 distinct paths.

The most recent historical source files on GitHub can be inspected with
`python3 tools/sync_source_archive.py verify`. The expanded local inventory is
retained on the development machine. Host-specific launchers, private
configuration, raw runtime evidence, vendor files and builds are outside the
archive. The full V0–V42.5.3 history remains incomplete. In particular, V4, V8,
V9, V11, V15, V19, V23 and V25 have local evidence or dependency-bound material
with unresolved source lineage or external inputs. V13–V14, V18, V24, V26–V30 and
several later experiments have incomplete source sets or only local records.
Numbers without a matching source set or checkpoint are unconfirmed.

## Reproducing selected checkpoints

The V2 and V3 clients target Windows. V3 uses the same Cargo configuration and
lockfile bytes as V2. In a scratch copy of V3, place the V2 `client/Cargo.toml`
and `client/Cargo.lock` next to V3's `client/src/main.rs`. The manifest records
both aliases. Build V2/V3 on the Windows target with Cargo and compile their
Metal host files with Xcode's Clang and the Metal and Foundation frameworks.
The unnumbered UMA prototype has embedded synthetic compute source. The V40.1
typed-buffer harness has its original synthetic Metal kernel next to the host
source. The structural binding-index test uses `rustc --test` and the standard
library, with `rustc --edition 2024 --test`. Several other archived files require external fixtures or separate
dependencies, as listed per checkpoint in the manifest.

On M1 Max, the unnumbered UMA prototype passed all eight coherence rounds. The
V2/V3 Metal hosts compiled and both clients passed Cargo check on the Windows
MSVC target. The structural test passed three cases. The V40.1 Objective-C host
compiled. Its separate Metal kernel requires the standalone Xcode Metal
Toolchain component for offline compilation.

See [the V42 checkpoint](V42_BAREMETALVI.md) for the applicable BareMetalVI
revision, Rust version and reproduction steps. GPU timing numbers remain
associated with their original experiments.

## Repeat the sync

From a clean archive branch, use the commands below. The inventory and review
files belong in an external local directory.

```sh
python3 tools/sync_source_archive.py inventory /path/to/sources > /path/to/local/inventory.json
python3 tools/sync_source_archive.py plan /path/to/sources /path/to/local/review.json
python3 tools/sync_source_archive.py prepare /path/to/sources /path/to/local/review.json
python3 tools/sync_source_archive.py verify
```

The review file contains `checkpoint`, a one-line public `changelog` and a
`files` array. Each entry supplies `source` relative to the source directory,
`destination` relative to the repository, `sha256`, `license`,
`license_evidence` relative to a tracked repository notice, and
`approved: true` after reviewing the file's contents and rights. Review patches
against the exact licensed upstream revision. The helper validates the recorded
license evidence path and runs text and credential checks. The reviewer
determines redistribution rights and checks for material the automatic rules
cannot identify. The resulting manifest contains destination paths and hashes.

`prepare` requires a clean `archive/` branch and writes a local reference at
`refs/archive-backups/<base SHA>` before it adds files and updates the changelog.
Review the diff, stage the intended files and commit. To discard an uncommitted
attempt, restore the tracked changelog from the backup ref and remove only the
new paths listed in the plan. To undo a published archive commit, create a
revert via `git revert <commit>` and submit it through the normal PR flow.
`python3 tools/sync_source_archive.py publish` pushes the clean, committed
archive branch to the canonical GitHub repository. Open a PR and wait for CI.

## Italiano

L’archivio aggiunge sorgenti originali e verifica i file storici già presenti.
V0 e altri checkpoint restano senza sorgenti completi verificabili.
Il flusso per gli aggiornamenti futuri parte da un inventario locale e da un
elenco esplicito di file revisionati con SHA-256 e provenienza della licenza.
`plan` mostra il risultato senza scrivere. `prepare` crea un riferimento Git di
backup, aggiunge i sorgenti unici e aggiorna manifest e changelog.
La pubblicazione richiede un commit sul branch di archivio e il comando
`publish`. Un commit distribuito si annulla con `git revert` tramite PR.
