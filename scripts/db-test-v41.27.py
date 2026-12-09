#!/usr/bin/env python3
"""v41.27 — prova RPC/RLS della «Squadra dell'evento», dei «Grazie», dell'Albo e dell'esperienza sul database di TEST (mai produzione).
Tutto dentro un blocco annullato (RAISE): non lascia dati. Non stampa il token né dati personali. Uso: python3 scripts/db-test-v41.27.py"""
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
declare u1 uuid:='00000000-0000-4000-8000-0000000000c1'; u2 uuid:='00000000-0000-4000-8000-0000000000c2'; u3 uuid:='00000000-0000-4000-8000-0000000000c3'; su uuid;
  e1 uuid; e2 uuid; e3 uuid; e4 uuid; r text:=''; s text; n int; j jsonb; sid uuid;
begin
  set local session_replication_role = replica;
  insert into auth.users(id,aud,role,email) values (u1,'authenticated','authenticated','zz-sq1@example.invalid'),(u2,'authenticated','authenticated','zz-sq2@example.invalid'),(u3,'authenticated','authenticated','zz-sq3@example.invalid');
  insert into public.privacy_consents(user_id,version) values (u1,public.privacy_current_version()),(u2,public.privacy_current_version()),(u3,public.privacy_current_version());
  insert into public.members(id,nome,cognome,active,user_id) values ('zz-s1','Zeta','Uno',true,u1),('zz-s2','Zeta','Due',true,u2),('zz-s3','Zeta','Tre',true,u3);
  insert into public.eventi(titolo,inizio,chiusura,posti) values ('ZZ passato',now()-interval '2 hours',now()-interval '1 day',10) returning id into e1;
  insert into public.eventi(titolo,inizio,chiusura,posti) values ('ZZ futuro',now()+interval '3 days',now()+interval '2 days',10) returning id into e2;
  insert into public.eventi(titolo,inizio,chiusura,posti,annullato) values ('ZZ annullato',now()-interval '3 days',now()-interval '4 days',10,true) returning id into e3;
  insert into public.eventi(titolo,inizio,chiusura,posti,torneo) values ('ZZ torneo',now()-interval '5 days',now()-interval '6 days',10,true) returning id into e4;
  insert into public.evento_pren(evento_id,user_id,member_id,stato) values (e1,u1,'zz-s1','confermata'),(e2,u1,'zz-s1','confermata'),(e4,u1,'zz-s1','confermata'),(e1,u3,'zz-s3','in_attesa_conferma');
  set local session_replication_role = origin;
  select a.user_id into su from public.admins a where a.user_id is not null limit 1;
  if su is null then raise exception 'RISULTATI: nessun admin di prova'; end if;
  -- 1) staff compone la squadra
  perform set_config('request.jwt.claims', json_build_object('sub',su,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  sid:=public.evento_squadra_aggiungi(e1,'zz-s2','ideatore',null);
  perform public.evento_squadra_aggiungi(e1,'zz-s2','narratore',null);
  perform public.evento_squadra_aggiungi(e1,'zz-s2','libero','  Cuoco   di sala ');
  perform public.evento_squadra_aggiungi(e4,'zz-s2','narratore',null);
  perform public.evento_squadra_aggiungi(e3,'zz-s2','organizzatore',null);
  perform set_config('role','postgres', true);
  select ruolo_libero into s from public.evento_squadra where evento_id=e1 and ruolo='libero'; r:=r||'libero_pulito='||replace(s,' ','_')||';';
  perform set_config('role','authenticated', true);
  begin perform public.evento_squadra_aggiungi(e1,'zz-s2','ideatore',null); r:=r||'doppione=PASSATO;'; exception when others then r:=r||'doppione=negato;'; end;
  begin perform public.evento_squadra_aggiungi(e1,'zz-s2','libero','cuoco DI sala'); r:=r||'doppione_libero=PASSATO;'; exception when others then r:=r||'doppione_libero=negato;'; end;
  begin perform public.evento_squadra_aggiungi(e1,'zz-s2','libero',repeat('x',41)); r:=r||'libero_41=PASSATO;'; exception when others then r:=r||'libero_41=negato;'; end;
  begin perform public.evento_squadra_aggiungi(e1,'zz-s2','libero','<b>x'); r:=r||'libero_html=PASSATO;'; exception when others then r:=r||'libero_html=negato;'; end;
  begin perform public.evento_squadra_aggiungi(e1,'zz-s2','libero','   '); r:=r||'libero_vuoto=PASSATO;'; exception when others then r:=r||'libero_vuoto=negato;'; end;
  begin perform public.evento_squadra_aggiungi(e1,'zz-s2','master',null); r:=r||'ruolo_ignoto=PASSATO;'; exception when others then r:=r||'ruolo_ignoto=negato;'; end;
  begin perform public.evento_squadra_aggiungi(e1,'zz-nessuno','aiuto',null); r:=r||'socio_ignoto=PASSATO;'; exception when others then r:=r||'socio_ignoto=negato;'; end;
  -- 2) socio u1: niente scritture né letture dirette
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',u1,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  begin perform public.evento_squadra_aggiungi(e1,'zz-s1','ideatore',null); r:=r||'socio_aggiunge=PASSATO;'; exception when others then r:=r||'socio_aggiunge=negato;'; end;
  begin perform public.evento_squadra_togli(sid); r:=r||'socio_toglie=PASSATO;'; exception when others then r:=r||'socio_toglie=negato;'; end;
  begin select count(*) into n from public.evento_squadra; r:=r||'select_diretto=PASSATO;'; exception when others then r:=r||'select_diretto=negato;'; end;
  begin insert into public.evento_grazie(evento_id,member_id) values (e1,'zz-s1'); r:=r||'insert_grazie_diretto=PASSATO;'; exception when others then r:=r||'insert_grazie_diretto=negato;'; end;
  begin perform public.squadra_xp(); r:=r||'squadra_xp_diretto=PASSATO;'; exception when others then r:=r||'squadra_xp_diretto=negato;'; end;
  j:=public.evento_squadra_info(e1); r:=r||'info_n='||jsonb_array_length(j->'squadra')||';info_puo='||(j->>'puo')||';info_senza_cognome='||(j::text !~ 'Due')::text||';';
  j:=public.evento_grazie_toggle(e1); r:=r||'grazie_1='||(j->>'mio')||'/'||(j->>'grazie')||';';
  j:=public.evento_grazie_toggle(e1); r:=r||'grazie_2='||(j->>'mio')||'/'||(j->>'grazie')||';';
  j:=public.evento_grazie_toggle(e1); r:=r||'grazie_3='||(j->>'mio')||'/'||(j->>'grazie')||';';
  begin perform public.evento_grazie_toggle(e2); r:=r||'grazie_futuro=PASSATO;'; exception when others then r:=r||'grazie_futuro=negato;'; end;
  begin perform public.evento_grazie_toggle(e3); r:=r||'grazie_annullato=PASSATO;'; exception when others then r:=r||'grazie_annullato=negato;'; end;
  j:=public.evento_squadra_info(e3); r:=r||'info_annullato_n='||jsonb_array_length(j->'squadra')||';';
  j:=public.eventi_albo(50,0); r:=r||'albo_e1='||(j::text ~ e1::text)::text||';albo_e2='||(j::text ~ e2::text)::text||';albo_e3='||(j::text ~ e3::text)::text||';albo_e4='||(j::text ~ e4::text)::text||';';
  r:=r||'albo_ordine='||((j->'eventi'->0->>'inizio')::timestamptz >= (j->'eventi'->1->>'inizio')::timestamptz)::text||';';
  j:=public.eventi_albo(1000,-5); r:=r||'albo_limite='||(jsonb_array_length(j->'eventi')<=50)::text||';';
  -- 3) u3 (prenotazione non confermata, ma in squadra) e u2 (in squadra)
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',u3,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  begin perform public.evento_grazie_toggle(e1); r:=r||'grazie_non_confermato=PASSATO;'; exception when others then r:=r||'grazie_non_confermato=negato;'; end;
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',u2,'role','authenticated')::text, true);
  perform set_config('role','postgres', true);
  insert into public.evento_squadra(evento_id,member_id,ruolo) values (e1,'zz-s3','aiuto');
  perform set_config('role','authenticated', true);
  begin j:=public.evento_grazie_toggle(e1); r:=r||'grazie_se_stesso='||(j->>'mio')||'/'||(j->>'grazie')||';'; exception when others then r:=r||'grazie_se_stesso=negato;'; end;
  j:=public.socio_contributi('zz-s2'); r:=r||'grazie_ricevuti_da_compagno='||(j->>'grazie')||';';
  -- 4) esperienza: prima nessuna presenza → niente; poi presenze su e1 ed e4 (torneo)
  perform set_config('role','postgres', true);
  select coalesce((select xp from public.squadra_xp() where member_id='zz-s2'),0) into n; r:=r||'xp_senza_presenze='||n||';';
  update public.evento_pren set presente=true where evento_id in (e1,e4) and member_id='zz-s1';
  select xp into n from public.squadra_xp() where member_id='zz-s2'; r:=r||'xp_squadra='||n||';';
  select coalesce((select xp from public.squadra_xp() where member_id='zz-s3'),0) into n; r:=r||'xp_aiuto='||n||';';
  select dettaglio->'squadra'->>1 into s from public.member_xp() where member_id='zz-s2'; r:=r||'member_xp_dettaglio='||s||';';
  perform set_config('request.jwt.claims', json_build_object('sub',u1,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  j:=public.socio_contributi('zz-s2'); r:=r||'contrib_n='||(j->>'n')||';fam_ideatore='||coalesce(j->'fam'->>'ideatore','0')||';fam_narratore='||coalesce(j->'fam'->>'narratore','0')||';fam_braccio='||coalesce(j->'fam'->>'braccio','0')||';fam_org='||coalesce(j->'fam'->>'organizzatore','0')||';grazie_ricevuti='||(j->>'grazie')||';svolti='||(j->>'svolti')||';';
  -- 5) staff toglie
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',su,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  perform public.evento_squadra_togli(sid); perform set_config('role','postgres', true); select count(*) into n from public.evento_squadra where id=sid; r:=r||'staff_toglie_rimasti='||n||';';
  -- 6) anonimo
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  perform set_config('role','anon', true);
  begin perform public.evento_squadra_info(e1); r:=r||'anon_info=PASSATO;'; exception when others then r:=r||'anon_info=negato;'; end;
  begin perform public.eventi_albo(5,0); r:=r||'anon_albo=PASSATO;'; exception when others then r:=r||'anon_albo=negato;'; end;
  begin perform public.evento_grazie_toggle(e1); r:=r||'anon_grazie=PASSATO;'; exception when others then r:=r||'anon_grazie=negato;'; end;
  begin perform public.socio_contributi('zz-s2'); r:=r||'anon_contributi=PASSATO;'; exception when others then r:=r||'anon_contributi=negato;'; end;
  perform set_config('role','postgres', true);
  -- v41.27.1: squadra di una sola persona → non può ringraziare se stessa; prenotazione con ospiti riconosciuta
  perform set_config('role','postgres', true);
  set local session_replication_role = replica;
  insert into public.eventi(titolo,inizio,chiusura,posti) values ('ZZ solo',now()-interval '1 day',now()-interval '2 days',10) returning id into e2;
  insert into public.evento_squadra(evento_id,member_id,ruolo) values (e2,'zz-s2','ideatore');
  insert into public.evento_pren(evento_id,user_id,member_id,stato,ospite,ospiti_nomi) values (e2,u1,'zz-s1','confermata','Ospite X',array['Ospite X']);
  set local session_replication_role = origin;
  r:=r||'solo_se_stesso='||public.ev_puo_ringraziare(e2,'zz-s2')::text||';partecipante_con_ospiti='||public.ev_puo_ringraziare(e2,'zz-s1')::text||';';
  raise exception 'RISULTATI: %', r;
end $t$;
"""
out=q(SQL)
m=re.search(r'RISULTATI: ([^"\\]*)',out)
if not m: print('ERRORE',out[:1500]); sys.exit(1)
res=dict(x.split('=',1) for x in m.group(1).strip(';').split(';'))
attesi={'libero_pulito':'Cuoco_di_sala','doppione':'negato','doppione_libero':'negato','libero_41':'negato','libero_html':'negato','libero_vuoto':'negato',
 'ruolo_ignoto':'negato','socio_ignoto':'negato','socio_aggiunge':'negato','socio_toglie':'negato','select_diretto':'negato','insert_grazie_diretto':'negato',
 'squadra_xp_diretto':'negato','info_n':'3','info_puo':'true','info_senza_cognome':'true','grazie_1':'true/1','grazie_2':'false/0','grazie_3':'true/1',
 'grazie_futuro':'negato','grazie_annullato':'negato','info_annullato_n':'0','albo_e1':'true','albo_e2':'false','albo_e3':'false','albo_e4':'true','albo_ordine':'true','albo_limite':'true',
 'grazie_non_confermato':'negato','grazie_se_stesso':'true/2','xp_senza_presenze':'0','xp_squadra':'45','xp_aiuto':'15','member_xp_dettaglio':'45',
 'contrib_n':'2','fam_ideatore':'1','fam_narratore':'2','fam_braccio':'1','fam_org':'0','grazie_ricevuti':'1','svolti':'2','staff_toglie_rimasti':'0',
 'grazie_ricevuti_da_compagno':'1','solo_se_stesso':'false','partecipante_con_ospiti':'true',
 'anon_info':'negato','anon_albo':'negato','anon_grazie':'negato','anon_contributi':'negato'}
bad=0
for k,v in attesi.items():
    got=res.get(k); good=got==v
    print(('ok  ' if good else 'FAIL'),k,'=',got,'' if good else '(atteso '+v+')'); bad+=0 if good else 1
print('db-test v41.27:', len(attesi)-bad, '/', len(attesi)); sys.exit(1 if bad else 0)
