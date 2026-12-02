# 3r1 Native Metal — Italiano

**Backend grafico Metal ARM64 sperimentale per Apple Silicon e VIctory.**

[English](README.md) · [Checkpoint](docs/CHECKPOINT.md) · [Roadmap](docs/ROADMAP.md) · [Architettura](docs/ARCHITECTURE.md) · [Contribuire](CONTRIBUTING.md)

## Aggiornamento V42.5.3 — 2 dicembre 2026

Host ARM64 AOT di [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI), con backend Metal diretto, compilato localmente sul M1 Max 32 GB. Scena free roam visibile senza Wine nel percorso V42; campioni HUD da 2,0 a 5,9 FPS in sessioni differenti. Il picco non è una media stabile.

| Versione | Stato |
| --- | --- |
| V42.2.1 | Build AOT ARM64 completata |
| V42.3.6 | Free roam visibile e prewarm completato |
| V42.4.2 | Full UMA Residency attiva; 3,9 FPS osservati |
| V42.5 | Profiler nativo; picco 5,9 FPS |
| V42.5.1 | 197.228 confronti campionati, zero differenze e invalidazioni |
| V42.5.2 | Batching sperimentale; beneficio controllato non dimostrato |
| V42.5.3 | Patch effettiva archiviata, build release riuscita e 11 test passati |

[Checkpoint tecnico V42](docs/V42_BAREMETALVI.md). Obiettivo 30 FPS non raggiunto. Il progetto non è una release giocabile pubblica.

## Percorso ibrido storico — V41

Il runtime di riferimento GTA VI ha raggiunto il free roam. La ricerca si concentra su esecuzione Metal nativa, proprietà delle risorse, riutilizzo dei descrittori e sincronizzazione sul MacBook Pro M1 Max con 32 GB di memoria unificata.

**V41.2 è compilata localmente, ma non è ancora validata in gameplay.** Il nuovo contratto dei buffer e il collegamento al dispatch sono compilati; l'importazione effettiva delle risorse Metal e i vantaggi prestazionali restano da dimostrare.

| Versione | Risultato locale |
| --- | --- |
| V36.5.3 | 4 job shadow e 8 texture di output identiche byte per byte a D3DMetal live |
| V36.7–V36.9 | 4 sostituzioni native, writeback ordinato, XPC persistente e buffer riutilizzabili |
| V37.5 | 4 coppie live, 16 confronti esatti riportati e 8 writeback; non prova indipendente del risultato originale |
| V38.1 | 156 dispatch nativi completati; nessun miglioramento FPS causale dimostrato |
| V39 | Recupero locale di 3 input DXIL; 2 conversioni ancora rifiutate; controllo positivo assemblatore ARM64 riuscito |
| V40 | Esperimenti buffer persistenti; acquisizione GPU completa abbandonata |
| V41 | Libreria ARM64 per viste tipizzate compilata |
| V41.2 | Runtime Rust compilato in 86 secondi; dispatch originale preservato |

I risultati sono riportati dallo sviluppatore e non sono stati riprodotti indipendentemente. Il percorso storico V41 è ibrido: Wine, Rosetta e D3DMetal gestiscono le operazioni non sostituite. UMA non implica automaticamente zero-copy.

## Prestazioni

La baseline diagnostica V38.4.1 ha riportato 2,3 FPS mediani su cinque campioni, senza confronto controllato. L'obiettivo rimane 15, poi 30 e infine 60 FPS reali in gameplay, mantenendo la qualità Graphics V5. Nessuno di questi traguardi è ancora validato. Nessuna percentuale di completamento viene presentata come misura di giocabilità.

## Organizzazione e sviluppo

- [Checkpoint](docs/CHECKPOINT.md): stato dei percorsi V42 e V41.
- [Architettura](docs/ARCHITECTURE.md): risorse, bridge e sincronizzazione.
- [Roadmap](docs/ROADMAP.md): criteri di accettazione.
- [Validazione](docs/VALIDATION.md): risultati e limiti.
- [Struttura](docs/PROJECT_STRUCTURE.md): repository pubblica e cartella master locale.
- [Riproduzione](docs/REPRODUCE.md): guida operativa e requisiti.
- [Catalogo sorgenti](native/README.md): snapshot pubblici e limiti.
- [Changelog](CHANGELOG.md): cronologia.

Il progetto [3r1 Graphics macOS](https://github.com/fabriziodee/3r1-Graphics-macOS) mantiene il percorso grafico di riferimento. Native Metal è un lavoro distinto di ricerca sull'esecuzione ARM64.

La repository non è un installer. Cinque file originali V41 sono stati copiati su main dal branch research/v41-live-contract con hash Git identici. La [patch effettiva V42.5.3](baremetal/patches/v42.5.3-memory-table.patch) e la [proposta precedente](baremetal/proposals/v42.5.3-memory-table.patch) hanno provenienza e hash distinti. [Indice dei sorgenti](reports/source-archive-index.json) e [recupero storico](archive/README.md): l'archivio completo dalla V0 non è ancora verificato. Non vengono distribuiti file del gioco, shader estratti, runtime proprietari o chiavi. Utilizzare input ottenuti legalmente e rispettare le licenze dei componenti terzi.

Progetto indipendente, non affiliato a Rockstar Games, Apple o ai maintainer di VIctory. Grazie a chi segue e contribuisce.

## Recupero dei sorgenti

La patch effettiva V42.5.3 è archiviata con lo SHA-256. I log locali registrano una build release riuscita e 11 test degli indirizzi passati. La verifica in gioco e il confronto prestazionale restano aperti. Il picco HUD documentato resta 5,9 FPS su M1 Max. Consulta il [manifest dei sorgenti](reports/recovered-sources.json) e la [procedura di sincronizzazione](docs/SOURCE_ARCHIVE.md).
