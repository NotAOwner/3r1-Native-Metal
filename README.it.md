<h1 align="center">3r1 Native Metal</h1>

<p align="center"><strong>Ricerca su esecuzione ARM64 nativa, Metal diretto e memoria unificata</strong><br>
ARM64 · Metal · BareMetalVI</p>

<p align="center">
  <a href="docs/REPRODUCE.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-374151?style=flat-square" alt="Platform: Apple Silicon"></a>
  <a href="docs/V45_V48_SHADER_CHECKPOINT.md"><img src="https://img.shields.io/badge/Source-V48.0-0f766e?style=flat-square" alt="Sorgente: V48.0"></a>
  <a href="docs/ROADMAP.md"><img src="https://img.shields.io/badge/Status-Experimental-b45309?style=flat-square" alt="Status: Experimental"></a>
  <a href="https://paypal.me/fabri115i"><img src="https://img.shields.io/badge/Support%20via-PayPal-0070BA?style=flat-square&amp;logo=paypal&amp;logoColor=white" alt="Support via PayPal"></a>
</p>
<p align="center">
  <a href="https://github.com/fabriziodee/3r1-Native-Metal/actions/workflows/source-archive.yml"><img src="https://github.com/fabriziodee/3r1-Native-Metal/actions/workflows/source-archive.yml/badge.svg?branch=main" alt="Source archive checks"></a>
  <a href="https://github.com/fabriziodee/3r1-Native-Metal/actions/workflows/no-game-data.yml"><img src="https://github.com/fabriziodee/3r1-Native-Metal/actions/workflows/no-game-data.yml/badge.svg?branch=main" alt="No Game Data"></a>
  <a href="https://github.com/fabriziodee/3r1-Native-Metal/stargazers"><img src="https://img.shields.io/github/stars/fabriziodee/3r1-Native-Metal?style=flat-square&color=64748b" alt="GitHub stars"></a>
</p>

<p align="center"><a href="README.md">English</a> · <a href="docs/TUTORIAL_V48.it.md">Tutorial</a> · <a href="docs/CHECKPOINT.md">Stato</a> · <a href="docs/ARCHITECTURE.md">Architettura</a> · <a href="docs/ROADMAP.md">Roadmap</a> · <a href="CONTRIBUTING.md">Contribuire</a> · <a href="https://github.com/fabriziodee/3r1-Native-Metal/actions">CI</a></p>
<p align="center">Progetto complementare: <a href="https://github.com/fabriziodee/3r1-MetalBridge">MetalBridge</a> · <a href="SECURITY.md">Sicurezza</a></p>

> [!IMPORTANT]
> **Politica antipirateria.** Questo progetto è dedicato alla ricerca lecita sull'interoperabilità e sull'ingegneria grafica.
>
> Non sosteniamo la pirateria. Non verranno mai distribuiti file di gioco, eseguibili del gioco, asset estratti, chiavi o download non autorizzati. Ogni utente deve utilizzare una propria copia ottenuta legalmente e autorizzata.
>
> Consulta la [politica di sicurezza](SECURITY.md).

## V48.0 — Unified Engine · 6 dicembre 2026

Motore sperimentale ARM64 e Metal diretto, derivato da [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI) e sviluppato per la ricerca su Apple Silicon e memoria unificata. Il sorgente compilabile è ora in [engine/](engine/) su main ([PR #7](https://github.com/fabriziodee/3r1-Native-Metal/pull/7)). Non è un installer né un port completo.

| Verifica | Risultato |
| --- | ---: |
| File nel motore al merge #7 | 733 |
| Build Mach-O ARM64 e CLI | PASS locale |
| Regressioni shader | 674 superate / 3 ignorate |
| Regressioni crate GPU | 1.022 superate / 18 ignorate |
| Totale | **1.696 superate, 0 fallite** |
| Fixture DXIL sintetiche | 24, verificate tramite hash |
| Controlli pubblici PR #7 | 8/8 PASS |

La CI Rust ARM64 è in fase di validazione nella PR #8. I test locali non certificano la correttezza di tutti gli shader sulla GPU fisica né il gameplay. Le tabelle BCPack non sono distribuite e richiedono risorse esterne autorizzate.

## Inizia qui

Requisiti: Mac Apple Silicon, macOS 15+ (minimo upstream), Xcode Command Line Tools, Git, Python 3.9+ e Rust 1.98.1 tramite rustup. La build non richiede file di gioco.

    git clone https://github.com/fabriziodee/3r1-Native-Metal.git
    cd 3r1-Native-Metal
    rustup toolchain install 1.98.1 --profile minimal
    cd engine
    rustup run 1.98.1 cargo build --locked -p baremetal
    target/debug/baremetal --help

**[Tutorial completo](docs/TUTORIAL_V48.it.md)** · [Provenienza e limiti del motore](engine/SOURCE_IMPORT.md) · [Contribuire](CONTRIBUTING.md)

## Stato tecnico

| Area | Evidenza | Limite |
| --- | --- | --- |
| Shader V45.1 | 25.781/25.985 (99,21%) | Catalogo offline, 204 rifiuti |
| Copertura sperimentale combinata | 25.976/25.985 (99,97%) | Non è compatibilità del runtime |
| Geometry shader | 195/195 conversioni e caricamenti Metal | Integrazione draw aperta |
| Sampler offline | 54/57 (94,74%) | Equivalenza semantica da verificare |
| Lane mask | 0/20 coppie recuperate | Ricerca aperta |
| Descriptor batching | 37.053.175 confronti validi, zero differenze | Evidenza campionata |
| Gameplay V48.0 originale | Free roam locale, 3,49 HUD FPS in un campione | Snapshot pubblico da validare in gameplay |

Le percentuali descrivono singole misure sperimentali, non il completamento del port. I dati del catalogo sono quelli della V45.1. Nel campione HUD originale V48.0: 16,38 GB app e 13,80 GB Metal; mediana di 269,40 ms negli ultimi 120 campioni pesanti, non un benchmark controllato. [Evidenza tecnica completa](docs/V45_V48_SHADER_CHECKPOINT.md).

## Roadmap

| Priorità | Obiettivo | Stato |
| --- | --- | --- |
| P0 | Sorgenti e regressioni locali | Completato V48.0 |
| P1 | CI indipendente e riproduzione tester | In verifica |
| P2 | V48.1: integrazione geometry, sampler, lane mask e barriere | Aperto |
| P3 | Correttezza GPU e compatibilità in sessioni ripetute | Aperto |
| P4 | 15 e poi 30 FPS sostenuti su M1 Max 32 GB | Non raggiunto |
| P5 | Scalabilità 60 FPS su hardware superiore | Obiettivo di ricerca |

[Roadmap ingegneristica](docs/ROADMAP.md) · [Regole benchmark](docs/BENCHMARK_TEMPLATE.md)

## Esplora il progetto

| Risorsa | Contenuto |
| --- | --- |
| [engine/](engine/) | Motore V48.0, Rust, backend Metal, fixture e test |
| [Architettura](docs/ARCHITECTURE.md) | Percorsi nativo e storico ibrido |
| [Checkpoint](docs/CHECKPOINT.md) | Stato e prossime verifiche |
| [Validazione](docs/VALIDATION.md) | Evidenze e limiti |
| [Struttura](docs/PROJECT_STRUCTURE.md) | Organizzazione dei sorgenti |
| [Archivio](docs/SOURCE_ARCHIVE.md) · [native/](native/) | Snapshot storici |
| [Delta GPL](baremetal/README.md) | Patch e provenienza upstream |
| [Changelog](CHANGELOG.md) | Cronologia delle versioni |

Il percorso nativo attivo è separato dagli esperimenti ibridi V41. Il precedente test indipendente M4 Max riguarda V42.5.3, non V48.0: [PR #2](https://github.com/fabriziodee/3r1-Native-Metal/pull/2). Nessun risultato certifica un port completo o 30 FPS sostenuti.

## Licenze e collaborazione

Il motore deriva da BareMetalVI GPL-3.0; consultare [licenza del motore](engine/LICENSE), [licenza del progetto](LICENSE) e [provenienza](engine/SOURCE_IMPORT.md). I dati proprietari non sono inclusi. Ricerca indipendente, non affiliata a Rockstar Games o Apple.

Progetti correlati: [MetalBridge](https://github.com/fabriziodee/3r1-MetalBridge) · [MetalX](https://github.com/fabriziodee/3r1-MetalX). Il supporto tramite PayPal è volontario.
