# R1 evidence bundle and parser-resilience design

## Goal

Make the local R1 handoff reproducible and reviewable without launching a
candidate or consuming game content or raw runtime traces. Supplied artifacts
are read only for integrity checks; tests use generated files. The work has two parts:

1. validate one saved, sanitized R1 evidence bundle as a coherent set;
2. add deterministic boundary tests for the N412 marker and preflight-report
   parsers.

The work does not load a candidate, establish a D3D12-to-Metal import, verify
candidate launch, replace a dispatch, or make a performance claim.

## Chosen approach

The bundle verifier will receive three already-sanitized local files:

- an R1 provenance manifest;
- one N412 marker log from one launch session;
- a saved R1 preflight report.

It will independently reconstruct the preflight result from the manifest,
artifacts supplied at review time, and marker log. It will compare the rebuilt
result with the supplied report, then validate the report's schema, scope and
non-runtime boundaries. Success means current artifacts match the manifest and
the aggregate summaries agree. It does not authenticate the log's origin or
validate the actual source checkout. File digests identify the reviewed inputs;
different metadata can yield the same summary, so prior digests must be retained
separately for comparison.

The verifier will print a compact JSON result and optionally write it to a new
report file. The result will contain schema and scope identifiers, boolean
review status, input-file digests, and safe mismatch categories. It will never emit source paths,
raw marker lines, artifact contents, process addresses, or game-derived data.

## Components and data flow

`tools/verify_r1_evidence_bundle.py` will be the new command-line entry point.
It will reuse the existing `run_preflight` and `validate_report` functions:

```text
provenance manifest + supplied artifacts + one marker log
                    │
                    ▼
              run_preflight
                    │
saved preflight report ── compare ── validate_report
                    │
                    ▼
         sanitized bundle-review result
```

The command will require exactly one marker log, matching the existing R1
preflight rule. It will reject a changed artifact, invalid provenance, malformed
or rejected markers, an altered saved report, a scope mismatch, and any report
that claims candidate launch or native replacement.

An optional output path will refuse to overwrite an existing file. The saved
result will be self-identifying and will state that it is not runtime evidence.

## Parser-resilience coverage

The existing marker and report parsers will receive table-driven tests for:

- unknown, duplicate, missing and malformed marker fields;
- numeric limits, negative values, overflowing slot ranges and conflicting
  repeated records;
- malformed JSON structures and missing report sections;
- non-empty rejection categories, absent admitted jobs, and overstated launch
  or replacement claims.

The tests will use only generated text and temporary files. They will not invoke
Metal, a launcher, or a candidate executable.

## Error handling

The bundle verifier is fail-closed. It exits nonzero whenever any component
cannot be read, the reconstructed preflight is not review-ready, the supplied
report differs from it, or either report validator rejects it. A failure result
names only the safe category: provenance, markers, report, or bundle mismatch.

No tool will modify source artifacts, marker logs, or existing evidence reports.

## Acceptance criteria

- A matching generated bundle validates through both the command and unit
  tests.
- Each corruption class fails: altered artifact, malformed marker, changed
  report, wrong scope, and runtime-overclaim.
- A requested output report is self-identifying, sanitized and non-overwriting.
- The full Python suite and public Metal validation runner remain green.
- Documentation gives a single command sequence for the verified bundle.
