#!/usr/bin/env python3
"""v41.23 — prova RLS e RPC sul database di TEST (mai produzione). Tutto dentro un blocco che alla fine
viene annullato (RAISE), quindi non lascia dati. Non stampa il token né dati personali.
Uso: python3 scripts/db-test-v41.23.py"""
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
declare u uuid; mid text; o uuid := '00000000-0000-4000-8000-000000000001'; r text := ''; ok boolean; n int; j jsonb; p text;
  procedure_dummy int;
begin
  select m.user_id, m.id into u, mid from public.members m join public.privacy_consents c on c.user_id=m.user_id
   where m.active and c.version=public.privacy_current_version() limit 1;
  if u is null then raise exception 'RISULTATI: nessun utente di prova'; end if;
  p := u::text||'/avatar-prova123.webp';
  -- 1) come socio: carico nella mia cartella
  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  begin insert into storage.objects(bucket_id,name,owner) values('profile-photos',p,u); r:=r||'ins_mio=ok;';
  exception when others then r:=r||'ins_mio=NO('||left(regexp_replace(sqlerrm,'[^A-Za-z0-9 _:.,-]','','g'),160)||');'; end;
  begin insert into storage.objects(bucket_id,name,owner) values('profile-photos',o::text||'/avatar-prova123.webp',u); r:=r||'ins_altrui=PASSATO;';
  exception when others then r:=r||'ins_altrui=negato;'; end;
  begin insert into storage.objects(bucket_id,name,owner) values('profile-photos',u::text||'/evil.svg',u); r:=r||'ins_nome_strano=PASSATO;';
  exception when others then r:=r||'ins_nome_strano=negato;'; end;
  select count(*) into n from storage.objects where bucket_id='profile-photos' and name=p; r:=r||'leggo_mio='||n||';';
  -- 2) profilo: percorso valido, percorso altrui, URL vecchio
  begin perform public.update_my_profile('Prova','', '', '', p); r:=r||'profilo_percorso=ok;';
  exception when others then r:=r||'profilo_percorso=NO('||left(regexp_replace(sqlerrm,'[^A-Za-z0-9 _:.,-]','','g'),160)||');'; end;
  begin perform public.update_my_profile('Prova','', '', '', o::text||'/avatar-prova123.webp'); r:=r||'profilo_altrui=PASSATO;';
  exception when others then r:=r||'profilo_altrui=negato;'; end;
  begin perform public.update_my_profile('Prova','', '', '', 'https://'||'abcdefghijklmnopqrst.supabase.co/storage/v1/object/public/profile-photos/'||p); r:=r||'profilo_url_vecchio=ok;';
  exception when others then r:=r||'profilo_url_vecchio=NO('||left(regexp_replace(sqlerrm,'[^A-Za-z0-9 _:.,-]','','g'),160)||');'; end;
  begin perform public.update_my_profile('Prova','', '', '', 'javascript:alert(1)'); r:=r||'profilo_xss=PASSATO;';
  exception when others then r:=r||'profilo_xss=negato;'; end;
  -- 3) tessera e «Ci sono»
  j := public.my_tessera(); r:=r||'tessera_chiavi='||(select string_agg(k,',' order by k) from jsonb_object_keys(j) k)||';tessera_stato='||(j->>'stato')||';';
  j := public.serata_ci_sono(true); r:=r||'ci_sono_n='||(j->>'n')||';';
  j := public.serata_ci_sono_lista(); r:=r||'lista_contiene_me='||((j->'ids') ? mid)::text||';';
  j := public.serata_ci_sono(false); r:=r||'ci_sono_off_n='||(j->>'n')||';';
  begin perform * from public.serata_presenze; r:=r||'tabella_diretta=PASSATO;';
  exception when others then r:=r||'tabella_diretta=negato;'; end;
  -- 4) altro utente autenticato senza privacy: non vede la foto
  perform set_config('request.jwt.claims', json_build_object('sub',o,'role','authenticated')::text, true);
  select count(*) into n from storage.objects where bucket_id='profile-photos' and name=p; r:=r||'altro_senza_privacy_vede='||n||';';
  begin perform public.my_tessera(); r:=r||'tessera_senza_privacy=PASSATO;';
  exception when others then r:=r||'tessera_senza_privacy=negato;'; end;
  -- 5) anonimo
  perform set_config('role','anon', true);
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  select count(*) into n from storage.objects where bucket_id='profile-photos'; r:=r||'anon_vede='||n||';';
  begin perform public.serata_ci_sono_lista(); r:=r||'anon_lista=PASSATO;';
  exception when others then r:=r||'anon_lista=negato;'; end;
  -- 6) disattivazione: la foto si scollega
  perform set_config('role','postgres', true);
  update public.members set active=false where id=mid;
  select photo_url into p from public.members where id=mid; r:=r||'disattivato_foto='||coalesce(p,'null')||';';
  raise exception 'RISULTATI: %', r;
end $t$;
"""
out=q(SQL)
m=re.search(r'RISULTATI: ([^"\\]*)',out)
if not m: print('ERRORE',out[:1500]); sys.exit(1)
res=dict(x.split('=',1) for x in m.group(1).strip(';').split(';'))
attesi={'ins_mio':'ok','ins_altrui':'negato','ins_nome_strano':'negato','leggo_mio':'1','profilo_percorso':'ok','profilo_altrui':'negato',
 'profilo_url_vecchio':'ok','profilo_xss':'negato','tessera_stato':('valida','non_in_regola'),'tessera_chiavi':'anno,cognome,foto,nome,numero,stato',
 'ci_sono_n':None,'lista_contiene_me':'true','ci_sono_off_n':None,'tabella_diretta':'negato','altro_senza_privacy_vede':'0','tessera_senza_privacy':'negato',
 'anon_vede':'0','anon_lista':'negato','disattivato_foto':'null'}
bad=0
for k,v in attesi.items():
    got=res.get(k); good=(got is not None) if v is None else (got in v if isinstance(v,tuple) else got==v)
    if k=='ci_sono_off_n': good=got is not None and res.get('ci_sono_n') is not None and int(got)==int(res['ci_sono_n'])-1
    print(('ok  ' if good else 'FAIL'),k,'=',got); bad+=0 if good else 1
print('db-test v41.23:', len(attesi)-bad, '/', len(attesi)); sys.exit(1 if bad else 0)
