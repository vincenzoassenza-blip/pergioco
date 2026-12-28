#!/usr/bin/env python3
"""Verifica di SICUREZZA del database di TEST (SOLO LETTURA: nessuna scrittura, nessun dato personale, non stampa il token).
Controlla lo stato vero del database, non i file di migrazione (quelli storici non rispecchiano più le regole attuali):
 • ogni funzione SECURITY DEFINER di public ha un search_path fisso;
 • anon non può eseguire funzioni SECURITY DEFINER (tranne quelle volute prima dell'accesso);
 • tutte le tabelle di public hanno RLS attiva e anon non ha privilegi sulle tabelle;
 • le funzioni che SCRIVONO e che gli utenti possono chiamare passano da require_privacy_ok (tranne quelle in elenco, motivate);
 • members_directory: esiste, anon no, authenticated sì.
Uso: python3 scripts/db-test-sicurezza.py                       (database di TEST, via API, sola lettura)
     python3 scripts/db-test-sicurezza.py --db-url postgresql://… (un database LOCALE o di una nuova installazione, via psql;
     anche con la variabile PERGIOCO_DB_URL). Con --db-url non si contatta mai il test né la produzione."""
import json, os, subprocess, sys, urllib.request, urllib.error
from pathlib import Path
TEST='oosqsjbtlixufqscdwou'; PROD='egmrtcezrjyoynlhknpz'
def tok():
    t=(os.environ.get('SUPABASE_ACCESS_TOKEN') or '').strip()
    if not t:
        p=Path.home()/'.config/pergioco/supabase-token'
        t=p.read_text().strip() if p.is_file() else ''
    if not t: sys.exit('token mancante')
    return t
DBURL=os.environ.get('PERGIOCO_DB_URL','')
if '--db-url' in sys.argv: DBURL=sys.argv[sys.argv.index('--db-url')+1]
def q_psql(sql):
    assert PROD not in DBURL and TEST not in DBURL, 'questo controllo locale non si usa su test/produzione'
    r=subprocess.run(['psql',DBURL,'-qAt','-v','ON_ERROR_STOP=1','-c',"select coalesce(jsonb_agg(t),'[]'::jsonb) from ("+sql+") t"],capture_output=True,text=True)
    if r.returncode: sys.exit('errore psql: '+r.stderr.strip()[:300])
    return json.loads(r.stdout.strip() or '[]')
def q(sql):
    if DBURL: return q_psql(sql)
    url=f'https://api.supabase.com/v1/projects/{TEST}/database/query'
    assert PROD not in url
    req=urllib.request.Request(url,data=json.dumps({'query':sql}).encode(),method='POST',headers={'Authorization':'Bearer '+tok(),'Content-Type':'application/json'})
    try:
        with urllib.request.urlopen(req,timeout=120) as r: return json.loads(r.read().decode())
    except urllib.error.HTTPError as e: sys.exit('errore HTTP %s'%e.code)
# funzioni che anon può eseguire PER SCELTA (prima dell'accesso) o che sono trigger (non chiamabili come RPC)
ANON_OK={'privacy_testo','reset_password_with_code','plays_sfida_check','sfide_check','evento_pubblico'}  # v41.27.2: pagina pubblica di un evento aperto a tutti (solo per id, campi minimi)
# funzioni che scrivono ma non passano da require_privacy_ok: motivo
SENZA_PRIVACY={'privacy_accept':'è la funzione che registra il consenso','reset_password_with_code':'si usa prima di entrare',
 'admin_privacy_set':'solo admin, impostazioni dell\'informativa','des_stato':'controllo staff','libro_log':'solo staff, registro',
 'cp_genera':'interna, non eseguibile dagli utenti','cp_genera_t':'interna','des_chiudi_scaduti':'interna','ev_log':'interna','poll_chiudi_scaduti':'interna','poll_notify':'interna','quiz_async_copia':'interna'}
rows=lambda sql:q(sql)
ok=0;n=0
def chk(c,m):
    global ok,n;n+=1
    if c: ok+=1
    else: print('FAIL',m)
r=rows("select p.proname from pg_proc p where p.pronamespace='public'::regnamespace and p.prosecdef and not exists (select 1 from unnest(coalesce(p.proconfig,'{}')) c where c like 'search_path=%')")
chk(not r,'funzioni SECURITY DEFINER senza search_path fisso: '+','.join(x['proname'] for x in r))
r=rows("select distinct p.proname from pg_proc p where p.pronamespace='public'::regnamespace and p.prosecdef and (has_function_privilege('anon',p.oid,'execute'))")
extra=sorted(x['proname'] for x in r if x['proname'] not in ANON_OK)
chk(not extra,'funzioni SECURITY DEFINER eseguibili da anon fuori elenco: '+','.join(extra))
# v41.29.2: NESSUNA funzione di public eseguibile da anon (anche non SECURITY DEFINER, anche solo per il permesso a PUBLIC), tranne le 5 ammesse
r=rows("select distinct p.proname from pg_proc p where p.pronamespace='public'::regnamespace and has_function_privilege('anon',p.oid,'execute')")
extra=sorted(x['proname'] for x in r if x['proname'] not in ANON_OK)
chk(not extra,'funzioni (anche di servizio) eseguibili da anon fuori elenco: '+','.join(extra))
r=rows("select c.relname from pg_class c where c.relnamespace='public'::regnamespace and c.relkind='r' and not c.relrowsecurity")
chk(not r,'tabelle senza RLS: '+','.join(x['relname'] for x in r))
r=rows("select distinct table_name from information_schema.role_table_grants where table_schema='public' and grantee='anon'")
chk(not r,'tabelle con privilegi per anon: '+','.join(x['table_name'] for x in r))
r=rows("""select p.proname from pg_proc p where p.pronamespace='public'::regnamespace and p.prosecdef and p.prorettype<>'trigger'::regtype
 and pg_get_functiondef(p.oid) ~* '(insert into|update public|update [a-z_]+ set|delete from)' and pg_get_functiondef(p.oid) !~* '(require_privacy_ok|privacy_is_ok)'""")
nuove=sorted({x['proname'] for x in r}-set(SENZA_PRIVACY))
chk(not nuove,'funzioni che scrivono senza require_privacy_ok e non in elenco: '+','.join(nuove))
r=rows("select has_function_privilege('anon','public.members_directory()','execute') a, has_function_privilege('authenticated','public.members_directory()','execute') u, (select prosecdef from pg_proc where proname='members_directory' and pronamespace='public'::regnamespace) d")
chk(r and r[0]['a'] is False and r[0]['u'] is True and r[0]['d'] is True,'members_directory: SECURITY DEFINER, anon no, authenticated sì')
r=rows("select c.relname||'.'||a.attname col from pg_attribute a join pg_class c on c.oid=a.attrelid where c.relnamespace='public'::regnamespace and c.relkind='r' and a.attnum>0 and not a.attisdropped and has_column_privilege('anon',c.oid,a.attnum,'select')")
chk(not r,'colonne leggibili da anon: '+','.join(x['col'] for x in r))
r=rows(r"""select p.proname from pg_proc p where p.pronamespace='public'::regnamespace and pg_get_functiondef(p.oid) ~ '//[a-z0-9]{20}[.]supabase[.]co'""")
chk(not r,'funzioni con il ref di un progetto Supabase scritto nel codice: '+','.join(x['proname'] for x in r))
r=rows("select count(*) n from pg_policies where schemaname='public' and tablename='members' and policyname='members_read'")
print('NOTA: la tabella members è ancora leggibile da tutti i soci (policy members_read) — da stringere in produzione dopo la dismissione della A' if r and int(r[0]['n'])>0 else 'members_read non più presente')
print(f'db-sicurezza ({"database indicato con --db-url" if DBURL else "TEST, sola lettura"}): {ok}/{n}');sys.exit(0 if ok==n else 1)
