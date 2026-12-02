#!/usr/bin/env python3
"""Build and validate the public V31 Metal engine with synthetic inputs only."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
SOURCE = Path("native/native-execution-v31-20261130-120218/src")


class ValidationError(Exception):
    """An incomplete or failed validation must never be reported as passing."""


def verify_manifest(root):
    try:
        entries = json.loads((root / "reports/source-manifest.json").read_text())
        if not isinstance(entries, list) or not entries:
            raise ValueError("manifest must be a nonempty list")
        seen = set()
        for entry in entries:
            name = entry["path"]
            path = (root / name).resolve()
            path.relative_to(root.resolve())
            if name in seen:
                raise ValueError("duplicate source: " + name)
            seen.add(name)
            data = path.read_bytes()
            if (len(data) != entry["bytes"] or
                    hashlib.sha256(data).hexdigest() != entry["sha256"]):
                raise ValueError("source does not match manifest: " + name)
        return len(entries)
    except (OSError, ValueError, KeyError, TypeError) as error:
        raise ValidationError("Source manifest verification failed: " + str(error)) from error


def run_step(name, command, root, output_dir, steps, timeout, env=None):
    print("Running " + name + "...", flush=True)
    started = time.monotonic()
    record = {"name": name, "status": "failed", "log": name + ".log",
              "returncode": None, "command": command}
    steps.append(record)
    output = ""
    failure = None
    try:
        completed = subprocess.run(command, cwd=root, stdout=subprocess.PIPE,
                                   stderr=subprocess.STDOUT, text=True,
                                   errors="replace", timeout=timeout, env=env)
        output = completed.stdout
        record["returncode"] = completed.returncode
        if completed.returncode:
            failure = name + " exited with status " + str(completed.returncode)
        else:
            record["status"] = "passed"
    except subprocess.TimeoutExpired as error:
        partial = error.stdout or b""
        output = partial.decode("utf-8", errors="replace") if isinstance(partial, bytes) else partial
        failure = name + " timed out after " + str(timeout) + " seconds"
    except OSError as error:
        failure = name + " could not start: " + str(error)
    record["seconds"] = round(time.monotonic() - started, 3)
    if failure:
        record["error"] = failure
        output += "\nERROR: " + failure + "\n"
    (output_dir / record["log"]).write_text(output, encoding="utf-8")
    print(output, end="" if output.endswith("\n") else "\n", flush=True)
    if failure:
        raise ValidationError(failure)
    return output


def check_native_output(output):
    lines = set(output.splitlines())
    if not {"BYTE-EXACT WORDS: 256/256", "PERSISTENT EXECUTION: PASS"} <= lines:
        raise ValidationError("Native output lacks the expected exact comparison and completion markers")


def check_resource_contract_output(output):
    required = {"RESOURCE ADMISSION: PASS", "RESOURCE CONTRACT: PASS",
                "INVALID INPUTS: PASS", "BYTE-EXACT WORDS: 256/256",
                "ITERATIONS: 32/32", "INJECTED DEPENDENCIES: PASS",
                "ENGINE RELEASE: PASS"}
    if not required <= set(output.splitlines()):
        raise ValidationError("Resource contract output lacks required markers")


def accept_resource_contract(report, output):
    check_resource_contract_output(output)
    report["resource_contract"] = "passed"
    report["resource_contract_iterations"] = 32


def check_ordering_contract_output(output):
    required = {"SAME-QUEUE ORDERING: PASS", "SHARED-EVENT HANDOFF: PASS",
                "INTERMEDIATE CPU WAITS: 0", "BYTE-EXACT WORDS: 256/256",
                "ITERATIONS: 32/32", "FAILURE GATES: PASS",
                "ORDERING CONTRACT: PASS"}
    if not required <= set(output.splitlines()):
        raise ValidationError("Ordering contract output lacks required markers")


def accept_ordering_contract(report, output):
    check_ordering_contract_output(output)
    report["ordering_contract"] = "passed"


def add_evidence_sections(report):
    steps = {step["name"]: step for step in report["steps"]}
    report["schema_version"] = 2
    report["source_provenance"] = {
        "manifest_entries": report.get("verified_manifest_entries"),
        "source_sha256": report.get("source_sha256", {}),
    }
    report["compilation"] = {
        "v31": steps.get("build", {}).get("status", "not-run"),
        "resource_contract": steps.get("resource-contract-build", {}).get("status", "not-run"),
        "ordering_contract": steps.get("ordering-contract-build", {}).get("status", "not-run"),
    }
    report["synthetic_output"] = {
        "v31_exact_words": report.get("exact_words"),
        "resource_contract": report.get("resource_contract", "not-run"),
        "resource_contract_iterations": report.get("resource_contract_iterations"),
    }
    report["synchronization"] = {
        "ordering_contract": report.get("ordering_contract", "not-run"),
        "intermediate_cpu_waits": 0 if report.get("ordering_contract") == "passed" else None,
    }
    report["timing_seconds"] = {
        step["name"]: step["seconds"] for step in report["steps"] if "seconds" in step
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path,
                        help="new directory for logs, executable and summary.json (must not exist)")
    args = parser.parse_args(argv)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    output_dir = (args.output_dir or ROOT / "builds/native-validation" /
                  (stamp + "-" + uuid.uuid4().hex[:8])).resolve()
    try:
        output_dir.mkdir(parents=True, exist_ok=False)
    except OSError as error:
        print("Cannot create a fresh output directory: " + str(error), file=sys.stderr)
        return 1
    report = {"schema_version": 2, "status": "failed", "started_utc": stamp,
              "scope": "public V31 synthetic Metal validation; no game integration or FPS claim",
              "environment": {"system": platform.system(), "architecture": platform.machine(),
                              "macos": platform.mac_ver()[0], "python": platform.python_version()},
              "steps": []}
    try:
        if sys.platform != "darwin" or platform.machine() != "arm64":
            raise ValidationError("Requires an Apple Silicon Mac and an ARM64 Python interpreter")
        if not shutil.which("xcrun"):
            raise ValidationError("Xcode command-line tools are required (xcrun was not found)")
        report["verified_manifest_entries"] = verify_manifest(ROOT)
        report["source_sha256"] = {
            name: hashlib.sha256((ROOT / SOURCE / name).read_bytes()).hexdigest()
            for name in ("NativeEngine.m", "NativeEngine.h", "validate.m",
                         "resource-contract.m", "ordering-contract.m")
        }
        run_step("python-tests", [sys.executable, "-B", "-m", "unittest", "discover",
                                 "-s", "tests", "-v"], ROOT, output_dir, report["steps"], 60)
        run_step("toolchain", ["xcrun", "clang", "--version"], ROOT, output_dir, report["steps"], 30)
        binary = output_dir / "validate-v31"
        run_step("build", ["xcrun", "clang", "-arch", "arm64", "-fobjc-arc", "-Wall", "-Wextra",
                           "-framework", "Foundation", "-framework", "Metal",
                           str(SOURCE / "NativeEngine.m"), str(SOURCE / "validate.m"),
                           "-o", str(binary)], ROOT, output_dir, report["steps"], 120)
        native_output = run_step("metal", [str(binary)], ROOT, output_dir, report["steps"], 30,
                                 env={**os.environ, "MTL_DEBUG_LAYER": "1"})
        try:
            check_native_output(native_output)
        except ValidationError as error:
            report["steps"][-1].update(status="failed", error=str(error))
            raise
        report["metal_api_validation"] = True
        report["exact_words"] = {"matched": 256, "total": 256}
        contract_binary = output_dir / "resource-contract"
        run_step("resource-contract-build", ["xcrun", "clang", "-arch", "arm64", "-fobjc-arc",
                                              "-Wall", "-Wextra", "-framework", "Foundation",
                                              "-framework", "Metal", str(SOURCE / "NativeEngine.m"),
                                              str(SOURCE / "resource-contract.m"), "-o",
                                              str(contract_binary)], ROOT, output_dir, report["steps"], 120)
        contract_output = run_step("resource-contract", [str(contract_binary)], ROOT, output_dir,
                                   report["steps"], 30, env={**os.environ, "MTL_DEBUG_LAYER": "1"})
        try:
            accept_resource_contract(report, contract_output)
        except ValidationError as error:
            report["steps"][-1].update(status="failed", error=str(error))
            raise
        ordering_binary = output_dir / "ordering-contract"
        run_step("ordering-contract-build", ["xcrun", "clang", "-arch", "arm64", "-fobjc-arc",
                                              "-Wall", "-Wextra", "-framework", "Foundation",
                                              "-framework", "Metal", str(SOURCE / "ordering-contract.m"),
                                              "-o", str(ordering_binary)], ROOT, output_dir,
                 report["steps"], 120)
        ordering_output = run_step("ordering-contract", [str(ordering_binary)], ROOT, output_dir,
                                   report["steps"], 30,
                                   env={**os.environ, "MTL_DEBUG_LAYER": "1"})
        try:
            accept_ordering_contract(report, ordering_output)
        except ValidationError as error:
            report["steps"][-1].update(status="failed", error=str(error))
            raise
        report["status"] = "passed"
    except (ValidationError, OSError) as error:
        report["error"] = str(error)
        print("VALIDATION FAILED: " + str(error), file=sys.stderr)
    except KeyboardInterrupt:
        report["error"] = "Interrupted; validation is incomplete"
        print(report["error"], file=sys.stderr)
    finally:
        add_evidence_sections(report)
        (output_dir / "summary.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        print("Results: " + str(output_dir), flush=True)
    if report["status"] == "passed":
        print("PASS: public V31 synthetic Metal validation (256/256 exact words).")
        return 0
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
