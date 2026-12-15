-- Prove DB v41.29.0 (BP-41 suggerimenti anonimi, BP-42 ospiti inseriti dallo staff). SOLO database LOCALE usa-e-getta.
-- Utenti di prova creati qui (nessun dato reale). Ogni controllo stampa ok/FAIL.
\set ON_ERROR_STOP 0
create temp table esiti(ok boolean, nome text);
create or replace function pg_temp.chk(c boolean, n text) returns void language sql as $$ insert into esiti values (coalesce(c,false), n) $$;
grant execute on function pg_temp.chk(boolean, text) to public; -- v41.29.2: le nuove funzioni non sono più eseguibili da PUBLIC per impostazione predefinita
-- utenti
insert into members(id,nome,cognome) values ('t41a','Anna','Prova'),('t41b','Bruno','Prova'),('t41m','Marta','Mod'),('t41p','Paolo','Pres');
insert into member_codes(member_id, code) values ('t41a','T41CODEA'),('t41b','T41CODEB'),('t41m','T41CODEM');
insert into auth.users(email, raw_user_meta_data) values ('t41a@example.test','{"code":"T41CODEA"}'),('t41b@example.test','{"code":"T41CODEB"}'),('t41m@example.test','{"code":"T41CODEM"}'),('t41p@example.test','{}');
insert into moderators(email) values ('t41m@example.test');
insert into privacy_consents(user_id,version) select id, coalesce((select value->>'version' from app_settings where key='privacy'),'1') from auth.users where email like 't41%@example.test' on conflict do nothing;
select pg_temp.chk((select count(*) from auth.users where email like 't41%@example.test')=4, 'utenti di prova creati');
create temp table uid_map as select email, id from auth.users where email like 't41%';
grant select on uid_map to authenticated, anon;
grant insert, select on esiti to authenticated, anon;

-- ===== sicurezza struttura =====
select pg_temp.chk((select relrowsecurity from pg_class where oid='public.suggerimenti'::regclass), 'RLS attiva su suggerimenti');
select pg_temp.chk((select relrowsecurity from pg_class where oid='public.suggerimenti_log'::regclass), 'RLS attiva su suggerimenti_log');
select pg_temp.chk((select relrowsecurity from pg_class where oid='public.evento_ospiti_staff'::regclass), 'RLS attiva su evento_ospiti_staff');
select pg_temp.chk(not exists(select 1 from pg_policies where tablename in ('suggerimenti','suggerimenti_log','evento_ospiti_staff')), 'nessuna policy sulle nuove tabelle');
select pg_temp.chk(not exists(select 1 from information_schema.role_table_grants where table_schema='public' and table_name in ('suggerimenti','suggerimenti_log','evento_ospiti_staff') and grantee in ('anon','authenticated','PUBLIC')), 'nessun privilegio diretto per anon/authenticated sulle nuove tabelle');
select pg_temp.chk(not exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and (p.proname like 'suggeriment%' or p.proname like 'evento_ospiti_staff%') and (has_function_privilege('anon', p.oid, 'execute') or not p.prosecdef or not exists(select 1 from unnest(coalesce(p.proconfig,'{}')) c where c like 'search_path=%'))), 'nuove funzioni: anon revocato, SECURITY DEFINER, search_path fisso');
select pg_temp.chk(not exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and (p.proname like 'suggeriment%' or p.proname like 'evento_ospiti_staff%') and not has_function_privilege('authenticated', p.oid, 'execute')), 'nuove funzioni eseguibili da authenticated');

-- ===== BP-41 =====
set role anon;
select pg_temp.chk(true, 'anon (i tentativi sotto devono fallire)');
\set ON_ERROR_STOP 0
reset role;

-- socio A invia
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41a@example.test'), 'email','t41a@example.test','role','authenticated')::text, true);
select public.suggerimento_invia('  Vorrei <b>più</b> giochi cooperativi  ') as r \gset a_
select pg_temp.chk((:'a_r'::jsonb)->>'stato'='nuovo', 'A invia un suggerimento');
select pg_temp.chk((public.suggerimenti_miei()->'ultimo'->>'testo')='Vorrei <b>più</b> giochi cooperativi', 'testo salvato senza spazi esterni');
select pg_temp.chk((public.suggerimenti_miei()->>'puo_inviare')='false', 'A non può inviarne un altro finché è nuovo');
do $$ begin perform public.suggerimento_invia('secondo'); insert into esiti values (false,'secondo invio rifiutato'); exception when others then insert into esiti values (sqlerrm like 'Hai già un suggerimento%', 'secondo invio rifiutato dal DB'); end $$;
do $$ begin perform public.suggerimento_invia(repeat('x',1001)); insert into esiti values (false,'1001 caratteri rifiutati'); exception when others then insert into esiti values (sqlerrm like '%1000 caratteri%', '1001 caratteri rifiutati'); end $$;
do $$ begin perform count(*) from public.suggerimenti; insert into esiti values (false,'lettura diretta negata'); exception when insufficient_privilege then insert into esiti values (true,'lettura diretta della tabella negata al socio'); end $$;
do $$ begin perform public.suggerimenti_staff(); insert into esiti values (false,'lista staff negata al socio'); exception when others then insert into esiti values (sqlerrm like 'Solo admin%', 'lista staff negata al socio'); end $$;
commit;

-- vincolo DB 1000
do $$ begin insert into public.suggerimenti(autore, testo) values ((select id from uid_map where email = 't41b@example.test'), repeat('y',1001)); insert into esiti values (false,'vincolo 1000'); exception when check_violation then insert into esiti values (true,'vincolo DB: massimo 1000 caratteri'); end $$;

-- socio B
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41b@example.test'), 'email','t41b@example.test','role','authenticated')::text, true);
select public.suggerimento_invia('Messaggio di B');
select pg_temp.chk((public.suggerimenti_miei()->'ultimo'->>'testo')='Messaggio di B', 'B vede solo il proprio suggerimento');
commit;

-- moderatore: staff
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41m@example.test'), 'email','t41m@example.test','role','authenticated')::text, true);
select public.suggerimenti_staff()::text as r \gset m_
select pg_temp.chk(:'m_r' not like '%autore%' and :'m_r' not like '%t41a@%' and :'m_r' not like '%'||(select id from uid_map where email = 't41a@example.test')::text||'%', 'la lista staff non contiene autore né email');
select pg_temp.chk((:'m_r'::jsonb->>'superadmin')='false', 'moderatore non è superadmin');
select e->>'id' as sid from jsonb_array_elements(public.suggerimenti_staff()->'lista') e where e->>'testo' like 'Vorrei%' \gset
create temp table if not exists ids(k text primary key, id uuid); grant select on ids to authenticated;
insert into ids select 'b', (e->>'id')::uuid from jsonb_array_elements(public.suggerimenti_staff()->'lista') e where e->>'testo' = 'Messaggio di B' on conflict (k) do update set id=excluded.id;
select public.suggerimento_stato(:'sid', 'valutazione');
do $$ begin perform public.suggerimento_nascondi((select id from ids where k='b'), true); insert into esiti values (false,'moderatore non nasconde'); exception when others then insert into esiti values (sqlerrm like 'Solo il superadmin%', 'il moderatore non può nascondere'); end $$;
do $$ begin perform public.suggerimento_rivela((select id from ids where k='b')); insert into esiti values (false,'moderatore non rivela'); exception when others then insert into esiti values (sqlerrm like 'Solo il superadmin%', 'il moderatore non può rivelare l''autore'); end $$;
commit;

-- A ora può inviare di nuovo
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41a@example.test'), 'email','t41a@example.test','role','authenticated')::text, true);
select pg_temp.chk((public.suggerimenti_miei()->>'puo_inviare')='true' and (public.suggerimenti_miei()->'ultimo'->>'stato')='valutazione', 'dopo «in valutazione» A può inviare di nuovo e vede lo stato');
select public.suggerimento_invia('Terzo di A');
commit;

-- superadmin (presidente)
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41p@example.test'), 'email','t41p@example.test','role','authenticated')::text, true);
select public.suggerimenti_staff()::text as r \gset p_
select pg_temp.chk((:'p_r'::jsonb->>'superadmin')='true', 'il presidente è superadmin');
select pg_temp.chk(:'p_r' not like '%autore%' and :'p_r' not like '%@example.test%' and :'p_r' not like '%'||(select id from uid_map where email = 't41b@example.test')::text||'%', 'nemmeno il superadmin vede l''autore nella lista normale');
do $$ begin perform public.suggerimento_rivela((select id from ids where k='b')); insert into esiti values (false,'rivela non nascosto'); exception when others then insert into esiti values (sqlerrm like '%solo per un messaggio nascosto%', 'superadmin non rivela l''autore di un messaggio non nascosto'); end $$;
select public.suggerimento_nascondi((select id from ids where k='b'), true);
select public.suggerimento_rivela((select id from ids where k='b'))::text as r \gset rv_
select pg_temp.chk(:'rv_r' like '%Bruno%' and :'rv_r' like '%t41b@example.test%', 'superadmin rivela l''autore di un messaggio nascosto');
select pg_temp.chk((select count(*) from jsonb_array_elements(public.suggerimenti_log_lista()) l where l->>'suggerimento_id'=(select id from ids where k='b')::text and l->>'azione'='rivelato')=1, 'la rivelazione è registrata nel log');
select pg_temp.chk(jsonb_array_length(public.suggerimenti_log_lista())>=2, 'il superadmin legge il registro');
commit;

-- moderatore non vede i nascosti; B può reinviare dopo il nascondimento
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41m@example.test'), 'email','t41m@example.test','role','authenticated')::text, true);
select pg_temp.chk(public.suggerimenti_staff()::text not like '%Messaggio di B%', 'un messaggio nascosto sparisce dalla lista dello staff');
do $$ begin perform public.suggerimenti_log_lista(); insert into esiti values (false,'log moderatore'); exception when others then insert into esiti values (true, 'il moderatore non legge il registro'); end $$;
commit;
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41b@example.test'), 'email','t41b@example.test','role','authenticated')::text, true);
select pg_temp.chk((public.suggerimenti_miei()->>'puo_inviare')='true', 'dopo il nascondimento B può inviare un altro suggerimento');
commit;

-- ===== BP-42 =====
insert into eventi(titolo, inizio, chiusura, posti, max_ospiti) values ('Evento prova 41', now()+interval '3 days', now()+interval '2 days', 4, 2) returning id as ev \gset
insert into eventi(titolo, inizio, chiusura, posti, max_ospiti) values ('Evento senza ospiti', now()+interval '3 days', now()+interval '2 days', 10, 0) returning id as ev0 \gset
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41a@example.test'), 'email','t41a@example.test','role','authenticated')::text, true);
do $$ begin perform public.evento_ospiti_staff_aggiungi((select id from eventi where titolo='Evento prova 41'), array['Ospite X']); insert into esiti values (false,'socio non aggiunge'); exception when others then insert into esiti values (sqlerrm like 'Solo admin%', 'un socio non può inserire ospiti dello staff'); end $$;
commit;
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41m@example.test'), 'email','t41m@example.test','role','authenticated')::text, true);
select public.evento_ospiti_staff_aggiungi(:'ev', array['Ospite Uno',' Ospite  Due ']) as n \gset g_
select pg_temp.chk(:'g_n'='2', 'il moderatore inserisce 2 ospiti senza essere iscritto');
select pg_temp.chk(public.ev_occupati(:'ev')=2, 'ogni ospite dello staff occupa un posto');
select pg_temp.chk(not exists(select 1 from evento_pren where evento_id=:'ev' and user_id=(select id from uid_map where email = 't41m@example.test')), 'il moderatore non risulta iscritto');
select public.evento_ospiti_staff_lista(:'ev')::text as r \gset gl_
select pg_temp.chk(:'gl_r' like '%Ospite Due%' and :'gl_r' like '%Marta%', 'nell''elenco si vede chi ha inserito l''ospite');
do $$ begin perform public.evento_ospiti_staff_aggiungi((select id from eventi where titolo='Evento prova 41'), array['Ospite Tre','Ospite Quattro','Ospite Cinque']); insert into esiti values (false,'capienza'); exception when others then insert into esiti values (sqlerrm like 'Posti insufficienti%', 'capienza rispettata: niente ospiti oltre i posti');
end $$;
do $$ begin perform public.evento_ospiti_staff_aggiungi((select id from eventi where titolo='Evento senza ospiti'), array['Ospite']); insert into esiti values (false,'no ospiti'); exception when others then insert into esiti values (sqlerrm like 'Ospiti non ammessi%', 'evento senza ospiti: inserimento rifiutato'); end $$;
do $$ begin perform public.evento_ospiti_staff_aggiungi((select id from eventi where titolo='Evento prova 41'), array['']); insert into esiti values (false,'nome vuoto'); exception when others then insert into esiti values (sqlerrm like 'Scrivi il nome%', 'nome vuoto rifiutato'); end $$;
select pg_temp.chk((public.evento_info(:'ev')->>'occupati')::int=2 and (public.evento_info(:'ev')->>'ospiti_staff')::int=2, 'evento_info conta gli ospiti dello staff');
commit;
-- socio A prenota con un ospite: 2 staff + A + 1 = 4
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41a@example.test'), 'email','t41a@example.test','role','authenticated')::text, true);
select public.evento_prenota(:'ev', array['Amico di A']);
commit;
select pg_temp.chk(public.ev_occupati(:'ev')=4, 'prenotazione socio + ospite sommate agli ospiti dello staff');
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41b@example.test'), 'email','t41b@example.test','role','authenticated')::text, true);
select public.evento_prenota(:'ev', '{}'::text[]) as st \gset b_
commit;
select pg_temp.chk(:'b_st'='attesa', 'evento pieno: il socio successivo va in lista d''attesa');
-- staff toglie un ospite -> promozione
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 't41p@example.test'), 'email','t41p@example.test','role','authenticated')::text, true);
do $$ begin perform public.evento_ospiti_staff_aggiungi((select id from eventi where titolo='Evento prova 41'), array['Salta coda']); insert into esiti values (false,'lista attesa'); exception when others then insert into esiti values (sqlerrm like '%lista d''attesa%', 'con lista d''attesa lo staff non inserisce ospiti'); end $$;
select public.evento_ospiti_staff_togli((select (e->>'id')::uuid from jsonb_array_elements(public.evento_ospiti_staff_lista(:'ev')) e where e->>'nome'='Ospite Uno'));
commit;
select pg_temp.chk((select stato from evento_pren where evento_id=:'ev' and user_id=(select id from uid_map where email = 't41b@example.test'))='confermata', 'tolto un ospite, il primo in lista d''attesa viene promosso');
select pg_temp.chk(public.ev_occupati(:'ev')=4, 'posti occupati coerenti dopo la rimozione');

-- ===== anon: nessuna delle nuove funzioni né tabelle =====
set role anon;
do $$ declare f text; begin
 foreach f in array array['suggerimenti_miei()','suggerimento_invia(''x'')','suggerimenti_staff()','suggerimento_stato(gen_random_uuid(),''fatto'')','suggerimento_nascondi(gen_random_uuid(),true)','suggerimento_rivela(gen_random_uuid())','suggerimenti_log_lista()','evento_ospiti_staff_lista(gen_random_uuid())','evento_ospiti_staff_aggiungi(gen_random_uuid(),array[''x''])','evento_ospiti_staff_togli(gen_random_uuid())','evento_ospiti_staff_presente(gen_random_uuid(),true)'] loop
  begin execute 'select public.'||f; insert into esiti values (false,'anon NON deve eseguire '||f);
  exception when insufficient_privilege then insert into esiti values (true,'anon non esegue '||split_part(f,'(',1));
  when others then insert into esiti values (false,'anon: errore inatteso su '||f||': '||sqlerrm); end;
 end loop;
 foreach f in array array['suggerimenti','suggerimenti_log','evento_ospiti_staff'] loop
  begin execute 'select count(*) from public.'||f; insert into esiti values (false,'anon legge '||f);
  exception when insufficient_privilege then insert into esiti values (true,'anon non legge la tabella '||f); end;
 end loop;
end $$;
reset role;

select case when ok then 'ok   ' else 'FAIL ' end || nome from esiti;
select 'TOTALE ' || count(*) filter (where ok) || '/' || count(*) from esiti;
