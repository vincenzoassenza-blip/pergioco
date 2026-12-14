#!/usr/bin/env python3
"""Registro degli aggiornamenti (public.aggiornamenti_applicati): controllo di SICUREZZA e contenuto, SOLO LETTURA.
 • tabella presente, RLS attiva, nessuna policy;
 • nessun privilegio per anon, authenticated e public;
 • vincoli: numero > 0, nome nel formato NNNN_descrizione.sql, checksum sha256 esadecimale, applicato_da ≤ 80;
 • riga 0001 presente con il checksum del file supabase/aggiornamenti/0001_registro_aggiornamenti.sql;
 • righe registrate = numeri da 1 a N senza buchi, nomi uguali ai file.
Non stampa token né dati personali.
Uso: python3 scripts/db-test-aggiornamenti.py                        (database di TEST via API, mai produzione)
     python3 scripts/db-test-aggiornamenti.py --db-url postgresql://… (database LOCALE via psql, es. nuova installazione)"""
import hashlib, json, os, re, subprocess, sys, urllib.request, urllib.error
from pathlib import Path
TEST='oosqsjbtlixufqscdwou'; PROD='egmrtcezrjyoynlhknpz'
ROOT=Path(__file__).resolve().parent.parent
AGG=ROOT/'supabase'/'aggiornamenti'
DBURL=sys.argv[sys.argv.index('--db-url')+1] if '--db-url' in sys.argv else ''
def tok():
    t=(os.environ.get('SUPABASE_ACCESS_TOKEN') or '').strip()
    if not t:
        p=Path.home()/'.config/pergioco/supabase-token'; t=p.read_text().strip() if p.is_file() else ''
    if not t: sys.exit('token mancante')
    return t
def q(sql):
    if DBURL:
        assert PROD not in DBURL and TEST not in DBURL, 'il controllo locale non si usa su test/produzione'
        r=subprocess.run(['psql',DBURL,'-qAt','-v','ON_ERROR_STOP=1','-c',"select coalesce(jsonb_agg(t),'[]'::jsonb) from ("+sql+") t"],capture_output=True,text=True)
        if r.returncode: sys.exit('errore psql: '+r.stderr.strip()[:300])
        return json.loads(r.stdout.strip() or '[]')
    url=f'https://api.supabase.com/v1/projects/{TEST}/database/query'; assert PROD not in url
    req=urllib.request.Request(url,data=json.dumps({'query':sql}).encode(),method='POST',
        headers={'Authorization':'Bearer '+tok(),'Content-Type':'application/json','User-Agent':'pergioco-test/1'})
    try:
        with urllib.request.urlopen(req,timeout=120) as r: return json.loads(r.read().decode())
    except urllib.error.HTTPError as e: sys.exit('errore HTTP %s'%e.code)
ok=ko=0
def chk(c,m):
    global ok,ko
    if c: ok+=1; print('ok  ',m)
    else: ko+=1; print('FAIL',m)
def checksum(p):
    s=p.read_text()
    if p.name.startswith('0001_'):
        s=re.sub(r"'[0-9a-f]{64}'","'"+'0'*64+"'",s,count=1)
    return hashlib.sha256(s.encode()).hexdigest()

T="'public.aggiornamenti_applicati'"
ex=q(f"select to_regclass({T}) is not null e")[0]['e']
chk(ex,'la tabella public.aggiornamenti_applicati esiste')
if ex:
    c=q(f"select relrowsecurity rls, relacl::text acl from pg_class where oid={T}::regclass")[0]
    chk(c['rls'] is True,'RLS attiva')
    chk(q(f"select count(*)::int n from pg_policies where schemaname='public' and tablename='aggiornamenti_applicati'")[0]['n']==0,'nessuna policy (nessun accesso dal client)')
    for role in ('anon','authenticated'):
        p=q(f"select bool_or(has_table_privilege('{role}',{T},x)) p from unnest(array['select','insert','update','delete','truncate','references','trigger']) x")[0]['p']
        chk(p is False,f'{role}: nessun privilegio sulla tabella')
    chk(not re.search(r'(^|[{,])=', c['acl'] or ''),'public: nessun privilegio sulla tabella')
    cons={r['conname']:r['def'] for r in q(f"select conname, pg_get_constraintdef(oid) def from pg_constraint where conrelid={T}::regclass")}
    chk('PRIMARY KEY (numero)' in cons.values(),'chiave primaria su numero')
    chk('numero > 0' in cons.get('aggiornamenti_applicati_numero_chk',''),'vincolo numero > 0')
    chk('[0-9]{4}_[a-z0-9_]' in cons.get('aggiornamenti_applicati_nome_chk',''),'vincolo sul formato del nome')
    chk('[0-9a-f]{64}' in cons.get('aggiornamenti_applicati_checksum_chk',''),'vincolo sul formato del checksum')
    chk('80' in cons.get('aggiornamenti_applicati_da_chk',''),'vincolo di lunghezza su applicato_da')
    righe=q("select numero,nome,checksum from public.aggiornamenti_applicati order by numero")
    nums=[r['numero'] for r in righe]
    chk(nums==list(range(1,len(nums)+1)),f'numeri registrati da 1 a {len(nums)} senza buchi ({nums})')
    files={int(p.name[:4]):p for p in AGG.glob('[0-9][0-9][0-9][0-9]_*.sql')}
    for r in righe:
        f=files.get(r['numero'])
        chk(f is not None and f.name==r['nome'],f"riga {r['numero']}: nome uguale al file ({r['nome']})")
        if f is not None: chk(checksum(f)==r['checksum'],f"riga {r['numero']}: checksum uguale al file")
    chk(any(r['numero']==1 for r in righe),'0001 registrato (punto di partenza)')
print(f'db-test-aggiornamenti: {ok}/{ok+ko}')
sys.exit(0 if ko==0 else 1)
