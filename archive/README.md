# Historical source recovery

[The SHA-256 manifest](../reports/recovered-sources.json) maps recovered
checkpoints to exact bytes, source-relative names and dependencies.
[The original manifest](../reports/source-manifest.json) and
[the original archive index](../reports/source-archive-index.json) cover the
existing public snapshots. Existing paths are retained.

The [V38.4.1 build audit](../docs/V38_4_1_BUILD_AUDIT.md) records the offline
reconstruction and static comparison of its Windows executable.

- [V00–V09](V00-V09/) holds the earliest surviving UMA prototype and V2, V3,
  V5, V6 and V7 files. The earliest prototype has a timestamp and no confirmed
  version label.
- [V10–V19](V10-V19/) adds V10, V12 and V17 graphics, resources and validation
  source. Several files require external inputs.
- V20–V30 keeps its previously published V20, V21 and V22 checkpoints under
  [native/](../native/).
- [Native sources](../native/) also holds newer Metal code and the independent
  structural binding test. [BareMetalVI V42](../baremetal/) has its own patch
  and upstream revision.

GitHub disabled the historical VIctory upstream and fork network after a
[copyright notice](https://github.com/github/dmca/blob/master/2026/12/2026-12-01-take-two-6.md).
Local VIctory trees and deltas with unresolved base revisions or redistribution
status were kept outside this publication. The archived V2/V3 Rust clients are
standalone and use a shared-memory file and system APIs.

V0 has no confirmed source. Other version numbers can appear in local build
names or historical notes with no corresponding reviewed and reproducible
source set. See the [recovery status](../docs/SOURCE_ARCHIVE.md) for what the
archive can currently establish.

## Italiano

Il manifest associa i sorgenti recuperati, gli SHA-256 e i prerequisiti.
Il primo prototipo ha una data e una versione sconosciuta. Gli snapshot GitHub
già presenti conservano i percorsi originali. I sorgenti e le patch locali di
VIctory con base o diritti di distribuzione da verificare restano nell’audit
locale. Alcuni test storici richiedono input esterni.
