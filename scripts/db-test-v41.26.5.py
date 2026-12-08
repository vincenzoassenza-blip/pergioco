#!/usr/bin/env python3
"""v41.26.5 — prova RPC/RLS degli ospiti per evento sul database di TEST (mai produzione). Tutto dentro un blocco annullato (RAISE): non lascia dati.
Non stampa il token né dati personali. Uso: python3 scripts/db-test-v41.26.5.py"""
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
declare u1 uuid:='00000000-0000-4000-8000-0000000000b1'; u2 uuid:='00000000-0000-4000-8000-0000000000b2'; su uuid;
  e1 uuid; e2 uuid; e3 uuid; r text:=''; s text; n int; j jsonb; p1 uuid;
begin
  set local session_replication_role = replica;
  insert into auth.users(id,aud,role,email) values (u1,'authenticated','authenticated','zz-ev1@example.invalid'),(u2,'authenticated','authenticated','zz-ev2@example.invalid');
  insert into public.privacy_consents(user_id,version) values (u1,public.privacy_current_version()),(u2,public.privacy_current_version());
  insert into public.members(id,nome,cognome,active,user_id) values ('zz-e1','Zeta','Uno',true,u1),('zz-e2','Zeta','Due',true,u2);
  set local session_replication_role = origin;
  select a.user_id into su from public.admins a where a.user_id is not null limit 1;
  if su is null then raise exception 'RISULTATI: nessun admin di prova'; end if;
  -- eventi di prova (come postgres)
  insert into public.eventi(titolo,inizio,chiusura,posti,quota,quota_ospiti,max_ospiti) values ('ZZ A',now()+interval '3 days',now()+interval '2 days',5,5,8,2) returning id into e1;
  insert into public.eventi(titolo,inizio,chiusura,posti,max_ospiti) values ('ZZ B',now()+interval '3 days',now()+interval '2 days',2,3) returning id into e2;
  insert into public.eventi(titolo,inizio,chiusura,posti,ospiti) values ('ZZ legacy',now()+interval '3 days',now()+interval '2 days',9,true) returning id into e3;
  select max_ospiti into n from public.eventi where id=e3; r:=r||'legacy_ospiti_true_diventa='||n||';';
  update public.eventi set ospiti=false where id=e3; select max_ospiti into n from public.eventi where id=e3; r:=r||'legacy_ospiti_false_diventa='||n||';';
  update public.eventi set max_ospiti=4, quota_ospiti=3 where id=e3; select (ospiti::int) into n from public.eventi where id=e3; r:=r||'ospiti_bool_segue_max='||n||';';
  update public.eventi set max_ospiti=0 where id=e3; select (quota_ospiti is null)::int into n from public.eventi where id=e3; r:=r||'quota_ospiti_azzerata_senza_ospiti='||n||';';
  -- 1) socio u1
  perform set_config('request.jwt.claims', json_build_object('sub',u1,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  s:=public.evento_prenota(e1, array['Anna','  Bruno   Rossi ']); r:=r||'prenota_2_ospiti='||s||';';
  select ev_occupati into n from (select public.ev_occupati(e1)) x(ev_occupati); r:=r||'occupati_dopo='||n||';';
  select string_agg(x,'|') into s from public.evento_pren p, unnest(p.ospiti_nomi) x where p.evento_id=e1; r:=r||'nomi_salvati='||replace(s,' ','_')||';';
  select ospite into s from public.evento_pren where evento_id=e1; r:=r||'ospite_vecchio_primo='||s||';';
  begin perform public.evento_prenota(e1, array['X']); r:=r||'doppia_prenotazione=PASSATA;'; exception when others then r:=r||'doppia_prenotazione=negata;'; end;
  j:=public.evento_info(e1); r:=r||'info_n_ospiti='||(j->'nomi'->0->>'n_ospiti')||';info_senza_nomi='||(j::text !~ 'Anna' and j::text !~ 'Bruno')::text||';';
  begin insert into public.evento_pren(evento_id,user_id,stato,ospiti_nomi) values (e1,u1,'confermata','{x}'); r:=r||'insert_diretto=PASSATO;'; exception when others then r:=r||'insert_diretto=negato;'; end;
  begin update public.evento_pren set ospiti_nomi=array['a','b','c','d'] where evento_id=e1; get diagnostics n=row_count; r:=r||'update_diretto_righe='||n||';'; exception when others then r:=r||'update_diretto_righe=0;'; end;
  update public.eventi set max_ospiti=9 where id=e1; get diagnostics n=row_count; r:=r||'socio_modifica_evento_righe='||n||';';
  -- 2) socio u2: limiti e capienza
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',u2,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  begin perform public.evento_prenota(e1, array['a','b','c']); r:=r||'oltre_limite=PASSATO;'; exception when others then r:=r||'oltre_limite='||(sqlerrm ~ 'al massimo 2 ospiti')::text||';'; end;
  begin perform public.evento_prenota(e1, array['a','']); r:=r||'nome_vuoto=PASSATO;'; exception when others then r:=r||'nome_vuoto='||(sqlerrm ~ 'nome di ogni ospite')::text||';'; end;
  begin perform public.evento_prenota(e1, array['a',null]); r:=r||'nome_null=PASSATO;'; exception when others then r:=r||'nome_null=negato;'; end;
  begin perform public.evento_prenota(e1, array[repeat('x',81)]); r:=r||'nome_81=PASSATO;'; exception when others then r:=r||'nome_81=negato;'; end;
  begin perform public.evento_prenota(e1, array[E'a\x07b']); r:=r||'nome_controllo=PASSATO;'; exception when others then r:=r||'nome_controllo=negato;'; end;
  begin perform public.evento_prenota(e1, array_fill('a'::text, array[11])); r:=r||'undici=PASSATO;'; exception when others then r:=r||'undici=negato;'; end;
  begin perform public.evento_prenota(e3, array['uno']); r:=r||'evento_senza_ospiti=PASSATO;'; exception when others then r:=r||'evento_senza_ospiti='||(sqlerrm ~ 'non ammessi')::text||';'; end;
  begin perform public.evento_prenota(e2, array['a','b']); r:=r||'oltre_capienza_totale=PASSATO;'; exception when others then r:=r||'oltre_capienza_totale='||(sqlerrm ~ 'Posti insufficienti')::text||';'; end;
  s:=public.evento_prenota(e1, array['Carla','Dino']); r:=r||'pieno_va_in_attesa='||s||';';
  -- 3) vecchia firma (client non aggiornati)
  begin s:=public.evento_prenota(e2, 'Ospite vecchio'); r:=r||'vecchia_firma='||s||';'; exception when others then r:=r||'vecchia_firma=ERRORE;'; end;
  select cardinality(ospiti_nomi) into n from public.evento_pren where evento_id=e2 and user_id=u2; r:=r||'vecchia_firma_ospiti='||n||';';
  -- 4) promozione dalla lista d'attesa quando u1 annulla
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',u1,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  perform public.evento_annulla(e1);
  perform set_config('role','postgres', true);
  select stato into s from public.evento_pren where evento_id=e1 and user_id=u2; r:=r||'promossa='||s||';';
  -- 5) staff: vincoli sugli eventi
  perform set_config('request.jwt.claims', json_build_object('sub',su,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  update public.eventi set max_ospiti=3, quota_ospiti=7.5 where id=e2; get diagnostics n=row_count; r:=r||'staff_modifica_righe='||n||';';
  begin update public.eventi set max_ospiti=11 where id=e2; r:=r||'max_11=PASSATO;'; exception when check_violation then r:=r||'max_11=negato;'; end;
  begin update public.eventi set max_ospiti=-1 where id=e2; r:=r||'max_neg=PASSATO;'; exception when check_violation then r:=r||'max_neg=negato;'; end;
  begin update public.eventi set quota_ospiti=-1 where id=e2; r:=r||'quota_neg=PASSATA;'; exception when check_violation then r:=r||'quota_neg=negata;'; end;
  begin update public.eventi set quota_ospiti=10001 where id=e2; r:=r||'quota_10001=PASSATA;'; exception when check_violation then r:=r||'quota_10001=negata;'; end;
  begin update public.eventi set quota_ospiti=1.234 where id=e2; r:=r||'quota_3dec=PASSATA;'; exception when check_violation then r:=r||'quota_3dec=negata;'; end;
  -- 6) anonimo
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  perform set_config('role','anon', true);
  begin perform public.evento_prenota(e1, array['z']); r:=r||'anon_prenota=PASSATO;'; exception when others then r:=r||'anon_prenota=negato;'; end;
  begin perform public.evento_prenota(e1, 'z'); r:=r||'anon_vecchia=PASSATO;'; exception when others then r:=r||'anon_vecchia=negato;'; end;
  begin perform public.ev_nomi_ok(array['a']); r:=r||'anon_ev_nomi_ok=PASSATO;'; exception when others then r:=r||'anon_ev_nomi_ok=negato;'; end;
  perform set_config('role','postgres', true);
  -- 7) dati vecchi: prenotazione con solo ospite testo → nomi
  insert into public.evento_pren(evento_id,user_id,stato,ospite) values (e3,u1,'confermata','Vecchio Ospite') returning id into p1;
  select ospiti_nomi[1] into s from public.evento_pren where id=p1; r:=r||'legacy_prenotazione_nomi='||replace(s,' ','_')||';';
  raise exception 'RISULTATI: %', r;
end $t$;
"""
out=q(SQL)
m=re.search(r'RISULTATI: ([^"\\]*)',out)
if not m: print('ERRORE',out[:1500]); sys.exit(1)
res=dict(x.split('=',1) for x in m.group(1).strip(';').split(';'))
attesi={'legacy_ospiti_true_diventa':'1','legacy_ospiti_false_diventa':'0','ospiti_bool_segue_max':'1','quota_ospiti_azzerata_senza_ospiti':'1',
 'prenota_2_ospiti':'in_attesa_conferma','occupati_dopo':'3','nomi_salvati':'Anna|Bruno_Rossi','ospite_vecchio_primo':'Anna','doppia_prenotazione':'negata',
 'info_n_ospiti':'2','info_senza_nomi':'true','insert_diretto':'negato','update_diretto_righe':'0','socio_modifica_evento_righe':'0',
 'oltre_limite':'true','nome_vuoto':'true','nome_null':'negato','nome_81':'negato','nome_controllo':'negato','undici':'negato','evento_senza_ospiti':'true','oltre_capienza_totale':'true',
 'pieno_va_in_attesa':'attesa','vecchia_firma':'confermata','vecchia_firma_ospiti':'1','promossa':'in_attesa_conferma',
 'staff_modifica_righe':'1','max_11':'negato','max_neg':'negato','quota_neg':'negata','quota_10001':'negata','quota_3dec':'negata',
 'anon_prenota':'negato','anon_vecchia':'negato','anon_ev_nomi_ok':'negato','legacy_prenotazione_nomi':'Vecchio_Ospite'}
bad=0
for k,v in attesi.items():
    got=res.get(k); good=got==v
    print(('ok  ' if good else 'FAIL'),k,'=',got,'' if good else '(atteso '+v+')'); bad+=0 if good else 1
print('db-test v41.26.5:', len(attesi)-bad, '/', len(attesi)); sys.exit(1 if bad else 0)
