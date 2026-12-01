# Engineering roadmap

Checkpoints describe evidence, not percentage of completion. All targets require real gameplay measurements.

## Established foundation (bounded local evidence)

- [x] V31–V35: ARM64 execution, resource interoperability, Wine bridge, replay comparisons.
- [x] V36.5.3: independent live consumer shadow comparison, eight exact outputs.
- [x] V36.7–V36.9: selected dispatch replacement, ordered writeback and persistent service.
- [x] V37: multi-pipeline native service compiled; V37.5 bounded paired execution reported.
- [x] V38.1: native runtime switch and bounded completions; no causal performance gain.
- [x] V39.2–V39.7.3: shader recovery and assembler positive control; two conversions still refused.
- [x] V41: typed-buffer view library compiled.
- [x] V41.2: buffer-contract hook compiled in isolated candidate.

## V41.3 — Live contract

- [ ] Confirm target shader, live descriptors and CBV layout on the actual candidate.
- [ ] Resolve exact backing allocation, view range, generation and aliasing.
- [ ] Validate ARM64 import and synchronization; preserve original dispatch until independent output comparison passes.

## V42–V45 — Proposed milestones

- [ ] V42: dependency-safe reuse, remove redundant copies and CPU waits where proven safe.
- [ ] V43: group eligible native dispatches only with verified dependency and lifetime contracts.
- [ ] V44: address descriptor churn, resource residency, shader refusals and graphics compatibility without degrading quality.
- [ ] V45: repeated matched free-roam runs; report stability, frame-time distribution, memory pressure and visual fidelity.
- [ ] Review, sanitize and synchronize exact local source/patch revisions; reproducible build instructions.
- [ ] Resolve remaining conversion failures without unverified precision changes.
- [ ] Investigate earlier pair-06 capture discrepancy if relevant to current execution.

Full gpucapture is not a prerequisite and is not scheduled for repetition. Use targeted instrumentation where it directly supports the next gate.

## Acceptance targets

- [ ] 15 real FPS (66.67 ms/frame).
- [ ] 30 real FPS (33.33 ms/frame).
- [ ] 60 real FPS (16.67 ms/frame), aspirational.

Version numbers are proposed engineering steps, not dates or guarantees. See [validation](VALIDATION.md) for measurement rules.
