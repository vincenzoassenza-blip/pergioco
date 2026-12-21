# Aggiornamenti numerati del database

Cartella degli aggiornamenti del database per le associazioni che hanno già installato l'app.
Oggi contiene solo il primo passo (registro e punto di partenza). Lo script che li applica verrà dopo.

## Nomi
- Un file per aggiornamento: `NNNN_descrizione.sql` (4 cifre, poi minuscole, cifre e `_`), es. `0001_registro_aggiornamenti.sql`.
- Numerazione continua da 0001, senza buchi e senza doppioni. Un file pubblicato non si rinomina e non si modifica più:
  per correggere si aggiunge un nuovo numero.

## Regole
1. **Generico**: niente dati, nomi, indirizzi, domini, email o riferimenti di progetto di una singola associazione.
   I valori propri dell'associazione stanno solo in `config.js` e nelle impostazioni del database.
2. **Mai dati**: solo struttura (tabelle, funzioni, vincoli, policy, privilegi). Nessun `insert`/`update`/`delete` di dati
   dell'associazione, tranne la riga del registro stesso.
   Eccezione ammessa (dalla `0005`): righe di catalogo **generiche e fisse** che servono a una funzione dell'app
   (es. i 4 livelli donatore `donatore-1…4`) NON si inseriscono nel file. Le crea o riallinea la funzione che le usa,
   al primo uso e nella stessa transazione (`insert … on conflict (id) do update`): un'installazione nuova resta senza
   righe finché lo staff non usa la funzione e un aggiornamento non scrive mai nelle tabelle dei dati.
3. **Idempotente dove possibile**: `if not exists`, `create or replace`, `drop … if exists`, `on conflict do nothing`.
4. **Transazionale**: ogni file gira dentro UNA transazione (`begin … commit`), insieme alla riga che lo registra.
   Se qualcosa fallisce non resta niente a metà. Niente comandi che non possono stare in una transazione
   (es. `create index concurrently`).
5. **Sicurezza come sempre**: RLS attiva, anon revocato, privilegi solo dove servono, funzioni SECURITY DEFINER con
   `search_path` fisso.
6. Dopo ogni aggiornamento che cambia la struttura, aggiornare anche `supabase/install/schema.sql`, così una nuova
   installazione parte già aggiornata.

## Registro: `public.aggiornamenti_applicati`
Una riga per aggiornamento applicato: `numero` (chiave), `nome` (nome del file), `checksum`, `applicato_il`, `applicato_da`.
- RLS attiva e nessuna policy; nessun privilegio per `public`, `anon` e `authenticated`. L'app non la legge e non la scrive:
  la usano solo gli script di aggiornamento tramite l'API di gestione.
- `checksum` = sha256 esadecimale minuscolo del file. Per `0001`, che contiene il proprio checksum, si calcola con quel
  valore sostituito da 64 zeri.
- Il `checksum` serve in futuro a scoprire se un file già applicato è stato cambiato.

## Punto di partenza («baseline»)
- Lo schema attuale consolidato (`supabase/install/schema.sql`, aggiornato fino alla v41.27.3; v41.27.4 e v41.27.5 non
  hanno cambiato il database) è il punto di partenza.
- `0001` crea il registro e segna se stesso come applicato (`applicato_da = 'baseline'`). Le installazioni esistenti
  ricevono `0001` come primo aggiornamento.
- Le nuove installazioni ricevono il registro già creato e con `0001` già segnato, perché lo stesso testo di `0001` è
  aggiunto in fondo a `supabase/install/schema.sql`. Gli aggiornamenti successivi partiranno da `0002`.
