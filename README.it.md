# 3r1 Native Metal — Italiano

**Backend grafico Metal ARM64 sperimentale per Apple Silicon e VIctory.**

[English](README.md) · [Checkpoint](docs/CHECKPOINT.md) · [Roadmap](docs/ROADMAP.md) · [Architettura](docs/ARCHITECTURE.md) · [Contribuire](CONTRIBUTING.md)


## Politica antipirateria, copyright e ricerca responsabile

Questo progetto indipendente è dedicato esclusivamente alla ricerca lecita su interoperabilità, ingegneria grafica e prestazioni. Non promuoviamo, sosteniamo o facilitiamo la pirateria, l'accesso non autorizzato o l'elusione delle protezioni anticopia. Ogni utente deve procurarsi legalmente il software e gli eventuali dati necessari e possedere le autorizzazioni richieste per utilizzarli.

**Non pubblicheremo né distribuiremo mai file di gioco, eseguibili del gioco, asset estratti, shader proprietari o codice del gioco ricompilato, salvataggi, chiavi, crack, download non autorizzati o runtime proprietari precompilati.** Repository e canali di rilascio sono riservati a sorgenti di ricerca originali, patch con licenze compatibili, test sintetici e documentazione tecnica anonimizzata. I binari generati localmente e gli output derivati dal gioco devono restare in locale. Non forniamo link o istruzioni per ottenere copie non autorizzate.

La politica si applica a commit, branch, pull request, issue, allegati, release e artefatti CI. Rispettiamo licenze e attribuzioni di terzi; segnala privatamente eventuali contenuti vietati o problemi di sicurezza tramite [SECURITY.md](SECURITY.md). I controlli automatici sono misure preventive, non una certificazione di conformità legale o un audit di sicurezza completo.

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

## Riproduzione indipendente su M4 Max e validazione pubblica — 3 dicembre 2026

La [PR #2](https://github.com/fabriziodee/3r1-Native-Metal/pull/2) di dev-erik è integrata. Su M4 Max (128 GiB), la build host ARM64 AOT V42.5.3 e 11 test selezionati degli indirizzi sono riusciti; la build riporta 453.783 funzioni, zero stub, 332 oggetti e 18 librerie ARM64. Quattro test GPU selezionati (triangoli/mesh) sono riusciti con Metal Shader Converter 3.0 e 4.0 beta 3. Sono stati riportati rendering iniziale e schermate dei personaggi; progressione oltre tali schermate e prestazioni in free roam non verificate su quella macchina.

L'audit shader ha riprodotto 256 rifiuti su 21.565 container osservati: 179 descriptor-data, 47 maschere lane miste, 26 maschere vettoriali numeriche e 4 barriere senza uniformità dimostrata. Nessuna correzione shader di produzione dichiarata. La diagnostica N4134 non ammette sostituzioni native; sulla revisione riportata dal contributore sono stati verificati 94 test Python, 91 percorsi archiviati e 63 voci del manifest pubblico. Le [Actions](https://github.com/fabriziodee/3r1-Native-Metal/actions) verificano strumenti pubblici e hash, non gameplay o GPU fisica.

[Dettagli della riproduzione e limiti](docs/V42_BAREMETALVI.md). L'obiettivo 30 FPS su M1 Max resta aperto.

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
