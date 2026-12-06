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

## 2. Recuperare il sorgente esatto

Eseguire in una nuova cartella locale fuori dalla sincronizzazione cloud. Il comando si ferma se la destinazione esiste; se necessario scegliere un nuovo nome e mantenerlo coerente. La patch cumulativa V48.0 si applica una sola volta alla revisione upstream GPL-3.0 indicata, non sopra la V42.5.3 o altre patch.

```bash
bash <<'SH'
set -euo pipefail

ROOT="$HOME/Developer/native-metal-v48-tutorial"
test ! -e "$ROOT"
mkdir -p "$ROOT"

git clone https://github.com/fabriziodee/3r1-Native-Metal.git "$ROOT/3r1-Native-Metal"
git clone https://github.com/BareMetalVI/BareMetalVI.git "$ROOT/BareMetalVI"

PATCH="$ROOT/3r1-Native-Metal/baremetal/patches/v48.0-unified-engine.patch"
printf '%s  %s\n' \
  '6f791f6378ece96d0770832772a9e52d31c644b99a359f97d4bad469a5429e3e' \
  "$PATCH" | shasum -a 256 -c

cd "$ROOT/BareMetalVI"
git checkout --detach 31ec834e583b49942413437665aba5c0834a07a7
git apply --check "$PATCH"
git apply "$PATCH"
git diff --check
git status --short
SH
```

## 3. Compilare e verificare l'host ARM64

```bash
bash <<'SH'
set -euo pipefail
ROOT="$HOME/Developer/native-metal-v48-tutorial"
test "$(uname -m)" = arm64
cd "$ROOT/BareMetalVI"

rustup toolchain install 1.98.1 --profile minimal
unset CARGO_BUILD_TARGET
export CARGO_TARGET_DIR="$ROOT/build"
export CARGO_BUILD_JOBS=2
export CARGO_INCREMENTAL=0

rustup run 1.98.1 cargo test --locked --release -p baremetal-shader --lib
rustup run 1.98.1 cargo test --locked --release -p baremetal-gpu --lib -- --test-threads=1
rustup run 1.98.1 cargo build --locked --release -p baremetal

ENGINE="$CARGO_TARGET_DIR/release/baremetal"
file "$ENGINE"
lipo -archs "$ENGINE"
shasum -a 256 "$ENGINE"
"$ENGINE" --help
"$ENGINE" run --help
SH
```

Risultato locale di riferimento: **674 test shader + 1.022 test del crate GPU superati, zero fallimenti**. I test ignorati non contano come superati. I test unitari del crate GPU non dimostrano che ogni shader sia corretto sulla GPU Metal fisica. Gli hash delle build possono cambiare con compilatore e ambiente; l'hash della patch pubblicata deve coincidere esattamente. L'eseguibile deve risultare ARM64.

## 4. Verificare l'archivio pubblico

```bash
cd "$HOME/Developer/native-metal-v48-tutorial/3r1-Native-Metal"
python3 tools/check_public_content.py
python3 tools/sync_source_archive.py verify
python3 -m unittest discover -s tests
```

Questi sono i controlli pubblici dei soli sorgenti. Il validatore Metal sintetico storico (`python3 tools/validate_native.py`) testa separatamente il motore pubblico V31, non il gameplay V48.0.

## 5. Prova del runtime locale (opzionale)

La sola compilazione dell'host non basta per avviare un titolo: il percorso ARM64 AOT richiede moduli compatibili generati localmente da input ottenuti legalmente e autorizzati. Consultare la [guida upstream al ricompilatore](https://github.com/BareMetalVI/BareMetalVI/blob/31ec834e583b49942413437665aba5c0834a07a7/docs/recompiler.md) e la [guida all'host nativo](https://github.com/BareMetalVI/BareMetalVI/blob/31ec834e583b49942413437665aba5c0834a07a7/docs/native-host.md) per preparazione e requisiti di avvio applicabili. Mantenere input e moduli generati fuori da entrambi i checkout Git. Non disabilitare le protezioni di sistema né aggirare controlli di accesso.

La sessione V48.0 osservata ha utilizzato il profilo Series S, uscita richiesta 1280×720, upscaler 6, letture UMA dirette, scanner texture 150 MiB/s e descriptor batching. Gli esperimenti fence-on-barrier e completion-wake erano disattivati. È un riferimento di ricerca, non un preset universale o una garanzia di giocabilità.

## 6. Inviare risultati utili

Registrare chip, memoria unificata, versioni macOS e converter, revisione sorgente e hash patch, architettura, totali dei test, fase della sessione, FPS HUD osservati, distribuzione dei frame time, rifiuti e pressione memoria. Confrontare la stessa scena e lo stesso carico prima di dichiarare un miglioramento. In caso di errore, preservare la baseline funzionante e il log locale; non attivare il recupero speculativo degli shader per forzare un risultato positivo.

Aprire una [issue GitHub](https://github.com/fabriziodee/3r1-Native-Metal/issues) con un riepilogo privo di dati sensibili. Non caricare file del titolo, byte shader, codice AOT, cache, dump grezzi, percorsi privati o credenziali.

Le prossime priorità sono integrazione dei draw Geometry, semantica sampler, lane mask e correttezza delle barriere. Vedere la [roadmap](ROADMAP.md). Il tutorial segue i comandi della build locale riportata e i sorgenti fissati; una riproduzione indipendente della V48.0 resta da confermare.
