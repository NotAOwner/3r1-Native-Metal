# Reproduction and development guide

The V48.0 public engine can now be compiled from engine/ without applying patches. Start with the [V48.0 tutorial](TUTORIAL_V48.md) ([Italiano](TUTORIAL_V48.it.md)). This is not a standalone installer or a verified V48.1 build. The following legacy instructions concern the historical V31/V41 track, not the current native engine.

## Historical V31/V41 requirements

Apple Silicon Mac, Metal-capable macOS, Xcode command-line tools and, for integration, a compatible VIctory/Wine environment with Rust Windows GNU toolchain. Reference machine: M1 Max, 32 GB UMA. Use legally obtained inputs. Keep the workspace on the internal SSD, outside cloud synchronization.

## Public native validation

From the repository root, run:

```sh
python3 tools/validate_native.py
```

Or invoke the script by its absolute path from another directory. Requirements:
Python 3.9 or newer running as ARM64, an Apple Silicon Mac with Metal access,
and Xcode command-line tools with the macOS SDK. No Wine, game files, downloaded
shader payloads or third-party Python packages are needed for this check.

The runner verifies all source-manifest hashes and sizes, runs the Python tests,
records the compiler version, builds the existing V31 engine and validator as
ARM64, and runs its synthetic two-pass compute workload with Metal API validation
enabled. It requires both successful process exits and the exact 256/256 output
comparison. This tests same-queue ordering and a persistent buffer between two
command buffers, with one final CPU validation wait.

It also runs the public resource-contract workload 32 times. Each iteration
creates a fresh engine, library, compute pipeline and generated buffers. The
workload verifies duplicate-ID rejection, missing lookups, zero-sized and
oversized-threadgroup dispatch rejection, preservation of the first resource
binding and a 256/256 generated GPU result. Its `INVALID INPUTS: PASS` marker
records those rejected admissions. The result report records
`resource_contract_iterations: 32` only when all required markers are present.

It also injects a foreign device identity for resource, pipeline, command queue
and command buffer admission. Each mismatch must be rejected before encoding.
An injected queue on the correct device that cannot create a command buffer
must make `begin` return nil. These checks produce `INJECTED DEPENDENCIES: PASS`.
These test doubles verify the engine's identity and no-command-buffer guards;
they do not emulate a second physical Metal GPU or force a Metal allocator
failure. The public API also declares resources, pipelines, command buffers and
binding blocks nullable. The contract treats each nil value as non-admission and
uses a weak reference to verify that every completed per-iteration engine is
released after its autorelease pool drains.

The runner also executes an ordering-contract workload 32 times. Each iteration
creates fresh generated buffers, queues and a shared event; it commits a
producer and consumer on one queue without waiting between them, then repeats
the handoff across two queues with a `MTLSharedEvent`. Both final consumers must
produce the exact 256-word result; the report accepts the workload only when it
records both ordering markers, `ITERATIONS: 32/32` and
`INTERMEDIATE CPU WAITS: 0`.

The ordering workload also exercises three deterministic recovery gates. The
before-encode gate submits no command buffer. The after-submission gate waits
the submitted producer to completion without submitting its consumer. The
before-validation gate completes a consumer but withholds its output from
validation and does not claim a native result. `FAILURE GATES: PASS` covers
these control-path injections only; it does not simulate allocator, driver or
cross-process failures.

Each invocation creates a separate directory under `builds/native-validation/`,
which is ignored by Git. It contains the executable, per-step logs and
`summary.json` with overall status, environment and step results. Schema version
2 separately records `source_provenance`, `compilation`, `synthetic_output`,
`synchronization` and `timing_seconds`; none of these fields represents
runtime integration, visual fidelity or FPS.
For a chosen location, supply a **new** directory:

```sh
python3 tools/validate_native.py --output-dir /tmp/native-validation-first-run
```

An existing output directory is refused to protect previous results. Relative
output paths are relative to the caller's current directory. Successful full
validation exits 0; failed prerequisites, changed/missing recorded sources,
compiler errors, missing GPU access, incomplete output and timeouts exit nonzero.
The report retains the failure reason and any completed steps. Python tests have
a 60-second timeout, compilation 120 seconds, and native execution 30 seconds.
A timeout is a failed run, not proof that already-submitted GPU work was cancelled.

If Metal device creation fails in a restricted environment, run from a normal
local Terminal with GPU access. Do not treat the Python-only tests as a GPU pass.
When intentionally changing a historical source snapshot, review and update its
manifest entry rather than bypassing verification. Logs and reports are local
and may contain local paths; review them before sharing.

This is bounded validation of the **public V31 engine**. It does not validate
second-physical-device behavior, allocator-failure recovery, cross-process
resource sharing, D3DMetal integration, the complete V41 candidate integration, real
game shaders, visual fidelity or gameplay performance.

## Automated public checks

The [Public validation tools workflow](../.github/workflows/public-validation.yml)
runs on pushes, pull requests and manual dispatch. It verifies the public source
manifest and runs the Python unit tests on Ubuntu with Python 3.9 (the documented
minimum) and 3.14, and macOS with Python 3.14. The tests use generated fixtures and
the standard library; no private files, credentials or runtime downloads are
required.

These checks cover the validation tools and recorded source hashes. They do not
execute Metal workloads or establish a live contract. Run the separate
`tools/validate_native.py` command above on an Apple Silicon Mac for GPU evidence.

## N4134 live diagnostic review

For the V41.3.5 field names in the [maintainer handoff](R1_HANDOFF.md),
now also present in the [published V41.3.4 patch](../patches/v4134-cumulative.patch),
use this separate diagnostic command:

```sh
python3 tools/check_n4134_diagnostics.py /path/to/one-session.log \
  --output /path/to/new-n4134-summary.json
```

It counts `OBSERVED`, `VIEW`, `CONSTANT` and `REFUSED` records, lists distinct
observed/refused job IDs, and flags contradictory records, unstable descriptors,
same-shadow overlap, and `original_path=false`. It identifies observations
missing one of the three detail record families; this does not establish that
all required slots or constants are present. Refusal-only jobs do not require
observation details. Repeated identical records increase record counts but do
not increase the distinct-job lists.

Exit 0 means the supplied diagnostic record shapes are consistent, contain at
least one N4134 record, and have no explicit `original_path=false` record. Exit 1
means empty, malformed, conflicting or mixed-version marker evidence, or an
explicit original-path violation. Exit 2 means invalid arguments or unreadable
input/output. A successful diagnostic review always has `admitted_jobs: []`,
`ready_for_contract_review: false`, `candidate_launch_verified: false`, and
`native_replacement_verified: false`. An observation is not an accepted contract.

Only positive unsigned 64-bit decimal job IDs and the documented lowercase
`true`/`false` flags are interpreted. Other field values are bounded nonempty
text retained opaquely for comparison, never emitted in the summary. Spaces and
embedded equals signs are allowed; a whitespace-delimited `key=` starts the next
field. Quoting/escaping semantics still need confirmation from the hook. Their
encodings, units and bounds still need confirmation from actual samples/source.
Slot keys are compared literally; the command does not infer a slot index from
a byte offset. It does not interpret `slots` or `cbv`, validate view/constant
bounds, or authenticate the shader target. Descriptor generation is not an
allocation lifetime, and the same-shadow overlap flag says nothing about
aliases between different shadows or Metal identity.

The command accepts one UTF-8 file; the operator must ensure it comes from one
session. Unknown fields or marker kinds (including a future acceptance or
reason-coded refusal record) fail review until their schema is confirmed.
Output is created exclusively, preserving existing files and symlink targets.
Input contents, allocation tokens and paths are not copied into the summary.
The tests use generated fixtures; they are not a reproduction of the maintainer's
live log. N4134 output is not an input to the older N412 preflight/bundle tools;
their fixture checker rejects N4134 records so a mixed log cannot silently hide
a runtime refusal alongside an admissible N412 fixture.

## Public Python tooling — N412 fixtures and synthetic validation

```sh
python3 -m unittest discover -s tests -v
python3 tools/check_live_markers.py /path/to/one/session/logs/*.log
python3 tools/check_live_contract.py /path/to/one/session/v412-markers.log
python3 tools/capture_r1_provenance.py --source-revision REVISION --patch /path/to/candidate.patch --candidate /path/to/candidate.exe --launcher /path/to/reference-launcher.exe --output /path/to/r1-provenance.json
python3 tools/verify_r1_provenance.py --manifest /path/to/r1-provenance.json --source-revision REVISION --patch /path/to/candidate.patch --candidate /path/to/candidate.exe --launcher /path/to/reference-launcher.exe
python3 tools/r1_preflight.py --manifest /path/to/r1-provenance.json --source-revision REVISION --patch /path/to/candidate.patch --candidate /path/to/candidate.exe --launcher /path/to/reference-launcher.exe --marker-log /path/to/one-session-v412-markers.log --output /path/to/r1-preflight.json
python3 tools/check_r1_preflight_report.py /path/to/r1-preflight.json
python3 tools/check_validation_report.py /path/to/one/summary.json
```

The Python tests use synthetic marker fixtures and runner failure checks only; they do not execute Metal. The marker tool processes local logs without uploading them. It checks historical execution and output markers; it does not validate V41.2 typed-buffer binding or establish FPS gains.
`check_live_contract.py` checks a proposed sanitized format for bounded R1
evidence. The examples below are generated fixtures; compatibility with the
unpublished V41.2 hook must be confirmed from its source and actual output.
It accepts only these records (a timestamp prefix is allowed):

```text
N412 TARGET job=7 shader=8f3c9a12 descriptor=UAV resource=allocation-7
N412 SLOT job=7 slot=2 format=R32_UINT elements=256 offset=0 range=1024 backing=4096 generation=3
N412 CBV job=7 offset=0 size=256
```

It requires one target, at least one slot and one CBV record per job. Repeated
records must agree, each slot interval must fit its recorded backing allocation,
and the record has no field for raw pointers or payload data. Numeric fields
use 1–20 ASCII decimal digits within the unsigned 64-bit range; CBV offset plus
size must also fit that range. These are evidence-format limits, not a verified
runtime ABI. Truncated and unknown N412 records count as malformed evidence.
A passing result
only admits the local marker evidence for R1 review; it does not prove the
candidate loaded, imported a Metal resource, or replaced an original dispatch.
`capture_r1_provenance.py` writes a new local manifest and refuses to overwrite
one, including a destination created concurrently or a dangling symlink. The
manifest records the declared source revision plus only artifact
filenames, sizes and SHA-256 digests; it contains neither absolute paths nor
artifact contents. Capture it before launching the candidate, then retain it
with the local marker evidence for R1 review.
`verify_r1_provenance.py` compares a candidate's supplied revision and three
artifacts with that manifest before launch. It reports only whether the source
revision, patch, candidate or reference launcher mismatched; it does not reveal
their paths or establish runtime integration.
`r1_preflight.py` combines the provenance check and bounded marker check. It
accepts exactly one log file. The operator must supply a sanitized log from one
launch session; the tool cannot detect sessions concatenated into one file.
A passing result only makes the local evidence ready for R1 contract review; it
does not prove the candidate executable, bridge or service was loaded, and it
does not claim native replacement. With `--output`, it writes the sanitized
summary only to a new file, created exclusively so an existing or concurrently
created report or symlink is preserved. The
summary identifies schema version 1 and its contract-review-only scope.
`check_r1_preflight_report.py` verifies that saved report remains complete,
internally consistent and limited to R1 contract-review evidence. It rejects
any statement that candidate launch or native replacement was verified.
It also rejects unexpected fields, wrong JSON types, and job identifiers that
are not sorted, unique positive unsigned 64-bit integers.
`check_validation_report.py` accepts only a complete schema-v2 public synthetic report;
it rejects incomplete compilation, output or synchronization evidence and any
scope other than the documented non-gameplay validation scope. All five compiled
source/header files need SHA-256 digests, all eight steps must have successful
exit status and matching finite, nonnegative timings, and Metal API validation
must be enabled. Regenerate older local reports that lack the two contract-source
digests; the checker does not manufacture missing evidence.
For later runtime work, use the [matched free-roam benchmark template](BENCHMARK_TEMPLATE.md)
to record comparable runs without turning synthetic timing into an FPS claim.

## Verify the R1 evidence bundle

After the capture, preflight and saved-report commands above, review the same
artifacts with one command. Replace `REVISION` and the example paths with the
inputs used for that preflight. Keep the inputs unchanged during the check.

```sh
python3 tools/verify_r1_evidence_bundle.py \
  --manifest /path/to/r1-provenance.json \
  --source-revision REVISION \
  --patch /path/to/candidate.patch \
  --candidate /path/to/candidate.exe \
  --launcher /path/to/reference-launcher.exe \
  --marker-log /path/to/one-session-v412-markers.log \
  --report /path/to/r1-preflight.json \
  --output /path/to/r1-bundle-review.json
```

The verifier hashes the supplied artifacts again, rebuilds the preflight
summary, and checks it against the saved report. It reads artifacts only for
integrity checks and never executes them. The JSON result includes schema 1,
a review-only scope, `valid`, fixed issue categories, and SHA-256 digests of the
manifest, log and preflight-report bytes used in this check. It includes no file
paths or marker contents. Invalid or unreadable inputs fail with nonzero status;
duplicate JSON keys, non-finite numbers and invalid UTF-8 also fail. An optional
output file is created exclusively, preserving existing files and symlink
targets even if another reviewer creates the destination concurrently.

This verifies current artifact integrity and agreement of the aggregate
summary. It does not authenticate the log, validate the actual source checkout,
or establish which candidate produced it. Different valid metadata for the
same job IDs can produce the same summary; the log digest records that
difference for comparison with a previously retained review. Keep those earlier
digests separately. Passing review does not complete R1 or establish launch,
resource import, native replacement, visual correctness or performance.

The fixture tests exercise the complete command sequence without runtime
materials:

```sh
python3 -m unittest tests.test_verify_r1_evidence_bundle \
  tests.test_check_live_contract tests.test_check_r1_preflight_report \
  tests.test_verify_r1_provenance -v
```

## Historical V41 local integration order

1. Preserve Graphics V5 and V38.4.1 recovery candidate; record exact hashes and settings.
2. Use the versioned V41.2 candidate and verify the actual executable, bridge and service loaded. Do not overwrite the working executable.
3. Collect only bounded N412 TARGET, N412 SLOT and N412 CBV records during free roam. Keep payloads and raw logs local.
4. Confirm actual format, byte interval, backing allocation and ownership after descriptor mirroring. The current diagnostic hook does not prove resource sharing.
5. Establish a supported native import and explicit GPU completion before comparing output with the original. Do not suppress an original dispatch on unverified inputs.
6. Measure repeated matched gameplay runs before claiming FPS improvement. Use [validation rules](VALIDATION.md).

## Export checklist

Export only authorized source, reviewed patches and sanitized aggregate reports. Exclude game data, extracted shader binaries, proprietary runtimes, keys, credentials, raw logs, captures and save files. Preserve third-party notices and update the source manifest from actual exported files. Never represent reconstructed code as an original compiled revision.

## Italiano

La repository non è un installer. Usare il candidato locale V41.2 mantenendo V38.4.1 come ripristino. Verificare i marker N412 e il contratto reale dei buffer prima di sostituire qualsiasi dispatch. I test Python verificano i log e il runner; il comando di validazione nativa verifica solo il workload sintetico V31, non il gameplay. Consultare [la struttura del progetto](PROJECT_STRUCTURE.md) per la continuità del lavoro.
