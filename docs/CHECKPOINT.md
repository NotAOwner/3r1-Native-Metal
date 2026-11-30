# Development continuity checkpoint

Date: 2026-11-30

Reference hardware: Apple M1 Max, 32 GB UMA. Reference runtime: Graphics V5; free roam already reached. Keep work on the internal SSD, outside cloud-synced folders. Preserve the original executable, launchers and prior candidates.

## Latest state

- Last bounded live validation: V36.9 (4/4 consumer replacements; persistent XPC and buffers).
- Last compiled native components: V37 (ARM64 service, x86-64 Unix bridge).
- Current proposed Rust integration: V37.1 (producer shadow plus existing consumer replacement). No build/live result supplied yet.
- Producer shader library was recovered from V20 locally. Do not publish it.
- No per-command GPU timings were found in the V37 expansion report. No samples meeting the report's zero-pending-pipeline filter were found.
- No verified FPS gain; no stable 15/30/60 FPS result.

## Next action

Compile and validate the V37.1 integration. Require the exact 112-byte live constant buffer, valid RG32Float staging, two original-output comparisons and a positive producer live result. The original producer remains authoritative until this comparison passes. Retain the previously validated consumer route.

Do not rerun V31–V36 probes unless a concrete regression requires it. Do not restart from title boot. Do not increase the native job cap indiscriminately or claim performance based on shader-only timing. If V37.1 fails, preserve V36.9 and diagnose the specific failed contract.

## Public source status

The repository contains historical source snapshots, not the exact latest local source/patch set. Synchronize the local V36.5.3–V37 sources only after checking licenses, removing local identifiers and excluding game-derived binaries, raw captures, logs and data. Do not treat documentation updates as a runnable release.
