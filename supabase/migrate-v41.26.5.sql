-- v41.26.5 — Eventi: ospiti per socio (0–10, deciso dallo staff per ogni evento) e quota per i non soci.
-- SOLO test per ora; produzione dopo il via di Vincenzo. Idempotente. Backup di riferimento del test: /workspace/pergioco-backups/pre-v41.26.5-test/
--
-- Eventi:   max_ospiti int 0..10 (default 0)   — sostituisce la casella «Ospiti ammessi (max 1)»: ospiti=true → 1, false → 0
--           quota_ospiti numeric 0..10000 (facoltativa) — quota per chi non è socio; vuota = pagano come i soci
-- Prenotazioni: ospiti_nomi text[] (fino a 10 nomi, 1–80 caratteri ciascuno); la vecchia colonna ospite resta, con il primo nome,
--           per le funzioni e i client vecchi (member_xp_base la usa).
-- Le colonne vecchie (eventi.ospiti, evento_pren.ospite) restano allineate da due trigger, così un client non ancora aggiornato non rompe nulla.

-- 1) colonne e dati esistenti (la conversione dei dati avviene solo alla prima esecuzione)
alter table public.eventi add column if not exists quota_ospiti numeric;
do $m$ begin
  if not exists (select 1 from information_schema.columns where table_schema='public' and table_name='eventi' and column_name='max_ospiti') then
    alter table public.eventi add column max_ospiti int not null default 0;
    update public.eventi set max_ospiti = case when ospiti then 1 else 0 end;
  end if;
  if not exists (select 1 from information_schema.columns where table_schema='public' and table_name='evento_pren' and column_name='ospiti_nomi') then
    alter table public.evento_pren add column ospiti_nomi text[] not null default '{}';
    update public.evento_pren set ospiti_nomi = array[btrim(ospite)] where ospite is not null and btrim(ospite) <> '';
  end if;
end $m$;

-- 2) vincoli
create or replace function public.ev_nomi_ok(a text[]) returns boolean language sql immutable set search_path = public as $$
  select a is not null and coalesce(array_ndims(a),1) = 1 and cardinality(a) <= 10
     and not exists (select 1 from unnest(a) n where n is null or btrim(n) = '' or not public.txt_ok(n, 80)) $$;
revoke all on function public.ev_nomi_ok(text[]) from public, anon;
grant execute on function public.ev_nomi_ok(text[]) to authenticated, service_role;
do $m$ begin
  if not exists (select 1 from pg_constraint where conname='eventi_max_ospiti_chk') then
    alter table public.eventi add constraint eventi_max_ospiti_chk check (max_ospiti between 0 and 10); end if;
  if not exists (select 1 from pg_constraint where conname='eventi_quota_ospiti_chk') then
    alter table public.eventi add constraint eventi_quota_ospiti_chk check (quota_ospiti is null or (quota_ospiti >= 0 and quota_ospiti <= 10000 and quota_ospiti = round(quota_ospiti, 2))); end if;
  if not exists (select 1 from pg_constraint where conname='evento_pren_ospiti_nomi_chk') then
    alter table public.evento_pren add constraint evento_pren_ospiti_nomi_chk check (public.ev_nomi_ok(ospiti_nomi)); end if;
end $m$;

-- 3) allineamento colonne vecchie/nuove (client non ancora aggiornati, seed)
create or replace function public.eventi_ospiti_sync() returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if new.max_ospiti = 0 and new.ospiti then new.max_ospiti := 1; end if;
  elsif new.max_ospiti is distinct from old.max_ospiti then
    null;                                                         -- il valore nuovo comanda
  elsif new.ospiti is distinct from old.ospiti then
    new.max_ospiti := case when new.ospiti then greatest(old.max_ospiti, 1) else 0 end;
  end if;
  new.ospiti := new.max_ospiti > 0;
  if new.max_ospiti = 0 then new.quota_ospiti := null; end if;
  return new; end $$;
drop trigger if exists eventi_ospiti_sync on public.eventi;
create trigger eventi_ospiti_sync before insert or update on public.eventi for each row execute function public.eventi_ospiti_sync();

create or replace function public.evento_pren_ospiti_sync() returns trigger language plpgsql set search_path = public as $$
begin
  if cardinality(new.ospiti_nomi) = 0 and new.ospite is not null and btrim(new.ospite) <> '' then new.ospiti_nomi := array[btrim(new.ospite)]; end if;
  new.ospite := new.ospiti_nomi[1];
  return new; end $$;
drop trigger if exists evento_pren_ospiti_sync on public.evento_pren;
create trigger evento_pren_ospiti_sync before insert on public.evento_pren for each row execute function public.evento_pren_ospiti_sync();

-- 4) posti occupati e promozione dalla lista d'attesa: 1 + numero di ospiti
create or replace function public.ev_occupati(e uuid) returns integer language sql stable security definer set search_path = public as $$
  select coalesce(sum(1 + cardinality(ospiti_nomi)), 0)::int from public.evento_pren where evento_id = e and stato in ('confermata','in_attesa_conferma') $$;

create or replace function public.ev_promuovi(e uuid) returns void language plpgsql security definer set search_path = public as $$
declare ev public.eventi; r record;
begin
  perform public.require_privacy_ok();
  select * into ev from public.eventi where id = e for update; if ev.annullato then return; end if;
  for r in select * from public.evento_pren where evento_id = e and stato = 'attesa' order by created_at loop
    exit when public.ev_occupati(e) + 1 + cardinality(r.ospiti_nomi) > ev.posti;
    update public.evento_pren set stato = case when coalesce(ev.quota,0) > 0 or coalesce(ev.caparra,0) > 0 or coalesce(ev.quota_ospiti,0) > 0 then 'in_attesa_conferma' else 'confermata' end, updated_at = now() where id = r.id;
    perform public.ev_log('promossa_da_attesa', e, r.id, null);
  end loop; end $$;

-- 5) prenotazione con elenco ospiti (nomi), controlli lato server
drop function if exists public.evento_prenota(uuid, text);
create or replace function public.evento_prenota(p_evento uuid, p_ospiti text[] default '{}') returns text language plpgsql security definer set search_path = public as $$
declare ev public.eventi; m text; st text; pid uuid; g text[]; n int;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  if p_ospiti is not null and cardinality(p_ospiti) > 10 then raise exception 'Troppi ospiti' using errcode='22023'; end if;
  g := coalesce(array(select btrim(regexp_replace(t, '\s+', ' ', 'g')) from unnest(coalesce(p_ospiti, '{}'::text[])) with ordinality u(t, i) order by i), '{}'::text[]);
  if exists (select 1 from unnest(g) t where t is null or t = '') then raise exception 'Scrivi il nome di ogni ospite' using errcode='22023'; end if;
  if not public.ev_nomi_ok(g) then raise exception 'Nome ospite non valido (massimo 80 caratteri)' using errcode='22023'; end if;
  n := cardinality(g);
  select * into ev from public.eventi where id = p_evento for update;
  if not found or ev.annullato then raise exception 'Evento non disponibile' using errcode='22023'; end if;
  if now() > ev.chiusura then raise exception 'Prenotazioni chiuse' using errcode='22023'; end if;
  select id into m from public.members where user_id = auth.uid() limit 1;
  if ev.solo_soci and (m is null or not public.socio_in_regola(m)) then raise exception 'Evento riservato ai soci in regola con la quota' using errcode='42501'; end if;
  if n > 0 and ev.max_ospiti = 0 then raise exception 'Ospiti non ammessi' using errcode='22023'; end if;
  if n > ev.max_ospiti then raise exception 'Puoi portare al massimo % ospiti', ev.max_ospiti using errcode='22023'; end if;
  if 1 + n > ev.posti then raise exception 'Posti insufficienti: l''evento ha % posti', ev.posti using errcode='22023'; end if;
  if exists (select 1 from public.evento_pren where evento_id = p_evento and user_id = auth.uid() and stato in ('confermata','in_attesa_conferma','attesa')) then raise exception 'Sei già prenotato' using errcode='23505'; end if;
  if exists (select 1 from public.evento_pren where evento_id = p_evento and stato = 'attesa') or public.ev_occupati(p_evento) + 1 + n > ev.posti then st := 'attesa';
  elsif coalesce(ev.quota,0) > 0 or coalesce(ev.caparra,0) > 0 or (n > 0 and coalesce(ev.quota_ospiti,0) > 0) then st := 'in_attesa_conferma'; else st := 'confermata'; end if;
  insert into public.evento_pren(evento_id, user_id, member_id, ospite, ospiti_nomi, stato) values (p_evento, auth.uid(), m, g[1], g, st) returning id into pid;
  return st; end $$;
revoke all on function public.evento_prenota(uuid, text[]) from public, anon;
grant execute on function public.evento_prenota(uuid, text[]) to authenticated, service_role;

-- compatibilità: i client vecchi chiamano ancora evento_prenota(p_evento, p_ospite text)
create or replace function public.evento_prenota(p_evento uuid, p_ospite text) returns text language sql security definer set search_path = public as $$
  select public.evento_prenota(p_evento, case when nullif(btrim(p_ospite), '') is null then '{}'::text[] else array[p_ospite] end) $$;
revoke all on function public.evento_prenota(uuid, text) from public, anon;
grant execute on function public.evento_prenota(uuid, text) to authenticated, service_role;

-- 6) info pubblica dell'evento: presenti contano gli ospiti; per ogni partecipante solo il NUMERO di ospiti (mai i nomi)
create or replace function public.evento_info(p_evento uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select case when exists(select 1 from public.eventi where id = p_evento and (public.is_staff() or inizio > now() - interval '12 hours')) then jsonb_build_object(
    'occupati', public.ev_occupati(p_evento),
    'attesa', (select count(*) from public.evento_pren where evento_id = p_evento and stato = 'attesa'),
    'presenti', (select count(*) + coalesce(sum(cardinality(ospiti_nomi)), 0) from public.evento_pren where evento_id = p_evento and presente),
    'nomi', coalesce((select jsonb_agg(jsonb_build_object('member_id', p.member_id, 'ospite', cardinality(p.ospiti_nomi) > 0, 'n_ospiti', cardinality(p.ospiti_nomi)) order by p.created_at)
                      from public.evento_pren p where p.evento_id = p_evento and p.stato in ('confermata','in_attesa_conferma')), '[]'::jsonb)) end $$;
