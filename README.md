# appnas

Le app di nas, dritte sulla schermata Home del telefono: **[appnas.pages.dev](https://appnas.pages.dev)**

Si aprono dal loro sito e si mettono tra le app con «Aggiungi alla schermata Home»: icona, schermo intero, funzionano senza rete. Niente App Store, niente computer, niente da rinnovare.

| App | Cosa fa | Dove |
|---|---|---|
| SecNas | La Security+ (SY0-801) imparata giocando. Non ufficiale, non legata a CompTIA | [secnas.pages.dev](https://secnas.pages.dev) |

## Aggiungere un'app

Serve una cartella `app/<nome>/` con `app.json` (nome, indirizzo, colore di sfondo, descrizione) e `icona.png` (1024x1024, senza trasparenza). Dopo qualche minuto compare su appnas.pages.dev. Il tasto Installa apre `<indirizzo>#installa`: è l'app a mostrare lì i passi da fare.

## Il guscio nativo

`guscio/App.swift` trasforma la stessa app web in un'app iPhone compilata, e `.github/workflows/costruisci.yml` la costruisce e la prova su un finto iPhone. Serve solo se un giorno si passa da TestFlight o App Store, che chiedono l'account sviluppatore di Apple.

`.github/workflows/schermata-home.yml` invece prova il giro vero in Safari: apre la pagina, aggiunge l'icona, la apre e controlla i progressi, anche senza rete.
