#!/usr/bin/env python3
"""v41.24 — prova RLS e RPC sul database di TEST (mai produzione). Tutto dentro un blocco che alla fine
viene annullato (RAISE), quindi non lascia dati. Non stampa il token né dati personali.
Uso: python3 scripts/db-test-v41.24.py"""
import json, os, re, sys, urllib.request, urllib.error
from pathlib import Path
TEST='oosqsjbtlixufqscdwou'; PROD='egmrtcezrjyoynlhknpz'
def tok():
    t=(os.environ.get('SUPABASE_ACCESS_TOKEN') or '').strip()
    if not t:
        p=Path.home()/'.config/pergioco/supabase-token'; t=p.read_text().strip() if p.is_file() else ''
    if not t: sys.exit('token mancante')
    return t
def q(sql):
    url=f'https://api.supabase.com/v1/projects/{TEST}/database/query'
    assert PROD not in url
    req=urllib.request.Request(url,data=json.dumps({'query':sql}).encode(),method='POST',headers={'Authorization':'Bearer '+tok(),'Content-Type':'application/json'})
    try:
        with urllib.request.urlopen(req,timeout=120) as r: return r.read().decode()
    except urllib.error.HTTPError as e: return e.read().decode(errors='replace')
SQL=r"""
do $t$
declare u uuid; su uuid; mu uuid; r text := ''; n int; s text;
begin
  u := '00000000-0000-4000-8000-0000000000a1';  -- socio di prova (creato e poi annullato)
  set local session_replication_role = replica;
  insert into auth.users(id,aud,role,email) values (u,'authenticated','authenticated','zz-prova-v4124@example.invalid');
  insert into public.privacy_consents(user_id,version) values (u, public.privacy_current_version());
  select a.user_id into su from public.admins a where a.user_id is not null limit 1;
  select o.user_id into mu from public.moderators o where o.user_id is not null limit 1;
  if su is null then raise exception 'RISULTATI: servono un socio e un admin di prova'; end if;
  insert into public.members(id,nome,cognome,active) values ('zz-t1','Zeta','Rossi',true),('zz-t2','Zeta','Russo',true),('zz-t3','Yota','Bianchi',true),('zz-t4','Xi','Verdi',true),('zz-t5','Xi','Verdi',true),('zz-t6','Omega',null,true);
  insert into public.members(id,nome,cognome,active,user_id) values ('zz-t7','Zeta','Rinaldi',true,u);
  set local session_replication_role = origin;
  -- 1) socio
  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  r:=r||'socio_staff='||public.is_staff()::text||';';
  select count(*) into n from public.members_directory() d where d.id not like 'zz-%'; r:=r||'socio_righe_reali='||n||';';
  select count(*) into n from public.members; r:=r||'righe_tabella='||n||';';
  select count(*) into n from public.members_directory() d where d.id not like 'zz-%' and d.cognome is not null and d.cognome<>'' and d.cognome !~ '\.$'
     and exists(select 1 from public.members x where x.id=d.id and x.cognome=d.cognome);
  r:=r||'socio_cognomi_altrui_interi='||n||';';
  select count(*) into n from public.members_directory() d where d.id='zz-t7' and d.cognome='Rinaldi'; r:=r||'socio_proprio_intero='||n||';';
  select string_agg(d.nome||' '||coalesce(d.cognome,'-'),'|' order by d.id) into s from public.members_directory() d where d.id like 'zz-%'; r:=r||'zz='||replace(s,' ','_')||';';
  perform set_config('role','postgres', true);
  delete from public.privacy_consents where user_id=u;
  perform set_config('role','authenticated', true);
  select count(*) into n from public.members_directory() d where d.id='zz-t7' and d.cognome='Rinaldi'; r:=r||'senza_consenso_proprio_intero='||n||';';
  -- 2) staff (admin e moderatore): cognomi interi
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',su,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  select count(*) into n from public.members_directory() d join public.members x on x.id=d.id where d.cognome is distinct from x.cognome; r:=r||'admin_diversi='||n||';';
  if mu is not null then
    perform set_config('role','postgres', true);
    perform set_config('request.jwt.claims', json_build_object('sub',mu,'role','authenticated')::text, true);
    perform set_config('role','authenticated', true);
    select count(*) into n from public.members_directory() d join public.members x on x.id=d.id where d.cognome is distinct from x.cognome; r:=r||'moderatore_diversi='||n||';';
  else r:=r||'moderatore_diversi=0;'; end if;
  -- 3) anonimo: negato
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  perform set_config('role','anon', true);
  begin perform * from public.members_directory(); r:=r||'anon=PASSATO;'; exception when others then r:=r||'anon=negato;'; end;
  raise exception 'RISULTATI: %', r;
end $t$;
"""
out=q(SQL)
m=re.search(r'RISULTATI: ([^"\\]*)',out)
if not m: print('ERRORE',out[:1500]); sys.exit(1)
res=dict(x.split('=',1) for x in m.group(1).strip(';').split(';'))
righe=res.get('righe_tabella')
attesi={'socio_staff':'false','socio_righe_reali':str(int(righe)-7) if righe else '?','socio_cognomi_altrui_interi':'0','socio_proprio_intero':'1',
 'zz':'Zeta_Ro.|Zeta_Ru.|Yota_B.|Xi_Verdi|Xi_Verdi|Omega_-|Zeta_Rinaldi','senza_consenso_proprio_intero':'0','admin_diversi':'0','moderatore_diversi':'0','anon':'negato'}
bad=0
for k,v in attesi.items():
    got=res.get(k); good=got==v
    print(('ok  ' if good else 'FAIL'),k,'=',got); bad+=0 if good else 1
print('db-test v41.24:', len(attesi)-bad, '/', len(attesi)); sys.exit(1 if bad else 0)
