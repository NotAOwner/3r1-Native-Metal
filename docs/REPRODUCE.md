# Reproduction and local development

This repository is a research snapshot, not a standalone installer. It does not contain a game build, extracted shader binaries, proprietary runtime binaries or all current local source patches. A fresh clone alone cannot reproduce V37.

## Local requirements

Apple Silicon Mac, Metal-capable macOS and Xcode command-line tools; an independently obtained compatible VIctory/Wine environment, Rust Windows GNU toolchain and required dependencies. Use only legally obtained inputs. The tested reference is M1 Max with 32 GB unified memory. No claim is made about other machines.

## Local integration order

1. Preserve the original Graphics V5 runtime and hashes, previous launchers and candidate binaries. Keep the workspace local.
2. Use the verified V36.9 local candidate as recovery point. V37 adds compiled native components; V37.1 is the proposed Rust binding integration.
3. Keep source patches and candidate manifests in separate versioned directories. Verify original source restoration after any temporary build integration.
4. Verify the actual process loads the intended candidate, bridge and service. Validate output before suppressing an original dispatch.
5. Collect bounded marker evidence from gameplay, runtime, service and service-error logs. Report both successful and failed jobs.

## Local evidence tool

From a clone of this repository, run:

```sh
python3 tools/check_live_markers.py /path/to/session/logs/*.log
python3 -m unittest discover -s tests -v
```

The script deduplicates identical job markers across logs, reports consumer completion and shared fences, and checks producer output markers when present. The tests use synthetic fixtures only. Marker evidence alone cannot prove visual fidelity, correct GPU ownership or performance. Use one session per invocation. No raw logs are uploaded by this script.

## Export checklist

The exact newer local sources must be reviewed before synchronization. Export only redistributable source and sanitized reports. Exclude game executables/assets, extracted shader binaries, proprietary runtimes, keys, tokens, private paths, captures, raw logs and save files. Preserve third-party license notices and attribution. Update the source manifest from the files actually exported. Do not represent reconstructed code as the original compiled revision.

## Italiano

La repository non è un installer. Conservare localmente il runtime di riferimento e i candidati, usare input ottenuti legalmente e verificare i marker della sessione prima di sostituire un dispatch. Il verificatore legge i log locali senza inviarli in rete; i test automatici sono sintetici e non dimostrano gli FPS reali.
