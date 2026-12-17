-- Prove DB v41.30.0 (badge donatori, aggiornamento 0005). SOLO database LOCALE usa-e-getta.
-- Utenti di prova creati qui (nessun dato reale). Ogni controllo stampa ok/FAIL.
\set ON_ERROR_STOP 0
create temp table esiti(ok boolean, nome text);
create or replace function pg_temp.chk(c boolean, n text) returns void language sql as $$ insert into esiti values (coalesce(c,false), n) $$;
grant execute on function pg_temp.chk(boolean, text) to public;
-- utenti: due soci, un moderatore, un admin
insert into members(id,nome,cognome) values ('d30a','Alba','Dono'),('d30b','Bice','Dono'),('d30m','Mino','Mod'),('d30p','Pina','Adm');
insert into member_codes(member_id, code) values ('d30a','D30CODEA'),('d30b','D30CODEB'),('d30m','D30CODEM'),('d30p','D30CODEP');
insert into auth.users(email, raw_user_meta_data) values ('d30a@example.test','{"code":"D30CODEA"}'),('d30b@example.test','{"code":"D30CODEB"}'),('d30m@example.test','{"code":"D30CODEM"}'),('d30p@example.test','{"code":"D30CODEP"}');
insert into moderators(email) values ('d30m@example.test');
insert into admins(email) values ('d30p@example.test');
insert into privacy_consents(user_id,version) select id, coalesce((select value->>'version' from app_settings where key='privacy'),'1') from auth.users where email like 'd30%@example.test' on conflict do nothing;
select pg_temp.chk((select count(*) from members where id like 'd30%' and user_id is not null)=4, 'utenti di prova collegati ai soci');
create temp table uid_map as select email, id from auth.users where email like 'd30%';
grant select on uid_map to authenticated, anon;
grant insert, select on esiti to authenticated, anon;

-- ===== struttura e privilegi =====
select pg_temp.chk((select prosecdef and exists(select 1 from unnest(coalesce(proconfig,'{}')) c where c like 'search_path=%') from pg_proc where proname='staff_donatore_livello'), 'staff_donatore_livello: SECURITY DEFINER con search_path fisso');
select pg_temp.chk(not has_function_privilege('anon','public.staff_donatore_livello(text,integer)','execute'), 'anon NON può eseguire staff_donatore_livello');
select pg_temp.chk(has_function_privilege('authenticated','public.staff_donatore_livello(text,integer)','execute'), 'authenticated può eseguire staff_donatore_livello');
select pg_temp.chk(not exists(select 1 from pg_proc p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a where p.proname='staff_donatore_livello' and a.grantee=0 and a.privilege_type='EXECUTE'), 'PUBLIC senza execute su staff_donatore_livello');
select pg_temp.chk(not has_function_privilege('authenticated','public.rc_donatori_catalogo()','execute') and not has_function_privilege('anon','public.rc_donatori_catalogo()','execute'), 'rc_donatori_catalogo solo interna');
select pg_temp.chk(public.rc_icona_ok('gemma-ametista') and public.rc_icona_ok('gemma-rubino') and public.rc_icona_ok('gemma-diamante') and public.rc_icona_ok('lavatrice') and not public.rc_icona_ok('gemma-falsa'), 'elenco chiuso delle icone con le gemme e la lavatrice');
select pg_temp.chk(public.rc_avatar_ok('lavatrice-av') and not public.rc_avatar_ok('lavatrice-x') and char_length('lavatrice-av')<=16, 'elenco chiuso degli avatar con lavatrice-av (max 16 caratteri)');
select pg_temp.chk((select count(*) from ricompense where id like 'donatore-%')=0, 'l''aggiornamento non inserisce righe di catalogo');
select pg_temp.chk(exists(select 1 from pg_indexes where indexname='socio_ricompense_un_donatore'), 'indice unico: un solo livello donatore per socio');
select pg_temp.chk(not exists(select 1 from information_schema.columns where table_schema='public' and table_name in ('ricompense','socio_ricompense','socio_ricompensa_scelte') and column_name ~* 'import|euro|donazion|somma|nota|dettagl'), 'nessuna colonna per importi o dettagli delle donazioni nelle tabelle delle ricompense');

-- ===== anon =====
set role anon;
do $$ begin perform public.staff_donatore_livello('d30a', 1); insert into esiti values (false,'anon rifiutato'); exception when insufficient_privilege then insert into esiti values (true,'anon: execute negato su staff_donatore_livello'); when others then insert into esiti values (false,'anon: errore inatteso '||sqlerrm); end $$;
reset role;

-- ===== socio (non staff) =====
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 'd30a@example.test'), 'email','d30a@example.test','role','authenticated')::text, true);
do $$ begin perform public.staff_donatore_livello('d30a', 4); insert into esiti values (false,'socio rifiutato'); exception when others then insert into esiti values (sqlerrm like 'Solo admin%', 'socio non staff: rifiutato'); end $$;
do $$ begin perform public.ricompensa_assegna('d30a','donatore-4',true); insert into esiti values (false,'assegna generica donatore rifiutata'); exception when others then insert into esiti values (true, 'socio: ricompensa_assegna rifiutata'); end $$;
do $$ begin perform count(*) from public.socio_ricompense; insert into esiti values (false,'lettura diretta negata'); exception when insufficient_privilege then insert into esiti values (true,'socio: niente lettura diretta di socio_ricompense'); end $$;
commit;

-- ===== moderatore (staff) =====
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 'd30m@example.test'), 'email','d30m@example.test','role','authenticated')::text, true);
select pg_temp.chk((public.staff_donatore_livello('d30a', 1)->>'livello')='1', 'moderatore assegna il livello 1');
do $$ begin perform public.staff_donatore_livello('d30a', 5); insert into esiti values (false,'livello 5 rifiutato'); exception when others then insert into esiti values (sqlerrm like 'Livello non valido%', 'livello 5 rifiutato'); end $$;
do $$ begin perform public.staff_donatore_livello('d30a', -1); insert into esiti values (false,'livello -1 rifiutato'); exception when others then insert into esiti values (sqlerrm like 'Livello non valido%', 'livello -1 rifiutato'); end $$;
do $$ begin perform public.staff_donatore_livello('d30a', null); insert into esiti values (false,'livello null rifiutato'); exception when others then insert into esiti values (sqlerrm like 'Livello non valido%', 'livello vuoto rifiutato'); end $$;
do $$ begin perform public.staff_donatore_livello('<script>', 1); insert into esiti values (false,'socio non valido'); exception when others then insert into esiti values (sqlerrm like 'Socio non valido%', 'identificativo socio non valido rifiutato'); end $$;
do $$ begin perform public.staff_donatore_livello('nessuno', 1); insert into esiti values (false,'socio inesistente'); exception when others then insert into esiti values (sqlerrm like 'Socio non trovato%', 'socio inesistente rifiutato'); end $$;
select public.staff_donatore_livello('d30a', 3);
select public.staff_donatore_livello('d30a', 4);
commit;
select pg_temp.chk((select count(*) from ricompense where id ~ '^donatore-[1-4]$')=4, 'catalogo: 4 livelli creati al primo uso');
select pg_temp.chk((select string_agg(ricompensa_id,',') from socio_ricompense where member_id='d30a' and ricompensa_id like 'donatore-%')='donatore-4', 'un solo livello per socio (resta solo l''ultimo, 4)');
select pg_temp.chk((select cornice='oro' and avatar_sbloccati=array['lavatrice-av'] and icona='lavatrice' and priorita=55 and nome='Chi più spende meno spende' from ricompense where id='donatore-4'), 'livello 4: lavatrice, cornice d''oro, avatar lavatrice-av, priorità 55');
select pg_temp.chk((select array_agg(priorita order by id)=array[40,45,50,55] and bool_and(priorita between 40 and 55) from ricompense where id like 'donatore-%'), 'priorità 40-55');
select pg_temp.chk((select array_agg(icona order by id)=array['gemma-ametista','gemma-rubino','gemma-diamante','lavatrice'] from ricompense where id like 'donatore-%'), 'icone: ametista, rubino, diamante, lavatrice');
-- vincolo DB diretto (anche senza la funzione)
do $$ begin insert into socio_ricompense(member_id,ricompensa_id) values ('d30a','donatore-2'); insert into esiti values (false,'indice unico'); exception when unique_violation then insert into esiti values (true,'vincolo DB: secondo livello per lo stesso socio rifiutato'); end $$;
select pg_temp.chk(exists(select 1 from pg_constraint where conname='ricompense_avatar_chk'), 'vincolo ricompense_avatar_chk presente');
do $$ begin insert into ricompense(id,nome,avatar_sbloccati) values ('zz-prova','Prova',array['avatar-falso']); insert into esiti values (false,'avatar_chk'); exception when check_violation then insert into esiti values (true,'vincolo DB: avatar fuori elenco rifiutato'); end $$;

-- ===== socio con livello 4: avatar lavatrice =====
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 'd30a@example.test'), 'email','d30a@example.test','role','authenticated')::text, true);
select public.update_my_profile(null,'lavatrice-av',null,null,null);
select pg_temp.chk((select avatar from members where id='d30a')='lavatrice-av', 'livello 4: il socio sceglie l''avatar lavatrice');
select pg_temp.chk(jsonb_path_exists(public.ricompense_stato(), '$.assegnate[*] ? (@.member_id == "d30a" && @.ricompensa_id == "donatore-4")'), 'il badge è visibile agli altri soci (ricompense_stato)');
select pg_temp.chk(public.ricompense_stato()::text !~* 'euro|import|donazion', 'ricompense_stato non espone importi');
commit;
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 'd30b@example.test'), 'email','d30b@example.test','role','authenticated')::text, true);
do $$ begin perform public.update_my_profile(null,'lavatrice-av',null,null,null); insert into esiti values (false,'avatar non sbloccato'); exception when others then insert into esiti values (sqlerrm like 'Avatar non sbloccato%', 'senza livello 4 l''avatar lavatrice è rifiutato'); end $$;
commit;

-- ===== admin: abbassa e azzera; funzioni generiche bloccate =====
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 'd30p@example.test'), 'email','d30p@example.test','role','authenticated')::text, true);
select public.staff_donatore_livello('d30a', 2);
commit;
select pg_temp.chk((select avatar from members where id='d30a') is null, 'livello abbassato sotto il 4: avatar lavatrice tolto');
select pg_temp.chk((select string_agg(ricompensa_id,',') from socio_ricompense where member_id='d30a' and ricompensa_id like 'donatore-%')='donatore-2', 'livello abbassato a 2');
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 'd30p@example.test'), 'email','d30p@example.test','role','authenticated')::text, true);
select public.staff_donatore_livello('d30a', 0);
commit;
select pg_temp.chk(not exists(select 1 from socio_ricompense where member_id='d30a' and ricompensa_id like 'donatore-%'), 'livello 0: badge tolto');
begin; set local role authenticated; select set_config('request.jwt.claims', json_build_object('sub', (select id from uid_map where email = 'd30p@example.test'), 'email','d30p@example.test','role','authenticated')::text, true);
select public.staff_donatore_livello('d30b', 1);
do $$ begin perform public.ricompensa_assegna('d30b','donatore-3',true); insert into esiti values (false,'assegna generica'); exception when others then insert into esiti values (sqlerrm like 'Il badge donatore%', 'ricompensa_assegna rifiuta i livelli donatore'); end $$;
do $$ begin perform public.ricompensa_elimina('donatore-1'); insert into esiti values (false,'elimina'); exception when others then insert into esiti values (sqlerrm like 'I livelli donatore%', 'ricompensa_elimina rifiuta i livelli donatore'); end $$;
do $$ begin perform public.ricompensa_salva('{"id":"donatore-1","nome":"Altro"}'::jsonb); insert into esiti values (false,'salva'); exception when others then insert into esiti values (sqlerrm like 'I livelli donatore%', 'ricompensa_salva rifiuta i livelli donatore'); end $$;
do $$ begin perform public.ricompensa_salva('{"id":"altra-prova","nome":"Altra","icona":"gemma-rubino"}'::jsonb); insert into esiti values (false,'icona riservata'); exception when others then insert into esiti values (sqlerrm like 'Icona riservata%', 'icona gemma riservata ai livelli donatore'); end $$;
do $$ begin perform public.ricompensa_salva('{"id":"altra-prova","nome":"Altra","avatar":["lavatrice-av"]}'::jsonb); insert into esiti values (false,'avatar riservato'); exception when others then insert into esiti values (sqlerrm like 'Avatar riservato%', 'avatar lavatrice riservato al livello 4'); end $$;
select pg_temp.chk(public.ricompensa_salva('{"id":"altra-prova","nome":"Altra","icona":"coppa"}'::jsonb)='altra-prova', 'le altre ricompense si salvano come prima');
select public.ricompensa_elimina('altra-prova');
commit;
select pg_temp.chk((select string_agg(ricompensa_id,',') from socio_ricompense where member_id='d30b' and ricompensa_id like 'donatore-%')='donatore-1', 'il secondo socio ha il suo livello');

-- pulizia dei dati di prova
delete from socio_ricompense where member_id like 'd30%';
delete from members where id like 'd30%';
delete from auth.users where email like 'd30%@example.test';
delete from admins where email='d30p@example.test';
delete from moderators where email='d30m@example.test';

select case when ok then 'ok   ' else 'FAIL ' end || nome from esiti;
select 'TOTALE ' || count(*) filter (where ok) || '/' || count(*) from esiti;
