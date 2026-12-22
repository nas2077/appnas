# appnas

Le app di nas, da installare sull'iPhone senza App Store. Si parte da qui: **[appnas.pages.dev](https://appnas.pages.dev)**

GitHub le costruisce, le prova su un finto iPhone e le mette nel negozio. Le installa [SideStore](https://sidestore.io) (o AltStore), che è gratis e usa il tuo Apple ID.

| App | Cosa fa | Nel browser |
|---|---|---|
| SecNas | La Security+ (SY0-801) imparata giocando. Non ufficiale, non legata a CompTIA | [secnas.pages.dev](https://secnas.pages.dev) |

## Aggiungere un'app

Qualsiasi app web con indirizzo `https` può entrare. Serve una cartella `app/<nome>/` con:

- `app.json`: nome, indirizzo, colore di sfondo, descrizione (copia quello di `secnas`);
- `icona.png`: 1024x1024, senza trasparenza;
- `prova.js`, se vuoi che venga provata da sola prima di uscire.

Al resto pensa `.github/workflows/costruisci.yml`: dopo qualche minuto l'app è nel negozio. Il contenuto resta sul sito, quindi si aggiorna senza reinstallare niente.

## Da sapere

- Con un Apple ID gratuito si tengono 3 app installate, SideStore compreso, e vanno rinnovate ogni 7 giorni. SideStore lo fa da solo.
- L'app funziona senza rete se il sito lo prevede (service worker): il guscio in `guscio/App.swift` lo permette.
