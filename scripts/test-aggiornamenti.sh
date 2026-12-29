#!/usr/bin/env bash
# Aggiornamenti numerati — prova LOCALE (Postgres usa-e-getta, nessuna rete):
#   1) una NUOVA installazione ha il registro con 0001 già segnato e supera scripts/db-test-aggiornamenti.py;
#   2) una installazione ESISTENTE (schema senza registro) riceve 0001 e arriva allo stesso registro;
#   3) 0001 rieseguito non cambia nulla; 4) anon/authenticated non leggono né scrivono il registro; 5) i vincoli rifiutano valori sbagliati.
set -uo pipefail
cd "$(dirname "$0")/.."
. scripts/lib-pg-locale.sh
pgl_start || exit 2
OK=0; N=0
chk() { N=$((N+1)); if [ "$2" = 0 ]; then OK=$((OK+1)); else echo "FAIL: $1"; fi; }
A1=supabase/aggiornamenti/0001_registro_aggiornamenti.sql
inst() { # $1 db
  local url="postgresql://postgres@/$1?host=$PGL_SOCK&port=$PGL_PORT"
  pgl_reset_db "$1"
  scripts/installa-associazione.sh --db-url "$url" --ref abcdefghijklmnopqrst --nome "Dadi Rotanti" --nome-completo "Associazione Dadi Rotanti APS" \
    --citta Torino --admin-email presidente@esempio.it --email info@esempio.it --titolare "Associazione Dadi Rotanti APS" --fornitore-sw "Fornitore Prova" >/dev/null 2>&1
}
stato() { psql -d "$1" -qAt -c "select numero||' '||nome||' '||checksum from public.aggiornamenti_applicati order by numero"; }
NFILE=$(ls supabase/aggiornamenti/[0-9][0-9][0-9][0-9]_*.sql | wc -l)

echo "== 1) nuova installazione"
inst agg_nuovo; chk "installazione nuova" $?
S1=$(stato agg_nuovo); echo "   $S1"
[ "$(echo "$S1" | wc -l)" = "$NFILE" ] && [ "$(psql -d agg_nuovo -qAt -c "select applicato_da from public.aggiornamenti_applicati where numero=1")" = baseline ]; chk "registro con tutti gli aggiornamenti già segnati (0001 = baseline)" $?
O=$(python3 scripts/db-test-aggiornamenti.py --db-url "postgresql://postgres@/agg_nuovo?host=$PGL_SOCK&port=$PGL_PORT"); R=$?; echo "$O" | grep -v '^ok'; chk "db-test-aggiornamenti sulla nuova installazione" $R

echo "== 2) installazione esistente (prima del registro) + 0001"
inst agg_vecchio; chk "installazione di partenza" $?
psql -d agg_vecchio -q -v ON_ERROR_STOP=1 -c "drop table public.aggiornamenti_applicati" >/dev/null; chk "tolto il registro (come un'installazione esistente)" $?
[ "$(psql -d agg_vecchio -qAt -c "select to_regclass('public.aggiornamenti_applicati') is null")" = t ]; chk "registro assente prima di 0001" $?
bash scripts/aggiorna-associazione.sh --db-url "postgresql://postgres@/agg_vecchio?host=$PGL_SOCK&port=$PGL_PORT" --senza-backup >/dev/null 2>&1; chk "aggiornamenti applicati dallo script all'installazione senza registro" $?
S2=$(stato agg_vecchio); [ "$S2" = "$S1" ]; chk "dopo 0001 il registro è uguale a quello della nuova installazione" $?
O=$(python3 scripts/db-test-aggiornamenti.py --db-url "postgresql://postgres@/agg_vecchio?host=$PGL_SOCK&port=$PGL_PORT"); R=$?; echo "$O" | grep -v '^ok'; chk "db-test-aggiornamenti sull'installazione aggiornata" $R

echo "== 3) idempotenza"
T0=$(psql -d agg_vecchio -qAt -c "select applicato_il from public.aggiornamenti_applicati")
psql -d agg_vecchio -q -1 -v ON_ERROR_STOP=1 -f "$A1" >/dev/null 2>&1; chk "0001 rieseguito senza errori" $?
[ "$(stato agg_vecchio)" = "$S2" ] && [ "$(psql -d agg_vecchio -qAt -c "select applicato_il from public.aggiornamenti_applicati")" = "$T0" ]; chk "rieseguire 0001 non cambia il registro" $?

echo "== 4) nessun accesso dal client"
for R in anon authenticated; do
  for Q in "select count(*) from public.aggiornamenti_applicati" "insert into public.aggiornamenti_applicati(numero,nome,checksum) values (2,'0002_x.sql',repeat('a',64))" "delete from public.aggiornamenti_applicati"; do
    O=$(psql -d agg_nuovo -qAt -v ON_ERROR_STOP=1 -c "begin; set local role $R" -c "$Q" -c rollback 2>&1); echo "$O" | grep -qi "permission denied"; chk "$R rifiutato: ${Q%% *}" $?
  done
done
[ "$(stato agg_nuovo)" = "$S1" ]; chk "registro invariato dopo i tentativi" $?

echo "== 5) vincoli"
for V in "0,'0000_x.sql',repeat('a',64)" "2,'Nome.sql',repeat('a',64)" "2,'0002_x.sql','XYZ'" "2,'0002_x.sql',repeat('A',64)" "1,'0001_doppio.sql',repeat('a',64)"; do
  psql -d agg_nuovo -q -v ON_ERROR_STOP=1 -c "insert into public.aggiornamenti_applicati(numero,nome,checksum) values ($V)" >/dev/null 2>&1; [ $? -ne 0 ]; chk "rifiutato: $V" $?
done
psql -d agg_nuovo -q -v ON_ERROR_STOP=1 -c "insert into public.aggiornamenti_applicati(numero,nome,checksum,applicato_da) values (2,'0002_x.sql',repeat('a',64),repeat('x',81))" >/dev/null 2>&1; [ $? -ne 0 ]; chk "rifiutato: applicato_da di 81 caratteri" $?
echo "== 6) scripts/aggiorna-associazione.sh"
AGG=scripts/aggiorna-associazione.sh
URLV="postgresql://postgres@/agg_vecchio?host=$PGL_SOCK&port=$PGL_PORT"
TMPD=$(mktemp -d); TMPB=$(mktemp); BK="$TMPD/backup"; CART="$TMPD/agg"; mkdir -p "$CART"; cp supabase/aggiornamenti/*.sql "$CART/"
# installazione di partenza senza registro
psql -d agg_vecchio -q -v ON_ERROR_STOP=1 -c "drop table public.aggiornamenti_applicati" >/dev/null
O=$(bash $AGG --db-url "$URLV" --dry-run 2>&1); R=$?; echo "$O" | grep -q "ASSENTE" && echo "$O" | grep -q "da applicare: 0001"; chk "dry-run: vede il registro assente e 0001 da applicare" $?
[ "$(psql -d agg_vecchio -qAt -c "select to_regclass('public.aggiornamenti_applicati') is null")" = t ]; chk "dry-run: non scrive nulla" $?
O=$(bash $AGG --db-url "$URLV" 2>&1); R=$?; [ $R = 2 ] && echo "$O" | grep -q "backup-dir"; chk "senza --backup-dir rifiuta (codice 2)" $?
O=$(bash $AGG --db-url "postgresql://x@/egmrtcezrjyoynlhknpz" --backup-dir "$BK" 2>&1); R=$?; [ $R = 2 ] && echo "$O" | grep -q "PRODUZIONE"; chk "rifiuta il progetto di produzione senza --consenti-produzione (codice 2)" $?
O=$(bash $AGG --ref egmrtcezrjyoynlhknpz --backup-dir "$BK" 2>&1); R=$?; [ $R = 2 ] && echo "$O" | grep -q "PRODUZIONE"; chk "rifiuta la produzione anche con --ref" $?
O=$(bash $AGG --db-url "$URLV" --backup-dir "$BK" --applicato-da prova 2>&1); R=$?; [ $R = 0 ] && echo "$O" | grep -q "applicato: 0001"; chk "applica 0001 su un'installazione senza registro" $?
BKF=$(ls "$BK"/backup-*.json.gz 2>/dev/null | head -1); [ -n "$BKF" ] && [ "$(stat -c %a "$BKF")" = 600 ] && [ "$(stat -c %a "$BK")" = 700 ]; chk "backup fatto prima, con permessi 600/700" $?
[ "$(psql -d agg_vecchio -qAt -c "select applicato_da from public.aggiornamenti_applicati where numero=1")" = baseline ]; chk "0001 registrato (baseline)" $?
O=$(bash $AGG --db-url "$URLV" --backup-dir "$BK" 2>&1); [ $? = 0 ] && echo "$O" | grep -q "già aggiornato"; chk "secondo lancio: già aggiornato, niente da fare" $?
# aggiornamenti di prova in una cartella temporanea
cat > "$CART/0020_prova_tabella.sql" <<'EOS'
create table if not exists public.zz_prova (id integer primary key);
alter table public.zz_prova enable row level security;
revoke all on table public.zz_prova from public, anon, authenticated;
EOS
cat > "$CART/0021_prova_errore.sql" <<'EOS'
create table public.zz_prova_b (id integer primary key);
select 1/0;
EOS
O=$(bash $AGG --db-url "$URLV" --cartella "$CART" --backup-dir "$BK" --applicato-da prova 2>&1); R=$?
[ $R = 4 ]; chk "0021 con errore: uscita 4" $?
[ "$(psql -d agg_vecchio -qAt -c "select string_agg(numero::text,',' order by numero) from public.aggiornamenti_applicati")" = "1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20" ]; chk "0020 applicato e registrato, 0021 non registrato" $?
[ "$(psql -d agg_vecchio -qAt -c "select to_regclass('public.zz_prova_b') is null")" = t ]; chk "0021 tutto o niente: la tabella creata prima dell'errore non resta" $?
echo "$O" | grep -q "applicato: 0020"; chk "0020 comunicato come applicato" $?
# un file già applicato che cambia: stop
echo "-- modificato" >> "$CART/0020_prova_tabella.sql"; rm "$CART/0021_prova_errore.sql"
echo "create table if not exists public.zz_prova_c (id integer);" > "$CART/0021_nuovo.sql"
O=$(bash $AGG --db-url "$URLV" --cartella "$CART" --backup-dir "$BK" 2>&1); R=$?; [ $R = 3 ] && echo "$O" | grep -q "cambiato"; chk "file già applicato modificato: stop (codice 3)" $?
[ "$(psql -d agg_vecchio -qAt -c "select to_regclass('public.zz_prova_c') is null")" = t ]; chk "con checksum diverso non si applica nulla" $?
# registro con file mancante (copia del codice più vecchia)
rm "$CART/0020_prova_tabella.sql"; rm "$CART/0021_nuovo.sql"
O=$(bash $AGG --db-url "$URLV" --cartella "$CART" --backup-dir "$BK" 2>&1); R=$?; [ $R = 3 ]; chk "registro più avanti dei file: stop (codice 3)" $?
echo "== 7) installazione vecchia (schema di partenza) + aggiornamenti == installazione nuova"
python3 - <<'PYX' > "$TMPB"
import re
t=open('supabase/install/schema.sql').read(); m=re.search(r'^-- ---- aggiornamento \d{4} ',t,re.M)
fine=t.rindex('\n-- fine schema')
print(t[:m.start()].rstrip('\n')+t[fine:] if m else t)
PYX
grep -q "aggiornamenti_applicati" "$TMPB"; [ $? -ne 0 ]; chk "lo schema di partenza (prima dei blocchi degli aggiornamenti) non contiene il registro" $?
pgl_reset_db agg_cmp_a; sed 's/__PROJECT_REF__/abcdefghijklmnopqrst/g' "$TMPB" | psql -d agg_cmp_a -q -v ON_ERROR_STOP=1 >/dev/null 2>&1; chk "installazione di partenza" $?
pgl_reset_db agg_cmp_b; sed 's/__PROJECT_REF__/abcdefghijklmnopqrst/g' supabase/install/schema.sql | psql -d agg_cmp_b -q -v ON_ERROR_STOP=1 >/dev/null 2>&1; chk "installazione nuova (schema completo)" $?
UA="postgresql://postgres@/agg_cmp_a?host=$PGL_SOCK&port=$PGL_PORT"; UB="postgresql://postgres@/agg_cmp_b?host=$PGL_SOCK&port=$PGL_PORT"
bash scripts/aggiorna-associazione.sh --db-url "$UA" --backup-dir "$TMPD/bk2" >/dev/null 2>&1; chk "aggiornamenti applicati alla installazione vecchia" $?
O=$(python3 scripts/confronta-schema.py "$UA" "$UB"); R=$?; echo "$O" | grep -v '^schemi uguali\|^elementi'; chk "schema vecchia+aggiornamenti identico a quello nuovo" $R
echo "$O" | grep -q "schemi uguali"; chk "il confronto ha davvero confrontato" $?
# il confronto vede le differenze (prova di sensibilità)
psql -d agg_cmp_b -q -c "alter table public.aggiornamenti_applicati add column zz int" >/dev/null 2>&1; python3 scripts/confronta-schema.py "$UA" "$UB" >/dev/null 2>&1; [ $? -eq 1 ]; chk "il confronto segnala una colonna in più" $?
psql -d postgres -qAt -c "drop database if exists agg_cmp_a with (force)" -c "drop database if exists agg_cmp_b with (force)" >/dev/null
rm -f "$TMPB"
echo "== 8) 0002/0003: aggiornamenti_stato() (solo staff)"
inst agg_rpc; chk "installazione per la prova di 0002" $?
URLR="postgresql://postgres@/agg_rpc?host=$PGL_SOCK&port=$PGL_PORT"
[ "$(stato agg_rpc | wc -l)" = "$NFILE" ]; chk "la nuova installazione ha tutti gli aggiornamenti già segnati" $?
ADM=$(psql -d agg_rpc -qAt -c "insert into auth.users(email, raw_user_meta_data) values ('presidente@esempio.it', '{}') returning id" | head -1)
psql -d agg_rpc -qAt -c "insert into members(id, nome, cognome) values ('m9','Mario','Rossi'); insert into member_codes(member_id, code) values ('m9','ABCD1234')" >/dev/null
SOC=$(psql -d agg_rpc -qAt -c "insert into auth.users(email, raw_user_meta_data) values ('socio@esempio.it', '{\"code\":\"ABCD1234\"}') returning id" 2>&1 | head -1)
comeu() { psql -d agg_rpc -qAt -v ON_ERROR_STOP=1 2>&1 <<SQLEOF
begin; set local role authenticated;
\o /dev/null
select set_config('request.jwt.claims','{"sub":"$1","email":"$2","role":"authenticated"}',true);
\o
select public.aggiornamenti_stato();
rollback;
SQLEOF
}
O=$(comeu "$ADM" presidente@esempio.it); echo "$O" | grep -q "\"ultimo\": $NFILE"; chk "lo staff legge l'ultimo aggiornamento ($NFILE)" $?
O=$(comeu "$SOC" socio@esempio.it); echo "$O" | grep -qi "Solo admin"; chk "un socio non staff è rifiutato" $?
O=$(psql -d agg_rpc -qAt -v ON_ERROR_STOP=1 -c "begin; set local role anon" -c "select public.aggiornamenti_stato()" -c rollback 2>&1); echo "$O" | grep -qi "permission denied"; chk "anon non può eseguirla" $?
[ "$(psql -d agg_rpc -qAt -c "select prosecdef and proconfig::text like '%search_path%' from pg_proc where proname='aggiornamenti_stato'")" = t ]; chk "SECURITY DEFINER con search_path fisso" $?
O=$(python3 scripts/db-test-sicurezza.py --db-url "$URLR"); R=$?; echo "$O" | grep -v '^NOTA'; chk "db-test-sicurezza con 0002" $R
# vecchia installazione (senza 0002) + script
psql -d agg_rpc -q -c "delete from public.aggiornamenti_applicati where numero >= 2" -c "drop function public.aggiornamenti_stato()" >/dev/null
bash scripts/aggiorna-associazione.sh --db-url "$URLR" --backup-dir "$TMPD/bk3" >/dev/null 2>&1; chk "lo script applica 0002 e 0003 a un'installazione che ha solo 0001" $?
O=$(comeu "$ADM" presidente@esempio.it); echo "$O" | grep -q "\"ultimo\": $NFILE"; chk "dopo lo script la funzione risponde $NFILE" $?
psql -d postgres -qAt -c "drop database if exists agg_rpc with (force)" >/dev/null
rm -rf "$TMPD"
psql -d postgres -qAt -c "drop database if exists agg_nuovo with (force)" -c "drop database if exists agg_vecchio with (force)" >/dev/null
echo "== risultato: $OK/$N"
[ "$OK" = "$N" ]
