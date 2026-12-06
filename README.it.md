<h1 align="center">3r1 Native Metal</h1>

<p align="center"><strong>Ricerca su esecuzione ARM64 nativa, Metal diretto e memoria unificata</strong><br>
ARM64 · Metal · BareMetalVI</p>

<p align="center">
  <a href="docs/REPRODUCE.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-374151?style=flat-square" alt="Platform: Apple Silicon"></a>
  <a href="docs/V45_V48_SHADER_CHECKPOINT.md"><img src="https://img.shields.io/badge/Local%20research-V48.0-0f766e?style=flat-square" alt="Ricerca locale: V48.0"></a>
  <a href="docs/ROADMAP.md"><img src="https://img.shields.io/badge/Status-Experimental-b45309?style=flat-square" alt="Status: Experimental"></a>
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
> Non sosteniamo la pirateria. Non verranno mai distribuiti file di gioco, eseguibili, asset estratti, chiavi o download non autorizzati. Ogni utente deve utilizzare una propria copia ottenuta legalmente e autorizzata.
>
> Consulta la [politica di sicurezza](SECURITY.md).

## V48.0 — Native Metal Unified Engine (6 dicembre 2026)

<p align="center">
  <img src="docs/assets/native-metal-progress-v48.0-r1.svg" width="100%" alt="Avanzamento misurato Native Metal su M1 Max: traduzione, geometry, sampler, test e FPS equivalenti">
</p>

| Area | Risultato misurato | Cosa manca |
| --- | ---: | --- |
| Shader — V45.1 | **99,21%** (25.781/25.985) | 204 rifiuti nella build di riferimento |
| Copertura sperimentale combinata | **99,97%** (25.976/25.985) | 6 barriere e 3 container non classificati |
| Geometry Shader | **100%** (195/195) | Integrazione dei draw e correttezza GPU |
| Sampler recovery offline | **94,74%** (54/57) | 3 rifiuti e verifica semantica dei 54 recuperi |
| Lane-mask graphics | **In ricerca** | 20 coppie di pipeline identificate; nessuna ancora recuperata |
| Regressioni V48.0 | **674 shader + 1.022 GPU**, 0 falliti | Ulteriori test di correttezza |
| Descriptor batching | **37.053.175** confronti validi, 0 differenze | Copertura di altre scene e output GPU |
| ARM64 nativo / Metal diretto | Free roam locale | Compatibilità completa e riproduzione indipendente |
| Avvio, filmati e menu | Avvio fino alla storia osservato | Validazione sistematica dei filmati, menu e input |
| Modalità storia | Controllo personaggio e free roam riportati | Campagna completa e progressione |
| Stabilità | 0 runtime trap nella sessione V48.0 campionata | Test prolungati, crash e blocchi di altro tipo |
| Memoria su M1 Max 32 GiB | 16,38 GB app / 13,80 GB Metal (HUD V48.0, singolo campione) | Picchi e pressione UMA sotto carichi differenti |
| Memoria su sistemi 16 GiB | Non verificata | Test dedicati su hardware 16 GiB |
| Scenario e streaming | Interni ed esterni osservati | Copertura delle aree e fedeltà grafica |
| Personaggi e animazioni | Personaggio visibile e controllabile | Audit di modelli, animazioni e materiali |
| Illuminazione, ombre ed effetti | Rendering visibile, verifica parziale | Confronti sistematici di fedeltà |
| Audio e input | Controllo personaggio riportato | Audio e compatibilità periferiche |
| Prestazioni V48.0 | **3,49 FPS HUD**, 269,40 ms mediani (3,71 FPS equivalenti) | 30 FPS sostenuti; benchmark controllato |
| Sorgenti V48.0 | **[PR #6 integrata](https://github.com/fabriziodee/3r1-Native-Metal/pull/6)** | Integrazione shader V48.1 |

Le percentuali misurano i singoli obiettivi indicati, non una percentuale complessiva di porting.

Free roam ARM64 nativo riportato localmente. Restano aperte l'integrazione dei draw Geometry, la semantica sampler e le maschere lane. La copertura sperimentale non prova la correttezza in gameplay. I 530 campioni abbinati differiscono ancora nel numero di draw call; V47.7 è sperimentale. V48.0 è una nuova build ARM64, verificata localmente in free roam; la [patch GPL-3.0 esatta](baremetal/patches/v48.0-unified-engine.patch) è pubblicata su main. La copertura del catalogo rimane quella misurata nella V45.1, non un nuovo audit V48.0.

[Checkpoint tecnico completo](docs/V45_V48_SHADER_CHECKPOINT.md). La priorità torna alla correttezza degli shader; 30 FPS sostenuti non raggiunti.

## Tutorial — compilazione e test V48.0

**[Guida completa in italiano](docs/TUTORIAL_V48.it.md)** · [English tutorial](docs/TUTORIAL_V48.md)

Requisiti Apple Silicon, recupero della patch esatta, compilazione ARM64, test shader/GPU, verifica dell'archivio e indicazioni per le prove locali. Il tutorial non è un installer e non include file del gioco.

## Risultati storici in breve

| Evidenza | Risultato |
| --- | --- |
| M1 Max · 32 GB | Free roam visibile; 2,0–5,9 FPS HUD in sessioni diverse |
| M4 Max · 128 GiB | Riproduzione indipendente della build e test GPU selezionati; free roam non verificato |
| V42.5.3 | Build locale e 11 test indirizzi riusciti; benchmark gameplay pendente |

Questi risultati non dimostrano 30 FPS sostenuti su M1 Max o compatibilità completa. La CI non certifica la giocabilità. [MetalWatch VI](https://metalwatch-vi.github.io/) è una valutazione esterna, non un benchmark del progetto.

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

## Architettura

### V42 · ARM64 nativo (ricerca attiva)

1. Moduli ARM64 generati localmente
2. Host ARM64 BareMetalVI / Rust HLE
3. Preparazione nativa dei descrittori e delle tabelle di memoria
4. Backend Metal diretto e code di comando
5. Presentazione a schermo

Questo percorso sperimentale usa il progetto upstream [BareMetalVI](https://github.com/BareMetalVI/BareMetalVI), senza Wine o CrossOver. Compatibilità completa, zero-copy end-to-end e 30 FPS sostenuti restano da verificare. [Evidenze tecniche V42](docs/V42_BAREMETALVI.md).

### V41 · Percorso ibrido storico

**Percorso standard:** VIctory / Wine / Rosetta, poi D3D12 / D3DMetal, infine rendering del gioco.

**Dispatch nativo idoneo:**

1. Bridge PE / Unix
2. XPC persistente
3. Servizio Metal ARM64
4. Staging e writeback ordinati
5. Rendering del gioco

**Ricerca V41.2 (solo compilazione):** hook del contratto e binding dei buffer tipizzati compilati; importazione live delle risorse nel servizio ARM64 e sincronizzazione ancora da validare.

Il percorso storico dipende ancora da Wine, Rosetta, D3DMetal, sincronizzazione assistita dalla CPU e copie GPU. La memoria unificata non implica condivisione automatica tra API o processi.

[Architettura dettagliata](docs/ARCHITECTURE.md)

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

Il progetto [3r1 MetalBridge](https://github.com/fabriziodee/3r1-MetalBridge) mantiene il percorso grafico di riferimento. Native Metal è un lavoro distinto di ricerca sull'esecuzione ARM64.

La repository non è un installer. Cinque file originali V41 sono stati copiati su main dal branch research/v41-live-contract con hash Git identici. La [patch effettiva V42.5.3](baremetal/patches/v42.5.3-memory-table.patch) e la [proposta precedente](baremetal/proposals/v42.5.3-memory-table.patch) hanno provenienza e hash distinti. [Indice dei sorgenti](reports/source-archive-index.json) e [recupero storico](archive/README.md): l'archivio completo dalla V0 non è ancora verificato. Non vengono distribuiti file del gioco, shader estratti, runtime proprietari o chiavi. Utilizzare input ottenuti legalmente e rispettare le licenze dei componenti terzi.

Progetto indipendente, non affiliato a Rockstar Games, Apple o ai maintainer di VIctory. Grazie a chi segue e contribuisce.

## Recupero dei sorgenti

La patch effettiva V42.5.3 è archiviata con lo SHA-256. I log locali registrano una build release riuscita e 11 test degli indirizzi passati. La verifica in gioco e il confronto prestazionale restano aperti. Il picco HUD documentato resta 5,9 FPS su M1 Max. Consulta il [manifest dei sorgenti](reports/recovered-sources.json) e la [procedura di sincronizzazione](docs/SOURCE_ARCHIVE.md).

## Codice sorgente del motore nativo

Il motore V48.0 e disponibile direttamente in [engine/](engine/),
con attribuzione upstream GPL-3.0.

### Compilazione su Apple Silicon

    cd engine
    rustup run 1.98.1 cargo build --locked -p baremetal

### Validazione locale

- Eseguibile ARM64: PASS
- Test shader: 674 superati
- Test GPU: 1022 superati
- Totale: 1696 superati, 0 falliti, 21 ignorati
- Fixture sintetiche: 24

Consultare la [documentazione](engine/SOURCE_IMPORT.md).
Nessun file di gioco distribuito.
Gameplay e risorse BCPack richiedono validazione separata.
