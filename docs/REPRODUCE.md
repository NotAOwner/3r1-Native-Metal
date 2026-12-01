# Reproduction and development guide

This repository is a research snapshot, not a standalone installer. A fresh clone cannot reproduce the latest local candidate without reviewed patches and independently obtained compatible dependencies.

## Requirements

Apple Silicon Mac, Metal-capable macOS, Xcode command-line tools and, for integration, a compatible VIctory/Wine environment with Rust Windows GNU toolchain. Reference machine: M1 Max, 32 GB UMA. Use legally obtained inputs. Keep the workspace on the internal SSD, outside cloud synchronization.

## Public tooling

```sh
python3 -m unittest discover -s tests -v
python3 tools/check_live_markers.py /path/to/one/session/logs/*.log
```

The existing tests use synthetic marker fixtures only. The marker tool processes local logs without uploading them. It checks historical execution and output markers; it does not validate V41.2 typed-buffer binding or establish FPS gains.

## Current local integration order

1. Preserve Graphics V5 and V38.4.1 recovery candidate; record exact hashes and settings.
2. Use the versioned V41.2 candidate and verify the actual executable, bridge and service loaded. Do not overwrite the working executable.
3. Collect only bounded N412 TARGET, N412 SLOT and N412 CBV records during free roam. Keep payloads and raw logs local.
4. Confirm actual format, byte interval, backing allocation and ownership after descriptor mirroring. The current diagnostic hook does not prove resource sharing.
5. Establish a supported native import and explicit GPU completion before comparing output with the original. Do not suppress an original dispatch on unverified inputs.
6. Measure repeated matched gameplay runs before claiming FPS improvement. Use [validation rules](VALIDATION.md).

## Export checklist

Export only authorized source, reviewed patches and sanitized aggregate reports. Exclude game data, extracted shader binaries, proprietary runtimes, keys, credentials, raw logs, captures and save files. Preserve third-party notices and update the source manifest from actual exported files. Never represent reconstructed code as an original compiled revision.

## Italiano

La repository non è un installer. Usare il candidato locale V41.2 mantenendo V38.4.1 come ripristino. Verificare i marker N412 e il contratto reale dei buffer prima di sostituire qualsiasi dispatch. I test pubblici riguardano gli strumenti di analisi dei log, non il gameplay. Consultare [la struttura del progetto](PROJECT_STRUCTURE.md) per la continuità del lavoro.
