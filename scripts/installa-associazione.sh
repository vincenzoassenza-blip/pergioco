#!/usr/bin/env bash
# Installa il database di UNA nuova associazione su un progetto Supabase VUOTO (creato da te, uno per associazione).
# Crea tabelle, vincoli, RLS, funzioni (SECURITY DEFINER, search_path fisso), privilegi (solo authenticated; anon solo dove voluto),
# trigger, bucket delle foto, e i dati iniziali minimi (nome, colori, logo, primo admin, informativa-modello). Nessun dato di PerGioco.
# Idempotente: si può rilanciare senza errori e senza toccare i dati già presenti.
#
# Uso (consigliato, con la stringa di connessione del database dell'associazione):
#   scripts/installa-associazione.sh --db-url 'postgresql://postgres:PASSWORD@db.REF.supabase.co:5432/postgres' --ref REF \
#       --nome "Dadi Rotanti" --nome-completo "Associazione Dadi Rotanti APS" --admin-email presidente@esempio.it \
#       --app-url https://app.esempio.it --logo logo.svg --colori '#14254a,#2a4785,#f2b134,#f4f6fb' \
#       --titolare "Associazione Dadi Rotanti APS, via …, C.F. …" --email info@esempio.it
# Alternativa senza password del database (token personale Supabase dell'associazione, variabile SUPABASE_ACCESS_TOKEN):
#   scripts/installa-associazione.sh --via-api --ref REF …altri parametri uguali…
# Per solo generare l'SQL senza eseguirlo:  … --solo-genera /percorso/install.sql
# Altre opzioni: --verifica (esegue i controlli di sicurezza a fine installazione). Il SITO (config.js, icone…) si crea con scripts/crea-sito-associazione.py.
# La password e il token non vengono mai stampati.
set -euo pipefail
cd "$(dirname "$0")/.."
DBURL=""; REF=""; VIA_API=0; GENERA=""; VERIFICA=0; ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --db-url) DBURL="$2"; shift 2;;
    --ref) REF="$2"; ARGS+=(--ref "$2"); shift 2;;
    --via-api) VIA_API=1; shift;;
    --solo-genera) GENERA="$2"; shift 2;;
    --verifica) VERIFICA=1; shift;;
    -h|--help) sed -n '2,16p' "$0"; exit 0;;
    *) ARGS+=("$1"); shift;;
  esac
done
[ -n "$REF" ] || { echo "ERRORE: manca --ref (i 20 caratteri dell'indirizzo del progetto Supabase)"; exit 2; }
for bloccato in egmrtcezrjyoynlhknpz oosqsjbtlixufqscdwou; do
  case "$DBURL$REF" in *$bloccato*) echo "ERRORE: quel progetto è di PerGioco (produzione/test): questo script non lo tocca."; exit 2;; esac
done
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
SQL="$TMP/install.sql"
python3 scripts/installa-render.py "${ARGS[@]}" --out "$SQL"
if [ -n "$GENERA" ]; then cp "$SQL" "$GENERA"; echo "SQL generato in $GENERA (non eseguito)."; exit 0; fi
if [ "$VIA_API" = 1 ]; then
  . scripts/lib-supabase-token.sh
  [ -n "${SUPABASE_ACCESS_TOKEN:-}" ] || { echo "ERRORE: manca SUPABASE_ACCESS_TOKEN"; exit 2; }
  python3 - "$REF" "$SQL" <<'PY'
import json, os, sys, urllib.request, urllib.error
ref, f = sys.argv[1], sys.argv[2]
assert ref not in ('egmrtcezrjyoynlhknpz', 'oosqsjbtlixufqscdwou')
req = urllib.request.Request(f'https://api.supabase.com/v1/projects/{ref}/database/query', data=json.dumps({'query': open(f).read()}).encode(), method='POST',
    headers={'Authorization': 'Bearer ' + os.environ['SUPABASE_ACCESS_TOKEN'], 'Content-Type': 'application/json', 'User-Agent': 'pergioco-installer/1'})
try: urllib.request.urlopen(req, timeout=300).read()
except urllib.error.HTTPError as e: sys.exit('ERRORE: la API ha risposto %s: %s' % (e.code, e.read().decode()[:400]))
print('Installazione eseguita via API.')
PY
else
  [ -n "$DBURL" ] || { echo "ERRORE: indica --db-url (oppure --via-api, oppure --solo-genera FILE)"; exit 2; }
  command -v psql >/dev/null || { echo "ERRORE: serve psql (pacchetto postgresql-client)"; exit 2; }
  # una sola transazione: se qualcosa non va non resta nulla a metà
  psql "$DBURL" -q --single-transaction -v ON_ERROR_STOP=1 -f "$SQL"
  echo "Installazione eseguita."
fi
if [ "$VERIFICA" = 1 ] && [ -n "$DBURL" ]; then python3 scripts/db-test-sicurezza.py --db-url "$DBURL"; fi
echo "Prossimi passi: vedi docs/INSTALLAZIONE.md (impostazioni di Auth, indirizzo dell'app, primo accesso dell'admin)."
echo "Funzioni BGG (facoltative): imposta il segreto ALLOWED_ORIGINS con l'indirizzo del sito dell'associazione (docs/INSTALLAZIONE.md, punto 6)."
