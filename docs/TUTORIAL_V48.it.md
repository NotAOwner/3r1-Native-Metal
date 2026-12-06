# V48.0 — Tutorial di compilazione e test

[English](TUTORIAL_V48.md) · [Home](../README.it.md) · [Checkpoint tecnico](V45_V48_SHADER_CHECKPOINT.md)

> [!IMPORTANT]
> V48.0 è un checkpoint di ricerca sperimentale distribuito come sorgente, non un installer o un port nativo completo. Build ARM64 e free roam sono stati osservati localmente su M1 Max con 32 GiB UMA. Restano rifiuti shader, limiti grafici e FPS ridotti. Non ottenere o distribuire dati di gioco non autorizzati, binari derivati, salvataggi, container shader o strumenti proprietari.

## 1. Requisiti

- Mac Apple Silicon, macOS 15 o successivo (minimo upstream), Terminale ARM64 nativo e spazio SSD sufficiente. Riservare almeno 20 GB per lo sviluppo dell'host; generazione AOT, input locali e cache possono richiedere molto di più. Gameplay con 16 GiB non validato.
- Xcode Command Line Tools: verificare con `xcode-select -p`; installare con `xcode-select --install` se assenti.
- Git, Python 3.9+ e [rustup](https://rustup.rs/). Utilizzare la toolchain Rust 1.98.1.
- Per i test di conversione Metal che lo richiedono, ottenere [Apple Metal Shader Converter](https://developer.apple.com/metal/shader-converter/) da Apple. Upstream richiede la versione 3.0 o successiva; registrare la versione esatta utilizzata.

Non occorrono file del gioco per i controlli dell'archivio, la compilazione iniziale dell'host e le normali suite di regressione.

## 2. Recuperare i sorgenti pubblicati

Clonare una sola volta la repository, oppure aggiornare un checkout esistente pulito. La cartella engine contiene già la base GPL-3.0 e il delta V48.0; non applicare nuovamente la patch. Registrare il commit utilizzato.

    git clone https://github.com/fabriziodee/3r1-Native-Metal.git
    cd 3r1-Native-Metal
    git rev-parse HEAD

La [provenienza](../engine/SOURCE_IMPORT.md) e il [delta archivistico](../baremetal/README.md) identificano la base e le modifiche.

## 3. Compilare e verificare

Da root repository, in Terminale ARM64:

    test "$(uname -m)" = arm64
    rustup toolchain install 1.98.1 --profile minimal
    cd engine
    rustup run 1.98.1 cargo build --locked -p baremetal
    file target/debug/baremetal
    lipo -archs target/debug/baremetal
    target/debug/baremetal --help
    rustup run 1.98.1 cargo test --locked -p baremetal-shader --lib
    rustup run 1.98.1 cargo test --locked -p baremetal-gpu --lib -- --test-threads=1

Riferimento locale V48.0 pubblicato: 674 test shader e 1.022 GPU superati, zero fallimenti, 21 ignorati. Le 24 fixture sintetiche sono incluse; i test GPU non equivalgono a una certificazione del gameplay. BCPack non è distribuito: per la funzionalità BCPack occorre una risorsa esterna autorizzata, come indicato nella documentazione del motore.

## 4. Verificare l'archivio pubblico

```bash
cd ..
python3 tools/check_public_content.py
python3 tools/sync_source_archive.py verify
python3 -m unittest discover -s tests
```

Questi sono i controlli pubblici dei soli sorgenti. Il validatore Metal sintetico storico (`python3 tools/validate_native.py`) testa separatamente il motore pubblico V31, non il gameplay V48.0.

## 5. Prova del runtime locale (opzionale)

La sola compilazione dell'host non basta per avviare un titolo: il percorso ARM64 AOT richiede moduli compatibili generati localmente da input ottenuti legalmente e autorizzati. Consultare la [guida upstream al ricompilatore](https://github.com/BareMetalVI/BareMetalVI/blob/31ec834e583b49942413437665aba5c0834a07a7/docs/recompiler.md) e la [guida all'host nativo](https://github.com/BareMetalVI/BareMetalVI/blob/31ec834e583b49942413437665aba5c0834a07a7/docs/native-host.md) per preparazione e requisiti di avvio applicabili. Mantenere input e moduli generati fuori dal checkout Git. Non disabilitare le protezioni di sistema né aggirare controlli di accesso.

La sessione V48.0 osservata ha utilizzato il profilo Series S, uscita richiesta 1280×720, upscaler 6, letture UMA dirette, scanner texture 150 MiB/s e descriptor batching. Gli esperimenti fence-on-barrier e completion-wake erano disattivati. È un riferimento di ricerca, non un preset universale o una garanzia di giocabilità.

## 6. Inviare risultati utili

Registrare chip, memoria unificata, versioni macOS e converter, revisione sorgente e hash patch, architettura, totali dei test, fase della sessione, FPS HUD osservati, distribuzione dei frame time, rifiuti e pressione memoria. Confrontare la stessa scena e lo stesso carico prima di dichiarare un miglioramento. In caso di errore, preservare la baseline funzionante e il log locale; non attivare il recupero speculativo degli shader per forzare un risultato positivo.

Aprire una [issue GitHub](https://github.com/fabriziodee/3r1-Native-Metal/issues) con un riepilogo privo di dati sensibili. Non caricare file del titolo, byte shader, codice AOT, cache, dump grezzi, percorsi privati o credenziali.

Le prossime priorità sono integrazione dei draw Geometry, semantica sampler, lane mask e correttezza delle barriere. Vedere la [roadmap](ROADMAP.md). Il tutorial segue i comandi della build locale riportata e i sorgenti fissati; una riproduzione indipendente della V48.0 resta da confermare.
