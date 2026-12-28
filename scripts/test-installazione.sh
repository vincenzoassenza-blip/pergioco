#!/usr/bin/env bash
# Prova LOCALE dell'installazione di una nuova associazione (nessuna rete, nessun progetto Supabase, nessun dato reale).
# Avvia un Postgres usa-e-getta con i ruoli/schemi minimi di Supabase emulati e verifica:
#   1) installazione su database vuoto; 2) seconda installazione senza errori e senza toccare i dati;
#   3) controllo di sicurezza (scripts/db-test-sicurezza.py); 4) prove funzionali (anon, primo admin, codice socio, consenso privacy);
#   5) nessun dato di PerGioco/personale nei file di installazione e nel database appena installato.
# Uso: scripts/test-installazione.sh
set -uo pipefail
cd "$(dirname "$0")/.."
. scripts/lib-pg-locale.sh
pgl_start || exit 2
DB=pg_install_test; REF=abcdefghijklmnopqrst
URL="postgresql://postgres@/$DB?host=$PGL_SOCK&port=$PGL_PORT"
OK=0; N=0
chk() { N=$((N+1)); if [ "$2" = 0 ]; then OK=$((OK+1)); else echo "FAIL: $1"; fi; }
sql() { psql -d "$DB" -qAt -v ON_ERROR_STOP=1 "$@"; }
# come utente: $1=uuid $2=email $3=sql  (ruolo authenticated, claim JWT come su Supabase)
as_auth() { psql -d "$DB" -qAt -v ON_ERROR_STOP=1 2>&1 <<SQLEOF
begin; set local role authenticated;
\\o /dev/null
select set_config('request.jwt.claims','{"sub":"$1","email":"$2","role":"authenticated"}',true);
\\o
$3;
rollback;
SQLEOF
}
as_auth_iss() { psql -d "$DB" -qAt -v ON_ERROR_STOP=1 2>&1 <<SQLEOF
begin; set local role authenticated;
\\o /dev/null
select set_config('request.jwt.claims','{"sub":"$1","iss":"$2","role":"authenticated"}',true);
\\o
$3;
rollback;
SQLEOF
}
as_anon() { psql -d "$DB" -qAt -v ON_ERROR_STOP=1 -c "begin; set local role anon" -c "$1" -c "rollback" 2>&1; }
INST=(scripts/installa-associazione.sh --db-url "$URL" --ref $REF --nome "Dadi Rotanti" --nome-completo "Associazione Dadi Rotanti APS"
      --citta Torino --admin-email Presidente@Esempio.IT --email info@esempio.it --titolare "Associazione Dadi Rotanti APS, sede in via Prova 1, Torino" --fornitore-sw "Fornitore Prova")

echo "== 1) installazione su database vuoto"
pgl_reset_db $DB
"${INST[@]}" >/tmp/inst1.log 2>&1; chk "prima installazione" $?
echo "== 2) seconda installazione (idempotenza) + dati preservati"
sql -c "update app_settings set value = jsonb_set(value,'{nome}','\"Nome Cambiato\"') where key='brand'" >/dev/null
"${INST[@]}" >/tmp/inst2.log 2>&1; chk "seconda installazione senza errori" $?
[ "$(sql -c "select value->>'nome' from app_settings where key='brand'")" = "Nome Cambiato" ]; chk "il rilancio non sovrascrive le impostazioni già presenti" $?
[ "$(sql -c "select count(*) from public.admins")" = 1 ]; chk "un solo admin dopo due installazioni" $?
grep -qi "error\|errore" /tmp/inst1.log /tmp/inst2.log; [ $? -ne 0 ]; chk "nessun errore nei log" $?
echo "== 3) controllo di sicurezza sul database installato"
O=$(python3 scripts/db-test-sicurezza.py --db-url "$URL"); R=$?; echo "$O" | grep -v '^NOTA'; chk "db-test-sicurezza" $R
echo "== 4) prove funzionali"
O=$(as_anon "select public.privacy_testo()->>'in_vigore'"); echo "$O" | grep -q true; chk "anon legge l'informativa (privacy_testo)" $?
O=$(as_anon "select count(*) from public.members"); echo "$O" | grep -qi "permission denied"; chk "anon non legge la tabella soci" $?
O=$(as_anon "select public.members_directory()"); echo "$O" | grep -qi "permission denied"; chk "anon non esegue members_directory" $?
O=$(sql -c "insert into auth.users(email, raw_user_meta_data) values ('a@a.it', '{}')" 2>&1); echo "$O" | grep -q "Codice non valido"; chk "registrazione senza codice rifiutata" $?
ADM=$(sql -c "insert into auth.users(email, raw_user_meta_data) values ('presidente@esempio.it', '{}') returning id"); [ -n "$ADM" ]; chk "il primo admin si registra senza codice (email in admins, maiuscole ignorate)" $?
O=$(as_auth "$ADM" presidente@esempio.it "select public.is_admin(), public.is_staff()"); [ "$O" = "t|t" ]; chk "il primo admin è admin/staff" $?
O=$(as_auth "$ADM" presidente@esempio.it "select public.wrapped_set(true, 2026)"); echo "$O" | grep -qi "informativa"; chk "scrittura bloccata finché non accetta l'informativa (require_privacy_ok)" $?
O=$(as_auth "$ADM" presidente@esempio.it "select public.privacy_accept()->>'ok'" ); echo "$O" | grep -q true; chk "privacy_accept" $?
sql -c "insert into privacy_consents(user_id, version) values ('$ADM', '1')" >/dev/null 2>&1
O=$(as_auth "$ADM" presidente@esempio.it "select public.wrapped_set(true, 2026) is not null"); echo "$O" | grep -qiv "informativa"; chk "dopo il consenso la scrittura passa il controllo privacy" $?
# photo_url_valid: nessun ref scritto nel codice; vale solo per il progetto del token (iss)
UID1=11111111-2222-3333-4444-555555555555
PU="https://$REF.supabase.co/storage/v1/object/public/profile-photos/$UID1/avatar.webp"
PU2="https://zzzzzzzzzzzzzzzzzzzz.supabase.co/storage/v1/object/public/profile-photos/$UID1/avatar.webp"
O=$(as_auth_iss "$UID1" "https://$REF.supabase.co/auth/v1" "select public.photo_url_valid('$PU','$UID1'::uuid), public.photo_url_valid('$PU2','$UID1'::uuid)")
[ "$O" = "t|f" ]; chk "photo_url_valid: sì per questo progetto, no per un altro ref («$O»)" $?
# codice socio
sql -c "insert into members(id, nome, cognome) values ('m1','Mario','Rossi'),('m2','Mario','Rosa'); insert into member_codes(member_id, code) values ('m1','ABCD1234')" >/dev/null; chk "socio e codice di prova" $?
U1=$(sql -c "insert into auth.users(email, raw_user_meta_data) values ('mario@x.it', '{\"code\":\"ABCD1234\"}') returning id"); [ -n "$U1" ]; chk "registrazione di un socio con codice" $?
[ "$(sql -c "select user_id::text from members where id='m1'")" = "$U1" ]; chk "il codice collega l'account al socio" $?
O=$(sql -c "insert into auth.users(email, raw_user_meta_data) values ('mario2@x.it', '{\"code\":\"ABCD1234\"}')" 2>&1); echo "$O" | grep -q "Codice non valido"; chk "il codice non si riusa" $?
O=$(as_auth "$U1" mario@x.it "select cognome from public.members_directory() where id='m2'"); [ "$O" = "Ros." ] || [ "$O" = "Rosa" ] ; chk "socio normale: members_directory accorcia i cognomi omonimi («$O»)" $?
O=$(as_auth "$ADM" presidente@esempio.it "select cognome from public.members_directory() where id='m2'"); [ "$O" = "Rosa" ]; chk "staff: cognome intero" $?
sql -c "insert into privacy_consents(user_id, version) values ('$U1', '1')" >/dev/null 2>&1
O=$(as_auth "$U1" mario@x.it "select public.wrapped_set(true, 2026)"); echo "$O" | grep -q "Solo lo staff"; chk "un socio non è admin (wrapped_set rifiutata)" $?
echo "== 5) nessun dato personale / di PerGioco"
sql -c "delete from privacy_consents; delete from members; delete from member_codes; delete from auth.users" >/dev/null 2>&1
T=$(sql -c "select string_agg(relname||'='||n, ' ') from (select c.relname, (xpath('/row/c/text()', query_to_xml('select count(*) as c from public.'||quote_ident(c.relname), false, true, '')))[1]::text::int n from pg_class c where relnamespace='public'::regnamespace and relkind='r') x where n>0")
echo "   tabelle con righe: $T"
[ "$T" = "admins=1 aggiornamenti_applicati=13 app_settings=7 table_types=3" ]; chk "dopo l'installazione solo admins, aggiornamenti_applicati (registro), app_settings, table_types hanno righe" $?
! grep -qiE "egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|assenza|vincenzo|pergiocoaps|@pergioco|SSNVCN" supabase/install/schema.sql supabase/install/seed.sql supabase/install/privacy-modello.txt; chk "nessun riferimento a PerGioco/Vincenzo/progetti nei file di installazione" $?
O=$(sql -c "select value::text from app_settings"); ! echo "$O" | grep -qi "pergioco\|vincenzo\|ragusa"; chk "nessun riferimento a PerGioco nelle impostazioni installate" $?
O=$(sql -c "select value->>'text' from app_settings where key='privacy'"); ! echo "$O" | grep -q '{{'; chk "informativa senza segnaposto {{…}} irrisolti" $?
echo "== 6) v41.29: suggerimenti anonimi e ospiti dello staff (scripts/db-test-v41.29.sql, database usa-e-getta)"
DB2=pg_install_v4129; URL2="postgresql://postgres@/$DB2?host=$PGL_SOCK&port=$PGL_PORT"
pgl_reset_db $DB2
scripts/installa-associazione.sh --db-url "$URL2" --ref $REF --nome "Dadi Rotanti" --nome-completo "Associazione Dadi Rotanti APS" --citta Torino --admin-email t41p@example.test --email info@esempio.it --titolare "Associazione Dadi Rotanti APS" --fornitore-sw "Fornitore Prova" >/tmp/inst3.log 2>&1; chk "installazione per le prove v41.29" $?
O=$(psql -d $DB2 -q -f scripts/db-test-v41.29.sql 2>&1); echo "$O" | grep -E "^ FAIL"; echo "$O" | grep -qE "^ FAIL"; [ $? -ne 0 ]; chk "prove DB v41.29: nessun FAIL" $?
T2=$(echo "$O" | grep -oE "TOTALE [0-9]+/[0-9]+" | head -1); [ -n "$T2" ] && [ "${T2#TOTALE }" = "$(echo ${T2#TOTALE } | cut -d/ -f2)/$(echo ${T2#TOTALE } | cut -d/ -f2)" ]; chk "prove DB v41.29: tutte superate ($T2)" $?
O=$(python3 scripts/db-test-sicurezza.py --db-url "$URL2"); R=$?; chk "db-test-sicurezza anche con le nuove tabelle e funzioni" $R
echo "== 7) v41.30: badge donatori (scripts/db-test-v41.30.sql, stesso database usa-e-getta)"
O=$(psql -d $DB2 -q -f scripts/db-test-v41.30.sql 2>&1); echo "$O" | grep -E "^ FAIL"; echo "$O" | grep -qE "^ FAIL"; [ $? -ne 0 ]; chk "prove DB v41.30: nessun FAIL" $?
T3=$(echo "$O" | grep -oE "TOTALE [0-9]+/[0-9]+" | head -1); [ -n "$T3" ] && [ "${T3#TOTALE }" = "$(echo ${T3#TOTALE } | cut -d/ -f2)/$(echo ${T3#TOTALE } | cut -d/ -f2)" ]; chk "prove DB v41.30: tutte superate ($T3)" $?
O=$(python3 scripts/db-test-sicurezza.py --db-url "$URL2"); R=$?; chk "db-test-sicurezza dopo le prove dei badge donatori" $R
echo "== 8) v41.31: prenotazione soci da staff e sostituzione ospiti (scripts/db-test-v41.31.sql, stesso database usa-e-getta)"
O=$(psql -d $DB2 -q -f scripts/db-test-v41.31.sql 2>&1); echo "$O" | grep -E "^ FAIL"; echo "$O" | grep -qE "^ FAIL"; [ $? -ne 0 ]; chk "prove DB v41.31: nessun FAIL" $?
T4=$(echo "$O" | grep -oE "TOTALE [0-9]+/[0-9]+" | head -1); [ -n "$T4" ] && [ "${T4#TOTALE }" = "$(echo ${T4#TOTALE } | cut -d/ -f2)/$(echo ${T4#TOTALE } | cut -d/ -f2)" ]; chk "prove DB v41.31: tutte superate ($T4)" $?
O=$(python3 scripts/db-test-sicurezza.py --db-url "$URL2"); R=$?; chk "db-test-sicurezza dopo le prove v41.31" $R
echo "== risultato: $OK/$N"
[ "$OK" = "$N" ]
