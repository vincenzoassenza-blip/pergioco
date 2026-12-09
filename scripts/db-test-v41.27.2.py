#!/usr/bin/env python3
"""v41.27.2 — prova badge già visti, «Chiudi/Riapri evento» e pagina pubblica dell'evento sul database di TEST (mai produzione).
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
declare u1 uuid:='00000000-0000-4000-8000-0000000000d1'; u2 uuid:='00000000-0000-4000-8000-0000000000d2'; su uuid;
  e1 uuid; e2 uuid; e3 uuid; e4 uuid; e5 uuid; r text:=''; n int; j jsonb; pid uuid;
begin
  set local session_replication_role = replica;
  insert into auth.users(id,aud,role,email) values (u1,'authenticated','authenticated','zz-bv1@example.invalid'),(u2,'authenticated','authenticated','zz-bv2@example.invalid');
  insert into public.privacy_consents(user_id,version) values (u1,public.privacy_current_version()),(u2,public.privacy_current_version());
  insert into public.members(id,nome,cognome,active,user_id) values ('zz-b1','Zeta','Uno',true,u1),('zz-b2','Zeta','Due',true,u2);
  insert into public.eventi(titolo,inizio,chiusura,posti,descrizione,luogo,immagine,quota) values ('ZZ iniziato',now()-interval '1 hour',now()-interval '2 hours',10,'Desc <b>x</b>','Sede','https://example.com/a.png',5) returning id into e1;
  insert into public.eventi(titolo,inizio,chiusura,posti) values ('ZZ futuro',now()+interval '3 days',now()+interval '2 days',10) returning id into e2;
  insert into public.eventi(titolo,inizio,chiusura,posti,annullato) values ('ZZ annullato',now()-interval '3 hours',now()-interval '4 hours',10,true) returning id into e3;
  insert into public.eventi(titolo,inizio,chiusura,posti,solo_soci) values ('ZZ soci',now()+interval '3 days',now()+interval '2 days',10,true) returning id into e4;
  insert into public.eventi(titolo,inizio,chiusura,posti,immagine) values ('ZZ img',now()+interval '3 days',now()+interval '2 days',10,null) returning id into e5;
  insert into public.evento_pren(evento_id,user_id,member_id,stato) values (e1,u1,'zz-b1','confermata') returning id into pid;
  insert into public.evento_squadra(evento_id,member_id,ruolo) values (e1,'zz-b2','ideatore');
  set local session_replication_role = origin;
  select a.user_id into su from public.admins a where a.user_id is not null limit 1;
  if su is null then raise exception 'RISULTATI: nessun admin di prova'; end if;
  -- 1) badge già visti (socio u1)
  perform set_config('request.jwt.claims', json_build_object('sub',u1,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  j:=public.badge_visti_leggi(); r:=r||'bv_iniziale='||(j->>'inizializzato')||'/'||jsonb_array_length(j->'chiavi')||';';
  j:=public.badge_visti_segna(array['b:prima','sq:ideatore:1','ev:5']); r:=r||'bv_segna1='||(j->>'nuove')||'/'||(j->>'totale')||';';
  j:=public.badge_visti_segna(array['b:prima','b:p10']); r:=r||'bv_segna2='||(j->>'nuove')||'/'||(j->>'totale')||';';
  j:=public.badge_visti_leggi(); r:=r||'bv_letti='||(j->>'inizializzato')||'/'||jsonb_array_length(j->'chiavi')||';';
  begin perform public.badge_visti_segna(array['<script>']); r:=r||'bv_html=PASSATO;'; exception when others then r:=r||'bv_html=negato;'; end;
  begin perform public.badge_visti_segna(array[repeat('a',81)]); r:=r||'bv_lunga=PASSATO;'; exception when others then r:=r||'bv_lunga=negato;'; end;
  begin perform public.badge_visti_segna(array(select 'k'||g from generate_series(1,301) g)); r:=r||'bv_troppe=PASSATO;'; exception when others then r:=r||'bv_troppe=negato;'; end;
  begin perform public.badge_visti_segna(null); r:=r||'bv_null=PASSATO;'; exception when others then r:=r||'bv_null=negato;'; end;
  begin select count(*) into n from public.badge_visti; r:=r||'bv_select_diretto=PASSATO;'; exception when others then r:=r||'bv_select_diretto=negato;'; end;
  begin insert into public.badge_visti(member_id,chiavi) values ('zz-b2','{x}'); r:=r||'bv_insert_diretto=PASSATO;'; exception when others then r:=r||'bv_insert_diretto=negato;'; end;
  -- u2 vede solo il proprio elenco
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',u2,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  j:=public.badge_visti_leggi(); r:=r||'bv_altro_socio='||(j->>'inizializzato')||'/'||jsonb_array_length(j->'chiavi')||';';
  -- 2) chiudi / riapri: il socio non può
  begin perform public.evento_chiudi(e1); r:=r||'socio_chiude=PASSATO;'; exception when others then r:=r||'socio_chiude=negato;'; end;
  begin update public.eventi set concluso_il=now() where id=e1; get diagnostics n=row_count; r:=r||'socio_update_diretto='||n||';'; exception when others then r:=r||'socio_update_diretto=negato;'; end;
  -- staff
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',su,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  perform set_config('role','postgres', true); r:=r||'svolto_prima='||public.ev_svolto(e1)::text||';'; perform set_config('role','authenticated', true);
  begin perform public.evento_chiudi(e2); r:=r||'chiudi_futuro=PASSATO;'; exception when others then r:=r||'chiudi_futuro=negato;'; end;
  begin perform public.evento_chiudi(e3); r:=r||'chiudi_annullato=PASSATO;'; exception when others then r:=r||'chiudi_annullato=negato;'; end;
  begin update public.eventi set concluso_il=now() where id=e1; r:=r||'staff_update_concluso=PASSATO;'; exception when others then r:=r||'staff_update_concluso=negato;'; end;
  j:=public.evento_chiudi(e1); r:=r||'chiudi_ok='||(j ? 'concluso_il')::text||';';
  begin perform public.evento_chiudi(e1); r:=r||'chiudi_due_volte=PASSATO;'; exception when others then r:=r||'chiudi_due_volte=negato;'; end;
  perform set_config('role','postgres', true); r:=r||'svolto_dopo='||public.ev_svolto(e1)::text||';'; perform set_config('role','authenticated', true);
  perform set_config('role','postgres', true);
  select coalesce((select xp from public.squadra_xp() where member_id='zz-b2'),0) into n; r:=r||'xp_squadra_concluso='||n||';';
  select count(*) into n from public.evento_audit where evento_id=e1 and azione='evento_chiuso'; r:=r||'audit_chiuso='||n||';';
  perform set_config('role','authenticated', true);
  begin update public.eventi set titolo='ZZ cambiato' where id=e1; r:=r||'modifica_concluso=PASSATO;'; exception when others then r:=r||'modifica_concluso=negato;'; end;
  begin perform public.evento_staff(pid,'presente',null,true); r:=r||'presenza_concluso=PASSATO;'; exception when others then r:=r||'presenza_concluso=negato;'; end;
  begin perform public.evento_squadra_aggiungi(e1,'zz-b1','aiuto',null); r:=r||'squadra_concluso=PASSATO;'; exception when others then r:=r||'squadra_concluso=negato;'; end;
  -- socio: prenotare/annullare negato, Grazie permesso
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',u2,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  begin perform public.evento_prenota(e1,'{}'::text[]); r:=r||'prenota_concluso=PASSATO;'; exception when others then r:=r||'prenota_concluso=negato;'; end;
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',u1,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  begin perform public.evento_annulla(e1); r:=r||'annulla_concluso=PASSATO;'; exception when others then r:=r||'annulla_concluso=negato;'; end;
  begin j:=public.evento_grazie_toggle(e1); r:=r||'grazie_concluso='||(j->>'mio')||';'; exception when others then r:=r||'grazie_concluso=negato;'; end;
  -- staff riapre
  perform set_config('role','postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub',su,'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
  perform public.evento_riapri(e1);
  perform set_config('role','postgres', true); r:=r||'svolto_riaperto='||public.ev_svolto(e1)::text||';'; perform set_config('role','authenticated', true);
  begin perform public.evento_riapri(e1); r:=r||'riapri_due_volte=PASSATO;'; exception when others then r:=r||'riapri_due_volte=negato;'; end;
  begin update public.eventi set titolo='ZZ cambiato' where id=e1; r:=r||'modifica_riaperto=ok;'; exception when others then r:=r||'modifica_riaperto=negato;'; end;
  perform set_config('role','postgres', true);
  select count(*) into n from public.evento_audit where evento_id=e1 and azione='evento_riaperto'; r:=r||'audit_riaperto='||n||';';
  -- 3) pagina pubblica: anon
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  perform set_config('role','anon', true);
  j:=public.evento_pubblico(e2); r:=r||'pub_aperto='||(j->>'titolo')||';pub_campi='||(select string_agg(k,',' order by k) from jsonb_object_keys(j) k)||';';
  j:=public.evento_pubblico(e1); r:=r||'pub_quota_assente='||(not (j ? 'quota'))::text||';pub_desc_grezza='||(j->>'descrizione')||';';
  r:=r||'pub_annullato='||coalesce(public.evento_pubblico(e3)::text,'null')||';pub_soci='||coalesce(public.evento_pubblico(e4)::text,'null')||';';
  r:=r||'pub_ignoto='||coalesce(public.evento_pubblico(gen_random_uuid())::text,'null')||';pub_img_js='||coalesce(public.evento_pubblico(e5)->>'immagine','null')||';';
  begin select count(*) into n from public.eventi; r:=r||'anon_elenco=PASSATO;'; exception when others then r:=r||'anon_elenco=negato;'; end;
  begin perform public.badge_visti_leggi(); r:=r||'anon_bv=PASSATO;'; exception when others then r:=r||'anon_bv=negato;'; end;
  begin perform public.evento_chiudi(e1); r:=r||'anon_chiudi=PASSATO;'; exception when others then r:=r||'anon_chiudi=negato;'; end;
  perform set_config('role','postgres', true);
  raise exception 'RISULTATI: %', r;
end $t$;
"""
out=q(SQL)
m=re.search(r'RISULTATI: ([^"\\]*)',out)
if not m: print('ERRORE',out[:1500]); sys.exit(1)
res=dict(x.split('=',1) for x in m.group(1).strip(';').split(';'))
attesi={'bv_iniziale':'false/0','bv_segna1':'3/3','bv_segna2':'1/4','bv_letti':'true/4','bv_html':'negato','bv_lunga':'negato','bv_troppe':'negato','bv_null':'negato',
 'bv_select_diretto':'negato','bv_insert_diretto':'negato','bv_altro_socio':'false/0',
 'socio_chiude':'negato','socio_update_diretto':'0','svolto_prima':'false','chiudi_futuro':'negato','chiudi_annullato':'negato','staff_update_concluso':'negato',
 'chiudi_ok':'true','chiudi_due_volte':'negato','svolto_dopo':'true','xp_squadra_concluso':'15','audit_chiuso':'1','modifica_concluso':'negato','presenza_concluso':'negato',
 'squadra_concluso':'negato','prenota_concluso':'negato','annulla_concluso':'negato','grazie_concluso':'true','svolto_riaperto':'false','riapri_due_volte':'negato',
 'modifica_riaperto':'ok','audit_riaperto':'1','pub_aperto':'ZZ futuro','pub_campi':'concluso,descrizione,immagine,inizio,luogo,titolo','pub_quota_assente':'true',
 'pub_desc_grezza':'Desc <b>x</b>','pub_annullato':'null','pub_soci':'null','pub_ignoto':'null','pub_img_js':'null','anon_elenco':'negato','anon_bv':'negato','anon_chiudi':'negato'}
bad=0
for k,v in attesi.items():
    got=res.get(k); good=got==v
    print(('ok  ' if good else 'FAIL'),k,'=',got,'' if good else '(atteso '+v+')'); bad+=0 if good else 1
print('db-test v41.27.2:', len(attesi)-bad, '/', len(attesi)); sys.exit(1 if bad else 0)
