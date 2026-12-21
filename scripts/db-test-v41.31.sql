-- Prove locali su database usa-e-getta per v41.31.0 (aggiornamento 0006):
-- prenotazione di un socio da parte dello staff e sostituzione ospite -> socio.
\set ON_ERROR_STOP on
create temp table esiti(ok boolean, nome text);
create or replace function pg_temp.chk(c boolean, m text) returns void language sql as $$ insert into esiti values (coalesce(c,false), m) $$;
grant execute on function pg_temp.chk(boolean, text) to public;
grant insert, select on esiti to authenticated, anon;

-- soci e codici di prova (prefisso e31)
insert into members(id, nome, cognome, active, sospeso) values
  ('e31p', 'Pina', 'Adm', true, false),
  ('e31m', 'Mino', 'Mod', true, false),
  ('e31a', 'Anna', 'Alfa', true, false),
  ('e31b', 'Bruno', 'Beta', true, false),
  ('e31c', 'Carla', 'Gamma', true, false),
  ('e31d', 'Dario', 'Delta', true, false),
  ('e31noacc', 'Nino', 'Senza', true, false),
  ('e31off', 'Olga', 'Off', true, false),
  ('e31sosp', 'Sandro', 'Sosp', true, false);
insert into member_codes(member_id, code) values
  ('e31p','E31CODEP'),('e31m','E31CODEM'),('e31a','E31CODEA'),('e31b','E31CODEB'),
  ('e31c','E31CODEC'),('e31d','E31CODED'),('e31off','E31CODEO'),('e31sosp','E31CODES');
insert into auth.users(email, raw_user_meta_data) values
  ('e31p@example.test', '{"code":"E31CODEP"}'),
  ('e31m@example.test', '{"code":"E31CODEM"}'),
  ('e31a@example.test', '{"code":"E31CODEA"}'),
  ('e31b@example.test', '{"code":"E31CODEB"}'),
  ('e31c@example.test', '{"code":"E31CODEC"}'),
  ('e31d@example.test', '{"code":"E31CODED"}'),
  ('e31off@example.test', '{"code":"E31CODEO"}'),
  ('e31sosp@example.test', '{"code":"E31CODES"}');
update members set active = false where id = 'e31off';
update members set sospeso = true where id = 'e31sosp';
insert into admins(email) values ('e31p@example.test') on conflict do nothing;
insert into moderators(email) values ('e31m@example.test') on conflict do nothing;

create temp table e31_u as select id, email from auth.users where email like 'e31%@example.test';
grant select on e31_u to authenticated, anon;
insert into privacy_consents(user_id, version)
  select id, coalesce((select value->>'version' from app_settings where key='privacy'),'1')
    from e31_u on conflict do nothing;

-- eventi di prova:
-- ev1: 3 posti, max_ospiti 2, chiusura nel passato (prenotazioni chiuse!)
-- ev_ann: annullato
insert into eventi(id, titolo, inizio, chiusura, posti, max_ospiti, annullato) values
  ('31313131-0000-4000-8000-000000000001', 'Evento Test 31', now() + interval '2 days', now() - interval '1 hour', 3, 2, false),
  ('31313131-0000-4000-8000-000000000002', 'Evento Annullato 31', now() + interval '2 days', now() + interval '1 day', 4, 2, true);

-- ===== 1) privilegi e anon =====
select pg_temp.chk(not has_function_privilege('anon','public.evento_staff_prenota(uuid,text,text[])','execute'), 'anon senza execute su evento_staff_prenota');
select pg_temp.chk(not has_function_privilege('anon','public.evento_ospite_sostituisci(uuid,text,uuid,text,integer)','execute'), 'anon senza execute su evento_ospite_sostituisci');
set role anon;
do $$ declare f text; begin
 foreach f in array array[
   'evento_staff_prenota(''31313131-0000-4000-8000-000000000001''::uuid, ''e31a'', array[]::text[])',
   'evento_ospite_sostituisci(''31313131-0000-4000-8000-000000000001''::uuid, ''staff'', gen_random_uuid(), ''e31a'', null)'
 ] loop
  begin execute 'select public.'||f; insert into esiti values (false,'anon NON deve eseguire '||f);
  exception when insufficient_privilege then insert into esiti values (true,'anon bloccato su '||split_part(f,'(',1));
  when others then insert into esiti values (false,'anon errore inatteso '||f||': '||sqlerrm); end;
 end loop;
end $$;
reset role;

-- ===== 2) socio normale (non staff): rifiutato =====
begin;
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub',(select id from e31_u where email='e31a@example.test'),'email','e31a@example.test','role','authenticated')::text, true);
do $$ begin
  perform public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31b', array[]::text[]);
  insert into esiti values (false, 'non-staff rifiutato su evento_staff_prenota');
exception when insufficient_privilege then insert into esiti values (true, 'non-staff rifiutato su evento_staff_prenota'); end $$;
do $$ begin
  perform public.evento_ospite_sostituisci('31313131-0000-4000-8000-000000000001'::uuid, 'staff', gen_random_uuid(), 'e31b', null);
  insert into esiti values (false, 'non-staff rifiutato su evento_ospite_sostituisci');
exception when insufficient_privilege then insert into esiti values (true, 'non-staff rifiutato su evento_ospite_sostituisci'); end $$;
commit;

-- ===== 3) staff (moderatore): controlli sui soci, prenotazioni chiuse, lista d'attesa, sostituzioni =====
begin;
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub',(select id from e31_u where email='e31m@example.test'),'email','e31m@example.test','role','authenticated')::text, true);

do $$ begin
  perform public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31noacc', array[]::text[]);
  insert into esiti values (false, 'socio senza account rifiutato');
exception when others then insert into esiti values (sqlerrm like '%account%', 'socio senza account rifiutato'); end $$;

do $$ begin
  perform public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31off', array[]::text[]);
  insert into esiti values (false, 'socio non attivo rifiutato');
exception when others then insert into esiti values (sqlerrm like '%non attivo%', 'socio non attivo rifiutato'); end $$;

do $$ begin
  perform public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31sosp', array[]::text[]);
  insert into esiti values (false, 'socio sospeso rifiutato');
exception when others then insert into esiti values (sqlerrm like '%non attivo%', 'socio sospeso rifiutato'); end $$;

do $$ begin
  perform public.evento_staff_prenota('31313131-0000-4000-8000-000000000002'::uuid, 'e31a', array[]::text[]);
  insert into esiti values (false, 'evento annullato rifiutato su staff_prenota');
exception when others then insert into esiti values (sqlerrm like '%non disponibile%', 'evento annullato rifiutato su staff_prenota'); end $$;

-- staff prenota e31a con 2 ospiti (3/3 posti) anche a chiusura passata
select pg_temp.chk(
  public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31a', array['Ospite Uno','Ospite Due']) = 'confermata',
  'staff prenota socio con 2 ospiti anche a prenotazioni chiuse (3/3)'
);

-- doppione rifiutato
do $$ begin
  perform public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31a', array[]::text[]);
  insert into esiti values (false, 'doppione socio rifiutato');
exception when unique_violation then insert into esiti values (true, 'doppione socio rifiutato'); end $$;

-- evento pieno (3/3): e31b e e31c vanno in lista d'attesa
select pg_temp.chk(
  public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31b', array[]::text[]) = 'attesa',
  'evento pieno: socio prenotato dallo staff va in lista d''attesa'
);
select pg_temp.chk(
  public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31c', array[]::text[]) = 'attesa',
  'secondo socio su evento pieno va in lista d''attesa'
);

-- 4a) Sostituisco 'Ospite Uno' (indice 1) con e31d (non prenotato) -> confermata senza lista d'attesa
select pg_temp.chk(
  public.evento_ospite_sostituisci(
    '31313131-0000-4000-8000-000000000001'::uuid, 'socio',
    (select id from public.evento_pren where evento_id='31313131-0000-4000-8000-000000000001' and member_id='e31a' and stato='confermata'),
    'e31d', 1
  ) = 'confermata',
  'sostituzione ospite socio -> socio non prenotato prende posto confermato senza attesa'
);
select pg_temp.chk(
  (select ospiti_nomi = array['Ospite Due'] and ospite = 'Ospite Due'
     from public.evento_pren where evento_id='31313131-0000-4000-8000-000000000001' and member_id='e31a'),
  'ospiti_nomi e colonna ospite riallineati dopo rimozione indice 1'
);

-- 4b) Sostituisco 'Ospite Due' (indice 1) con e31c (in lista d'attesa) -> promossa su quel posto
select pg_temp.chk(
  public.evento_ospite_sostituisci(
    '31313131-0000-4000-8000-000000000001'::uuid, 'socio',
    (select id from public.evento_pren where evento_id='31313131-0000-4000-8000-000000000001' and member_id='e31a' and stato='confermata'),
    'e31c', 1
  ) = 'promossa',
  'sostituzione ospite socio -> socio in lista d''attesa viene promosso su quel posto'
);
select pg_temp.chk(
  (select stato from public.evento_pren where evento_id='31313131-0000-4000-8000-000000000001' and member_id='e31c') = 'confermata',
  'stato del socio promosso è confermata'
);
select pg_temp.chk(
  (select ospiti_nomi = '{}'::text[] and ospite is null
     from public.evento_pren where evento_id='31313131-0000-4000-8000-000000000001' and member_id='e31a'),
  'ospite nullo quando tutti gli ospiti del socio sono stati sostituiti'
);

-- 5) Sostituzione ospite dello staff (tipo='staff')
select public.evento_staff(
  (select id from public.evento_pren where evento_id='31313131-0000-4000-8000-000000000001' and member_id='e31d'),
  'rifiuta'
);
update public.eventi set posti = 5 where id = '31313131-0000-4000-8000-000000000001';
select public.evento_ospiti_staff_aggiungi('31313131-0000-4000-8000-000000000001'::uuid, array['Staff Uno','Staff Due']);
select pg_temp.chk(
  public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31d', array[]::text[]) = 'attesa',
  'e31d di nuovo in lista d''attesa (5/5)'
);
-- Sostituisco 'Staff Uno' con e31a (già prenotato) -> gia_prenotato e libera posto per e31d
select pg_temp.chk(
  public.evento_ospite_sostituisci(
    '31313131-0000-4000-8000-000000000001'::uuid, 'staff',
    (select (x->>'id')::uuid from jsonb_array_elements(public.evento_ospiti_staff_lista('31313131-0000-4000-8000-000000000001'::uuid)) x where x->>'nome'='Staff Uno'),
    'e31a', null
  ) = 'gia_prenotato',
  'sostituzione ospite staff con socio già prenotato -> gia_prenotato'
);
select pg_temp.chk(
  (select stato from public.evento_pren where evento_id='31313131-0000-4000-8000-000000000001' and member_id='e31d' and stato='confermata') = 'confermata',
  'posto liberato da ospite staff promuove il primo in lista d''attesa (e31d)'
);
-- Rifiuto e31d, segno presente 'Staff Due', lo sostituisco con e31d -> eredita presente e da_ospite
select public.evento_staff(
  (select id from public.evento_pren where evento_id='31313131-0000-4000-8000-000000000001' and member_id='e31d' and stato='confermata'),
  'rifiuta'
);
select public.evento_ospiti_staff_presente(
  (select (x->>'id')::uuid from jsonb_array_elements(public.evento_ospiti_staff_lista('31313131-0000-4000-8000-000000000001'::uuid)) x where x->>'nome'='Staff Due'),
  true
);
select pg_temp.chk(
  public.evento_ospite_sostituisci(
    '31313131-0000-4000-8000-000000000001'::uuid, 'staff',
    (select (x->>'id')::uuid from jsonb_array_elements(public.evento_ospiti_staff_lista('31313131-0000-4000-8000-000000000001'::uuid)) x where x->>'nome'='Staff Due'),
    'e31d', null
  ) = 'confermata',
  'sostituzione ospite staff -> socio non prenotato prende posto confermato'
);
select pg_temp.chk(
  (select presente and da_ospite = 'Staff Due'
     from public.evento_pren where evento_id='31313131-0000-4000-8000-000000000001' and member_id='e31d' and stato='confermata'),
  'sostituzione ospite staff eredita presenza e registra da_ospite'
);

do $$ begin
  perform public.evento_ospite_sostituisci('31313131-0000-4000-8000-000000000002'::uuid, 'staff', gen_random_uuid(), 'e31a', null);
  insert into esiti values (false, 'evento annullato rifiutato su sostituisci');
exception when others then insert into esiti values (sqlerrm like '%non disponibile%', 'evento annullato rifiutato su sostituisci'); end $$;

commit;

-- Evento concluso: rifiutato su entrambe
begin;
select set_config('pergioco.ev_concludi','1',true);
update public.eventi set concluso_il = now(), concluso_da = 'test' where id = '31313131-0000-4000-8000-000000000001';
select set_config('pergioco.ev_concludi','',true);
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub',(select id from e31_u where email='e31p@example.test'),'email','e31p@example.test','role','authenticated')::text, true);
do $$ begin
  perform public.evento_staff_prenota('31313131-0000-4000-8000-000000000001'::uuid, 'e31a', array[]::text[]);
  insert into esiti values (false, 'evento concluso rifiutato su staff_prenota');
exception when others then insert into esiti values (sqlerrm like '%concluso%', 'evento concluso rifiutato su staff_prenota'); end $$;
do $$ begin
  perform public.evento_ospite_sostituisci('31313131-0000-4000-8000-000000000001'::uuid, 'staff', gen_random_uuid(), 'e31a', null);
  insert into esiti values (false, 'evento concluso rifiutato su sostituisci');
exception when others then insert into esiti values (sqlerrm like '%concluso%', 'evento concluso rifiutato su sostituisci'); end $$;
commit;

-- audit log
select pg_temp.chk(
  (select count(*) from public.evento_audit where evento_id='31313131-0000-4000-8000-000000000001' and azione='prenotazione_da_staff') >= 3
  and (select count(*) from public.evento_audit where evento_id='31313131-0000-4000-8000-000000000001' and azione='ospite_sostituito_da_socio') = 4,
  'evento_audit registra tutte le azioni di prenotazione staff e sostituzione ospite'
);

-- pulizia completa
delete from public.evento_audit where evento_id in ('31313131-0000-4000-8000-000000000001','31313131-0000-4000-8000-000000000002');
delete from public.eventi where id in ('31313131-0000-4000-8000-000000000001','31313131-0000-4000-8000-000000000002');
delete from public.members where id like 'e31%';
delete from public.privacy_consents where user_id in (select id from e31_u);
delete from auth.users where email like 'e31%@example.test';
delete from public.admins where email = 'e31p@example.test';
delete from public.moderators where email = 'e31m@example.test';

select case when ok then 'ok   ' else 'FAIL ' end || nome from esiti;
select 'TOTALE ' || count(*) filter (where ok) || '/' || count(*) from esiti;
