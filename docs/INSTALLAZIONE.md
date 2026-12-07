# Installare l'app per una nuova associazione

Guida per chi installa. Ogni associazione ha **il proprio progetto Supabase** ed è **titolare dei propri dati**: non si condivide mai un database tra associazioni.

> Stato: la parte database è pronta e provata in locale. La personalizzazione del sito (indirizzi, titolo, icone) è ancora manuale, vedi il punto 5.

## Cosa serve
- Un account Supabase intestato all'associazione e un progetto **vuoto** (anche il piano gratuito va bene per iniziare).
- Un computer con `bash`, `python3` e `psql` (pacchetto `postgresql-client`).
- Una copia del codice dell'app (questa cartella).
- Un modo per pubblicare il sito (GitHub Pages, Cloudflare Pages o simili).

## 1. Crea il progetto Supabase
1. Su supabase.com crea un nuovo progetto, scegli una regione europea e una password forte per il database. Conservala nel gestore di password dell'associazione.
2. Annota il **ref** (i 20 caratteri nell'indirizzo del progetto, `https://REF.supabase.co`).
3. In *Project Settings → Database* copia la stringa di connessione (modalità *Direct* o *Session pooler*).

## 2. Lancia l'installazione
```bash
scripts/installa-associazione.sh \
  --db-url 'postgresql://postgres:PASSWORD@db.REF.supabase.co:5432/postgres' --ref REF \
  --nome "Dadi Rotanti" --nome-completo "Associazione Dadi Rotanti APS" \
  --admin-email presidente@esempio.it --app-url https://app.esempio.it \
  --logo logo.svg --colori '#14254a,#2a4785,#f2b134,#f4f6fb' \
  --titolare "Associazione Dadi Rotanti APS, via …, C.F. …, rappresentata da …" \
  --email info@esempio.it --fornitore-sw "Nome di chi fornisce il software" --verifica
```
- `--nome` è il nome breve mostrato nell'intestazione (2-40 caratteri); `--logo` è svg/png/jpg/webp fino a 100 KB (senza logo si crea una sigla colorata); i colori sono primario, secondario, accento, sfondo.
- Lo script usa una sola transazione: se qualcosa va storto non resta nulla a metà. Si può rilanciare senza problemi e **non sovrascrive** quello che l'associazione ha già personalizzato.
- Per vedere l'SQL senza eseguirlo: `--solo-genera install.sql`.
- Alternativa senza la password del database: `--via-api` con la variabile `SUPABASE_ACCESS_TOKEN` (token personale Supabase). Questa modalità non è ancora stata provata su un progetto reale.
- Lo script rifiuta di toccare i progetti di PerGioco (produzione e test). La password e il token non vengono mai stampati.

Cosa crea: tabelle, RLS e policy, funzioni sicure (SECURITY DEFINER con `search_path` fisso), privilegi solo per gli utenti autenticati, il bucket privato delle foto, e i dati minimi (primo superadmin, nome, colori, logo, informativa modello). Nessun dato di altre associazioni.

## 3. Impostazioni di Auth su Supabase
In *Authentication → URL Configuration* imposta *Site URL* sull'indirizzo dell'app (`--app-url`) e aggiungilo agli *Redirect URLs*. Controlla le impostazioni email (mittente, modelli) in italiano.

## 4. Informativa privacy (obbligatorio prima di aprire ai soci)
L'informativa installata è una **bozza modello** con i dati del titolare che hai passato. Falla rivedere dal direttivo (e, se serve, da un consulente) e poi pubblicala da *Altro → Configurazione*. Completa ogni punto tra [PARENTESI QUADRE]: ruolo del fornitore del software, basi giuridiche, tempi di conservazione.

## 5. Il sito dell'app (ancora manuale)
Copia il codice in un repository dell'associazione, poi:
1. `config.js`: metti `supabaseUrl` (`https://REF.supabase.co`) e `supabaseAnonKey` (chiave *publishable/anon* da *Project Settings → API*; è pubblica, **mai** la chiave *secret*). Puoi farti generare il file con `scripts/installa-render.py … --anon-key CHIAVE --config-js config.js`.
2. `index.html`: nella riga `Content-Security-Policy` sostituisci il ref di PerGioco con il tuo (compare due volte); aggiorna `<title>` e `apple-mobile-web-app-title`.
3. `manifest.json` (nome, colori), `CNAME` (o toglilo) e le icone in `icons/` e `img/`.
4. Pubblica, apri l'app e accedi con l'email dell'admin: poiché è già nell'elenco admin, ci si registra senza codice. Poi crea i soci e i loro codici di registrazione.

Ancora fissati su PerGioco nel codice (da rendere configurabili nel prossimo passo): indirizzo `APP_LINK` in `app.js`, testi del benvenuto in `benvenuto.js`, valori predefiniti in `brand.js` e `privacy.js`, `@pergiocoets` in `ig.js`, e il modulo «Antero» (Sfida e Coppa, spenta la Sfida di default).

## 6. Facoltativo
- **Funzioni BGG** (importazione da BoardGameGeek): distribuisci `supabase/functions/bgg-collection` e `bgg-meta` con la CLI Supabase e imposta il segreto con la chiave BGG dell'associazione.
- **Pulizia notturna dei metadati BGG**: va ricreata a mano con `pg_cron` sul nuovo progetto (il job di PerGioco non viene copiato).

## 7. Verifica e aggiornamenti
- Controllo di sicurezza sul nuovo database: `python3 scripts/db-test-sicurezza.py --db-url '…'` (deve dare tutto verde).
- Prova locale completa senza Supabase: `scripts/test-installazione.sh`.
- `supabase/install/schema.sql` è generato dal database di test con `scripts/genera-schema-install.py`; non va modificato a mano. Gli aggiornamenti per un'associazione già installata richiederanno migrazioni dedicate (non ancora previste).
