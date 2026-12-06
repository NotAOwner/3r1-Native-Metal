# Contributing

Contributions are welcome in native Metal resource management, shader compatibility, synchronization and reproducible profiling.

A useful issue includes the checkpoint, hardware and OS version, relevant settings, a concise reproduction, sanitized markers, expected vs observed result and whether a regression also occurs on the known baseline. Distinguish compile success from live execution, output equality, writeback completion and measured gameplay gains.

Never attach proprietary game data, extracted shader binaries, copyrighted assets, keys, tokens, save files, private paths or raw memory captures. Submit only material you are authorized to distribute; retain applicable license and attribution notices.

Keep experimental changes isolated, preserve the reference runtime, and avoid suppressing unverified dispatches. Explain fallback behavior and GPU lifetime assumptions. For performance changes, include comparable frame-time measurements and report regressions as well as improvements.

For current development, build and test the V48.0 source in [engine/](engine/) using the [tutorial](docs/TUTORIAL_V48.md). Submit focused changes to the engine and report the exact revision and test results. Preserve upstream GPL-3.0 attribution and the fixture allowlist. Later local changes require source review and synchronization; this repository is not a playable release.

## Review checklist

- Use a focused branch and describe the component, failure mode, ownership and fallback behavior.
- For performance claims, include matched gameplay runs and full frame-time context; no percentage or kernel-only speedup as proof of FPS.
- For resource changes, document format, offsets, aliasing, generation, synchronization and lifetime.
- For documentation changes, mark evidence as proposed, compiled, bounded live validation or controlled gameplay benchmark.
- Keep exact source provenance and never upload the complete local Project Master. See [structure](docs/PROJECT_STRUCTURE.md).
