# Development Continuity Checkpoint

Date: 2026-11-30
Current milestone: V36.5, pending validation.

Reference hardware: Apple M1 Max, 32 GB UMA.

The reference runtime already reaches free roam.
Do not restart development from title boot.

Validated:

- V31 persistent native Metal engine.
- V32 and V33 selected shader execution.
- V34.8 bidirectional resource interoperability.
- V34.9.3 asynchronous queue wait.
- V35 six jobs and 24/24 exact textures.
- V36.3 twelve accepted live routing jobs.
- V36.4 four live resource sets identified.

Next: inspect V36.5 logs and validate live shadow
execution against the original D3DMetal output.

Only after correctness is established should the
original dispatch be replaced.

Do not claim a verified FPS gain yet.
Preserve previous working checkpoints.
