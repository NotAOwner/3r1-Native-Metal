# Resource Contract Validation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add deterministic public tests for resource registration, rejection, reuse and repeated GPU execution.

**Architecture:** A generated Objective-C program will exercise `N31Engine` with no game inputs. The existing Python runner will build it separately, preserve its log, reject incomplete evidence and record only accepted results.

**Tech Stack:** Objective-C ARC, Metal, Foundation, Python 3 standard library and Xcode command-line tools.

---

### Task 1: Validate native resource admission

**Files:**
- Create: `native/native-execution-v31-20261130-120218/src/resource-contract.m`
- Modify: `tools/validate_native.py`
- Modify: `tests/test_validate_native.py`
- Modify: `reports/source-manifest.json`

- [x] **Step 1: Write the failing parser test**

Add this test:

```python
def test_resource_contract_requires_all_markers(self):
    with self.assertRaises(runner.ValidationError):
        runner.check_resource_contract_output("RESOURCE CONTRACT: PASS\\n")
```

- [x] **Step 2: Run test to verify it fails**

Run `python3 -B -m unittest tests.test_validate_native.ValidationTests.test_resource_contract_requires_all_markers -v`.

Expected: failure because `check_resource_contract_output` does not exist.

- [x] **Step 3: Create the generated-resource program**

Instantiate `N31Engine`, create a shared input buffer and shared output buffer, and check the engine contract:

```objective-c
CHECK([engine registerResource:input identifier:10]);
CHECK(![engine registerResource:input identifier:10]);
CHECK([engine resource:999] == nil);
CHECK(![engine encode:command pipeline:999
                    groups:MTLSizeMake(1, 1, 1)
                   threads:MTLSizeMake(1, 1, 1)
                      bind:^(id<MTLComputeCommandEncoder> encoder) {}]);
```

Use a generated compute kernel, one command buffer and a final completion wait. Return nonzero when any check fails. Print the exact markers `RESOURCE ADMISSION: PASS`, `BYTE-EXACT WORDS: 256/256` and `RESOURCE CONTRACT: PASS` only after their corresponding checks succeed.

- [x] **Step 4: Implement the smallest parser and runner step**

Add this function to `tools/validate_native.py`:

```python
def check_resource_contract_output(output):
    required = {"RESOURCE ADMISSION: PASS", "RESOURCE CONTRACT: PASS",
                "BYTE-EXACT WORDS: 256/256"}
    if not required <= set(output.splitlines()):
        raise ValidationError("Resource contract output lacks required markers")
```

Build `resource-contract.m` with `NativeEngine.m` using the existing ARM64 compiler arguments. Run it as `resource-contract`, parse its output and mark the step failed if parsing fails. Add the new source to `reports/source-manifest.json` with its exact byte count and SHA-256 digest before running the complete validator; do not weaken the manifest check.

- [x] **Step 5: Run test to verify it passes and commit**

Run `python3 -B -m unittest tests.test_validate_native.ValidationTests.test_resource_contract_requires_all_markers -v` and expect PASS. Then run:

```sh
git add native/native-execution-v31-20261130-120218/src/resource-contract.m tools/validate_native.py tests/test_validate_native.py reports/source-manifest.json
git commit -m "Add native resource contract validation"
```

### Task 2: Stress fresh resource lifetimes

**Files:**
- Modify: `native/native-execution-v31-20261130-120218/src/resource-contract.m`
- Modify: `tools/validate_native.py`
- Modify: `tests/test_validate_native.py`

- [x] **Step 1: Write the failing iteration test**

Add this test:

```python
def test_resource_contract_requires_all_iterations(self):
    output = "RESOURCE ADMISSION: PASS\\nRESOURCE CONTRACT: PASS\\nBYTE-EXACT WORDS: 256/256\\nITERATIONS: 31/32\\n"
    with self.assertRaises(runner.ValidationError):
        runner.check_resource_contract_output(output)
```

- [x] **Step 2: Run test to verify it fails**

Run `python3 -B -m unittest tests.test_validate_native.ValidationTests.test_resource_contract_requires_all_iterations -v`.

Expected: failure because iteration markers are not yet checked.

- [x] **Step 3: Implement exactly 32 isolated iterations**

For each iteration create a fresh engine, library, pipeline and two buffers. Run the generated kernel, perform only final validation, and increment a count only after all 256 words match. Do not retain resources outside the loop or use manual reference counting under ARC. Print `ITERATIONS: 32/32` only if every iteration succeeds.

- [x] **Step 4: Require the marker and save the accepted count**

Require `ITERATIONS: 32/32` in `check_resource_contract_output`. After successful parsing, add `resource_contract_iterations: 32` to `summary.json`; do not add a performance or gameplay value.

- [x] **Step 5: Run test to verify it passes and commit**

Run `python3 -B -m unittest tests.test_validate_native.ValidationTests.test_resource_contract_requires_all_iterations -v` and expect PASS. Then run:

```sh
git add native/native-execution-v31-20261130-120218/src/resource-contract.m tools/validate_native.py tests/test_validate_native.py reports/source-manifest.json
git commit -m "Stress isolated Metal resource reuse"
```

### Task 3: Publish the bounded evidence

**Files:**
- Modify: `docs/REPRODUCE.md`
- Modify: `docs/ROADMAP.md`
- Test: `tests/test_validate_native.py`

- [x] **Step 1: Write a failing report test**

After a successful synthetic runner invocation, assert:

```python
self.assertEqual(report["resource_contract_iterations"], 32)
```

- [x] **Step 2: Run test to verify it fails**

Run `python3 -B -m unittest tests.test_validate_native.ValidationTests.test_resource_contract_report -v`.

Expected: failure because the report does not yet contain the field.

- [x] **Step 3: Document scope and run the complete suite**

Document that this test covers generated resources on one local Metal device only. State that it does not establish D3DMetal resource import, cross-process synchronization or game FPS. Run `python3 tools/validate_native.py` and require exit 0, all Python tests passing, `resource-contract.log` containing every required marker, and `summary.json` containing `status: "passed"` and `resource_contract_iterations: 32`. Mark P1 as in progress until separate device-mismatch and allocation-failure work has passed.

- [x] **Step 4: Commit the evidence documentation**

```sh
git add docs/REPRODUCE.md docs/ROADMAP.md tools/validate_native.py tests/test_validate_native.py native/native-execution-v31-20261130-120218/src/resource-contract.m reports/source-manifest.json
git commit -m "Document public resource validation evidence"
```
