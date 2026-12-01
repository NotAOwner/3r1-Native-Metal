# 3r1 Native Metal — Italiano

**Backend grafico Metal ARM64 sperimentale per Apple Silicon e VIctory.**

[English](README.md) · [Checkpoint](docs/CHECKPOINT.md) · [Roadmap](docs/ROADMAP.md) · [Architettura](docs/ARCHITECTURE.md) · [Contribuire](CONTRIBUTING.md)

## Aggiornamento — 1 dicembre 2026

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

I risultati sono riportati dallo sviluppatore e non sono stati riprodotti indipendentemente. L'attuale percorso è ibrido: Wine, Rosetta e D3DMetal gestiscono le operazioni non sostituite. UMA non implica automaticamente zero-copy.

## Prestazioni

La baseline diagnostica V38.4.1 ha riportato 2,3 FPS mediani su cinque campioni, senza confronto controllato. L'obiettivo rimane 15, poi 30 e infine 60 FPS reali in gameplay, mantenendo la qualità Graphics V5. Nessuno di questi traguardi è ancora validato. Nessuna percentuale di completamento viene presentata come misura di giocabilità.

## Organizzazione e sviluppo

- [Checkpoint](docs/CHECKPOINT.md): stato e prossimo intervento V41.3.
- [Architettura](docs/ARCHITECTURE.md): risorse, bridge e sincronizzazione.
- [Roadmap](docs/ROADMAP.md): criteri di accettazione.
- [Validazione](docs/VALIDATION.md): risultati e limiti.
- [Struttura](docs/PROJECT_STRUCTURE.md): repository pubblica e cartella master locale.
- [Riproduzione](docs/REPRODUCE.md): guida operativa e requisiti.
- [Catalogo sorgenti](native/README.md): snapshot pubblici e limiti.
- [Changelog](CHANGELOG.md): cronologia.

Il progetto [3r1 Graphics macOS](https://github.com/fabriziodee/3r1-Graphics-macOS) mantiene il percorso grafico di riferimento. Native Metal è un lavoro distinto di ricerca sull'esecuzione ARM64.

La repository non è un installer. I sorgenti esatti più recenti V41/V41.2 non sono ancora sincronizzati e revisionati per la pubblicazione. Non vengono distribuiti file del gioco, shader estratti, runtime proprietari o chiavi. Utilizzare input ottenuti legalmente e rispettare le licenze dei componenti terzi.

Progetto indipendente, non affiliato a Rockstar Games, Apple o ai maintainer di VIctory. Grazie a chi segue e contribuisce.
