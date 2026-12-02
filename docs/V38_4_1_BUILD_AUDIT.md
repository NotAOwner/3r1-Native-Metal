# V38.4.1 build audit

An offline Windows x86-64 release build of `victory.exe` succeeded from an isolated
copy of the local V25 snapshot with the V38.4.1 residency patch. A static comparison
explained every differing byte in the PE `.text` section. The two complete PE files
have different SHA-256 hashes. Neither executable was run.

The [machine-readable results](../reports/v38.4.1-build-audit.json) include hashes,
section sizes and comparison counts.

## Build inputs

The build used Rust 1.98.1, the Windows GNU target, MinGW GCC 16.2.0 and GNU AS
2.47. The lockfile and patched source were held fixed while the build inputs were
tested.

```sh
cargo build --offline --locked --release --jobs 3 \
  --target x86_64-pc-windows-gnu -p victory --features diagnostics
```

The historical binary contained the values of five compile-time variables.
The values below illustrate their form.

| Variable | Purpose | Example |
| --- | --- | --- |
| `N365_BUILD_REFERENCE` | Reference directory | `Z:\audit-fixture\references` |
| `N365_BUILD_SERVICE` | Service identifier | `com.example.native-audit` |
| `N381_BUILD_CONTROL` | Runtime control file | `Z:\audit-fixture\native-control.txt` |
| `N384_BUILD_PRESSURE` | Host memory pressure sample file | `Z:\audit-fixture\memory-pressure.txt` |
| `N3841_BUILD_POLICY` | Residency policy file | `Z:\audit-fixture\residency-policy.txt` |

The isolated build with all five historical values reproduced the historical
`.text` size. In an earlier controlled comparison, adding just
`N384_BUILD_PRESSURE` and `N3841_BUILD_POLICY` restored the two file-read
calls in `let_go_idle`. Its complete 1,712-instruction sequence then matched
after address normalization. The original source was held fixed.

## Static PE comparison

| Measurement | Result |
| --- | --- |
| Raw `.text` size | 13,381,120 bytes in each file |
| Raw `.text` differences | 6,338 bytes in RIP-relative displacements to `.rdata` and one byte in the immediate encoding the build directory length |
| Normalized `.text` | Exact match after zeroing only the verified displacement and immediate fields in memory |
| Follow-up on `.rdata` destinations | All 36 initially unresolved pairs matched in the static data comparison. The 59 entries in six jump tables resolved to the same absolute code destinations |
| `.data` and `.reloc` | 59 pointer fields in `.data` reference moved `.rdata` values. Both files have 27,499 DIR64 relocations, 1,966 of which moved within `.rdata` |
| DWARF | 109 build-directory string entries changed. `.debug_info` matched exactly after translating its string offsets |
| COFF | Symbol records matched as a multiset after accounting for generated names, record order, offsets and auxiliary metadata |

The rebuilt PE is 5,023 bytes larger. The raw `.debug_str` section accounts for
1,024 bytes and the COFF string table accounts for 3,999 bytes. The timestamp,
PE checksum and file offsets also changed. The import, TLS and unwind sections
match byte for byte.

## Scope

The result covers compilation and static inspection of the Rust executable.
Runtime behaviour, gameplay and the full historical session stack were outside
the test. The complete historical base and its build inputs are required to
repeat the build. The examples above are placeholders.

## Sintesi italiana

La build release Windows x86-64 di V38.4.1 è riuscita da una copia isolata di
V25. Tutte le differenze nella sezione `.text` sono state attribuite agli
indirizzi verso `.rdata` o alla lunghezza del percorso incorporato. Dopo la
normalizzazione di quei campi, la sezione coincide. Gli SHA-256 dei PE completi
restano diversi per i percorsi, il layout e i metadati di compilazione.
La verifica è statica e gli eseguibili sono rimasti fermi.
