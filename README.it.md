# 3r1 Native Metal — Italiano

## Aggiornamento V39 — 30 novembre 2026

V37.5: 4/4 coppie live, 16/16 confronti byte-exact, 8/8 writeback riusciti. V38.1: 156 dispatch nativi completati; benchmark A/B/A 0,8/1,2/1,2 FPS, senza vantaggio causale dimostrato. V39: recuperata una metallib su tre shader ricercati; due artefatti ancora mancanti. Nessun riavvio, ricattura o ricompilazione in questo checkpoint. Stima orientativa della roadmap: 55–60%, non misura di giocabilità. Obiettivo 30 FPS reali, non raggiunto. Risultati locali riportati dallo sviluppatore, non riprodotti indipendentemente. Il codice V39 non è pubblicato con questo aggiornamento.


[English](README.md) · [Roadmap](docs/ROADMAP.md) · [Architettura](docs/ARCHITECTURE.md) · [Validazione](docs/VALIDATION.md)

Progetto sperimentale per sviluppare un backend grafico Metal ARM64 su Apple Silicon, in parallelo a VIctory. L'obiettivo è ridurre progressivamente il lavoro di traduzione D3D12/D3DMetal, preservando compatibilità, stabilità e qualità visiva.

## Aggiornamento del 30 novembre 2026

Il runtime di riferimento ha già raggiunto il free roam. Sul MacBook Pro M1 Max con 32 GB di memoria unificata sono stati verificati quattro dispatch compute sostituiti con il motore ARM64, reinserimento ordinato degli output, condivisione delle fence, connessione XPC persistente e riutilizzo di tre buffer Metal.

- V36.5.3: 4/4 job shadow; 8/8 texture identiche byte per byte rispetto a D3DMetal live.
- V36.6.1: 4/4 writeback completati, mantenendo il dispatch originale.
- V36.7: 4/4 sostituzioni del dispatch originale.
- V36.8.1: 4/4 completamenti con fence condivisa.
- V36.9: motore persistente verificato su quattro job.
- V37: servizio ARM64 e bridge Unix x86-64 multi-pipeline compilati.
- V37.1: integrazione live del producer proposta; risultato ancora da verificare.

## Obiettivi

15 FPS reali (66,67 ms/frame), poi 30 FPS (33,33 ms/frame) e, se tecnicamente fattibile, 60 FPS (16,67 ms/frame). La V36.9 ha riportato circa 3,05 FPS mediani in 12 campioni diagnostici ad alto numero di draw, non a regime. Nessun incremento FPS complessivo è ancora verificato.

L'attuale sostituzione è limitata a quattro job per avvio. Il percorso usa texture IOSurface temporanee e copie GPU; non è un porting ARM64 completo del gioco e non è ancora zero-copy end-to-end.

## Come proseguire

Consultare il [checkpoint](docs/CHECKPOINT.md), la [roadmap](docs/ROADMAP.md) e la [guida di riproduzione](docs/REPRODUCE.md). Le revisioni locali più recenti non sono ancora state sincronizzate integralmente nei sorgenti pubblici: il repository conserva gli snapshot storici e documenta il progresso corrente.

Nessun file del gioco, shader binario estratto o runtime proprietario viene fornito. Usare esclusivamente input ottenuti legalmente e rispettare le licenze dei componenti terzi.

Progetto indipendente, non affiliato a Rockstar Games, Apple o ai maintainer di VIctory.
