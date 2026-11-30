# 3r1 Native Metal

Experimental ARM64-native Metal graphics backend for
Apple Silicon, developed alongside VIctory.

## Project objective

Progressively replace the D3D12/D3DMetal graphics
translation path with native Metal resource management,
shader execution and GPU submission.

Reference hardware: Apple M1 Max, 32 GB unified memory.

## Current status - November 30, 2026

**V36.5 - Live Native GPU Shadow: implementation pending validation.**

Verified milestones:

- Persistent ARM64 Metal execution engine.
- 374 compute pipeline creations.
- Native execution of selected real game shaders.
- Cross-architecture Metal resource interoperability.
- Bidirectional D3D12/IOSurface interoperability.
- Nonblocking D3D12 queue wait in an isolated probe.
- V35: 6/6 native shader jobs, 24/24 exact textures.
- V36.3: 12/12 accepted live runtime routing jobs.
- V36.4: four distinct live resource sets identified.

The experimental runtime has reached 3D rendering.
Free roam was already achieved with the reference runtime.

Native replacement of live game dispatches has not yet
been validated. No FPS improvement is claimed.

## Architecture

Current:
VIctory -> Wine/Rosetta -> D3D12 -> D3DMetal -> Metal

Target graphics architecture:
VIctory -> Native graphics interface -> ARM64 Metal

Removing Wine and Rosetta from the entire runtime is
outside the scope of the current graphics milestone.

## Performance targets

10, 20, 30 and ultimately 60 real FPS, subject to
hardware capabilities and implementation feasibility.

These are engineering targets, not achieved benchmarks.

## Repository structure

- native/: experimental native source checkpoints.
- docs/: architecture, roadmap and project continuity.
- reports/: source manifest and technical validation.
- upstream-notices/: available upstream license notices.

This is a development snapshot, not a standalone
playable release or complete build distribution.

No game files, extracted shader binaries, proprietary
runtime binaries or copyrighted game assets are supplied.

Third-party code remains subject to its respective
license. Distribution and license compatibility must
be reviewed before packaging a release.

---

## Italiano

3r1 Native Metal e un progetto sperimentale dedicato
allo sviluppo di un backend grafico Metal nativo ARM64
per Apple Silicon.

L'obiettivo e sostituire progressivamente il percorso
grafico D3D12/D3DMetal mantenendo compatibilita,
stabilita e qualita visiva.

Abbiamo validato il motore ARM64 persistente,
l'interoperabilita delle risorse IOSurface, l'esecuzione
di shader reali e il collegamento live con VIctory.

La V35 ha raggiunto 6/6 job e 24/24 texture esatte.
La V36.3 ha verificato 12/12 richieste live.

La V36.5 deve ancora validare l'esecuzione nativa
sui dati correnti del gameplay.

Il nostro obiettivo principale e raggiungere 30 FPS
reali, puntando successivamente a 60 FPS se possibile.

Nessun file del gioco viene distribuito.

Independent experimental project.
Not affiliated with Rockstar Games or Apple.
