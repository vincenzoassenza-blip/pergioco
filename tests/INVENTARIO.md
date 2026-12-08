# Inventario dei test (02/12/2026)

Tempi della colonna = esecuzione singola in sequenza (prima del lanciatore parallelo). Suite completa: 845 s in sequenza → 137 s con 6 corsie, poi 2–4 s in meno dopo le attese per condizione (v41.8-giochi 41→4 s, v41.8.1 50→15 s, v41.14-config 53→35 s).

Verdetti: UTILE = verifica comportamento o sicurezza attuale; AGGIORNATO/RIMOSSO/NUOVO = modificato in questo lavoro.
I controlli di versione/pin (APP_VERSION, ?v=, cache SW) sono stati tolti dai singoli test e uniti in `invariants.test.js` (35 file toccati).
Confronto riga per riga dei test che sembravano sovrapporsi (nessun vero duplicato da unire o togliere, coprono cose diverse):

- **v41.7-header / v41.13.1-header (+ unit):** la v41.7 controlla colori, logo, XSS della testata e i valori non validi; la v41.13.1 controlla il menu dell'avatar, il cambio modalità e il cerchio della foto. Si incrociano solo su «Esci/modalità fuori dalla barra» e «Profilo dal menu».
- **v40.5.1 / v41.8.1-noflash:** la v40.5.1 cerca elementi precisi della vecchia pagina Giochi e prova anche con la cache del service worker; la v41.8.1-noflash controlla che, passando da una scheda all'altra, non compaia un fotogramma col layout precedente (tutte le schede, socio e staff).
- **v40.5 / v41.8-giochi:** filtri, copertine e XSS dei nomi vs striscia «Oggi», testi dalla config e tavolo pieno.
- **v40.6 / v41.13.3-agenda:** elenco per giorno, Siediti e foglio «Apri un tavolo» vs schede compatte, menu ⋯ e tendina Tipo.
- **v40.1b / v40.3:** Classifica XP richiudibile e paginazione vs statistiche admin in fondo e freccia unica.
- **v39.2 / fab-giochi:** «Apri un tavolo» in Agenda per tutti i soci vs «Aggiungi un gioco» solo staff e aree da 44 px.
- **v41.12.1-foto / v41.23-foto:** validazione del percorso e migrazione vs URL firmati, EXIF e cache.
- **unità dei sondaggi (v41.13, 13.2, 14.4, 14.5):** ogni file verifica una correzione SQL diversa, non si ripetono.
- **v41.8.1.test.js / v41.8-giochi:** un punto in comune (la striscia «Oggi»); il resto della v41.8.1 è Agenda per giorno, data in Partita, Record, livello e ricerca dei codici.

Togliiti i controlli sul numero di versione rimasti in v40.4, v40.5 e v40.5.1 (già coperti da `invariants.test.js`).

| Test | Tipo | Tempo (s) | Cosa verifica | Verdetto |
|---|---|---|---|---|
| anteprima-ui-sondaggi-desideri-sfida-unit.test.js | unit | 0.0 | node tests/anteprima-ui-sondaggi-desideri-sfida-unit.test.js | UTILE |
| errori.test.js | unit | 0.0 | node tests/errori.test.js — mappa errori -> codici, contesto, anonimizzazione | UTILE |
| fab-giochi.test.js | unit | 0.0 | node tests/fab-giochi.test.js — v41.24 (B): niente «+» flottante nei Giochi; «Aggiungi un gioco» è la scheda i | UTILE |
| invariants.test.js | unit | — | node tests/invariants.test.js — controlli GLOBALI che prima erano ripetuti (e fragili, con numeri di versione  | NUOVO — unisce i controlli di versione/pin/SW/ordine script/sintassi ripetuti in ~35 test |
| paste-login.test.js | browser | 8.6 | const P=n=>n+(+process.env.PGT_BASE//0); // porta spostata dal lanciatore per girare in parallelo (PGT_BASE=0  | UTILE |
| picker.test.js | unit | 0.0 | node tests/picker.test.js — selettore giochi v38.2: ricerca, scorciatoie, escape, sincronizzazione del <select | UTILE |
| v39.1.test.js | browser | 34.9 | node tests/v39.1.test.js — richiede: python3 -m http.server 8799 (dalla cartella dell'app) | UTILE |
| v39.2.test.js | unit | 0.0 | node tests/v39.2.test.js — pulsante Apri un tavolo (tutti i soci) e riga Instagram allineata | UTILE |
| v39.test.js | unit | 0.0 | node tests/v39.test.js — v39.0: avvisi morbidi, link unici, ordinamento recenti, testi e versioni | UTILE |
| v40.1.test.js | unit | 0.0 | node tests/v40.1.test.js — data "oggi" in ora di Roma | UTILE |
| v40.1b.test.js | browser | 9.6 | node tests/v40.1b.test.js — Record: tutte le sezioni richiudibili con freccia, Classifica XP compresa | UTILE |
| v40.3.test.js | browser | 10.1 | node tests/v40.3.test.js — Record: numeri/statistiche admin in fondo, freccia unica in tutta l'app | UTILE |
| v40.4.test.js | browser | 5.3 | node tests/v40.4.test.js — riquadro Sfida equilibrata in Partita | UTILE (pulito il controllo sul numero di versione) |
| v40.5.1.test.js | browser | 17.7 | node tests/v40.5.1.test.js — Giochi: nessun frame con la vecchia schermata (prima del paint la pagina è già Pr | UTILE — non è un duplicato di v41.8.1-noflash (sonde diverse); pulito il numero di versione |
| v40.5.test.js | browser | 7.5 | node tests/v40.5.test.js — pagina Giochi «Proposta A»: ricerca + Filtri unico, titolo collezione, copertine, c | UTILE (pulito il controllo sul numero di versione, già in invariants) |
| v40.6.test.js | browser | 14.8 | node tests/v40.6.test.js — Agenda «elenco per giorno» (anteprima): giorni, gruppi, Siediti, foglio +, extra ho | UTILE |
| v40.test.js | browser | 13.8 | node tests/v40.test.js — v40 UX più leggera (statico + browser con dati finti; serve http.server su :8799) | UTILE |
| v41.1-testi.test.js | browser | 6.7 | node tests/v41.1-testi.test.js — A3: Testi avanzati (sostituzioni, validazione, UI, permessi, XSS) | UTILE |
| v41.1.test.js | browser | 16.5 | node tests/v41.1.test.js — v41.1 A2: moduli configurabili (Coppa, Sfida, Libri), niente «ludoteca», colori da  | UTILE |
| v41.10-bgg-api-unit.test.js | unit | 0.0 | #!/usr/bin/env node | UTILE |
| v41.10.2-bgg-user-unit.test.js | unit | 0.0 | #!/usr/bin/env node | UTILE |
| v41.10.2-bgg-user.test.js | browser | 15.6 | node tests/v41.10.2-bgg-user.test.js — verifica username + chip + logo | UTILE |
| v41.11-tavoli-unit.test.js | unit | 0.0 | #!/usr/bin/env node | UTILE |
| v41.11-tavoli.test.js | browser | 15.2 | node tests/v41.11-tavoli.test.js — anteprima tipi tavolo (porta 8811) | UTILE |
| v41.11.1-tavoli-unit.test.js | unit | 0.0 | #!/usr/bin/env node | UTILE |
| v41.11.1-tavoli.test.js | browser | 17.5 | node tests/v41.11.1-tavoli.test.js — anteprima v41.11.1 (porta 8812) | UTILE |
| v41.12-gdr-unit.test.js | unit | 0.0 | #!/usr/bin/env node | UTILE |
| v41.12-gdr.test.js | browser | 21.2 | node tests/v41.12-gdr.test.js — anteprima v41.12 (porta 8813) | UTILE |
| v41.12.1-foto-unit.test.js | unit | 0.0 | node tests/v41.12.2-foto-unit.test.js | UTILE |
| v41.12.1-foto.test.js | browser | 20.6 | node tests/v41.12.2-foto.test.js — foto profilo in barra e in modifica (porta 8814) | UTILE |
| v41.13-sondaggi-unit.test.js | unit | 0.1 | node tests/v41.13-sondaggi-unit.test.js | UTILE |
| v41.13-sondaggi.test.js | browser | 10.7 | node tests/v41.13-sondaggi.test.js — anteprima locale (porta 8815) | UTILE |
| v41.13.1-header-unit.test.js | unit | 0.0 | node tests/v41.13.1-header-unit.test.js | UTILE |
| v41.13.1-header.test.js | browser | 9.8 | node tests/v41.13.1-header.test.js — menu avatar, modalità, cerchio (porta 8831) | UTILE — complementare a v41.7-header |
| v41.13.2-sondaggi-unit.test.js | unit | 0.0 | node tests/v41.13.2-sondaggi-unit.test.js | UTILE |
| v41.13.2-sondaggi.test.js | browser | 10.1 | node tests/v41.13.2-sondaggi.test.js — tab solo in adminMode se non c'è un attivo (porta 8832) | UTILE |
| v41.13.3-agenda-unit.test.js | unit | 0.0 | node tests/v41.13.3-agenda-unit.test.js | UTILE |
| v41.13.3-agenda.test.js | browser | 11.5 | node tests/v41.13.3-agenda.test.js — schede Agenda compatte a 412px (porta 8835) | UTILE |
| v41.14-config-unit.test.js | unit | 0.0 | node tests/v41.14-config-unit.test.js | UTILE |
| v41.14-config.test.js | browser | 51.9 | node tests/v41.14-config.test.js — Configurazione v41.14 a 412px + stessi app_settings di v41.13.3 (porte 8837 | AGGIORNATO — v41.13.3 ricostruita da git; attese per condizione (53 s → 35 s) |
| v41.14-password-unit.test.js | unit | 0.0 | node tests/v41.14-password-unit.test.js — validazione e changePassword (senza stampare password) | UTILE |
| v41.14-password.test.js | browser | 6.0 | node tests/v41.14-password.test.js — Cambia password nel Profilo collegato, 412×915 | UTILE |
| v41.14-tavolo-testo-unit.test.js | unit | 0.0 | node tests/v41.14-tavolo-testo-unit.test.js | UTILE |
| v41.14-tavolo-testo.test.js | browser | 7.4 | node tests/v41.14-tavolo-testo.test.js — socio in modalità utente, testo libero tavolo | UTILE |
| v41.14.2-rpg-search-unit.test.js | unit | 0.0 | #!/usr/bin/env node | UTILE |
| v41.14.3-host-miepartite-unit.test.js | unit | 0.0 | node tests/v41.14.3-host-miepartite-unit.test.js — blocco leave del creatore + filtri «Le mie partite» | UTILE |
| v41.14.3-host-non-lascia.test.js | browser | 6.9 | node tests/v41.14.3-host-non-lascia.test.js — il socio creatore non lascia il tavolo; può annullarlo | UTILE |
| v41.14.3-mie-partite.test.js | browser | 14.6 | node tests/v41.14.3-mie-partite.test.js — elenco «Le mie partite» dal Profilo, 412×915 | UTILE |
| v41.14.4-sondaggi-unit.test.js | unit | 0.0 | node tests/v41.14.4-sondaggi-unit.test.js | UTILE |
| v41.14.5-sondaggi-unit.test.js | unit | 0.0 | node tests/v41.14.5-sondaggi-unit.test.js | UTILE |
| v41.15-gdr-unit.test.js | unit | 0.0 | #!/usr/bin/env node | UTILE |
| v41.16-unit.test.js | unit | 0.0 | #!/usr/bin/env node | UTILE |
| v41.16.1.test.js | browser | 3.9 | node tests/v41.16.1.test.js — assegnazione ricompense su mobile (tocco, ricerca, RPC) | UTILE |
| v41.16.test.js | browser | 2.5 | node tests/v41.16.test.js — Più vittorie in scheda gioco, filtro Sospesi, sezione Ricompense | UTILE |
| v41.17-sql.test.js | unit | 0.0 | node tests/v41.17-sql.test.js — verifica SQL dei blocchi DB (file migrazione; self-test live dopo il deploy) | UTILE |
| v41.17-unit.test.js | unit | 0.0 | node tests/v41.17-unit.test.js — regole di accesso, Past President, lucchetto admin | UTILE |
| v41.17.1.test.js | browser | 5.5 | node tests/v41.17.1.test.js — riquadro «Le tue ricompense» del profilo chiudibile come gli altri | UTILE |
| v41.17.test.js | browser | 11.4 | node tests/v41.17.test.js — accesso mobile 390x844: quota, disattivato, sospeso, staff, lucchetto admin | UTILE |
| v41.18-unit.test.js | unit | 0.0 | node tests/v41.18-unit.test.js — moderatori e admin collegati al socio, riconoscimento per user_id | UTILE |
| v41.18.2-elimina-unit.test.js | unit | 0.0 | node tests/v41.18.2-elimina-unit.test.js — elimina/nascondi gioco (solo admin) | UTILE |
| v41.18.2-elimina.test.js | browser | 26.1 | node tests/v41.18.2-elimina.test.js — tasto Elimina gioco: solo admin, conferma, nascondi/elimina | UTILE |
| v41.18.3-mostra-unit.test.js | unit | 0.0 | node tests/v41.18.3-mostra-unit.test.js — tasto Mostra password in registrazione, accesso, reset e Profilo | UTILE |
| v41.18.3-mostra.test.js | browser | 11.4 | node tests/v41.18.3-mostra.test.js — incolla password complessa e Mostra password (mobile) | UTILE |
| v41.18.test.js | browser | 7.9 | node tests/v41.18.test.js — scheda Moderatori: nome del socio, stati, Admin in sola lettura, XSS | UTILE |
| v41.19-bp1-unit.test.js | unit | 0.0 | node tests/v41.19-bp1-unit.test.js — Superadmin e correzioni soci (test only) | UTILE |
| v41.2-partita.test.js | browser | 8.4 | node tests/v41.2-partita.test.js — v41.2: pagina Partita secondo il mockup approvato | UTILE |
| v41.20-link.test.js | browser | 15.2 | node tests/v41.20-link.test.js — nomi cliccabili (gioco, socio, serata, evento) e rotte con Indietro | UTILE |
| v41.21-ux-privacy.test.js | browser | 3.3 | node tests/v41.21-ux-privacy.test.js — ritocchi UX e informativa privacy (testo sorgente + una schermata) | UTILE |
| v41.21.1-ricompense-sync.test.js | unit | 0.0 | node tests/v41.21.1-ricompense-sync.test.js | UTILE |
| v41.22-esito-unit.test.js | unit | 0.1 | node tests/v41.22-esito-unit.test.js | UTILE |
| v41.22-esito.test.js | browser | 12.2 | node tests/v41.22-esito.test.js — registrazione partita solo vittoria/sconfitta | UTILE |
| v41.22.1-expl-tavolo-unit.test.js | unit | 0.0 | node tests/v41.22.1-expl-tavolo-unit.test.js | UTILE |
| v41.22.1-expl-tavolo.test.js | browser | 11.6 | node tests/v41.22.1-expl-tavolo.test.js — campo spiegatore quando si registra dal tavolo | UTILE |
| v41.22.2-squadre-unit.test.js | unit | 0.0 | node tests/v41.22.2-squadre-unit.test.js | UTILE |
| v41.22.2-squadre.test.js | browser | 17.3 | node tests/v41.22.2-squadre.test.js — registrazione partita a squadre | UTILE |
| v41.22.3-dettaglio-unit.test.js | unit | 0.0 | node tests/v41.22.3-dettaglio-unit.test.js | UTILE |
| v41.22.3-dettaglio.test.js | browser | 4.6 | node tests/v41.22.3-dettaglio.test.js — aprire il dettaglio da elenco, profilo e record/gioco | UTILE |
| v41.22.4-storico-unit.test.js | unit | 0.0 | node tests/v41.22.4-storico-unit.test.js | UTILE |
| v41.22.5-expl-mod-unit.test.js | unit | 0.0 | node tests/v41.22.5-expl-mod-unit.test.js | UTILE |
| v41.22.5-expl-mod.test.js | browser | 16.6 | node tests/v41.22.5-expl-mod.test.js — i moderatori indicano chi ha spiegato, in registrazione | UTILE |
| v41.23-foto.test.js | browser | 1.9 | node tests/v41.23-foto.test.js — BP-13 foto profilo private: URL firmati in cache, niente EXIF, nomi nuovi, pu | UTILE |
| v41.23-nav-stasera.test.js | browser | 35.0 | node tests/v41.23-nav-stasera.test.js — BP-16 barra a 5 schede, menu avatar, avviso, vecchi link, «Stasera»; B | UTILE |
| v41.23-tessera-ui.test.js | browser | 5.3 | node tests/v41.23-tessera-ui.test.js — grafica tessera a 360px, contrasto WCAG AA, screenshot | UTILE |
| v41.23-unit.test.js | unit | 0.0 | node tests/v41.23-unit.test.js — v41.23: BP-13 foto private, BP-14 benvenuto e tessera, BP-16 barra a 5 schede | UTILE |
| v41.24-grafica-unit.test.js | unit | 0.0 | node tests/v41.24-grafica-unit.test.js — versione B grafica: «Nome C.», scheda tavolo, token | UTILE |
| v41.3-profilo.test.js | browser | 24.4 | node tests/v41.3-profilo.test.js — v41.3: pagina Profilo secondo il mockup approvato (7 punti) | UTILE |
| v41.4-community.test.js | browser | 16.3 | node tests/v41.4-community.test.js — v41.4: pagina Community secondo il mockup approvato | UTILE |
| v41.5-classifica.test.js | browser | 26.5 | node tests/v41.5-classifica.test.js — v41.5: Classifica (tab Record) secondo il mockup approvato, punti 1-6 | UTILE |
| v41.6-altro.test.js | browser | 16.5 | node tests/v41.6-altro.test.js — v41.6: Altro (socio) / Gestione (staff) secondo i mockup approvati, punti 1-7 | UTILE |
| v41.7-header.test.js | browser | 16.8 | node tests/v41.7-header.test.js — v41.7: barra in alto, variante A (gradiente e filo dalla config, logo, nome  | UTILE — complementare a v41.13.1-header (testata/XSS vs menu avatar) |
| v41.8-giochi.test.js | browser | 40.8 | node tests/v41.8-giochi.test.js — v41.8 Giochi: striscia Oggi (solo numeri) e Ordina nel titolo | AGGIORNATO — attese fisse sostituite da attese per condizione (41 s → 4 s) |
| v41.8.1-noflash.test.js | browser | 51.0 | node tests/v41.8.1-noflash.test.js — il layout vecchio non deve mai essere visibile (Record, Profilo, Communit | AGGIORNATO — attese per condizione; complementare a v40.5.1 |
| v41.8.1.test.js | browser | 49.0 | node tests/v41.8.1.test.js — v41.8.1: Agenda per giorno, data Partita una volta, Record uniforme, livello nel  | AGGIORNATO — attese fisse sostituite da attese per condizione (50 s → 15 s) |
| v41.9-import-bgg.test.js | browser | 23.6 | node tests/v41.9-import-bgg.test.js — v41.9 Import BGG (CSV client-side, solo admin) | UTILE |
| v41.9.1-gestione-unit.test.js | unit | 0.0 | Solo Node, nessun browser/rete/DB. Dati illustrativi. | UTILE |
| v41.test.js | browser | 9.9 | node tests/v41.test.js — v41 A1: configurazione associazione (brand) da app_settings, fallback, XSS, solo staf | UTILE |

## Prove sul database di TEST (fuori da test-all.sh, `scripts/test-db.sh`)
- db-test-v41.23.py — RLS/foto/tessera/«Ci sono» (transazione annullata) — AGGIORNATO (stato tessera dipendente dai dati) — 19/19
- db-test-v41.24.py — members_directory: socio/staff/anon/omonimi (transazione annullata) — UTILE — 9/9
- db-test-sicurezza.py — NUOVO, sola lettura: search_path, anon, RLS, require_privacy_ok, members_directory — 6/6
