-- =====================================================================================
-- PerGioco — schema consolidato per l'installazione di una nuova associazione
-- GENERATO da scripts/genera-schema-install.py dallo schema reale del database di TEST.
-- NON modificare a mano: rigenerare. Contiene solo struttura (nessuna riga, nessun dato personale).
-- Idempotente: si può eseguire più volte sullo stesso progetto senza errori e senza toccare i dati.
-- Il segnaposto __PROJECT_REF__ viene sostituito dallo script di installazione.
-- Applicare con scripts/installa-associazione.sh (che poi esegue anche supabase/install/seed.sql).
-- =====================================================================================
set client_min_messages = warning;
set check_function_bodies = off;
set search_path = public, extensions;

-- ---- estensioni (su Supabase sono già disponibili) ----
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists "uuid-ossp" with schema extensions;
create extension if not exists unaccent with schema extensions;

-- ---- privilegi di default: ai nuovi oggetti del schema public anon non dà nulla ----
alter default privileges in schema public revoke all on tables from anon;
alter default privileges in schema public revoke all on sequences from anon;
alter default privileges in schema public revoke all on functions from anon;


-- ---- sequenze (colonne serial; quelle identity nascono con la tabella) ----
create sequence if not exists public.evento_audit_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;
create sequence if not exists public.libro_audit_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;
create sequence if not exists public.libro_import_report_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;

-- ---- tabelle ----
create table if not exists public.admins (
  email text not null,
  user_id uuid,
  super boolean default false not null
);
create table if not exists public.antero_albo (
  id bigint generated always as identity not null,
  meccanica_id bigint,
  nome text not null,
  emoji text,
  santificata boolean default false not null,
  scelte smallint default 0 not null,
  created_by uuid default auth.uid(),
  created_at timestamp with time zone default now() not null
);
create table if not exists public.antero_meccaniche (
  id bigint generated always as identity not null,
  nome text not null,
  emoji text,
  attiva boolean default true not null,
  ordine integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.app_settings (
  key text not null,
  value jsonb
);
create table if not exists public.bgg_api_cache (
  key text not null,
  payload jsonb not null,
  created_at timestamp with time zone default now() not null,
  expires_at timestamp with time zone not null
);
create table if not exists public.coppa_finale (
  coppa_id uuid not null,
  member_id text not null,
  pos integer not null,
  vinte integer not null,
  perse integer not null,
  ranking integer not null,
  buchholz integer not null,
  punti numeric(6,1),
  primi integer
);
create table if not exists public.coppa_incontri (
  id uuid default gen_random_uuid() not null,
  coppa_id uuid not null,
  turno integer not null,
  a text not null,
  b text,
  game_id text,
  vincitore text,
  play_id text,
  inserito_da uuid,
  aggiornato_at timestamp with time zone
);
create table if not exists public.coppa_iscritti (
  coppa_id uuid not null,
  member_id text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.coppa_tavoli (
  id uuid default gen_random_uuid() not null,
  coppa_id uuid not null,
  turno integer not null,
  membri text[] not null,
  game_id text,
  posizioni jsonb,
  play_id text,
  inserito_da uuid,
  aggiornato_at timestamp with time zone
);
create table if not exists public.coppe (
  id uuid default gen_random_uuid() not null,
  edizione integer not null,
  formato text default '1v1'::text not null,
  turni integer default 3 not null,
  pool text[] default '{}'::text[] not null,
  stato text default 'bozza'::text not null,
  turno integer default 0 not null,
  campione text,
  created_by uuid,
  created_at timestamp with time zone default now() not null,
  concluso_at timestamp with time zone,
  data_inizio date,
  data_fine date,
  scadenze date[] default '{}'::date[] not null
);
create table if not exists public.desideri (
  id uuid default gen_random_uuid() not null,
  bgg_id integer not null,
  nome text not null,
  thumb text,
  min_p smallint,
  max_p smallint,
  durata smallint,
  anno smallint,
  peso numeric(3,2),
  categorie text[] default '{}'::text[] not null,
  perche text,
  proposto_da text not null,
  stato text default 'proposto'::text not null,
  game_id text,
  created_at timestamp with time zone default now() not null,
  aggiornato_at timestamp with time zone default now() not null
);
create table if not exists public.desideri_periodi (
  id uuid default gen_random_uuid() not null,
  inizio timestamp with time zone default now() not null,
  fine timestamp with time zone,
  chiuso_at timestamp with time zone,
  vincitore uuid,
  voti_vincitore integer,
  aperto_da uuid
);
create table if not exists public.desideri_spiego (
  desiderio_id uuid not null,
  member_id text not null
);
create table if not exists public.desideri_voti (
  periodo_id uuid not null,
  desiderio_id uuid not null,
  member_id text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.eventi (
  id uuid default gen_random_uuid() not null,
  titolo text not null,
  descrizione text,
  luogo text,
  inizio timestamp with time zone not null,
  chiusura timestamp with time zone not null,
  immagine text,
  posti integer not null,
  solo_soci boolean default false not null,
  ospiti boolean default false not null,
  quota numeric(8,2),
  caparra numeric(8,2),
  torneo boolean default false not null,
  annullato boolean default false not null,
  created_by uuid default auth.uid(),
  created_at timestamp with time zone default now(),
  quota_ospiti numeric,
  max_ospiti integer default 0 not null
);
create table if not exists public.evento_audit (
  id bigint default nextval('evento_audit_id_seq'::regclass) not null,
  at timestamp with time zone default now(),
  chi text,
  azione text not null,
  evento_id uuid,
  pren_id uuid,
  dettagli jsonb
);
create table if not exists public.evento_pren (
  id uuid default gen_random_uuid() not null,
  evento_id uuid not null,
  user_id uuid not null,
  member_id text,
  ospite text,
  stato text not null,
  presente boolean default false not null,
  caparra_importo numeric(8,2),
  caparra_da text,
  caparra_at timestamp with time zone,
  created_at timestamp with time zone default clock_timestamp() not null,
  updated_at timestamp with time zone default now(),
  caparra_mod_da text,
  caparra_mod_at timestamp with time zone,
  ospiti_nomi text[] default '{}'::text[] not null
);
create table if not exists public.game_meta (
  game_id text not null,
  bgg_id integer,
  weight numeric(3,2),
  best_players integer[],
  rec_players integer[],
  min_age smallint,
  lang_dep smallint,
  bgg_rank integer,
  bgg_avg numeric(4,2),
  mechanics text[],
  categories text[],
  subdomains text[],
  interaction smallint,
  luck smallint,
  status text default 'pending'::text not null,
  attempts smallint default 0 not null,
  last_error text,
  fetched_at timestamp with time zone,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.game_ratings (
  member_id text not null,
  game_id text not null,
  voto integer not null,
  commento text,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.games (
  id text not null,
  name text not null,
  min_players integer,
  max_players integer,
  min_time integer,
  max_time integer,
  age integer,
  coop boolean default false not null,
  bgg_id integer,
  thumb text,
  created_at timestamp with time zone default now() not null,
  added_at timestamp with time zone,
  best_players integer[],
  rec_players integer[],
  play_time integer,
  categories text[],
  mechanics text[],
  year integer,
  is_expansion boolean default false not null,
  kind text default 'gdt'::text not null,
  rpg_system text[] default '{}'::text[] not null,
  rpg_genre text[] default '{}'::text[] not null,
  rpg_publisher text[] default '{}'::text[] not null,
  rpg_lang text[] default '{}'::text[] not null,
  hidden boolean default false not null
);
create table if not exists public.libro_audit (
  id bigint default nextval('libro_audit_id_seq'::regclass) not null,
  at timestamp with time zone default now() not null,
  user_id uuid,
  email text,
  action text not null,
  tabella text not null,
  record_id text,
  dettaglio text
);
create table if not exists public.libro_import_report (
  id bigint default nextval('libro_import_report_id_seq'::regclass) not null,
  at timestamp with time zone default now(),
  email text default (auth.jwt() ->> 'email'::text),
  tabella text not null,
  report jsonb not null
);
create table if not exists public.libro_quote (
  id uuid default gen_random_uuid() not null,
  socio_id uuid not null,
  anno integer not null,
  data_pagamento date,
  importo numeric(8,2),
  created_at timestamp with time zone default now()
);
create table if not exists public.libro_soci (
  id uuid default gen_random_uuid() not null,
  nome text not null,
  cognome text not null,
  data_nascita date,
  luogo_nascita text,
  codice_fiscale text,
  indirizzo text,
  comune text,
  cap text,
  provincia text,
  data_ammissione date,
  numero_tessera text,
  data_uscita date,
  motivo_uscita text,
  member_id text,
  created_at timestamp with time zone default now(),
  updated_at timestamp with time zone default now(),
  stato_quote text default 'in_regola'::text not null
);
create table if not exists public.libro_volontari (
  id uuid default gen_random_uuid() not null,
  nome text not null,
  cognome text not null,
  codice_fiscale text,
  data_inizio date,
  data_fine date,
  attivita text,
  assicurazione text,
  socio_id uuid,
  created_at timestamp with time zone default now(),
  updated_at timestamp with time zone default now()
);
create table if not exists public.member_codes (
  member_id text not null,
  code text not null,
  created_at timestamp with time zone default now() not null,
  used_at timestamp with time zone,
  used_for text
);
create table if not exists public.member_profile_gioco (
  member_id text not null,
  frequenza text not null,
  preferenza text not null,
  giochi_conosciuti text[] default '{}'::text[] not null,
  updated_at timestamp with time zone default now() not null,
  updated_by uuid default auth.uid()
);
create table if not exists public.members (
  id text not null,
  nome text not null,
  cognome text,
  soprannome text,
  tessera text,
  active boolean default true not null,
  created_at timestamp with time zone default now() not null,
  user_id uuid,
  avatar text,
  color text,
  fav_game_id text,
  stats_pubbliche boolean default false not null,
  photo_url text,
  sospeso boolean default false not null,
  sospeso_nota text,
  sospeso_dal timestamp with time zone,
  sospeso_rientro date
);
create table if not exists public.moderators (
  email text not null,
  added_at timestamp with time zone default now(),
  user_id uuid
);
create table if not exists public.plays (
  id text not null,
  game_id text,
  date date not null,
  evening text,
  coop boolean default false not null,
  group_win boolean,
  scenario text,
  players jsonb default '[]'::jsonb not null,
  note text,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone,
  duration integer,
  sfida_id uuid,
  play_kind text,
  game_name text,
  versione text,
  bgg_rpg_id integer,
  type_id text,
  gdr jsonb,
  explained_member_id text,
  scoring text default 'points'::text not null,
  teams jsonb
);
create table if not exists public.poll_badge_grant (
  poll_id uuid not null,
  member_id text not null,
  icon text not null,
  name text not null,
  awarded_at timestamp with time zone default now() not null
);
create table if not exists public.poll_ballots (
  id uuid default gen_random_uuid() not null,
  poll_id uuid not null,
  member_id text,
  choices jsonb not null,
  created_at timestamp with time zone default date_trunc('day'::text, now()) not null
);
create table if not exists public.poll_notices (
  id uuid default gen_random_uuid() not null,
  poll_id uuid not null,
  member_id text not null,
  kind text not null,
  created_at timestamp with time zone default now() not null,
  read_at timestamp with time zone
);
create table if not exists public.poll_options (
  id uuid default gen_random_uuid() not null,
  poll_id uuid not null,
  label text not null,
  sort integer default 0 not null,
  game_id text,
  bgg_id integer,
  thumb text,
  added_by text,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.poll_participants (
  poll_id uuid not null,
  member_id text not null,
  voted_at timestamp with time zone default now() not null
);
create table if not exists public.poll_xp_grant (
  poll_id uuid not null,
  member_id text not null,
  xp integer not null,
  awarded_at timestamp with time zone default now() not null
);
create table if not exists public.polls (
  id uuid default gen_random_uuid() not null,
  title text not null,
  help text,
  typ text not null,
  status text default 'bozza'::text not null,
  closes_at timestamp with time zone,
  results_vis text default 'dopo_voto'::text not null,
  anonymous boolean default false not null,
  allow_add boolean default false not null,
  pinned boolean default false not null,
  notify_on boolean default true not null,
  remind_hours integer default 24 not null,
  xp integer default 0 not null,
  badge_icon text,
  badge_name text,
  max_choices integer default 2 not null,
  created_by text,
  created_at timestamp with time zone default now() not null,
  published_at timestamp with time zone,
  closed_at timestamp with time zone,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.privacy_consents (
  user_id uuid not null,
  version text not null,
  accepted_at timestamp with time zone default now() not null
);
comment on table public.privacy_consents is 'Accettazione informativa privacy: scritta solo da privacy_accept (auth.uid + now). Il socio non modifica né cancella.';
create table if not exists public.ricompense (
  id text not null,
  nome text not null,
  titolo text,
  icona text,
  colore_nome text,
  cornice text,
  sfondo text,
  avatar_sbloccati text[] default '{}'::text[] not null,
  visibile boolean default true not null,
  modo text default 'manuale'::text not null,
  modo_param jsonb default '{}'::jsonb not null,
  priorita integer default 0 not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.serata_presenze (
  giorno date not null,
  member_id text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.sfide (
  id uuid default gen_random_uuid() not null,
  created_by uuid default auth.uid(),
  created_at timestamp with time zone default now() not null,
  member_ids text[] not null,
  proposti text[] not null,
  scelto text,
  pronostico jsonb default '{}'::jsonb not null,
  nuovo_per_tutti boolean default false not null
);
create table if not exists public.socio_ricompensa_scelte (
  member_id text not null,
  tipo text not null,
  ricompensa_id text not null
);
create table if not exists public.socio_ricompense (
  member_id text not null,
  ricompensa_id text not null,
  assegnata_il timestamp with time zone default now() not null,
  assegnata_da uuid,
  auto boolean default false not null
);
create table if not exists public.table_type_caps (
  date date not null,
  type_id text not null,
  capacity integer not null
);
create table if not exists public.table_types (
  id text not null,
  nome text not null,
  icona text default '🎲'::text not null,
  sort integer default 0 not null,
  attivo boolean default true not null,
  capacity_default integer default 5 not null,
  kind text default 'board'::text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.tables (
  id text not null,
  date date not null,
  evening text,
  game_id text,
  host_id text,
  seats integer default 4 not null,
  start_time text,
  note text,
  players jsonb default '[]'::jsonb not null,
  status text default 'open'::text not null,
  play_id text,
  created_at timestamp with time zone default now() not null,
  type_id text default 'board'::text not null,
  master_member_id text,
  master_name text,
  game_name text,
  bgg_rpg_id integer,
  versione text
);
alter sequence public.evento_audit_id_seq owned by public.evento_audit.id;
alter sequence public.libro_audit_id_seq owned by public.libro_audit.id;
alter sequence public.libro_import_report_id_seq owned by public.libro_import_report.id;

-- ---- funzioni (SECURITY DEFINER con search_path fisso dove serve) ----
CREATE OR REPLACE FUNCTION public.accesso_stato()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  st boolean := public.is_staff();
  m public.members%rowtype;
  nir boolean := false;
begin
  if auth.uid() is null then
    return jsonb_build_object(
      'autenticato', false,
      'staff', false,
      'stato', 'anonimo',
      'blocca_app', false,
      'blocca_azioni', false,
      'non_in_regola', false
    );
  end if;
  select * into m from public.members
   where user_id = auth.uid() and user_id is not null
   order by id limit 1;
  if m.id is null then
    return jsonb_build_object(
      'autenticato', true,
      'staff', st,
      'stato', case when st then 'staff' else 'nessun_socio' end,
      'blocca_app', false,
      'blocca_azioni', false,
      'non_in_regola', false
    );
  end if;
  if st then
    return jsonb_build_object(
      'autenticato', true,
      'staff', true,
      'stato', 'staff',
      'blocca_app', false,
      'blocca_azioni', false,
      'non_in_regola', false
    );
  end if;
  if m.active is not true then
    return jsonb_build_object(
      'autenticato', true,
      'staff', false,
      'stato', 'disattivato',
      'blocca_app', true,
      'blocca_azioni', true,
      'non_in_regola', false
    );
  end if;
  if coalesce(m.sospeso, false) then
    return jsonb_build_object(
      'autenticato', true,
      'staff', false,
      'stato', 'sospeso',
      'blocca_app', false,
      'blocca_azioni', true,
      'non_in_regola', false
    );
  end if;
  select exists(
    select 1 from public.libro_soci s
    where s.member_id = m.id
      and s.data_uscita is null
      and s.stato_quote = 'non_in_regola'
  ) into nir;
  return jsonb_build_object(
    'autenticato', true,
    'staff', false,
    'stato', case when nir then 'non_in_regola' else 'ok' end,
    'blocca_app', false,
    'blocca_azioni', false,
    'non_in_regola', nir
  );
end
$function$;
CREATE OR REPLACE FUNCTION public.admin_admins()
 RETURNS TABLE(email text, user_id uuid, member_id text, nome text, cognome text, stato text, super boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select
    a.email,
    coalesce(a.user_id, u.id) as user_id,
    m.id as member_id,
    m.nome,
    m.cognome,
    case
      when m.id is not null then 'collegato'
      when coalesce(a.user_id, u.id) is not null then 'account'
      else 'assente'
    end as stato,
    a.super
  from public.admins a
  left join auth.users u
    on u.id = a.user_id
    or lower(u.email) = lower(a.email)
  left join public.members m
    on m.user_id is not null
   and m.user_id = coalesce(a.user_id, u.id)
  where public.is_admin()
  order by a.super desc, coalesce(m.cognome, a.email), coalesce(m.nome, '');
$function$;
CREATE OR REPLACE FUNCTION public.admin_codes()
 RETURNS TABLE(member_id text, code text, created_at timestamp with time zone, used_at timestamp with time zone, used_for text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select m.member_id, substr(m.code,1,4)||'-'||substr(m.code,5,4)||'-'||substr(m.code,9,4), m.created_at, m.used_at,
    case when public.is_admin() then m.used_for else null end
  from public.member_codes m where public.is_staff() $function$;
CREATE OR REPLACE FUNCTION public.admin_delete_code(p_member_id text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok(); if not public.is_admin() then raise exception 'Solo gli admin'; end if; delete from public.member_codes where member_id = p_member_id; end $function$;
CREATE OR REPLACE FUNCTION public.admin_game_remove(p_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  info jsonb;
  act text;
begin
  perform public.require_privacy_ok();
  info := public.admin_game_remove_info(p_id);
  act := info->>'action';
  if act = 'hide' then
    update public.games set hidden = true where id = p_id;
    return info;
  end if;
  -- pulizia di riferimenti non storici che non hanno ON DELETE
  update public.members set fav_game_id = null where fav_game_id = p_id;
  update public.poll_options set game_id = null where game_id = p_id;
  begin
    delete from public.games where id = p_id;
  exception
    when foreign_key_violation then
      update public.games set hidden = true where id = p_id;
      return jsonb_set(info, '{action}', '"hide"');
  end;
  return info;
end;
$function$;
CREATE OR REPLACE FUNCTION public.admin_game_remove_info(p_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  g public.games%rowtype;
  n_plays int := 0;
  n_tables int := 0;
  n_coppa int := 0;
begin
  if not public.is_admin() then
    raise exception 'Solo gli admin' using errcode = '42501';
  end if;
  if p_id is null or char_length(p_id) < 1 or char_length(p_id) > 80 or p_id !~ '^[A-Za-z0-9._-]+$' then
    raise exception 'Gioco non valido' using errcode = '22023';
  end if;
  select * into g from public.games where id = p_id;
  if not found then
    raise exception 'Gioco non trovato' using errcode = 'P0002';
  end if;
  select count(*)::int into n_plays from public.plays where game_id = p_id;
  select count(*)::int into n_tables from public.tables where game_id = p_id;
  select (
    (select count(*) from public.coppa_incontri where game_id = p_id) +
    (select count(*) from public.coppa_tavoli where game_id = p_id)
  )::int into n_coppa;
  return jsonb_build_object(
    'id', g.id,
    'name', g.name,
    'hidden', coalesce(g.hidden, false),
    'plays', n_plays,
    'tables', n_tables,
    'coppa', n_coppa,
    'action', case when n_plays > 0 or n_tables > 0 or n_coppa > 0 then 'hide' else 'delete' end
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.admin_member_remove(p_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare info jsonb;
begin
  perform public.require_privacy_ok();
  if not public.is_admin() then raise exception 'Solo gli admin' using errcode='42501'; end if;
  info := public.admin_member_remove_info(p_id);
  if (info->>'action') = 'deactivate' then
    update public.members set active = false where id = p_id;
  else
    delete from public.member_codes where member_id = p_id;
    delete from public.members where id = p_id;
  end if;
  return info;
end $function$;
CREATE OR REPLACE FUNCTION public.admin_member_remove_info(p_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  m public.members%rowtype;
  plays_n int; tables_n int; libro_n int;
begin
  if not public.is_admin() then raise exception 'Solo gli admin' using errcode='42501'; end if;
  if p_id is null or p_id !~ '^[A-Za-z0-9_-]{1,64}$' then raise exception 'Socio non valido'; end if;
  select * into m from public.members where id = p_id;
  if not found then raise exception 'Socio non trovato'; end if;
  select count(*) into plays_n from public.plays p
    where exists (select 1 from jsonb_array_elements(coalesce(p.players,'[]'::jsonb)) x where x->>'memberId' = p_id);
  select count(*) into tables_n from public.tables t
    where t.host_id = p_id
       or exists (select 1 from jsonb_array_elements(coalesce(t.players,'[]'::jsonb)) x where x->>'memberId' = p_id);
  select count(*) into libro_n from public.libro_soci s where s.member_id = p_id;
  return jsonb_build_object(
    'id', m.id, 'nome', m.nome, 'cognome', m.cognome,
    'plays', plays_n, 'tables', tables_n, 'libro', libro_n,
    'action', case when plays_n + tables_n + libro_n > 0 then 'deactivate' else 'delete' end
  );
end $function$;
CREATE OR REPLACE FUNCTION public.admin_member_tessere()
 RETURNS TABLE(id text, tessera text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select m.id, m.tessera from public.members m where public.is_admin();
$function$;
CREATE OR REPLACE FUNCTION public.admin_moderators()
 RETURNS TABLE(email text, user_id uuid, member_id text, nome text, cognome text, stato text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select
    mo.email,
    coalesce(mo.user_id, u.id) as user_id,
    m.id as member_id,
    m.nome,
    m.cognome,
    case
      when m.id is not null then 'collegato'
      when coalesce(mo.user_id, u.id) is not null then 'account'
      else 'assente'
    end as stato
  from public.moderators mo
  left join auth.users u
    on u.id = mo.user_id
    or lower(u.email) = lower(mo.email)
  left join public.members m
    on m.user_id is not null
   and m.user_id = coalesce(mo.user_id, u.id)
  where public.is_admin()
  order by
    coalesce(m.cognome, mo.email),
    coalesce(m.nome, '');
$function$;
CREATE OR REPLACE FUNCTION public.admin_new_code(p_member_id text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare al text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; b bytea; c text := ''; i int;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin o moderatori'; end if;
  if not exists (select 1 from public.members where id = p_member_id) then raise exception 'Socio non trovato'; end if;
  b := gen_random_bytes(12);
  for i in 0..11 loop c := c || substr(al, (get_byte(b, i) % 31) + 1, 1); end loop;
  insert into public.member_codes (member_id, code) values (p_member_id, c)
    on conflict (member_id) do update set code = excluded.code, created_at = now(), used_at = null, used_for = null;
  return substr(c,1,4) || '-' || substr(c,5,4) || '-' || substr(c,9,4);
end $function$;
CREATE OR REPLACE FUNCTION public.admin_photo_orphans()
 RETURNS SETOF text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
  if not public.is_admin() then raise exception 'Solo gli admin' using errcode = '42501'; end if;
  return query select o.name from storage.objects o
   where o.bucket_id = 'profile-photos' and o.created_at < now() - interval '10 minutes'
     and not public.photo_in_use(o.name)
   order by o.created_at limit 200;
end $function$;
CREATE OR REPLACE FUNCTION public.admin_privacy_consensi()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare ver text;
        out jsonb;
begin
  if not public.is_staff() then
    raise exception 'Riservato allo staff' using errcode = '42501';
  end if;
  ver := public.privacy_current_version();
  select coalesce(jsonb_agg(x.row order by x.accepted_at desc), '[]'::jsonb) into out
  from (
    select jsonb_build_object(
             'version', c.version,
             'accepted_at', c.accepted_at,
             'corrente', c.version is not distinct from ver,
             'socio', case
               when m.id is null then 'account non collegato'
               else nullif(btrim(concat_ws(' ', m.nome, m.cognome)), '')
             end
           ) as row,
           c.accepted_at
      from public.privacy_consents c
      left join public.members m on m.user_id = c.user_id
  ) x;
  return jsonb_build_object('version', ver, 'consensi', out);
end;
$function$;
CREATE OR REPLACE FUNCTION public.admin_privacy_set(p_text text, p_titolare text, p_version text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare cur text;
        ver text;
        tit text := left(btrim(coalesce(p_titolare,'')), 200);
        txt text := coalesce(p_text,'');
        now_it timestamptz := now();
begin
  if not public.is_admin() then
    raise exception 'Solo un admin può modificare l''informativa' using errcode = '42501';
  end if;
  if length(txt) < 1 or length(txt) > 20000 then
    raise exception 'Il testo deve avere tra 1 e 20.000 caratteri';
  end if;
  -- niente markup: si mostra sempre con escape lato client; qui si tolgono i tag più evidenti
  txt := regexp_replace(txt, '<[^>]*>', '', 'g');
  cur := public.privacy_current_version();
  -- La versione la assegna solo il server. p_version resta nella firma per
  -- compatibilità, ma viene ignorato: un client non deve poter ripubblicare
  -- una versione già accettata e così saltare il nuovo consenso.
  if cur ~ '^[0-9]+$' then
    ver := (cur::int + 1)::text;
  else
    ver := to_char(now_it at time zone 'Europe/Rome', 'YYYYMMDD-HH24MI');
  end if;
  perform set_config('pergioco.privacy_write', 'on', true);
  insert into public.app_settings(key, value)
  values (
    'privacy',
    jsonb_build_object(
      'version', ver,
      'text', txt,
      'titolare', tit,
      'updated_at', now_it
    )
  )
  on conflict (key) do update set value = excluded.value;
  return jsonb_build_object('ok', true, 'version', ver, 'updated_at', now_it, 'text_len', length(txt));
end;
$function$;
CREATE OR REPLACE FUNCTION public.admin_set_admin(p_email text, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_email text;
  v_uid uuid;
begin
  perform public.require_privacy_ok();
  if not public.is_superadmin() then
    raise exception 'Solo il superadmin può gestire gli admin' using errcode='42501';
  end if;
  v_email := lower(trim(coalesce(p_email, '')));
  if v_email = '' or length(v_email) > 254 or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Email non valida';
  end if;
  select u.id into v_uid from auth.users u where lower(u.email) = v_email limit 1;
  if exists (
    select 1 from public.admins a
     where a.super
       and (lower(a.email) = v_email or (v_uid is not null and a.user_id = v_uid))
  ) then
    raise exception 'Non puoi modificare o togliere un superadmin' using errcode='42501';
  end if;
  if coalesce(p_on, true) then
    insert into public.admins(email, user_id, super) values (v_email, v_uid, false)
    on conflict (email) do update set user_id = coalesce(excluded.user_id, public.admins.user_id)
      where public.admins.super = false;
    delete from public.moderators
     where lower(email) = v_email
        or (v_uid is not null and user_id = v_uid);
  else
    delete from public.admins
     where (lower(email) = v_email or (v_uid is not null and user_id = v_uid))
       and super = false;
  end if;
end $function$;
CREATE OR REPLACE FUNCTION public.admin_set_admin_member(p_member text, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid;
  v_email text;
begin
  perform public.require_privacy_ok();
  if not public.is_superadmin() then
    raise exception 'Solo il superadmin può gestire gli admin' using errcode='42501';
  end if;
  if p_member is null or p_member !~ '^[A-Za-z0-9_-]{1,64}$' then
    raise exception 'Socio non valido';
  end if;
  select m.user_id into v_uid from public.members m where m.id = p_member;
  if v_uid is null then raise exception 'Il socio non ha un account collegato'; end if;
  select u.email into v_email from auth.users u where u.id = v_uid;
  if v_email is null or length(trim(v_email)) = 0 then raise exception 'Account non trovato'; end if;
  perform public.admin_set_admin(v_email, p_on);
end $function$;
CREATE OR REPLACE FUNCTION public.admin_set_moderator(p_email text, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_email text;
  v_uid uuid;
begin
  perform public.require_privacy_ok();
  if not public.is_admin() then
    raise exception 'Solo gli admin' using errcode = '42501';
  end if;
  v_email := lower(trim(coalesce(p_email, '')));
  if v_email = '' or length(v_email) > 254 or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Email non valida';
  end if;
  select u.id into v_uid from auth.users u where lower(u.email) = v_email limit 1;
  if exists (
    select 1 from public.admins a
     where lower(a.email) = v_email
        or (v_uid is not null and a.user_id = v_uid)
  ) then
    raise exception 'Questa persona è già admin';
  end if;
  if coalesce(p_on, true) then
    insert into public.moderators(email, user_id)
    values (v_email, v_uid)
    on conflict (email) do update
      set user_id = coalesce(excluded.user_id, public.moderators.user_id);
  else
    delete from public.moderators where lower(email) = v_email;
  end if;
end;
$function$;
CREATE OR REPLACE FUNCTION public.admin_set_moderator_member(p_member text, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid;
  v_email text;
begin
  perform public.require_privacy_ok();
  if not public.is_admin() then
    raise exception 'Solo gli admin' using errcode = '42501';
  end if;
  if p_member is null or p_member !~ '^[A-Za-z0-9_-]{1,64}$' then
    raise exception 'Socio non valido';
  end if;
  select m.user_id into v_uid from public.members m where m.id = p_member;
  if v_uid is null then
    raise exception 'Il socio non ha un account collegato';
  end if;
  select u.email into v_email from auth.users u where u.id = v_uid;
  if v_email is null or length(trim(v_email)) = 0 then
    raise exception 'Account non trovato';
  end if;
  perform public.admin_set_moderator(v_email, p_on);
end;
$function$;
CREATE OR REPLACE FUNCTION public.admins_guard_super()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare n int;
begin
  if tg_op = 'DELETE' then
    if old.super and not exists (select 1 from public.admins a where a.super and a.email is distinct from old.email) then
      raise exception 'Deve restare almeno un superadmin' using errcode = '42501';
    end if;
    if old.super and public.is_superadmin()
       and (
         (old.user_id is not null and old.user_id = auth.uid())
         or lower(old.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
       ) then
      raise exception 'Non puoi toglierti da solo il ruolo di superadmin' using errcode = '42501';
    end if;
    return old;
  end if;
  if tg_op = 'UPDATE' then
    if old.super is distinct from new.super then
      if public.is_superadmin()
         and (
           (old.user_id is not null and old.user_id = auth.uid())
           or lower(old.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
         ) then
        raise exception 'Non puoi toglierti da solo il ruolo di superadmin' using errcode = '42501';
      end if;
      if old.super and not new.super
         and not exists (select 1 from public.admins a where a.super and a.email is distinct from old.email) then
        raise exception 'Deve restare almeno un superadmin' using errcode = '42501';
      end if;
    end if;
    return new;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.antero_albo_fill()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
 select m.nome, m.emoji into new.nome, new.emoji from public.antero_meccaniche m where m.id = new.meccanica_id;
 if new.nome is null then raise exception 'Errore antero: meccanica inesistente'; end if;
 new.created_by = auth.uid(); new.created_at = now(); return new; end $function$;
CREATE OR REPLACE FUNCTION public.antero_albo_trim()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin delete from public.antero_albo where id in (select id from public.antero_albo order by created_at desc, id desc offset 25); return null; end $function$;
CREATE OR REPLACE FUNCTION public.antero_mecc_norm()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin new.nome = regexp_replace(btrim(new.nome), '\s+', ' ', 'g'); if new.emoji is not null then new.emoji = nullif(btrim(new.emoji),''); end if; new.updated_at = now(); return new; end $function$;
CREATE OR REPLACE FUNCTION public.bgg_recent_users_valid(v jsonb)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select
    v is not null
    and jsonb_typeof(v) = 'object'
    and jsonb_typeof(v->'users') = 'array'
    and jsonb_array_length(v->'users') <= 5
    and not exists (
      select 1
      from jsonb_array_elements_text(v->'users') as u(name)
      where length(name) < 1 or length(name) > 50
         or name !~ '^[A-Za-z0-9][A-Za-z0-9_ -]*$'
    );
$function$;
CREATE OR REPLACE FUNCTION public.brand_valid(v jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
declare k text; s text; c jsonb; raw text;
begin
  if v is null or jsonb_typeof(v)<>'object' then return false; end if;
  for k in select jsonb_object_keys(v) loop
    if k not in ('nome','motto','citta','instagram','email','logo','logo_barra','colori') then return false; end if;
  end loop;
  if coalesce(length(btrim(v->>'nome')),0) not between 2 and 40 then return false; end if;
  if length(coalesce(v->>'motto',''))>80 or length(coalesce(v->>'citta',''))>40 then return false; end if;
  if coalesce(v->>'instagram','')<>'' and (v->>'instagram') !~ '^[A-Za-z0-9._]{1,30}$' then return false; end if;
  if coalesce(v->>'email','')<>'' and ((v->>'email') !~ '^[^@\s<>"]+@[^@\s<>"]+\.[A-Za-z]{2,}$' or length(v->>'email')>120) then return false; end if;
  foreach k in array array['logo','logo_barra'] loop
    s:=coalesce(v->>k,'');
    if s='' then continue; end if;
    if length(s)>150000 then return false; end if;
    if s ~ '^https://[^\s"<>]+$' then continue; end if;
    if s !~ '^data:image/(svg\+xml|png|jpeg|webp);base64,[A-Za-z0-9+/=]+$' then return false; end if;
    if s ~ '^data:image/svg' then
      begin raw:=convert_from(decode(substr(s,strpos(s,',')+1),'base64'),'UTF8');
      exception when others then return false; end;
      if raw ~* '(<script|javascript:|\son[a-z]+\s*=|<foreignObject|xlink:href\s*=\s*["'']?\s*(https?|data):)' then return false; end if;
    end if;
  end loop;
  c:=v->'colori';
  if c is not null then
    if jsonb_typeof(c)<>'object' then return false; end if;
    for k in select jsonb_object_keys(c) loop
      if k not in ('primario','secondario','accento','sfondo','barra1','barra2','filo') then return false; end if;
      if (c->>k) !~ '^#[0-9A-Fa-f]{6}$' then return false; end if;
    end loop;
  end if;
  return true;
end $function$;
CREATE OR REPLACE FUNCTION public.can_read_app()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select not public.is_deactivated_user();
$function$;
CREATE OR REPLACE FUNCTION public.coppa_apri(p uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c coppe;
begin
  perform public.require_privacy_ok();
 if auth.uid() is null or not public.is_staff() then raise exception 'Solo staff'; end if;
 select * into c from coppe where id=p for update;
 if not found or c.stato<>'bozza' then raise exception 'La Coppa non è in bozza'; end if;
 if c.formato not in ('1v1','tavoli','misto') then raise exception 'Formato non valido'; end if;
 if cardinality(c.pool)<c.turni then raise exception 'Il pool (%) deve avere almeno tanti giochi quanti i turni (%)',cardinality(c.pool),c.turni; end if;
 update coppe set stato='iscrizioni' where id=p; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_avanza(p uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c coppe;
begin
  perform public.require_privacy_ok();
 if auth.uid() is null or not public.is_staff() then raise exception 'Solo staff'; end if;
 select * into c from coppe where id=p for update;
 if not found or c.stato<>'in_corso' then raise exception 'Coppa non in corso'; end if;
 if c.formato='1v1' then
  if exists(select 1 from coppa_incontri where coppa_id=p and turno=c.turno and vincitore is null) then raise exception 'Mancano risultati nel turno'; end if;
  if c.turno<c.turni then update coppe set turno=c.turno+1 where id=p; perform public.cp_genera(p,c.turno+1); return; end if;
  insert into coppa_finale(coppa_id,member_id,pos,vinte,perse,ranking,buchholz) select p,member_id,pos,vinte,perse,elo,buch from public.cp_ordine(p);
 else
  if exists(select 1 from coppa_tavoli where coppa_id=p and turno=c.turno and cardinality(membri)>=2 and posizioni is null) then raise exception 'Mancano risultati nel turno'; end if;
  if c.turno<c.turni then update coppe set turno=c.turno+1 where id=p; perform public.cp_genera_t(p,c.turno+1); return; end if;
  insert into coppa_finale(coppa_id,member_id,pos,vinte,perse,ranking,buchholz,punti,primi) select p,member_id,pos,primi,tavoli-primi,elo,round(buch)::int,punti,primi from public.cp_ordine_t(p);
 end if;
 update coppe set stato='concluso',concluso_at=now(),campione=(select member_id from coppa_finale where coppa_id=p and pos=1) where id=p; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_avvia(p uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c coppe; n int;
begin
  perform public.require_privacy_ok();
 if auth.uid() is null or not public.is_staff() then raise exception 'Solo staff'; end if;
 select * into c from coppe where id=p for update;
 if not found or c.stato<>'iscrizioni' then raise exception 'Iscrizioni non aperte'; end if;
 n:=(select count(*) from coppa_iscritti where coppa_id=p);
 if n<2 then raise exception 'Servono almeno 2 iscritti'; end if;
 if c.formato='tavoli' and n<3 then raise exception 'Servono almeno 3 iscritti per i tavoli'; end if;
 -- con 2-4 iscritti esiste un solo tavolo possibile: e i tavoli identici non si ripetono mai
 if c.formato<>'1v1' and n<=4 and c.turni>1 then raise exception 'Con % iscritti c''è un solo tavolo possibile: imposta 1 turno',n; end if;
 if cardinality(c.pool)<c.turni then raise exception 'Pool più piccolo dei turni'; end if;
 update coppe set stato='in_corso',turno=1 where id=p;
 if c.formato='1v1' then perform public.cp_genera(p,1); else perform public.cp_genera_t(p,1); end if; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_config(p uuid, p_turni integer, p_pool text[], p_formato text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c coppe; q text[];
begin
  perform public.require_privacy_ok();
 if auth.uid() is null or not public.is_staff() then raise exception 'Solo staff'; end if;
 select * into c from coppe where id=p for update; if not found then raise exception 'Coppa inesistente'; end if;
 if p_turni is null or p_turni not between 1 and 5 then raise exception 'Turni: da 1 a 5'; end if;
 q:=public.cp_pool_ok(p_pool,p_formato);
 if c.stato='concluso' then raise exception 'Coppa conclusa'; end if;
 if c.stato='in_corso' then
  if p_formato<>c.formato then raise exception 'Formato non modificabile a torneo iniziato'; end if;
  if not (c.pool <@ q) then raise exception 'A torneo iniziato si possono solo aggiungere giochi'; end if;
  if p_turni<c.turno then raise exception 'Turni già giocati: %',c.turno; end if;
 end if;
 update coppe set turni=p_turni,pool=q,formato=p_formato where id=p; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_crea(p_turni integer, p_pool text[], p_formato text DEFAULT '1v1'::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare q text[]; nid uuid;
begin
  perform public.require_privacy_ok();
 if auth.uid() is null or not public.is_staff() then raise exception 'Solo lo staff può creare la Coppa'; end if;
 if p_turni is null or p_turni not between 1 and 5 then raise exception 'Turni: da 1 a 5'; end if;
 if exists(select 1 from coppe where stato<>'concluso') then raise exception 'C''è già una % non conclusa', public.mod_nome('coppa','Coppa Antero'); end if;
 q:=public.cp_pool_ok(p_pool,p_formato);
 insert into coppe(edizione,formato,turni,pool,created_by) values((select coalesce(max(edizione),0)+1 from coppe),p_formato,p_turni,q,auth.uid()) returning id into nid;
 return nid; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_date(p uuid, p_inizio date, p_fine date, p_scadenze date[] DEFAULT '{}'::date[])
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c coppe; d date; k int:=0; prev date;
begin
  perform public.require_privacy_ok();
 if auth.uid() is null or not public.is_staff() then raise exception 'Solo staff'; end if;
 select * into c from coppe where id=p for update; if not found then raise exception 'Coppa inesistente'; end if;
 if c.stato='concluso' then raise exception 'Coppa conclusa'; end if;
 if p_inizio is not null and p_fine is not null and p_fine<p_inizio then raise exception 'La data di fine deve essere uguale o successiva all''inizio'; end if;
 if p_inizio is not null and p_fine is not null and p_fine>p_inizio+366 then raise exception 'Durata massima: un anno'; end if;
 p_scadenze:=coalesce(p_scadenze,'{}');
 if cardinality(p_scadenze)>c.turni then raise exception 'Più scadenze che turni'; end if;
 foreach d in array p_scadenze loop k:=k+1;
  if d is null then continue; end if;
  if (p_inizio is not null and d<p_inizio) or (p_fine is not null and d>p_fine) then raise exception 'Scadenza del turno % fuori dalle date della Coppa',k; end if;
  if prev is not null and d<prev then raise exception 'Le scadenze dei turni devono essere in ordine'; end if; prev:=d; end loop;
 update coppe set data_inizio=p_inizio,data_fine=p_fine,scadenze=p_scadenze where id=p; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_elimina(p uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
 if auth.uid() is null or not public.is_staff() then raise exception 'Solo staff'; end if;
 if not exists(select 1 from coppe where id=p and stato in ('bozza','iscrizioni')) then raise exception 'Si elimina solo prima dell''inizio'; end if;
 delete from coppe where id=p; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_iscrivi(p uuid, p_member text DEFAULT NULL::text, p_esci boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare m text:=public.cp_me(); c coppe;
begin
  perform public.require_privacy_ok();
 if auth.uid() is null then raise exception 'Accedi per iscriverti'; end if;
 if p_member is not null and p_member is distinct from m then
  if not public.is_staff() then raise exception 'Puoi iscrivere solo te stesso'; end if; m:=p_member; end if;
 if m is null then raise exception 'Il tuo account non è collegato a un socio'; end if;
 select * into c from coppe where id=p for update;
 if not found or c.stato<>'iscrizioni' then raise exception 'Iscrizioni chiuse'; end if;
 if p_esci then delete from coppa_iscritti where coppa_id=p and member_id=m; return; end if;
 if not exists(select 1 from members where id=m and active) then raise exception 'Socio non attivo'; end if;
 if (select count(*) from coppa_iscritti where coppa_id=p)>=64 then raise exception 'Coppa piena'; end if;
 insert into coppa_iscritti(coppa_id,member_id) values(p,m) on conflict do nothing; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_lista()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select case when auth.uid() is null then null else jsonb_build_object(
  'coppe',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'edizione',c.edizione,'stato',c.stato,'turni',c.turni,'turno',c.turno,'formato',c.formato,'campione',c.campione,'concluso_at',c.concluso_at,
     'data_inizio',c.data_inizio,'data_fine',c.data_fine,'iscritti',(select count(*) from coppa_iscritti i where i.coppa_id=c.id)) order by c.edizione desc) from coppe c where c.stato<>'bozza' or public.is_staff()),'[]'),
  'finali',coalesce((select jsonb_agg(jsonb_build_object('c',f.coppa_id,'m',f.member_id,'pos',f.pos,'v',f.vinte,'p',f.perse,'r',f.ranking,'b',f.buchholz,'pt',f.punti)) from coppa_finale f),'[]'),
  'incontri',coalesce((select jsonb_agg(jsonb_build_object('c',i.coppa_id,'t',i.turno,'a',i.a,'b',i.b,'w',i.vincitore)) from coppa_incontri i join coppe c on c.id=i.coppa_id and c.stato='concluso'),'[]'),
  'tavoli',coalesce((select jsonb_agg(jsonb_build_object('c',t.coppa_id,'t',t.turno,'pos',t.posizioni)) from coppa_tavoli t join coppe c on c.id=t.coppa_id and c.stato='concluso' where cardinality(t.membri)>=2),'[]'),
  'me',public.cp_me(),'staff',public.is_staff()) end $function$;
CREATE OR REPLACE FUNCTION public.coppa_risultato(p_incontro uuid, p_vincitore text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare i coppa_incontri; c coppe; st boolean:=public.is_staff(); me text:=public.cp_me(); pid text; pj jsonb;
begin
  perform public.require_privacy_ok();
 if auth.uid() is null then raise exception 'Accedi'; end if;
 select * into i from coppa_incontri where id=p_incontro for update; if not found then raise exception 'Incontro inesistente'; end if;
 select * into c from coppe where id=i.coppa_id for update;
 if c.stato<>'in_corso' or i.turno<>c.turno then raise exception 'Il turno è chiuso'; end if;
 if i.b is null then raise exception 'Turno di riposo: vittoria a tavolino'; end if;
 if p_vincitore is null or p_vincitore not in (i.a,i.b) then raise exception 'Vincitore non valido'; end if;
 if not st and (me is null or me not in (i.a,i.b)) then raise exception 'Solo i due giocatori o lo staff'; end if;
 if i.vincitore is not null and not st then raise exception 'Risultato già inserito: per correggerlo chiedi allo staff'; end if;
 pj:=jsonb_build_array(jsonb_build_object('memberId',i.a,'winner',i.a=p_vincitore,'score',null),jsonb_build_object('memberId',i.b,'winner',i.b=p_vincitore,'score',null));
 pid:=coalesce(i.play_id,'cpa'||substr(md5(i.id::text),1,10));
 if exists(select 1 from plays where id=pid) then update plays set players=pj,updated_at=now() where id=pid;
 else insert into plays(id,game_id,date,coop,players,note) values(pid,i.game_id,(now() at time zone 'Europe/Rome')::date,false,pj,
   public.mod_nome('coppa','Coppa Antero')||' '||public.cp_roman(c.edizione)||' · turno '||i.turno); end if;
 update coppa_incontri set vincitore=p_vincitore,play_id=pid,inserito_da=auth.uid(),aggiornato_at=now() where id=i.id; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_risultato_t(p_tavolo uuid, p_pos jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare t coppa_tavoli; c coppe; st boolean:=public.is_staff(); me text:=public.cp_me(); pid text; pj jsonb; m text; q int; s int;
begin
  perform public.require_privacy_ok();
 if auth.uid() is null then raise exception 'Accedi'; end if;
 select * into t from coppa_tavoli where id=p_tavolo for update; if not found then raise exception 'Tavolo inesistente'; end if;
 select * into c from coppe where id=t.coppa_id for update;
 if c.stato<>'in_corso' or t.turno<>c.turno then raise exception 'Il turno è chiuso'; end if;
 s:=cardinality(t.membri); if s<2 then raise exception 'Turno di riposo'; end if;
 if not st and (me is null or not me=any(t.membri)) then raise exception 'Solo i giocatori del tavolo o lo staff'; end if;
 if t.posizioni is not null and not st then raise exception 'Risultato già inserito: per correggerlo chiedi allo staff'; end if;
 if p_pos is null or jsonb_typeof(p_pos)<>'object' or octet_length(p_pos::text)>600 then raise exception 'Posizioni non valide'; end if;
 if (select count(*) from jsonb_object_keys(p_pos))<>s or exists(select 1 from jsonb_object_keys(p_pos) k where not k=any(t.membri)) then raise exception 'Servono le posizioni di tutti e soli i giocatori del tavolo'; end if;
 foreach m in array t.membri loop
  if jsonb_typeof(p_pos->m)<>'number' or (p_pos->>m)!~'^[1-4]$' then raise exception 'Posizione non valida'; end if;
  q:=(p_pos->>m)::int; if q>s then raise exception 'Posizione oltre il numero di giocatori'; end if;
  if q<>1+(select count(*) from unnest(t.membri) o where (p_pos->>o)::int<q) then raise exception 'Posizioni incoerenti (pari merito: es. 1,1,3)'; end if;
 end loop;
 pj:=(select jsonb_agg(jsonb_build_object('memberId',x,'winner',(p_pos->>x)::int=1,'score',null) order by (p_pos->>x)::int,x) from unnest(t.membri) x);
 pid:=coalesce(t.play_id,'cpt'||substr(md5(t.id::text),1,10));
 if exists(select 1 from plays where id=pid) then update plays set players=pj,updated_at=now() where id=pid;
 else insert into plays(id,game_id,date,coop,players,note) values(pid,t.game_id,(now() at time zone 'Europe/Rome')::date,false,pj,
   public.mod_nome('coppa','Coppa Antero')||' '||public.cp_roman(c.edizione)||' · turno '||t.turno); end if;
 update coppa_tavoli set posizioni=p_pos,play_id=pid,inserito_da=auth.uid(),aggiornato_at=now() where id=t.id; end $function$;
CREATE OR REPLACE FUNCTION public.coppa_vista(p uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select case when auth.uid() is null or not exists(select 1 from coppe x where x.id=p and (x.stato<>'bozza' or public.is_staff())) then null else jsonb_build_object(
  'coppa',(select to_jsonb(c)-'created_by' from coppe c where c.id=p),
  'iscritti',coalesce((select jsonb_agg(member_id order by created_at) from coppa_iscritti where coppa_id=p),'[]'),
  'incontri',coalesce((select jsonb_agg(jsonb_build_object('id',id,'turno',turno,'a',a,'b',b,'game_id',game_id,'vincitore',vincitore,'play_id',play_id) order by turno,a) from coppa_incontri where coppa_id=p),'[]'),
  'tavoli',coalesce((select jsonb_agg(jsonb_build_object('id',id,'turno',turno,'membri',to_jsonb(membri),'game_id',game_id,'posizioni',posizioni) order by turno,cardinality(membri) desc,membri[1]) from coppa_tavoli where coppa_id=p),'[]'),
  'classifica',case when (select formato from coppe where id=p)='1v1' then
    coalesce((select jsonb_agg(jsonb_build_object('member_id',member_id,'pos',pos,'vinte',vinte,'perse',perse,'ranking',elo,'buchholz',buch) order by pos) from public.cp_ordine(p)),'[]')
   else coalesce((select jsonb_agg(jsonb_build_object('member_id',member_id,'pos',pos,'punti',punti,'primi',primi,'tavoli',tavoli,'ranking',elo,'buchholz',buch) order by pos) from public.cp_ordine_t(p)),'[]') end,
  'me',public.cp_me(),'staff',public.is_staff()) end $function$;
CREATE OR REPLACE FUNCTION public.cp_bt(p uuid, rem text[], inf jsonb)
 RETURNS text[]
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare x text; y text; r text[]; rest text[]; n int;
begin
 if coalesce(cardinality(rem),0)=0 then return '{}'; end if;
 n:=coalesce(nullif(current_setting('cp.n',true),''),'0')::int+1; perform set_config('cp.n',n::text,true);
 if n>50000 then return null; end if;
 x:=rem[1];
 for y in select u from unnest(rem[2:]) u
   where not exists(select 1 from coppa_incontri i where i.coppa_id=p and i.b is not null and least(i.a,i.b)=least(x,u) and greatest(i.a,i.b)=greatest(x,u))
     and cardinality(public.cp_liberi(p,x,u))>0
   order by abs((inf->x->>'v')::int-(inf->u->>'v')::int),abs((inf->x->>'e')::int-(inf->u->>'e')::int)+abs((inf->x->>'x')::int-(inf->u->>'x')::int)/10.0,array_position(rem,u) loop
  rest:=array(select u from unnest(rem[2:]) u where u<>y);
  r:=public.cp_bt(p,rest,inf);
  if r is not null then return array[x,y]||r; end if;
 end loop;
 return null; end $function$;
CREATE OR REPLACE FUNCTION public.cp_genera(p uuid, t integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare ord text[]; inf jsonb; r text[]; bye text; c text; i int;
begin
 select array_agg(member_id order by vinte desc,elo desc,xp desc,member_id),
        jsonb_object_agg(member_id,jsonb_build_object('v',vinte,'e',elo,'x',xp)) into ord,inf from public.cp_stand(p);
 perform set_config('cp.n','0',true);
 if cardinality(ord)%2=1 then
  for c in select u from unnest(ord) with ordinality q(u,k) where not exists(select 1 from coppa_incontri b where b.coppa_id=p and b.a=q.u and b.b is null) order by k desc loop
   r:=public.cp_bt(p,array_remove(ord,c),inf);
   if r is not null then bye:=c; exit; end if;
  end loop;
 else r:=public.cp_bt(p,ord,inf); end if;
 if r is null then raise exception 'Nessun abbinamento valido (rivincite o giochi esauriti): aggiungi giochi al pool'; end if;
 if bye is not null then insert into coppa_incontri(coppa_id,turno,a,vincitore) values(p,t,bye,bye); end if;
 i:=1; while i<cardinality(r) loop
  insert into coppa_incontri(coppa_id,turno,a,b,game_id) values(p,t,r[i],r[i+1],
    public.cp_gioco(p,r[i],r[i+1],(inf->r[i]->>'v')::int,(inf->r[i+1]->>'v')::int,t));
  i:=i+2; end loop;
end $function$;
CREATE OR REPLACE FUNCTION public.cp_genera_t(p uuid, t integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c coppe; ord text[]; inf jsonb; n int; sz int[]; bye text; a text[]; off int[]; k int; i int; j int; ti int; tj int; x text; best numeric; cur numeric; nw numeric; improved boolean; pass int:=0; tot numeric:=0;
begin
 select * into c from coppe where id=p;
 select array_agg(member_id order by punti desc,elo desc,xp desc,member_id),
   jsonb_object_agg(member_id,jsonb_build_object('v',punti,'e',elo)) into ord,inf from public.cp_stand_t(p);
 n:=cardinality(ord);
 for i in 1..n loop inf:=jsonb_set(inf,array[ord[i],'i'],to_jsonb(i)); end loop;
 sz:=public.cp_sizes(n,c.formato);
 if sz is null and c.formato<>'misto' and n=5 then
  -- 5 giocatori a tavoli: uno riposa (chi è più in basso e non ha ancora riposato)
  select u into bye from unnest(ord) with ordinality q(u,r) where not exists(select 1 from coppa_tavoli b where b.coppa_id=p and cardinality(b.membri)=1 and b.membri[1]=q.u) order by r desc limit 1;
  if bye is null then raise exception 'Nessun riposo disponibile'; end if;
  ord:=array_remove(ord,bye); n:=4; sz:='{4}';
 end if;
 if sz is null then raise exception 'Servono almeno 3 giocatori (2 nel formato misto)'; end if;
 a:=ord; off:='{}'; k:=1; foreach i in array sz loop off:=off||k; k:=k+i; end loop; off:=off||k;
 -- ricerca locale: scambi tra tavoli finché il costo totale scende
 loop pass:=pass+1; improved:=false;
  for ti in 1..cardinality(sz) loop for tj in ti+1..cardinality(sz) loop
   for i in off[ti]..off[ti+1]-1 loop for j in off[tj]..off[tj+1]-1 loop
    cur:=public.cp_tcost(p,a[off[ti]:off[ti+1]-1],inf)+public.cp_tcost(p,a[off[tj]:off[tj+1]-1],inf);
    x:=a[i]; a[i]:=a[j]; a[j]:=x;
    nw:=public.cp_tcost(p,a[off[ti]:off[ti+1]-1],inf)+public.cp_tcost(p,a[off[tj]:off[tj+1]-1],inf);
    if nw+1e-9<cur then improved:=true; else x:=a[i]; a[i]:=a[j]; a[j]:=x; end if;
   end loop; end loop; end loop; end loop;
  exit when not improved or pass>=8;
 end loop;
 for ti in 1..cardinality(sz) loop tot:=tot+public.cp_tcost(p,a[off[ti]:off[ti+1]-1],inf); end loop;
 if tot>=1e7 then raise exception 'Nessuna composizione valida (tavoli già giocati o giochi esauriti): aggiungi giochi al pool'; end if;
 if bye is not null then insert into coppa_tavoli(coppa_id,turno,membri) values(p,t,array[bye]); end if;
 for ti in 1..cardinality(sz) loop
  insert into coppa_tavoli(coppa_id,turno,membri,game_id) values(p,t,a[off[ti]:off[ti+1]-1],public.cp_gioco_t(p,a[off[ti]:off[ti+1]-1],inf,t));
 end loop;
end $function$;
CREATE OR REPLACE FUNCTION public.cp_gioco(p uuid, pa text, pb text, va integer, vb integer, t integer)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 with cand as (select unnest(public.cp_liberi(p,pa,pb)) g),
 st as (select pl.game_id g,e->>'memberId' m,count(*)::float8 n,(count(*) filter(where e->>'winner'='true'))::float8 w
   from plays pl cross join lateral jsonb_array_elements(pl.players) e
   where pl.game_id in (select g from cand) and not coalesce(pl.coop,false) and e->>'memberId' in (pa,pb) group by 1,2),
 sc as (select cand.g,(coalesce(sa.w,0)+1)/(coalesce(sa.n,0)+2) ra,(coalesce(sb.w,0)+1)/(coalesce(sb.n,0)+2) rb,
   coalesce(sa.n-sa.w,0) la,coalesce(sb.n-sb.w,0) lb from cand left join st sa on sa.g=cand.g and sa.m=pa left join st sb on sb.g=cand.g and sb.m=pb)
 select g from sc order by
   3*sign(vb-va)*(ra-rb)            -- favorito chi ha meno vittorie
   -abs(ra-rb)                       -- equilibrio
   -0.5*((la>=3 and ra<0.3)::int+(lb>=3 and rb<0.3)::int) desc,   -- evita giochi "maledetti"
   md5(p::text||t||pa||pb||g) limit 1 $function$;
CREATE OR REPLACE FUNCTION public.cp_gioco_t(p uuid, mm text[], inf jsonb, t integer)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 with cand as (select unnest(public.cp_liberi_t(p,mm)) g),
 mx as (select max((inf->u->>'v')::numeric) mv from unnest(mm) u),
 st as (select pl.game_id g,e->>'memberId' m,count(*)::float8 n,(count(*) filter(where e->>'winner'='true'))::float8 w
   from plays pl cross join lateral jsonb_array_elements(pl.players) e
   where pl.game_id in (select g from cand) and not coalesce(pl.coop,false) and e->>'memberId'=any(mm) group by 1,2),
 r as (select cand.g,u m,(coalesce(st.w,0)+1)/(coalesce(st.n,0)+2) ra,coalesce(st.n-st.w,0) l,((select mv from mx)-(inf->u->>'v')::numeric)::float8 wt
   from cand cross join unnest(mm) u left join st on st.g=cand.g and st.m=u),
 sc as (select g,sum(wt*(ra-(select avg(r2.ra) from r r2 where r2.g=r.g))) fav,coalesce(stddev_pop(ra),0) sd,sum((l>=3 and ra<0.3)::int) cur from r group by g)
 select g from sc order by 3*fav-sd-0.5*cur desc,md5(p::text||t||array_to_string(mm,',')||g) limit 1 $function$;
CREATE OR REPLACE FUNCTION public.cp_incontro_chk()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
 if new.game_id is not null then
  if not exists(select 1 from coppe c where c.id=new.coppa_id and new.game_id=any(c.pool)) then raise exception 'Gioco fuori dal pool della Coppa'; end if;
  if exists(select 1 from coppa_incontri i where i.coppa_id=new.coppa_id and i.id<>new.id and i.game_id=new.game_id
            and (i.a in (new.a,new.b) or i.b in (new.a,new.b))) then raise exception 'Gioco già giocato da uno dei due in questa Coppa'; end if;
 end if;
 if not exists(select 1 from coppa_iscritti s where s.coppa_id=new.coppa_id and s.member_id=new.a)
  or (new.b is not null and not exists(select 1 from coppa_iscritti s where s.coppa_id=new.coppa_id and s.member_id=new.b)) then raise exception 'Giocatore non iscritto'; end if;
 return new; end $function$;
CREATE OR REPLACE FUNCTION public.cp_key(m text[])
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$ select array_to_string(array(select x from unnest(m) x order by x),'|') $function$;
CREATE OR REPLACE FUNCTION public.cp_liberi(p uuid, pa text, pb text)
 RETURNS text[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select coalesce(array_agg(g),'{}') from (select unnest(c.pool) g from coppe c where c.id=p) q
 where exists(select 1 from games where id=q.g) and not exists(select 1 from coppa_incontri i where i.coppa_id=p and i.game_id=q.g and (i.a in (pa,pb) or i.b in (pa,pb))) $function$;
CREATE OR REPLACE FUNCTION public.cp_liberi_t(p uuid, mm text[])
 RETURNS text[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select coalesce(array_agg(q.g order by q.g),'{}') from (select unnest(c.pool) g from coppe c where c.id=p) q join games x on x.id=q.g
 where coalesce(x.min_players,1)<=cardinality(mm) and coalesce(x.max_players,99)>=cardinality(mm)
   and not exists(select 1 from coppa_tavoli t where t.coppa_id=p and t.game_id=q.g and t.membri && mm) $function$;
CREATE OR REPLACE FUNCTION public.cp_me()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select id from members where user_id=auth.uid() and user_id is not null and active order by id limit 1 $function$;
CREATE OR REPLACE FUNCTION public.cp_ordine(p uuid)
 RETURNS TABLE(member_id text, pos integer, vinte integer, perse integer, elo integer, buch integer, h2h integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 with s as (select * from public.cp_stand(p)),
 h as (select s.member_id, (count(c.id) filter(where c.vincitore=s.member_id and o.member_id is not null))::int h from s
   left join coppa_incontri c on c.coppa_id=p and c.b is not null and (c.a=s.member_id or c.b=s.member_id)
   left join s o on o.member_id=case when c.a=s.member_id then c.b else c.a end and o.vinte=s.vinte group by s.member_id)
 select s.member_id,(row_number() over(order by s.vinte desc,h.h desc,s.elo desc,s.buch desc,s.xp desc,s.member_id))::int,s.vinte,s.perse,s.elo,s.buch,h.h
 from s join h on h.member_id=s.member_id order by 2 $function$;
CREATE OR REPLACE FUNCTION public.cp_ordine_t(p uuid)
 RETURNS TABLE(member_id text, pos integer, punti numeric, primi integer, tavoli integer, elo integer, buch numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select s.member_id,(row_number() over(order by s.punti desc,s.primi desc,s.elo desc,s.buch desc,s.xp desc,s.member_id))::int,s.punti,s.primi,s.tavoli,s.elo,s.buch
 from public.cp_stand_t(p) s order by 2 $function$;
CREATE OR REPLACE FUNCTION public.cp_pool_ok(p_pool text[], p_formato text)
 RETURNS text[]
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare q text[]; lo int; hi int;
begin
 if p_formato is null or p_formato not in ('1v1','tavoli','misto') then raise exception 'Formato non valido'; end if;
 lo:=case p_formato when '1v1' then 2 when 'tavoli' then 3 else 2 end; hi:=case p_formato when '1v1' then 2 else 4 end;
 q:=array(select distinct g from unnest(coalesce(p_pool,'{}')) g where g is not null);
 if cardinality(q)>60 then raise exception 'Pool troppo grande (max 60)'; end if;
 -- 1v1: il gioco deve ammettere 2 giocatori (come prima); tavoli/misto: almeno un numero di giocatori ammesso nel formato
 if exists(select 1 from unnest(q) g where g!~'^[A-Za-z0-9_-]{1,40}$' or not exists(select 1 from games x where x.id=g and not coalesce(x.coop,false) and not coalesce(x.is_expansion,false)
    and coalesce(x.min_players,1)<=hi and coalesce(x.max_players,99)>=lo))
 then raise exception 'Pool: gioco non valido per questo formato'; end if;
 return q; end $function$;
CREATE OR REPLACE FUNCTION public.cp_pt(s integer, q integer, k integer)
 RETURNS numeric
 LANGUAGE sql
 IMMUTABLE
AS $function$
 select case when s<=1 then 1.5 else (select avg(v) from unnest(case s when 4 then array[3,2,1,0]::numeric[] when 3 then array[3,1.5,0]::numeric[] else array[3,0]::numeric[] end) with ordinality u(v,i) where i between q and q+k-1) end $function$;
CREATE OR REPLACE FUNCTION public.cp_righe(p uuid)
 RETURNS TABLE(tid uuid, turno integer, m text, s integer, q integer, k integer, pt numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 with r as (select t.id,t.turno,x m,cardinality(t.membri) s,case when cardinality(t.membri)=1 then 1 else (t.posizioni->>x)::int end q,t.posizioni
            from coppa_tavoli t cross join lateral unnest(t.membri) x where t.coppa_id=p and (cardinality(t.membri)=1 or t.posizioni is not null))
 select r.id,r.turno,r.m,r.s,r.q,(select count(*) from r r2 where r2.id=r.id and r2.q=r.q)::int,null::numeric from r $function$;
CREATE OR REPLACE FUNCTION public.cp_roman(n integer)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
declare v int[]:=array[1000,900,500,400,100,90,50,40,10,9,5,4,1]; r text[]:=array['M','CM','D','CD','C','XC','L','XL','X','IX','V','IV','I']; o text:=''; i int;
begin for i in 1..13 loop while n>=v[i] loop o:=o||r[i]; n:=n-v[i]; end loop; end loop; return o; end $function$;
CREATE OR REPLACE FUNCTION public.cp_sizes(n integer, f text)
 RETURNS integer[]
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
begin
 if f='misto' then if n=2 then return '{2}'; elsif n=5 then return '{3,2}'; end if; end if;
 if n<3 then return null; end if;
 case n%4 when 0 then return array_fill(4,array[n/4]); when 3 then return array_fill(4,array[(n-3)/4])||array[3];
  when 2 then return array_fill(4,array[(n-6)/4])||array[3,3]; else if n<9 then return null; end if; return array_fill(4,array[(n-9)/4])||array[3,3,3]; end case; end $function$;
CREATE OR REPLACE FUNCTION public.cp_stand(p uuid)
 RETURNS TABLE(member_id text, vinte integer, perse integer, elo integer, buch integer, xp integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
#variable_conflict use_column
declare r record; e jsonb:='{}'; ea float8; eb float8; d float8; w text; l text;
begin
 for r in select c.vincitore,c.a,c.b from coppa_incontri c where c.coppa_id=p and c.b is not null and c.vincitore is not null order by c.turno loop
  w:=r.vincitore; l:=case when r.vincitore=r.a then r.b else r.a end;
  ea:=coalesce((e->>w)::float8,1000); eb:=coalesce((e->>l)::float8,1000);
  d:=greatest(1,32*(1-1/(1+power(10,(eb-ea)/400))));
  e:=e||jsonb_build_object(w,ea+d,l,eb-d);
 end loop;
 return query
 with s as (select i.member_id m from coppa_iscritti i where i.coppa_id=p),
 v as (select s.m, (count(c.id) filter(where c.vincitore=s.m))::int vin, (count(c.id) filter(where c.vincitore is not null and c.vincitore<>s.m))::int per
       from s left join coppa_incontri c on c.coppa_id=p and (c.a=s.m or c.b=s.m) group by s.m),
 bu as (select s.m, coalesce(sum(v2.vin),0)::int bb from s left join coppa_incontri c on c.coppa_id=p and c.b is not null and (c.a=s.m or c.b=s.m)
       left join v v2 on v2.m=case when c.a=s.m then c.b else c.a end group by s.m)
 select v.m, v.vin, v.per, round(coalesce((e->>v.m)::numeric,1000))::int, bu.bb, coalesce(x.xp,0)::int
 from v join bu on bu.m=v.m left join public.member_xp_base() x on x.member_id=v.m;
end $function$;
CREATE OR REPLACE FUNCTION public.cp_stand_t(p uuid)
 RETURNS TABLE(member_id text, punti numeric, primi integer, tavoli integer, elo integer, buch numeric, xp integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
#variable_conflict use_column
declare t record; a record; b record; e jsonb:='{}'; d jsonb; ea float8; eb float8; sa float8; kk float8;
begin
 for t in select distinct tid,turno,s from public.cp_righe(p) where s>=2 order by turno,tid loop
  d:='{}'; kk:=32.0/(t.s-1);
  for a in select * from public.cp_righe(p) where tid=t.tid loop
   for b in select * from public.cp_righe(p) where tid=t.tid and m<>a.m loop
    ea:=coalesce((e->>a.m)::float8,1000); eb:=coalesce((e->>b.m)::float8,1000);
    sa:=case when a.q<b.q then 1 when a.q=b.q then .5 else 0 end;
    d:=d||jsonb_build_object(a.m,coalesce((d->>a.m)::float8,0)+kk*(sa-1/(1+power(10,(eb-ea)/400))));
   end loop; end loop;
  for a in select key k,value::float8 v from jsonb_each_text(d) loop e:=e||jsonb_build_object(a.k,coalesce((e->>a.k)::float8,1000)+a.v); end loop;
 end loop;
 return query
 with s as (select i.member_id mm from coppa_iscritti i where i.coppa_id=p),
 r as (select x.*,public.cp_pt(x.s,x.q,x.k) pp from public.cp_righe(p) x),
 v as (select s.mm,coalesce(sum(r.pp),0) pu,(count(r.tid) filter(where r.s>=2 and r.q=1))::int pr,(count(r.tid) filter(where r.s>=2))::int tv from s left join r on r.m=s.mm group by s.mm),
 bu as (select s.mm,coalesce(sum(v2.pu),0) bb from s left join r on r.m=s.mm and r.s>=2 left join r o on o.tid=r.tid and o.m<>s.mm left join v v2 on v2.mm=o.m group by s.mm)
 select v.mm,v.pu,v.pr,v.tv,round(coalesce((e->>v.mm)::numeric,1000))::int,bu.bb,coalesce(x.xp,0)::int
 from v join bu on bu.mm=v.mm left join public.member_xp_base() x on x.member_id=v.mm;
end $function$;
CREATE OR REPLACE FUNCTION public.cp_tavolo_chk()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c coppe; s int:=cardinality(new.membri); m text;
begin
 select * into c from coppe where id=new.coppa_id;
 if c.formato not in ('tavoli','misto','4p') then raise exception 'Questa Coppa è 1 contro 1'; end if;
 if (select count(distinct x) from unnest(new.membri) x)<>s then raise exception 'Giocatore ripetuto nel tavolo'; end if;
 if s=2 and c.formato<>'misto' then raise exception 'Tavoli da 2 solo nel formato misto'; end if;
 foreach m in array new.membri loop
  if not exists(select 1 from coppa_iscritti i where i.coppa_id=new.coppa_id and i.member_id=m) then raise exception 'Giocatore non iscritto'; end if;
  if exists(select 1 from coppa_tavoli t where t.coppa_id=new.coppa_id and t.turno=new.turno and t.id<>new.id and m=any(t.membri)) then raise exception 'Giocatore già in un tavolo di questo turno'; end if;
 end loop;
 if new.game_id is not null then
  if not new.game_id=any(c.pool) then raise exception 'Gioco fuori dal pool della Coppa'; end if;
  if not exists(select 1 from games g where g.id=new.game_id and coalesce(g.min_players,1)<=s and coalesce(g.max_players,99)>=s) then raise exception 'Gioco non adatto a % giocatori',s; end if;
  if exists(select 1 from coppa_tavoli t where t.coppa_id=new.coppa_id and t.id<>new.id and t.game_id=new.game_id and t.membri && new.membri) then raise exception 'Gioco già giocato da uno dei giocatori in questa Coppa'; end if;
 end if;
 return new; end $function$;
CREATE OR REPLACE FUNCTION public.cp_tcost(p uuid, mm text[], inf jsonb)
 RETURNS numeric
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select case when cardinality(mm)>=2 and exists(select 1 from coppa_tavoli t where t.coppa_id=p and public.cp_key(t.membri)=public.cp_key(mm)) then 1e7
   when cardinality(mm)>=2 and cardinality(public.cp_liberi_t(p,mm))=0 then 1e7 else 0 end
  +100*(select count(*) from coppa_tavoli t,unnest(mm) a,unnest(mm) b where t.coppa_id=p and a<b and a=any(t.membri) and b=any(t.membri) and cardinality(t.membri)>=2)
  +coalesce((select 4*(max((inf->u->>'v')::numeric)-min((inf->u->>'v')::numeric))+(max((inf->u->>'i')::numeric)-min((inf->u->>'i')::numeric))/2.0 from unnest(mm) u),0) $function$;
CREATE OR REPLACE FUNCTION public.des_arrivato(p uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare d desideri; gid text; begin
  perform public.require_privacy_ok();
 if not public.is_staff() then raise exception 'Solo admin e moderatori possono cambiare lo stato'; end if;
 select * into d from desideri where id=p for update; if d.id is null then raise exception 'Proposta non trovata'; end if;
 if d.stato='arrivato' and d.game_id is not null then return d.game_id; end if;
 select id into gid from games where bgg_id=d.bgg_id order by created_at limit 1;
 if gid is null then
  gid:='bgg-'||d.bgg_id;
  if exists(select 1 from games where id=gid) then gid:='bgg-'||d.bgg_id||'-'||substr(md5(random()::text),1,6); end if;
  insert into games(id,name,min_players,max_players,min_time,max_time,play_time,bgg_id,thumb,categories,year,added_at)
  values(gid,left(d.nome,120),d.min_p,d.max_p,d.durata,d.durata,d.durata,d.bgg_id,d.thumb,nullif(d.categorie,'{}'),d.anno,now());
 end if;
 update desideri set game_id=gid,stato='arrivato',aggiornato_at=now() where id=p;
 return gid; end $function$;
CREATE OR REPLACE FUNCTION public.des_chiudi_scaduti(p_forza boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r desideri_periodi; w record; begin
 for r in select * from desideri_periodi where chiuso_at is null and (p_forza or (fine is not null and fine<=now())) for update loop
  select d.id,count(*)::int n into w from desideri_voti v join desideri d on d.id=v.desiderio_id where v.periodo_id=r.id group by d.id,d.created_at order by count(*) desc,d.created_at limit 1;
  update desideri_periodi set chiuso_at=least(now(),coalesce(fine,now())),vincitore=w.id,voti_vincitore=coalesce(w.n,0) where id=r.id;
 end loop; end $function$;
CREATE OR REPLACE FUNCTION public.des_collega(p uuid, p_game text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok(); if not public.is_staff() then raise exception 'Solo admin e moderatori possono cambiare lo stato'; end if;
 if not exists(select 1 from games where id=p_game) then raise exception 'Gioco non trovato'; end if;
 update desideri set game_id=p_game,stato='arrivato',aggiornato_at=now() where id=p; if not found then raise exception 'Proposta non trovata'; end if; end $function$;
CREATE OR REPLACE FUNCTION public.des_elimina(p uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok(); if not public.is_staff() then raise exception 'Solo staff'; end if; delete from desideri where id=p; end $function$;
CREATE OR REPLACE FUNCTION public.des_lista()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare me text:=public.cp_me(); st boolean:=public.is_staff(); pa desideri_periodi; pc desideri_periodi; pv uuid; begin
 if me is null and not st then raise exception 'Solo per i soci'; end if;
 perform public.des_chiudi_scaduti(false);
 select * into pa from desideri_periodi where chiuso_at is null limit 1;
 select * into pc from desideri_periodi where chiuso_at is not null order by chiuso_at desc limit 1;
 pv:=coalesce(pa.id,pc.id);
 return jsonb_build_object('me',me,'staff',st,'admin',public.is_admin(),
  'periodo',case when pa.id is null then null else jsonb_build_object('id',pa.id,'inizio',pa.inizio,'fine',pa.fine) end,
  'ultimo',case when pc.id is null then null else jsonb_build_object('id',pc.id,'inizio',pc.inizio,'chiuso',pc.chiuso_at,'vincitore',pc.vincitore,'voti',pc.voti_vincitore,
     'nome',(select nome from desideri where id=pc.vincitore)) end,
  'desideri',coalesce((select jsonb_agg(jsonb_build_object('id',d.id,'bgg_id',d.bgg_id,'nome',d.nome,'thumb',d.thumb,'min',d.min_p,'max',d.max_p,'durata',d.durata,'anno',d.anno,'peso',d.peso,
     'cat',to_jsonb(d.categorie),'perche',d.perche,'da',d.proposto_da,'stato',d.stato,'game_id',d.game_id,'creato',d.created_at,
     'voti',(select count(*) from desideri_voti v where v.desiderio_id=d.id and v.periodo_id=pv),
     'spiego',(select count(*) from desideri_spiego s where s.desiderio_id=d.id),
     'mio',exists(select 1 from desideri_voti v where v.desiderio_id=d.id and v.periodo_id=pa.id and v.member_id=me),
     'mio_sp',exists(select 1 from desideri_spiego s where s.desiderio_id=d.id and s.member_id=me)) order by d.created_at desc)
    from desideri d where d.stato<>'archiviato' or st),'[]'),
  'scout',coalesce((select jsonb_agg(proposto_da) from desideri where stato='arrivato'),'[]')); end $function$;
CREATE OR REPLACE FUNCTION public.des_periodo(p_azione text, p_fine timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok(); if not public.is_staff() then raise exception 'Solo staff'; end if;
 perform public.des_chiudi_scaduti(false);
 if p_azione='apri' then
  if exists(select 1 from desideri_periodi where chiuso_at is null) then raise exception 'C''è già una votazione aperta'; end if;
  if p_fine is not null and (p_fine<=now() or p_fine>now()+interval '366 days') then raise exception 'Scadenza non valida (futura, entro un anno)'; end if;
  insert into desideri_periodi(fine,aperto_da) values(p_fine,auth.uid());
 elsif p_azione='scadenza' then
  if p_fine is not null and (p_fine<=now() or p_fine>now()+interval '366 days') then raise exception 'Scadenza non valida (futura, entro un anno)'; end if;
  update desideri_periodi set fine=p_fine where chiuso_at is null; if not found then raise exception 'Nessuna votazione aperta'; end if;
 elsif p_azione='chiudi' then
  if not exists(select 1 from desideri_periodi where chiuso_at is null) then raise exception 'Nessuna votazione aperta'; end if;
  perform public.des_chiudi_scaduti(true);
 else raise exception 'Azione non valida'; end if; end $function$;
CREATE OR REPLACE FUNCTION public.des_proponi(p jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare me text:=public.cp_me(); b int; n text; th text; c text[]; i uuid; pr text; begin
  perform public.require_privacy_ok();
 if me is null then raise exception 'Per proporre un gioco il tuo account deve essere collegato a un socio'; end if;
 if p is null or jsonb_typeof(p)<>'object' or octet_length(p::text)>3000 then raise exception 'Dati non validi'; end if;
 b:=case when jsonb_typeof(p->'bgg_id')='number' then (p->>'bgg_id')::numeric::int end;
 if b is null or b<1 or b>99999999 then raise exception 'Gioco BGG non valido'; end if;
 n:=btrim(regexp_replace(coalesce(p->>'nome',''),'[\u0000-\u001f<>]','','g'));
 if char_length(n) not between 1 and 120 then raise exception 'Nome non valido'; end if;
 th:=nullif(p->>'thumb',''); if th is not null and (char_length(th)>400 or th !~ '^https://cf\.geekdo-images\.com/[A-Za-z0-9_./%=:()-]+$') then th:=null; end if;
 select coalesce(array_agg(x),'{}') into c from (select left(btrim(regexp_replace(e,'[\u0000-\u001f<>]','','g')),40) x from jsonb_array_elements_text(case when jsonb_typeof(p->'cat')='array' then p->'cat' else '[]' end) e limit 10) s where x<>'';
 pr:=nullif(btrim(regexp_replace(coalesce(p->>'perche',''),'[\u0000-\u0009\u000b-\u001f]','','g')),'');
 if char_length(pr)>200 then raise exception 'Il "perché" può avere al massimo 200 caratteri'; end if;
 if exists(select 1 from desideri where proposto_da=me and stato in ('proposto','valutazione','ordinato')) then raise exception 'Hai già una proposta attiva: puoi proporne un''altra quando la tua arriva o viene archiviata'; end if;
 if exists(select 1 from games where bgg_id=b or lower(btrim(name))=lower(n)) then raise exception 'Questo gioco è già in ludoteca'; end if;
 if exists(select 1 from desideri where bgg_id=b and stato<>'archiviato') then raise exception 'Questo gioco è già nella lista desideri'; end if;
 insert into desideri(bgg_id,nome,thumb,min_p,max_p,durata,anno,peso,categorie,perche,proposto_da) values(b,n,th,
  case when (p->>'min') ~ '^\d{1,2}$' and (p->>'min')::int between 1 and 20 then (p->>'min')::int end,
  case when (p->>'max') ~ '^\d{1,2}$' and (p->>'max')::int between 1 and 30 then (p->>'max')::int end,
  case when (p->>'durata') ~ '^\d{1,4}$' and (p->>'durata')::int between 1 and 1440 then (p->>'durata')::int end,
  case when (p->>'anno') ~ '^\d{4}$' and (p->>'anno')::int between 1800 and 2100 then (p->>'anno')::int end,
  case when (p->>'peso') ~ '^\d(\.\d+)?$' and (p->>'peso')::numeric between 1 and 5 then round((p->>'peso')::numeric,2) end,c,pr,me) returning id into i;
 if (select min_p>max_p from desideri where id=i) then update desideri set max_p=min_p where id=i; end if;
 return i; end $function$;
CREATE OR REPLACE FUNCTION public.des_proponi_voto(p jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare me text:=public.cp_me(); i uuid; begin
  perform public.require_privacy_ok();
 if me is null then raise exception 'Per proporre un gioco il tuo account deve essere collegato a un socio'; end if;
 if p is null or jsonb_typeof(p)<>'object' or octet_length(p::text)>3000 then raise exception 'Dati non validi'; end if;
 i:=public.des_proponi(p);
 if i is null then raise exception 'Proposta non registrata'; end if;
 perform public.des_vota(i,true);
 return i; end $function$;
CREATE OR REPLACE FUNCTION public.des_ritira(p uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok(); if not exists(select 1 from desideri where id=p and proposto_da=public.cp_me() and stato='proposto') then raise exception 'Puoi ritirare solo la tua proposta finché è in stato Proposto'; end if;
 delete from desideri where id=p; end $function$;
CREATE OR REPLACE FUNCTION public.des_spiego(p uuid, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare me text:=public.cp_me(); begin
  perform public.require_privacy_ok(); if me is null then raise exception 'Solo i soci'; end if;
 if not exists(select 1 from desideri where id=p and stato<>'archiviato') then raise exception 'Proposta non trovata'; end if;
 if p_on then insert into desideri_spiego values(p,me) on conflict do nothing; else delete from desideri_spiego where desiderio_id=p and member_id=me; end if; end $function$;
CREATE OR REPLACE FUNCTION public.des_stato(p uuid, p_stato text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin if not public.is_staff() then raise exception 'Solo admin e moderatori possono cambiare lo stato'; end if;
 if p_stato is null or p_stato not in ('proposto','valutazione','ordinato','arrivato','archiviato') then raise exception 'Stato non valido'; end if;
 update desideri set stato=p_stato,aggiornato_at=now() where id=p; if not found then raise exception 'Proposta non trovata'; end if; end $function$;
CREATE OR REPLACE FUNCTION public.des_vota(p uuid, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare me text:=public.cp_me(); pa uuid; begin
  perform public.require_privacy_ok();
 if me is null then raise exception 'Solo i soci possono votare'; end if;
 perform public.des_chiudi_scaduti(false);
 select id into pa from desideri_periodi where chiuso_at is null;
 -- v36.1: si può votare sempre; se non c'è un periodo aperto se ne apre uno senza scadenza (la scadenza serve solo a chiudere e decretare il vincitore)
 if pa is null then begin insert into desideri_periodi(fine,aperto_da) values(null,auth.uid()) returning id into pa; exception when unique_violation then select id into pa from desideri_periodi where chiuso_at is null; end; end if;
 if not exists(select 1 from desideri where id=p and stato in ('proposto','valutazione')) then raise exception 'Questa proposta non si può votare'; end if;
 if p_on then insert into desideri_voti(periodo_id,desiderio_id,member_id) values(pa,p,me) on conflict do nothing;
 else delete from desideri_voti where periodo_id=pa and desiderio_id=p and member_id=me; end if; end $function$;
CREATE OR REPLACE FUNCTION public.ev_log(a text, e uuid, p uuid, d jsonb)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 insert into public.evento_audit(chi,azione,evento_id,pren_id,dettagli) values(coalesce(auth.jwt()->>'email','sistema'),a,e,p,d) $function$;
CREATE OR REPLACE FUNCTION public.ev_nomi_ok(a text[])
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select a is not null and coalesce(array_ndims(a),1) = 1 and cardinality(a) <= 10
     and not exists (select 1 from unnest(a) n where n is null or btrim(n) = '' or not public.txt_ok(n, 80)) $function$;
CREATE OR REPLACE FUNCTION public.ev_occupati(e uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(sum(1 + cardinality(ospiti_nomi)), 0)::int from public.evento_pren where evento_id = e and stato in ('confermata','in_attesa_conferma') $function$;
CREATE OR REPLACE FUNCTION public.ev_pren_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
 if old.stato in ('confermata','in_attesa_conferma','attesa') and new.stato in ('annullata','rifiutata') then perform public.ev_promuovi(new.evento_id); end if;
 return null; end $function$;
CREATE OR REPLACE FUNCTION public.ev_promuovi(e uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare ev public.eventi; r record;
begin
  perform public.require_privacy_ok();
  select * into ev from public.eventi where id = e for update; if ev.annullato then return; end if;
  for r in select * from public.evento_pren where evento_id = e and stato = 'attesa' order by created_at loop
    exit when public.ev_occupati(e) + 1 + cardinality(r.ospiti_nomi) > ev.posti;
    update public.evento_pren set stato = case when coalesce(ev.quota,0) > 0 or coalesce(ev.caparra,0) > 0 or coalesce(ev.quota_ospiti,0) > 0 then 'in_attesa_conferma' else 'confermata' end, updated_at = now() where id = r.id;
    perform public.ev_log('promossa_da_attesa', e, r.id, null);
  end loop; end $function$;
CREATE OR REPLACE FUNCTION public.evening_from_date()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if tg_op='UPDATE' and new.date is not distinct from old.date then new.evening:=old.evening; return new; end if;
  new.evening:=(array['Domenica','Lunedì','Martedì','Mercoledì','Giovedì','Venerdì','Sabato'])[extract(dow from new.date)::int+1];
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.eventi_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
 if (tg_op='INSERT' or new.inizio is distinct from old.inizio) and new.inizio<now() then
  raise exception 'La data dell''evento non può essere nel passato' using errcode='22023'; end if;
 if tg_op='INSERT' then new.created_by:=auth.uid(); end if;
 return new; end $function$;
CREATE OR REPLACE FUNCTION public.eventi_ospiti_sync()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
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
  return new; end $function$;
CREATE OR REPLACE FUNCTION public.evento_annulla(p_evento uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare ev public.eventi;
begin
  perform public.require_privacy_ok();
 select * into ev from public.eventi where id=p_evento;
 if not found then raise exception 'Evento non trovato'; end if;
 if now()>ev.chiusura then raise exception 'Prenotazioni chiuse: non è più possibile annullare' using errcode='22023'; end if;
 update public.evento_pren set stato='annullata',updated_at=now() where evento_id=p_evento and user_id=auth.uid() and stato in ('confermata','in_attesa_conferma','attesa');
 if not found then raise exception 'Nessuna prenotazione da annullare'; end if; end $function$;
CREATE OR REPLACE FUNCTION public.evento_info(p_evento uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select case when exists(select 1 from public.eventi where id = p_evento and (public.is_staff() or inizio > now() - interval '12 hours')) then jsonb_build_object(
    'occupati', public.ev_occupati(p_evento),
    'attesa', (select count(*) from public.evento_pren where evento_id = p_evento and stato = 'attesa'),
    'presenti', (select count(*) + coalesce(sum(cardinality(ospiti_nomi)), 0) from public.evento_pren where evento_id = p_evento and presente),
    'nomi', coalesce((select jsonb_agg(jsonb_build_object('member_id', p.member_id, 'ospite', cardinality(p.ospiti_nomi) > 0, 'n_ospiti', cardinality(p.ospiti_nomi)) order by p.created_at)
                      from public.evento_pren p where p.evento_id = p_evento and p.stato in ('confermata','in_attesa_conferma')), '[]'::jsonb)) end $function$;
CREATE OR REPLACE FUNCTION public.evento_pren_ospiti_sync()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if cardinality(new.ospiti_nomi) = 0 and new.ospite is not null and btrim(new.ospite) <> '' then new.ospiti_nomi := array[btrim(new.ospite)]; end if;
  new.ospite := new.ospiti_nomi[1];
  return new; end $function$;
CREATE OR REPLACE FUNCTION public.evento_prenota(p_evento uuid, p_ospite text)
 RETURNS text
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select public.evento_prenota(p_evento, case when nullif(btrim(p_ospite), '') is null then '{}'::text[] else array[p_ospite] end) $function$;
CREATE OR REPLACE FUNCTION public.evento_prenota(p_evento uuid, p_ospiti text[] DEFAULT '{}'::text[])
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
  return st; end $function$;
CREATE OR REPLACE FUNCTION public.evento_presenze(p_member text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select jsonb_build_object('eventi',count(*),'tornei',count(*) filter (where e.torneo)) from public.evento_pren p join public.eventi e on e.id=p.evento_id where p.member_id=p_member and p.presente $function$;
CREATE OR REPLACE FUNCTION public.evento_staff(p_pren uuid, p_azione text, p_importo numeric DEFAULT NULL::numeric, p_presente boolean DEFAULT NULL::boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r public.evento_pren; chi text:=coalesce(auth.jwt()->>'email','staff');
begin
  perform public.require_privacy_ok();
 if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
 select * into r from public.evento_pren where id=p_pren for update; if not found then raise exception 'Prenotazione non trovata'; end if;
 if p_azione in ('conferma_caparra','correggi_importo') and (p_importo is null or p_importo<0 or p_importo>10000 or p_importo<>round(p_importo,2)) then
  raise exception 'Importo non valido (tra 0 e 10000 €, massimo 2 decimali)' using errcode='22023'; end if;
 if p_azione='conferma_caparra' then
  if r.stato<>'in_attesa_conferma' then raise exception 'La prenotazione non è in attesa di conferma'; end if;
  update public.evento_pren set stato='confermata',caparra_importo=p_importo,caparra_da=chi,caparra_at=now(),updated_at=now() where id=p_pren;
  perform public.ev_log('caparra_confermata',r.evento_id,p_pren,jsonb_build_object('importo',p_importo));
 elsif p_azione='annulla_caparra' then
  if r.stato<>'confermata' or r.caparra_at is null then raise exception 'Nessuna caparra confermata da annullare'; end if;
  -- resta un posto occupato (in_attesa_conferma): il trigger promuove solo su annullata/rifiutata
  update public.evento_pren set stato='in_attesa_conferma',presente=false,caparra_importo=null,caparra_da=null,caparra_at=null,
   caparra_mod_da=chi,caparra_mod_at=now(),updated_at=now() where id=p_pren;
  perform public.ev_log('caparra_annullata',r.evento_id,p_pren,jsonb_build_object('importo_prima',r.caparra_importo,'confermata_da',r.caparra_da,'confermata_il',r.caparra_at));
 elsif p_azione='correggi_importo' then
  if r.stato<>'confermata' or r.caparra_at is null then raise exception 'Nessuna caparra confermata da correggere'; end if;
  update public.evento_pren set caparra_importo=p_importo,caparra_mod_da=chi,caparra_mod_at=now(),updated_at=now() where id=p_pren;
  perform public.ev_log('caparra_corretta',r.evento_id,p_pren,jsonb_build_object('importo_prima',r.caparra_importo,'importo',p_importo));
 elsif p_azione='rifiuta' then
  if r.stato not in ('confermata','in_attesa_conferma','attesa') then raise exception 'Prenotazione già chiusa'; end if;
  update public.evento_pren set stato='rifiutata',updated_at=now() where id=p_pren;
  perform public.ev_log('prenotazione_annullata_staff',r.evento_id,p_pren,jsonb_build_object('stato_prima',r.stato));
 elsif p_azione='presente' then
  update public.evento_pren set presente=coalesce(p_presente,true),updated_at=now() where id=p_pren;
  perform public.ev_log(case when coalesce(p_presente,true) then 'presente' else 'assente' end,r.evento_id,p_pren,null);
 else raise exception 'Azione sconosciuta'; end if; end $function$;
CREATE OR REPLACE FUNCTION public.game_meta_check()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
 if exists(select 1 from unnest(coalesce(new.mechanics,'{}')||coalesce(new.categories,'{}')||coalesce(new.subdomains,'{}')) t where char_length(t)>80 or t ~ '[<>"`]') then raise exception 'game_meta: voce non valida'; end if;
 new.updated_at=now(); return new; end $function$;
CREATE OR REPLACE FUNCTION public.game_meta_on_game()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
 insert into public.game_meta(game_id,bgg_id,status) values(new.id,new.bgg_id,case when new.bgg_id is null and new.is_expansion then 'nobgg' else 'pending' end)
 on conflict (game_id) do update set bgg_id=coalesce(excluded.bgg_id,game_meta.bgg_id), status=case when game_meta.bgg_id is distinct from excluded.bgg_id and excluded.bgg_id is not null then 'pending' else game_meta.status end;
 return new; end $function$;
CREATE OR REPLACE FUNCTION public.games_import_bgg(p_games jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare g jsonb; ok int:=0; err int:=0; sk int:=0; ids text[]:='{}'; nid text; bid int; nm text;
  mn int; mx int; t0 int; t1 int; ag int; yr int; pt int; th text; exp boolean; coop boolean; kd text;
  arr text[]; sys text[]; gen text[]; pub text[]; lng text[];
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_admin() then raise exception 'solo admin' using errcode='42501'; end if;
  if p_games is null or jsonb_typeof(p_games)<>'array' then raise exception 'payload non valido'; end if;
  if jsonb_array_length(p_games)>500 then raise exception 'massimo 500 giochi'; end if;
  for g in select * from jsonb_array_elements(p_games) loop
    begin
      bid:=nullif(g->>'bggId','')::int;
      if bid is null or bid<1 or bid>99999999 then err:=err+1; continue; end if;
      if exists(select 1 from public.games x where x.bgg_id=bid) then sk:=sk+1; continue; end if;
      nm:=left(btrim(coalesce(g->>'name','')),100);
      if nm='' or nm ~ '[<>]' then err:=err+1; continue; end if;
      kd:=case when g->>'kind'='gdr' then 'gdr' else 'gdt' end;
      mn:=coalesce(nullif(g->>'min','')::int,1); mx:=coalesce(nullif(g->>'max','')::int,mn);
      if mn<1 or mx>100 or mx<mn then err:=err+1; continue; end if;
      t0:=coalesce(nullif(g->>'minT','')::int,30); t1:=coalesce(nullif(g->>'maxT','')::int,t0);
      if t0<0 or t1>1440 or t1<t0 then err:=err+1; continue; end if;
      ag:=coalesce(nullif(g->>'age','')::int,0); if ag<0 or ag>99 then ag:=0; end if;
      yr:=nullif(g->>'year','')::int; if yr is not null and (yr<1800 or yr>2100) then yr:=null; end if;
      pt:=nullif(g->>'playTime','')::int; if pt is not null and (pt<0 or pt>1440) then pt:=null; end if;
      th:=nullif(btrim(coalesce(g->>'thumb','')),'');
      if th is not null and (char_length(th)>500 or th !~* '^https://cf\.geekdo-images\.com/[A-Za-z0-9_./%=:()-]+$') then th:=null; end if;
      exp:=kd='gdt' and coalesce((g->>'isExp')::boolean,false); coop:=coalesce((g->>'coop')::boolean,false);
      sys:='{}'; gen:='{}'; pub:='{}'; lng:='{}';
      if kd='gdr' then
        select coalesce(array_agg(left(btrim(v),100)) filter (where btrim(v)<>'' and v !~ '[<>]'),'{}') into sys from (select jsonb_array_elements_text(case when jsonb_typeof(g->'rpgSystem')='array' then g->'rpgSystem' else '[]' end) v limit 10) s;
        select coalesce(array_agg(left(btrim(v),60)) filter (where btrim(v)<>'' and v !~ '[<>]'),'{}') into gen from (select jsonb_array_elements_text(case when jsonb_typeof(g->'rpgGenre')='array' then g->'rpgGenre' else '[]' end) v limit 20) s;
        select coalesce(array_agg(left(btrim(v),100)) filter (where btrim(v)<>'' and v !~ '[<>]'),'{}') into pub from (select jsonb_array_elements_text(case when jsonb_typeof(g->'rpgPublisher')='array' then g->'rpgPublisher' else '[]' end) v limit 10) s;
        select coalesce(array_agg(left(btrim(v),40)) filter (where btrim(v)<>'' and v !~ '[<>]'),'{}') into lng from (select jsonb_array_elements_text(case when jsonb_typeof(g->'rpgLang')='array' then g->'rpgLang' else '[]' end) v limit 10) s;
      end if;
      nid:='bgg'||bid::text;
      if exists(select 1 from public.games x where x.id=nid) then nid:=nid||'_'||substr(md5(random()::text),1,6); end if;
      insert into public.games(id,name,min_players,max_players,min_time,max_time,age,coop,bgg_id,thumb,play_time,year,is_expansion,added_at,categories,mechanics,best_players,rec_players,kind,rpg_system,rpg_genre,rpg_publisher,rpg_lang)
      values(nid,nm,mn,mx,t0,t1,ag,coop,bid,th,pt,yr,exp,now(),'{}','{}','{}','{}',kd,sys,gen,pub,lng);
      ok:=ok+1; ids:=ids||nid;
    exception when others then err:=err+1;
    end;
  end loop;
  return jsonb_build_object('ok',ok,'err',err,'skipped',sk,'ids',to_jsonb(ids));
end $function$;
CREATE OR REPLACE FUNCTION public.gdr_rec_valid(v jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
declare
  rec_ids constant text[] := array['sessioni','ore','sistemi','master','campagne','mese','oneshot'];
  badge_ids constant text[] := array['gs1','gs5','gs10','gs25','gh3','gh10','gh30','gy3','gy8','gm1','gm5','gm15','gc1','gc3','go5','gmo4','gpg5'];
  k text; r jsonb; b jsonb; n int; id text;
begin
  if v is null or jsonb_typeof(v)<>'object' then return false; end if;
  if exists(select 1 from jsonb_object_keys(v) x where x not in ('attivo','rec','badge')) then return false; end if;
  if jsonb_typeof(v->'attivo') is distinct from 'boolean' then return false; end if;
  if jsonb_typeof(v->'rec') is distinct from 'object' then return false; end if;
  if exists(select 1 from jsonb_object_keys(v->'rec') x where x <> all(rec_ids)) then return false; end if;
  foreach id in array rec_ids loop
    r := v->'rec'->id;
    if r is null or jsonb_typeof(r)<>'object' then return false; end if;
    if exists(select 1 from jsonb_object_keys(r) x where x not in ('nome')) then return false; end if;
    if jsonb_typeof(r->'nome')<>'string' or char_length(btrim(r->>'nome')) not between 2 and 40 or (r->>'nome') ~ '[<>]' then return false; end if;
  end loop;
  if jsonb_typeof(v->'badge') is distinct from 'object' then return false; end if;
  if exists(select 1 from jsonb_object_keys(v->'badge') x where x <> all(badge_ids)) then return false; end if;
  foreach id in array badge_ids loop
    b := v->'badge'->id;
    if b is null or jsonb_typeof(b)<>'object' then return false; end if;
    if exists(select 1 from jsonb_object_keys(b) x where x not in ('nome','desc','soglia')) then return false; end if;
    if jsonb_typeof(b->'nome')<>'string' or char_length(btrim(b->>'nome')) not between 2 and 40 or (b->>'nome') ~ '[<>]' then return false; end if;
    if jsonb_typeof(b->'desc')<>'string' or char_length(btrim(b->>'desc')) not between 2 and 120 or (b->>'desc') ~ '[<>]' then return false; end if;
    if jsonb_typeof(b->'soglia')<>'number' or (b->>'soglia') !~ '^[0-9]+$' then return false; end if;
    n := (b->>'soglia')::int;
    if id in ('gs1','gm1','gc1') and n not between 1 and 99 then return false; end if;
    if id in ('gs5','gs10','gs25','gm5','gm15','gc3','go5','gpg5','gy3','gy8') and n not between 1 and 99 then return false; end if;
    if id in ('gh3','gh10','gh30') and n not between 1 and 200 then return false; end if;
    if id = 'gmo4' and n not between 1 and 31 then return false; end if;
  end loop;
  return true;
end
$function$;
CREATE OR REPLACE FUNCTION public.int_arr_ok(a integer[], lo integer, hi integer, maxn integer)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select a is null or (cardinality(a) <= maxn and not exists(select 1 from unnest(a) x where x is null or x < lo or x > hi)) $function$;
CREATE OR REPLACE FUNCTION public.is_active_member()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select public.is_staff()
      or exists(
        select 1 from public.members m
        where m.user_id = auth.uid()
          and m.user_id is not null
          and m.active is true
          and coalesce(m.sospeso, false) is not true
      );
$function$;
CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (select 1 from public.admins a
    where a.user_id = auth.uid() or lower(a.email) = lower(coalesce(auth.jwt() ->> 'email', '')));
$function$;
CREATE OR REPLACE FUNCTION public.is_deactivated_user()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists(
    select 1 from public.members m
    where m.user_id = auth.uid()
      and m.user_id is not null
      and m.active is not true
  ) and not public.is_staff();
$function$;
CREATE OR REPLACE FUNCTION public.is_moderator()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.moderators m
     where (m.user_id is not null and m.user_id = auth.uid())
        or lower(m.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$function$;
CREATE OR REPLACE FUNCTION public.is_staff()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select public.is_admin() or public.is_moderator();
$function$;
CREATE OR REPLACE FUNCTION public.is_superadmin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.admins a
     where a.super
       and (
         (a.user_id is not null and a.user_id = auth.uid())
         or lower(a.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
       )
  );
$function$;
CREATE OR REPLACE FUNCTION public.level_for_xp(xp integer)
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
 select k+1 + case when public.xp_for_level(k+2)<=xp then 1 else 0 end
 from (select greatest(0,floor((-35+sqrt(1225+60.0*greatest(xp,0)))/30))::int k) s $function$;
CREATE OR REPLACE FUNCTION public.libro_audit_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r record; d text;
begin
 if tg_op='DELETE' then r:=old; else r:=new; end if;
 if tg_table_name='libro_quote' then d:='socio '||r.socio_id||' anno '||r.anno; else d:=r.cognome||' '||r.nome; end if;
 if tg_op='UPDATE' and tg_table_name<>'libro_quote' then new.updated_at:=now(); end if;
 insert into public.libro_audit(user_id,email,action,tabella,record_id,dettaglio)
 values(auth.uid(),auth.jwt()->>'email',case tg_op when 'INSERT' then 'create' when 'UPDATE' then 'update' else 'delete' end,tg_table_name,r.id::text,d);
 if tg_op='DELETE' then return old; end if; return new;
end $function$;
CREATE OR REPLACE FUNCTION public.libro_log(p_action text, p_tabella text, p_dettaglio text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
 if not public.is_admin() then raise exception 'Solo admin'; end if;
 if p_action not in ('export','import') or p_tabella not in ('libro_soci','libro_volontari') then raise exception 'Azione non valida'; end if;
 insert into public.libro_audit(user_id,email,action,tabella,dettaglio) values(auth.uid(),auth.jwt()->>'email',p_action,p_tabella,left(p_dettaglio,500));
end $function$;
CREATE OR REPLACE FUNCTION public.libro_match_members(p_nome text, p_cognome text, p_tessera text)
 RETURNS TABLE(id text, nome text, cognome text, motivo text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select m.id, m.nome, m.cognome,
    case
      when p_tessera is not null and btrim(p_tessera) <> '' and lower(btrim(coalesce(m.tessera,''))) = lower(btrim(p_tessera)) then 'tessera'
      else 'nome'
    end
  from public.members m
  where public.is_staff()
    and (
      (p_tessera is not null and btrim(p_tessera) <> '' and lower(btrim(coalesce(m.tessera,''))) = lower(btrim(p_tessera)))
      or public.member_name_key(m.nome, m.cognome) = public.member_name_key(p_nome, p_cognome)
    )
  order by 4 desc, m.cognome, m.nome;
$function$;
CREATE OR REPLACE FUNCTION public.libro_norm(t text)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$ select lower(trim(regexp_replace(extensions.unaccent(coalesce(t,'')),'\s+',' ','g'))) $function$;
CREATE OR REPLACE FUNCTION public.libro_soci_assign_tessera()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mt text;
begin
  if new.numero_tessera is not null then
    new.numero_tessera := nullif(btrim(new.numero_tessera), '');
  end if;
  if (new.numero_tessera is null or new.numero_tessera = '') and new.member_id is not null then
    select nullif(btrim(m.tessera),'') into mt from public.members m where m.id = new.member_id;
    if mt is not null then new.numero_tessera := mt; end if;
  end if;
  if new.numero_tessera is null or new.numero_tessera = '' then
    new.numero_tessera := public.next_tessera();
  end if;
  if new.member_id is not null then
    update public.members m
       set tessera = new.numero_tessera
     where m.id = new.member_id
       and m.tessera is distinct from new.numero_tessera;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.libro_soci_link()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mid text; n int; tes text;
begin
 if tg_op='INSERT' then
  if new.member_id is null then
    if new.numero_tessera is not null and btrim(new.numero_tessera) <> '' then
      select count(*) into n from public.members m
       where lower(btrim(coalesce(m.tessera,''))) = lower(btrim(new.numero_tessera));
      if n = 1 then
        select m.id into mid from public.members m
         where lower(btrim(coalesce(m.tessera,''))) = lower(btrim(new.numero_tessera));
        new.member_id := mid;
      end if;
    end if;
    if new.member_id is null then
      select count(*) into n from public.members m
       where public.member_name_key(m.nome, m.cognome) = public.member_name_key(new.nome, new.cognome);
      if n = 1 then
        select m.id into mid from public.members m
         where public.member_name_key(m.nome, m.cognome) = public.member_name_key(new.nome, new.cognome);
        new.member_id := mid;
      elsif n = 0 then
        mid:=to_hex((extract(epoch from clock_timestamp())*1000)::bigint)||substr(md5(random()::text),1,6);
        insert into public.members(id,nome,cognome,active,tessera)
          values(mid,new.nome,new.cognome,new.data_uscita is null,new.numero_tessera)
          returning tessera into tes;
        new.member_id:=mid;
        if tes is not null then new.numero_tessera := tes; end if;
        insert into public.libro_audit(user_id,email,action,tabella,record_id,dettaglio)
          values(auth.uid(),auth.jwt()->>'email','create','members',mid,'Creato socio partite da Libro soci: '||new.cognome||' '||new.nome);
      end if;
    end if;
  end if;
 elsif new.member_id is not null then
  if (new.nome,new.cognome) is distinct from (old.nome,old.cognome) and new.member_id is not distinct from old.member_id then
   update public.members set nome=new.nome,cognome=new.cognome where id=new.member_id;
   insert into public.libro_audit(user_id,email,action,tabella,record_id,dettaglio)
     values(auth.uid(),auth.jwt()->>'email','update','members',new.member_id,'Nome sincronizzato da Libro soci');
  end if;
  if (new.data_uscita is null) is distinct from (old.data_uscita is null) or new.member_id is distinct from old.member_id then
   update public.members set active=(new.data_uscita is null) where id=new.member_id and active is distinct from (new.data_uscita is null);
   if found then insert into public.libro_audit(user_id,email,action,tabella,record_id,dettaglio)
     values(auth.uid(),auth.jwt()->>'email','update','members',new.member_id,case when new.data_uscita is null then 'Socio partite riattivato' else 'Socio partite disattivato (uscita)' end); end if;
  end if;
 end if;
 return new;
end $function$;
CREATE OR REPLACE FUNCTION public.member_can_act(p_id text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists(
    select 1 from public.members m
    where m.id = p_id
      and m.active is true
      and coalesce(m.sospeso, false) is not true
  );
$function$;
CREATE OR REPLACE FUNCTION public.member_name_key(n text, c text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select array_to_string(
    array(select x from unnest(string_to_array(
      lower(trim(regexp_replace(extensions.unaccent(coalesce(n,'')||' '||coalesce(c,'')), '\s+', ' ', 'g'))),
      ' '
    )) x where x <> '' order by 1),
    ' '
  );
$function$;
CREATE OR REPLACE FUNCTION public.member_xp()
 RETURNS TABLE(member_id text, xp integer, level integer, dettaglio jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
with b as (select * from public.member_xp_cp()),
s as (select proposto_da mid,count(*)::int n from desideri where stato='arrivato' group by 1),
p as (select member_id mid, sum(xp)::int px from public.poll_xp_grant group by 1),
x as (
  select b.*,
         s.n,
         coalesce(p.px,0) as px,
         (b.xp + coalesce(40*s.n,0) + case when s.n is not null then 100 else 0 end + coalesce(p.px,0))::int tot
    from b
    left join s on s.mid=b.member_id
    left join p on p.mid=b.member_id
)
select member_id, tot,
  case when n is null and px=0 then level else public.level_for_xp(tot) end,
  case
    when n is null and px=0 then dettaglio
    else coalesce(dettaglio,'{}'::jsonb)
      || case when n is not null then jsonb_build_object(
           'scout', jsonb_build_array(n, 40*n),
           'badge', jsonb_build_array(
             coalesce((dettaglio->'badge'->>0)::int,0)+1,
             coalesce((dettaglio->'badge'->>1)::int,0)+100))
         else '{}'::jsonb end
      || case when px>0 then jsonb_build_object('sondaggi', jsonb_build_array(1, px)) else '{}'::jsonb end
  end
from x $function$;
CREATE OR REPLACE FUNCTION public.member_xp_base()
 RETURNS TABLE(member_id text, xp integer, level integer, dettaglio jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
with m as (select id,user_id from members where active),
pp as (select p.id play_id,p.game_id,p.date,p.evening,p.coop,p.created_at,p.explained_member_id,x.value v,x.ordinality o
       from plays p cross join lateral jsonb_array_elements(coalesce(p.players,'[]'::jsonb)) with ordinality x),
mine as (select pp.*, pp.v->>'memberId' mid from pp where pp.v->>'memberId' is not null),
st as (select mid,count(distinct play_id) n,count(distinct play_id) filter (where (v->>'winner')::boolean) wins,
       count(distinct play_id) filter (where coop and (v->>'winner')::boolean) coopwins,count(distinct game_id) distinct_g,
       count(distinct date) filter (where extract(dow from date)=4) thu,count(distinct date) filter (where extract(dow from date)=0) sun
       from mine group by mid),
sc as (select pp.*, (pp.v->>'score')::numeric s from pp where not coalesce(pp.coop,false) and pp.v->>'score' ~ '^\s*-?[0-9]+(\.[0-9]+)?\s*$'),
best as (select distinct on (game_id) game_id,v->>'memberId' mid from sc order by game_id,s desc,date,created_at,play_id,o),
rec as (select mid,count(*) n from best where mid is not null group by mid),
expl as (select distinct mid from mine join games g on g.id=mine.game_id where g.added_at is not null and (g.added_at at time zone 'UTC')::date=mine.date),
tb as (select t.id,t.date,t.host_id,t.play_id,x->>'memberId' mid from tables t left join lateral jsonb_array_elements(coalesce(t.players,'[]'::jsonb)) x on true),
host as (select host_id mid,count(*) n,count(*) filter (where play_id is not null) played from tables where host_id is not null group by host_id),
ser as (select mid,count(distinct date) n from (select mid,date from mine union select mid,date from tb where mid is not null union select host_id,date from tb where host_id is not null) u group by mid),
ev as (select m.id mid,count(distinct e.evento_id) n from m join evento_pren e on e.presente and e.ospite is null and (e.member_id=m.id or (e.member_id is null and e.user_id=m.user_id)) group by m.id),
rt as (select member_id mid,count(*) n from game_ratings group by member_id),
ex0 as (
  select p.explained_member_id mid, p.date, p.game_id
  from plays p
  where p.explained_member_id is not null
),
ex1 as (select distinct mid, date, game_id from ex0),
ex2 as (select * from (select ex1.*, row_number() over (partition by mid, date order by game_id) r from ex1) z where r<=2),
exst as (select mid, count(*)::int n, count(distinct game_id)::int dg from ex2 group by mid),
sp as (select p.id play_id,p.date,p.created_at,p.players,s.member_ids,s.pronostico,s.nuovo_per_tutti,
        (select array_agg(x order by x) from unnest(s.member_ids) x) grp
       from plays p join sfide s on s.id=p.sfida_id where not coalesce(p.coop,false)),
g1 as (select * from (select sp.*,row_number() over (partition by date,grp order by created_at,play_id) r from sp) z where r=1),
sm as (select g1.play_id,g1.date,g1.created_at,g1.member_ids,g1.pronostico,g1.nuovo_per_tutti,u.mid,
        coalesce((select bool_or(coalesce((x->>'winner')::boolean,false)) from jsonb_array_elements(g1.players) x where x->>'memberId'=u.mid),false) won
       from g1 cross join lateral unnest(g1.member_ids) u(mid)),
d2 as (select * from (select sm.*,row_number() over (partition by mid,date order by created_at,play_id) rd from sm) z where rd<=2),
sfs as (select z.*, (won and (pronostico->>mid)::numeric=(select min((pronostico->>y)::numeric) from unnest(member_ids) y)
                         and (pronostico->>mid)::numeric<(select max((pronostico->>y)::numeric) from unnest(member_ids) y)) underdog
        from (select d2.*,row_number() over (partition by mid,date_trunc('week',date) order by date,created_at,play_id) rw from d2) z where rw<=10),
pr as (select a.mid,b.mid opp,a.date,a.created_at,a.play_id,a.won aw,b.won bw from sfs a join sm b on b.play_id=a.play_id and b.mid<>a.mid),
riv as (select mid,bool_or(aw and not bw and coalesce(pbw and not paw,false)) r,max(c) rivali from
        (select pr.*,lag(aw) over w paw,lag(bw) over w pbw,count(*) over (partition by mid,opp) c from pr window w as (partition by mid,opp order by date,created_at,play_id)) z group by mid),
sfa as (select mid,count(*) n,count(*) filter (where won) w,count(*) filter (where underdog) u,count(*) filter (where nuovo_per_tutti) nuovi,
        bool_or(cardinality(member_ids)>=5) big from sfs group by mid),
b as (select m.id mid,coalesce(st.n,0) n,coalesce(st.wins,0) wins,coalesce(st.coopwins,0) coopwins,coalesce(st.distinct_g,0) dg,
       coalesce(st.thu,0) thu,coalesce(st.sun,0) sun,coalesce(rec.n,0) recs,coalesce(host.n,0) hosted,coalesce(host.played,0) hplayed,
       (expl.mid is not null) explorer,coalesce(ser.n,0) serate,coalesce(ev.n,0) eventi,coalesce(rt.n,0) rated,
       coalesce(sfa.n,0) sf_n,coalesce(sfa.w,0) sf_w,coalesce(sfa.u,0) sf_u,coalesce(sfa.nuovi,0) sf_nuovi,coalesce(sfa.big,false) sf_big,
       coalesce(riv.r,false) sf_riv,coalesce(riv.rivali,0) sf_rivali,
       coalesce(exst.n,0) expn,coalesce(exst.dg,0) expdg
      from m left join st on st.mid=m.id left join rec on rec.mid=m.id left join host on host.mid=m.id left join expl on expl.mid=m.id
      left join ser on ser.mid=m.id left join ev on ev.mid=m.id left join rt on rt.mid=m.id left join sfa on sfa.mid=m.id left join riv on riv.mid=m.id
      left join exst on exst.mid=m.id),
c as (select b.*, ((n>=1)::int+(wins>=1)::int+(n>=10)::int+(n>=25)::int+(n>=50)::int+(dg>=5)::int+(dg>=10)::int+(dg>=20)::int
       +(thu>=5)::int+(sun>=5)::int+(recs>=1)::int+(coopwins>=5)::int+(hosted>=5)::int+explorer::int+(rated>=10)::int
       +(sf_n>=1)::int+(sf_n>=10)::int+(sf_w>=5)::int+(sf_u>=1)::int+sf_riv::int+(sf_rivali>=5)::int+(sf_nuovi>=3)::int+sf_big::int
       +(expn>=1)::int+(expn>=10)::int+(expn>=25)::int+(expdg>=10)::int) badges from b),
x as (select c.*, (10*n+5*wins+15*serate+25*eventi+20*hplayed+10*dg+30*badges+10*sf_n+5*sf_w+15*sf_u)::int tot from c)
select mid,tot,public.level_for_xp(tot),jsonb_build_object(
 'partite',jsonb_build_array(n,10*n),'vittorie',jsonb_build_array(wins,5*wins),'serate',jsonb_build_array(serate,15*serate),
 'eventi',jsonb_build_array(eventi,25*eventi),'tavoli',jsonb_build_array(hplayed,20*hplayed),'giochi_nuovi',jsonb_build_array(dg,10*dg),
 'badge',jsonb_build_array(badges,30*badges),'sfide',jsonb_build_array(sf_n,10*sf_n),'sfide_vinte',jsonb_build_array(sf_w,5*sf_w),
 'sfavorito',jsonb_build_array(sf_u,15*sf_u)) from x
$function$;
CREATE OR REPLACE FUNCTION public.member_xp_cp()
 RETURNS TABLE(member_id text, xp integer, level integer, dettaglio jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
with b as (select * from public.member_xp_base()),
f as (select f.member_id mid,f.pos,c.turni,
   (select count(*) from coppa_incontri i where i.coppa_id=f.coppa_id and i.b is not null and f.member_id in (i.a,i.b) and i.vincitore<>f.member_id)
   +(select count(*) from coppa_tavoli t where t.coppa_id=f.coppa_id and cardinality(t.membri)>=2 and f.member_id=any(t.membri) and (t.posizioni->>f.member_id)::int>1) perse,
   exists(select 1 from coppa_incontri i where i.coppa_id=f.coppa_id and i.turno=1 and i.b is not null and f.member_id in (i.a,i.b) and i.vincitore<>f.member_id)
   or exists(select 1 from coppa_tavoli t where t.coppa_id=f.coppa_id and t.turno=1 and cardinality(t.membri)>=2 and f.member_id=any(t.membri) and (t.posizioni->>f.member_id)::int>1) r1,
   exists(select 1 from coppa_incontri i join coppa_finale w on w.coppa_id=i.coppa_id and w.pos=1 where i.coppa_id=f.coppa_id and i.b is not null
          and i.vincitore=f.member_id and w.member_id in (i.a,i.b) and w.member_id<>f.member_id)
   or exists(select 1 from coppa_tavoli t join coppa_finale w on w.coppa_id=t.coppa_id and w.pos=1 where t.coppa_id=f.coppa_id and cardinality(t.membri)>=2
          and f.member_id=any(t.membri) and w.member_id=any(t.membri) and w.member_id<>f.member_id and (t.posizioni->>f.member_id)::int<(t.posizioni->>w.member_id)::int) giant
  from coppa_finale f join coppe c on c.id=f.coppa_id and c.stato='concluso'),
k as (select mid,count(*)::int n,(count(*) filter(where pos=1))::int camp,
   (1+bool_or(pos<=3)::int+bool_or(pos=1)::int+bool_or(perse=0 and turni>=3)::int+bool_or(giant)::int+bool_or(r1 and pos<=3)::int+(count(*)>=3)::int) bad
  from f group by mid),
x as (select b.*,k.mid,k.n,k.camp,k.bad,(b.xp+coalesce(50*k.n+150*k.camp+100*k.bad,0))::int tot from b left join k on k.mid=b.member_id)
select member_id,tot,case when mid is null then level else public.level_for_xp(tot) end,
 case when mid is null then dettaglio else dettaglio||jsonb_build_object('coppa',jsonb_build_array(n,50*n),'coppa_campione',jsonb_build_array(camp,150*camp),
   'badge',jsonb_build_array((dettaglio->'badge'->>0)::int+bad,(dettaglio->'badge'->>1)::int+100*bad)) end
from x $function$;
CREATE OR REPLACE FUNCTION public.members_directory()
 RETURNS TABLE(id text, nome text, cognome text, soprannome text, active boolean, sospeso boolean, created_at timestamp with time zone, user_id uuid, avatar text, color text, fav_game_id text, stats_pubbliche boolean, photo_url text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
#variable_conflict use_column
declare v_staff boolean; v_ok boolean;
begin
  if auth.uid() is null then raise exception 'Accesso richiesto' using errcode = '42501'; end if;
  if not public.can_read_app() then raise exception 'Account disattivato' using errcode = '42501'; end if;
  v_staff := public.is_staff();
  v_ok := public.privacy_is_ok();
  return query
  with b as (
    select m.id, m.nome, m.cognome, m.soprannome, m.active, m.sospeso, m.created_at, m.user_id, m.avatar, m.color,
           m.fav_game_id, m.stats_pubbliche, m.photo_url,
           nullif(btrim(m.cognome), '') as c, lower(btrim(coalesce(m.nome, ''))) as n
      from public.members m),
  k as (
    select x.id,
           coalesce((select min(g) from generate_series(1, char_length(x.c)) g
                      where not exists (select 1 from b o
                                         where o.id <> x.id and o.n = x.n and o.c is not null
                                           and lower(left(o.c, g)) = lower(left(x.c, g)))), char_length(x.c)) as len
      from b x where x.c is not null)
  select b.id, b.nome,
         case when v_staff or b.c is null or (v_ok and b.user_id is not null and b.user_id = auth.uid()) then b.cognome
              when k.len >= char_length(b.c) then b.c
              else left(b.c, k.len) || '.' end,
         b.soprannome, b.active, b.sospeso, b.created_at, b.user_id, b.avatar, b.color, b.fav_game_id, b.stats_pubbliche, b.photo_url
    from b left join k on k.id = b.id;
end $function$;
CREATE OR REPLACE FUNCTION public.members_no_dup_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if exists (
    select 1 from public.members m
     where m.id is distinct from new.id
       and public.member_name_key(m.nome, m.cognome) <> ''
       and public.member_name_key(m.nome, m.cognome) = public.member_name_key(new.nome, new.cognome)
  ) then
    raise exception 'Esiste già un socio con lo stesso nome e cognome' using errcode='23505';
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.members_photo_off_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.photo_url is not null and (new.active is not true or new.user_id is distinct from old.user_id) then
    new.photo_url := null;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.members_tessera_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.tessera is not null then
    new.tessera := nullif(btrim(new.tessera), '');
  end if;
  if tg_op = 'INSERT' then
    if new.tessera is null then
      new.tessera := public.next_tessera();
    elsif not public.is_admin() and auth.uid() is not null then
      new.tessera := public.next_tessera();
    end if;
  elsif tg_op = 'UPDATE' then
    if new.tessera is distinct from old.tessera
       and not public.is_admin()
       and auth.uid() is not null then
      raise exception 'Solo un admin può modificare il numero di tessera' using errcode='42501';
    end if;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.mod_nome(k text, def text)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(nullif(btrim((select value->k->>'nome' from public.app_settings where key='moduli')),''),def) $function$;
CREATE OR REPLACE FUNCTION public.moduli_valid(v jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
declare k text; m jsonb;
begin
  if v is null or jsonb_typeof(v)<>'object' then return false; end if;
  for k in select jsonb_object_keys(v) loop
    if k not in ('coppa','sfida','libri') then return false; end if;
    m:=v->k; if jsonb_typeof(m)<>'object' then return false; end if;
    if exists(select 1 from jsonb_object_keys(m) x where x not in ('attivo','nome','desc')) then return false; end if;
    if jsonb_typeof(m->'attivo') is distinct from 'boolean' then return false; end if;
    if m ? 'nome' and (jsonb_typeof(m->'nome')<>'string' or char_length(btrim(m->>'nome')) not between 2 and 40 or (m->>'nome') ~ '[<>]') then return false; end if;
    if m ? 'desc' and (jsonb_typeof(m->'desc')<>'string' or char_length(m->>'desc')>120 or (m->>'desc') ~ '[<>]') then return false; end if;
  end loop;
  return true;
end $function$;
CREATE OR REPLACE FUNCTION public.mpg_stamp()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin new.updated_at:=now(); new.updated_by:=auth.uid(); return new; end $function$;
CREATE OR REPLACE FUNCTION public.my_tessera()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare m public.members%rowtype; ls public.libro_soci%rowtype;
begin
  perform public.require_privacy_ok();
  select * into m from public.members where user_id = auth.uid() and user_id is not null order by id limit 1;
  if not found then raise exception 'Account non collegato a un socio' using errcode = '42501'; end if;
  select * into ls from public.libro_soci where member_id = m.id and data_uscita is null order by data_ammissione desc nulls last limit 1;
  return jsonb_build_object(
    'nome', m.nome, 'cognome', coalesce(m.cognome, ''),
    'numero', coalesce(nullif(ls.numero_tessera, ''), nullif(m.tessera, ''), ''),
    'anno', extract(year from (now() at time zone 'Europe/Rome'))::int,
    'stato', case when m.active is true and public.socio_in_regola(m.id) then 'valida' else 'non_in_regola' end,
    'foto', m.photo_url);
end $function$;
CREATE OR REPLACE FUNCTION public.next_tessera()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce((
    select s.n::text
    from generate_series(1, 100000) s(n)
    where not exists (
      select 1 from public.members m
       where m.tessera is not null
         and btrim(m.tessera) ~ '^[0-9]+$'
         and btrim(m.tessera)::int = s.n
    )
    and not exists (
      select 1 from public.libro_soci l
       where l.numero_tessera is not null
         and btrim(l.numero_tessera) ~ '^[0-9]+$'
         and btrim(l.numero_tessera)::int = s.n
    )
    limit 1
  ), '1');
$function$;
CREATE OR REPLACE FUNCTION public.norm_code(c text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select upper(regexp_replace(coalesce(c, ''), '[^A-Za-z0-9]', '', 'g')) $function$;
CREATE OR REPLACE FUNCTION public.pg_valid_game_ids(a text[])
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select a is not null and coalesce(array_length(a,1),0)<=50 and array_position(a,null) is null
     and not exists(select 1 from unnest(a) x where x !~ '^[A-Za-z0-9_-]{1,40}$')
     and coalesce(array_length(a,1),0)=(select count(distinct x) from unnest(a) x)
$function$;
CREATE OR REPLACE FUNCTION public.photo_in_use(p_name text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists(select 1 from public.members m where m.photo_url = p_name and m.active is true)
$function$;
CREATE OR REPLACE FUNCTION public.photo_path_norm(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select case
    when p is null or char_length(p) > 300 then null
    when p ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/avatar(-[a-z0-9]{6,20})?\.(webp|jpg|jpeg|png)$' then p
    when p ~ '^https://[a-z0-9]{20}\.supabase\.co/storage/v1/object/(public|sign|authenticated)/profile-photos/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/avatar(-[a-z0-9]{6,20})?\.(webp|jpg|jpeg|png)(\?[^#]*)?$'
      then regexp_replace(p, '^https://[a-z0-9]{20}\.supabase\.co/storage/v1/object/(public|sign|authenticated)/profile-photos/([^?]+)(\?.*)?$', '\2')
    else null end
$function$;
CREATE OR REPLACE FUNCTION public.photo_path_valid(p text, uid uuid)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select p is not null and uid is not null and char_length(p) <= 120
     and p ~ ('^' || uid::text || '/avatar(-[a-z0-9]{6,20})?\.(webp|jpg|jpeg|png)$')
$function$;
CREATE OR REPLACE FUNCTION public.photo_url_valid(p_url text, p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select
    p_url is not null
    and p_uid is not null
    and char_length(p_url) between 80 and 300
    and p_url ~ '^https://[a-z0-9]{20}\.supabase\.co/storage/v1/object/public/profile-photos/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/avatar\.(webp|jpg|jpeg|png)$'
    and split_part(substr(p_url, 9), '.', 1) = split_part(split_part(coalesce(auth.jwt() ->> 'iss', ''), '//', 2), '.', 1)
    and p_url like '%/profile-photos/' || p_uid::text || '/avatar.%';
$function$;
CREATE OR REPLACE FUNCTION public.plays_explained_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if tg_op = 'UPDATE' and new.explained_member_id is not distinct from old.explained_member_id then
    return new;
  end if;
  if (tg_op = 'INSERT' and new.explained_member_id is not null)
     or (tg_op = 'UPDATE' and new.explained_member_id is distinct from old.explained_member_id) then
    if not public.is_staff() then
      if tg_op = 'INSERT' then new.explained_member_id := null;
      else raise exception 'Solo lo staff può indicare chi ha spiegato il gioco' using errcode='42501';
      end if;
    end if;
  end if;
  if new.explained_member_id is not null
     and not exists (select 1 from public.members m where m.id = new.explained_member_id) then
    raise exception 'Socio non trovato';
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.plays_gdr_ok(v jsonb)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select v is null or (
    jsonb_typeof(v)='object'
    and char_length(coalesce(v->>'sistema','')) <= 100
    and coalesce(v->>'sistema','') !~ '[<>]'
    and char_length(coalesce(v->>'avventura','')) <= 120
    and coalesce(v->>'avventura','') !~ '[<>]'
    and (coalesce(v->>'sessione','') = '' or (v->>'sessione') in ('one-shot','campagna'))
    and (v->>'sessione_n' is null or (jsonb_typeof(v->'sessione_n')='number' and (v->>'sessione_n')::int between 1 and 999)
         or (v->>'sessione_n') ~ '^[0-9]{1,3}$')
    and (coalesce(v->>'esito','') = '' or (v->>'esito') in ('conclusa','in_corso'))
    and char_length(coalesce(v->>'esito_nota','')) <= 200
    and coalesce(v->>'esito_nota','') !~ '[<>]'
    and char_length(coalesce(v->>'master_name','')) <= 60
    and coalesce(v->>'master_name','') !~ '[<>]'
  );
$function$;
CREATE OR REPLACE FUNCTION public.plays_players_ok(p jsonb)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select public.plays_scores_ok(p) and coalesce(bool_and(
    char_length(coalesce(x->>'character','')) <= 40
    and coalesce(x->>'character','') !~ '[<>]'
  ), true)
  from jsonb_array_elements(case when jsonb_typeof(p)='array' then p else '[]'::jsonb end) x;
$function$;
CREATE OR REPLACE FUNCTION public.plays_scores_ok(p jsonb)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select coalesce(bool_and(x->>'score' is null or x->>'score'='' or (x->>'score' ~ '^-?[0-9]+([.,][0-9]+)?$' and abs(replace(x->>'score',',','.')::numeric)<=99999)),true)
  from jsonb_array_elements(case when jsonb_typeof(p)='array' then p else '[]'::jsonb end) x $function$;
CREATE OR REPLACE FUNCTION public.plays_scoring_check()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  if new.scoring is null then
    new.scoring := 'points';
  end if;
  if new.scoring not in ('points', 'winloss') then
    raise exception 'Esito non valido.';
  end if;
  if new.scoring = 'winloss' then
    if coalesce(new.coop, false) then
      raise exception 'La modalita cooperativa non usa la sola vittoria o sconfitta.';
    end if;
    if exists (
      select 1
        from jsonb_array_elements(
          case when jsonb_typeof(new.players) = 'array' then new.players else '[]'::jsonb end
        ) x
       where x->>'score' is not null and x->>'score' <> ''
    ) then
      raise exception 'Nelle partite senza punteggio i punti devono restare vuoti.';
    end if;
  end if;
  return new;
end;
$function$;
CREATE OR REPLACE FUNCTION public.plays_sfida_check()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare s sfide; ok boolean;
begin
  if new.sfida_id is null then return new; end if;
  if tg_op='UPDATE' and new.sfida_id is distinct from old.sfida_id and not public.is_staff() then new.sfida_id:=null; return new; end if;
  select * into s from sfide where id=new.sfida_id;
  ok := found
    and new.game_id = any(s.proposti)
    and not coalesce(new.coop,false)
    and s.member_ids <@ array(select x->>'memberId' from jsonb_array_elements(coalesce(new.players,'[]'::jsonb)) x where x->>'memberId' is not null)
    and new.date between (s.created_at at time zone 'Europe/Rome')::date and (s.created_at at time zone 'Europe/Rome')::date+7
    and (tg_op='UPDATE' or s.created_by=auth.uid() or public.is_staff())
    and (public.is_staff() or exists(select 1 from members m where m.user_id=auth.uid() and m.id=any(s.member_ids)))
    and not exists(select 1 from plays p where p.sfida_id=new.sfida_id and p.id<>new.id);
  if not ok then new.sfida_id:=null; end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.plays_teams_check()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
declare
  n int;
  bad boolean;
begin
  if new.teams is null then
    if exists (
      select 1
        from jsonb_array_elements(
          case when jsonb_typeof(new.players) = 'array' then new.players else '[]'::jsonb end
        ) x
       where x->>'teamId' is not null and x->>'teamId' <> ''
    ) then
      raise exception 'Una partita individuale non puo avere giocatori assegnati a una squadra.';
    end if;
    return new;
  end if;

  if jsonb_typeof(new.teams) <> 'array' then
    raise exception 'Elenco squadre non valido.';
  end if;

  n := jsonb_array_length(new.teams);
  if n < 2 or n > 8 then
    raise exception 'Servono da 2 a 8 squadre.';
  end if;

  if coalesce(new.coop, false) or coalesce(new.play_kind, 'board') = 'gdr' then
    raise exception 'La modalita cooperativa e le sessioni GDR non usano le squadre.';
  end if;

  if exists (
    select 1 from jsonb_array_elements(new.teams) t
     where t->>'id' is null or t->>'id' !~ '^[a-z0-9]{1,16}$'
        or t->>'name' is null
        or char_length(btrim(t->>'name')) < 1
        or char_length(btrim(t->>'name')) > 30
        or (t->>'name') ~ '[<>]'
  ) then
    raise exception 'Nome o codice squadra non valido.';
  end if;

  if exists (
    select 1 from (
      select t->>'id' as id, count(*) as c
        from jsonb_array_elements(new.teams) t
       group by 1
    ) s where s.c > 1
  ) then
    raise exception 'Codice squadra duplicato.';
  end if;

  if new.scoring = 'winloss' and exists (
    select 1 from jsonb_array_elements(new.teams) t
     where t->>'score' is not null and t->>'score' <> ''
  ) then
    raise exception 'Nelle partite senza punteggio i punti delle squadre devono restare vuoti.';
  end if;

  if exists (
    select 1 from jsonb_array_elements(new.teams) t
     where t->>'score' is not null and t->>'score' <> ''
       and not (t->>'score' ~ '^-?[0-9]+([.,][0-9]+)?$' and abs(replace(t->>'score', ',', '.')::numeric) <= 99999)
  ) then
    raise exception 'Punteggio di squadra non valido.';
  end if;

  if exists (
    select 1
      from jsonb_array_elements(
        case when jsonb_typeof(new.players) = 'array' then new.players else '[]'::jsonb end
      ) x
     where x->>'teamId' is null or x->>'teamId' = ''
        or not exists (
          select 1 from jsonb_array_elements(new.teams) t
           where t->>'id' = x->>'teamId'
        )
  ) then
    raise exception 'Ogni giocatore deve appartenere a una squadra.';
  end if;

  if exists (
    select 1 from jsonb_array_elements(new.teams) t
     where not exists (
       select 1
         from jsonb_array_elements(
           case when jsonb_typeof(new.players) = 'array' then new.players else '[]'::jsonb end
         ) x
        where x->>'teamId' = t->>'id'
     )
  ) then
    raise exception 'Ogni squadra deve avere almeno un giocatore.';
  end if;

  return new;
end;
$function$;
CREATE OR REPLACE FUNCTION public.poll_aggiungi_opzione(p_id uuid, p jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  me text := public.cp_me();
  r public.polls;
  lab text;
  i uuid;
  n int;
begin
  perform public.require_privacy_ok();
  if me is null then raise exception 'Solo i soci possono aggiungere un''opzione'; end if;
  perform public.poll_chiudi_scaduti();
  select * into r from public.polls where id=p_id for update;
  if r.id is null or r.status <> 'aperto' then raise exception 'Questo sondaggio non accetta nuove opzioni'; end if;
  if not r.allow_add and not public.is_staff() then raise exception 'In questo sondaggio solo lo staff può aggiungere opzioni'; end if;
  select count(*) into n from public.poll_options where poll_id=p_id;
  if n >= 24 then raise exception 'Al massimo 24 opzioni'; end if;
  lab := public.poll_clean(p->>'label', 80);
  if lab is null then raise exception 'Scrivi il testo dell''opzione'; end if;
  insert into public.poll_options(poll_id, label, sort, game_id, bgg_id, thumb, added_by)
  values (
    p_id, lab, n+1,
    nullif(left(coalesce(p->>'game_id',''), 40), ''),
    case when (p->>'bgg_id') ~ '^\d{1,8}$' then (p->>'bgg_id')::int end,
    case when coalesce(p->>'thumb','') ~ '^https://cf\.geekdo-images\.com/[A-Za-z0-9_./%=:()-]+$' then left(p->>'thumb',400) end,
    me
  ) returning id into i;
  return i;
end $function$;
CREATE OR REPLACE FUNCTION public.poll_azione(p_id uuid, p_azione text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r public.polls;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo lo staff può gestire i sondaggi'; end if;
  select * into r from public.polls where id=p_id for update;
  if r.id is null then raise exception 'Sondaggio non trovato'; end if;
  if p_azione='apri' then
    if r.status not in ('bozza','chiuso') then raise exception 'Questo sondaggio non si può aprire'; end if;
    if r.typ <> 'voto' and (select count(*) from public.poll_options where poll_id=p_id) < 2 then
      raise exception 'Aggiungi almeno due opzioni prima di pubblicare'; end if;
    if r.closes_at is not null and r.closes_at <= now() then raise exception 'La scadenza deve essere nel futuro'; end if;
    update public.polls set status='aperto', published_at=coalesce(published_at, now()), closed_at=null, updated_at=now() where id=p_id;
    if r.notify_on then perform public.poll_notify(p_id, 'uscita'); end if;
  elsif p_azione='chiudi' then
    if r.status <> 'aperto' then raise exception 'Solo un sondaggio aperto si può chiudere'; end if;
    update public.polls set status='chiuso', closed_at=now(), updated_at=now() where id=p_id;
  elsif p_azione='archivia' then
    if r.status not in ('chiuso','aperto') then raise exception 'Si possono archiviare solo i sondaggi aperti o chiusi'; end if;
    update public.polls set status='archiviato', closed_at=coalesce(closed_at, now()), updated_at=now() where id=p_id;
  elsif p_azione='elimina' then
    delete from public.polls where id=p_id;
  else raise exception 'Azione non valida';
  end if;
end $function$;
CREATE OR REPLACE FUNCTION public.poll_can_see(p polls, p_me text, p_staff boolean, p_voted boolean)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select p_staff
      or p.results_vis = 'subito'
      or (p.results_vis = 'dopo_voto' and (p_voted or p.status in ('chiuso','archiviato')))
      or (p.results_vis = 'chiusura' and p.status in ('chiuso','archiviato'));
$function$;
CREATE OR REPLACE FUNCTION public.poll_chiudi_scaduti()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare n int;
begin
  update public.polls
     set status='chiuso', closed_at=coalesce(closed_at, now()), updated_at=now()
   where status='aperto' and closes_at is not null and closes_at <= now();
  get diagnostics n = row_count;
  return n;
end $function$;
CREATE OR REPLACE FUNCTION public.poll_choices_ok(p_typ text, p_max integer, p_opts uuid[], p_choices jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
declare ids uuid[]; e uuid; k text; v text; n int; seen uuid[] := '{}';
begin
  if p_choices is null or jsonb_typeof(p_choices) <> 'object' then return false; end if;
  if p_typ = 'singola' or p_typ = 'gioco' then
    if jsonb_typeof(p_choices->'id') is null then return false; end if;
    begin e := (p_choices->>'id')::uuid; exception when others then return false; end;
    return e = any(p_opts) and (p_choices - 'id') = '{}'::jsonb;
  elsif p_typ = 'multipla' then
    if jsonb_typeof(p_choices->'ids') <> 'array' then return false; end if;
    n := jsonb_array_length(p_choices->'ids');
    if n < 1 or n > greatest(1, coalesce(p_max, 2)) then return false; end if;
    for e in select (x#>>'{}')::uuid from jsonb_array_elements(p_choices->'ids') x
    loop
      if e is null or not (e = any(p_opts)) or e = any(seen) then return false; end if;
      seen := seen || e;
    end loop;
    return (p_choices - 'ids') = '{}'::jsonb;
  elsif p_typ = 'date' then
    if jsonb_typeof(p_choices->'map') <> 'object' then return false; end if;
    if (select count(*) from jsonb_object_keys(p_choices->'map')) <> coalesce(array_length(p_opts,1),0) then return false; end if;
    for k, v in select key, value#>>'{}' from jsonb_each(p_choices->'map')
    loop
      begin e := k::uuid; exception when others then return false; end;
      if not (e = any(p_opts)) then return false; end if;
      if v not in ('si','forse','no') then return false; end if;
    end loop;
    return (p_choices - 'map') = '{}'::jsonb;
  elsif p_typ = 'voto' then
    n := case when jsonb_typeof(p_choices->'n')='number' then (p_choices->>'n')::int end;
    if n is null or n < 1 or n > 5 then return false; end if;
    if p_choices ? 'commento' then
      if jsonb_typeof(p_choices->'commento') <> 'string' then return false; end if;
      if char_length(p_choices->>'commento') > 200 then return false; end if;
    end if;
    return (p_choices - 'n' - 'commento') = '{}'::jsonb;
  elsif p_typ = 'classifica' then
    if jsonb_typeof(p_choices->'ord') <> 'array' then return false; end if;
    n := jsonb_array_length(p_choices->'ord');
    if n <> coalesce(array_length(p_opts,1),0) or n < 2 then return false; end if;
    for e in select (x#>>'{}')::uuid from jsonb_array_elements(p_choices->'ord') x
    loop
      if e is null or not (e = any(p_opts)) or e = any(seen) then return false; end if;
      seen := seen || e;
    end loop;
    return (p_choices - 'ord') = '{}'::jsonb;
  end if;
  return false;
end $function$;
CREATE OR REPLACE FUNCTION public.poll_clean(t text, n integer)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select nullif(left(btrim(regexp_replace(coalesce(t,''),'[\u0000-\u001f<>]','','g')), n), '');
$function$;
CREATE OR REPLACE FUNCTION public.poll_collega_desideri(p_id uuid, p_option uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  me text := public.cp_me();
  r public.polls;
  o public.poll_options;
  i uuid;
  payload jsonb;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo lo staff può collegare il risultato alla lista desideri'; end if;
  if me is null then raise exception 'Account non collegato a una scheda socio'; end if;
  select * into r from public.polls where id=p_id;
  if r.id is null or r.typ <> 'gioco' or r.status not in ('chiuso','archiviato') then
    raise exception 'Si può collegare solo un sondaggio «Scegli il gioco» già chiuso'; end if;
  select * into o from public.poll_options where id=p_option and poll_id=p_id;
  if o.id is null then raise exception 'Opzione non trovata'; end if;
  if o.bgg_id is null then raise exception 'Per proporlo nella lista desideri serve un gioco con identificativo BoardGameGeek'; end if;
  payload := jsonb_build_object(
    'bgg_id', o.bgg_id,
    'nome', o.label,
    'thumb', o.thumb,
    'perche', 'Primo o scelto dal sondaggio «' || r.title || '»'
  );
  -- des_proponi solleva eccezioni già chiare (già in collezione / già in lista)
  i := public.des_proponi(payload);
  return i;
end $function$;
CREATE OR REPLACE FUNCTION public.poll_lista()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  me text := public.cp_me();
  st boolean := public.is_staff();
  has_act boolean := false;
  rows jsonb := '[]'::jsonb;
  r public.polls;
  voted boolean;
  see boolean;
  opts jsonb;
  totals jsonb;
  names jsonb;
  n_ok int;
  n_all int;
begin
  if me is null and not st then raise exception 'Solo i soci possono vedere i sondaggi'; end if;
  perform public.poll_tick();
  has_act := exists(
    select 1 from public.polls p
     where p.status='aperto' and (p.closes_at is null or p.closes_at > now())
  );
  select count(*)::int into n_all from public.members m where m.active;
  for r in
    select * from public.polls p
     where (st)
        or (p.status='aperto' and (p.closes_at is null or p.closes_at > now()))
        or (p.status='chiuso' and has_act)
     order by (p.status='aperto' and p.pinned) desc, p.published_at desc nulls last, p.created_at desc
  loop
    voted := me is not null and exists(select 1 from public.poll_participants t where t.poll_id=r.id and t.member_id=me);
    see := public.poll_can_see(r, me, st, voted);
    select coalesce(jsonb_agg(jsonb_build_object(
      'id',o.id,'label',o.label,'sort',o.sort,'game_id',o.game_id,'bgg_id',o.bgg_id,'thumb',o.thumb
    ) order by o.sort, o.created_at), '[]') into opts
    from public.poll_options o where o.poll_id=r.id;
    totals := null; names := null;
    if see then
      if r.typ in ('singola','gioco') then
        select coalesce(jsonb_object_agg(x.k, x.c), '{}') into totals from (
          select b.choices->>'id' k, count(*)::int c from public.poll_ballots b
           where b.poll_id=r.id group by 1) x;
        if not r.anonymous then
          select coalesce(jsonb_object_agg(x.k, x.ids), '{}') into names from (
            select b.choices->>'id' k, jsonb_agg(b.member_id order by b.member_id) ids
              from public.poll_ballots b where b.poll_id=r.id and b.member_id is not null group by 1) x;
        end if;
      elsif r.typ='multipla' then
        select coalesce(jsonb_object_agg(x.k, x.c), '{}') into totals from (
          select e#>>'{}' k, count(*)::int c from public.poll_ballots b,
            jsonb_array_elements(b.choices->'ids') e where b.poll_id=r.id group by 1) x;
      elsif r.typ='date' then
        select coalesce(jsonb_object_agg(x.k, jsonb_build_object('si',x.si,'forse',x.forse,'no',x.no)), '{}') into totals from (
          select key k,
            count(*) filter (where value#>>'{}'='si')::int si,
            count(*) filter (where value#>>'{}'='forse')::int forse,
            count(*) filter (where value#>>'{}'='no')::int no
          from public.poll_ballots b, jsonb_each(b.choices->'map')
          where b.poll_id=r.id group by 1) x;
      elsif r.typ='voto' then
        select jsonb_build_object(
          'media', (select round(avg((choices->>'n')::numeric),1) from public.poll_ballots where poll_id=r.id),
          'n', (select count(*)::int from public.poll_ballots where poll_id=r.id),
          'dist', coalesce((select jsonb_object_agg(v,c) from (
            select choices->>'n' v, count(*)::int c from public.poll_ballots where poll_id=r.id group by 1) s), '{}')
        ) into totals;
      elsif r.typ='classifica' then
        select coalesce(jsonb_object_agg(x.k, x.pts), '{}') into totals from (
          select e.val#>>'{}' k, sum(n - ord)::int pts
            from public.poll_ballots b,
              jsonb_array_elements(b.choices->'ord') with ordinality as e(val, ord),
              lateral (select jsonb_array_length(b.choices->'ord') n) z
           where b.poll_id=r.id group by 1) x;
      end if;
    end if;
    select count(*)::int into n_ok from public.poll_participants t where t.poll_id=r.id;
    rows := rows || jsonb_build_array(jsonb_build_object(
      'id', r.id, 'title', r.title, 'help', r.help, 'typ', r.typ, 'status', r.status,
      'closes_at', r.closes_at, 'results_vis', r.results_vis, 'anonymous', r.anonymous,
      'allow_add', r.allow_add, 'pinned', r.pinned, 'xp', r.xp,
      'badge_icon', r.badge_icon, 'badge_name', r.badge_name, 'max_choices', r.max_choices,
      'created_at', r.created_at, 'published_at', r.published_at, 'closed_at', r.closed_at,
      'options', opts, 'voted', voted, 'can_see', see,
      'totals', case when see then totals else null end,
      'names', case when see and not r.anonymous then names else null end,
      'n_voted', n_ok, 'n_members', n_all
    ));
  end loop;
  return jsonb_build_object(
    'me', me, 'staff', st, 'admin', public.is_admin(),
    'has_active', has_act,
    'notices', coalesce((select jsonb_agg(jsonb_build_object(
        'id', n.id, 'poll_id', n.poll_id, 'kind', n.kind, 'title', p.title, 'created_at', n.created_at
      ) order by n.created_at desc)
      from public.poll_notices n join public.polls p on p.id=n.poll_id
      where me is not null and n.member_id=me and n.read_at is null), '[]'),
    'badges', coalesce((select jsonb_agg(jsonb_build_object('icon', g.icon, 'name', g.name, 'poll_id', g.poll_id))
      from public.poll_badge_grant g where me is not null and g.member_id=me), '[]'),
    'polls', rows
  );
end $function$;
CREATE OR REPLACE FUNCTION public.poll_me()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select public.cp_me();
$function$;
CREATE OR REPLACE FUNCTION public.poll_notifiche_lette(p_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare me text := public.cp_me();
begin
  perform public.require_privacy_ok();
  if me is null then return; end if;
  update public.poll_notices set read_at=now()
   where member_id=me and read_at is null
     and (p_id is null or poll_id=p_id);
end $function$;
CREATE OR REPLACE FUNCTION public.poll_notify(p_id uuid, p_kind text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.poll_notices(poll_id, member_id, kind)
  select p_id, m.id, p_kind
    from public.members m
   where m.active and m.user_id is not null
     and (p_kind <> 'promemoria' or not exists (
        select 1 from public.poll_participants t where t.poll_id=p_id and t.member_id=m.id))
  on conflict (poll_id, member_id, kind) do nothing;
end $function$;
CREATE OR REPLACE FUNCTION public.poll_salva(p jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  me text := public.cp_me();
  i uuid;
  t text; h text; typ text; vis text;
  opts jsonb; o jsonb; oid uuid;
  sort int := 0;
  st0 text;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo lo staff può creare o modificare un sondaggio'; end if;
  if me is null then raise exception 'Account non collegato a una scheda socio'; end if;
  if p is null or jsonb_typeof(p) <> 'object' or octet_length(p::text) > 20000 then raise exception 'Dati non validi'; end if;
  t := public.poll_clean(p->>'title', 80);
  if t is null then raise exception 'Scrivi un titolo (massimo 80 caratteri)'; end if;
  h := public.poll_clean(p->>'help', 280);
  typ := p->>'typ';
  if typ is null or typ not in ('singola','multipla','date','gioco','voto','classifica') then
    raise exception 'Tipo di sondaggio non valido'; end if;
  vis := coalesce(nullif(p->>'results_vis',''), 'dopo_voto');
  if vis not in ('subito','dopo_voto','chiusura') then raise exception 'Visibilità dei risultati non valida'; end if;
  if p ? 'id' and nullif(p->>'id','') is not null then
    begin i := (p->>'id')::uuid; exception when others then raise exception 'Sondaggio non valido'; end;
    select status into st0 from public.polls where id=i for update;
    if st0 is null then raise exception 'Sondaggio non trovato'; end if;
    if st0 in ('chiuso','archiviato') then raise exception 'Non si può modificare un sondaggio chiuso o archiviato'; end if;
    update public.polls set
      title=t, help=h, typ=typ, results_vis=vis,
      anonymous=coalesce((p->>'anonymous')::boolean, false),
      allow_add=coalesce((p->>'allow_add')::boolean, false),
      pinned=coalesce((p->>'pinned')::boolean, false),
      notify_on=coalesce((p->>'notify_on')::boolean, true),
      remind_hours=case when (p->>'remind_hours') ~ '^\d{1,3}$' and (p->>'remind_hours')::int between 0 and 168 then (p->>'remind_hours')::int else 24 end,
      xp=case when (p->>'xp') ~ '^\d{1,2}$' and (p->>'xp')::int between 0 and 50 then (p->>'xp')::int else 0 end,
      badge_icon=public.poll_clean(p->>'badge_icon', 16),
      badge_name=public.poll_clean(p->>'badge_name', 40),
      max_choices=case when typ='multipla' and (p->>'max_choices') ~ '^\d$' and (p->>'max_choices')::int between 1 and 8 then (p->>'max_choices')::int else 2 end,
      closes_at=case when nullif(p->>'closes_at','') is null then null else (p->>'closes_at')::timestamptz end,
      updated_at=now()
    where id=i;
    if typ <> 'voto' then
      delete from public.poll_options where poll_id=i
        and not exists (select 1 from public.poll_participants t where t.poll_id=i);
      if not exists(select 1 from public.poll_participants t where t.poll_id=i) then
        delete from public.poll_options where poll_id=i;
      end if;
    end if;
  else
    insert into public.polls(title, help, typ, status, results_vis, anonymous, allow_add, pinned, notify_on,
      remind_hours, xp, badge_icon, badge_name, max_choices, closes_at, created_by)
    values (t, h, typ, 'bozza', vis,
      coalesce((p->>'anonymous')::boolean, false),
      coalesce((p->>'allow_add')::boolean, false),
      coalesce((p->>'pinned')::boolean, false),
      coalesce((p->>'notify_on')::boolean, true),
      case when (p->>'remind_hours') ~ '^\d{1,3}$' and (p->>'remind_hours')::int between 0 and 168 then (p->>'remind_hours')::int else 24 end,
      case when (p->>'xp') ~ '^\d{1,2}$' and (p->>'xp')::int between 0 and 50 then (p->>'xp')::int else 0 end,
      public.poll_clean(p->>'badge_icon', 16),
      public.poll_clean(p->>'badge_name', 40),
      case when typ='multipla' and (p->>'max_choices') ~ '^\d$' and (p->>'max_choices')::int between 1 and 8 then (p->>'max_choices')::int else 2 end,
      case when nullif(p->>'closes_at','') is null then null else (p->>'closes_at')::timestamptz end,
      me)
    returning id into i;
  end if;
  if typ <> 'voto' then
    if exists(select 1 from public.poll_participants t where t.poll_id=i) then
      null; -- non si sostituiscono le opzioni dopo i primi voti
    else
      opts := case when jsonb_typeof(p->'options')='array' then p->'options' else '[]' end;
      if jsonb_array_length(opts) > 24 then raise exception 'Al massimo 24 opzioni'; end if;
      if typ <> 'voto' and jsonb_array_length(opts) < 2 then raise exception 'Aggiungi almeno due opzioni'; end if;
      sort := 0;
      for o in select value from jsonb_array_elements(opts)
      loop
        sort := sort + 1;
        insert into public.poll_options(poll_id, label, sort, game_id, bgg_id, thumb, added_by)
        values (
          i,
          public.poll_clean(o->>'label', 80),
          sort,
          nullif(left(coalesce(o->>'game_id',''), 40), ''),
          case when (o->>'bgg_id') ~ '^\d{1,8}$' then (o->>'bgg_id')::int end,
          case when coalesce(o->>'thumb','') ~ '^https://cf\.geekdo-images\.com/[A-Za-z0-9_./%=:()-]+$' then left(o->>'thumb',400) end,
          me
        );
        if public.poll_clean(o->>'label', 80) is null then raise exception 'Ogni opzione deve avere un testo'; end if;
      end loop;
    end if;
  end if;
  if typ in ('singola','multipla','date','gioco','classifica') and not exists(select 1 from public.poll_options where poll_id=i) then
    raise exception 'Aggiungi almeno due opzioni';
  end if;
  return i;
end $function$;
CREATE OR REPLACE FUNCTION public.poll_tick()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r record;
begin
  perform public.poll_chiudi_scaduti();
  for r in
    select id, remind_hours, closes_at from public.polls
     where status='aperto' and remind_hours > 0 and closes_at is not null
       and now() >= closes_at - make_interval(hours => remind_hours)
  loop
    perform public.poll_notify(r.id, 'promemoria');
  end loop;
end $function$;
CREATE OR REPLACE FUNCTION public.poll_vota(p_id uuid, p_choices jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  me text := public.cp_me();
  r public.polls;
  opts uuid[];
  already boolean := false;
  ch jsonb;
begin
  perform public.require_privacy_ok();
  if me is null then raise exception 'Solo i soci possono votare'; end if;
  if p_choices is null or jsonb_typeof(p_choices) <> 'object' or octet_length(p_choices::text) > 4000 then
    raise exception 'Voto non valido'; end if;
  perform public.poll_chiudi_scaduti();
  select * into r from public.polls where id=p_id for update;
  if r.id is null or r.status <> 'aperto' or (r.closes_at is not null and r.closes_at <= now()) then
    raise exception 'Questo sondaggio non è aperto'; end if;
  select coalesce(array_agg(id), '{}') into opts from public.poll_options where poll_id=p_id;
  -- pulizia commento voto
  if r.typ='voto' and p_choices ? 'commento' then
    p_choices := jsonb_set(p_choices, '{commento}', to_jsonb(left(regexp_replace(coalesce(p_choices->>'commento',''),'[\u0000-\u001f<>]','','g'), 200)));
    if btrim(p_choices->>'commento') = '' then p_choices := p_choices - 'commento'; end if;
  end if;
  if not public.poll_choices_ok(r.typ, r.max_choices, opts, p_choices) then
    raise exception 'Il voto non rispetta le regole di questo sondaggio'; end if;
  already := exists(select 1 from public.poll_participants t where t.poll_id=p_id and t.member_id=me);
  if already and r.anonymous then
    raise exception 'Nei sondaggi anonimi il voto non si può cambiare'; end if;
  if already and not r.anonymous then
    delete from public.poll_ballots where poll_id=p_id and member_id=me;
    insert into public.poll_ballots(poll_id, member_id, choices, created_at)
    values (p_id, me, p_choices, now());
    update public.poll_participants set voted_at=now() where poll_id=p_id and member_id=me;
  else
    insert into public.poll_participants(poll_id, member_id) values (p_id, me)
      on conflict do nothing;
    if r.anonymous then
      insert into public.poll_ballots(poll_id, member_id, choices, created_at)
      values (p_id, null, p_choices, date_trunc('day', now()));
    else
      insert into public.poll_ballots(poll_id, member_id, choices, created_at)
      values (p_id, me, p_choices, now());
    end if;
    if r.xp > 0 then
      insert into public.poll_xp_grant(poll_id, member_id, xp) values (p_id, me, r.xp)
        on conflict do nothing;
    end if;
    if r.badge_icon is not null and r.badge_name is not null then
      insert into public.poll_badge_grant(poll_id, member_id, icon, name)
      values (p_id, me, r.badge_icon, r.badge_name)
        on conflict do nothing;
    end if;
  end if;
  -- marca lette le notifiche di questo sondaggio
  update public.poll_notices set read_at=coalesce(read_at, now())
   where poll_id=p_id and member_id=me;
  return jsonb_build_object('ok', true, 'xp', case when already then 0 else r.xp end,
    'badge', case when already then null else r.badge_name end);
end $function$;
CREATE OR REPLACE FUNCTION public.privacy_accept()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare ver text;
        acc timestamptz;
        uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Accesso richiesto' using errcode = '42501';
  end if;
  ver := public.privacy_current_version();
  if ver is null then
    raise exception 'Nessuna informativa in vigore';
  end if;
  select c.accepted_at into acc
    from public.privacy_consents c
   where c.user_id = uid and c.version = ver;
  if acc is not null then
    return jsonb_build_object('ok', true, 'version', ver, 'accepted_at', acc);
  end if;
  insert into public.privacy_consents(user_id, version, accepted_at)
  values (uid, ver, now())
  on conflict (user_id, version) do nothing;
  select c.accepted_at into acc
    from public.privacy_consents c
   where c.user_id = uid and c.version = ver;
  return jsonb_build_object('ok', true, 'version', ver, 'accepted_at', acc);
end;
$function$;
CREATE OR REPLACE FUNCTION public.privacy_current_version()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select nullif(btrim(value->>'version'), '')
    from public.app_settings
   where key = 'privacy'
   limit 1;
$function$;
CREATE OR REPLACE FUNCTION public.privacy_is_ok()
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare ver text;
begin
  if auth.uid() is null then
    return false;
  end if;
  ver := public.privacy_current_version();
  if ver is null then
    return true; -- nessuna informativa in vigore
  end if;
  return exists (
    select 1 from public.privacy_consents c
     where c.user_id = auth.uid() and c.version = ver
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.privacy_settings_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if tg_op = 'DELETE' then
    if old.key = 'privacy' then
      raise exception 'L''informativa privacy non si elimina da qui' using errcode = '42501';
    end if;
    return old;
  end if;
  if new.key = 'privacy' then
    if current_setting('pergioco.privacy_write', true) is distinct from 'on' then
      raise exception 'L''informativa si modifica solo da Configurazione' using errcode = '42501';
    end if;
    if not public.privacy_valid(new.value) then
      raise exception 'Informativa privacy non valida';
    end if;
  end if;
  return new;
end;
$function$;
CREATE OR REPLACE FUNCTION public.privacy_status()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare ver text;
        acc timestamptz;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'autenticato', false, 'in_vigore', false, 'version', null, 'accepted_at', null);
  end if;
  ver := public.privacy_current_version();
  if ver is null then
    return jsonb_build_object('ok', true, 'autenticato', true, 'in_vigore', false, 'version', null, 'accepted_at', null);
  end if;
  select c.accepted_at into acc
    from public.privacy_consents c
   where c.user_id = auth.uid() and c.version = ver;
  return jsonb_build_object(
    'ok', acc is not null,
    'autenticato', true,
    'in_vigore', true,
    'version', ver,
    'accepted_at', acc
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.privacy_testo()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v jsonb;
begin
  select value into v from public.app_settings where key = 'privacy' limit 1;
  if v is null then
    return jsonb_build_object('in_vigore', false, 'version', null, 'text', '', 'titolare', '');
  end if;
  return jsonb_build_object(
    'in_vigore', true,
    'version', v->>'version',
    'text', v->>'text',
    'titolare', coalesce(v->>'titolare','')
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.privacy_valid(v jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
begin
  if v is null or jsonb_typeof(v) <> 'object' then return false; end if;
  if jsonb_typeof(v->'version') is distinct from 'string' then return false; end if;
  if jsonb_typeof(v->'text') is distinct from 'string' then return false; end if;
  if not (v->>'version') ~ '^[A-Za-z0-9._-]{1,20}$' then return false; end if;
  if length(v->>'text') < 1 or length(v->>'text') > 20000 then return false; end if;
  if v ? 'titolare' and jsonb_typeof(v->'titolare') is distinct from 'string' then return false; end if;
  if length(coalesce(v->>'titolare','')) > 200 then return false; end if;
  return true;
end;
$function$;
CREATE OR REPLACE FUNCTION public.rate_game(p_game text, p_voto integer, p_commento text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mid text;
begin
  perform public.require_privacy_ok();
 select id into mid from members where user_id=auth.uid() and active order by created_at limit 1;
 if mid is null then raise exception 'Il tuo account non è collegato a un socio'; end if;
 if p_voto is null then delete from game_ratings where member_id=mid and game_id=p_game; return; end if;
 if p_voto<1 or p_voto>10 then raise exception 'Il voto va da 1 a 10'; end if;
 if not exists(select 1 from plays where game_id=p_game and players @> jsonb_build_array(jsonb_build_object('memberId',mid))) then
  raise exception 'Puoi votare solo i giochi che hai giocato'; end if;
 insert into game_ratings(member_id,game_id,voto,commento) values(mid,p_game,p_voto,nullif(left(btrim(coalesce(p_commento,'')),200),''))
 on conflict(member_id,game_id) do update set voto=excluded.voto,commento=excluded.commento,updated_at=now();
end $function$;
CREATE OR REPLACE FUNCTION public.rating_moderate(p_member text, p_game text, p_delete boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
 if not public.is_staff() then raise exception 'Solo staff'; end if;
 if p_delete then delete from game_ratings where member_id=p_member and game_id=p_game;
 else update game_ratings set commento=null,updated_at=now() where member_id=p_member and game_id=p_game; end if;
end $function$;
CREATE OR REPLACE FUNCTION public.rc_avatar_ok(p text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select p is null or p in (
    'custode-arco','esploratore-e','re-dei-meeple','inventore','golem-dadi',
    'cartografa','cavaliere','maga','ladra','drago','pirata','alchimista',
    'base-meeple-navy','base-meeple-oro','base-meeple-teal'
  );
$function$;
CREATE OR REPLACE FUNCTION public.rc_base_avatar(p text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select p in ('base-meeple-navy','base-meeple-oro','base-meeple-teal');
$function$;
CREATE OR REPLACE FUNCTION public.rc_colore_ok(p text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select p is null or p in (
    '#14254a','#c4921a','#2a4785','#1e7a43','#8b1e3f','#0e6b8a','#3d2c8a','#a34b12'
  );
$function$;
CREATE OR REPLACE FUNCTION public.rc_icona_ok(p text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select p is null or p in (
    'socio-fondatore-b','pioniere','tester','dado-5','dado-5-past',
    'coppa','d20','pergamena','clessidra','lanterna'
  );
$function$;
CREATE OR REPLACE FUNCTION public.rc_past_president_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if tg_op = 'INSERT' and new.ricompensa_id = 'presidente' then
    insert into public.socio_ricompense(member_id, ricompensa_id, assegnata_da, auto)
    values (new.member_id, 'past-president', new.assegnata_da, true)
    on conflict (member_id, ricompensa_id) do nothing;
  end if;
  return new;
end
$function$;
CREATE OR REPLACE FUNCTION public.rc_solo_admin(p_id text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select p_id in ('presidente','past-president');
$function$;
CREATE OR REPLACE FUNCTION public.record_assoluti()
 RETURNS TABLE(k text, member_id text, v integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select * from (
    select 'presenze'::text, p.member_id, count(*)::int from evento_pren p join eventi e on e.id=p.evento_id
      where p.presente and p.member_id is not null and not e.annullato group by p.member_id
    union all select 'voti', member_id, count(*)::int from desideri_voti group by member_id
    union all select 'spiego', member_id, count(*)::int from desideri_spiego group by member_id
    union all select 'avverati', proposto_da, count(*)::int from desideri where proposto_da is not null
      and (stato='arrivato' or (stato='archiviato' and game_id is not null)) group by proposto_da
    union all select 'coppe', campione, count(*)::int from coppe where campione is not null and stato<>'bozza' group by campione
    union all select 'coppa_vinti', i.vincitore, count(*)::int from coppa_incontri i join coppe c on c.id=i.coppa_id
      where i.vincitore is not null and c.stato<>'bozza' group by i.vincitore
  ) x(k, member_id, v)
  where auth.uid() is not null and x.member_id in (select id from members where active);
$function$;
CREATE OR REPLACE FUNCTION public.require_active_member()
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mid text;
begin
  if public.is_staff() then
    select id into mid from public.members
     where user_id = auth.uid() and user_id is not null
     order by id limit 1;
    return mid;
  end if;
  if public.is_deactivated_user() then
    raise exception 'Account disattivato. Per rinnovare la tessera associativa, contatta lo staff.'
      using errcode='42501';
  end if;
  select id into mid from public.members
   where user_id = auth.uid() and user_id is not null
     and active is true
     and coalesce(sospeso, false) is not true
   order by id limit 1;
  if mid is null then
    if exists (
      select 1 from public.members
      where user_id = auth.uid() and user_id is not null and coalesce(sospeso, false)
    ) then
      raise exception 'Il tuo account è sospeso: puoi consultare l''app, ma in questo periodo non puoi fare questa azione.'
        using errcode='42501';
    end if;
    raise exception 'Account non collegato a un socio' using errcode='42501';
  end if;
  return mid;
end
$function$;
CREATE OR REPLACE FUNCTION public.require_privacy_ok()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is null then
    raise exception 'Accesso richiesto' using errcode = '42501';
  end if;
  if not public.privacy_is_ok() then
    raise exception 'Per continuare devi accettare l''informativa privacy' using errcode = '42501';
  end if;
end;
$function$;
CREATE OR REPLACE FUNCTION public.reset_password_with_code(p_code text, p_email text, p_password text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'auth'
AS $function$
declare mc public.member_codes; uid uuid;
begin
  if length(coalesce(p_password, '')) < 8 then raise exception 'La password deve avere almeno 8 caratteri'; end if;
  select * into mc from public.member_codes where code = public.norm_code(p_code) and used_at is null;
  if not found then raise exception 'Codice non valido o già usato'; end if;
  select u.id into uid from public.members m join auth.users u on u.id = m.user_id
   where m.id = mc.member_id and lower(u.email) = lower(trim(p_email));
  if uid is null then raise exception 'Codice ed email non corrispondono'; end if;
  update auth.users set encrypted_password = crypt(p_password, gen_salt('bf')), updated_at = now() where id = uid;
  update public.member_codes set used_at = now(), used_for = 'nuova password' where member_id = mc.member_id;
end $function$;
CREATE OR REPLACE FUNCTION public.ricompensa_assegna(p_member text, p_ricompensa text, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if p_member is null or p_member !~ '^[A-Za-z0-9_-]{1,64}$' then raise exception 'Socio non valido'; end if;
  if p_ricompensa is null or p_ricompensa !~ '^[a-z0-9-]{2,40}$' then raise exception 'Ricompensa non valida'; end if;
  if public.rc_solo_admin(p_ricompensa) and not public.is_admin() then
    raise exception 'Solo gli admin possono assegnare o revocare questa ricompensa' using errcode='42501';
  end if;
  if not exists (select 1 from public.members where id=p_member) then raise exception 'Socio non trovato'; end if;
  if not exists (select 1 from public.ricompense where id=p_ricompensa) then raise exception 'Ricompensa non trovata'; end if;
  if coalesce(p_on, true) then
    insert into public.socio_ricompense(member_id, ricompensa_id, assegnata_da, auto)
    values (p_member, p_ricompensa, auth.uid(), false)
    on conflict (member_id, ricompensa_id) do nothing;
  else
    delete from public.socio_ricompense where member_id=p_member and ricompensa_id=p_ricompensa;
    delete from public.socio_ricompensa_scelte where member_id=p_member and ricompensa_id=p_ricompensa;
  end if;
end
$function$;
CREATE OR REPLACE FUNCTION public.ricompensa_elimina(p_id text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if p_id is null or p_id !~ '^[a-z0-9-]{2,40}$' then raise exception 'Identificativo non valido'; end if;
  if public.rc_solo_admin(p_id) and not public.is_admin() then
    raise exception 'Solo gli admin possono modificare questa ricompensa' using errcode='42501';
  end if;
  delete from public.ricompense where id=p_id;
  if not found then raise exception 'Ricompensa non trovata'; end if;
end
$function$;
CREATE OR REPLACE FUNCTION public.ricompensa_salva(p jsonb)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_id text;
  v_nome text;
  v_titolo text;
  v_icona text;
  v_colore text;
  v_cornice text;
  v_sfondo text;
  v_avatar text[];
  v_vis boolean;
  v_modo text;
  v_param jsonb;
  v_pri integer;
  v_av text;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if public.rc_solo_admin(lower(btrim(coalesce(p->>'id','')))) and not public.is_admin() then
    raise exception 'Solo gli admin possono modificare questa ricompensa' using errcode='42501';
  end if;
  if p is null or jsonb_typeof(p)<>'object' then
    raise exception 'Dati non validi';
  end if;
  v_id := lower(btrim(coalesce(p->>'id','')));
  if v_id is null or v_id !~ '^[a-z0-9-]{2,40}$' then
    raise exception 'Identificativo non valido';
  end if;
  v_nome := left(btrim(coalesce(p->>'nome','')), 60);
  if char_length(v_nome) not between 2 and 60 then
    raise exception 'Nome non valido';
  end if;
  v_titolo := nullif(left(btrim(coalesce(p->>'titolo','')), 60), '');
  v_icona := nullif(btrim(coalesce(p->>'icona','')), '');
  if not public.rc_icona_ok(v_icona) then raise exception 'Icona non valida'; end if;
  v_colore := nullif(lower(btrim(coalesce(p->>'colore',''))), '');
  if not public.rc_colore_ok(v_colore) then raise exception 'Colore non valido'; end if;
  v_cornice := nullif(btrim(coalesce(p->>'cornice','')), '');
  if v_cornice is not null and v_cornice not in ('oro','navy','doppio','alloro') then
    raise exception 'Cornice non valida';
  end if;
  v_sfondo := nullif(btrim(coalesce(p->>'sfondo','')), '');
  if v_sfondo is not null and v_sfondo not in ('navy-gold','navy','gold','teal','verde','bordeaux','viola') then
    raise exception 'Sfondo non valido';
  end if;
  v_avatar := array[]::text[];
  if p ? 'avatar' and jsonb_typeof(p->'avatar')='array' then
    if jsonb_array_length(p->'avatar')>8 then raise exception 'Troppi avatar'; end if;
    for v_av in select jsonb_array_elements_text(p->'avatar') loop
      v_av := btrim(v_av);
      if not public.rc_avatar_ok(v_av) then raise exception 'Avatar non valido'; end if;
      if not (v_av = any(v_avatar)) then v_avatar := v_avatar || v_av; end if;
    end loop;
  end if;
  v_vis := coalesce((p->>'visibile')::boolean, true);
  v_modo := coalesce(nullif(btrim(p->>'modo'),''), 'manuale');
  if v_modo not in ('manuale','tessera_entro','ruolo') then raise exception 'Modo non valido'; end if;
  v_param := coalesce(p->'modo_param', '{}'::jsonb);
  if jsonb_typeof(v_param)<>'object' then raise exception 'Parametri non validi'; end if;
  if v_modo='tessera_entro' then
    if coalesce(v_param->>'entro','') !~ '^\d{4}-\d{2}-\d{2}$' then
      raise exception 'Data di scadenza non valida';
    end if;
  end if;
  v_pri := coalesce(nullif(p->>'priorita','')::int, 0);
  if v_pri not between 0 and 1000 then raise exception 'Priorità non valida'; end if;

  insert into public.ricompense(id,nome,titolo,icona,colore_nome,cornice,sfondo,avatar_sbloccati,visibile,modo,modo_param,priorita)
  values (v_id,v_nome,v_titolo,v_icona,v_colore,v_cornice,v_sfondo,v_avatar,v_vis,v_modo,v_param,v_pri)
  on conflict (id) do update set
    nome=excluded.nome, titolo=excluded.titolo, icona=excluded.icona,
    colore_nome=excluded.colore_nome, cornice=excluded.cornice, sfondo=excluded.sfondo,
    avatar_sbloccati=excluded.avatar_sbloccati, visibile=excluded.visibile,
    modo=excluded.modo, modo_param=excluded.modo_param, priorita=excluded.priorita;
  return v_id;
end
$function$;
CREATE OR REPLACE FUNCTION public.ricompensa_scegli(p_tipo text, p_ricompensa text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mid text;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null then raise exception 'Devi prima accedere' using errcode='42501'; end if;
  select id into mid from public.members where user_id=auth.uid();
  if mid is null then raise exception 'Account non collegato a nessuna scheda socio'; end if;
  if p_tipo is null or p_tipo not in ('titolo','colore','icona','cornice','sfondo','avatar') then
    raise exception 'Tipo non valido';
  end if;
  if p_ricompensa is null or btrim(p_ricompensa)='' then
    delete from public.socio_ricompensa_scelte where member_id=mid and tipo=p_tipo;
    return;
  end if;
  if p_ricompensa !~ '^[a-z0-9-]{2,40}$' then raise exception 'Ricompensa non valida'; end if;
  if not exists (
    select 1 from public.socio_ricompense a
    join public.ricompense r on r.id=a.ricompensa_id
    where a.member_id=mid and a.ricompensa_id=p_ricompensa and r.visibile
  ) then
    raise exception 'Non hai questa ricompensa';
  end if;
  insert into public.socio_ricompensa_scelte(member_id, tipo, ricompensa_id)
  values (mid, p_tipo, p_ricompensa)
  on conflict (member_id, tipo) do update set ricompensa_id=excluded.ricompensa_id;
end
$function$;
CREATE OR REPLACE FUNCTION public.ricompense_stato()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is null then raise exception 'Devi prima accedere' using errcode='42501'; end if;
  return jsonb_build_object(
    'catalogo', coalesce((select jsonb_agg(jsonb_build_object(
        'id', r.id, 'nome', r.nome, 'titolo', r.titolo, 'icona', r.icona,
        'colore', r.colore_nome, 'cornice', r.cornice, 'sfondo', r.sfondo,
        'avatar', to_jsonb(r.avatar_sbloccati), 'visibile', r.visibile,
        'modo', r.modo, 'modo_param', r.modo_param, 'priorita', r.priorita
      ) order by r.priorita desc, r.nome)
      from public.ricompense r
      where r.visibile or public.is_staff()), '[]'::jsonb),
    'assegnate', coalesce((select jsonb_agg(jsonb_build_object(
        'member_id', a.member_id, 'ricompensa_id', a.ricompensa_id
      ))
      from public.socio_ricompense a
      join public.ricompense r on r.id=a.ricompensa_id
      where r.visibile or public.is_staff()), '[]'::jsonb),
    'scelte', coalesce((select jsonb_agg(jsonb_build_object(
        'member_id', s.member_id, 'tipo', s.tipo, 'ricompensa_id', s.ricompensa_id
      ))
      from public.socio_ricompensa_scelte s
      join public.ricompense r on r.id=s.ricompensa_id
      where r.visibile or public.is_staff()), '[]'::jsonb)
  );
end
$function$;
CREATE OR REPLACE FUNCTION public.ricompense_sync_auto()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  r record;
  v_entro date;
  v_escl text[];
  v_n int := 0;
  n int;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then raise exception 'Solo admin o moderatori' using errcode='42501'; end if;
  for r in select * from public.ricompense where modo='tessera_entro' loop
    begin
      v_entro := (r.modo_param->>'entro')::date;
    exception when others then
      continue;
    end;
    if v_entro is null then continue; end if;
    v_escl := array(
      select jsonb_array_elements_text(coalesce(r.modo_param->'escludi','[]'::jsonb))
    );
    insert into public.socio_ricompense(member_id, ricompensa_id, assegnata_da, auto)
    select distinct ls.member_id, r.id, null::uuid, true
    from public.libro_soci ls
    join public.libro_quote q on q.socio_id=ls.id
    where ls.member_id is not null
      and ls.member_id ~ '^[A-Za-z0-9_-]{1,64}$'
      and exists (select 1 from public.members m where m.id=ls.member_id)
      and (
        (q.data_pagamento is not null and q.data_pagamento <= v_entro)
        or (q.data_pagamento is null and q.anno <= extract(year from v_entro)::int)
      )
      and not exists (
        select 1 from public.socio_ricompense x
        where x.member_id=ls.member_id and x.ricompensa_id = any(v_escl)
      )
    on conflict (member_id, ricompensa_id) do nothing;
    get diagnostics n = row_count;
    v_n := v_n + n;
  end loop;
  return jsonb_build_object('assegnate', v_n);
end
$function$;
CREATE OR REPLACE FUNCTION public.search_members(p_q text)
 RETURNS TABLE(id text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
  select m.id from public.members m
  where auth.uid() is not null and length(trim(coalesce(p_q,'')))>=2
    and extensions.unaccent(lower(concat_ws(' ',m.nome,m.cognome,m.soprannome,m.nome))) like '%'||extensions.unaccent(lower(trim(p_q)))||'%'
  order by m.active desc, m.nome, m.cognome limit 20 $function$;
CREATE OR REPLACE FUNCTION public.serata_ci_sono(p_on boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mid text; d date := public.serata_oggi();
begin
  perform public.require_privacy_ok();
  mid := public.require_active_member();
  if mid is null then raise exception 'Account non collegato a un socio' using errcode = '42501'; end if;
  if coalesce(p_on, false) then
    insert into public.serata_presenze(giorno, member_id) values (d, mid) on conflict do nothing;
  else
    delete from public.serata_presenze where giorno = d and member_id = mid;
  end if;
  delete from public.serata_presenze where giorno < d - 30; -- minimizzazione: niente storico
  return jsonb_build_object('giorno', d, 'on', coalesce(p_on, false),
    'n', (select count(*) from public.serata_presenze where giorno = d));
end $function$;
CREATE OR REPLACE FUNCTION public.serata_ci_sono_lista()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare d date := public.serata_oggi();
begin
  perform public.require_privacy_ok();
  if not public.can_read_app() then raise exception 'Account disattivato' using errcode = '42501'; end if;
  return jsonb_build_object('giorno', d, 'ids', coalesce((
    select jsonb_agg(p.member_id order by p.created_at) from public.serata_presenze p
      join public.members m on m.id = p.member_id and m.active is true
     where p.giorno = d), '[]'::jsonb));
end $function$;
CREATE OR REPLACE FUNCTION public.serata_oggi()
 RETURNS date
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  -- come romeEveningDate() nell'app: fino alle 8 del mattino vale ancora la serata di ieri
  select ((now() at time zone 'Europe/Rome') - interval '8 hours')::date
$function$;
CREATE OR REPLACE FUNCTION public.set_stats_pubbliche(p boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare n int;
begin
  perform public.require_privacy_ok();
 if auth.uid() is null then raise exception 'Accedi'; end if;
 if p is null then raise exception 'Valore non valido'; end if;
 update members set stats_pubbliche=p where user_id=auth.uid() and user_id is not null;
 get diagnostics n=row_count;
 if n=0 then raise exception 'Il tuo account non è collegato a un socio'; end if; end $function$;
CREATE OR REPLACE FUNCTION public.sf_valid_ids(a text[], lo integer, hi integer)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select a is not null and coalesce(array_length(a,1),0) between lo and hi and array_position(a,null) is null
     and not exists(select 1 from unnest(a) x where x !~ '^[A-Za-z0-9_-]{1,60}$')
     and coalesce(array_length(a,1),0)=(select count(distinct x) from unnest(a) x)
$function$;
CREATE OR REPLACE FUNCTION public.sfide_check()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare k text; v jsonb; n int;
begin
  if tg_op='UPDATE' then raise exception 'Le sfide non si modificano'; end if;
  new.created_by:=auth.uid(); new.created_at:=now();
  if new.created_by is null then raise exception 'Accesso richiesto'; end if;
  if not public.is_staff() and not exists(select 1 from members m where m.user_id=auth.uid() and m.id=any(new.member_ids)) then
    raise exception 'Puoi creare solo sfide a cui partecipi'; end if;
  if (select count(*) from members where id=any(new.member_ids))<>cardinality(new.member_ids) then raise exception 'Socio inesistente'; end if;
  if (select count(*) from games where id=any(new.proposti) and not coop)<>cardinality(new.proposti) then raise exception 'Gioco non valido'; end if;
  if (select count(*) from jsonb_object_keys(new.pronostico))<>cardinality(new.member_ids) then raise exception 'Pronostico non valido'; end if;
  for k,v in select * from jsonb_each(new.pronostico) loop
    if not (k=any(new.member_ids)) or jsonb_typeof(v)<>'number' or v::numeric<0 or v::numeric>2 then raise exception 'Pronostico non valido'; end if;
  end loop;
  select count(*) into n from sfide where created_by=new.created_by and (created_at at time zone 'Europe/Rome')::date=(now() at time zone 'Europe/Rome')::date;
  if n>=20 then raise exception 'Limite di 20 sfide al giorno raggiunto'; end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.signup_check_code()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mc public.member_codes;
begin
  select * into mc from public.member_codes where code = public.norm_code(new.raw_user_meta_data ->> 'code') and used_at is null;
  if not found then
    if exists (select 1 from public.admins where lower(email) = lower(new.email)) then return new; end if;
    raise exception 'Codice non valido o già usato';
  end if;
  if exists (select 1 from public.members where id = mc.member_id and user_id is not null) then
    raise exception 'Questo socio ha già un account: per cambiare password usa "Password dimenticata"'; end if;
  update public.member_codes set used_at = now(), used_for = 'registrazione' where member_id = mc.member_id;
  new.raw_user_meta_data := (coalesce(new.raw_user_meta_data, '{}'::jsonb) - 'code') || jsonb_build_object('member_id', mc.member_id);
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.signup_link_member()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.raw_user_meta_data ? 'member_id' then
    update public.members set user_id = new.id where id = new.raw_user_meta_data ->> 'member_id' and user_id is null;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.socio_in_regola(m text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select exists(select 1 from public.libro_soci where member_id=m and data_uscita is null and stato_quote='in_regola') $function$;
CREATE OR REPLACE FUNCTION public.staff_member_residenza(p_member text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r record;
begin
  if p_member is null or p_member !~ '^[A-Za-z0-9_-]{1,64}$' then return null; end if;
  if not public.is_staff() and not exists (
       select 1 from public.members m where m.id = p_member and m.user_id is not null and m.user_id = auth.uid()
     ) then
    raise exception 'Solo lo staff o l''interessato' using errcode='42501';
  end if;
  select s.indirizzo, s.cap, s.comune, s.provincia
    into r
    from public.libro_soci s
   where s.member_id = p_member
   order by s.data_uscita nulls first
   limit 1;
  if not found then return null; end if;
  return jsonb_build_object(
    'indirizzo', r.indirizzo, 'cap', r.cap, 'comune', r.comune, 'provincia', r.provincia
  );
end $function$;
CREATE OR REPLACE FUNCTION public.staff_meta_pending()
 RETURNS TABLE(game_id text, status text, attempts smallint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select m.game_id,m.status,m.attempts from public.game_meta m where public.is_staff() and m.status in ('pending','error') $function$;
CREATE OR REPLACE FUNCTION public.staff_soci_sospesi()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', m.id,
      'nota', m.sospeso_nota,
      'dal', m.sospeso_dal,
      'rientro', m.sospeso_rientro
    ))
    from public.members m
    where m.sospeso), '[]'::jsonb);
end
$function$;
CREATE OR REPLACE FUNCTION public.staff_socio_sospeso(p_id text, p_sospeso boolean, p_nota text, p_rientro date)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_nota text;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if p_id is null or p_id !~ '^[A-Za-z0-9_-]{1,64}$' then raise exception 'Socio non valido'; end if;
  if not exists (select 1 from public.members where id=p_id) then raise exception 'Socio non trovato'; end if;
  v_nota := nullif(left(btrim(coalesce(p_nota,'')), 300), '');
  if coalesce(p_sospeso, false) then
    update public.members set
      sospeso=true,
      sospeso_nota=v_nota,
      sospeso_dal=coalesce(sospeso_dal, now()),
      sospeso_rientro=p_rientro
    where id=p_id;
  else
    update public.members set
      sospeso=false,
      sospeso_nota=null,
      sospeso_dal=null,
      sospeso_rientro=null
    where id=p_id;
  end if;
end
$function$;
CREATE OR REPLACE FUNCTION public.strip_signup_code()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.raw_user_meta_data ? 'code' then new.raw_user_meta_data := new.raw_user_meta_data - 'code'; end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.table_cancel(p_table text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mine text; t public.tables%rowtype;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  select id into mine from public.members where user_id=auth.uid() and active limit 1;
  if mine is null then raise exception 'Account non collegato a un socio' using errcode='42501'; end if;
  select * into t from public.tables where id=p_table for update;
  if not found then raise exception 'Tavolo non trovato' using errcode='P0002'; end if;
  if t.host_id is distinct from mine then raise exception 'Puoi annullare solo il tavolo che hai aperto' using errcode='42501'; end if;
  if coalesce(t.status,'open')<>'open' then raise exception 'Il tavolo è già chiuso' using errcode='42501'; end if;
  delete from public.tables where id=p_table;
end $function$;
CREATE OR REPLACE FUNCTION public.table_seat(p_table text, p_action text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mine text; t public.tables%rowtype; pl jsonb;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  if p_action not in ('join','leave') then raise exception 'Azione non valida' using errcode='22023'; end if;
  select id into mine from public.members where user_id=auth.uid() and active limit 1;
  if mine is null then raise exception 'Account non collegato a un socio' using errcode='42501'; end if;
  select * into t from public.tables where id=p_table for update;
  if not found then raise exception 'Tavolo non trovato' using errcode='P0002'; end if;
  if coalesce(t.status,'open')<>'open' then raise exception 'Il tavolo è chiuso' using errcode='42501'; end if;
  pl:=coalesce(t.players,'[]'::jsonb);
  if p_action='join' then
    if t.date < (now() at time zone 'Europe/Rome')::date then raise exception 'Il tavolo è passato' using errcode='42501'; end if;
    if exists(select 1 from jsonb_array_elements(pl) x where x->>'memberId'=mine) then return pl; end if;
    if jsonb_array_length(pl) >= t.seats then raise exception 'Tavolo pieno' using errcode='42501'; end if;
    pl:=pl||jsonb_build_array(jsonb_build_object('memberId',mine));
  else
    if t.host_id is not distinct from mine and not public.is_staff() then
      raise exception 'Non puoi lasciare il tavolo che hai aperto: annullalo' using errcode='42501';
    end if;
    pl:=coalesce((select jsonb_agg(x order by o) from jsonb_array_elements(pl) with ordinality a(x,o) where coalesce(x->>'memberId','')<>mine),'[]'::jsonb);
  end if;
  update public.tables set players=pl where id=p_table;
  return pl;
end $function$;
CREATE OR REPLACE FUNCTION public.table_type_capacity(p_date date, p_type text)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(
    (select capacity from public.table_type_caps where date=p_date and type_id=p_type),
    (select capacity_default from public.table_types where id=p_type and attivo),
    0);
$function$;
CREATE OR REPLACE FUNCTION public.table_type_count(p_date date, p_type text)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::int from public.tables
  where date=p_date and type_id=p_type and coalesce(status,'open')='open';
$function$;
CREATE OR REPLACE FUNCTION public.tables_host_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mine text;
begin
  if public.is_staff() then return new; end if;
  select id into mine from public.members where user_id=auth.uid() and active limit 1;
  if mine is null then raise exception 'Account non collegato a un socio' using errcode='42501'; end if;
  if jsonb_array_length(coalesce(new.players,'[]'::jsonb)) > coalesce(new.seats,99) then raise exception 'Tavolo pieno' using errcode='42501'; end if;
  if tg_op='INSERT' then
    if new.host_id is distinct from mine then raise exception 'Puoi ospitare solo come te stesso' using errcode='42501'; end if;
    if not exists(select 1 from jsonb_array_elements(coalesce(new.players,'[]'::jsonb)) x where x->>'memberId'=mine) then raise exception 'Chi apre il tavolo deve giocarci' using errcode='42501'; end if;
    return new;
  end if;
  if new.host_id is distinct from old.host_id then raise exception 'Puoi ospitare solo come te stesso' using errcode='42501'; end if;
  if old.host_id is distinct from mine and
     (new.date,new.evening,new.game_id,new.seats,new.start_time,new.note,new.created_at,new.status,new.play_id,
      new.type_id,new.master_member_id,new.master_name,new.game_name,new.bgg_rpg_id,new.versione)
     is distinct from
     (old.date,old.evening,old.game_id,old.seats,old.start_time,old.note,old.created_at,old.status,old.play_id,
      old.type_id,old.master_member_id,old.master_name,old.game_name,old.bgg_rpg_id,old.versione) then
    raise exception 'Solo chi ha aperto il tavolo può modificarlo' using errcode='42501';
  end if;
  if not exists(select 1 from jsonb_array_elements(coalesce(new.players,'[]'::jsonb)) x where x->>'memberId'=new.host_id) then
    raise exception 'Non puoi lasciare il tavolo che hai aperto: annullalo' using errcode='42501';
  end if;
  if new.play_id is not null and new.play_id is distinct from old.play_id and not exists(select 1 from public.plays where id=new.play_id) then
    raise exception 'Partita collegata non valida' using errcode='42501';
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.tables_no_past()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.date < (now() at time zone 'Europe/Rome')::date then raise exception 'Non puoi aprire tavoli in una data passata' using errcode='22007'; end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.tables_type_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare cap int; cnt int; k text;
begin
  if new.type_id is null then new.type_id := 'board'; end if;
  select kind into k from public.table_types where id=new.type_id and attivo;
  if k is null then raise exception 'Tipo di tavolo non valido o disattivo' using errcode='22023'; end if;
  if coalesce(btrim(new.start_time),'') = '' or new.start_time !~ '^[0-2][0-9]:[0-5][0-9]$' then
    raise exception 'Orario di inizio obbligatorio' using errcode='22023';
  end if;
  if new.versione is not null then
    new.versione := btrim(new.versione);
    if new.versione = '' then new.versione := null; end if;
  end if;
  if new.game_name is not null then
    new.game_name := btrim(new.game_name);
    if new.game_name = '' then new.game_name := null; end if;
  end if;
  if k = 'board' then
    if new.game_id is null then raise exception 'Scegli un gioco' using errcode='22023'; end if;
    new.versione := null;
  elsif k = 'gdr' then
    if coalesce(btrim(new.game_name),'') = '' and new.game_id is null then
      raise exception 'Indica il gioco GDR' using errcode='22023';
    end if;
    if new.master_member_id is null and coalesce(btrim(new.master_name),'') = '' then
      new.master_member_id := new.host_id;
    end if;
    new.versione := null;
  elsif k = 'war' then
    new.game_id := null; new.game_name := null; new.bgg_rpg_id := null;
    new.master_member_id := null; new.master_name := null;
  elsif k = 'custom' then
    new.game_id := null;
  end if;
  if tg_op = 'INSERT' or (tg_op='UPDATE' and (new.date,new.type_id,new.status) is distinct from (old.date,old.type_id,old.status)) then
    if coalesce(new.status,'open') = 'open' then
      cap := public.table_type_capacity(new.date, new.type_id);
      select count(*) into cnt from public.tables
        where date=new.date and type_id=new.type_id and coalesce(status,'open')='open'
          and (tg_op='INSERT' or id is distinct from old.id);
      if cnt >= cap then
        raise exception 'Tipo pieno per questa serata' using errcode='P0001';
      end if;
    end if;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.tavoli_cfg_valid(v jsonb)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select v is not null and jsonb_typeof(v)='object'
    and (v->>'ora_default') ~ '^[0-2][0-9]:[0-5][0-9]$'
    and jsonb_typeof(v->'pieno_msg')='string'
    and char_length(btrim(v->>'pieno_msg')) between 10 and 280
    and (v->>'pieno_msg') !~ '[<>]'
    and jsonb_typeof(coalesce(v->'whatsapp_url','""'::jsonb))='string'
    and char_length(coalesce(v->>'whatsapp_url','')) <= 200
    and (coalesce(v->>'whatsapp_url','') = '' or (v->>'whatsapp_url') ~ '^https://(chat\.whatsapp\.com|wa\.me)/');
$function$;
CREATE OR REPLACE FUNCTION public.testi_valid(v jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
declare k text; s text; lim jsonb:='{
 "gp_period":[1,40],"gp_all":[1,40],"gp_range":[1,40],"gp_member":[1,40],"gp_from":[1,40],"gp_to":[1,40],
 "santo":[2,40],"festa":[0,5],"antero":[2,20],"anteri":[2,20],"coppa_breve":[2,30],"coppa_plur":[2,30],
 "coppa_intro":[0,400],"coppa_regole_tavoli":[0,600],"coppa_regole_1v1":[0,600],"ente_nome":[2,80],
 "ente_cf":[0,16],"collezione":[2,40],"gm_tutto":[2,20],"gm_gdt":[2,20],"gm_gdr":[2,20],"g8_oggi":[2,30],
 "g8_prox":[2,30],"g8_tav1":[2,20],"g8_tavn":[2,20],"g8_lib1":[2,30],"g8_libn":[2,30],"g8_pieni":[2,40],
 "lv_invito":[5,60],"lv_come":[2,40],"lv_max":[2,40],"ibgg_titolo":[2,60],"ibgg_sub":[2,80],
 "ibgg_viaFile":[2,40],"ibgg_viaUser":[2,40],"ibgg_viaUserSoon":[2,40],"ibgg_viaUserHelp":[2,120],
 "ibgg_viaUserGo":[2,40],"ibgg_viaUserWait":[2,80],"ibgg_viaUserErr":[2,80],"ibgg_attrib":[2,60],
 "ibgg_anteprima":[2,40],"ibgg_mostra":[2,20],"ibgg_tutto":[2,20],"ibgg_importa":[2,60],"ibgg_esito":[2,40],
 "ibgg_viaUserCheck":[2,40],"ibgg_viaUserOk":[2,60],"ibgg_viaUserMissing":[2,80],"ibgg_viaUserRecent":[2,40],
 "ibgg_viaUserRemove":[2,40],"ibgg_src":[2,40],"irpg_src":[2,40],"irpg_titolo":[2,60],"irpg_sub":[2,80],
 "irpg_viaUser":[2,40],"irpg_viaUserHelp":[2,160],"irpg_viaUserWait":[2,80],"irpg_viaUserErr":[2,80],
 "irpg_viaUserMissing":[2,80],"irpg_attrib":[2,60],"irpg_fileHelp":[2,160],"irpg_viaFileSub":[2,80],
 "irpg_viaUserSub":[2,80],"tt_pieno":[10,280],"tt_wa":[0,200],"tt_ora":[5,5],"tt_ora_lab":[2,40],
 "tt_gest":[2,40],"tt_tipi":[2,40],"tt_cap":[2,40],"tt_master":[2,40],"tt_gioco":[2,40],"tt_nota":[2,40],
 "tt_posti":[2,40],"tt_versione":[2,40],"tt_versione_ph":[2,80],"tt_filtro":[2,40],"tt_tutto":[2,20],
 "tt_reg_gdr":[2,50],"tt_reg_altro":[2,50],"tt_sistema":[2,40],"tt_avventura":[2,40],"tt_sessione":[2,40],
 "tt_oneshot":[2,30],"tt_campagna":[2,30],"tt_sess_n":[2,30],"tt_esito":[2,30],"tt_conclusa":[2,40],
 "tt_incorso":[2,30],"tt_esito_nota":[2,40],"tt_pg":[2,30],"tt_nome_partita":[2,30]
}';
begin
  if v is null or jsonb_typeof(v)<>'object' then return false; end if;
  for k in select jsonb_object_keys(v) loop
    if not lim ? k then return false; end if;
    if jsonb_typeof(v->k)<>'string' then return false; end if;
    s:=v->>k;
    if char_length(btrim(s)) not between (lim->k->>0)::int and (lim->k->>1)::int then return false; end if;
    if s ~ '[<>]' then return false; end if;
    if k not in ('coppa_intro','coppa_regole_tavoli','coppa_regole_1v1','tt_pieno') and s ~ '["&]' then return false; end if;
    if k='ente_cf' and s !~ '^[A-Za-z0-9]*$' then return false; end if;
    if k='festa' and btrim(s) !~ '^((0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01]))?$' then return false; end if;
  end loop;
  return true;
end $function$;
CREATE OR REPLACE FUNCTION public.txt_arr_ok(a text[], maxn integer, maxlen integer)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select a is null or (cardinality(a) <= maxn and not exists(select 1 from unnest(a) x where x is null or btrim(x)='' or not public.txt_ok(x,maxlen))) $function$;
CREATE OR REPLACE FUNCTION public.txt_ok(t text, maxlen integer)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select t is null or (char_length(t) <= maxlen and t !~ '[\x01-\x08\x0B\x0C\x0E-\x1F\x7F]')
$function$;
CREATE OR REPLACE FUNCTION public.update_my_profile(p_soprannome text, p_avatar text, p_color text, p_fav_game_id text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
  if auth.uid() is null then raise exception 'Devi prima accedere'; end if;
  update public.members set
    soprannome = nullif(left(trim(coalesce(p_soprannome, '')), 40), ''),
    avatar = nullif(left(coalesce(p_avatar, ''), 16), ''),
    color = case when p_color ~ '^#[0-9a-fA-F]{6}$' then p_color else null end,
    fav_game_id = nullif(p_fav_game_id, '')
  where user_id = auth.uid();
  if not found then raise exception 'Account non collegato a nessuna scheda socio'; end if;
end $function$;
CREATE OR REPLACE FUNCTION public.update_my_profile(p_soprannome text, p_avatar text, p_color text, p_fav_game_id text, p_photo_url text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_photo text; v_av text; mid text;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null then raise exception 'Devi prima accedere'; end if;
  select id into mid from public.members where user_id = auth.uid();
  if mid is null then raise exception 'Account non collegato a nessuna scheda socio'; end if;
  v_av := nullif(left(coalesce(p_avatar, ''), 16), '');
  if v_av is not null and public.rc_avatar_ok(v_av) and not public.rc_base_avatar(v_av) then
    if not exists (select 1 from public.socio_ricompense a join public.ricompense r on r.id = a.ricompensa_id
                    where a.member_id = mid and r.visibile and v_av = any(r.avatar_sbloccati)) then
      raise exception 'Avatar non sbloccato';
    end if;
  end if;
  if p_photo_url is null or btrim(p_photo_url) = '' then
    v_photo := null;
  else
    v_photo := public.photo_path_norm(btrim(p_photo_url));
    if v_photo is null or not public.photo_path_valid(v_photo, auth.uid()) then raise exception 'Foto non valida'; end if;
    if not exists (select 1 from storage.objects o where o.bucket_id = 'profile-photos' and o.name = v_photo) then
      raise exception 'Foto non trovata: ricaricala';
    end if;
  end if;
  update public.members set
    soprannome = nullif(left(trim(coalesce(p_soprannome, '')), 40), ''),
    avatar = v_av,
    color = case when p_color ~ '^#[0-9a-fA-F]{6}$' then p_color else null end,
    fav_game_id = nullif(p_fav_game_id, ''),
    photo_url = v_photo
  where id = mid;
end $function$;
CREATE OR REPLACE FUNCTION public.wrapped_set(p_attivo boolean, p_anno integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo lo staff può attivare il Wrapped'; end if;
  if p_attivo is null or p_anno is null or p_anno < 2020 or p_anno > extract(year from now())::int then
    raise exception 'Anno non valido'; end if;
  insert into public.app_settings(key, value)
    values ('wrapped', jsonb_build_object('attivo', p_attivo, 'anno', p_anno))
    on conflict (key) do update set value = excluded.value;
  return public.wrapped_stato();
end $function$;
CREATE OR REPLACE FUNCTION public.wrapped_stato()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v jsonb; st boolean := public.is_staff(); me text := public.cp_me();
begin
  if auth.uid() is null then raise exception 'Accesso richiesto'; end if;
  select value into v from public.app_settings where key = 'wrapped';
  return jsonb_build_object(
    'attivo', coalesce((v->>'attivo')::boolean, false),
    'anno', coalesce((v->>'anno')::int, extract(year from now())::int),
    'me', me, 'staff', st);
end $function$;
CREATE OR REPLACE FUNCTION public.xp_for_level(n integer)
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$ select 15*(n-1)*(n-1)+35*(n-1) $function$;

-- ---- vincoli (chiavi, unicità, controlli, chiavi esterne) ----
do $i$ begin if not exists (select 1 from pg_constraint where conname='admins_email_len_chk' and conrelid='public.admins'::regclass) then
  alter table public.admins add constraint admins_email_len_chk CHECK (txt_ok(email, 254));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='admins_pkey' and conrelid='public.admins'::regclass) then
  alter table public.admins add constraint admins_pkey PRIMARY KEY (email);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='antero_albo_emoji_ok' and conrelid='public.antero_albo'::regclass) then
  alter table public.antero_albo add constraint antero_albo_emoji_ok CHECK (((emoji IS NULL) OR ((char_length(emoji) >= 1) AND (char_length(emoji) <= 16) AND (emoji !~ '[\u0001-\u007f]'::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='antero_albo_nome_check' and conrelid='public.antero_albo'::regclass) then
  alter table public.antero_albo add constraint antero_albo_nome_check CHECK (((char_length(nome) >= 1) AND (char_length(nome) <= 40)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='antero_albo_pkey' and conrelid='public.antero_albo'::regclass) then
  alter table public.antero_albo add constraint antero_albo_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='antero_albo_scelte_check' and conrelid='public.antero_albo'::regclass) then
  alter table public.antero_albo add constraint antero_albo_scelte_check CHECK (((scelte >= 0) AND (scelte <= 1000)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='antero_mecc_emoji_solo_emoji' and conrelid='public.antero_meccaniche'::regclass) then
  alter table public.antero_meccaniche add constraint antero_mecc_emoji_solo_emoji CHECK (((emoji IS NULL) OR ((char_length(emoji) >= 1) AND (char_length(emoji) <= 16) AND (emoji !~ '[\u0001-\u1fff\u2100-\u214f]'::text) AND (emoji !~ '[[:alpha:][:digit:][:space:][:cntrl:]]'::text) AND (emoji ~ '^[\u2190-\u2bff\u3030\u303d\u3297\u3299\U0001F000-\U0001FAFF]'::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='antero_meccaniche_nome_check' and conrelid='public.antero_meccaniche'::regclass) then
  alter table public.antero_meccaniche add constraint antero_meccaniche_nome_check CHECK (((nome = btrim(nome)) AND (char_length(nome) >= 1) AND (char_length(nome) <= 40) AND (nome !~ '[<>"`\\{}]'::text) AND (nome !~ '[[:cntrl:]]'::text) AND (upper(nome) <> 'ANTERO'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='antero_meccaniche_ordine_check' and conrelid='public.antero_meccaniche'::regclass) then
  alter table public.antero_meccaniche add constraint antero_meccaniche_ordine_check CHECK (((ordine >= 0) AND (ordine <= 100000)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='antero_meccaniche_pkey' and conrelid='public.antero_meccaniche'::regclass) then
  alter table public.antero_meccaniche add constraint antero_meccaniche_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='app_settings_bgg_recent_users_chk' and conrelid='public.app_settings'::regclass) then
  alter table public.app_settings add constraint app_settings_bgg_recent_users_chk CHECK (((key <> 'bgg_recent_users'::text) OR bgg_recent_users_valid(value)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='app_settings_brand_chk' and conrelid='public.app_settings'::regclass) then
  alter table public.app_settings add constraint app_settings_brand_chk CHECK (((key <> 'brand'::text) OR brand_valid(value)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='app_settings_gdr_rec_chk' and conrelid='public.app_settings'::regclass) then
  alter table public.app_settings add constraint app_settings_gdr_rec_chk CHECK (((key <> 'gdr_rec'::text) OR gdr_rec_valid(value)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='app_settings_moduli_chk' and conrelid='public.app_settings'::regclass) then
  alter table public.app_settings add constraint app_settings_moduli_chk CHECK (((key <> 'moduli'::text) OR moduli_valid(value)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='app_settings_pkey' and conrelid='public.app_settings'::regclass) then
  alter table public.app_settings add constraint app_settings_pkey PRIMARY KEY (key);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='app_settings_privacy_valid' and conrelid='public.app_settings'::regclass) then
  alter table public.app_settings add constraint app_settings_privacy_valid CHECK (((key <> 'privacy'::text) OR privacy_valid(value)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='app_settings_tavoli_cfg_chk' and conrelid='public.app_settings'::regclass) then
  alter table public.app_settings add constraint app_settings_tavoli_cfg_chk CHECK (((key <> 'tavoli_cfg'::text) OR tavoli_cfg_valid(value)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='app_settings_testi_chk' and conrelid='public.app_settings'::regclass) then
  alter table public.app_settings add constraint app_settings_testi_chk CHECK (((key <> 'testi'::text) OR testi_valid(value)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='bgg_api_cache_pkey' and conrelid='public.bgg_api_cache'::regclass) then
  alter table public.bgg_api_cache add constraint bgg_api_cache_pkey PRIMARY KEY (key);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_finale_coppa_id_pos_key' and conrelid='public.coppa_finale'::regclass) then
  alter table public.coppa_finale add constraint coppa_finale_coppa_id_pos_key UNIQUE (coppa_id, pos);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_finale_pkey' and conrelid='public.coppa_finale'::regclass) then
  alter table public.coppa_finale add constraint coppa_finale_pkey PRIMARY KEY (coppa_id, member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_finale_pos_check' and conrelid='public.coppa_finale'::regclass) then
  alter table public.coppa_finale add constraint coppa_finale_pos_check CHECK ((pos >= 1));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ci_ab' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint ci_ab CHECK ((a <> b));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ci_bye' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint ci_bye CHECK (((b IS NULL) = (game_id IS NULL)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ci_bye_win' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint ci_bye_win CHECK (((b IS NOT NULL) OR (vincitore = a)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ci_vinc' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint ci_vinc CHECK (((vincitore IS NULL) OR (vincitore = a) OR (vincitore = b)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_incontri_pkey' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint coppa_incontri_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_incontri_turno_check' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint coppa_incontri_turno_check CHECK (((turno >= 1) AND (turno <= 5)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_iscritti_pkey' and conrelid='public.coppa_iscritti'::regclass) then
  alter table public.coppa_iscritti add constraint coppa_iscritti_pkey PRIMARY KEY (coppa_id, member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_tavoli_membri_check' and conrelid='public.coppa_tavoli'::regclass) then
  alter table public.coppa_tavoli add constraint coppa_tavoli_membri_check CHECK (((cardinality(membri) >= 1) AND (cardinality(membri) <= 4) AND (array_position(membri, NULL::text) IS NULL)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_tavoli_pkey' and conrelid='public.coppa_tavoli'::regclass) then
  alter table public.coppa_tavoli add constraint coppa_tavoli_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_tavoli_turno_check' and conrelid='public.coppa_tavoli'::regclass) then
  alter table public.coppa_tavoli add constraint coppa_tavoli_turno_check CHECK (((turno >= 1) AND (turno <= 5)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ct_bye' and conrelid='public.coppa_tavoli'::regclass) then
  alter table public.coppa_tavoli add constraint ct_bye CHECK (((cardinality(membri) = 1) = (game_id IS NULL)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ct_pos' and conrelid='public.coppa_tavoli'::regclass) then
  alter table public.coppa_tavoli add constraint ct_pos CHECK (((posizioni IS NULL) OR ((jsonb_typeof(posizioni) = 'object'::text) AND (octet_length((posizioni)::text) <= 600))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_campione_chk' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_campione_chk CHECK (((stato = 'concluso'::text) = (concluso_at IS NOT NULL)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_date_chk' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_date_chk CHECK ((((data_inizio IS NULL) OR ((data_inizio >= '2024-01-01'::date) AND (data_inizio <= '2100-12-31'::date))) AND ((data_fine IS NULL) OR ((data_fine >= '2024-01-01'::date) AND (data_fine <= '2100-12-31'::date))) AND ((data_inizio IS NULL) OR (data_fine IS NULL) OR ((data_fine >= data_inizio) AND (data_fine <= (data_inizio + 366)))) AND (cardinality(scadenze) <= 5)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_edizione_check' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_edizione_check CHECK (((edizione >= 1) AND (edizione <= 999)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_edizione_key' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_edizione_key UNIQUE (edizione);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_formato_check' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_formato_check CHECK ((formato = ANY (ARRAY['1v1'::text, '4p'::text, 'tavoli'::text, 'misto'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_pkey' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_pool_check' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_pool_check CHECK ((cardinality(pool) <= 60));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_stato_check' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_stato_check CHECK ((stato = ANY (ARRAY['bozza'::text, 'iscrizioni'::text, 'in_corso'::text, 'concluso'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_turni_check' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_turni_check CHECK (((turni >= 1) AND (turni <= 5)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_turno_check' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_turno_check CHECK (((turno >= 0) AND (turno <= 5)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_turno_max' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_turno_max CHECK ((turno <= turni));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='des_minmax' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint des_minmax CHECK (((min_p IS NULL) OR (max_p IS NULL) OR (min_p <= max_p)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_anno_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_anno_check CHECK (((anno >= 1800) AND (anno <= 2100)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_bgg_id_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_bgg_id_check CHECK (((bgg_id >= 1) AND (bgg_id <= 99999999)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_categorie_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_categorie_check CHECK (((cardinality(categorie) <= 10) AND (array_position(categorie, NULL::text) IS NULL)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_durata_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_durata_check CHECK (((durata >= 1) AND (durata <= 1440)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_max_p_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_max_p_check CHECK (((max_p >= 1) AND (max_p <= 30)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_min_p_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_min_p_check CHECK (((min_p >= 1) AND (min_p <= 20)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_nome_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_nome_check CHECK (((char_length(btrim(nome)) >= 1) AND (char_length(btrim(nome)) <= 120) AND (nome !~ '[<>]'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_perche_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_perche_check CHECK (((perche IS NULL) OR (char_length(perche) <= 200)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_peso_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_peso_check CHECK (((peso >= (1)::numeric) AND (peso <= (5)::numeric)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_pkey' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_stato_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_stato_check CHECK ((stato = ANY (ARRAY['proposto'::text, 'valutazione'::text, 'ordinato'::text, 'arrivato'::text, 'archiviato'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_thumb_check' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_thumb_check CHECK (((thumb IS NULL) OR ((char_length(thumb) <= 400) AND (thumb ~ '^https://cf\.geekdo-images\.com/[A-Za-z0-9_./%=:()-]+$'::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_periodi_pkey' and conrelid='public.desideri_periodi'::regclass) then
  alter table public.desideri_periodi add constraint desideri_periodi_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='dp_fine' and conrelid='public.desideri_periodi'::regclass) then
  alter table public.desideri_periodi add constraint dp_fine CHECK (((fine IS NULL) OR (fine > inizio)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_spiego_pkey' and conrelid='public.desideri_spiego'::regclass) then
  alter table public.desideri_spiego add constraint desideri_spiego_pkey PRIMARY KEY (desiderio_id, member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_voti_pkey' and conrelid='public.desideri_voti'::regclass) then
  alter table public.desideri_voti add constraint desideri_voti_pkey PRIMARY KEY (periodo_id, desiderio_id, member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_caparra_check' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_caparra_check CHECK (((caparra IS NULL) OR (caparra >= (0)::numeric)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_check' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_check CHECK ((chiusura <= inizio));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_descrizione_len_chk' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_descrizione_len_chk CHECK (txt_ok(descrizione, 3000));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_immagine_check' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_immagine_check CHECK (((immagine IS NULL) OR (immagine ~ '^https://'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_immagine_https_chk' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_immagine_https_chk CHECK (((immagine IS NULL) OR (immagine ~* '^https://[^\s"''<>]+$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_immagine_len_chk' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_immagine_len_chk CHECK (txt_ok(immagine, 500));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_importi_max_chk' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_importi_max_chk CHECK (((COALESCE(quota, (0)::numeric) <= (10000)::numeric) AND (COALESCE(caparra, (0)::numeric) <= (10000)::numeric)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_luogo_len_chk' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_luogo_len_chk CHECK (txt_ok(luogo, 150));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_max_ospiti_chk' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_max_ospiti_chk CHECK (((max_ospiti >= 0) AND (max_ospiti <= 10)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_pkey' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_posti_check' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_posti_check CHECK (((posti >= 1) AND (posti <= 1000)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_quota_check' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_quota_check CHECK (((quota IS NULL) OR (quota >= (0)::numeric)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_quota_ospiti_chk' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_quota_ospiti_chk CHECK (((quota_ospiti IS NULL) OR ((quota_ospiti >= (0)::numeric) AND (quota_ospiti <= (10000)::numeric) AND (quota_ospiti = round(quota_ospiti, 2)))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_titolo_check' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_titolo_check CHECK (((length(titolo) >= 1) AND (length(titolo) <= 120)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='eventi_titolo_len_chk' and conrelid='public.eventi'::regclass) then
  alter table public.eventi add constraint eventi_titolo_len_chk CHECK (txt_ok(titolo, 120));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_audit_pkey' and conrelid='public.evento_audit'::regclass) then
  alter table public.evento_audit add constraint evento_audit_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_caparra_chk' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_caparra_chk CHECK (((caparra_importo IS NULL) OR ((caparra_importo >= (0)::numeric) AND (caparra_importo <= (10000)::numeric))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_caparra_da_len_chk' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_caparra_da_len_chk CHECK (txt_ok(caparra_da, 254));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_caparra_importo_chk' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_caparra_importo_chk CHECK (((caparra_importo IS NULL) OR ((caparra_importo >= (0)::numeric) AND (caparra_importo <= (10000)::numeric) AND (caparra_importo = round(caparra_importo, 2))))) NOT VALID;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_caparra_mod_da_len' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_caparra_mod_da_len CHECK ((char_length(caparra_mod_da) <= 254));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_ospite_check' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_ospite_check CHECK (((ospite IS NULL) OR ((length(ospite) >= 1) AND (length(ospite) <= 80))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_ospite_len_chk' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_ospite_len_chk CHECK (txt_ok(ospite, 80));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_ospiti_nomi_chk' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_ospiti_nomi_chk CHECK (ev_nomi_ok(ospiti_nomi));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_pkey' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_stato_check' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_stato_check CHECK ((stato = ANY (ARRAY['confermata'::text, 'in_attesa_conferma'::text, 'attesa'::text, 'annullata'::text, 'rifiutata'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_attempts_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_attempts_check CHECK (((attempts >= 0) AND (attempts <= 100)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_best_players_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_best_players_check CHECK (((cardinality(best_players) <= 20) AND (1 <= ALL (best_players)) AND (100 >= ALL (best_players))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_bgg_avg_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_bgg_avg_check CHECK (((bgg_avg >= (0)::numeric) AND (bgg_avg <= (10)::numeric)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_bgg_id_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_bgg_id_check CHECK (((bgg_id >= 1) AND (bgg_id <= 99999999)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_bgg_rank_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_bgg_rank_check CHECK (((bgg_rank >= 1) AND (bgg_rank <= 1000000)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_categories_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_categories_check CHECK ((cardinality(categories) <= 40));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_interaction_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_interaction_check CHECK (((interaction >= 0) AND (interaction <= 2)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_lang_dep_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_lang_dep_check CHECK (((lang_dep >= 0) AND (lang_dep <= 4)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_last_error_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_last_error_check CHECK ((char_length(last_error) <= 300));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_luck_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_luck_check CHECK (((luck >= 0) AND (luck <= 2)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_mechanics_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_mechanics_check CHECK ((cardinality(mechanics) <= 60));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_min_age_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_min_age_check CHECK (((min_age >= 0) AND (min_age <= 99)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_pkey' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_pkey PRIMARY KEY (game_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_rec_players_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_rec_players_check CHECK (((cardinality(rec_players) <= 20) AND (1 <= ALL (rec_players)) AND (100 >= ALL (rec_players))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_status_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'ok'::text, 'error'::text, 'nobgg'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_subdomains_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_subdomains_check CHECK ((cardinality(subdomains) <= 10));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_weight_check' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_weight_check CHECK (((weight >= (1)::numeric) AND (weight <= (5)::numeric)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_ratings_commento_check' and conrelid='public.game_ratings'::regclass) then
  alter table public.game_ratings add constraint game_ratings_commento_check CHECK ((char_length(commento) <= 200));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_ratings_commento_len_chk' and conrelid='public.game_ratings'::regclass) then
  alter table public.game_ratings add constraint game_ratings_commento_len_chk CHECK (txt_ok(commento, 200));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_ratings_pkey' and conrelid='public.game_ratings'::regclass) then
  alter table public.game_ratings add constraint game_ratings_pkey PRIMARY KEY (member_id, game_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_ratings_voto_check' and conrelid='public.game_ratings'::regclass) then
  alter table public.game_ratings add constraint game_ratings_voto_check CHECK (((voto >= 1) AND (voto <= 10)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_bgg_chk' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_bgg_chk CHECK ((int_arr_ok(best_players, 1, 100, 20) AND int_arr_ok(rec_players, 1, 100, 20) AND ((play_time IS NULL) OR ((play_time >= 0) AND (play_time <= 1440))) AND txt_arr_ok(categories, 20, 60) AND txt_arr_ok(mechanics, 40, 60) AND ((year IS NULL) OR ((year >= 1800) AND (year <= 2100))) AND ((bgg_id IS NULL) OR ((bgg_id >= 1) AND (bgg_id <= 99999999)))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_id_fmt_chk' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_id_fmt_chk CHECK ((id ~ '^[A-Za-z0-9_-]{1,64}$'::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_kind_chk' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_kind_chk CHECK ((kind = ANY (ARRAY['gdt'::text, 'gdr'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_name_len_chk' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_name_len_chk CHECK (txt_ok(name, 100));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_name_nonempty_chk' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_name_nonempty_chk CHECK ((btrim(name) <> ''::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_num_chk' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_num_chk CHECK (((min_players >= 1) AND (min_players <= 100) AND (max_players >= min_players) AND (max_players <= 100) AND (min_time >= 0) AND (min_time <= 1440) AND (max_time >= min_time) AND (max_time <= 1440) AND (age >= 0) AND (age <= 99)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_pkey' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_rpg_chk' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_rpg_chk CHECK ((txt_arr_ok(rpg_system, 10, 100) AND txt_arr_ok(rpg_genre, 20, 60) AND txt_arr_ok(rpg_publisher, 10, 100) AND txt_arr_ok(rpg_lang, 10, 40) AND ((kind = 'gdr'::text) OR ((cardinality(rpg_system) = 0) AND (cardinality(rpg_genre) = 0) AND (cardinality(rpg_publisher) = 0) AND (cardinality(rpg_lang) = 0)))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_thumb_http_chk' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_thumb_http_chk CHECK (((thumb IS NULL) OR (thumb ~* '^https?://[^\s"''<>]+$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='games_thumb_len_chk' and conrelid='public.games'::regclass) then
  alter table public.games add constraint games_thumb_len_chk CHECK (txt_ok(thumb, 500));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_audit_action_check' and conrelid='public.libro_audit'::regclass) then
  alter table public.libro_audit add constraint libro_audit_action_check CHECK ((action = ANY (ARRAY['create'::text, 'update'::text, 'delete'::text, 'export'::text, 'import'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_audit_dettaglio_len_chk' and conrelid='public.libro_audit'::regclass) then
  alter table public.libro_audit add constraint libro_audit_dettaglio_len_chk CHECK (txt_ok(dettaglio, 2000));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_audit_pkey' and conrelid='public.libro_audit'::regclass) then
  alter table public.libro_audit add constraint libro_audit_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_import_report_pkey' and conrelid='public.libro_import_report'::regclass) then
  alter table public.libro_import_report add constraint libro_import_report_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_import_report_size_chk' and conrelid='public.libro_import_report'::regclass) then
  alter table public.libro_import_report add constraint libro_import_report_size_chk CHECK ((length((report)::text) <= 2000000));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_quote_anno_check' and conrelid='public.libro_quote'::regclass) then
  alter table public.libro_quote add constraint libro_quote_anno_check CHECK (((anno >= 2000) AND (anno <= 2100)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_quote_importo_check' and conrelid='public.libro_quote'::regclass) then
  alter table public.libro_quote add constraint libro_quote_importo_check CHECK ((importo >= (0)::numeric));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_quote_importo_max_chk' and conrelid='public.libro_quote'::regclass) then
  alter table public.libro_quote add constraint libro_quote_importo_max_chk CHECK (((importo IS NULL) OR (importo <= (100000)::numeric)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_quote_pkey' and conrelid='public.libro_quote'::regclass) then
  alter table public.libro_quote add constraint libro_quote_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_quote_socio_id_anno_key' and conrelid='public.libro_quote'::regclass) then
  alter table public.libro_quote add constraint libro_quote_socio_id_anno_key UNIQUE (socio_id, anno);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_cap_check' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_cap_check CHECK (((cap IS NULL) OR (cap ~ '^[0-9]{5}$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_codice_fiscale_check' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_codice_fiscale_check CHECK (((codice_fiscale IS NULL) OR (codice_fiscale ~ '^[A-Z]{6}[0-9LMNPQRSTUV]{2}[A-EHLMPR-T][0-9LMNPQRSTUV]{2}[A-Z][0-9LMNPQRSTUV]{3}[A-Z]$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_codice_fiscale_key' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_codice_fiscale_key UNIQUE (codice_fiscale);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_codice_fiscale_len_chk' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_codice_fiscale_len_chk CHECK (txt_ok(codice_fiscale, 16));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_cognome_len_chk' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_cognome_len_chk CHECK (txt_ok(cognome, 60));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_comune_len_chk' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_comune_len_chk CHECK (txt_ok(comune, 100));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_indirizzo_len_chk' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_indirizzo_len_chk CHECK (txt_ok(indirizzo, 200));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_luogo_nascita_len_chk' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_luogo_nascita_len_chk CHECK (txt_ok(luogo_nascita, 100));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_motivo_uscita_len_chk' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_motivo_uscita_len_chk CHECK (txt_ok(motivo_uscita, 300));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_nome_len_chk' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_nome_len_chk CHECK (txt_ok(nome, 60));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_numero_tessera_key' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_numero_tessera_key UNIQUE (numero_tessera);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_numero_tessera_len_chk' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_numero_tessera_len_chk CHECK (txt_ok(numero_tessera, 30));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_pkey' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_provincia_check' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_provincia_check CHECK (((provincia IS NULL) OR (provincia ~ '^[A-Z]{2}$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_provincia_len_chk' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_provincia_len_chk CHECK (txt_ok(provincia, 2));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_stato_quote_check' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_stato_quote_check CHECK ((stato_quote = ANY (ARRAY['in_regola'::text, 'non_in_regola'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_volontari_assicurazione_len_chk' and conrelid='public.libro_volontari'::regclass) then
  alter table public.libro_volontari add constraint libro_volontari_assicurazione_len_chk CHECK (txt_ok(assicurazione, 200));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_volontari_attivita_len_chk' and conrelid='public.libro_volontari'::regclass) then
  alter table public.libro_volontari add constraint libro_volontari_attivita_len_chk CHECK (txt_ok(attivita, 300));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_volontari_codice_fiscale_check' and conrelid='public.libro_volontari'::regclass) then
  alter table public.libro_volontari add constraint libro_volontari_codice_fiscale_check CHECK (((codice_fiscale IS NULL) OR (codice_fiscale ~ '^[A-Z]{6}[0-9LMNPQRSTUV]{2}[A-EHLMPR-T][0-9LMNPQRSTUV]{2}[A-Z][0-9LMNPQRSTUV]{3}[A-Z]$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_volontari_codice_fiscale_key' and conrelid='public.libro_volontari'::regclass) then
  alter table public.libro_volontari add constraint libro_volontari_codice_fiscale_key UNIQUE (codice_fiscale);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_volontari_codice_fiscale_len_chk' and conrelid='public.libro_volontari'::regclass) then
  alter table public.libro_volontari add constraint libro_volontari_codice_fiscale_len_chk CHECK (txt_ok(codice_fiscale, 16));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_volontari_cognome_len_chk' and conrelid='public.libro_volontari'::regclass) then
  alter table public.libro_volontari add constraint libro_volontari_cognome_len_chk CHECK (txt_ok(cognome, 60));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_volontari_nome_len_chk' and conrelid='public.libro_volontari'::regclass) then
  alter table public.libro_volontari add constraint libro_volontari_nome_len_chk CHECK (txt_ok(nome, 60));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_volontari_pkey' and conrelid='public.libro_volontari'::regclass) then
  alter table public.libro_volontari add constraint libro_volontari_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='member_codes_code_key' and conrelid='public.member_codes'::regclass) then
  alter table public.member_codes add constraint member_codes_code_key UNIQUE (code);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='member_codes_pkey' and conrelid='public.member_codes'::regclass) then
  alter table public.member_codes add constraint member_codes_pkey PRIMARY KEY (member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='member_profile_gioco_pkey' and conrelid='public.member_profile_gioco'::regclass) then
  alter table public.member_profile_gioco add constraint member_profile_gioco_pkey PRIMARY KEY (member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='mpg_frequenza_chk' and conrelid='public.member_profile_gioco'::regclass) then
  alter table public.member_profile_gioco add constraint mpg_frequenza_chk CHECK ((frequenza = ANY (ARRAY['raro'::text, 'spesso'::text, 'vet'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='mpg_giochi_chk' and conrelid='public.member_profile_gioco'::regclass) then
  alter table public.member_profile_gioco add constraint mpg_giochi_chk CHECK (pg_valid_game_ids(giochi_conosciuti));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='mpg_preferenza_chk' and conrelid='public.member_profile_gioco'::regclass) then
  alter table public.member_profile_gioco add constraint mpg_preferenza_chk CHECK ((preferenza = ANY (ARRAY['strat'::text, 'mix'::text, 'luck'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_avatar_len_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_avatar_len_chk CHECK (txt_ok(avatar, 16));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_cognome_len_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_cognome_len_chk CHECK (txt_ok(cognome, 60));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_color_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_color_chk CHECK (((color IS NULL) OR (color ~ '^#[0-9a-fA-F]{6}$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_fav_game_id_len_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_fav_game_id_len_chk CHECK (txt_ok(fav_game_id, 64));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_id_fmt_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_id_fmt_chk CHECK ((id ~ '^[A-Za-z0-9_-]{1,64}$'::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_nome_len_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_nome_len_chk CHECK (txt_ok(nome, 60));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_nome_nonempty_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_nome_nonempty_chk CHECK ((btrim(nome) <> ''::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_photo_path_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_photo_path_chk CHECK (((photo_url IS NULL) OR ((user_id IS NOT NULL) AND (char_length(photo_url) <= 120) AND (photo_url ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/avatar(-[a-z0-9]{6,20})?\.(webp|jpg|jpeg|png)$'::text) AND (split_part(photo_url, '/'::text, 1) = (user_id)::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_pkey' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_soprannome_len_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_soprannome_len_chk CHECK (txt_ok(soprannome, 40));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_sospeso_nota_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_sospeso_nota_chk CHECK (((sospeso_nota IS NULL) OR ((char_length(sospeso_nota) >= 1) AND (char_length(sospeso_nota) <= 300))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_tessera_len_chk' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_tessera_len_chk CHECK (((tessera IS NULL) OR ((char_length(btrim(tessera)) >= 1) AND (char_length(btrim(tessera)) <= 30))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_user_id_key' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_user_id_key UNIQUE (user_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='moderators_email_len_chk' and conrelid='public.moderators'::regclass) then
  alter table public.moderators add constraint moderators_email_len_chk CHECK (txt_ok(email, 254));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='moderators_pkey' and conrelid='public.moderators'::regclass) then
  alter table public.moderators add constraint moderators_pkey PRIMARY KEY (email);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_duration_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_duration_chk CHECK (((duration IS NULL) OR ((duration >= 1) AND (duration <= 1440))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_evening_len_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_evening_len_chk CHECK (txt_ok(evening, 20));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_explained_member_id_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_explained_member_id_chk CHECK (((explained_member_id IS NULL) OR (explained_member_id ~ '^[A-Za-z0-9_-]{1,64}$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_game_name_len' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_game_name_len CHECK (((game_name IS NULL) OR ((char_length(game_name) >= 1) AND (char_length(game_name) <= 100) AND (game_name !~ '[<>]'::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_gdr_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_gdr_chk CHECK (plays_gdr_ok(gdr));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_id_fmt_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_id_fmt_chk CHECK ((id ~ '^[A-Za-z0-9_-]{1,64}$'::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_note_len_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_note_len_chk CHECK (txt_ok(note, 1000));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_pkey' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_play_kind_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_play_kind_chk CHECK (((play_kind IS NULL) OR (play_kind = ANY (ARRAY['board'::text, 'gdr'::text, 'war'::text, 'custom'::text]))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_players_extra_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_players_extra_chk CHECK (plays_players_ok(players));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_players_size_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_players_size_chk CHECK (((players IS NULL) OR ((jsonb_typeof(players) = 'array'::text) AND (length((players)::text) <= 20000))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_scenario_len_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_scenario_len_chk CHECK (txt_ok(scenario, 100));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_scores_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_scores_chk CHECK (plays_scores_ok(players));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_scoring_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_scoring_chk CHECK ((scoring = ANY (ARRAY['points'::text, 'winloss'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_title_chk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_title_chk CHECK ((((COALESCE(play_kind, 'board'::text) = 'board'::text) AND (game_id IS NOT NULL)) OR ((COALESCE(play_kind, 'board'::text) <> 'board'::text) AND (((char_length(btrim(COALESCE(game_name, ''::text))) >= 1) AND (char_length(btrim(COALESCE(game_name, ''::text))) <= 100)) OR ((char_length(btrim(COALESCE(versione, ''::text))) >= 1) AND (char_length(btrim(COALESCE(versione, ''::text))) <= 60))))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_versione_len' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_versione_len CHECK (((versione IS NULL) OR ((char_length(versione) >= 1) AND (char_length(versione) <= 60) AND (versione !~ '[<>]'::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_badge_grant_icon_check' and conrelid='public.poll_badge_grant'::regclass) then
  alter table public.poll_badge_grant add constraint poll_badge_grant_icon_check CHECK (((char_length(icon) >= 1) AND (char_length(icon) <= 16)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_badge_grant_name_check' and conrelid='public.poll_badge_grant'::regclass) then
  alter table public.poll_badge_grant add constraint poll_badge_grant_name_check CHECK (((char_length(name) >= 1) AND (char_length(name) <= 40)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_badge_grant_pkey' and conrelid='public.poll_badge_grant'::regclass) then
  alter table public.poll_badge_grant add constraint poll_badge_grant_pkey PRIMARY KEY (poll_id, member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_ballots_pkey' and conrelid='public.poll_ballots'::regclass) then
  alter table public.poll_ballots add constraint poll_ballots_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_notices_kind_check' and conrelid='public.poll_notices'::regclass) then
  alter table public.poll_notices add constraint poll_notices_kind_check CHECK ((kind = ANY (ARRAY['uscita'::text, 'promemoria'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_notices_pkey' and conrelid='public.poll_notices'::regclass) then
  alter table public.poll_notices add constraint poll_notices_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_notices_poll_id_member_id_kind_key' and conrelid='public.poll_notices'::regclass) then
  alter table public.poll_notices add constraint poll_notices_poll_id_member_id_kind_key UNIQUE (poll_id, member_id, kind);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_options_bgg_chk' and conrelid='public.poll_options'::regclass) then
  alter table public.poll_options add constraint poll_options_bgg_chk CHECK (((bgg_id IS NULL) OR ((bgg_id >= 1) AND (bgg_id <= 99999999))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_options_label_chk' and conrelid='public.poll_options'::regclass) then
  alter table public.poll_options add constraint poll_options_label_chk CHECK (((char_length(btrim(label)) >= 1) AND (char_length(btrim(label)) <= 80)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_options_pkey' and conrelid='public.poll_options'::regclass) then
  alter table public.poll_options add constraint poll_options_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_options_thumb_chk' and conrelid='public.poll_options'::regclass) then
  alter table public.poll_options add constraint poll_options_thumb_chk CHECK (((thumb IS NULL) OR ((char_length(thumb) <= 400) AND (thumb ~ '^https://cf\.geekdo-images\.com/[A-Za-z0-9_./%=:()-]+$'::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_participants_pkey' and conrelid='public.poll_participants'::regclass) then
  alter table public.poll_participants add constraint poll_participants_pkey PRIMARY KEY (poll_id, member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_xp_grant_pkey' and conrelid='public.poll_xp_grant'::regclass) then
  alter table public.poll_xp_grant add constraint poll_xp_grant_pkey PRIMARY KEY (poll_id, member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_xp_grant_xp_check' and conrelid='public.poll_xp_grant'::regclass) then
  alter table public.poll_xp_grant add constraint poll_xp_grant_xp_check CHECK (((xp >= 1) AND (xp <= 50)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_badge_icon_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_badge_icon_chk CHECK (((badge_icon IS NULL) OR ((char_length(badge_icon) >= 1) AND (char_length(badge_icon) <= 16))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_badge_name_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_badge_name_chk CHECK (((badge_name IS NULL) OR ((char_length(badge_name) >= 1) AND (char_length(badge_name) <= 40))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_help_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_help_chk CHECK (((help IS NULL) OR (char_length(help) <= 280)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_max_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_max_chk CHECK (((max_choices >= 1) AND (max_choices <= 8)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_pkey' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_remind_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_remind_chk CHECK (((remind_hours >= 0) AND (remind_hours <= 168)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_status_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_status_chk CHECK ((status = ANY (ARRAY['bozza'::text, 'aperto'::text, 'chiuso'::text, 'archiviato'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_title_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_title_chk CHECK (((char_length(btrim(title)) >= 1) AND (char_length(btrim(title)) <= 80)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_typ_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_typ_chk CHECK ((typ = ANY (ARRAY['singola'::text, 'multipla'::text, 'date'::text, 'gioco'::text, 'voto'::text, 'classifica'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_vis_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_vis_chk CHECK ((results_vis = ANY (ARRAY['subito'::text, 'dopo_voto'::text, 'chiusura'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_xp_chk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_xp_chk CHECK (((xp >= 0) AND (xp <= 50)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='privacy_consents_pkey' and conrelid='public.privacy_consents'::regclass) then
  alter table public.privacy_consents add constraint privacy_consents_pkey PRIMARY KEY (user_id, version);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='privacy_consents_version_ok' and conrelid='public.privacy_consents'::regclass) then
  alter table public.privacy_consents add constraint privacy_consents_version_ok CHECK ((version ~ '^[A-Za-z0-9._-]{1,20}$'::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_avatar_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_avatar_chk CHECK (((cardinality(avatar_sbloccati) <= 8) AND ((cardinality(avatar_sbloccati) = 0) OR (avatar_sbloccati <@ ARRAY['custode-arco'::text, 'esploratore-e'::text, 're-dei-meeple'::text, 'inventore'::text, 'golem-dadi'::text, 'cartografa'::text, 'cavaliere'::text, 'maga'::text, 'ladra'::text, 'drago'::text, 'pirata'::text, 'alchimista'::text, 'base-meeple-navy'::text, 'base-meeple-oro'::text, 'base-meeple-teal'::text]))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_colore_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_colore_chk CHECK (((colore_nome IS NULL) OR (colore_nome ~ '^#[0-9a-fA-F]{6}$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_cornice_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_cornice_chk CHECK (((cornice IS NULL) OR (cornice = ANY (ARRAY['oro'::text, 'navy'::text, 'doppio'::text, 'alloro'::text]))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_icona_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_icona_chk CHECK (((icona IS NULL) OR (icona ~ '^[a-z0-9-]{2,40}$'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_id_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_id_chk CHECK ((id ~ '^[a-z0-9-]{2,40}$'::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_modo_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_modo_chk CHECK ((modo = ANY (ARRAY['manuale'::text, 'tessera_entro'::text, 'ruolo'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_nome_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_nome_chk CHECK (((char_length(btrim(nome)) >= 2) AND (char_length(btrim(nome)) <= 60)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_pkey' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_priorita_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_priorita_chk CHECK (((priorita >= 0) AND (priorita <= 1000)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_sfondo_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_sfondo_chk CHECK (((sfondo IS NULL) OR (sfondo = ANY (ARRAY['navy-gold'::text, 'navy'::text, 'gold'::text, 'teal'::text, 'verde'::text, 'bordeaux'::text, 'viola'::text]))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='ricompense_titolo_chk' and conrelid='public.ricompense'::regclass) then
  alter table public.ricompense add constraint ricompense_titolo_chk CHECK (((titolo IS NULL) OR ((char_length(btrim(titolo)) >= 1) AND (char_length(btrim(titolo)) <= 60))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='serata_presenze_giorno_chk' and conrelid='public.serata_presenze'::regclass) then
  alter table public.serata_presenze add constraint serata_presenze_giorno_chk CHECK (((giorno >= '2026-01-01'::date) AND (giorno <= '2100-01-01'::date)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='serata_presenze_pkey' and conrelid='public.serata_presenze'::regclass) then
  alter table public.serata_presenze add constraint serata_presenze_pkey PRIMARY KEY (giorno, member_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='sfide_members_chk' and conrelid='public.sfide'::regclass) then
  alter table public.sfide add constraint sfide_members_chk CHECK (sf_valid_ids(member_ids, 2, 20));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='sfide_pkey' and conrelid='public.sfide'::regclass) then
  alter table public.sfide add constraint sfide_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='sfide_pron_chk' and conrelid='public.sfide'::regclass) then
  alter table public.sfide add constraint sfide_pron_chk CHECK ((jsonb_typeof(pronostico) = 'object'::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='sfide_proposti_chk' and conrelid='public.sfide'::regclass) then
  alter table public.sfide add constraint sfide_proposti_chk CHECK (sf_valid_ids(proposti, 1, 3));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='sfide_scelto_chk' and conrelid='public.sfide'::regclass) then
  alter table public.sfide add constraint sfide_scelto_chk CHECK (((scelto IS NULL) OR (scelto = ANY (proposti))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='socio_rc_scelte_tipo_chk' and conrelid='public.socio_ricompensa_scelte'::regclass) then
  alter table public.socio_ricompensa_scelte add constraint socio_rc_scelte_tipo_chk CHECK ((tipo = ANY (ARRAY['titolo'::text, 'colore'::text, 'icona'::text, 'cornice'::text, 'sfondo'::text, 'avatar'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='socio_ricompensa_scelte_pkey' and conrelid='public.socio_ricompensa_scelte'::regclass) then
  alter table public.socio_ricompensa_scelte add constraint socio_ricompensa_scelte_pkey PRIMARY KEY (member_id, tipo);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='socio_ricompense_pkey' and conrelid='public.socio_ricompense'::regclass) then
  alter table public.socio_ricompense add constraint socio_ricompense_pkey PRIMARY KEY (member_id, ricompensa_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='table_type_caps_capacity_check' and conrelid='public.table_type_caps'::regclass) then
  alter table public.table_type_caps add constraint table_type_caps_capacity_check CHECK (((capacity >= 0) AND (capacity <= 100)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='table_type_caps_pkey' and conrelid='public.table_type_caps'::regclass) then
  alter table public.table_type_caps add constraint table_type_caps_pkey PRIMARY KEY (date, type_id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='table_types_capacity_default_check' and conrelid='public.table_types'::regclass) then
  alter table public.table_types add constraint table_types_capacity_default_check CHECK (((capacity_default >= 0) AND (capacity_default <= 100)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='table_types_icona_check' and conrelid='public.table_types'::regclass) then
  alter table public.table_types add constraint table_types_icona_check CHECK (((char_length(icona) >= 1) AND (char_length(icona) <= 8)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='table_types_id_check' and conrelid='public.table_types'::regclass) then
  alter table public.table_types add constraint table_types_id_check CHECK ((id ~ '^[a-z0-9_]{2,32}$'::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='table_types_kind_check' and conrelid='public.table_types'::regclass) then
  alter table public.table_types add constraint table_types_kind_check CHECK ((kind = ANY (ARRAY['board'::text, 'gdr'::text, 'war'::text, 'custom'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='table_types_nome_check' and conrelid='public.table_types'::regclass) then
  alter table public.table_types add constraint table_types_nome_check CHECK (((char_length(btrim(nome)) >= 2) AND (char_length(btrim(nome)) <= 40) AND (nome !~ '[<>]'::text)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='table_types_pkey' and conrelid='public.table_types'::regclass) then
  alter table public.table_types add constraint table_types_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_evening_len_chk' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_evening_len_chk CHECK (txt_ok(evening, 20));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_game_name_len' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_game_name_len CHECK (((game_name IS NULL) OR ((char_length(game_name) >= 1) AND (char_length(game_name) <= 100) AND (game_name !~ '[<>]'::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_id_fmt_chk' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_id_fmt_chk CHECK ((id ~ '^[A-Za-z0-9_-]{1,64}$'::text));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_master_name_len' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_master_name_len CHECK (((master_name IS NULL) OR ((char_length(master_name) >= 1) AND (char_length(master_name) <= 60) AND (master_name !~ '[<>]'::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_note_len_chk' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_note_len_chk CHECK (txt_ok(note, 300));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_pkey' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_pkey PRIMARY KEY (id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_players_size_chk' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_players_size_chk CHECK (((players IS NULL) OR ((jsonb_typeof(players) = 'array'::text) AND (length((players)::text) <= 20000))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_seats_chk' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_seats_chk CHECK (((seats >= 1) AND (seats <= 100)));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_start_time_len_chk' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_start_time_len_chk CHECK (txt_ok(start_time, 5));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_status_check' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_status_check CHECK ((status = ANY (ARRAY['open'::text, 'closed'::text])));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_versione_len' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_versione_len CHECK (((versione IS NULL) OR ((char_length(versione) >= 1) AND (char_length(versione) <= 60) AND (versione !~ '[<>]'::text))));
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='antero_albo_meccanica_id_fkey' and conrelid='public.antero_albo'::regclass) then
  alter table public.antero_albo add constraint antero_albo_meccanica_id_fkey FOREIGN KEY (meccanica_id) REFERENCES antero_meccaniche(id) ON DELETE SET NULL;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_finale_coppa_id_fkey' and conrelid='public.coppa_finale'::regclass) then
  alter table public.coppa_finale add constraint coppa_finale_coppa_id_fkey FOREIGN KEY (coppa_id) REFERENCES coppe(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_finale_member_id_fkey' and conrelid='public.coppa_finale'::regclass) then
  alter table public.coppa_finale add constraint coppa_finale_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_incontri_a_fkey' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint coppa_incontri_a_fkey FOREIGN KEY (a) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_incontri_b_fkey' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint coppa_incontri_b_fkey FOREIGN KEY (b) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_incontri_coppa_id_fkey' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint coppa_incontri_coppa_id_fkey FOREIGN KEY (coppa_id) REFERENCES coppe(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_incontri_game_id_fkey' and conrelid='public.coppa_incontri'::regclass) then
  alter table public.coppa_incontri add constraint coppa_incontri_game_id_fkey FOREIGN KEY (game_id) REFERENCES games(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_iscritti_coppa_id_fkey' and conrelid='public.coppa_iscritti'::regclass) then
  alter table public.coppa_iscritti add constraint coppa_iscritti_coppa_id_fkey FOREIGN KEY (coppa_id) REFERENCES coppe(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_iscritti_member_id_fkey' and conrelid='public.coppa_iscritti'::regclass) then
  alter table public.coppa_iscritti add constraint coppa_iscritti_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_tavoli_coppa_id_fkey' and conrelid='public.coppa_tavoli'::regclass) then
  alter table public.coppa_tavoli add constraint coppa_tavoli_coppa_id_fkey FOREIGN KEY (coppa_id) REFERENCES coppe(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppa_tavoli_game_id_fkey' and conrelid='public.coppa_tavoli'::regclass) then
  alter table public.coppa_tavoli add constraint coppa_tavoli_game_id_fkey FOREIGN KEY (game_id) REFERENCES games(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='coppe_campione_fkey' and conrelid='public.coppe'::regclass) then
  alter table public.coppe add constraint coppe_campione_fkey FOREIGN KEY (campione) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_game_id_fkey' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_game_id_fkey FOREIGN KEY (game_id) REFERENCES games(id) ON DELETE SET NULL;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_proposto_da_fkey' and conrelid='public.desideri'::regclass) then
  alter table public.desideri add constraint desideri_proposto_da_fkey FOREIGN KEY (proposto_da) REFERENCES members(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='dp_vinc' and conrelid='public.desideri_periodi'::regclass) then
  alter table public.desideri_periodi add constraint dp_vinc FOREIGN KEY (vincitore) REFERENCES desideri(id) ON DELETE SET NULL;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_spiego_desiderio_id_fkey' and conrelid='public.desideri_spiego'::regclass) then
  alter table public.desideri_spiego add constraint desideri_spiego_desiderio_id_fkey FOREIGN KEY (desiderio_id) REFERENCES desideri(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_spiego_member_id_fkey' and conrelid='public.desideri_spiego'::regclass) then
  alter table public.desideri_spiego add constraint desideri_spiego_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_voti_desiderio_id_fkey' and conrelid='public.desideri_voti'::regclass) then
  alter table public.desideri_voti add constraint desideri_voti_desiderio_id_fkey FOREIGN KEY (desiderio_id) REFERENCES desideri(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_voti_member_id_fkey' and conrelid='public.desideri_voti'::regclass) then
  alter table public.desideri_voti add constraint desideri_voti_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='desideri_voti_periodo_id_fkey' and conrelid='public.desideri_voti'::regclass) then
  alter table public.desideri_voti add constraint desideri_voti_periodo_id_fkey FOREIGN KEY (periodo_id) REFERENCES desideri_periodi(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_evento_id_fkey' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_evento_id_fkey FOREIGN KEY (evento_id) REFERENCES eventi(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='evento_pren_member_id_fkey' and conrelid='public.evento_pren'::regclass) then
  alter table public.evento_pren add constraint evento_pren_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE SET NULL;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_meta_game_id_fkey' and conrelid='public.game_meta'::regclass) then
  alter table public.game_meta add constraint game_meta_game_id_fkey FOREIGN KEY (game_id) REFERENCES games(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_ratings_game_id_fkey' and conrelid='public.game_ratings'::regclass) then
  alter table public.game_ratings add constraint game_ratings_game_id_fkey FOREIGN KEY (game_id) REFERENCES games(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='game_ratings_member_id_fkey' and conrelid='public.game_ratings'::regclass) then
  alter table public.game_ratings add constraint game_ratings_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_quote_socio_id_fkey' and conrelid='public.libro_quote'::regclass) then
  alter table public.libro_quote add constraint libro_quote_socio_id_fkey FOREIGN KEY (socio_id) REFERENCES libro_soci(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_soci_member_id_fkey' and conrelid='public.libro_soci'::regclass) then
  alter table public.libro_soci add constraint libro_soci_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE SET NULL;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='libro_volontari_socio_id_fkey' and conrelid='public.libro_volontari'::regclass) then
  alter table public.libro_volontari add constraint libro_volontari_socio_id_fkey FOREIGN KEY (socio_id) REFERENCES libro_soci(id) ON DELETE SET NULL;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='member_codes_member_id_fkey' and conrelid='public.member_codes'::regclass) then
  alter table public.member_codes add constraint member_codes_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON UPDATE CASCADE ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='member_profile_gioco_member_id_fkey' and conrelid='public.member_profile_gioco'::regclass) then
  alter table public.member_profile_gioco add constraint member_profile_gioco_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='members_user_id_fkey' and conrelid='public.members'::regclass) then
  alter table public.members add constraint members_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_game_id_fkey' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_game_id_fkey FOREIGN KEY (game_id) REFERENCES games(id) ON UPDATE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_sfida_id_fkey' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_sfida_id_fkey FOREIGN KEY (sfida_id) REFERENCES sfide(id) ON DELETE SET NULL;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='plays_type_fk' and conrelid='public.plays'::regclass) then
  alter table public.plays add constraint plays_type_fk FOREIGN KEY (type_id) REFERENCES table_types(id) ON UPDATE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_badge_grant_member_id_fkey' and conrelid='public.poll_badge_grant'::regclass) then
  alter table public.poll_badge_grant add constraint poll_badge_grant_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_badge_grant_poll_id_fkey' and conrelid='public.poll_badge_grant'::regclass) then
  alter table public.poll_badge_grant add constraint poll_badge_grant_poll_id_fkey FOREIGN KEY (poll_id) REFERENCES polls(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_ballots_member_id_fkey' and conrelid='public.poll_ballots'::regclass) then
  alter table public.poll_ballots add constraint poll_ballots_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_ballots_poll_id_fkey' and conrelid='public.poll_ballots'::regclass) then
  alter table public.poll_ballots add constraint poll_ballots_poll_id_fkey FOREIGN KEY (poll_id) REFERENCES polls(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_notices_member_id_fkey' and conrelid='public.poll_notices'::regclass) then
  alter table public.poll_notices add constraint poll_notices_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_notices_poll_id_fkey' and conrelid='public.poll_notices'::regclass) then
  alter table public.poll_notices add constraint poll_notices_poll_id_fkey FOREIGN KEY (poll_id) REFERENCES polls(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_options_added_by_fkey' and conrelid='public.poll_options'::regclass) then
  alter table public.poll_options add constraint poll_options_added_by_fkey FOREIGN KEY (added_by) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_options_poll_id_fkey' and conrelid='public.poll_options'::regclass) then
  alter table public.poll_options add constraint poll_options_poll_id_fkey FOREIGN KEY (poll_id) REFERENCES polls(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_participants_member_id_fkey' and conrelid='public.poll_participants'::regclass) then
  alter table public.poll_participants add constraint poll_participants_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_participants_poll_id_fkey' and conrelid='public.poll_participants'::regclass) then
  alter table public.poll_participants add constraint poll_participants_poll_id_fkey FOREIGN KEY (poll_id) REFERENCES polls(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_xp_grant_member_id_fkey' and conrelid='public.poll_xp_grant'::regclass) then
  alter table public.poll_xp_grant add constraint poll_xp_grant_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='poll_xp_grant_poll_id_fkey' and conrelid='public.poll_xp_grant'::regclass) then
  alter table public.poll_xp_grant add constraint poll_xp_grant_poll_id_fkey FOREIGN KEY (poll_id) REFERENCES polls(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='polls_created_by_fk' and conrelid='public.polls'::regclass) then
  alter table public.polls add constraint polls_created_by_fk FOREIGN KEY (created_by) REFERENCES members(id);
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='serata_presenze_member_id_fkey' and conrelid='public.serata_presenze'::regclass) then
  alter table public.serata_presenze add constraint serata_presenze_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='socio_ricompensa_scelte_member_id_fkey' and conrelid='public.socio_ricompensa_scelte'::regclass) then
  alter table public.socio_ricompensa_scelte add constraint socio_ricompensa_scelte_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='socio_ricompensa_scelte_ricompensa_id_fkey' and conrelid='public.socio_ricompensa_scelte'::regclass) then
  alter table public.socio_ricompensa_scelte add constraint socio_ricompensa_scelte_ricompensa_id_fkey FOREIGN KEY (ricompensa_id) REFERENCES ricompense(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='socio_ricompense_member_id_fkey' and conrelid='public.socio_ricompense'::regclass) then
  alter table public.socio_ricompense add constraint socio_ricompense_member_id_fkey FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='socio_ricompense_ricompensa_id_fkey' and conrelid='public.socio_ricompense'::regclass) then
  alter table public.socio_ricompense add constraint socio_ricompense_ricompensa_id_fkey FOREIGN KEY (ricompensa_id) REFERENCES ricompense(id) ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='table_type_caps_type_id_fkey' and conrelid='public.table_type_caps'::regclass) then
  alter table public.table_type_caps add constraint table_type_caps_type_id_fkey FOREIGN KEY (type_id) REFERENCES table_types(id) ON UPDATE CASCADE ON DELETE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_game_id_fkey' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_game_id_fkey FOREIGN KEY (game_id) REFERENCES games(id) ON UPDATE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_host_id_fkey' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_host_id_fkey FOREIGN KEY (host_id) REFERENCES members(id) ON UPDATE CASCADE;
end if; end $i$;
do $i$ begin if not exists (select 1 from pg_constraint where conname='tables_type_fk' and conrelid='public.tables'::regclass) then
  alter table public.tables add constraint tables_type_fk FOREIGN KEY (type_id) REFERENCES table_types(id) ON UPDATE CASCADE;
end if; end $i$;

-- ---- indici ----
create index if not exists antero_albo_created_idx ON public.antero_albo USING btree (created_at DESC);
create unique index if not exists antero_meccaniche_nome_uq ON public.antero_meccaniche USING btree (lower(nome));
create index if not exists bgg_api_cache_exp ON public.bgg_api_cache USING btree (expires_at);
create unique index if not exists ci_no_rivincita ON public.coppa_incontri USING btree (coppa_id, LEAST(a, b), GREATEST(a, b)) WHERE (b IS NOT NULL);
create unique index if not exists ci_turno_a ON public.coppa_incontri USING btree (coppa_id, turno, a);
create unique index if not exists ci_turno_b ON public.coppa_incontri USING btree (coppa_id, turno, b) WHERE (b IS NOT NULL);
create unique index if not exists ci_un_bye ON public.coppa_incontri USING btree (coppa_id, a) WHERE (b IS NULL);
create index if not exists ct_coppa ON public.coppa_tavoli USING btree (coppa_id, turno);
create unique index if not exists ct_no_tavolo_uguale ON public.coppa_tavoli USING btree (coppa_id, cp_key(membri)) WHERE (cardinality(membri) >= 2);
create unique index if not exists ct_un_bye ON public.coppa_tavoli USING btree (coppa_id, (membri[1])) WHERE (cardinality(membri) = 1);
create unique index if not exists des_bgg_unico ON public.desideri USING btree (bgg_id) WHERE (stato <> 'archiviato'::text);
create unique index if not exists des_una_attiva ON public.desideri USING btree (proposto_da) WHERE (stato = ANY (ARRAY['proposto'::text, 'valutazione'::text, 'ordinato'::text]));
create unique index if not exists dp_uno_aperto ON public.desideri_periodi USING btree ((true)) WHERE (chiuso_at IS NULL);
create unique index if not exists evento_pren_uno ON public.evento_pren USING btree (evento_id, user_id) WHERE (stato = ANY (ARRAY['confermata'::text, 'in_attesa_conferma'::text, 'attesa'::text]));
create index if not exists game_meta_status_idx ON public.game_meta USING btree (status);
create index if not exists game_ratings_game ON public.game_ratings USING btree (game_id);
create unique index if not exists members_tessera_uidx ON public.members USING btree (lower(btrim(tessera))) WHERE ((tessera IS NOT NULL) AND (btrim(tessera) <> ''::text));
create unique index if not exists moderators_user_id_uidx ON public.moderators USING btree (user_id) WHERE (user_id IS NOT NULL);
create unique index if not exists plays_sfida_uq ON public.plays USING btree (sfida_id) WHERE (sfida_id IS NOT NULL);
create index if not exists poll_ballots_poll_idx ON public.poll_ballots USING btree (poll_id);
create index if not exists poll_options_poll_idx ON public.poll_options USING btree (poll_id, sort);
create index if not exists sfide_creator_idx ON public.sfide USING btree (created_by, created_at);

-- ---- Row Level Security ----
alter table public.admins enable row level security;
alter table public.antero_albo enable row level security;
alter table public.antero_meccaniche enable row level security;
alter table public.app_settings enable row level security;
alter table public.bgg_api_cache enable row level security;
alter table public.coppa_finale enable row level security;
alter table public.coppa_incontri enable row level security;
alter table public.coppa_iscritti enable row level security;
alter table public.coppa_tavoli enable row level security;
alter table public.coppe enable row level security;
alter table public.desideri enable row level security;
alter table public.desideri_periodi enable row level security;
alter table public.desideri_spiego enable row level security;
alter table public.desideri_voti enable row level security;
alter table public.eventi enable row level security;
alter table public.evento_audit enable row level security;
alter table public.evento_pren enable row level security;
alter table public.game_meta enable row level security;
alter table public.game_ratings enable row level security;
alter table public.games enable row level security;
alter table public.libro_audit enable row level security;
alter table public.libro_audit force row level security;
alter table public.libro_import_report enable row level security;
alter table public.libro_import_report force row level security;
alter table public.libro_quote enable row level security;
alter table public.libro_quote force row level security;
alter table public.libro_soci enable row level security;
alter table public.libro_soci force row level security;
alter table public.libro_volontari enable row level security;
alter table public.libro_volontari force row level security;
alter table public.member_codes enable row level security;
alter table public.member_profile_gioco enable row level security;
alter table public.members enable row level security;
alter table public.moderators enable row level security;
alter table public.plays enable row level security;
alter table public.poll_badge_grant enable row level security;
alter table public.poll_ballots enable row level security;
alter table public.poll_notices enable row level security;
alter table public.poll_options enable row level security;
alter table public.poll_participants enable row level security;
alter table public.poll_xp_grant enable row level security;
alter table public.polls enable row level security;
alter table public.privacy_consents enable row level security;
alter table public.privacy_consents force row level security;
alter table public.ricompense enable row level security;
alter table public.serata_presenze enable row level security;
alter table public.sfide enable row level security;
alter table public.socio_ricompensa_scelte enable row level security;
alter table public.socio_ricompense enable row level security;
alter table public.table_type_caps enable row level security;
alter table public.table_types enable row level security;
alter table public.tables enable row level security;

-- ---- trigger ----
drop trigger if exists pergioco_signup_check on auth.users;
CREATE TRIGGER pergioco_signup_check BEFORE INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.signup_check_code();
drop trigger if exists pergioco_signup_link on auth.users;
CREATE TRIGGER pergioco_signup_link AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.signup_link_member();
drop trigger if exists pergioco_strip_code on auth.users;
CREATE TRIGGER pergioco_strip_code BEFORE UPDATE ON auth.users FOR EACH ROW EXECUTE FUNCTION public.strip_signup_code();
drop trigger if exists admins_guard_super on public.admins;
CREATE TRIGGER admins_guard_super BEFORE DELETE OR UPDATE ON public.admins FOR EACH ROW EXECUTE FUNCTION public.admins_guard_super();
drop trigger if exists antero_albo_fill on public.antero_albo;
CREATE TRIGGER antero_albo_fill BEFORE INSERT ON public.antero_albo FOR EACH ROW EXECUTE FUNCTION public.antero_albo_fill();
drop trigger if exists antero_albo_trim on public.antero_albo;
CREATE TRIGGER antero_albo_trim AFTER INSERT ON public.antero_albo FOR EACH STATEMENT EXECUTE FUNCTION public.antero_albo_trim();
drop trigger if exists antero_mecc_norm on public.antero_meccaniche;
CREATE TRIGGER antero_mecc_norm BEFORE INSERT OR UPDATE ON public.antero_meccaniche FOR EACH ROW EXECUTE FUNCTION public.antero_mecc_norm();
drop trigger if exists privacy_settings_guard on public.app_settings;
CREATE TRIGGER privacy_settings_guard BEFORE INSERT OR DELETE OR UPDATE ON public.app_settings FOR EACH ROW EXECUTE FUNCTION public.privacy_settings_guard();
drop trigger if exists cp_incontro_chk on public.coppa_incontri;
CREATE TRIGGER cp_incontro_chk BEFORE INSERT OR UPDATE OF a, b, game_id ON public.coppa_incontri FOR EACH ROW EXECUTE FUNCTION public.cp_incontro_chk();
drop trigger if exists cp_tavolo_chk on public.coppa_tavoli;
CREATE TRIGGER cp_tavolo_chk BEFORE INSERT OR UPDATE OF membri, game_id ON public.coppa_tavoli FOR EACH ROW EXECUTE FUNCTION public.cp_tavolo_chk();
drop trigger if exists eventi_guard on public.eventi;
CREATE TRIGGER eventi_guard BEFORE INSERT OR UPDATE ON public.eventi FOR EACH ROW EXECUTE FUNCTION public.eventi_guard();
drop trigger if exists eventi_ospiti_sync on public.eventi;
CREATE TRIGGER eventi_ospiti_sync BEFORE INSERT OR UPDATE ON public.eventi FOR EACH ROW EXECUTE FUNCTION public.eventi_ospiti_sync();
drop trigger if exists ev_pren_trg on public.evento_pren;
CREATE TRIGGER ev_pren_trg AFTER UPDATE OF stato ON public.evento_pren FOR EACH ROW EXECUTE FUNCTION public.ev_pren_trg();
drop trigger if exists evento_pren_ospiti_sync on public.evento_pren;
CREATE TRIGGER evento_pren_ospiti_sync BEFORE INSERT ON public.evento_pren FOR EACH ROW EXECUTE FUNCTION public.evento_pren_ospiti_sync();
drop trigger if exists game_meta_check on public.game_meta;
CREATE TRIGGER game_meta_check BEFORE INSERT OR UPDATE ON public.game_meta FOR EACH ROW EXECUTE FUNCTION public.game_meta_check();
drop trigger if exists game_meta_on_game on public.games;
CREATE TRIGGER game_meta_on_game AFTER INSERT OR UPDATE OF bgg_id ON public.games FOR EACH ROW EXECUTE FUNCTION public.game_meta_on_game();
drop trigger if exists libro_quote_audit on public.libro_quote;
CREATE TRIGGER libro_quote_audit BEFORE INSERT OR DELETE OR UPDATE ON public.libro_quote FOR EACH ROW EXECUTE FUNCTION public.libro_audit_trg();
drop trigger if exists libro_soci_assign_tessera on public.libro_soci;
CREATE TRIGGER libro_soci_assign_tessera BEFORE INSERT OR UPDATE ON public.libro_soci FOR EACH ROW EXECUTE FUNCTION public.libro_soci_assign_tessera();
drop trigger if exists libro_soci_audit on public.libro_soci;
CREATE TRIGGER libro_soci_audit BEFORE INSERT OR DELETE OR UPDATE ON public.libro_soci FOR EACH ROW EXECUTE FUNCTION public.libro_audit_trg();
drop trigger if exists libro_soci_link on public.libro_soci;
CREATE TRIGGER libro_soci_link BEFORE INSERT OR UPDATE ON public.libro_soci FOR EACH ROW EXECUTE FUNCTION public.libro_soci_link();
drop trigger if exists libro_volontari_audit on public.libro_volontari;
CREATE TRIGGER libro_volontari_audit BEFORE INSERT OR DELETE OR UPDATE ON public.libro_volontari FOR EACH ROW EXECUTE FUNCTION public.libro_audit_trg();
drop trigger if exists mpg_stamp on public.member_profile_gioco;
CREATE TRIGGER mpg_stamp BEFORE INSERT OR UPDATE ON public.member_profile_gioco FOR EACH ROW EXECUTE FUNCTION public.mpg_stamp();
drop trigger if exists members_no_dup_trg on public.members;
CREATE TRIGGER members_no_dup_trg BEFORE INSERT OR UPDATE OF nome, cognome ON public.members FOR EACH ROW EXECUTE FUNCTION public.members_no_dup_trg();
drop trigger if exists members_photo_off on public.members;
CREATE TRIGGER members_photo_off BEFORE UPDATE ON public.members FOR EACH ROW EXECUTE FUNCTION public.members_photo_off_trg();
drop trigger if exists members_tessera_trg on public.members;
CREATE TRIGGER members_tessera_trg BEFORE INSERT OR UPDATE ON public.members FOR EACH ROW EXECUTE FUNCTION public.members_tessera_trg();
drop trigger if exists aa_plays_sfida on public.plays;
CREATE TRIGGER aa_plays_sfida BEFORE INSERT OR UPDATE ON public.plays FOR EACH ROW EXECUTE FUNCTION public.plays_sfida_check();
drop trigger if exists plays_explained_trg on public.plays;
CREATE TRIGGER plays_explained_trg BEFORE INSERT OR UPDATE ON public.plays FOR EACH ROW EXECUTE FUNCTION public.plays_explained_trg();
drop trigger if exists plays_scoring_trg on public.plays;
CREATE TRIGGER plays_scoring_trg BEFORE INSERT OR UPDATE ON public.plays FOR EACH ROW EXECUTE FUNCTION public.plays_scoring_check();
drop trigger if exists plays_teams_trg on public.plays;
CREATE TRIGGER plays_teams_trg BEFORE INSERT OR UPDATE ON public.plays FOR EACH ROW EXECUTE FUNCTION public.plays_teams_check();
drop trigger if exists zz_plays_evening on public.plays;
CREATE TRIGGER zz_plays_evening BEFORE INSERT OR UPDATE ON public.plays FOR EACH ROW EXECUTE FUNCTION public.evening_from_date();
drop trigger if exists sfide_check on public.sfide;
CREATE TRIGGER sfide_check BEFORE INSERT OR UPDATE ON public.sfide FOR EACH ROW EXECUTE FUNCTION public.sfide_check();
drop trigger if exists trg_rc_past_president on public.socio_ricompense;
CREATE TRIGGER trg_rc_past_president AFTER INSERT ON public.socio_ricompense FOR EACH ROW EXECUTE FUNCTION public.rc_past_president_trg();
drop trigger if exists tables_host_guard on public.tables;
CREATE TRIGGER tables_host_guard BEFORE INSERT OR UPDATE ON public.tables FOR EACH ROW EXECUTE FUNCTION public.tables_host_guard();
drop trigger if exists tables_no_past on public.tables;
CREATE TRIGGER tables_no_past BEFORE INSERT ON public.tables FOR EACH ROW EXECUTE FUNCTION public.tables_no_past();
drop trigger if exists tables_type_guard on public.tables;
CREATE TRIGGER tables_type_guard BEFORE INSERT OR UPDATE ON public.tables FOR EACH ROW EXECUTE FUNCTION public.tables_type_guard();
drop trigger if exists zz_tables_evening on public.tables;
CREATE TRIGGER zz_tables_evening BEFORE INSERT OR UPDATE ON public.tables FOR EACH ROW EXECUTE FUNCTION public.evening_from_date();

-- ---- policy RLS ----
drop policy if exists accesso_non_disattivato on public.admins;
create policy accesso_non_disattivato on public.admins as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists admins_read on public.admins;
create policy admins_read on public.admins as permissive for select to authenticated
  using (is_admin());
drop policy if exists privacy_consenso_del on public.admins;
create policy privacy_consenso_del on public.admins as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.admins;
create policy privacy_consenso_ins on public.admins as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.admins;
create policy privacy_consenso_upd on public.admins as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.antero_albo;
create policy accesso_non_disattivato on public.antero_albo as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists antero_albo_admin on public.antero_albo;
create policy antero_albo_admin on public.antero_albo as permissive for all to authenticated
  using (is_staff())
  with check (is_staff());
drop policy if exists privacy_consenso_del on public.antero_albo;
create policy privacy_consenso_del on public.antero_albo as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.antero_albo;
create policy privacy_consenso_ins on public.antero_albo as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.antero_albo;
create policy privacy_consenso_upd on public.antero_albo as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.antero_meccaniche;
create policy accesso_non_disattivato on public.antero_meccaniche as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists antero_mecc_admin on public.antero_meccaniche;
create policy antero_mecc_admin on public.antero_meccaniche as permissive for all to authenticated
  using (is_staff())
  with check (is_staff());
drop policy if exists antero_mecc_delete on public.antero_meccaniche;
create policy antero_mecc_delete on public.antero_meccaniche as permissive for delete to authenticated
  using (is_staff());
drop policy if exists privacy_consenso_del on public.antero_meccaniche;
create policy privacy_consenso_del on public.antero_meccaniche as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.antero_meccaniche;
create policy privacy_consenso_ins on public.antero_meccaniche as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.antero_meccaniche;
create policy privacy_consenso_upd on public.antero_meccaniche as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.app_settings;
create policy accesso_non_disattivato on public.app_settings as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists app_settings_admin_write on public.app_settings;
create policy app_settings_admin_write on public.app_settings as permissive for all to authenticated
  using (is_admin())
  with check (is_admin());
drop policy if exists app_settings_read on public.app_settings;
create policy app_settings_read on public.app_settings as permissive for select to authenticated
  using (true);
drop policy if exists privacy_consenso_del on public.app_settings;
create policy privacy_consenso_del on public.app_settings as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.app_settings;
create policy privacy_consenso_ins on public.app_settings as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.app_settings;
create policy privacy_consenso_upd on public.app_settings as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.bgg_api_cache;
create policy accesso_non_disattivato on public.bgg_api_cache as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.bgg_api_cache;
create policy privacy_consenso_del on public.bgg_api_cache as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.bgg_api_cache;
create policy privacy_consenso_ins on public.bgg_api_cache as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.bgg_api_cache;
create policy privacy_consenso_upd on public.bgg_api_cache as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.coppa_finale;
create policy accesso_non_disattivato on public.coppa_finale as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists cpf_read on public.coppa_finale;
create policy cpf_read on public.coppa_finale as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM coppe c
  WHERE ((c.id = coppa_finale.coppa_id) AND ((c.stato <> 'bozza'::text) OR is_staff())))));
drop policy if exists privacy_consenso_del on public.coppa_finale;
create policy privacy_consenso_del on public.coppa_finale as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.coppa_finale;
create policy privacy_consenso_ins on public.coppa_finale as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.coppa_finale;
create policy privacy_consenso_upd on public.coppa_finale as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.coppa_incontri;
create policy accesso_non_disattivato on public.coppa_incontri as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists cpm_read on public.coppa_incontri;
create policy cpm_read on public.coppa_incontri as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM coppe c
  WHERE ((c.id = coppa_incontri.coppa_id) AND ((c.stato <> 'bozza'::text) OR is_staff())))));
drop policy if exists privacy_consenso_del on public.coppa_incontri;
create policy privacy_consenso_del on public.coppa_incontri as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.coppa_incontri;
create policy privacy_consenso_ins on public.coppa_incontri as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.coppa_incontri;
create policy privacy_consenso_upd on public.coppa_incontri as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.coppa_iscritti;
create policy accesso_non_disattivato on public.coppa_iscritti as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists cpi_read on public.coppa_iscritti;
create policy cpi_read on public.coppa_iscritti as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM coppe c
  WHERE ((c.id = coppa_iscritti.coppa_id) AND ((c.stato <> 'bozza'::text) OR is_staff())))));
drop policy if exists privacy_consenso_del on public.coppa_iscritti;
create policy privacy_consenso_del on public.coppa_iscritti as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.coppa_iscritti;
create policy privacy_consenso_ins on public.coppa_iscritti as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.coppa_iscritti;
create policy privacy_consenso_upd on public.coppa_iscritti as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.coppa_tavoli;
create policy accesso_non_disattivato on public.coppa_tavoli as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists cpt_read on public.coppa_tavoli;
create policy cpt_read on public.coppa_tavoli as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM coppe c
  WHERE ((c.id = coppa_tavoli.coppa_id) AND ((c.stato <> 'bozza'::text) OR is_staff())))));
drop policy if exists privacy_consenso_del on public.coppa_tavoli;
create policy privacy_consenso_del on public.coppa_tavoli as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.coppa_tavoli;
create policy privacy_consenso_ins on public.coppa_tavoli as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.coppa_tavoli;
create policy privacy_consenso_upd on public.coppa_tavoli as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.coppe;
create policy accesso_non_disattivato on public.coppe as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists coppe_read on public.coppe;
create policy coppe_read on public.coppe as permissive for select to authenticated
  using (((stato <> 'bozza'::text) OR is_staff()));
drop policy if exists privacy_consenso_del on public.coppe;
create policy privacy_consenso_del on public.coppe as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.coppe;
create policy privacy_consenso_ins on public.coppe as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.coppe;
create policy privacy_consenso_upd on public.coppe as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.desideri;
create policy accesso_non_disattivato on public.desideri as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists des_read on public.desideri;
create policy des_read on public.desideri as permissive for select to authenticated
  using (((EXISTS ( SELECT m.id
   FROM members m
  WHERE ((m.user_id = auth.uid()) AND (m.user_id IS NOT NULL) AND m.active))) OR is_staff()));
drop policy if exists privacy_consenso_del on public.desideri;
create policy privacy_consenso_del on public.desideri as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.desideri;
create policy privacy_consenso_ins on public.desideri as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.desideri;
create policy privacy_consenso_upd on public.desideri as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.desideri_periodi;
create policy accesso_non_disattivato on public.desideri_periodi as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists dp_read on public.desideri_periodi;
create policy dp_read on public.desideri_periodi as permissive for select to authenticated
  using (((EXISTS ( SELECT m.id
   FROM members m
  WHERE ((m.user_id = auth.uid()) AND (m.user_id IS NOT NULL) AND m.active))) OR is_staff()));
drop policy if exists privacy_consenso_del on public.desideri_periodi;
create policy privacy_consenso_del on public.desideri_periodi as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.desideri_periodi;
create policy privacy_consenso_ins on public.desideri_periodi as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.desideri_periodi;
create policy privacy_consenso_upd on public.desideri_periodi as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.desideri_spiego;
create policy accesso_non_disattivato on public.desideri_spiego as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists ds_read on public.desideri_spiego;
create policy ds_read on public.desideri_spiego as permissive for select to authenticated
  using ((member_id IN ( SELECT m.id
   FROM members m
  WHERE ((m.user_id = auth.uid()) AND (m.user_id IS NOT NULL) AND m.active))));
drop policy if exists privacy_consenso_del on public.desideri_spiego;
create policy privacy_consenso_del on public.desideri_spiego as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.desideri_spiego;
create policy privacy_consenso_ins on public.desideri_spiego as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.desideri_spiego;
create policy privacy_consenso_upd on public.desideri_spiego as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.desideri_voti;
create policy accesso_non_disattivato on public.desideri_voti as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists dv_read on public.desideri_voti;
create policy dv_read on public.desideri_voti as permissive for select to authenticated
  using ((member_id IN ( SELECT m.id
   FROM members m
  WHERE ((m.user_id = auth.uid()) AND (m.user_id IS NOT NULL) AND m.active))));
drop policy if exists privacy_consenso_del on public.desideri_voti;
create policy privacy_consenso_del on public.desideri_voti as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.desideri_voti;
create policy privacy_consenso_ins on public.desideri_voti as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.desideri_voti;
create policy privacy_consenso_upd on public.desideri_voti as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.eventi;
create policy accesso_non_disattivato on public.eventi as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists eventi_read on public.eventi;
create policy eventi_read on public.eventi as permissive for select to authenticated
  using ((is_staff() OR (inizio > (now() - '12:00:00'::interval))));
drop policy if exists eventi_staff on public.eventi;
create policy eventi_staff on public.eventi as permissive for all to authenticated
  using (is_staff())
  with check (is_staff());
drop policy if exists privacy_consenso_del on public.eventi;
create policy privacy_consenso_del on public.eventi as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.eventi;
create policy privacy_consenso_ins on public.eventi as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.eventi;
create policy privacy_consenso_upd on public.eventi as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.evento_audit;
create policy accesso_non_disattivato on public.evento_audit as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists audit_read on public.evento_audit;
create policy audit_read on public.evento_audit as permissive for select to authenticated
  using (is_staff());
drop policy if exists privacy_consenso_del on public.evento_audit;
create policy privacy_consenso_del on public.evento_audit as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.evento_audit;
create policy privacy_consenso_ins on public.evento_audit as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.evento_audit;
create policy privacy_consenso_upd on public.evento_audit as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.evento_pren;
create policy accesso_non_disattivato on public.evento_pren as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists pren_read on public.evento_pren;
create policy pren_read on public.evento_pren as permissive for select to authenticated
  using ((is_staff() OR (user_id = auth.uid())));
drop policy if exists privacy_consenso_del on public.evento_pren;
create policy privacy_consenso_del on public.evento_pren as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.evento_pren;
create policy privacy_consenso_ins on public.evento_pren as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.evento_pren;
create policy privacy_consenso_upd on public.evento_pren as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.game_meta;
create policy accesso_non_disattivato on public.game_meta as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists game_meta_admin on public.game_meta;
create policy game_meta_admin on public.game_meta as permissive for all to authenticated
  using (is_admin())
  with check (is_admin());
drop policy if exists game_meta_read on public.game_meta;
create policy game_meta_read on public.game_meta as permissive for select to authenticated
  using (true);
drop policy if exists privacy_consenso_del on public.game_meta;
create policy privacy_consenso_del on public.game_meta as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.game_meta;
create policy privacy_consenso_ins on public.game_meta as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.game_meta;
create policy privacy_consenso_upd on public.game_meta as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.game_ratings;
create policy accesso_non_disattivato on public.game_ratings as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists game_ratings_read on public.game_ratings;
create policy game_ratings_read on public.game_ratings as permissive for select to authenticated
  using (true);
drop policy if exists privacy_consenso_del on public.game_ratings;
create policy privacy_consenso_del on public.game_ratings as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.game_ratings;
create policy privacy_consenso_ins on public.game_ratings as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.game_ratings;
create policy privacy_consenso_upd on public.game_ratings as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.games;
create policy accesso_non_disattivato on public.games as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists games_admin_delete on public.games;
create policy games_admin_delete on public.games as permissive for delete to authenticated
  using (is_admin());
drop policy if exists games_admin_update on public.games;
create policy games_admin_update on public.games as permissive for update to authenticated
  using (is_admin())
  with check (is_admin());
drop policy if exists games_read on public.games;
create policy games_read on public.games as permissive for select to authenticated
  using (true);
drop policy if exists games_staff_insert on public.games;
create policy games_staff_insert on public.games as permissive for insert to authenticated
  with check (is_staff());
drop policy if exists privacy_consenso_del on public.games;
create policy privacy_consenso_del on public.games as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.games;
create policy privacy_consenso_ins on public.games as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.games;
create policy privacy_consenso_upd on public.games as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.libro_audit;
create policy accesso_non_disattivato on public.libro_audit as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists libro_audit_admin on public.libro_audit;
create policy libro_audit_admin on public.libro_audit as permissive for select to authenticated
  using (is_admin());
drop policy if exists privacy_consenso_del on public.libro_audit;
create policy privacy_consenso_del on public.libro_audit as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.libro_audit;
create policy privacy_consenso_ins on public.libro_audit as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.libro_audit;
create policy privacy_consenso_upd on public.libro_audit as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.libro_import_report;
create policy accesso_non_disattivato on public.libro_import_report as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists libro_import_report_admin on public.libro_import_report;
create policy libro_import_report_admin on public.libro_import_report as permissive for all to authenticated
  using (is_admin())
  with check (is_admin());
drop policy if exists privacy_consenso_del on public.libro_import_report;
create policy privacy_consenso_del on public.libro_import_report as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.libro_import_report;
create policy privacy_consenso_ins on public.libro_import_report as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.libro_import_report;
create policy privacy_consenso_upd on public.libro_import_report as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.libro_quote;
create policy accesso_non_disattivato on public.libro_quote as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists libro_quote_del on public.libro_quote;
create policy libro_quote_del on public.libro_quote as permissive for delete to authenticated
  using (is_admin());
drop policy if exists libro_quote_ins on public.libro_quote;
create policy libro_quote_ins on public.libro_quote as permissive for insert to authenticated
  with check (is_admin());
drop policy if exists libro_quote_read on public.libro_quote;
create policy libro_quote_read on public.libro_quote as permissive for select to authenticated
  using (is_staff());
drop policy if exists libro_quote_upd on public.libro_quote;
create policy libro_quote_upd on public.libro_quote as permissive for update to authenticated
  using (is_admin())
  with check (is_admin());
drop policy if exists privacy_consenso_del on public.libro_quote;
create policy privacy_consenso_del on public.libro_quote as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.libro_quote;
create policy privacy_consenso_ins on public.libro_quote as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.libro_quote;
create policy privacy_consenso_upd on public.libro_quote as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.libro_soci;
create policy accesso_non_disattivato on public.libro_soci as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists libro_soci_del on public.libro_soci;
create policy libro_soci_del on public.libro_soci as permissive for delete to authenticated
  using (is_admin());
drop policy if exists libro_soci_ins on public.libro_soci;
create policy libro_soci_ins on public.libro_soci as permissive for insert to authenticated
  with check (is_admin());
drop policy if exists libro_soci_read on public.libro_soci;
create policy libro_soci_read on public.libro_soci as permissive for select to authenticated
  using (is_staff());
drop policy if exists libro_soci_upd on public.libro_soci;
create policy libro_soci_upd on public.libro_soci as permissive for update to authenticated
  using (is_admin())
  with check (is_admin());
drop policy if exists privacy_consenso_del on public.libro_soci;
create policy privacy_consenso_del on public.libro_soci as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.libro_soci;
create policy privacy_consenso_ins on public.libro_soci as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.libro_soci;
create policy privacy_consenso_upd on public.libro_soci as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.libro_volontari;
create policy accesso_non_disattivato on public.libro_volontari as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists libro_volontari_del on public.libro_volontari;
create policy libro_volontari_del on public.libro_volontari as permissive for delete to authenticated
  using (is_admin());
drop policy if exists libro_volontari_ins on public.libro_volontari;
create policy libro_volontari_ins on public.libro_volontari as permissive for insert to authenticated
  with check (is_admin());
drop policy if exists libro_volontari_read on public.libro_volontari;
create policy libro_volontari_read on public.libro_volontari as permissive for select to authenticated
  using (is_staff());
drop policy if exists libro_volontari_upd on public.libro_volontari;
create policy libro_volontari_upd on public.libro_volontari as permissive for update to authenticated
  using (is_admin())
  with check (is_admin());
drop policy if exists privacy_consenso_del on public.libro_volontari;
create policy privacy_consenso_del on public.libro_volontari as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.libro_volontari;
create policy privacy_consenso_ins on public.libro_volontari as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.libro_volontari;
create policy privacy_consenso_upd on public.libro_volontari as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.member_codes;
create policy accesso_non_disattivato on public.member_codes as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.member_codes;
create policy privacy_consenso_del on public.member_codes as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.member_codes;
create policy privacy_consenso_ins on public.member_codes as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.member_codes;
create policy privacy_consenso_upd on public.member_codes as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.member_profile_gioco;
create policy accesso_non_disattivato on public.member_profile_gioco as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists mpg_del on public.member_profile_gioco;
create policy mpg_del on public.member_profile_gioco as permissive for delete to authenticated
  using (is_staff());
drop policy if exists mpg_ins on public.member_profile_gioco;
create policy mpg_ins on public.member_profile_gioco as permissive for insert to authenticated
  with check ((auth.uid() IS NOT NULL));
drop policy if exists mpg_read on public.member_profile_gioco;
create policy mpg_read on public.member_profile_gioco as permissive for select to authenticated
  using (true);
drop policy if exists mpg_upd on public.member_profile_gioco;
create policy mpg_upd on public.member_profile_gioco as permissive for update to authenticated
  using ((auth.uid() IS NOT NULL))
  with check ((auth.uid() IS NOT NULL));
drop policy if exists privacy_consenso_del on public.member_profile_gioco;
create policy privacy_consenso_del on public.member_profile_gioco as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.member_profile_gioco;
create policy privacy_consenso_ins on public.member_profile_gioco as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.member_profile_gioco;
create policy privacy_consenso_upd on public.member_profile_gioco as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.members;
create policy accesso_non_disattivato on public.members as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists members_admin_write on public.members;
create policy members_admin_write on public.members as permissive for all to authenticated
  using (is_admin())
  with check (is_admin());
drop policy if exists members_mod_insert on public.members;
create policy members_mod_insert on public.members as permissive for insert to authenticated
  with check ((is_moderator() AND (user_id IS NULL)));
drop policy if exists members_read on public.members;
create policy members_read on public.members as permissive for select to authenticated
  using (true);
drop policy if exists privacy_consenso_del on public.members;
create policy privacy_consenso_del on public.members as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.members;
create policy privacy_consenso_ins on public.members as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.members;
create policy privacy_consenso_upd on public.members as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.moderators;
create policy accesso_non_disattivato on public.moderators as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.moderators;
create policy privacy_consenso_del on public.moderators as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.moderators;
create policy privacy_consenso_ins on public.moderators as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.moderators;
create policy privacy_consenso_upd on public.moderators as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.plays;
create policy accesso_non_disattivato on public.plays as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists plays_admin_delete on public.plays;
create policy plays_admin_delete on public.plays as permissive for delete to authenticated
  using (is_admin());
drop policy if exists plays_admin_update on public.plays;
create policy plays_admin_update on public.plays as permissive for update to authenticated
  using (is_admin())
  with check (is_admin());
drop policy if exists plays_insert_self on public.plays;
create policy plays_insert_self on public.plays as permissive for insert to authenticated
  with check ((is_staff() OR (is_active_member() AND (EXISTS ( SELECT 1
   FROM members m
  WHERE ((m.user_id = auth.uid()) AND member_can_act(m.id) AND (plays.players @> jsonb_build_array(jsonb_build_object('memberId', m.id)))))))));
drop policy if exists plays_read on public.plays;
create policy plays_read on public.plays as permissive for select to authenticated
  using (true);
drop policy if exists privacy_consenso_del on public.plays;
create policy privacy_consenso_del on public.plays as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.plays;
create policy privacy_consenso_ins on public.plays as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.plays;
create policy privacy_consenso_upd on public.plays as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.poll_badge_grant;
create policy accesso_non_disattivato on public.poll_badge_grant as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.poll_badge_grant;
create policy privacy_consenso_del on public.poll_badge_grant as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.poll_badge_grant;
create policy privacy_consenso_ins on public.poll_badge_grant as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.poll_badge_grant;
create policy privacy_consenso_upd on public.poll_badge_grant as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.poll_ballots;
create policy accesso_non_disattivato on public.poll_ballots as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.poll_ballots;
create policy privacy_consenso_del on public.poll_ballots as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.poll_ballots;
create policy privacy_consenso_ins on public.poll_ballots as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.poll_ballots;
create policy privacy_consenso_upd on public.poll_ballots as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.poll_notices;
create policy accesso_non_disattivato on public.poll_notices as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.poll_notices;
create policy privacy_consenso_del on public.poll_notices as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.poll_notices;
create policy privacy_consenso_ins on public.poll_notices as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.poll_notices;
create policy privacy_consenso_upd on public.poll_notices as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.poll_options;
create policy accesso_non_disattivato on public.poll_options as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.poll_options;
create policy privacy_consenso_del on public.poll_options as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.poll_options;
create policy privacy_consenso_ins on public.poll_options as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.poll_options;
create policy privacy_consenso_upd on public.poll_options as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.poll_participants;
create policy accesso_non_disattivato on public.poll_participants as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.poll_participants;
create policy privacy_consenso_del on public.poll_participants as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.poll_participants;
create policy privacy_consenso_ins on public.poll_participants as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.poll_participants;
create policy privacy_consenso_upd on public.poll_participants as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.poll_xp_grant;
create policy accesso_non_disattivato on public.poll_xp_grant as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.poll_xp_grant;
create policy privacy_consenso_del on public.poll_xp_grant as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.poll_xp_grant;
create policy privacy_consenso_ins on public.poll_xp_grant as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.poll_xp_grant;
create policy privacy_consenso_upd on public.poll_xp_grant as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.polls;
create policy accesso_non_disattivato on public.polls as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.polls;
create policy privacy_consenso_del on public.polls as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.polls;
create policy privacy_consenso_ins on public.polls as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.polls;
create policy privacy_consenso_upd on public.polls as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists privacy_consents_select on public.privacy_consents;
create policy privacy_consents_select on public.privacy_consents as permissive for select to authenticated
  using (((user_id = auth.uid()) OR is_staff()));
drop policy if exists accesso_non_disattivato on public.ricompense;
create policy accesso_non_disattivato on public.ricompense as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.ricompense;
create policy privacy_consenso_del on public.ricompense as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.ricompense;
create policy privacy_consenso_ins on public.ricompense as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.ricompense;
create policy privacy_consenso_upd on public.ricompense as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.sfide;
create policy accesso_non_disattivato on public.sfide as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.sfide;
create policy privacy_consenso_del on public.sfide as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.sfide;
create policy privacy_consenso_ins on public.sfide as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.sfide;
create policy privacy_consenso_upd on public.sfide as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists sfide_del on public.sfide;
create policy sfide_del on public.sfide as permissive for delete to authenticated
  using (is_staff());
drop policy if exists sfide_ins on public.sfide;
create policy sfide_ins on public.sfide as permissive for insert to authenticated
  with check ((auth.uid() IS NOT NULL));
drop policy if exists sfide_read on public.sfide;
create policy sfide_read on public.sfide as permissive for select to authenticated
  using (true);
drop policy if exists accesso_non_disattivato on public.socio_ricompensa_scelte;
create policy accesso_non_disattivato on public.socio_ricompensa_scelte as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.socio_ricompensa_scelte;
create policy privacy_consenso_del on public.socio_ricompensa_scelte as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.socio_ricompensa_scelte;
create policy privacy_consenso_ins on public.socio_ricompensa_scelte as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.socio_ricompensa_scelte;
create policy privacy_consenso_upd on public.socio_ricompensa_scelte as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.socio_ricompense;
create policy accesso_non_disattivato on public.socio_ricompense as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.socio_ricompense;
create policy privacy_consenso_del on public.socio_ricompense as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.socio_ricompense;
create policy privacy_consenso_ins on public.socio_ricompense as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.socio_ricompense;
create policy privacy_consenso_upd on public.socio_ricompense as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists accesso_non_disattivato on public.table_type_caps;
create policy accesso_non_disattivato on public.table_type_caps as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.table_type_caps;
create policy privacy_consenso_del on public.table_type_caps as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.table_type_caps;
create policy privacy_consenso_ins on public.table_type_caps as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.table_type_caps;
create policy privacy_consenso_upd on public.table_type_caps as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists ttc_read on public.table_type_caps;
create policy ttc_read on public.table_type_caps as permissive for select to authenticated
  using (true);
drop policy if exists ttc_write on public.table_type_caps;
create policy ttc_write on public.table_type_caps as permissive for all to authenticated
  using (is_staff())
  with check (is_staff());
drop policy if exists accesso_non_disattivato on public.table_types;
create policy accesso_non_disattivato on public.table_types as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.table_types;
create policy privacy_consenso_del on public.table_types as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.table_types;
create policy privacy_consenso_ins on public.table_types as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.table_types;
create policy privacy_consenso_upd on public.table_types as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists tt_read on public.table_types;
create policy tt_read on public.table_types as permissive for select to authenticated
  using (true);
drop policy if exists tt_write on public.table_types;
create policy tt_write on public.table_types as permissive for all to authenticated
  using (is_staff())
  with check (is_staff());
drop policy if exists accesso_non_disattivato on public.tables;
create policy accesso_non_disattivato on public.tables as restrictive for all to authenticated
  using (can_read_app())
  with check (can_read_app());
drop policy if exists privacy_consenso_del on public.tables;
create policy privacy_consenso_del on public.tables as restrictive for delete to authenticated
  using (privacy_is_ok());
drop policy if exists privacy_consenso_ins on public.tables;
create policy privacy_consenso_ins on public.tables as restrictive for insert to authenticated
  with check (privacy_is_ok());
drop policy if exists privacy_consenso_upd on public.tables;
create policy privacy_consenso_upd on public.tables as restrictive for update to authenticated
  using (privacy_is_ok())
  with check (privacy_is_ok());
drop policy if exists tables_admin_delete on public.tables;
create policy tables_admin_delete on public.tables as permissive for delete to authenticated
  using (is_admin());
drop policy if exists tables_host_delete on public.tables;
create policy tables_host_delete on public.tables as permissive for delete to authenticated
  using (((COALESCE(status, 'open'::text) = 'open'::text) AND (host_id IN ( SELECT m.id
   FROM members m
  WHERE ((m.user_id = auth.uid()) AND member_can_act(m.id))))));
drop policy if exists tables_insert on public.tables;
create policy tables_insert on public.tables as permissive for insert to authenticated
  with check ((is_staff() OR is_active_member()));
drop policy if exists tables_read on public.tables;
create policy tables_read on public.tables as permissive for select to authenticated
  using (true);
drop policy if exists tables_update on public.tables;
create policy tables_update on public.tables as permissive for update to authenticated
  using ((is_staff() OR (host_id IN ( SELECT m.id
   FROM members m
  WHERE ((m.user_id = auth.uid()) AND member_can_act(m.id))))))
  with check ((is_staff() OR (host_id IN ( SELECT m.id
   FROM members m
  WHERE ((m.user_id = auth.uid()) AND member_can_act(m.id))))));
drop policy if exists profile_photos_delete on storage.objects;
create policy profile_photos_delete on storage.objects as permissive for delete to authenticated
  using (((bucket_id = 'profile-photos'::text) AND privacy_is_ok() AND (((storage.foldername(name))[1] = (auth.uid())::text) OR (is_admin() AND (NOT photo_in_use(name))))));
drop policy if exists profile_photos_insert on storage.objects;
create policy profile_photos_insert on storage.objects as permissive for insert to authenticated
  with check (((bucket_id = 'profile-photos'::text) AND privacy_is_ok() AND can_read_app() AND (name ~ (('^'::text || (auth.uid())::text) || '/avatar-[a-z0-9]{6,20}\.(webp|jpg|jpeg|png)$'::text))));
drop policy if exists profile_photos_select on storage.objects;
create policy profile_photos_select on storage.objects as permissive for select to authenticated
  using (((bucket_id = 'profile-photos'::text) AND privacy_is_ok() AND (((storage.foldername(name))[1] = (auth.uid())::text) OR (can_read_app() AND photo_in_use(name)))));

-- ---- privilegi: solo authenticated (e service_role); anon revocato tranne le funzioni volute prima dell'accesso ----
revoke all on table public.admins from public, anon, authenticated, service_role;
grant all on table public.admins to service_role;
grant select on table public.admins to authenticated;
revoke all on table public.antero_albo from public, anon, authenticated, service_role;
grant all on table public.antero_albo to service_role;
grant delete, insert, select, update on table public.antero_albo to authenticated;
revoke all on table public.antero_meccaniche from public, anon, authenticated, service_role;
grant all on table public.antero_meccaniche to service_role;
grant delete, insert, select, update on table public.antero_meccaniche to authenticated;
revoke all on table public.app_settings from public, anon, authenticated, service_role;
grant all on table public.app_settings to service_role;
grant delete, insert, select, update on table public.app_settings to authenticated;
revoke all on table public.bgg_api_cache from public, anon, authenticated, service_role;
grant all on table public.bgg_api_cache to service_role;
revoke all on table public.coppa_finale from public, anon, authenticated, service_role;
grant all on table public.coppa_finale to service_role;
grant select on table public.coppa_finale to authenticated;
revoke all on table public.coppa_incontri from public, anon, authenticated, service_role;
grant all on table public.coppa_incontri to service_role;
grant select on table public.coppa_incontri to authenticated;
revoke all on table public.coppa_iscritti from public, anon, authenticated, service_role;
grant all on table public.coppa_iscritti to service_role;
grant select on table public.coppa_iscritti to authenticated;
revoke all on table public.coppa_tavoli from public, anon, authenticated, service_role;
grant all on table public.coppa_tavoli to service_role;
grant select on table public.coppa_tavoli to authenticated;
revoke all on table public.coppe from public, anon, authenticated, service_role;
grant all on table public.coppe to service_role;
grant select on table public.coppe to authenticated;
revoke all on table public.desideri from public, anon, authenticated, service_role;
grant all on table public.desideri to service_role;
grant select on table public.desideri to authenticated;
revoke all on table public.desideri_periodi from public, anon, authenticated, service_role;
grant all on table public.desideri_periodi to service_role;
grant select on table public.desideri_periodi to authenticated;
revoke all on table public.desideri_spiego from public, anon, authenticated, service_role;
grant all on table public.desideri_spiego to service_role;
grant select on table public.desideri_spiego to authenticated;
revoke all on table public.desideri_voti from public, anon, authenticated, service_role;
grant all on table public.desideri_voti to service_role;
grant select on table public.desideri_voti to authenticated;
revoke all on table public.eventi from public, anon, authenticated, service_role;
grant all on table public.eventi to service_role;
grant delete, insert, select, update on table public.eventi to authenticated;
revoke all on table public.evento_audit from public, anon, authenticated, service_role;
grant all on table public.evento_audit to service_role;
grant select on table public.evento_audit to authenticated;
revoke all on table public.evento_pren from public, anon, authenticated, service_role;
grant all on table public.evento_pren to service_role;
grant select on table public.evento_pren to authenticated;
revoke all on table public.game_meta from public, anon, authenticated, service_role;
grant all on table public.game_meta to service_role;
grant delete, insert, select, update on table public.game_meta to authenticated;
revoke all on table public.game_ratings from public, anon, authenticated, service_role;
grant all on table public.game_ratings to service_role;
grant select on table public.game_ratings to authenticated;
revoke all on table public.games from public, anon, authenticated, service_role;
grant all on table public.games to service_role;
grant delete, insert, select, update on table public.games to authenticated;
revoke all on table public.libro_audit from public, anon, authenticated, service_role;
grant all on table public.libro_audit to service_role;
grant select on table public.libro_audit to authenticated;
revoke all on table public.libro_import_report from public, anon, authenticated, service_role;
grant all on table public.libro_import_report to service_role;
grant delete, insert, select, update on table public.libro_import_report to authenticated;
revoke all on table public.libro_quote from public, anon, authenticated, service_role;
grant all on table public.libro_quote to service_role;
grant delete, insert, select, update on table public.libro_quote to authenticated;
revoke all on table public.libro_soci from public, anon, authenticated, service_role;
grant all on table public.libro_soci to service_role;
grant delete, insert, select, update on table public.libro_soci to authenticated;
revoke all on table public.libro_volontari from public, anon, authenticated, service_role;
grant all on table public.libro_volontari to service_role;
grant delete, insert, select, update on table public.libro_volontari to authenticated;
revoke all on table public.member_codes from public, anon, authenticated, service_role;
grant all on table public.member_codes to service_role;
revoke all on table public.member_profile_gioco from public, anon, authenticated, service_role;
grant all on table public.member_profile_gioco to service_role;
grant delete, insert, select, update on table public.member_profile_gioco to authenticated;
revoke all on table public.members from public, anon, authenticated, service_role;
grant all on table public.members to service_role;
grant delete, insert, update on table public.members to authenticated;
revoke all on table public.moderators from public, anon, authenticated, service_role;
grant all on table public.moderators to service_role;
revoke all on table public.plays from public, anon, authenticated, service_role;
grant all on table public.plays to service_role;
grant delete, insert, select, update on table public.plays to authenticated;
revoke all on table public.poll_badge_grant from public, anon, authenticated, service_role;
grant all on table public.poll_badge_grant to service_role;
revoke all on table public.poll_ballots from public, anon, authenticated, service_role;
grant all on table public.poll_ballots to service_role;
revoke all on table public.poll_notices from public, anon, authenticated, service_role;
grant all on table public.poll_notices to service_role;
revoke all on table public.poll_options from public, anon, authenticated, service_role;
grant all on table public.poll_options to service_role;
revoke all on table public.poll_participants from public, anon, authenticated, service_role;
grant all on table public.poll_participants to service_role;
revoke all on table public.poll_xp_grant from public, anon, authenticated, service_role;
grant all on table public.poll_xp_grant to service_role;
revoke all on table public.polls from public, anon, authenticated, service_role;
grant all on table public.polls to service_role;
revoke all on table public.privacy_consents from public, anon, authenticated, service_role;
grant all on table public.privacy_consents to service_role;
grant select on table public.privacy_consents to authenticated;
revoke all on table public.ricompense from public, anon, authenticated, service_role;
grant all on table public.ricompense to service_role;
revoke all on table public.serata_presenze from public, anon, authenticated, service_role;
grant all on table public.serata_presenze to service_role;
revoke all on table public.sfide from public, anon, authenticated, service_role;
grant all on table public.sfide to service_role;
grant delete, insert, select on table public.sfide to authenticated;
revoke all on table public.socio_ricompensa_scelte from public, anon, authenticated, service_role;
grant all on table public.socio_ricompensa_scelte to service_role;
revoke all on table public.socio_ricompense from public, anon, authenticated, service_role;
grant all on table public.socio_ricompense to service_role;
revoke all on table public.table_type_caps from public, anon, authenticated, service_role;
grant all on table public.table_type_caps to service_role;
grant delete, insert, select, update on table public.table_type_caps to authenticated;
revoke all on table public.table_types from public, anon, authenticated, service_role;
grant all on table public.table_types to service_role;
grant delete, insert, select, update on table public.table_types to authenticated;
revoke all on table public.tables from public, anon, authenticated, service_role;
grant all on table public.tables to service_role;
grant delete, insert, select, update on table public.tables to authenticated;
grant insert (hidden) on public.games to authenticated;
grant select (hidden) on public.games to authenticated;
grant update (hidden) on public.games to authenticated;
grant select (active) on public.members to authenticated;
grant select (avatar) on public.members to authenticated;
grant select (cognome) on public.members to authenticated;
grant select (color) on public.members to authenticated;
grant select (created_at) on public.members to authenticated;
grant select (fav_game_id) on public.members to authenticated;
grant select (id) on public.members to authenticated;
grant select (nome) on public.members to authenticated;
grant select (photo_url) on public.members to authenticated;
grant select (soprannome) on public.members to authenticated;
grant select (sospeso) on public.members to authenticated;
grant select (stats_pubbliche) on public.members to authenticated;
grant select (user_id) on public.members to authenticated;
grant insert (scoring) on public.plays to authenticated;
grant select (scoring) on public.plays to authenticated;
grant update (scoring) on public.plays to authenticated;
grant insert (teams) on public.plays to authenticated;
grant select (teams) on public.plays to authenticated;
grant update (teams) on public.plays to authenticated;
revoke all on sequence public.antero_albo_id_seq from public, anon, authenticated, service_role;
grant all on sequence public.antero_albo_id_seq to service_role;
revoke all on sequence public.antero_meccaniche_id_seq from public, anon, authenticated, service_role;
grant all on sequence public.antero_meccaniche_id_seq to service_role;
revoke all on sequence public.evento_audit_id_seq from public, anon, authenticated, service_role;
grant all on sequence public.evento_audit_id_seq to service_role;
grant usage, select on sequence public.evento_audit_id_seq to authenticated;
revoke all on sequence public.libro_audit_id_seq from public, anon, authenticated, service_role;
grant all on sequence public.libro_audit_id_seq to service_role;
grant usage, select on sequence public.libro_audit_id_seq to authenticated;
revoke all on sequence public.libro_import_report_id_seq from public, anon, authenticated, service_role;
grant all on sequence public.libro_import_report_id_seq to service_role;
grant usage, select on sequence public.libro_import_report_id_seq to authenticated;
revoke all on function public.accesso_stato() from public, anon, authenticated, service_role;
grant execute on function public.accesso_stato() to authenticated, service_role;
revoke all on function public.admin_admins() from public, anon, authenticated, service_role;
grant execute on function public.admin_admins() to authenticated, service_role;
revoke all on function public.admin_codes() from public, anon, authenticated, service_role;
grant execute on function public.admin_codes() to authenticated, service_role;
revoke all on function public.admin_delete_code(p_member_id text) from public, anon, authenticated, service_role;
grant execute on function public.admin_delete_code(p_member_id text) to authenticated, service_role;
revoke all on function public.admin_game_remove(p_id text) from public, anon, authenticated, service_role;
grant execute on function public.admin_game_remove(p_id text) to authenticated, service_role;
revoke all on function public.admin_game_remove_info(p_id text) from public, anon, authenticated, service_role;
grant execute on function public.admin_game_remove_info(p_id text) to authenticated, service_role;
revoke all on function public.admin_member_remove(p_id text) from public, anon, authenticated, service_role;
grant execute on function public.admin_member_remove(p_id text) to authenticated, service_role;
revoke all on function public.admin_member_remove_info(p_id text) from public, anon, authenticated, service_role;
grant execute on function public.admin_member_remove_info(p_id text) to authenticated, service_role;
revoke all on function public.admin_member_tessere() from public, anon, authenticated, service_role;
grant execute on function public.admin_member_tessere() to authenticated, service_role;
revoke all on function public.admin_moderators() from public, anon, authenticated, service_role;
grant execute on function public.admin_moderators() to authenticated, service_role;
revoke all on function public.admin_new_code(p_member_id text) from public, anon, authenticated, service_role;
grant execute on function public.admin_new_code(p_member_id text) to authenticated, service_role;
revoke all on function public.admin_photo_orphans() from public, anon, authenticated, service_role;
grant execute on function public.admin_photo_orphans() to authenticated, service_role;
revoke all on function public.admin_privacy_consensi() from public, anon, authenticated, service_role;
grant execute on function public.admin_privacy_consensi() to authenticated, service_role;
revoke all on function public.admin_privacy_set(p_text text, p_titolare text, p_version text) from public, anon, authenticated, service_role;
grant execute on function public.admin_privacy_set(p_text text, p_titolare text, p_version text) to authenticated, service_role;
revoke all on function public.admin_set_admin(p_email text, p_on boolean) from public, anon, authenticated, service_role;
grant execute on function public.admin_set_admin(p_email text, p_on boolean) to authenticated, service_role;
revoke all on function public.admin_set_admin_member(p_member text, p_on boolean) from public, anon, authenticated, service_role;
grant execute on function public.admin_set_admin_member(p_member text, p_on boolean) to authenticated, service_role;
revoke all on function public.admin_set_moderator(p_email text, p_on boolean) from public, anon, authenticated, service_role;
grant execute on function public.admin_set_moderator(p_email text, p_on boolean) to authenticated, service_role;
revoke all on function public.admin_set_moderator_member(p_member text, p_on boolean) from public, anon, authenticated, service_role;
grant execute on function public.admin_set_moderator_member(p_member text, p_on boolean) to authenticated, service_role;
revoke all on function public.admins_guard_super() from public, anon, authenticated, service_role;
grant execute on function public.admins_guard_super() to service_role;
revoke all on function public.antero_albo_fill() from public, anon, authenticated, service_role;
grant execute on function public.antero_albo_fill() to authenticated, public, service_role;
revoke all on function public.antero_albo_trim() from public, anon, authenticated, service_role;
grant execute on function public.antero_albo_trim() to service_role;
revoke all on function public.antero_mecc_norm() from public, anon, authenticated, service_role;
grant execute on function public.antero_mecc_norm() to authenticated, public, service_role;
revoke all on function public.bgg_recent_users_valid(v jsonb) from public, anon, authenticated, service_role;
grant execute on function public.bgg_recent_users_valid(v jsonb) to authenticated, service_role;
revoke all on function public.brand_valid(v jsonb) from public, anon, authenticated, service_role;
grant execute on function public.brand_valid(v jsonb) to authenticated, service_role;
revoke all on function public.can_read_app() from public, anon, authenticated, service_role;
grant execute on function public.can_read_app() to authenticated, service_role;
revoke all on function public.coppa_apri(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.coppa_apri(p uuid) to authenticated, service_role;
revoke all on function public.coppa_avanza(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.coppa_avanza(p uuid) to authenticated, service_role;
revoke all on function public.coppa_avvia(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.coppa_avvia(p uuid) to authenticated, service_role;
revoke all on function public.coppa_config(p uuid, p_turni integer, p_pool text[], p_formato text) from public, anon, authenticated, service_role;
grant execute on function public.coppa_config(p uuid, p_turni integer, p_pool text[], p_formato text) to authenticated, service_role;
revoke all on function public.coppa_crea(p_turni integer, p_pool text[], p_formato text) from public, anon, authenticated, service_role;
grant execute on function public.coppa_crea(p_turni integer, p_pool text[], p_formato text) to authenticated, service_role;
revoke all on function public.coppa_date(p uuid, p_inizio date, p_fine date, p_scadenze date[]) from public, anon, authenticated, service_role;
grant execute on function public.coppa_date(p uuid, p_inizio date, p_fine date, p_scadenze date[]) to authenticated, service_role;
revoke all on function public.coppa_elimina(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.coppa_elimina(p uuid) to authenticated, service_role;
revoke all on function public.coppa_iscrivi(p uuid, p_member text, p_esci boolean) from public, anon, authenticated, service_role;
grant execute on function public.coppa_iscrivi(p uuid, p_member text, p_esci boolean) to authenticated, service_role;
revoke all on function public.coppa_lista() from public, anon, authenticated, service_role;
grant execute on function public.coppa_lista() to authenticated, service_role;
revoke all on function public.coppa_risultato(p_incontro uuid, p_vincitore text) from public, anon, authenticated, service_role;
grant execute on function public.coppa_risultato(p_incontro uuid, p_vincitore text) to authenticated, service_role;
revoke all on function public.coppa_risultato_t(p_tavolo uuid, p_pos jsonb) from public, anon, authenticated, service_role;
grant execute on function public.coppa_risultato_t(p_tavolo uuid, p_pos jsonb) to authenticated, service_role;
revoke all on function public.coppa_vista(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.coppa_vista(p uuid) to authenticated, service_role;
revoke all on function public.cp_bt(p uuid, rem text[], inf jsonb) from public, anon, authenticated, service_role;
grant execute on function public.cp_bt(p uuid, rem text[], inf jsonb) to service_role;
revoke all on function public.cp_genera(p uuid, t integer) from public, anon, authenticated, service_role;
grant execute on function public.cp_genera(p uuid, t integer) to service_role;
revoke all on function public.cp_genera_t(p uuid, t integer) from public, anon, authenticated, service_role;
grant execute on function public.cp_genera_t(p uuid, t integer) to service_role;
revoke all on function public.cp_gioco(p uuid, pa text, pb text, va integer, vb integer, t integer) from public, anon, authenticated, service_role;
grant execute on function public.cp_gioco(p uuid, pa text, pb text, va integer, vb integer, t integer) to service_role;
revoke all on function public.cp_gioco_t(p uuid, mm text[], inf jsonb, t integer) from public, anon, authenticated, service_role;
grant execute on function public.cp_gioco_t(p uuid, mm text[], inf jsonb, t integer) to service_role;
revoke all on function public.cp_incontro_chk() from public, anon, authenticated, service_role;
grant execute on function public.cp_incontro_chk() to service_role;
revoke all on function public.cp_key(m text[]) from public, anon, authenticated, service_role;
grant execute on function public.cp_key(m text[]) to authenticated, service_role;
revoke all on function public.cp_liberi(p uuid, pa text, pb text) from public, anon, authenticated, service_role;
grant execute on function public.cp_liberi(p uuid, pa text, pb text) to service_role;
revoke all on function public.cp_liberi_t(p uuid, mm text[]) from public, anon, authenticated, service_role;
grant execute on function public.cp_liberi_t(p uuid, mm text[]) to service_role;
revoke all on function public.cp_me() from public, anon, authenticated, service_role;
grant execute on function public.cp_me() to service_role;
revoke all on function public.cp_ordine(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.cp_ordine(p uuid) to service_role;
revoke all on function public.cp_ordine_t(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.cp_ordine_t(p uuid) to service_role;
revoke all on function public.cp_pool_ok(p_pool text[], p_formato text) from public, anon, authenticated, service_role;
grant execute on function public.cp_pool_ok(p_pool text[], p_formato text) to service_role;
revoke all on function public.cp_pt(s integer, q integer, k integer) from public, anon, authenticated, service_role;
grant execute on function public.cp_pt(s integer, q integer, k integer) to service_role;
revoke all on function public.cp_righe(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.cp_righe(p uuid) to service_role;
revoke all on function public.cp_roman(n integer) from public, anon, authenticated, service_role;
grant execute on function public.cp_roman(n integer) to service_role;
revoke all on function public.cp_sizes(n integer, f text) from public, anon, authenticated, service_role;
grant execute on function public.cp_sizes(n integer, f text) to service_role;
revoke all on function public.cp_stand(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.cp_stand(p uuid) to service_role;
revoke all on function public.cp_stand_t(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.cp_stand_t(p uuid) to service_role;
revoke all on function public.cp_tavolo_chk() from public, anon, authenticated, service_role;
grant execute on function public.cp_tavolo_chk() to service_role;
revoke all on function public.cp_tcost(p uuid, mm text[], inf jsonb) from public, anon, authenticated, service_role;
grant execute on function public.cp_tcost(p uuid, mm text[], inf jsonb) to service_role;
revoke all on function public.des_arrivato(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.des_arrivato(p uuid) to authenticated, service_role;
revoke all on function public.des_chiudi_scaduti(p_forza boolean) from public, anon, authenticated, service_role;
grant execute on function public.des_chiudi_scaduti(p_forza boolean) to service_role;
revoke all on function public.des_collega(p uuid, p_game text) from public, anon, authenticated, service_role;
grant execute on function public.des_collega(p uuid, p_game text) to authenticated, service_role;
revoke all on function public.des_elimina(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.des_elimina(p uuid) to authenticated, service_role;
revoke all on function public.des_lista() from public, anon, authenticated, service_role;
grant execute on function public.des_lista() to authenticated, service_role;
revoke all on function public.des_periodo(p_azione text, p_fine timestamp with time zone) from public, anon, authenticated, service_role;
grant execute on function public.des_periodo(p_azione text, p_fine timestamp with time zone) to authenticated, service_role;
revoke all on function public.des_proponi(p jsonb) from public, anon, authenticated, service_role;
grant execute on function public.des_proponi(p jsonb) to authenticated, service_role;
revoke all on function public.des_proponi_voto(p jsonb) from public, anon, authenticated, service_role;
grant execute on function public.des_proponi_voto(p jsonb) to authenticated, service_role;
revoke all on function public.des_ritira(p uuid) from public, anon, authenticated, service_role;
grant execute on function public.des_ritira(p uuid) to authenticated, service_role;
revoke all on function public.des_spiego(p uuid, p_on boolean) from public, anon, authenticated, service_role;
grant execute on function public.des_spiego(p uuid, p_on boolean) to authenticated, service_role;
revoke all on function public.des_stato(p uuid, p_stato text) from public, anon, authenticated, service_role;
grant execute on function public.des_stato(p uuid, p_stato text) to authenticated, service_role;
revoke all on function public.des_vota(p uuid, p_on boolean) from public, anon, authenticated, service_role;
grant execute on function public.des_vota(p uuid, p_on boolean) to authenticated, service_role;
revoke all on function public.ev_log(a text, e uuid, p uuid, d jsonb) from public, anon, authenticated, service_role;
grant execute on function public.ev_log(a text, e uuid, p uuid, d jsonb) to service_role;
revoke all on function public.ev_nomi_ok(a text[]) from public, anon, authenticated, service_role;
grant execute on function public.ev_nomi_ok(a text[]) to authenticated, service_role;
revoke all on function public.ev_occupati(e uuid) from public, anon, authenticated, service_role;
grant execute on function public.ev_occupati(e uuid) to authenticated, service_role;
revoke all on function public.ev_pren_trg() from public, anon, authenticated, service_role;
grant execute on function public.ev_pren_trg() to authenticated, service_role;
revoke all on function public.ev_promuovi(e uuid) from public, anon, authenticated, service_role;
grant execute on function public.ev_promuovi(e uuid) to service_role;
revoke all on function public.evening_from_date() from public, anon, authenticated, service_role;
grant execute on function public.evening_from_date() to service_role;
revoke all on function public.eventi_guard() from public, anon, authenticated, service_role;
grant execute on function public.eventi_guard() to authenticated, service_role;
revoke all on function public.eventi_ospiti_sync() from public, anon, authenticated, service_role;
grant execute on function public.eventi_ospiti_sync() to anon, authenticated, public, service_role;
revoke all on function public.evento_annulla(p_evento uuid) from public, anon, authenticated, service_role;
grant execute on function public.evento_annulla(p_evento uuid) to authenticated, service_role;
revoke all on function public.evento_info(p_evento uuid) from public, anon, authenticated, service_role;
grant execute on function public.evento_info(p_evento uuid) to authenticated, service_role;
revoke all on function public.evento_pren_ospiti_sync() from public, anon, authenticated, service_role;
grant execute on function public.evento_pren_ospiti_sync() to anon, authenticated, public, service_role;
revoke all on function public.evento_prenota(p_evento uuid, p_ospite text) from public, anon, authenticated, service_role;
grant execute on function public.evento_prenota(p_evento uuid, p_ospite text) to authenticated, service_role;
revoke all on function public.evento_prenota(p_evento uuid, p_ospiti text[]) from public, anon, authenticated, service_role;
grant execute on function public.evento_prenota(p_evento uuid, p_ospiti text[]) to authenticated, service_role;
revoke all on function public.evento_presenze(p_member text) from public, anon, authenticated, service_role;
grant execute on function public.evento_presenze(p_member text) to authenticated, service_role;
revoke all on function public.evento_staff(p_pren uuid, p_azione text, p_importo numeric, p_presente boolean) from public, anon, authenticated, service_role;
grant execute on function public.evento_staff(p_pren uuid, p_azione text, p_importo numeric, p_presente boolean) to authenticated, service_role;
revoke all on function public.game_meta_check() from public, anon, authenticated, service_role;
grant execute on function public.game_meta_check() to authenticated, public, service_role;
revoke all on function public.game_meta_on_game() from public, anon, authenticated, service_role;
grant execute on function public.game_meta_on_game() to service_role;
revoke all on function public.games_import_bgg(p_games jsonb) from public, anon, authenticated, service_role;
grant execute on function public.games_import_bgg(p_games jsonb) to authenticated, service_role;
revoke all on function public.gdr_rec_valid(v jsonb) from public, anon, authenticated, service_role;
grant execute on function public.gdr_rec_valid(v jsonb) to authenticated, service_role;
revoke all on function public.int_arr_ok(a integer[], lo integer, hi integer, maxn integer) from public, anon, authenticated, service_role;
grant execute on function public.int_arr_ok(a integer[], lo integer, hi integer, maxn integer) to authenticated, public, service_role;
revoke all on function public.is_active_member() from public, anon, authenticated, service_role;
grant execute on function public.is_active_member() to authenticated, service_role;
revoke all on function public.is_admin() from public, anon, authenticated, service_role;
grant execute on function public.is_admin() to authenticated, service_role;
revoke all on function public.is_deactivated_user() from public, anon, authenticated, service_role;
grant execute on function public.is_deactivated_user() to authenticated, service_role;
revoke all on function public.is_moderator() from public, anon, authenticated, service_role;
grant execute on function public.is_moderator() to authenticated, service_role;
revoke all on function public.is_staff() from public, anon, authenticated, service_role;
grant execute on function public.is_staff() to authenticated, service_role;
revoke all on function public.is_superadmin() from public, anon, authenticated, service_role;
grant execute on function public.is_superadmin() to authenticated, service_role;
revoke all on function public.level_for_xp(xp integer) from public, anon, authenticated, service_role;
grant execute on function public.level_for_xp(xp integer) to authenticated, public, service_role;
revoke all on function public.libro_audit_trg() from public, anon, authenticated, service_role;
grant execute on function public.libro_audit_trg() to service_role;
revoke all on function public.libro_log(p_action text, p_tabella text, p_dettaglio text) from public, anon, authenticated, service_role;
grant execute on function public.libro_log(p_action text, p_tabella text, p_dettaglio text) to authenticated, service_role;
revoke all on function public.libro_match_members(p_nome text, p_cognome text, p_tessera text) from public, anon, authenticated, service_role;
grant execute on function public.libro_match_members(p_nome text, p_cognome text, p_tessera text) to authenticated, service_role;
revoke all on function public.libro_norm(t text) from public, anon, authenticated, service_role;
grant execute on function public.libro_norm(t text) to authenticated, public, service_role;
revoke all on function public.libro_soci_assign_tessera() from public, anon, authenticated, service_role;
grant execute on function public.libro_soci_assign_tessera() to service_role;
revoke all on function public.libro_soci_link() from public, anon, authenticated, service_role;
grant execute on function public.libro_soci_link() to service_role;
revoke all on function public.member_can_act(p_id text) from public, anon, authenticated, service_role;
grant execute on function public.member_can_act(p_id text) to authenticated, service_role;
revoke all on function public.member_name_key(n text, c text) from public, anon, authenticated, service_role;
grant execute on function public.member_name_key(n text, c text) to authenticated, service_role;
revoke all on function public.member_xp() from public, anon, authenticated, service_role;
grant execute on function public.member_xp() to authenticated, service_role;
revoke all on function public.member_xp_base() from public, anon, authenticated, service_role;
grant execute on function public.member_xp_base() to authenticated, service_role;
revoke all on function public.member_xp_cp() from public, anon, authenticated, service_role;
grant execute on function public.member_xp_cp() to service_role;
revoke all on function public.members_directory() from public, anon, authenticated, service_role;
grant execute on function public.members_directory() to authenticated, service_role;
revoke all on function public.members_no_dup_trg() from public, anon, authenticated, service_role;
grant execute on function public.members_no_dup_trg() to service_role;
revoke all on function public.members_photo_off_trg() from public, anon, authenticated, service_role;
grant execute on function public.members_photo_off_trg() to anon, authenticated, public, service_role;
revoke all on function public.members_tessera_trg() from public, anon, authenticated, service_role;
grant execute on function public.members_tessera_trg() to service_role;
revoke all on function public.mod_nome(k text, def text) from public, anon, authenticated, service_role;
grant execute on function public.mod_nome(k text, def text) to authenticated, service_role;
revoke all on function public.moduli_valid(v jsonb) from public, anon, authenticated, service_role;
grant execute on function public.moduli_valid(v jsonb) to authenticated, service_role;
revoke all on function public.mpg_stamp() from public, anon, authenticated, service_role;
grant execute on function public.mpg_stamp() to authenticated, public, service_role;
revoke all on function public.my_tessera() from public, anon, authenticated, service_role;
grant execute on function public.my_tessera() to authenticated, service_role;
revoke all on function public.next_tessera() from public, anon, authenticated, service_role;
grant execute on function public.next_tessera() to authenticated, service_role;
revoke all on function public.norm_code(c text) from public, anon, authenticated, service_role;
grant execute on function public.norm_code(c text) to authenticated, service_role;
revoke all on function public.pg_valid_game_ids(a text[]) from public, anon, authenticated, service_role;
grant execute on function public.pg_valid_game_ids(a text[]) to authenticated, public, service_role;
revoke all on function public.photo_in_use(p_name text) from public, anon, authenticated, service_role;
grant execute on function public.photo_in_use(p_name text) to authenticated, service_role;
revoke all on function public.photo_path_norm(p text) from public, anon, authenticated, service_role;
grant execute on function public.photo_path_norm(p text) to anon, authenticated, public, service_role;
revoke all on function public.photo_path_valid(p text, uid uuid) from public, anon, authenticated, service_role;
grant execute on function public.photo_path_valid(p text, uid uuid) to anon, authenticated, public, service_role;
revoke all on function public.photo_url_valid(p_url text, p_uid uuid) from public, anon, authenticated, service_role;
grant execute on function public.photo_url_valid(p_url text, p_uid uuid) to authenticated, service_role;
revoke all on function public.plays_explained_trg() from public, anon, authenticated, service_role;
grant execute on function public.plays_explained_trg() to service_role;
revoke all on function public.plays_gdr_ok(v jsonb) from public, anon, authenticated, service_role;
grant execute on function public.plays_gdr_ok(v jsonb) to authenticated, service_role;
revoke all on function public.plays_players_ok(p jsonb) from public, anon, authenticated, service_role;
grant execute on function public.plays_players_ok(p jsonb) to authenticated, service_role;
revoke all on function public.plays_scores_ok(p jsonb) from public, anon, authenticated, service_role;
grant execute on function public.plays_scores_ok(p jsonb) to authenticated, public, service_role;
revoke all on function public.plays_scoring_check() from public, anon, authenticated, service_role;
grant execute on function public.plays_scoring_check() to authenticated, service_role;
revoke all on function public.plays_sfida_check() from public, anon, authenticated, service_role;
grant execute on function public.plays_sfida_check() to authenticated, public, service_role;
revoke all on function public.plays_teams_check() from public, anon, authenticated, service_role;
grant execute on function public.plays_teams_check() to authenticated, service_role;
revoke all on function public.poll_aggiungi_opzione(p_id uuid, p jsonb) from public, anon, authenticated, service_role;
grant execute on function public.poll_aggiungi_opzione(p_id uuid, p jsonb) to authenticated, service_role;
revoke all on function public.poll_azione(p_id uuid, p_azione text) from public, anon, authenticated, service_role;
grant execute on function public.poll_azione(p_id uuid, p_azione text) to authenticated, service_role;
revoke all on function public.poll_can_see(p polls, p_me text, p_staff boolean, p_voted boolean) from public, anon, authenticated, service_role;
grant execute on function public.poll_can_see(p polls, p_me text, p_staff boolean, p_voted boolean) to service_role;
revoke all on function public.poll_chiudi_scaduti() from public, anon, authenticated, service_role;
grant execute on function public.poll_chiudi_scaduti() to service_role;
revoke all on function public.poll_choices_ok(p_typ text, p_max integer, p_opts uuid[], p_choices jsonb) from public, anon, authenticated, service_role;
grant execute on function public.poll_choices_ok(p_typ text, p_max integer, p_opts uuid[], p_choices jsonb) to service_role;
revoke all on function public.poll_clean(t text, n integer) from public, anon, authenticated, service_role;
grant execute on function public.poll_clean(t text, n integer) to service_role;
revoke all on function public.poll_collega_desideri(p_id uuid, p_option uuid) from public, anon, authenticated, service_role;
grant execute on function public.poll_collega_desideri(p_id uuid, p_option uuid) to authenticated, service_role;
revoke all on function public.poll_lista() from public, anon, authenticated, service_role;
grant execute on function public.poll_lista() to authenticated, service_role;
revoke all on function public.poll_me() from public, anon, authenticated, service_role;
grant execute on function public.poll_me() to service_role;
revoke all on function public.poll_notifiche_lette(p_id uuid) from public, anon, authenticated, service_role;
grant execute on function public.poll_notifiche_lette(p_id uuid) to authenticated, service_role;
revoke all on function public.poll_notify(p_id uuid, p_kind text) from public, anon, authenticated, service_role;
grant execute on function public.poll_notify(p_id uuid, p_kind text) to service_role;
revoke all on function public.poll_salva(p jsonb) from public, anon, authenticated, service_role;
grant execute on function public.poll_salva(p jsonb) to authenticated, service_role;
revoke all on function public.poll_tick() from public, anon, authenticated, service_role;
grant execute on function public.poll_tick() to service_role;
revoke all on function public.poll_vota(p_id uuid, p_choices jsonb) from public, anon, authenticated, service_role;
grant execute on function public.poll_vota(p_id uuid, p_choices jsonb) to authenticated, service_role;
revoke all on function public.privacy_accept() from public, anon, authenticated, service_role;
grant execute on function public.privacy_accept() to authenticated, service_role;
revoke all on function public.privacy_current_version() from public, anon, authenticated, service_role;
grant execute on function public.privacy_current_version() to authenticated, service_role;
revoke all on function public.privacy_is_ok() from public, anon, authenticated, service_role;
grant execute on function public.privacy_is_ok() to authenticated, service_role;
revoke all on function public.privacy_settings_guard() from public, anon, authenticated, service_role;
grant execute on function public.privacy_settings_guard() to service_role;
revoke all on function public.privacy_status() from public, anon, authenticated, service_role;
grant execute on function public.privacy_status() to authenticated, service_role;
revoke all on function public.privacy_testo() from public, anon, authenticated, service_role;
grant execute on function public.privacy_testo() to anon, authenticated, service_role;
revoke all on function public.privacy_valid(v jsonb) from public, anon, authenticated, service_role;
grant execute on function public.privacy_valid(v jsonb) to service_role;
revoke all on function public.rate_game(p_game text, p_voto integer, p_commento text) from public, anon, authenticated, service_role;
grant execute on function public.rate_game(p_game text, p_voto integer, p_commento text) to authenticated, service_role;
revoke all on function public.rating_moderate(p_member text, p_game text, p_delete boolean) from public, anon, authenticated, service_role;
grant execute on function public.rating_moderate(p_member text, p_game text, p_delete boolean) to authenticated, service_role;
revoke all on function public.rc_avatar_ok(p text) from public, anon, authenticated, service_role;
grant execute on function public.rc_avatar_ok(p text) to authenticated, service_role;
revoke all on function public.rc_base_avatar(p text) from public, anon, authenticated, service_role;
grant execute on function public.rc_base_avatar(p text) to authenticated, service_role;
revoke all on function public.rc_colore_ok(p text) from public, anon, authenticated, service_role;
grant execute on function public.rc_colore_ok(p text) to authenticated, service_role;
revoke all on function public.rc_icona_ok(p text) from public, anon, authenticated, service_role;
grant execute on function public.rc_icona_ok(p text) to authenticated, service_role;
revoke all on function public.rc_past_president_trg() from public, anon, authenticated, service_role;
grant execute on function public.rc_past_president_trg() to authenticated, service_role;
revoke all on function public.rc_solo_admin(p_id text) from public, anon, authenticated, service_role;
grant execute on function public.rc_solo_admin(p_id text) to authenticated, service_role;
revoke all on function public.record_assoluti() from public, anon, authenticated, service_role;
grant execute on function public.record_assoluti() to authenticated, service_role;
revoke all on function public.require_active_member() from public, anon, authenticated, service_role;
grant execute on function public.require_active_member() to authenticated, service_role;
revoke all on function public.require_privacy_ok() from public, anon, authenticated, service_role;
grant execute on function public.require_privacy_ok() to authenticated, service_role;
revoke all on function public.reset_password_with_code(p_code text, p_email text, p_password text) from public, anon, authenticated, service_role;
grant execute on function public.reset_password_with_code(p_code text, p_email text, p_password text) to anon, authenticated, service_role;
revoke all on function public.ricompensa_assegna(p_member text, p_ricompensa text, p_on boolean) from public, anon, authenticated, service_role;
grant execute on function public.ricompensa_assegna(p_member text, p_ricompensa text, p_on boolean) to authenticated, service_role;
revoke all on function public.ricompensa_elimina(p_id text) from public, anon, authenticated, service_role;
grant execute on function public.ricompensa_elimina(p_id text) to authenticated, service_role;
revoke all on function public.ricompensa_salva(p jsonb) from public, anon, authenticated, service_role;
grant execute on function public.ricompensa_salva(p jsonb) to authenticated, service_role;
revoke all on function public.ricompensa_scegli(p_tipo text, p_ricompensa text) from public, anon, authenticated, service_role;
grant execute on function public.ricompensa_scegli(p_tipo text, p_ricompensa text) to authenticated, service_role;
revoke all on function public.ricompense_stato() from public, anon, authenticated, service_role;
grant execute on function public.ricompense_stato() to authenticated, service_role;
revoke all on function public.ricompense_sync_auto() from public, anon, authenticated, service_role;
grant execute on function public.ricompense_sync_auto() to authenticated, service_role;
revoke all on function public.search_members(p_q text) from public, anon, authenticated, service_role;
grant execute on function public.search_members(p_q text) to authenticated, service_role;
revoke all on function public.serata_ci_sono(p_on boolean) from public, anon, authenticated, service_role;
grant execute on function public.serata_ci_sono(p_on boolean) to authenticated, service_role;
revoke all on function public.serata_ci_sono_lista() from public, anon, authenticated, service_role;
grant execute on function public.serata_ci_sono_lista() to authenticated, service_role;
revoke all on function public.serata_oggi() from public, anon, authenticated, service_role;
grant execute on function public.serata_oggi() to authenticated, service_role;
revoke all on function public.set_stats_pubbliche(p boolean) from public, anon, authenticated, service_role;
grant execute on function public.set_stats_pubbliche(p boolean) to authenticated, service_role;
revoke all on function public.sf_valid_ids(a text[], lo integer, hi integer) from public, anon, authenticated, service_role;
grant execute on function public.sf_valid_ids(a text[], lo integer, hi integer) to authenticated, public, service_role;
revoke all on function public.sfide_check() from public, anon, authenticated, service_role;
grant execute on function public.sfide_check() to authenticated, public, service_role;
revoke all on function public.signup_check_code() from public, anon, authenticated, service_role;
grant execute on function public.signup_check_code() to service_role;
revoke all on function public.signup_link_member() from public, anon, authenticated, service_role;
grant execute on function public.signup_link_member() to service_role;
revoke all on function public.socio_in_regola(m text) from public, anon, authenticated, service_role;
grant execute on function public.socio_in_regola(m text) to service_role;
revoke all on function public.staff_member_residenza(p_member text) from public, anon, authenticated, service_role;
grant execute on function public.staff_member_residenza(p_member text) to authenticated, service_role;
revoke all on function public.staff_meta_pending() from public, anon, authenticated, service_role;
grant execute on function public.staff_meta_pending() to authenticated, service_role;
revoke all on function public.staff_soci_sospesi() from public, anon, authenticated, service_role;
grant execute on function public.staff_soci_sospesi() to authenticated, service_role;
revoke all on function public.staff_socio_sospeso(p_id text, p_sospeso boolean, p_nota text, p_rientro date) from public, anon, authenticated, service_role;
grant execute on function public.staff_socio_sospeso(p_id text, p_sospeso boolean, p_nota text, p_rientro date) to authenticated, service_role;
revoke all on function public.strip_signup_code() from public, anon, authenticated, service_role;
grant execute on function public.strip_signup_code() to service_role;
revoke all on function public.table_cancel(p_table text) from public, anon, authenticated, service_role;
grant execute on function public.table_cancel(p_table text) to authenticated, service_role;
revoke all on function public.table_seat(p_table text, p_action text) from public, anon, authenticated, service_role;
grant execute on function public.table_seat(p_table text, p_action text) to authenticated, service_role;
revoke all on function public.table_type_capacity(p_date date, p_type text) from public, anon, authenticated, service_role;
grant execute on function public.table_type_capacity(p_date date, p_type text) to authenticated, service_role;
revoke all on function public.table_type_count(p_date date, p_type text) from public, anon, authenticated, service_role;
grant execute on function public.table_type_count(p_date date, p_type text) to authenticated, service_role;
revoke all on function public.tables_host_guard() from public, anon, authenticated, service_role;
grant execute on function public.tables_host_guard() to service_role;
revoke all on function public.tables_no_past() from public, anon, authenticated, service_role;
grant execute on function public.tables_no_past() to service_role;
revoke all on function public.tables_type_guard() from public, anon, authenticated, service_role;
grant execute on function public.tables_type_guard() to service_role;
revoke all on function public.tavoli_cfg_valid(v jsonb) from public, anon, authenticated, service_role;
grant execute on function public.tavoli_cfg_valid(v jsonb) to authenticated, service_role;
revoke all on function public.testi_valid(v jsonb) from public, anon, authenticated, service_role;
grant execute on function public.testi_valid(v jsonb) to authenticated, service_role;
revoke all on function public.txt_arr_ok(a text[], maxn integer, maxlen integer) from public, anon, authenticated, service_role;
grant execute on function public.txt_arr_ok(a text[], maxn integer, maxlen integer) to authenticated, public, service_role;
revoke all on function public.txt_ok(t text, maxlen integer) from public, anon, authenticated, service_role;
grant execute on function public.txt_ok(t text, maxlen integer) to authenticated, public, service_role;
revoke all on function public.update_my_profile(p_soprannome text, p_avatar text, p_color text, p_fav_game_id text) from public, anon, authenticated, service_role;
grant execute on function public.update_my_profile(p_soprannome text, p_avatar text, p_color text, p_fav_game_id text) to authenticated, service_role;
revoke all on function public.update_my_profile(p_soprannome text, p_avatar text, p_color text, p_fav_game_id text, p_photo_url text) from public, anon, authenticated, service_role;
grant execute on function public.update_my_profile(p_soprannome text, p_avatar text, p_color text, p_fav_game_id text, p_photo_url text) to authenticated, service_role;
revoke all on function public.wrapped_set(p_attivo boolean, p_anno integer) from public, anon, authenticated, service_role;
grant execute on function public.wrapped_set(p_attivo boolean, p_anno integer) to authenticated, service_role;
revoke all on function public.wrapped_stato() from public, anon, authenticated, service_role;
grant execute on function public.wrapped_stato() to authenticated, service_role;
revoke all on function public.xp_for_level(n integer) from public, anon, authenticated, service_role;
grant execute on function public.xp_for_level(n integer) to authenticated, public, service_role;

-- ---- v41.27: squadra dell'evento, «Grazie», Albo, esperienza (stesso testo di supabase/migrate-v41.27.sql) ----
-- v41.27 — «Squadra dell'evento»: chi ha ideato, organizzato, narrato o dato una mano a ogni evento;
--
-- Tabelle nuove (RLS attiva, nessun accesso diretto: si legge e si scrive solo con le funzioni qui sotto)
--   evento_squadra(evento_id, member_id, ruolo, ruolo_libero)   ruolo fra quelli proposti oppure 'libero' + testo 1–40 caratteri
--   evento_grazie(evento_id, member_id)                          un «Grazie» per socio per evento
-- Regole decise:
--   • squadra: la modifica lo staff (admin o moderatori), anche per eventi passati; massimo 60 righe per evento
--   • «Grazie»: solo dopo l'inizio, evento non annullato, con almeno una persona in squadra, da chi ha una prenotazione
--     confermata o è stato segnato presente; chi è nella squadra di quell'evento non può ringraziare (non ci si ringrazia da soli)
--   • evento «svolto»: iniziato, non annullato, con almeno 1 presenza segnata → vale per badge ed esperienza
--   • esperienza: 15 XP per il primo ruolo (20 se torneo) + 5 per ogni altro ruolo nello stesso evento; tetto 25 a evento (30 se torneo)
--   • badge (nessuna esperienza extra): Ideatore, Organizzatore, Narratore, Braccio destro → bronzo 1, argento 5, oro 15 eventi svolti;
--     Prima volta → 1 evento svolto in squadra; Il più ringraziato → bronzo 10, argento 50, oro 150 «Grazie» ricevuti

-- 1) tabelle
create table if not exists public.evento_squadra(
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null references public.eventi(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  ruolo text not null,
  ruolo_libero text,
  created_at timestamptz not null default now(),
  created_by uuid default auth.uid()
);
create table if not exists public.evento_grazie(
  evento_id uuid not null references public.eventi(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (evento_id, member_id)
);
do $m$ begin
  if not exists (select 1 from pg_constraint where conname='evento_squadra_ruolo_chk') then
    alter table public.evento_squadra add constraint evento_squadra_ruolo_chk check (
      (ruolo in ('ideatore','organizzatore','narratore','arbitro','locandina','allestimento','aiuto') and ruolo_libero is null)
      or (ruolo='libero' and ruolo_libero is not null and char_length(btrim(ruolo_libero)) between 1 and 40
          and ruolo_libero = btrim(ruolo_libero) and public.txt_ok(ruolo_libero,40) and ruolo_libero !~ '[<>]'));
  end if;
end $m$;
create unique index if not exists evento_squadra_uni on public.evento_squadra(evento_id, member_id, ruolo, lower(coalesce(ruolo_libero,'')));
create index if not exists evento_squadra_member on public.evento_squadra(member_id);
create index if not exists evento_grazie_member on public.evento_grazie(member_id);
alter table public.evento_squadra enable row level security;
alter table public.evento_grazie enable row level security;
revoke all on table public.evento_squadra from public, anon, authenticated;
revoke all on table public.evento_grazie from public, anon, authenticated;
grant all on table public.evento_squadra to service_role;
grant all on table public.evento_grazie to service_role;

-- 2) funzioni di supporto (interne)
create or replace function public.ev_svolto(p_evento uuid) returns boolean
 language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.eventi e where e.id=p_evento and e.inizio<now() and not coalesce(e.annullato,false)
                and exists(select 1 from public.evento_pren p where p.evento_id=e.id and p.presente)) $$;
create or replace function public.ev_famiglia(r text) returns text language sql immutable set search_path = public as $$
  select case when r in ('ideatore','organizzatore','narratore') then r else 'braccio' end $$;
revoke all on function public.ev_svolto(uuid) from public, anon, authenticated;
revoke all on function public.ev_famiglia(text) from public, anon, authenticated;
grant execute on function public.ev_svolto(uuid) to service_role;
grant execute on function public.ev_famiglia(text) to service_role;

-- 3) staff: aggiungi / togli
create or replace function public.evento_squadra_aggiungi(p_evento uuid, p_member text, p_ruolo text, p_libero text default null)
 returns uuid language plpgsql security definer set search_path = public as $$
declare nid uuid; lib text:=nullif(btrim(regexp_replace(coalesce(p_libero,''),'\s+',' ','g')),'');
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  if not exists(select 1 from public.eventi where id=p_evento) then raise exception 'Evento non trovato' using errcode='22023'; end if;
  if not exists(select 1 from public.members where id=p_member) then raise exception 'Socio non trovato' using errcode='22023'; end if;
  if p_ruolo is null or p_ruolo not in ('ideatore','organizzatore','narratore','arbitro','locandina','allestimento','aiuto','libero') then
    raise exception 'Ruolo non valido' using errcode='22023'; end if;
  if p_ruolo='libero' then
    if lib is null or char_length(lib)>40 or not public.txt_ok(lib,40) or lib ~ '[<>]' then
      raise exception 'Scrivi il ruolo (da 1 a 40 caratteri, senza < >)' using errcode='22023'; end if;
  else lib:=null; end if;
  if (select count(*) from public.evento_squadra where evento_id=p_evento)>=60 then
    raise exception 'Squadra al completo (massimo 60 ruoli per evento)' using errcode='22023'; end if;
  if exists(select 1 from public.evento_squadra where evento_id=p_evento and member_id=p_member and ruolo=p_ruolo and lower(coalesce(ruolo_libero,''))=lower(coalesce(lib,''))) then
    raise exception 'Questo socio ha già questo ruolo nell''evento' using errcode='23505'; end if;
  insert into public.evento_squadra(evento_id,member_id,ruolo,ruolo_libero) values (p_evento,p_member,p_ruolo,lib) returning id into nid;
  perform public.ev_log('squadra_aggiunta',p_evento,null,jsonb_build_object('member_id',p_member,'ruolo',p_ruolo,'libero',lib));
  return nid;
end $$;
create or replace function public.evento_squadra_togli(p_id uuid)
 returns void language plpgsql security definer set search_path = public as $$
declare r public.evento_squadra;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  delete from public.evento_squadra where id=p_id returning * into r;
  if not found then raise exception 'Ruolo non trovato' using errcode='22023'; end if;
  perform public.ev_log('squadra_tolta',r.evento_id,null,jsonb_build_object('member_id',r.member_id,'ruolo',r.ruolo,'libero',r.ruolo_libero));
end $$;

-- 4) lettura per la pagina evento: squadra (solo id socio + ruolo), conteggio grazie, se posso / ho ringraziato
create or replace function public.evento_squadra_info(p_evento uuid)
 returns jsonb language plpgsql stable security definer set search_path = public as $$
declare e public.eventi; mid text; st boolean:=public.is_staff(); n int; mio boolean:=false; puo boolean:=false; sq jsonb;
begin
  if auth.uid() is null or not public.can_read_app() then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  select * into e from public.eventi where id=p_evento;
  if not found or (coalesce(e.annullato,false) and not st) then return jsonb_build_object('squadra','[]'::jsonb,'grazie',0,'mio',false,'puo',false); end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'m',s.member_id,'r',s.ruolo,'l',s.ruolo_libero) order by s.created_at,s.id),'[]'::jsonb)
    into sq from public.evento_squadra s join public.members m on m.id=s.member_id where s.evento_id=p_evento and (m.active or st);
  select count(*) into n from public.evento_grazie where evento_id=p_evento;
  select id into mid from public.members where user_id=auth.uid() and user_id is not null order by id limit 1;
  if mid is not null then
    mio:=exists(select 1 from public.evento_grazie where evento_id=p_evento and member_id=mid);
    puo:=public.ev_puo_ringraziare(p_evento, mid);
  end if;
  return jsonb_build_object('squadra',sq,'grazie',n,'mio',mio,'puo',puo or mio,'iniziato',e.inizio<=now(),'svolto',public.ev_svolto(p_evento));
end $$;

create or replace function public.ev_puo_ringraziare(p_evento uuid, p_member text) returns boolean
 language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.eventi e where e.id=p_evento and e.inizio<=now() and not coalesce(e.annullato,false))
     and exists(select 1 from public.evento_squadra s where s.evento_id=p_evento)
     and not exists(select 1 from public.evento_squadra s where s.evento_id=p_evento and s.member_id=p_member)
     and exists(select 1 from public.evento_pren p join public.members m on m.id=p_member
                where p.evento_id=p_evento and p.ospite is null and (p.member_id=p_member or (p.member_id is null and p.user_id=m.user_id and m.user_id is not null))
                  and (p.presente or p.stato='confermata')) $$;
revoke all on function public.ev_puo_ringraziare(uuid,text) from public, anon, authenticated;
grant execute on function public.ev_puo_ringraziare(uuid,text) to service_role;

-- 5) «Grazie 🙌» (interruttore: un tocco mette, un altro toglie)
create or replace function public.evento_grazie_toggle(p_evento uuid)
 returns jsonb language plpgsql security definer set search_path = public as $$
declare mid text; dato boolean;
begin
  perform public.require_privacy_ok();
  mid:=public.require_active_member();
  if mid is null then raise exception 'Account non collegato a un socio' using errcode='42501'; end if;
  perform 1 from public.eventi where id=p_evento for update;
  if exists(select 1 from public.evento_grazie where evento_id=p_evento and member_id=mid) then
    delete from public.evento_grazie where evento_id=p_evento and member_id=mid; dato:=false;
  else
    if not public.ev_puo_ringraziare(p_evento, mid) then
      raise exception 'Puoi ringraziare la squadra solo dopo l''inizio di un evento a cui hai partecipato' using errcode='42501'; end if;
    insert into public.evento_grazie(evento_id,member_id) values (p_evento,mid) on conflict do nothing; dato:=true;
  end if;
  return jsonb_build_object('mio',dato,'grazie',(select count(*) from public.evento_grazie where evento_id=p_evento));
end $$;

-- 6) «Albo degli eventi»: eventi passati non annullati, più recenti per primi, con la squadra
create or replace function public.eventi_albo(p_limit int default 20, p_offset int default 0)
 returns jsonb language plpgsql stable security definer set search_path = public as $$
declare lim int:=least(greatest(coalesce(p_limit,20),1),50); off int:=least(greatest(coalesce(p_offset,0),0),10000); st boolean:=public.is_staff(); r jsonb;
begin
  if auth.uid() is null or not public.can_read_app() then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  select coalesce(jsonb_agg(x order by x->>'inizio' desc),'[]'::jsonb) into r from (
    select jsonb_build_object('id',e.id,'titolo',e.titolo,'inizio',e.inizio,'torneo',coalesce(e.torneo,false),
      'grazie',(select count(*) from public.evento_grazie g where g.evento_id=e.id),
      'squadra',(select coalesce(jsonb_agg(jsonb_build_object('m',s.member_id,'r',s.ruolo,'l',s.ruolo_libero) order by s.created_at,s.id),'[]'::jsonb)
                 from public.evento_squadra s join public.members m on m.id=s.member_id where s.evento_id=e.id and (m.active or st))) x
    from public.eventi e where e.inizio<now() and not coalesce(e.annullato,false)
    order by e.inizio desc, e.id limit lim offset off) z;
  return jsonb_build_object('eventi',r,'altri',(select count(*) from public.eventi e where e.inizio<now() and not coalesce(e.annullato,false))>off+lim);
end $$;

-- 7) profilo: contributi e badge di un socio
create or replace function public.socio_contributi(p_member text)
 returns jsonb language plpgsql stable security definer set search_path = public as $$
declare st boolean:=public.is_staff(); lst jsonb; fam jsonb; gr int; nsv int; ntot int;
begin
  if auth.uid() is null or not public.can_read_app() then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  if not exists(select 1 from public.members where id=p_member and (active or st)) then return jsonb_build_object('n',0,'eventi','[]'::jsonb,'fam','{}'::jsonb,'grazie',0,'svolti',0); end if;
  with ev as (select e.id,e.titolo,e.inizio,coalesce(e.torneo,false) torneo,
                jsonb_agg(jsonb_build_object('r',s.ruolo,'l',s.ruolo_libero) order by s.created_at,s.id) ruoli
              from public.evento_squadra s join public.eventi e on e.id=s.evento_id
              where s.member_id=p_member and e.inizio<now() and not coalesce(e.annullato,false)
              group by e.id,e.titolo,e.inizio,e.torneo)
  select count(*), coalesce(jsonb_agg(jsonb_build_object('id',id,'titolo',titolo,'inizio',inizio,'torneo',torneo,'ruoli',ruoli) order by inizio desc),'[]'::jsonb)
    into ntot, lst from (select * from ev order by inizio desc limit 100) z;
  select count(distinct evento_id)::int into ntot from public.evento_squadra s join public.eventi e on e.id=s.evento_id
    where s.member_id=p_member and e.inizio<now() and not coalesce(e.annullato,false);
  select coalesce(jsonb_object_agg(f,n),'{}'::jsonb) into fam from (
    select public.ev_famiglia(s.ruolo) f, count(distinct s.evento_id)::int n from public.evento_squadra s
     where s.member_id=p_member and public.ev_svolto(s.evento_id) group by 1) z;
  select count(distinct s.evento_id)::int into nsv from public.evento_squadra s where s.member_id=p_member and public.ev_svolto(s.evento_id);
  select count(*)::int into gr from public.evento_grazie g
    where exists(select 1 from public.evento_squadra s where s.evento_id=g.evento_id and s.member_id=p_member)
      and exists(select 1 from public.eventi e where e.id=g.evento_id and not coalesce(e.annullato,false));
  return jsonb_build_object('n',ntot,'eventi',lst,'fam',fam,'grazie',gr,'svolti',nsv);
end $$;

-- 8) esperienza: member_xp() = come prima + «squadra» (eventi svolti, con tetto per evento)
create or replace function public.squadra_xp()
 returns table(member_id text, n int, xp int) language sql stable security definer set search_path = public as $$
  with r as (select s.member_id mid, s.evento_id, coalesce(e.torneo,false) t, count(*)::int k
             from public.evento_squadra s join public.eventi e on e.id=s.evento_id join public.members m on m.id=s.member_id and m.active
             where e.inizio<now() and not coalesce(e.annullato,false)
               and exists(select 1 from public.evento_pren p where p.evento_id=e.id and p.presente)
             group by 1,2,3)
  select mid, count(*)::int, sum(least(case when t then 20 else 15 end + 5*(k-1), case when t then 30 else 25 end))::int from r group by mid $$;
revoke all on function public.squadra_xp() from public, anon, authenticated;
grant execute on function public.squadra_xp() to service_role;

create or replace function public.member_xp()
 returns table(member_id text, xp integer, level integer, dettaglio jsonb)
 language sql stable security definer set search_path to 'public' as $function$
with b as (select * from public.member_xp_cp()),
s as (select proposto_da mid,count(*)::int n from desideri where stato='arrivato' group by 1),
p as (select member_id mid, sum(xp)::int px from public.poll_xp_grant group by 1),
q as (select * from public.squadra_xp()),
x as (
  select b.*,
         s.n,
         coalesce(p.px,0) as px,
         q.n qn, coalesce(q.xp,0) qx,
         (b.xp + coalesce(40*s.n,0) + case when s.n is not null then 100 else 0 end + coalesce(p.px,0) + coalesce(q.xp,0))::int tot
    from b
    left join s on s.mid=b.member_id
    left join p on p.mid=b.member_id
    left join q on q.member_id=b.member_id
)
select member_id, tot,
  case when n is null and px=0 and qn is null then level else public.level_for_xp(tot) end,
  case
    when n is null and px=0 and qn is null then dettaglio
    else coalesce(dettaglio,'{}'::jsonb)
      || case when n is not null then jsonb_build_object(
           'scout', jsonb_build_array(n, 40*n),
           'badge', jsonb_build_array(
             coalesce((dettaglio->'badge'->>0)::int,0)+1,
             coalesce((dettaglio->'badge'->>1)::int,0)+100))
         else '{}'::jsonb end
      || case when px>0 then jsonb_build_object('sondaggi', jsonb_build_array(1, px)) else '{}'::jsonb end
      || case when qn is not null then jsonb_build_object('squadra', jsonb_build_array(qn, qx)) else '{}'::jsonb end
  end
from x $function$;

-- 9) permessi: solo utenti autenticati, mai anon/public
do $m$ declare f text; begin
  foreach f in array array['public.evento_squadra_aggiungi(uuid,text,text,text)','public.evento_squadra_togli(uuid)','public.evento_squadra_info(uuid)',
    'public.evento_grazie_toggle(uuid)','public.eventi_albo(integer,integer)','public.socio_contributi(text)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated, service_role', f);
  end loop;
end $m$;

-- ---- v41.27.1: «Grazie» anche per chi è in squadra (non per se stesso) ----
-- v41.27.1 — «Grazie 🙌»: chi è nella squadra può ringraziare i compagni, ma il suo «Grazie» non conta per lui stesso.
-- Corretto anche un errore: la prenotazione di un socio che aveva portato ospiti (colonna ospite piena) non veniva riconosciuta.

create or replace function public.ev_puo_ringraziare(p_evento uuid, p_member text) returns boolean
 language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.eventi e where e.id=p_evento and e.inizio<=now() and not coalesce(e.annullato,false))
     -- c'è almeno un compagno da ringraziare (un membro della squadra diverso da me)
     and exists(select 1 from public.evento_squadra s where s.evento_id=p_evento and s.member_id<>p_member)
     and (
       -- sono nella squadra
       exists(select 1 from public.evento_squadra s where s.evento_id=p_evento and s.member_id=p_member)
       -- oppure ho partecipato: prenotazione confermata o presenza segnata
       or exists(select 1 from public.evento_pren p join public.members m on m.id=p_member
                 where p.evento_id=p_evento and (p.member_id=p_member or (p.member_id is null and p.user_id=m.user_id and m.user_id is not null))
                   and (p.presente or p.stato='confermata'))) $$;
revoke all on function public.ev_puo_ringraziare(uuid,text) from public, anon, authenticated;
grant execute on function public.ev_puo_ringraziare(uuid,text) to service_role;

-- «Grazie» ricevuti da un socio: quelli dati dagli altri, non il proprio
create or replace function public.socio_contributi(p_member text)
 returns jsonb language plpgsql stable security definer set search_path = public as $$
declare st boolean:=public.is_staff(); lst jsonb; fam jsonb; gr int; nsv int; ntot int;
begin
  if auth.uid() is null or not public.can_read_app() then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  if not exists(select 1 from public.members where id=p_member and (active or st)) then return jsonb_build_object('n',0,'eventi','[]'::jsonb,'fam','{}'::jsonb,'grazie',0,'svolti',0); end if;
  with ev as (select e.id,e.titolo,e.inizio,coalesce(e.torneo,false) torneo,
                jsonb_agg(jsonb_build_object('r',s.ruolo,'l',s.ruolo_libero) order by s.created_at,s.id) ruoli
              from public.evento_squadra s join public.eventi e on e.id=s.evento_id
              where s.member_id=p_member and e.inizio<now() and not coalesce(e.annullato,false)
              group by e.id,e.titolo,e.inizio,e.torneo)
  select count(*), coalesce(jsonb_agg(jsonb_build_object('id',id,'titolo',titolo,'inizio',inizio,'torneo',torneo,'ruoli',ruoli) order by inizio desc),'[]'::jsonb)
    into ntot, lst from (select * from ev order by inizio desc limit 100) z;
  select count(distinct evento_id)::int into ntot from public.evento_squadra s join public.eventi e on e.id=s.evento_id
    where s.member_id=p_member and e.inizio<now() and not coalesce(e.annullato,false);
  select coalesce(jsonb_object_agg(f,n),'{}'::jsonb) into fam from (
    select public.ev_famiglia(s.ruolo) f, count(distinct s.evento_id)::int n from public.evento_squadra s
     where s.member_id=p_member and public.ev_svolto(s.evento_id) group by 1) z;
  select count(distinct s.evento_id)::int into nsv from public.evento_squadra s where s.member_id=p_member and public.ev_svolto(s.evento_id);
  select count(*)::int into gr from public.evento_grazie g
    where g.member_id<>p_member
      and exists(select 1 from public.evento_squadra s where s.evento_id=g.evento_id and s.member_id=p_member)
      and exists(select 1 from public.eventi e where e.id=g.evento_id and not coalesce(e.annullato,false));
  return jsonb_build_object('n',ntot,'eventi',lst,'fam',fam,'grazie',gr,'svolti',nsv);
end $$;
revoke all on function public.socio_contributi(text) from public, anon;
grant execute on function public.socio_contributi(text) to authenticated, service_role;

-- ---- v41.27.2: badge già visti, chiudi/riapri evento, pagina pubblica dell'evento (stesso testo di supabase/migrate-v41.27.2.sql) ----
-- v41.27.2 — avviso dei nuovi badge (elenco «già visti» sul server), «Chiudi evento» / «Riapri evento» per lo staff,
-- pagina pubblica minimale di un evento aperto a tutti (condivisione). Idempotente.

-- ============ 1) Badge già visti ============
create or replace function public.badge_chiavi_ok(a text[]) returns boolean
 language sql immutable set search_path = public as $$
  select a is not null and cardinality(a)<=600
     and coalesce((select bool_and(k is not null and k ~ '^[A-Za-z0-9][A-Za-z0-9:._-]{0,79}$') from unnest(a) k),true) $$;
revoke all on function public.badge_chiavi_ok(text[]) from public, anon, authenticated;
grant execute on function public.badge_chiavi_ok(text[]) to authenticated, service_role;

create table if not exists public.badge_visti(
  member_id text primary key references public.members(id) on delete cascade,
  chiavi text[] not null default '{}'::text[],
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now(),
  constraint badge_visti_chiavi_ok check (public.badge_chiavi_ok(chiavi))
);
alter table public.badge_visti enable row level security;
alter table public.badge_visti force row level security;
revoke all on table public.badge_visti from public, anon, authenticated;
grant all on table public.badge_visti to service_role;
-- nessuna policy: solo le due funzioni qui sotto (SECURITY DEFINER) leggono e scrivono, e solo la riga del proprio socio

create or replace function public.badge_visti_leggi() returns jsonb
 language plpgsql stable security definer set search_path = public as $$
declare mid text; r public.badge_visti;
begin
  perform public.require_privacy_ok();
  mid:=public.require_active_member();
  if mid is null then raise exception 'Account non collegato a un socio' using errcode='42501'; end if;
  select * into r from public.badge_visti where member_id=mid;
  if not found then return jsonb_build_object('inizializzato',false,'chiavi','[]'::jsonb); end if;
  return jsonb_build_object('inizializzato',true,'chiavi',to_jsonb(r.chiavi));
end $$;

create or replace function public.badge_visti_segna(p_chiavi text[]) returns jsonb
 language plpgsql security definer set search_path = public as $$
declare mid text; v text[]; tot text[]; nn int;
begin
  perform public.require_privacy_ok();
  mid:=public.require_active_member();
  if mid is null then raise exception 'Account non collegato a un socio' using errcode='42501'; end if;
  if p_chiavi is null or cardinality(p_chiavi)>300 or not public.badge_chiavi_ok(p_chiavi) then
    raise exception 'Elenco badge non valido (massimo 300 chiavi da 1 a 80 caratteri)' using errcode='22023'; end if;
  select chiavi into v from public.badge_visti where member_id=mid for update;
  v:=coalesce(v,'{}'::text[]);
  tot:=array(select distinct k from unnest(v||p_chiavi) k order by k);
  if cardinality(tot)>600 then raise exception 'Troppi badge registrati (massimo 600)' using errcode='22023'; end if;
  nn:=cardinality(tot)-cardinality(v);
  insert into public.badge_visti(member_id,chiavi) values (mid,tot)
    on conflict (member_id) do update set chiavi=excluded.chiavi, aggiornato_il=now();
  return jsonb_build_object('nuove',nn,'totale',cardinality(tot));
end $$;
revoke all on function public.badge_visti_leggi() from public, anon, authenticated;
revoke all on function public.badge_visti_segna(text[]) from public, anon, authenticated;
grant execute on function public.badge_visti_leggi() to authenticated, service_role;
grant execute on function public.badge_visti_segna(text[]) to authenticated, service_role;

-- ============ 2) Chiudi / riapri evento ============
alter table public.eventi add column if not exists concluso_il timestamptz;
alter table public.eventi add column if not exists concluso_da text;

-- guardia: concluso_il/concluso_da cambiano solo da evento_chiudi/evento_riapri; un evento concluso non si modifica
create or replace function public.eventi_guard() returns trigger
 language plpgsql set search_path = public as $$
declare rpc boolean:=coalesce(current_setting('pergioco.ev_concludi',true),'')='1';
begin
 if tg_op='INSERT' and not rpc then new.concluso_il:=null; new.concluso_da:=null; end if;
 if tg_op='UPDATE' then
  if not rpc and (new.concluso_il is distinct from old.concluso_il or new.concluso_da is distinct from old.concluso_da) then
   raise exception 'Per chiudere o riaprire un evento usa «Chiudi evento» o «Riapri evento»' using errcode='42501'; end if;
  if old.concluso_il is not null and new.concluso_il is not null then
   raise exception 'Evento concluso: riaprilo per modificarlo' using errcode='22023'; end if;
 end if;
 if (tg_op='INSERT' or new.inizio is distinct from old.inizio) and new.inizio<now() then
  raise exception 'La data dell''evento non può essere nel passato' using errcode='22023'; end if;
 if tg_op='INSERT' then new.created_by:=auth.uid(); end if;
 return new; end $$;

create or replace function public.evento_chiudi(p_evento uuid) returns jsonb
 language plpgsql security definer set search_path = public as $$
declare e public.eventi; chi text:=left(coalesce(auth.jwt()->>'email','staff'),200);
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  select * into e from public.eventi where id=p_evento for update;
  if not found then raise exception 'Evento non trovato' using errcode='22023'; end if;
  if coalesce(e.annullato,false) then raise exception 'L''evento è annullato: non si può chiudere' using errcode='22023'; end if;
  if e.inizio>now() then raise exception 'L''evento non è ancora iniziato: puoi chiuderlo solo dopo l''inizio' using errcode='22023'; end if;
  if e.concluso_il is not null then raise exception 'Evento già concluso' using errcode='22023'; end if;
  perform set_config('pergioco.ev_concludi','1',true);
  update public.eventi set concluso_il=now(), concluso_da=chi where id=p_evento;
  perform set_config('pergioco.ev_concludi','',true);
  perform public.ev_log('evento_chiuso',p_evento,null,jsonb_build_object('presenti',(select count(*) from public.evento_pren where evento_id=p_evento and presente)));
  return jsonb_build_object('concluso_il',now(),'concluso_da',chi);
end $$;

create or replace function public.evento_riapri(p_evento uuid) returns void
 language plpgsql security definer set search_path = public as $$
declare e public.eventi;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  select * into e from public.eventi where id=p_evento for update;
  if not found then raise exception 'Evento non trovato' using errcode='22023'; end if;
  if e.concluso_il is null then raise exception 'L''evento non è concluso' using errcode='22023'; end if;
  perform set_config('pergioco.ev_concludi','1',true);
  update public.eventi set concluso_il=null, concluso_da=null where id=p_evento;
  perform set_config('pergioco.ev_concludi','',true);
  perform public.ev_log('evento_riaperto',p_evento,null,jsonb_build_object('concluso_il',e.concluso_il,'concluso_da',e.concluso_da));
end $$;
revoke all on function public.evento_chiudi(uuid) from public, anon, authenticated;
revoke all on function public.evento_riapri(uuid) from public, anon, authenticated;
grant execute on function public.evento_chiudi(uuid) to authenticated, service_role;
grant execute on function public.evento_riapri(uuid) to authenticated, service_role;

-- svolto = iniziato, non annullato e (concluso dallo staff oppure almeno un presente)
create or replace function public.ev_svolto(p_evento uuid) returns boolean
 language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.eventi e where e.id=p_evento and e.inizio<now() and not coalesce(e.annullato,false)
                and (e.concluso_il is not null or exists(select 1 from public.evento_pren p where p.evento_id=e.id and p.presente))) $$;

create or replace function public.squadra_xp() returns table(member_id text, n integer, xp integer)
 language sql stable security definer set search_path = public as $$
  with r as (select s.member_id mid, s.evento_id, coalesce(e.torneo,false) t, count(*)::int k
             from public.evento_squadra s join public.eventi e on e.id=s.evento_id join public.members m on m.id=s.member_id and m.active
             where e.inizio<now() and not coalesce(e.annullato,false)
               and (e.concluso_il is not null or exists(select 1 from public.evento_pren p where p.evento_id=e.id and p.presente))
             group by 1,2,3)
  select mid, count(*)::int, sum(least(case when t then 20 else 15 end + 5*(k-1), case when t then 30 else 25 end))::int from r group by mid $$;

-- prenotazioni bloccate sugli eventi conclusi
create or replace function public.evento_prenota(p_evento uuid, p_ospiti text[] default '{}'::text[]) returns text
 language plpgsql security definer set search_path = public as $$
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
  if ev.concluso_il is not null then raise exception 'Evento concluso: prenotazioni chiuse' using errcode='22023'; end if;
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

create or replace function public.evento_annulla(p_evento uuid) returns void
 language plpgsql security definer set search_path = public as $$
declare ev public.eventi;
begin
  perform public.require_privacy_ok();
 select * into ev from public.eventi where id=p_evento;
 if not found then raise exception 'Evento non trovato'; end if;
 if ev.concluso_il is not null then raise exception 'Evento concluso: la prenotazione non si può più annullare' using errcode='22023'; end if;
 if now()>ev.chiusura then raise exception 'Prenotazioni chiuse: non è più possibile annullare' using errcode='22023'; end if;
 update public.evento_pren set stato='annullata',updated_at=now() where evento_id=p_evento and user_id=auth.uid() and stato in ('confermata','in_attesa_conferma','attesa');
 if not found then raise exception 'Nessuna prenotazione da annullare'; end if; end $$;

-- staff: niente modifiche a prenotazioni, caparre, presenze o squadra di un evento concluso (prima va riaperto)
create or replace function public.ev_non_concluso(p_evento uuid) returns void
 language plpgsql stable security definer set search_path = public as $$
begin
  if exists(select 1 from public.eventi where id=p_evento and concluso_il is not null) then
    raise exception 'Evento concluso: riaprilo con «Riapri evento» per modificarlo' using errcode='22023'; end if;
end $$;
revoke all on function public.ev_non_concluso(uuid) from public, anon, authenticated;
grant execute on function public.ev_non_concluso(uuid) to service_role;

-- (niente trigger su evento_pren/evento_squadra: le cancellazioni a cascata di soci o eventi devono restare possibili)
CREATE OR REPLACE FUNCTION public.evento_staff(p_pren uuid, p_azione text, p_importo numeric DEFAULT NULL::numeric, p_presente boolean DEFAULT NULL::boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r public.evento_pren; chi text:=coalesce(auth.jwt()->>'email','staff');
begin
  perform public.require_privacy_ok();
 if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
 select * into r from public.evento_pren where id=p_pren for update; if not found then raise exception 'Prenotazione non trovata'; end if;
 perform public.ev_non_concluso(r.evento_id);
 if p_azione in ('conferma_caparra','correggi_importo') and (p_importo is null or p_importo<0 or p_importo>10000 or p_importo<>round(p_importo,2)) then
  raise exception 'Importo non valido (tra 0 e 10000 €, massimo 2 decimali)' using errcode='22023'; end if;
 if p_azione='conferma_caparra' then
  if r.stato<>'in_attesa_conferma' then raise exception 'La prenotazione non è in attesa di conferma'; end if;
  update public.evento_pren set stato='confermata',caparra_importo=p_importo,caparra_da=chi,caparra_at=now(),updated_at=now() where id=p_pren;
  perform public.ev_log('caparra_confermata',r.evento_id,p_pren,jsonb_build_object('importo',p_importo));
 elsif p_azione='annulla_caparra' then
  if r.stato<>'confermata' or r.caparra_at is null then raise exception 'Nessuna caparra confermata da annullare'; end if;
  -- resta un posto occupato (in_attesa_conferma): il trigger promuove solo su annullata/rifiutata
  update public.evento_pren set stato='in_attesa_conferma',presente=false,caparra_importo=null,caparra_da=null,caparra_at=null,
   caparra_mod_da=chi,caparra_mod_at=now(),updated_at=now() where id=p_pren;
  perform public.ev_log('caparra_annullata',r.evento_id,p_pren,jsonb_build_object('importo_prima',r.caparra_importo,'confermata_da',r.caparra_da,'confermata_il',r.caparra_at));
 elsif p_azione='correggi_importo' then
  if r.stato<>'confermata' or r.caparra_at is null then raise exception 'Nessuna caparra confermata da correggere'; end if;
  update public.evento_pren set caparra_importo=p_importo,caparra_mod_da=chi,caparra_mod_at=now(),updated_at=now() where id=p_pren;
  perform public.ev_log('caparra_corretta',r.evento_id,p_pren,jsonb_build_object('importo_prima',r.caparra_importo,'importo',p_importo));
 elsif p_azione='rifiuta' then
  if r.stato not in ('confermata','in_attesa_conferma','attesa') then raise exception 'Prenotazione già chiusa'; end if;
  update public.evento_pren set stato='rifiutata',updated_at=now() where id=p_pren;
  perform public.ev_log('prenotazione_annullata_staff',r.evento_id,p_pren,jsonb_build_object('stato_prima',r.stato));
 elsif p_azione='presente' then
  update public.evento_pren set presente=coalesce(p_presente,true),updated_at=now() where id=p_pren;
  perform public.ev_log(case when coalesce(p_presente,true) then 'presente' else 'assente' end,r.evento_id,p_pren,null);
 else raise exception 'Azione sconosciuta'; end if; end $function$;

CREATE OR REPLACE FUNCTION public.evento_squadra_aggiungi(p_evento uuid, p_member text, p_ruolo text, p_libero text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare nid uuid; lib text:=nullif(btrim(regexp_replace(coalesce(p_libero,''),'\s+',' ','g')),'');
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  if not exists(select 1 from public.eventi where id=p_evento) then raise exception 'Evento non trovato' using errcode='22023'; end if;
  perform public.ev_non_concluso(p_evento);
  if not exists(select 1 from public.members where id=p_member) then raise exception 'Socio non trovato' using errcode='22023'; end if;
  if p_ruolo is null or p_ruolo not in ('ideatore','organizzatore','narratore','arbitro','locandina','allestimento','aiuto','libero') then
    raise exception 'Ruolo non valido' using errcode='22023'; end if;
  if p_ruolo='libero' then
    if lib is null or char_length(lib)>40 or not public.txt_ok(lib,40) or lib ~ '[<>]' then
      raise exception 'Scrivi il ruolo (da 1 a 40 caratteri, senza < >)' using errcode='22023'; end if;
  else lib:=null; end if;
  if (select count(*) from public.evento_squadra where evento_id=p_evento)>=60 then
    raise exception 'Squadra al completo (massimo 60 ruoli per evento)' using errcode='22023'; end if;
  if exists(select 1 from public.evento_squadra where evento_id=p_evento and member_id=p_member and ruolo=p_ruolo and lower(coalesce(ruolo_libero,''))=lower(coalesce(lib,''))) then
    raise exception 'Questo socio ha già questo ruolo nell''evento' using errcode='23505'; end if;
  insert into public.evento_squadra(evento_id,member_id,ruolo,ruolo_libero) values (p_evento,p_member,p_ruolo,lib) returning id into nid;
  perform public.ev_log('squadra_aggiunta',p_evento,null,jsonb_build_object('member_id',p_member,'ruolo',p_ruolo,'libero',lib));
  return nid;
end $function$;

CREATE OR REPLACE FUNCTION public.evento_squadra_togli(p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r public.evento_squadra;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  select * into r from public.evento_squadra where id=p_id;
  if found then perform public.ev_non_concluso(r.evento_id); end if;
  delete from public.evento_squadra where id=p_id returning * into r;
  if not found then raise exception 'Ruolo non trovato' using errcode='22023'; end if;
  perform public.ev_log('squadra_tolta',r.evento_id,null,jsonb_build_object('member_id',r.member_id,'ruolo',r.ruolo,'libero',r.ruolo_libero));
end $function$;

-- ============ 3) Pagina pubblica dell'evento (condivisione) ============
-- Solo per id (niente elenco), solo eventi «aperti a tutti» non annullati e non più vecchi di 60 giorni.
-- Restituisce SOLO titolo, data/ora, luogo, descrizione e locandina (https): nessun dato di soci, squadra, partecipanti, quote o posti.
create or replace function public.evento_pubblico(p_id uuid) returns jsonb
 language sql stable security definer set search_path = public as $$
  select jsonb_build_object('titolo',left(e.titolo,120),'inizio',e.inizio,'luogo',left(e.luogo,150),'descrizione',left(e.descrizione,3000),
           'immagine',case when char_length(e.immagine)<=500 and e.immagine ~ '^https://[^\s<>"''\\]+$' then e.immagine end,'concluso',e.concluso_il is not null)
    from public.eventi e
   where e.id=p_id and not coalesce(e.annullato,false) and not coalesce(e.solo_soci,false) and e.inizio>now()-interval '60 days' $$;
revoke all on function public.evento_pubblico(uuid) from public;
grant execute on function public.evento_pubblico(uuid) to anon, authenticated, service_role;

-- ---- v41.27.3: copertine degli eventi (bucket «copertine») — stesso testo di supabase/migrate-v41.27.3.sql ----
-- v41.27.3 — Copertine degli eventi caricate dall'app (invece del solo link).
-- Bucket pubblico in lettura «copertine» (file ≤ 600 KB, solo WebP/JPEG/PNG); scrivere (caricare, sostituire, cancellare) può solo lo staff.
-- Percorso dei file: eventi/<id evento>/<codice casuale>.webp  (il codice cambia a ogni caricamento: niente cache vecchia).
-- Il campo eventi.immagine accetta ancora qualunque link https; se il link punta a uno Storage Supabase deve essere
-- una copertina di QUESTO evento nel bucket «copertine» (stessa forma del percorso sopra).
-- Nessuna nuova funzione RPC: lo staff scrive direttamente su eventi (RLS eventi_staff) e sul bucket (policy sotto).

-- 1) Bucket
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('copertine', 'copertine', true, 614400, array['image/webp','image/jpeg','image/png'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- 2) Policy su storage.objects: solo staff, con privacy accettata, solo percorsi eventi/<uuid>/<codice>.<ext>
--    La lettura dei file è pubblica tramite l'URL del bucket pubblico (non serve una policy SELECT per anon e soci:
--    non possono nemmeno elencare i file). La SELECT per lo staff serve a sostituire/cancellare (DELETE ... RETURNING).
drop policy if exists copertine_select on storage.objects;
create policy copertine_select on storage.objects
  for select to authenticated
  using (bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff());

drop policy if exists copertine_insert on storage.objects;
create policy copertine_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff()
    and name ~ '^eventi/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$'
  );

drop policy if exists copertine_update on storage.objects;
create policy copertine_update on storage.objects
  for update to authenticated
  using (bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff())
  with check (
    bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff()
    and name ~ '^eventi/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$'
  );

drop policy if exists copertine_delete on storage.objects;
create policy copertine_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff());

-- 3) Il link della copertina: se è uno Storage Supabase, deve essere una copertina di QUESTO evento
alter table public.eventi drop constraint if exists eventi_immagine_storage_chk;
alter table public.eventi add constraint eventi_immagine_storage_chk check (
  immagine is null
  or immagine !~* '^https://[^/]*supabase\.(co|in)(/|$)'
  or immagine ~ ('^https://[a-z0-9]{20}\.supabase\.co/storage/v1/object/public/copertine/eventi/' || id::text || '/[a-z0-9]{6,20}\.(webp|jpg|png)$')
);

-- 4) Traccia nel registro eventi quando lo staff cambia o toglie una copertina caricata
create or replace function public.eventi_copertina_log() returns trigger
 language plpgsql security definer set search_path = public as $$
begin
  if new.immagine is distinct from old.immagine
     and (coalesce(old.immagine,'') ~ '/storage/v1/object/public/copertine/' or coalesce(new.immagine,'') ~ '/storage/v1/object/public/copertine/') then
    perform public.ev_log('copertina_cambiata', new.id,
      null, jsonb_build_object('caricata', coalesce(new.immagine,'') ~ '/storage/v1/object/public/copertine/',
                               'prima', coalesce(old.immagine,'') ~ '/storage/v1/object/public/copertine/'));
  end if;
  return null;
end $$;
revoke all on function public.eventi_copertina_log() from public, anon, authenticated;
drop trigger if exists eventi_copertina_log on public.eventi;
create trigger eventi_copertina_log after update of immagine on public.eventi
  for each row execute function public.eventi_copertina_log();

-- ---- storage: bucket privati ----
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('profile-photos', 'profile-photos', false, 524288, '{image/webp,image/jpeg,image/png}'::text[])
  on conflict (id) do update set public = excluded.public, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

-- ---- aggiornamento 0001 (stesso testo di supabase/aggiornamenti/0001_registro_aggiornamenti.sql) ----
-- 0001_registro_aggiornamenti.sql — registro degli aggiornamenti applicati (primo aggiornamento = punto di partenza / «baseline»).
-- Generico: nessun dato, nessun nome, indirizzo o riferimento di una singola associazione.
-- Idempotente: si può rieseguire senza errori e senza cambiare le righe già presenti.
-- Eseguire dentro UNA transazione (begin … commit): lo farà lo script di aggiornamento.

-- 1) Registro: una riga per ogni aggiornamento numerato applicato a questo database.
create table if not exists public.aggiornamenti_applicati (
  numero        integer     not null,
  nome          text        not null,
  checksum      text        not null,
  applicato_il  timestamptz not null default now(),
  applicato_da  text
);

do $agg$ begin
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_pkey' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_pkey primary key (numero);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_numero_chk' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_numero_chk check (numero > 0);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_nome_chk' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_nome_chk check (nome ~ '^[0-9]{4}_[a-z0-9_]{1,80}\.sql$');
  end if;
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_checksum_chk' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_checksum_chk check (checksum ~ '^[0-9a-f]{64}$');
  end if;
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_da_chk' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_da_chk check (applicato_da is null or char_length(applicato_da) between 1 and 80);
  end if;
end $agg$;

comment on table public.aggiornamenti_applicati is 'Registro degli aggiornamenti numerati applicati al database. Lo scrivono solo gli script di aggiornamento; nessuna lettura o scrittura dall''app.';

-- 2) Sicurezza: RLS attiva e NESSUNA policy; nessun privilegio per public, anon e authenticated.
--    (Il proprietario della tabella e gli script che usano l'API di gestione scrivono comunque.)
alter table public.aggiornamenti_applicati enable row level security;
revoke all on table public.aggiornamenti_applicati from public, anon, authenticated;
grant all on table public.aggiornamenti_applicati to service_role;

-- 3) Punto di partenza: questo aggiornamento risulta applicato.
--    checksum = sha256 (esadecimale minuscolo) di QUESTO file, calcolato con il valore del checksum sostituito da 64 zeri
--    (così il file può contenere il proprio checksum). Se la riga esiste già non viene toccata.
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da)
values (1, '0001_registro_aggiornamenti.sql', 'af1a91326fe537ca8e00c917fdafaccc46dcd6cbfb5eb9bc730add4dcd07c85d', 'baseline')
on conflict (numero) do nothing;

-- ---- aggiornamento 0002 (stesso testo di supabase/aggiornamenti/0002_stato_aggiornamenti.sql) ----
-- 0002_stato_aggiornamenti.sql — lo staff può sapere a che punto è il database (ultimo aggiornamento numerato applicato).
-- L'app lo confronta con il numero che si aspetta e, se il database è indietro, avvisa solo lo staff.
-- Generico, nessun dato. Idempotente. Funzione di sola lettura: SECURITY DEFINER con search_path fisso, controllo staff,
-- niente anon; il registro resta illeggibile dal client (la funzione lo legge con i diritti del proprietario).

create or replace function public.aggiornamenti_stato() returns jsonb
 language plpgsql stable security definer set search_path = public as $function$
begin
  if not public.is_staff() then raise exception 'Solo admin o moderatori'; end if;
  return jsonb_build_object('ultimo', coalesce((select max(numero) from public.aggiornamenti_applicati), 0));
end $function$;

revoke all on function public.aggiornamenti_stato() from public, anon, authenticated, service_role;
grant execute on function public.aggiornamenti_stato() to authenticated, service_role;
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (2, '0002_stato_aggiornamenti.sql', 'de7b820f5794a348550b8725804ff3104a0963818ae646abd5164c3c4b56ed28', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0003 (stesso testo di supabase/aggiornamenti/0003_suggerimenti_ospiti_staff.sql) ----
-- 0003_suggerimenti_ospiti_staff.sql — v41.29.0
-- BP-41 Suggerimenti anonimi (scheda Community) e BP-42 Ospiti inseriti dallo staff negli eventi.
-- Generico, nessun dato dell'associazione. Idempotente. Tutto dentro la transazione dello script di aggiornamento.

-- ===================== BP-41: suggerimenti anonimi =====================
create table if not exists public.suggerimenti (
  id uuid primary key default gen_random_uuid(),
  autore uuid not null,
  testo text not null,
  stato text not null default 'nuovo',
  nascosto boolean not null default false,
  nascosto_il timestamptz,
  creato_il timestamptz not null default clock_timestamp(),
  stato_il timestamptz not null default now()
);
do $i$ begin
  if not exists (select 1 from pg_constraint where conname='suggerimenti_testo_chk' and conrelid='public.suggerimenti'::regclass) then
    alter table public.suggerimenti add constraint suggerimenti_testo_chk check (char_length(testo) between 1 and 1000 and public.txt_ok(testo, 1000));
  end if;
  if not exists (select 1 from pg_constraint where conname='suggerimenti_stato_chk' and conrelid='public.suggerimenti'::regclass) then
    alter table public.suggerimenti add constraint suggerimenti_stato_chk check (stato in ('nuovo','valutazione','fatto','scartato'));
  end if;
end $i$;
create index if not exists suggerimenti_autore_idx on public.suggerimenti (autore, creato_il desc);
create index if not exists suggerimenti_creato_idx on public.suggerimenti (creato_il desc);

-- registro delle rivelazioni dell'autore (solo superadmin, solo messaggi nascosti)
create table if not exists public.suggerimenti_log (
  id bigint generated always as identity primary key,
  suggerimento_id uuid not null,
  azione text not null,
  chi uuid,
  quando timestamptz not null default now()
);
do $i$ begin
  if not exists (select 1 from pg_constraint where conname='suggerimenti_log_azione_chk' and conrelid='public.suggerimenti_log'::regclass) then
    alter table public.suggerimenti_log add constraint suggerimenti_log_azione_chk check (azione in ('rivelato','nascosto','ripristinato'));
  end if;
end $i$;

-- tabelle non leggibili direttamente: RLS attiva, nessuna policy, nessun privilegio per anon/authenticated
alter table public.suggerimenti enable row level security;
alter table public.suggerimenti_log enable row level security;
revoke all on table public.suggerimenti from public, anon, authenticated;
revoke all on table public.suggerimenti_log from public, anon, authenticated;
grant all on table public.suggerimenti to service_role;
grant all on table public.suggerimenti_log to service_role;

-- il socio: il proprio ultimo suggerimento e se può inviarne un altro
create or replace function public.suggerimenti_miei() returns jsonb
 language plpgsql stable security definer set search_path = public as $function$
declare u public.suggerimenti;
begin
  if auth.uid() is null then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  select * into u from public.suggerimenti where autore = auth.uid() order by creato_il desc limit 1;
  return jsonb_build_object(
    'puo_inviare', not exists (select 1 from public.suggerimenti where autore = auth.uid() and stato = 'nuovo' and not nascosto),
    'ultimo', case when u.id is null then null else jsonb_build_object('id', u.id, 'testo', u.testo, 'stato', u.stato, 'nascosto', u.nascosto, 'creato_il', u.creato_il, 'stato_il', u.stato_il) end);
end $function$;

-- il socio invia: un solo suggerimento «nuovo» alla volta (controllo nel database, con blocco per evitare doppi invii)
create or replace function public.suggerimento_invia(p_testo text) returns jsonb
 language plpgsql security definer set search_path = public as $function$
declare t text := btrim(regexp_replace(coalesce(p_testo, ''), '\r\n?', E'\n', 'g')); nid uuid;
begin
  perform public.require_privacy_ok();
  if char_length(t) < 1 then raise exception 'Scrivi il tuo suggerimento' using errcode='22023'; end if;
  if char_length(t) > 1000 then raise exception 'Il suggerimento può avere al massimo 1000 caratteri' using errcode='22023'; end if;
  if not public.txt_ok(t, 1000) then raise exception 'Il suggerimento contiene caratteri non ammessi' using errcode='22023'; end if;
  perform pg_advisory_xact_lock(hashtext('suggerimenti:' || auth.uid()::text));
  if exists (select 1 from public.suggerimenti where autore = auth.uid() and stato = 'nuovo' and not nascosto) then
    raise exception 'Hai già un suggerimento in attesa: potrai inviarne un altro quando lo staff lo avrà preso in carico' using errcode='23505';
  end if;
  insert into public.suggerimenti(autore, testo) values (auth.uid(), t) returning id into nid;
  return jsonb_build_object('id', nid, 'stato', 'nuovo');
end $function$;

-- lo staff: lista SENZA autore (la colonna autore non viene mai restituita)
create or replace function public.suggerimenti_staff() returns jsonb
 language plpgsql stable security definer set search_path = public as $function$
declare sup boolean := public.is_superadmin();
begin
  if not public.is_staff() then raise exception 'Solo admin o moderatori' using errcode='42501'; end if;
  return jsonb_build_object('superadmin', sup, 'lista', coalesce((
    select jsonb_agg(jsonb_build_object('id', s.id, 'testo', s.testo, 'stato', s.stato, 'creato_il', s.creato_il, 'stato_il', s.stato_il)
                     || case when sup then jsonb_build_object('nascosto', s.nascosto) else '{}'::jsonb end
                     order by s.creato_il desc)
      from public.suggerimenti s where sup or not s.nascosto), '[]'::jsonb));
end $function$;

create or replace function public.suggerimento_stato(p_id uuid, p_stato text) returns void
 language plpgsql security definer set search_path = public as $function$
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin o moderatori' using errcode='42501'; end if;
  if p_stato is null or p_stato not in ('nuovo','valutazione','fatto','scartato') then raise exception 'Stato non valido' using errcode='22023'; end if;
  update public.suggerimenti set stato = p_stato, stato_il = now() where id = p_id and (not nascosto or public.is_superadmin());
  if not found then raise exception 'Suggerimento non trovato' using errcode='22023'; end if;
end $function$;

-- solo superadmin: nasconde (o ripristina) un messaggio offensivo; nascosto = non blocca più un nuovo invio dell'autore
create or replace function public.suggerimento_nascondi(p_id uuid, p_nascosto boolean default true) returns void
 language plpgsql security definer set search_path = public as $function$
declare n boolean := coalesce(p_nascosto, true);
begin
  perform public.require_privacy_ok();
  if not public.is_superadmin() then raise exception 'Solo il superadmin' using errcode='42501'; end if;
  update public.suggerimenti set nascosto = n, nascosto_il = case when n then now() end where id = p_id;
  if not found then raise exception 'Suggerimento non trovato' using errcode='22023'; end if;
  insert into public.suggerimenti_log(suggerimento_id, azione, chi) values (p_id, case when n then 'nascosto' else 'ripristinato' end, auth.uid());
end $function$;

-- solo superadmin, solo per un messaggio nascosto: rivela l'autore e registra la consultazione
create or replace function public.suggerimento_rivela(p_id uuid) returns jsonb
 language plpgsql security definer set search_path = public as $function$
declare s public.suggerimenti; m record;
begin
  perform public.require_privacy_ok();
  if not public.is_superadmin() then raise exception 'Solo il superadmin' using errcode='42501'; end if;
  select * into s from public.suggerimenti where id = p_id;
  if not found then raise exception 'Suggerimento non trovato' using errcode='22023'; end if;
  if not s.nascosto then raise exception 'L''autore si può vedere solo per un messaggio nascosto' using errcode='42501'; end if;
  insert into public.suggerimenti_log(suggerimento_id, azione, chi) values (p_id, 'rivelato', auth.uid());
  select mm.id, mm.nome, mm.cognome, mm.soprannome into m from public.members mm where mm.user_id = s.autore limit 1;
  return jsonb_build_object('member_id', m.id, 'nome', nullif(btrim(concat_ws(' ', m.nome, m.cognome)), ''), 'soprannome', m.soprannome,
                            'email', (select u.email from auth.users u where u.id = s.autore));
end $function$;

-- solo superadmin: registro delle consultazioni
create or replace function public.suggerimenti_log_lista() returns jsonb
 language plpgsql stable security definer set search_path = public as $function$
begin
  if not public.is_superadmin() then raise exception 'Solo il superadmin' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('suggerimento_id', l.suggerimento_id, 'azione', l.azione, 'quando', l.quando,
                     'chi', (select u.email from auth.users u where u.id = l.chi)) order by l.quando desc)
                   from (select * from public.suggerimenti_log order by quando desc limit 200) l), '[]'::jsonb);
end $function$;

revoke all on function public.suggerimenti_miei() from public, anon, authenticated, service_role;
revoke all on function public.suggerimento_invia(text) from public, anon, authenticated, service_role;
revoke all on function public.suggerimenti_staff() from public, anon, authenticated, service_role;
revoke all on function public.suggerimento_stato(uuid, text) from public, anon, authenticated, service_role;
revoke all on function public.suggerimento_nascondi(uuid, boolean) from public, anon, authenticated, service_role;
revoke all on function public.suggerimento_rivela(uuid) from public, anon, authenticated, service_role;
revoke all on function public.suggerimenti_log_lista() from public, anon, authenticated, service_role;
grant execute on function public.suggerimenti_miei() to authenticated, service_role;
grant execute on function public.suggerimento_invia(text) to authenticated, service_role;
grant execute on function public.suggerimenti_staff() to authenticated, service_role;
grant execute on function public.suggerimento_stato(uuid, text) to authenticated, service_role;
grant execute on function public.suggerimento_nascondi(uuid, boolean) to authenticated, service_role;
grant execute on function public.suggerimento_rivela(uuid) to authenticated, service_role;
grant execute on function public.suggerimenti_log_lista() to authenticated, service_role;

-- ===================== BP-42: ospiti inseriti dallo staff =====================
-- Oggi gli ospiti stanno dentro la prenotazione di un socio (evento_pren.ospiti_nomi) e ogni prenotazione conta 1 posto per il socio:
-- per inserire ospiti senza che lo staff sia iscritto serve una tabella a parte. Ogni riga = un ospite = un posto.
create table if not exists public.evento_ospiti_staff (
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null references public.eventi(id) on delete cascade,
  nome text not null,
  inserito_da uuid,
  inserito_member text references public.members(id) on delete set null,
  inserito_nome text,
  stato text not null default 'confermata',
  presente boolean not null default false,
  creato_il timestamptz not null default clock_timestamp(),
  tolto_il timestamptz,
  tolto_da text
);
do $i$ begin
  if not exists (select 1 from pg_constraint where conname='evento_ospiti_staff_nome_chk' and conrelid='public.evento_ospiti_staff'::regclass) then
    alter table public.evento_ospiti_staff add constraint evento_ospiti_staff_nome_chk check (char_length(nome) between 1 and 80 and public.txt_ok(nome, 80));
  end if;
  if not exists (select 1 from pg_constraint where conname='evento_ospiti_staff_stato_chk' and conrelid='public.evento_ospiti_staff'::regclass) then
    alter table public.evento_ospiti_staff add constraint evento_ospiti_staff_stato_chk check (stato in ('confermata','tolto'));
  end if;
  if not exists (select 1 from pg_constraint where conname='evento_ospiti_staff_ins_nome_chk' and conrelid='public.evento_ospiti_staff'::regclass) then
    alter table public.evento_ospiti_staff add constraint evento_ospiti_staff_ins_nome_chk check (inserito_nome is null or public.txt_ok(inserito_nome, 200));
  end if;
end $i$;
create index if not exists evento_ospiti_staff_evento_idx on public.evento_ospiti_staff (evento_id, stato);
alter table public.evento_ospiti_staff enable row level security;
revoke all on table public.evento_ospiti_staff from public, anon, authenticated;
grant all on table public.evento_ospiti_staff to service_role;

-- posti occupati: prenotazioni attive (+ i loro ospiti) + ospiti inseriti dallo staff
create or replace function public.ev_occupati(e uuid) returns integer
 language sql stable security definer set search_path = public as $function$
  select (coalesce((select sum(1 + cardinality(ospiti_nomi)) from public.evento_pren where evento_id = e and stato in ('confermata','in_attesa_conferma')), 0)
        + coalesce((select count(*) from public.evento_ospiti_staff where evento_id = e and stato = 'confermata'), 0))::int $function$;

-- info evento: «nomi» invariato; in più il numero di ospiti dello staff (nessun nome nuovo esposto ai soci)
create or replace function public.evento_info(p_evento uuid) returns jsonb
 language sql stable security definer set search_path = public as $function$
  select case when exists(select 1 from public.eventi where id = p_evento and (public.is_staff() or inizio > now() - interval '12 hours')) then jsonb_build_object(
    'occupati', public.ev_occupati(p_evento),
    'attesa', (select count(*) from public.evento_pren where evento_id = p_evento and stato = 'attesa'),
    'presenti', (select count(*) + coalesce(sum(cardinality(ospiti_nomi)), 0) from public.evento_pren where evento_id = p_evento and presente)
              + (select count(*) from public.evento_ospiti_staff where evento_id = p_evento and presente and stato = 'confermata'),
    'ospiti_staff', (select count(*) from public.evento_ospiti_staff where evento_id = p_evento and stato = 'confermata'),
    'nomi', coalesce((select jsonb_agg(jsonb_build_object('member_id', p.member_id, 'ospite', cardinality(p.ospiti_nomi) > 0, 'n_ospiti', cardinality(p.ospiti_nomi)) order by p.created_at)
                      from public.evento_pren p where p.evento_id = p_evento and p.stato in ('confermata','in_attesa_conferma')), '[]'::jsonb)) end $function$;

create or replace function public.evento_ospiti_staff_lista(p_evento uuid) returns jsonb
 language plpgsql stable security definer set search_path = public as $function$
begin
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', o.id, 'nome', o.nome, 'inserito_member', o.inserito_member,
             'inserito_nome', coalesce((select nullif(btrim(concat_ws(' ', m.nome, m.cognome)), '') from public.members m where m.id = o.inserito_member), o.inserito_nome),
             'stato', o.stato, 'presente', o.presente, 'creato_il', o.creato_il) order by o.creato_il)
           from public.evento_ospiti_staff o where o.evento_id = p_evento and o.stato = 'confermata'), '[]'::jsonb);
end $function$;

create or replace function public.evento_ospiti_staff_aggiungi(p_evento uuid, p_nomi text[]) returns integer
 language plpgsql security definer set search_path = public as $function$
declare ev public.eventi; g text[]; n int; mid text; mn text;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  if p_nomi is null or cardinality(p_nomi) = 0 then raise exception 'Scrivi il nome di almeno un ospite' using errcode='22023'; end if;
  if cardinality(p_nomi) > 10 then raise exception 'Al massimo 10 ospiti per volta' using errcode='22023'; end if;
  g := array(select btrim(regexp_replace(t, '\s+', ' ', 'g')) from unnest(p_nomi) with ordinality u(t, i) order by i);
  if exists (select 1 from unnest(g) t where t is null or t = '') then raise exception 'Scrivi il nome di ogni ospite' using errcode='22023'; end if;
  if not public.ev_nomi_ok(g) then raise exception 'Nome ospite non valido (massimo 80 caratteri)' using errcode='22023'; end if;
  n := cardinality(g);
  select * into ev from public.eventi where id = p_evento for update;
  if not found or ev.annullato then raise exception 'Evento non disponibile' using errcode='22023'; end if;
  perform public.ev_non_concluso(p_evento);
  if ev.inizio < now() - interval '12 hours' then raise exception 'Evento già passato' using errcode='22023'; end if;
  if ev.max_ospiti = 0 then raise exception 'Ospiti non ammessi per questo evento' using errcode='22023'; end if;
  if exists (select 1 from public.evento_pren where evento_id = p_evento and stato = 'attesa') then
    raise exception 'Ci sono persone in lista d''attesa: prima vanno loro' using errcode='22023'; end if;
  if public.ev_occupati(p_evento) + n > ev.posti then raise exception 'Posti insufficienti: liberi %', greatest(ev.posti - public.ev_occupati(p_evento), 0) using errcode='22023'; end if;
  select id into mid from public.members where user_id = auth.uid() limit 1;
  mn := left(coalesce(auth.jwt() ->> 'email', 'staff'), 200);
  insert into public.evento_ospiti_staff(evento_id, nome, inserito_da, inserito_member, inserito_nome)
    select p_evento, t, auth.uid(), mid, mn from unnest(g) t;
  perform public.ev_log('ospiti_staff_aggiunti', p_evento, null, jsonb_build_object('n', n));
  return n;
end $function$;

create or replace function public.evento_ospiti_staff_togli(p_id uuid) returns void
 language plpgsql security definer set search_path = public as $function$
declare o public.evento_ospiti_staff;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  select * into o from public.evento_ospiti_staff where id = p_id for update;
  if not found or o.stato <> 'confermata' then raise exception 'Ospite non trovato' using errcode='22023'; end if;
  perform public.ev_non_concluso(o.evento_id);
  update public.evento_ospiti_staff set stato = 'tolto', presente = false, tolto_il = now(), tolto_da = left(coalesce(auth.jwt() ->> 'email', 'staff'), 200) where id = p_id;
  perform public.ev_log('ospite_staff_tolto', o.evento_id, null, jsonb_build_object('ospite_id', p_id));
  perform public.ev_promuovi(o.evento_id);
end $function$;

create or replace function public.evento_ospiti_staff_presente(p_id uuid, p_presente boolean) returns void
 language plpgsql security definer set search_path = public as $function$
declare o public.evento_ospiti_staff;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  select * into o from public.evento_ospiti_staff where id = p_id for update;
  if not found or o.stato <> 'confermata' then raise exception 'Ospite non trovato' using errcode='22023'; end if;
  perform public.ev_non_concluso(o.evento_id);
  update public.evento_ospiti_staff set presente = coalesce(p_presente, true) where id = p_id;
end $function$;

revoke all on function public.evento_ospiti_staff_lista(uuid) from public, anon, authenticated, service_role;
revoke all on function public.evento_ospiti_staff_aggiungi(uuid, text[]) from public, anon, authenticated, service_role;
revoke all on function public.evento_ospiti_staff_togli(uuid) from public, anon, authenticated, service_role;
revoke all on function public.evento_ospiti_staff_presente(uuid, boolean) from public, anon, authenticated, service_role;
grant execute on function public.evento_ospiti_staff_lista(uuid) to authenticated, service_role;
grant execute on function public.evento_ospiti_staff_aggiungi(uuid, text[]) to authenticated, service_role;
grant execute on function public.evento_ospiti_staff_togli(uuid) to authenticated, service_role;
grant execute on function public.evento_ospiti_staff_presente(uuid, boolean) to authenticated, service_role;
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (3, '0003_suggerimenti_ospiti_staff.sql', '591aaceead6bbe14378ad6f9354b1b2e2818f030e0cc9058b7ca14644579efd5', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0004 (stesso testo di supabase/aggiornamenti/0004_chiudi_funzioni_servizio.sql) ----
-- 0004_chiudi_funzioni_servizio.sql — v41.29.2
-- Chiude 18 vecchie funzioni di servizio che chi non ha fatto l'accesso (anon) poteva eseguire solo per il permesso
-- predefinito di PostgreSQL a PUBLIC (=X), e in alcuni casi per un permesso esplicito ad anon.
-- Sono funzioni trigger, controlli dei vincoli CHECK o funzioni interne: nessuna è chiamata dall'app come RPC.
-- Regole: REVOKE da PUBLIC e anon per tutte; EXECUTE resta ad authenticated solo dove serve davvero, cioè per le funzioni
-- usate nei vincoli CHECK (il controllo gira con i diritti di chi scrive) o chiamate da funzioni SECURITY INVOKER usate nei CHECK.
-- Le funzioni trigger non hanno bisogno di alcun permesso. Restano invariate le 5 funzioni ammesse per anon:
-- evento_pubblico, privacy_testo, reset_password_with_code, plays_sfida_check, sfide_check.
-- Generico, nessun dato. Idempotente.

-- ---- funzioni trigger: nessun permesso necessario ----
revoke all on function public.antero_albo_fill() from public, anon, authenticated;
revoke all on function public.antero_mecc_norm() from public, anon, authenticated;
revoke all on function public.eventi_ospiti_sync() from public, anon, authenticated;
revoke all on function public.evento_pren_ospiti_sync() from public, anon, authenticated;
revoke all on function public.game_meta_check() from public, anon, authenticated;
revoke all on function public.members_photo_off_trg() from public, anon, authenticated;
revoke all on function public.mpg_stamp() from public, anon, authenticated;

-- ---- funzioni interne chiamate solo da funzioni SECURITY DEFINER (girano con i diritti del proprietario) o non usate ----
revoke all on function public.level_for_xp(integer) from public, anon, authenticated;
revoke all on function public.xp_for_level(integer) from public, anon, authenticated;
revoke all on function public.photo_path_norm(text) from public, anon, authenticated;
revoke all on function public.photo_path_valid(text, uuid) from public, anon, authenticated;
revoke all on function public.libro_norm(text) from public, anon, authenticated;

-- ---- funzioni usate nei vincoli CHECK: restano eseguibili dagli utenti che hanno fatto l'accesso ----
revoke all on function public.txt_ok(text, integer) from public, anon;
grant execute on function public.txt_ok(text, integer) to authenticated, service_role;
revoke all on function public.txt_arr_ok(text[], integer, integer) from public, anon;
grant execute on function public.txt_arr_ok(text[], integer, integer) to authenticated, service_role;
revoke all on function public.int_arr_ok(integer[], integer, integer, integer) from public, anon;
grant execute on function public.int_arr_ok(integer[], integer, integer, integer) to authenticated, service_role;
revoke all on function public.pg_valid_game_ids(text[]) from public, anon;
grant execute on function public.pg_valid_game_ids(text[]) to authenticated, service_role;
revoke all on function public.sf_valid_ids(text[], integer, integer) from public, anon;
grant execute on function public.sf_valid_ids(text[], integer, integer) to authenticated, service_role;
revoke all on function public.plays_scores_ok(jsonb) from public, anon;
grant execute on function public.plays_scores_ok(jsonb) to authenticated, service_role;

-- ---- nuove funzioni: non più eseguibili da PUBLIC per impostazione predefinita ----
-- Il permesso predefinito a PUBLIC è globale: va tolto senza IN SCHEMA (con IN SCHEMA non avrebbe effetto).
-- Vale per le funzioni create dal ruolo postgres, che è quello che crea le funzioni dell'app.
alter default privileges revoke execute on functions from public;
alter default privileges in schema public revoke execute on functions from anon;
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (4, '0004_chiudi_funzioni_servizio.sql', '8958e72dd392ddb5c672c961960ba8c554e8c4a3b851203cd15802217c372835', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0005 (stesso testo di supabase/aggiornamenti/0005_badge_donatori.sql) ----
-- 0005_badge_donatori.sql — v41.30.0
-- Badge per chi sostiene l'associazione con donazioni (in denaro o in oggetti): 4 livelli assegnati A MANO dallo staff,
-- senza soglie. Un solo livello per socio; lo staff può alzarlo, abbassarlo o toglierlo (livello 0).
-- Nell'app NON si salvano importi né dettagli delle donazioni: solo il livello, come ricompensa del sistema esistente.
-- Riusa il sistema delle ricompense (ricompense, socio_ricompense, socio_ricompensa_scelte, ricompense_stato).
--   - nuove icone ammesse: gemma-ametista, gemma-rubino, gemma-diamante, lavatrice (riservate ai livelli donatore)
--   - nuovo avatar ammesso: lavatrice-av (riservato al livello 4, sbloccato solo da quel livello)
--   - ricompense donatore-1 … donatore-4: si gestiscono SOLO con staff_donatore_livello (le funzioni generiche le rifiutano)
--   - vincolo DB: al massimo un livello donatore per socio (indice unico parziale)
-- Righe di catalogo: questo file NON inserisce dati. Le 4 righe donatore-1…4 le crea (o riallinea) la funzione
-- staff_donatore_livello al primo uso, dentro la stessa transazione dell'assegnazione (vedi README, «Eccezioni»).
-- Generico, nessun dato dell'associazione. Idempotente. Tutto dentro la transazione dello script di aggiornamento.

-- ---- elenchi chiusi di icone e avatar ----
create or replace function public.rc_icona_ok(p text)
 returns boolean language sql immutable set search_path = public as $function$
  select p is null or p in (
    'socio-fondatore-b','pioniere','tester','dado-5','dado-5-past',
    'coppa','d20','pergamena','clessidra','lanterna',
    'gemma-ametista','gemma-rubino','gemma-diamante','lavatrice'
  );
$function$;
create or replace function public.rc_avatar_ok(p text)
 returns boolean language sql immutable set search_path = public as $function$
  select p is null or p in (
    'custode-arco','esploratore-e','re-dei-meeple','inventore','golem-dadi',
    'cartografa','cavaliere','maga','ladra','drago','pirata','alchimista',
    'base-meeple-navy','base-meeple-oro','base-meeple-teal',
    'lavatrice-av'
  );
$function$;
-- restano eseguibili da authenticated (usate nei vincoli CHECK e in update_my_profile), mai da anon/PUBLIC
revoke all on function public.rc_icona_ok(text) from public, anon;
grant execute on function public.rc_icona_ok(text) to authenticated, service_role;
revoke all on function public.rc_avatar_ok(text) from public, anon;
grant execute on function public.rc_avatar_ok(text) to authenticated, service_role;

alter table public.ricompense drop constraint if exists ricompense_avatar_chk;
alter table public.ricompense add constraint ricompense_avatar_chk CHECK (((cardinality(avatar_sbloccati) <= 8) AND ((cardinality(avatar_sbloccati) = 0) OR (avatar_sbloccati <@ ARRAY['custode-arco'::text, 'esploratore-e'::text, 're-dei-meeple'::text, 'inventore'::text, 'golem-dadi'::text, 'cartografa'::text, 'cavaliere'::text, 'maga'::text, 'ladra'::text, 'drago'::text, 'pirata'::text, 'alchimista'::text, 'base-meeple-navy'::text, 'base-meeple-oro'::text, 'base-meeple-teal'::text, 'lavatrice-av'::text]))));

-- ---- livelli donatore: identificativi, icone e avatar riservati ----
create or replace function public.rc_donatore_id(p text)
 returns boolean language sql immutable set search_path = public as $function$
  select coalesce(p ~ '^donatore-[1-4]$', false);
$function$;
create or replace function public.rc_donatore_riservato(p text)
 returns boolean language sql immutable set search_path = public as $function$
  select coalesce(p in ('gemma-ametista','gemma-rubino','gemma-diamante','lavatrice','lavatrice-av'), false);
$function$;
revoke all on function public.rc_donatore_id(text) from public, anon, authenticated;
revoke all on function public.rc_donatore_riservato(text) from public, anon, authenticated;

-- al massimo UN livello donatore per socio (vale anche per scritture concorrenti)
create unique index if not exists socio_ricompense_un_donatore on public.socio_ricompense (member_id)
  where ricompensa_id ~ '^donatore-[1-4]$';

-- catalogo dei 4 livelli: crea o riallinea le righe (chiamata solo da staff_donatore_livello)
create or replace function public.rc_donatori_catalogo()
 returns void language plpgsql set search_path = public as $function$
begin
  insert into public.ricompense(id,nome,titolo,icona,colore_nome,cornice,sfondo,avatar_sbloccati,visibile,modo,modo_param,priorita)
  values
    ('donatore-1','Sostenitore','Sostenitore','gemma-ametista',null,null,null,'{}'::text[],true,'manuale','{}'::jsonb,40),
    ('donatore-2','Mecenate','Mecenate','gemma-rubino',null,null,null,'{}'::text[],true,'manuale','{}'::jsonb,45),
    ('donatore-3','Benefattore','Benefattore','gemma-diamante',null,null,null,'{}'::text[],true,'manuale','{}'::jsonb,50),
    ('donatore-4','Chi più spende meno spende','Chi più spende meno spende','lavatrice',null,'oro',null,array['lavatrice-av'],true,'manuale','{}'::jsonb,55)
  on conflict (id) do update set
    nome=excluded.nome, titolo=excluded.titolo, icona=excluded.icona, colore_nome=excluded.colore_nome,
    cornice=excluded.cornice, sfondo=excluded.sfondo, avatar_sbloccati=excluded.avatar_sbloccati,
    visibile=excluded.visibile, modo=excluded.modo, modo_param=excluded.modo_param, priorita=excluded.priorita;
end
$function$;
revoke all on function public.rc_donatori_catalogo() from public, anon, authenticated;

-- ---- RPC dello staff: imposta il livello donatore (0 = nessun badge) ----
create or replace function public.staff_donatore_livello(p_member text, p_livello integer)
 returns jsonb language plpgsql security definer set search_path = public as $function$
declare
  v_id text;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if p_member is null or p_member !~ '^[A-Za-z0-9_-]{1,64}$' then raise exception 'Socio non valido'; end if;
  if p_livello is null or p_livello not between 0 and 4 then raise exception 'Livello non valido: scegli da 0 a 4'; end if;
  -- blocca la riga del socio: due modifiche contemporanee sullo stesso socio vanno in fila
  perform 1 from public.members where id=p_member for update;
  if not found then raise exception 'Socio non trovato'; end if;
  perform public.rc_donatori_catalogo();
  v_id := case when p_livello > 0 then 'donatore-' || p_livello end;
  delete from public.socio_ricompensa_scelte
   where member_id=p_member and public.rc_donatore_id(ricompensa_id) and ricompensa_id is distinct from v_id;
  delete from public.socio_ricompense
   where member_id=p_member and public.rc_donatore_id(ricompensa_id) and ricompensa_id is distinct from v_id;
  if v_id is not null then
    insert into public.socio_ricompense(member_id, ricompensa_id, assegnata_da, auto)
    values (p_member, v_id, auth.uid(), false)
    on conflict (member_id, ricompensa_id) do nothing;
  end if;
  -- avatar riservato a un livello che il socio non ha più: torna alle iniziali o alla foto
  update public.members m set avatar=null
   where m.id=p_member and m.avatar is not null and public.rc_donatore_riservato(m.avatar)
     and not exists (select 1 from public.socio_ricompense a join public.ricompense r on r.id=a.ricompensa_id
                     where a.member_id=p_member and r.visibile and m.avatar = any(r.avatar_sbloccati));
  return jsonb_build_object('member_id', p_member, 'livello', p_livello);
end
$function$;
revoke all on function public.staff_donatore_livello(text, integer) from public, anon;
grant execute on function public.staff_donatore_livello(text, integer) to authenticated, service_role;

-- ---- le funzioni generiche delle ricompense non toccano i livelli donatore ----
CREATE OR REPLACE FUNCTION public.ricompensa_assegna(p_member text, p_ricompensa text, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if p_member is null or p_member !~ '^[A-Za-z0-9_-]{1,64}$' then raise exception 'Socio non valido'; end if;
  if p_ricompensa is null or p_ricompensa !~ '^[a-z0-9-]{2,40}$' then raise exception 'Ricompensa non valida'; end if;
  if public.rc_donatore_id(p_ricompensa) then
    raise exception 'Il badge donatore si cambia dal profilo del socio (Badge donatore)';
  end if;
  if public.rc_solo_admin(p_ricompensa) and not public.is_admin() then
    raise exception 'Solo gli admin possono assegnare o revocare questa ricompensa' using errcode='42501';
  end if;
  if not exists (select 1 from public.members where id=p_member) then raise exception 'Socio non trovato'; end if;
  if not exists (select 1 from public.ricompense where id=p_ricompensa) then raise exception 'Ricompensa non trovata'; end if;
  if coalesce(p_on, true) then
    insert into public.socio_ricompense(member_id, ricompensa_id, assegnata_da, auto)
    values (p_member, p_ricompensa, auth.uid(), false)
    on conflict (member_id, ricompensa_id) do nothing;
  else
    delete from public.socio_ricompense where member_id=p_member and ricompensa_id=p_ricompensa;
    delete from public.socio_ricompensa_scelte where member_id=p_member and ricompensa_id=p_ricompensa;
  end if;
end
$function$;
CREATE OR REPLACE FUNCTION public.ricompensa_elimina(p_id text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if p_id is null or p_id !~ '^[a-z0-9-]{2,40}$' then raise exception 'Identificativo non valido'; end if;
  if public.rc_donatore_id(p_id) then
    raise exception 'I livelli donatore non si eliminano: si tolgono ai soci dal loro profilo';
  end if;
  if public.rc_solo_admin(p_id) and not public.is_admin() then
    raise exception 'Solo gli admin possono modificare questa ricompensa' using errcode='42501';
  end if;
  delete from public.ricompense where id=p_id;
  if not found then raise exception 'Ricompensa non trovata'; end if;
end
$function$;
CREATE OR REPLACE FUNCTION public.ricompensa_salva(p jsonb)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_id text;
  v_nome text;
  v_titolo text;
  v_icona text;
  v_colore text;
  v_cornice text;
  v_sfondo text;
  v_avatar text[];
  v_vis boolean;
  v_modo text;
  v_param jsonb;
  v_pri integer;
  v_av text;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if public.rc_solo_admin(lower(btrim(coalesce(p->>'id','')))) and not public.is_admin() then
    raise exception 'Solo gli admin possono modificare questa ricompensa' using errcode='42501';
  end if;
  if p is null or jsonb_typeof(p)<>'object' then
    raise exception 'Dati non validi';
  end if;
  v_id := lower(btrim(coalesce(p->>'id','')));
  if v_id is null or v_id !~ '^[a-z0-9-]{2,40}$' then
    raise exception 'Identificativo non valido';
  end if;
  if public.rc_donatore_id(v_id) then
    raise exception 'I livelli donatore sono fissi e non si modificano da qui';
  end if;
  v_nome := left(btrim(coalesce(p->>'nome','')), 60);
  if char_length(v_nome) not between 2 and 60 then
    raise exception 'Nome non valido';
  end if;
  v_titolo := nullif(left(btrim(coalesce(p->>'titolo','')), 60), '');
  v_icona := nullif(btrim(coalesce(p->>'icona','')), '');
  if not public.rc_icona_ok(v_icona) then raise exception 'Icona non valida'; end if;
  if public.rc_donatore_riservato(v_icona) then raise exception 'Icona riservata ai livelli donatore'; end if;
  v_colore := nullif(lower(btrim(coalesce(p->>'colore',''))), '');
  if not public.rc_colore_ok(v_colore) then raise exception 'Colore non valido'; end if;
  v_cornice := nullif(btrim(coalesce(p->>'cornice','')), '');
  if v_cornice is not null and v_cornice not in ('oro','navy','doppio','alloro') then
    raise exception 'Cornice non valida';
  end if;
  v_sfondo := nullif(btrim(coalesce(p->>'sfondo','')), '');
  if v_sfondo is not null and v_sfondo not in ('navy-gold','navy','gold','teal','verde','bordeaux','viola') then
    raise exception 'Sfondo non valido';
  end if;
  v_avatar := array[]::text[];
  if p ? 'avatar' and jsonb_typeof(p->'avatar')='array' then
    if jsonb_array_length(p->'avatar')>8 then raise exception 'Troppi avatar'; end if;
    for v_av in select jsonb_array_elements_text(p->'avatar') loop
      v_av := btrim(v_av);
      if not public.rc_avatar_ok(v_av) then raise exception 'Avatar non valido'; end if;
      if public.rc_donatore_riservato(v_av) then raise exception 'Avatar riservato ai livelli donatore'; end if;
      if not (v_av = any(v_avatar)) then v_avatar := v_avatar || v_av; end if;
    end loop;
  end if;
  v_vis := coalesce((p->>'visibile')::boolean, true);
  v_modo := coalesce(nullif(btrim(p->>'modo'),''), 'manuale');
  if v_modo not in ('manuale','tessera_entro','ruolo') then raise exception 'Modo non valido'; end if;
  v_param := coalesce(p->'modo_param', '{}'::jsonb);
  if jsonb_typeof(v_param)<>'object' then raise exception 'Parametri non validi'; end if;
  if v_modo='tessera_entro' then
    if coalesce(v_param->>'entro','') !~ '^\d{4}-\d{2}-\d{2}$' then
      raise exception 'Data di scadenza non valida';
    end if;
  end if;
  v_pri := coalesce(nullif(p->>'priorita','')::int, 0);
  if v_pri not between 0 and 1000 then raise exception 'Priorità non valida'; end if;

  insert into public.ricompense(id,nome,titolo,icona,colore_nome,cornice,sfondo,avatar_sbloccati,visibile,modo,modo_param,priorita)
  values (v_id,v_nome,v_titolo,v_icona,v_colore,v_cornice,v_sfondo,v_avatar,v_vis,v_modo,v_param,v_pri)
  on conflict (id) do update set
    nome=excluded.nome, titolo=excluded.titolo, icona=excluded.icona,
    colore_nome=excluded.colore_nome, cornice=excluded.cornice, sfondo=excluded.sfondo,
    avatar_sbloccati=excluded.avatar_sbloccati, visibile=excluded.visibile,
    modo=excluded.modo, modo_param=excluded.modo_param, priorita=excluded.priorita;
  return v_id;
end
$function$;
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (5, '0005_badge_donatori.sql', 'e146dd13cbbcfd6acf8412072ae15fbedb4f09f7226aea41f94a71b261def16d', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0006 (stesso testo di supabase/aggiornamenti/0006_eventi_prenota_socio_sostituisci_ospite.sql) ----
-- 0006_eventi_prenota_socio_sostituisci_ospite.sql — v41.31.0
-- Prenotazione di un socio da parte dello staff (solo soci attivi con account; se evento pieno va in lista d'attesa)
-- e sostituzione di un ospite (portato da un socio o inserito dallo staff) con un socio registrato.
-- Generico, nessun dato dell'associazione. Idempotente. Tutto dentro la transazione dello script di aggiornamento.

-- ---- colonne facoltative di tracciabilità su evento_pren (user_id resta NOT NULL) ----
alter table public.evento_pren add column if not exists creata_da_staff text;
alter table public.evento_pren add column if not exists da_ospite text;

do $i$ begin
  if not exists (select 1 from pg_constraint where conname = 'evento_pren_creata_staff_chk' and conrelid = 'public.evento_pren'::regclass) then
    alter table public.evento_pren add constraint evento_pren_creata_staff_chk
      check (creata_da_staff is null or public.txt_ok(creata_da_staff, 200));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'evento_pren_da_ospite_chk' and conrelid = 'public.evento_pren'::regclass) then
    alter table public.evento_pren add constraint evento_pren_da_ospite_chk
      check (da_ospite is null or public.txt_ok(da_ospite, 80));
  end if;
end $i$;

-- ---- 1) Lo staff prenota un socio attivo con account (anche a prenotazioni chiuse, finché non concluso/annullato) ----
create or replace function public.evento_staff_prenota(
  p_evento uuid,
  p_member text,
  p_ospiti text[] default '{}'::text[]
) returns text
 language plpgsql security definer set search_path = public as $function$
declare
  ev public.eventi;
  mem record;
  g text[];
  n int;
  st text;
  pid uuid;
  chi text := left(coalesce(auth.jwt() ->> 'email', 'staff'), 200);
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then
    raise exception 'Solo admin e moderatori' using errcode = '42501';
  end if;

  if p_ospiti is not null and cardinality(p_ospiti) > 10 then
    raise exception 'Troppi ospiti' using errcode = '22023';
  end if;
  g := coalesce(
    array(select btrim(regexp_replace(t, '\s+', ' ', 'g'))
            from unnest(coalesce(p_ospiti, '{}'::text[])) with ordinality u(t, i) order by i),
    '{}'::text[]
  );
  if exists (select 1 from unnest(g) t where t is null or t = '') then
    raise exception 'Scrivi il nome di ogni ospite' using errcode = '22023';
  end if;
  if not public.ev_nomi_ok(g) then
    raise exception 'Nome ospite non valido (massimo 80 caratteri)' using errcode = '22023';
  end if;
  n := cardinality(g);

  select * into ev from public.eventi where id = p_evento for update;
  if not found or ev.annullato then
    raise exception 'Evento non disponibile' using errcode = '22023';
  end if;
  perform public.ev_non_concluso(p_evento);

  select id, user_id, active, sospeso into mem from public.members where id = p_member;
  if not found then
    raise exception 'Socio non trovato' using errcode = '22023';
  end if;
  if not mem.active or coalesce(mem.sospeso, false) then
    raise exception 'Socio non attivo' using errcode = '22023';
  end if;
  if mem.user_id is null then
    raise exception 'Il socio non ha ancora un account nell''app' using errcode = '22023';
  end if;

  if n > 0 and ev.max_ospiti = 0 then
    raise exception 'Ospiti non ammessi' using errcode = '22023';
  end if;
  if n > ev.max_ospiti then
    raise exception 'Puoi portare al massimo % ospiti', ev.max_ospiti using errcode = '22023';
  end if;
  if 1 + n > ev.posti then
    raise exception 'Posti insufficienti: l''evento ha % posti', ev.posti using errcode = '22023';
  end if;

  if exists (
    select 1 from public.evento_pren
     where evento_id = p_evento
       and (user_id = mem.user_id or member_id = mem.id)
       and stato in ('confermata', 'in_attesa_conferma', 'attesa')
  ) then
    raise exception 'Questo socio è già prenotato' using errcode = '23505';
  end if;

  if exists (select 1 from public.evento_pren where evento_id = p_evento and stato = 'attesa')
     or public.ev_occupati(p_evento) + 1 + n > ev.posti then
    st := 'attesa';
  elsif coalesce(ev.quota, 0) > 0 or coalesce(ev.caparra, 0) > 0
        or (n > 0 and coalesce(ev.quota_ospiti, 0) > 0) then
    st := 'in_attesa_conferma';
  else
    st := 'confermata';
  end if;

  insert into public.evento_pren(evento_id, user_id, member_id, ospite, ospiti_nomi, stato, creata_da_staff)
  values (p_evento, mem.user_id, mem.id, g[1], g, st, chi)
  returning id into pid;

  perform public.ev_log('prenotazione_da_staff', p_evento, pid,
    jsonb_build_object('member_id', mem.id, 'stato', st, 'n_ospiti', n));
  return st;
end $function$;

-- ---- 2) Lo staff sostituisce un ospite (di un socio o dello staff) con un socio attivo con account ----
create or replace function public.evento_ospite_sostituisci(
  p_evento uuid,
  p_tipo text,
  p_rif uuid,
  p_member text,
  p_indice integer default null
) returns text
 language plpgsql security definer set search_path = public as $function$
declare
  ev public.eventi;
  mem record;
  src public.evento_pren;
  os public.evento_ospiti_staff;
  esis public.evento_pren;
  nuovi_osp text[];
  nome_osp text;
  st_posto text;
  pres_osp boolean := false;
  pid uuid;
  esito text;
  chi text := left(coalesce(auth.jwt() ->> 'email', 'staff'), 200);
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then
    raise exception 'Solo admin e moderatori' using errcode = '42501';
  end if;
  if p_tipo is null or p_tipo not in ('socio', 'staff') then
    raise exception 'Tipo ospite non valido' using errcode = '22023';
  end if;

  select * into ev from public.eventi where id = p_evento for update;
  if not found or ev.annullato then
    raise exception 'Evento non disponibile' using errcode = '22023';
  end if;
  perform public.ev_non_concluso(p_evento);

  select id, user_id, active, sospeso into mem from public.members where id = p_member;
  if not found then
    raise exception 'Socio non trovato' using errcode = '22023';
  end if;
  if not mem.active or coalesce(mem.sospeso, false) then
    raise exception 'Socio non attivo' using errcode = '22023';
  end if;
  if mem.user_id is null then
    raise exception 'Il socio non ha ancora un account nell''app' using errcode = '22023';
  end if;

  if p_tipo = 'socio' then
    select * into src from public.evento_pren where id = p_rif and evento_id = p_evento for update;
    if not found or src.stato not in ('confermata', 'in_attesa_conferma', 'attesa') then
      raise exception 'Prenotazione ospitante non trovata o non attiva' using errcode = '22023';
    end if;
    if p_indice is null or p_indice < 1 or p_indice > cardinality(src.ospiti_nomi) then
      raise exception 'Ospite non trovato nella prenotazione' using errcode = '22023';
    end if;
    nome_osp := src.ospiti_nomi[p_indice];
    nuovi_osp := coalesce(
      array(select t from unnest(src.ospiti_nomi) with ordinality u(t, i) where i <> p_indice order by i),
      '{}'::text[]
    );
    update public.evento_pren
       set ospiti_nomi = nuovi_osp,
           ospite = nuovi_osp[1],
           updated_at = now()
     where id = src.id;
    st_posto := src.stato;
  else
    select * into os from public.evento_ospiti_staff where id = p_rif and evento_id = p_evento for update;
    if not found or os.stato <> 'confermata' then
      raise exception 'Ospite non trovato' using errcode = '22023';
    end if;
    nome_osp := os.nome;
    pres_osp := os.presente;
    update public.evento_ospiti_staff
       set stato = 'tolto',
           presente = false,
           tolto_il = now(),
           tolto_da = chi
     where id = os.id;
    st_posto := 'confermata';
  end if;

  select * into esis
    from public.evento_pren
   where evento_id = p_evento
     and (user_id = mem.user_id or member_id = mem.id)
     and stato in ('confermata', 'in_attesa_conferma', 'attesa')
     for update;

  if not found then
    insert into public.evento_pren(
      evento_id, user_id, member_id, ospite, ospiti_nomi, stato, presente, creata_da_staff, da_ospite
    ) values (
      p_evento, mem.user_id, mem.id, null, '{}'::text[], st_posto,
      (p_tipo = 'staff' and pres_osp and st_posto = 'confermata'),
      chi, left(nome_osp, 80)
    ) returning id into pid;
    esito := st_posto;
  elsif esis.stato = 'attesa' then
    pid := esis.id;
    if st_posto in ('confermata', 'in_attesa_conferma')
       and (cardinality(esis.ospiti_nomi) = 0
            or public.ev_occupati(p_evento) + 1 + cardinality(esis.ospiti_nomi) <= ev.posti) then
      update public.evento_pren
         set stato = st_posto,
             da_ospite = left(nome_osp, 80),
             updated_at = now()
       where id = esis.id;
      esito := 'promossa';
    else
      perform public.ev_promuovi(p_evento);
      esito := 'attesa';
    end if;
  else
    pid := esis.id;
    if st_posto in ('confermata', 'in_attesa_conferma') then
      perform public.ev_promuovi(p_evento);
    end if;
    esito := 'gia_prenotato';
  end if;

  perform public.ev_log('ospite_sostituito_da_socio', p_evento, pid,
    jsonb_build_object('tipo', p_tipo, 'rif', p_rif, 'ospite', left(nome_osp, 80), 'member_id', mem.id, 'esito', esito));
  return esito;
end $function$;

revoke all on function public.evento_staff_prenota(uuid, text, text[]) from public, anon, authenticated, service_role;
revoke all on function public.evento_ospite_sostituisci(uuid, text, uuid, text, integer) from public, anon, authenticated, service_role;
grant execute on function public.evento_staff_prenota(uuid, text, text[]) to authenticated, service_role;
grant execute on function public.evento_ospite_sostituisci(uuid, text, uuid, text, integer) to authenticated, service_role;
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (6, '0006_eventi_prenota_socio_sostituisci_ospite.sql', '9d530e252654a8eebc63beece74ae9770703b0924f43ec190dabacfadfc6256a', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0007 (stesso testo di supabase/aggiornamenti/0007_modulo_quiz_t1.sql) ----
-- 0007_modulo_quiz_t1.sql — v41.32.0
-- Modulo Quiz (Tappa 1, live agli eventi): libreria quiz dello staff, sessioni agganciate agli eventi con copia congelata
-- delle domande, partecipanti e risposte, punteggio calcolato solo lato server, esperienza ai partecipanti alla conclusione.
-- Generico, nessun dato dell'associazione. Idempotente. Tutto dentro la transazione dello script di aggiornamento.

-- ======================= TABELLE =======================
create table if not exists public.quiz_libreria (
  id uuid primary key default gen_random_uuid(),
  titolo text not null,
  creato_da uuid default auth.uid(),
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now(),
  constraint quiz_libreria_titolo_chk check (char_length(btrim(titolo)) between 1 and 120 and public.txt_ok(titolo, 120))
);

create table if not exists public.quiz_libreria_domande (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quiz_libreria(id) on delete cascade,
  ordine integer not null,
  tipo text not null,
  testo text not null,
  opzioni jsonb not null,
  corrette jsonb not null default '[]'::jsonb,
  immagine text,
  punti_doppi boolean not null default false,
  secondi_guida integer not null default 20,
  constraint quiz_lib_dom_ordine_uq unique (quiz_id, ordine),
  constraint quiz_lib_dom_tipo_chk check (tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio')),
  constraint quiz_lib_dom_testo_chk check (char_length(btrim(testo)) between 1 and 300 and public.txt_ok(testo, 300)),
  constraint quiz_lib_dom_opz_chk check (jsonb_typeof(opzioni) = 'array' and jsonb_array_length(opzioni) between 2 and 4),
  constraint quiz_lib_dom_corr_chk check (jsonb_typeof(corrette) = 'array'),
  constraint quiz_lib_dom_img_chk check (immagine is null or immagine ~ '^quiz/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$'),
  constraint quiz_lib_dom_sec_chk check (secondi_guida between 5 and 120)
);
create index if not exists quiz_libreria_domande_img_idx on public.quiz_libreria_domande (immagine) where immagine is not null;

create table if not exists public.quiz_sessioni (
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null unique references public.eventi(id) on delete cascade,
  libreria_id uuid references public.quiz_libreria(id) on delete set null,
  titolo text not null,
  codice_stanza text not null unique,
  modalita text not null default 'live',
  stato text not null default 'bozza',
  domanda_corrente_idx integer not null default -1,
  domanda_aperta_il timestamptz,
  exp_assegnata boolean not null default false,
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now(),
  constraint quiz_sessioni_codice_chk check (codice_stanza ~ '^PG-[A-Z0-9]{4}$'),
  constraint quiz_sessioni_modalita_chk check (modalita in ('live','asincrono')),
  constraint quiz_sessioni_stato_chk check (stato in ('bozza','lobby','domanda_aperta','risposta_chiusa','classifica','conclusa')),
  constraint quiz_sessioni_titolo_chk check (char_length(btrim(titolo)) between 1 and 120 and public.txt_ok(titolo, 120))
);

create table if not exists public.quiz_sessione_domande (
  id uuid primary key default gen_random_uuid(),
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  ordine integer not null,
  tipo text not null,
  testo text not null,
  opzioni jsonb not null,
  corrette jsonb not null default '[]'::jsonb,
  immagine text,
  punti_doppi boolean not null default false,
  secondi_guida integer not null default 20,
  constraint quiz_ses_dom_ordine_uq unique (sessione_id, ordine),
  constraint quiz_ses_dom_tipo_chk check (tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio')),
  constraint quiz_ses_dom_testo_chk check (char_length(btrim(testo)) between 1 and 300 and public.txt_ok(testo, 300)),
  constraint quiz_ses_dom_opz_chk check (jsonb_typeof(opzioni) = 'array' and jsonb_array_length(opzioni) between 2 and 4),
  constraint quiz_ses_dom_corr_chk check (jsonb_typeof(corrette) = 'array'),
  constraint quiz_ses_dom_img_chk check (immagine is null or immagine ~ '^quiz/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$'),
  constraint quiz_ses_dom_sec_chk check (secondi_guida between 5 and 120)
);
create index if not exists quiz_sessione_domande_img_idx on public.quiz_sessione_domande (immagine) where immagine is not null;

create table if not exists public.quiz_partecipanti (
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  user_id uuid not null,
  member_id text not null references public.members(id) on delete cascade,
  nome text not null,
  punteggio integer not null default 0,
  risposte_giuste integer not null default 0,
  entrato_il timestamptz not null default now(),
  primary key (sessione_id, user_id),
  constraint quiz_part_nome_chk check (public.txt_ok(nome, 80))
);

create table if not exists public.quiz_risposte (
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  domanda_id uuid not null references public.quiz_sessione_domande(id) on delete cascade,
  user_id uuid not null,
  risposta jsonb not null,
  corretta boolean,
  punti integer not null default 0,
  ms integer,
  risposto_il timestamptz not null default clock_timestamp(),
  primary key (sessione_id, domanda_id, user_id),
  constraint quiz_risp_arr_chk check (jsonb_typeof(risposta) = 'array')
);

create table if not exists public.quiz_xp_grant (
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  xp integer not null,
  awarded_at timestamptz not null default now(),
  primary key (sessione_id, member_id),
  constraint quiz_xp_grant_xp_chk check (xp between 1 and 50)
);

-- RLS attiva su tutte; nessun accesso diretto dalle API: si passa solo dalle funzioni (SECURITY DEFINER).
alter table public.quiz_libreria enable row level security;
alter table public.quiz_libreria_domande enable row level security;
alter table public.quiz_sessioni enable row level security;
alter table public.quiz_sessione_domande enable row level security;
alter table public.quiz_partecipanti enable row level security;
alter table public.quiz_risposte enable row level security;
alter table public.quiz_xp_grant enable row level security;
revoke all on table public.quiz_libreria, public.quiz_libreria_domande, public.quiz_sessioni, public.quiz_sessione_domande,
  public.quiz_partecipanti, public.quiz_risposte, public.quiz_xp_grant from public, anon, authenticated;
grant all on table public.quiz_libreria, public.quiz_libreria_domande, public.quiz_sessioni, public.quiz_sessione_domande,
  public.quiz_partecipanti, public.quiz_risposte, public.quiz_xp_grant to service_role;

-- Realtime leggero: un «segnale» per sessione (solo stato e versione, nessuna domanda né risposta).
create table if not exists public.quiz_segnali (
  sessione_id uuid primary key references public.quiz_sessioni(id) on delete cascade,
  stato text not null,
  versione integer not null default 0,
  aggiornato_il timestamptz not null default now()
);
alter table public.quiz_segnali enable row level security;
revoke all on table public.quiz_segnali from public, anon, authenticated;
grant select on table public.quiz_segnali to authenticated;
grant all on table public.quiz_segnali to service_role;
drop policy if exists quiz_segnali_lettura on public.quiz_segnali;
create policy quiz_segnali_lettura on public.quiz_segnali for select to authenticated
  using (public.privacy_is_ok() and public.can_read_app());

create or replace function public.quiz_segnale() returns trigger
 language plpgsql security definer set search_path = public, pg_temp as $function$
begin
  insert into public.quiz_segnali(sessione_id, stato, versione, aggiornato_il)
  values (new.id, new.stato, 1, clock_timestamp())
  on conflict (sessione_id) do update set stato = excluded.stato, versione = public.quiz_segnali.versione + 1, aggiornato_il = excluded.aggiornato_il;
  return new;
end $function$;
revoke all on function public.quiz_segnale() from public, anon, authenticated;
drop trigger if exists quiz_sessioni_segnale on public.quiz_sessioni;
create trigger quiz_sessioni_segnale after insert or update on public.quiz_sessioni
  for each row execute function public.quiz_segnale();

-- segnale anche quando arriva una risposta o un partecipante (contatori «X / Y» e lobby), senza cambiare stato
create or replace function public.quiz_segnale_figli() returns trigger
 language plpgsql security definer set search_path = public, pg_temp as $function$
begin
  update public.quiz_segnali set versione = versione + 1, aggiornato_il = clock_timestamp() where sessione_id = new.sessione_id;
  return new;
end $function$;
revoke all on function public.quiz_segnale_figli() from public, anon, authenticated;
drop trigger if exists quiz_risposte_segnale on public.quiz_risposte;
create trigger quiz_risposte_segnale after insert on public.quiz_risposte
  for each row execute function public.quiz_segnale_figli();
drop trigger if exists quiz_partecipanti_segnale on public.quiz_partecipanti;
create trigger quiz_partecipanti_segnale after insert on public.quiz_partecipanti
  for each row execute function public.quiz_segnale_figli();

do $i$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'quiz_segnali') then
    alter publication supabase_realtime add table public.quiz_segnali;
  end if;
end $i$;
alter table public.quiz_segnali replica identity full;

-- ======================= STORAGE IMMAGINI =======================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('quiz-immagini', 'quiz-immagini', false, 307200, array['image/webp','image/jpeg','image/png'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists quiz_immagini_select on storage.objects;
create policy quiz_immagini_select on storage.objects for select to authenticated
  using (bucket_id = 'quiz-immagini' and public.privacy_is_ok() and public.can_read_app());
drop policy if exists quiz_immagini_insert on storage.objects;
create policy quiz_immagini_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'quiz-immagini' and public.privacy_is_ok() and public.is_staff()
    and name ~ '^quiz/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$');
drop policy if exists quiz_immagini_delete on storage.objects;
create policy quiz_immagini_delete on storage.objects for delete to authenticated
  using (bucket_id = 'quiz-immagini' and public.privacy_is_ok() and public.is_staff());

-- ======================= INTERRUTTORE MODULO =======================
create or replace function public.moduli_valid(v jsonb)
 returns boolean language plpgsql immutable set search_path = public, pg_temp as $function$
declare k text; m jsonb;
begin
  if v is null or jsonb_typeof(v)<>'object' then return false; end if;
  for k in select jsonb_object_keys(v) loop
    if k not in ('coppa','sfida','libri','quiz') then return false; end if;
    m:=v->k; if jsonb_typeof(m)<>'object' then return false; end if;
    if exists(select 1 from jsonb_object_keys(m) x where x not in ('attivo','nome','desc')) then return false; end if;
    if jsonb_typeof(m->'attivo') is distinct from 'boolean' then return false; end if;
    if m ? 'nome' and (jsonb_typeof(m->'nome')<>'string' or char_length(btrim(m->>'nome')) not between 2 and 40 or (m->>'nome') ~ '[<>]') then return false; end if;
    if m ? 'desc' and (jsonb_typeof(m->'desc')<>'string' or char_length(m->>'desc')>120 or (m->>'desc') ~ '[<>]') then return false; end if;
  end loop;
  return true;
end $function$;

create or replace function public.quiz_modulo_attivo() returns boolean
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce((select (value->'quiz'->>'attivo')::boolean from public.app_settings where key = 'moduli'), true);
$function$;
revoke all on function public.quiz_modulo_attivo() from public, anon, authenticated;

-- ======================= FUNZIONI DI SUPPORTO =======================
create or replace function public.quiz_mio_membro() returns public.members
 language sql stable security definer set search_path = public, pg_temp as $function$
  select m.* from public.members m where m.user_id = auth.uid() and m.active and not coalesce(m.sospeso, false) limit 1;
$function$;
revoke all on function public.quiz_mio_membro() from public, anon, authenticated;

-- convalida e normalizza una domanda (libreria). Lancia eccezione se non valida.
create or replace function public.quiz_domanda_norm(d jsonb) returns jsonb
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare
  tipo text := d->>'tipo';
  testo text := btrim(regexp_replace(coalesce(d->>'testo',''), '\s+', ' ', 'g'));
  opz jsonb := '[]'::jsonb; corr jsonb := '[]'::jsonb;
  o text; n int; k int; img text; sec int; v jsonb;
begin
  if tipo is null or tipo not in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio') then
    raise exception 'Tipo di domanda non valido' using errcode = '22023';
  end if;
  if testo = '' or char_length(testo) > 300 or not public.txt_ok(testo, 300) or testo ~ '[<>]' then
    raise exception 'Testo della domanda mancante o troppo lungo (massimo 300 caratteri)' using errcode = '22023';
  end if;
  if tipo = 'vero_falso' then
    opz := '["Vero","Falso"]'::jsonb;
  else
    if jsonb_typeof(d->'opzioni') is distinct from 'array' then raise exception 'Servono le risposte' using errcode = '22023'; end if;
    for v in select * from jsonb_array_elements(d->'opzioni') loop
      o := btrim(regexp_replace(coalesce(v #>> '{}',''), '\s+', ' ', 'g'));
      if o = '' or char_length(o) > 120 or not public.txt_ok(o, 120) or o ~ '[<>]' then
        raise exception 'Ogni risposta deve avere da 1 a 120 caratteri' using errcode = '22023';
      end if;
      opz := opz || to_jsonb(o);
    end loop;
  end if;
  n := jsonb_array_length(opz);
  if n < 2 or n > 4 then raise exception 'Servono da 2 a 4 risposte' using errcode = '22023'; end if;
  if tipo <> 'sondaggio' then
    if jsonb_typeof(d->'corrette') is distinct from 'array' then raise exception 'Indica la risposta giusta' using errcode = '22023'; end if;
    for v in select * from jsonb_array_elements(d->'corrette') loop
      if jsonb_typeof(v) <> 'number' or (v #>> '{}') !~ '^[0-9]+$' then raise exception 'Risposta giusta non valida' using errcode = '22023'; end if;
      k := (v #>> '{}')::int;
      if k < 0 or k >= n then raise exception 'Risposta giusta non valida' using errcode = '22023'; end if;
      if not corr @> to_jsonb(k) then corr := corr || to_jsonb(k); end if;
    end loop;
    if jsonb_array_length(corr) = 0 then raise exception 'Indica la risposta giusta' using errcode = '22023'; end if;
    if tipo <> 'multipla_tutti' and jsonb_array_length(corr) <> 1 then raise exception 'Indica una sola risposta giusta' using errcode = '22023'; end if;
    select coalesce(jsonb_agg(x order by x), '[]'::jsonb) into corr from jsonb_array_elements(corr) x;
  end if;
  img := nullif(btrim(coalesce(d->>'immagine','')), '');
  if img is not null and img !~ '^quiz/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$' then
    raise exception 'Immagine non valida' using errcode = '22023';
  end if;
  if tipo = 'immagine_svelamento' and img is null then
    raise exception 'La domanda a svelamento ha bisogno di un''immagine' using errcode = '22023';
  end if;
  sec := coalesce(nullif(d->>'secondi_guida','')::int, 20);
  if sec < 5 or sec > 120 then raise exception 'Tempo guida: da 5 a 120 secondi' using errcode = '22023'; end if;
  return jsonb_build_object('tipo', tipo, 'testo', testo, 'opzioni', opz, 'corrette', corr, 'immagine', img,
    'punti_doppi', coalesce((d->>'punti_doppi')::boolean, false), 'secondi_guida', sec);
end $function$;
revoke all on function public.quiz_domanda_norm(jsonb) from public, anon, authenticated;

create or replace function public.quiz_codice_nuovo() returns text
 language plpgsql volatile set search_path = public, pg_temp as $function$
declare alf text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; c text; i int;
begin
  loop
    c := 'PG-';
    for i in 1..4 loop c := c || substr(alf, 1 + floor(random() * length(alf))::int, 1); end loop;
    exit when not exists (select 1 from public.quiz_sessioni s where s.codice_stanza = c);
  end loop;
  return c;
end $function$;
revoke all on function public.quiz_codice_nuovo() from public, anon, authenticated;

-- ======================= LIBRERIA (solo staff) =======================
create or replace function public.quiz_lib_lista() returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'titolo', q.titolo, 'aggiornato_il', q.aggiornato_il,
      'n_domande', (select count(*) from public.quiz_libreria_domande d where d.quiz_id = q.id),
      'n_immagini', (select count(*) from public.quiz_libreria_domande d where d.quiz_id = q.id and d.immagine is not null))
      order by q.aggiornato_il desc) from public.quiz_libreria q), '[]'::jsonb);
end $function$;

create or replace function public.quiz_lib_leggi(p_id uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare r jsonb;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select jsonb_build_object('id', q.id, 'titolo', q.titolo, 'domande', coalesce((
      select jsonb_agg(jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', d.opzioni, 'corrette', d.corrette,
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'secondi_guida', d.secondi_guida) order by d.ordine)
      from public.quiz_libreria_domande d where d.quiz_id = q.id), '[]'::jsonb))
    into r from public.quiz_libreria q where q.id = p_id;
  if r is null then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  return r;
end $function$;

create or replace function public.quiz_lib_salva(p_id uuid, p_titolo text, p_domande jsonb) returns uuid
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare t text := btrim(regexp_replace(coalesce(p_titolo,''), '\s+', ' ', 'g')); d jsonb; nd jsonb; i int := 0; nid uuid := p_id;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if t = '' or char_length(t) > 120 or not public.txt_ok(t, 120) or t ~ '[<>]' then
    raise exception 'Titolo del quiz mancante o troppo lungo (massimo 120 caratteri)' using errcode = '22023';
  end if;
  if jsonb_typeof(p_domande) is distinct from 'array' or jsonb_array_length(p_domande) < 1 or jsonb_array_length(p_domande) > 50 then
    raise exception 'Il quiz deve avere da 1 a 50 domande' using errcode = '22023';
  end if;
  if nid is null then
    insert into public.quiz_libreria(titolo) values (t) returning id into nid;
  else
    update public.quiz_libreria set titolo = t, aggiornato_il = now() where id = nid;
    if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
    delete from public.quiz_libreria_domande where quiz_id = nid;
  end if;
  for d in select * from jsonb_array_elements(p_domande) loop
    nd := public.quiz_domanda_norm(d);
    insert into public.quiz_libreria_domande(quiz_id, ordine, tipo, testo, opzioni, corrette, immagine, punti_doppi, secondi_guida)
    values (nid, i, nd->>'tipo', nd->>'testo', nd->'opzioni', nd->'corrette', nd->>'immagine', (nd->>'punti_doppi')::boolean, (nd->>'secondi_guida')::int);
    i := i + 1;
  end loop;
  return nid;
end $function$;

-- percorsi immagine non più usati da nessuna domanda (libreria o sessioni)
create or replace function public.quiz_img_orfane(p_paths text[]) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(p), '[]'::jsonb) from unnest(coalesce(p_paths, '{}')) p
   where p is not null
     and not exists (select 1 from public.quiz_libreria_domande d where d.immagine = p)
     and not exists (select 1 from public.quiz_sessione_domande d where d.immagine = p);
$function$;
revoke all on function public.quiz_img_orfane(text[]) from public, anon, authenticated;

create or replace function public.quiz_lib_elimina(p_id uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare paths text[];
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select coalesce(array_agg(distinct immagine), '{}') into paths from public.quiz_libreria_domande where quiz_id = p_id and immagine is not null;
  delete from public.quiz_libreria where id = p_id;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  return public.quiz_img_orfane(paths);
end $function$;

create or replace function public.quiz_lib_libera_immagini(p_id uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare paths text[];
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if not exists (select 1 from public.quiz_libreria where id = p_id) then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_libreria_domande where quiz_id = p_id and tipo = 'immagine_svelamento' and immagine is not null) then
    raise exception 'Questo quiz ha domande a svelamento: le loro immagini non si possono liberare' using errcode = '22023';
  end if;
  select coalesce(array_agg(distinct immagine), '{}') into paths from public.quiz_libreria_domande where quiz_id = p_id and immagine is not null;
  update public.quiz_libreria_domande set immagine = null where quiz_id = p_id and immagine is not null;
  return public.quiz_img_orfane(paths);
end $function$;

-- ======================= SESSIONI SUGLI EVENTI (staff) =======================
create or replace function public.quiz_sessione_collega(p_evento uuid, p_libreria uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; tit text; n int;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  perform 1 from public.eventi where id = p_evento for update;
  if not found then raise exception 'Evento non trovato' using errcode = '22023'; end if;
  select titolo into tit from public.quiz_libreria where id = p_libreria;
  if tit is null then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_libreria_domande where quiz_id = p_libreria;
  if n = 0 then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
  select * into s from public.quiz_sessioni where evento_id = p_evento for update;
  if found then
    if s.stato <> 'bozza' or exists (select 1 from public.quiz_partecipanti p where p.sessione_id = s.id) then
      raise exception 'Il quiz di questo evento è già iniziato: non si può sostituire' using errcode = '22023';
    end if;
    delete from public.quiz_sessione_domande where sessione_id = s.id;
    update public.quiz_sessioni set libreria_id = p_libreria, titolo = tit, aggiornato_il = now() where id = s.id returning * into s;
  else
    insert into public.quiz_sessioni(evento_id, libreria_id, titolo, codice_stanza)
    values (p_evento, p_libreria, tit, public.quiz_codice_nuovo()) returning * into s;
  end if;
  -- copia congelata delle domande
  insert into public.quiz_sessione_domande(sessione_id, ordine, tipo, testo, opzioni, corrette, immagine, punti_doppi, secondi_guida)
  select s.id, d.ordine, d.tipo, d.testo, d.opzioni, d.corrette, d.immagine, d.punti_doppi, d.secondi_guida
    from public.quiz_libreria_domande d where d.quiz_id = p_libreria order by d.ordine;
  return jsonb_build_object('id', s.id, 'codice_stanza', s.codice_stanza, 'stato', s.stato, 'titolo', s.titolo, 'n_domande', n);
end $function$;

create or replace function public.quiz_sessione_scollega(p_evento uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; paths text[];
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where evento_id = p_evento for update;
  if not found then return '[]'::jsonb; end if;
  if s.stato <> 'bozza' then raise exception 'Il quiz è già iniziato: non si può togliere dall''evento' using errcode = '22023'; end if;
  select coalesce(array_agg(distinct immagine), '{}') into paths from public.quiz_sessione_domande where sessione_id = s.id and immagine is not null;
  delete from public.quiz_sessioni where id = s.id;
  return public.quiz_img_orfane(paths);
end $function$;

create or replace function public.quiz_sessione_libera_immagini(p_sessione uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare paths text[];
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if not exists (select 1 from public.quiz_sessioni where id = p_sessione) then raise exception 'Sessione non trovata' using errcode = '22023'; end if;
  select coalesce(array_agg(distinct immagine), '{}') into paths from public.quiz_sessione_domande where sessione_id = p_sessione and immagine is not null;
  update public.quiz_sessione_domande set immagine = null where sessione_id = p_sessione and immagine is not null
     and tipo <> 'immagine_svelamento';
  return public.quiz_img_orfane(paths);
end $function$;

-- riepilogo per la scheda evento (tutti gli utenti autenticati): nessun contenuto delle domande
create or replace function public.quiz_evento_info(p_evento uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; st boolean := public.is_staff();
begin
  perform public.require_privacy_ok();
  if not public.quiz_modulo_attivo() then return null; end if;
  select * into s from public.quiz_sessioni where evento_id = p_evento;
  if not found then return null; end if;
  return jsonb_build_object('id', s.id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'codice_stanza', case when st or s.stato <> 'bozza' then s.codice_stanza end,
    'n_domande', (select count(*) from public.quiz_sessione_domande d where d.sessione_id = s.id),
    'n_immagini', case when st then (select count(*) from public.quiz_sessione_domande d where d.sessione_id = s.id and d.immagine is not null) end,
    'partecipo', exists (select 1 from public.quiz_partecipanti p where p.sessione_id = s.id and p.user_id = auth.uid()),
    'staff', st);
end $function$;

-- ======================= GIOCO =======================
create or replace function public.quiz_classifica_json(p_sessione uuid, p_limite int default 50) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object('pos', r.pos, 'nome', r.nome, 'member_id', r.member_id, 'punteggio', r.punteggio,
           'risposte_giuste', r.risposte_giuste, 'io', r.user_id = auth.uid()) order by r.pos, r.nome), '[]'::jsonb)
  from (select p.*, rank() over (order by p.punteggio desc, p.risposte_giuste desc) pos
          from public.quiz_partecipanti p where p.sessione_id = p_sessione) r
  where r.pos <= p_limite or r.user_id = auth.uid();
$function$;
revoke all on function public.quiz_classifica_json(uuid, int) from public, anon, authenticated;

-- stato completo per un utente: p_staff = true solo se chiamato da funzione che ha verificato is_staff()
create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; idx int; nrisp int; dist jsonb; uid uuid := auth.uid();
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', coalesce(mio.punteggio, 0), 'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata);
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome, 'member_id', p.member_id) order by p.entrato_il)
        from public.quiz_partecipanti p where p.sessione_id = s.id), '[]'::jsonb));
  end if;
  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa','classifica') then
    select * into d from public.quiz_sessione_domande where sessione_id = s.id and ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      -- ordine delle opzioni mescolato per socio (stabile per la stessa domanda)
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      r := r || jsonb_build_object('domanda', jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', d.opzioni,
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'secondi_guida', d.secondi_guida, 'ordine', ordine,
        'n_risposte', nrisp,
        'mia_risposta', mia.risposta, 'mia_corretta', case when chiusa then mia.corretta end, 'miei_punti', case when chiusa then mia.punti end,
        'corrette', case when chiusa or p_staff then d.corrette end));
      if chiusa then
        select jsonb_agg(coalesce(c.k, 0) order by g.i) into dist
          from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
          left join (select (x)::int oi, count(*) k from public.quiz_risposte rr, jsonb_array_elements_text(rr.risposta) x
                      where rr.sessione_id = s.id and rr.domanda_id = d.id group by 1) c on c.oi = g.i;
        r := jsonb_set(r, '{domanda,distribuzione}', coalesce(dist, '[]'::jsonb));
      end if;
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if mio.user_id is not null and s.stato in ('classifica','conclusa') then
    r := r || jsonb_build_object('mia_posizione', (select count(*) + 1 from public.quiz_partecipanti p where p.sessione_id = s.id
        and (p.punteggio > mio.punteggio or (p.punteggio = mio.punteggio and p.risposte_giuste > mio.risposte_giuste))));
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
  end if;
  return r;
end $function$;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;

create or replace function public.quiz_entra(p_codice text default null, p_sessione uuid default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; m public.members; c text := upper(btrim(coalesce(p_codice, '')));
begin
  perform public.require_privacy_ok();
  if not public.quiz_modulo_attivo() then raise exception 'Il modulo Quiz non è attivo' using errcode = '22023'; end if;
  m := public.quiz_mio_membro();
  if m.id is null then raise exception 'Solo i soci attivi possono partecipare al quiz' using errcode = '42501'; end if;
  if p_sessione is not null then
    select * into s from public.quiz_sessioni where id = p_sessione;
  else
    if c !~ '^PG-[A-Z0-9]{4}$' then raise exception 'Codice stanza non valido (es. PG-AB12)' using errcode = '22023'; end if;
    select * into s from public.quiz_sessioni where codice_stanza = c;
  end if;
  if s.id is null then raise exception 'Quiz non trovato: controlla il codice' using errcode = '22023'; end if;
  if s.stato = 'bozza' and not public.is_staff() then raise exception 'Il quiz non è ancora aperto' using errcode = '22023'; end if;
  if s.stato <> 'conclusa' or public.is_staff() then
    insert into public.quiz_partecipanti(sessione_id, user_id, member_id, nome)
    values (s.id, auth.uid(), m.id, left(coalesce(nullif(btrim(m.soprannome), ''), btrim(m.nome || ' ' || coalesce(left(m.cognome, 1), '') || case when coalesce(m.cognome,'') <> '' then '.' else '' end)), 80))
    on conflict (sessione_id, user_id) do nothing;
  end if;
  return public.quiz_stato_json(s.id, false);
end $function$;

create or replace function public.quiz_stato(p_sessione uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
begin
  perform public.require_privacy_ok();
  if not exists (select 1 from public.quiz_sessioni where id = p_sessione) then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  return public.quiz_stato_json(p_sessione, false);
end $function$;

create or replace function public.quiz_staff_stato(p_sessione uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  return public.quiz_stato_json(p_sessione, true);
end $function$;

create or replace function public.quiz_rispondi(p_sessione uuid, p_domanda uuid, p_risposta jsonb) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; risp jsonb := '[]'::jsonb; v jsonb; k int; n int;
  ok boolean; pts int := 0; ms int; base int; t0 timestamptz := clock_timestamp();
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for share;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if not exists (select 1 from public.quiz_partecipanti where sessione_id = s.id and user_id = auth.uid()) then
    raise exception 'Prima entra nel quiz' using errcode = '42501';
  end if;
  if s.stato <> 'domanda_aperta' then raise exception 'La domanda non è aperta' using errcode = '22023'; end if;
  select * into d from public.quiz_sessione_domande where id = p_domanda and sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found then raise exception 'Questa non è la domanda in corso' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = auth.uid()) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  if jsonb_typeof(p_risposta) is distinct from 'array' or jsonb_array_length(p_risposta) < 1 then
    raise exception 'Scegli una risposta' using errcode = '22023';
  end if;
  n := jsonb_array_length(d.opzioni);
  for v in select * from jsonb_array_elements(p_risposta) loop
    if jsonb_typeof(v) <> 'number' or (v #>> '{}') !~ '^[0-9]+$' then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    k := (v #>> '{}')::int;
    if k < 0 or k >= n then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    if not risp @> to_jsonb(k) then risp := risp || to_jsonb(k); end if;
  end loop;
  if d.tipo <> 'multipla_tutti' and jsonb_array_length(risp) <> 1 then raise exception 'Scegli una sola risposta' using errcode = '22023'; end if;
  select coalesce(jsonb_agg(x order by x), '[]'::jsonb) into risp from jsonb_array_elements(risp) x;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(s.domanda_aperta_il, t0))) * 1000)::int);
  if d.tipo = 'sondaggio' then
    ok := null; pts := 0;
  else
    ok := risp = d.corrette;
    if ok then
      -- 1000 punti subito, fino a 500 allo scadere del tempo guida (e dopo)
      base := round(1000 - 500 * least(1, ms / (d.secondi_guida * 1000.0)));
      pts := base * case when d.punti_doppi then 2 else 1 end;
    end if;
  end if;
  insert into public.quiz_risposte(sessione_id, domanda_id, user_id, risposta, corretta, punti, ms, risposto_il)
  values (s.id, d.id, auth.uid(), risp, ok, pts, ms, t0);
  update public.quiz_partecipanti set punteggio = punteggio + pts, risposte_giuste = risposte_giuste + case when ok then 1 else 0 end
   where sessione_id = s.id and user_id = auth.uid();
  return jsonb_build_object('ok', true);
exception when unique_violation then
  raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
end $function$;

-- ======================= REGIA (staff) =======================
create or replace function public.quiz_regia(p_sessione uuid, p_azione text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; n int;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  if p_azione = 'lobby' then
    if s.stato not in ('bozza','conclusa') then raise exception 'La lobby si apre solo da un quiz in preparazione o concluso' using errcode = '22023'; end if;
    if n = 0 then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
    if s.stato = 'conclusa' then
      -- rigioca: azzera risposte e punteggi; l'esperienza già data non si dà due volte
      delete from public.quiz_risposte where sessione_id = s.id;
      update public.quiz_partecipanti set punteggio = 0, risposte_giuste = 0 where sessione_id = s.id;
    end if;
    update public.quiz_sessioni set stato = 'lobby', domanda_corrente_idx = -1, domanda_aperta_il = null, aggiornato_il = now() where id = s.id;
  elsif p_azione = 'apri' then
    if s.stato <> 'lobby' then raise exception 'Si può aprire la prima domanda solo dalla lobby' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = 0, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
  elsif p_azione = 'chiudi' then
    if s.stato <> 'domanda_aperta' then raise exception 'Nessuna domanda aperta' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'risposta_chiusa', aggiornato_il = now() where id = s.id;
  elsif p_azione = 'classifica' then
    if s.stato <> 'risposta_chiusa' then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'classifica', aggiornato_il = now() where id = s.id;
  elsif p_azione = 'prossima' then
    if s.stato not in ('risposta_chiusa','classifica') then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    if s.domanda_corrente_idx + 1 >= n then raise exception 'Era l''ultima domanda: termina il quiz' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = domanda_corrente_idx + 1, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
  elsif p_azione = 'concludi' then
    if s.stato in ('bozza','conclusa') then raise exception 'Il quiz non è in corso' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'conclusa', aggiornato_il = now() where id = s.id;
    if not s.exp_assegnata then
      -- esperienza: 10 a chi partecipa + 5 per ogni risposta giusta (max 40) + bonus podio 15/10/5
      insert into public.quiz_xp_grant(sessione_id, member_id, xp)
      select s.id, r.member_id, least(50, 10 + least(30, 5 * r.risposte_giuste) + case r.pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end)
        from (select p.member_id, p.risposte_giuste, rank() over (order by p.punteggio desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r
      on conflict do nothing;
      update public.quiz_sessioni set exp_assegnata = true where id = s.id;
    end if;
  else
    raise exception 'Azione non valida' using errcode = '22023';
  end if;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= ESPERIENZA NEL PROFILO =======================
create or replace function public.member_xp()
 returns table(member_id text, xp integer, level integer, dettaglio jsonb)
 language sql stable security definer set search_path = public, pg_temp as $function$
with b as (select * from public.member_xp_cp()),
s as (select proposto_da mid,count(*)::int n from desideri where stato='arrivato' group by 1),
p as (select member_id mid, sum(xp)::int px from public.poll_xp_grant group by 1),
q as (select * from public.squadra_xp()),
z as (select member_id mid, count(*)::int n, sum(xp)::int zx from public.quiz_xp_grant group by 1),
x as (
  select b.*,
         s.n,
         coalesce(p.px,0) as px,
         q.n qn, coalesce(q.xp,0) qx,
         z.n zn, coalesce(z.zx,0) zx,
         (b.xp + coalesce(40*s.n,0) + case when s.n is not null then 100 else 0 end + coalesce(p.px,0) + coalesce(q.xp,0) + coalesce(z.zx,0))::int tot
    from b
    left join s on s.mid=b.member_id
    left join p on p.mid=b.member_id
    left join q on q.member_id=b.member_id
    left join z on z.mid=b.member_id
)
select member_id, tot,
  case when n is null and px=0 and qn is null and zn is null then level else public.level_for_xp(tot) end,
  case
    when n is null and px=0 and qn is null and zn is null then dettaglio
    else coalesce(dettaglio,'{}'::jsonb)
      || case when n is not null then jsonb_build_object(
           'scout', jsonb_build_array(n, 40*n),
           'badge', jsonb_build_array(
             coalesce((dettaglio->'badge'->>0)::int,0)+1,
             coalesce((dettaglio->'badge'->>1)::int,0)+100))
         else '{}'::jsonb end
      || case when px>0 then jsonb_build_object('sondaggi', jsonb_build_array(1, px)) else '{}'::jsonb end
      || case when qn is not null then jsonb_build_object('squadra', jsonb_build_array(qn, qx)) else '{}'::jsonb end
      || case when zn is not null then jsonb_build_object('quiz', jsonb_build_array(zn, zx)) else '{}'::jsonb end
  end
from x $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_lib_lista() from public, anon;
revoke all on function public.quiz_lib_leggi(uuid) from public, anon;
revoke all on function public.quiz_lib_salva(uuid, text, jsonb) from public, anon;
revoke all on function public.quiz_lib_elimina(uuid) from public, anon;
revoke all on function public.quiz_lib_libera_immagini(uuid) from public, anon;
revoke all on function public.quiz_sessione_collega(uuid, uuid) from public, anon;
revoke all on function public.quiz_sessione_scollega(uuid) from public, anon;
revoke all on function public.quiz_sessione_libera_immagini(uuid) from public, anon;
revoke all on function public.quiz_evento_info(uuid) from public, anon;
revoke all on function public.quiz_entra(text, uuid) from public, anon;
revoke all on function public.quiz_stato(uuid) from public, anon;
revoke all on function public.quiz_staff_stato(uuid) from public, anon;
revoke all on function public.quiz_rispondi(uuid, uuid, jsonb) from public, anon;
revoke all on function public.quiz_regia(uuid, text) from public, anon;
grant execute on function public.quiz_lib_lista() to authenticated;
grant execute on function public.quiz_lib_leggi(uuid) to authenticated;
grant execute on function public.quiz_lib_salva(uuid, text, jsonb) to authenticated;
grant execute on function public.quiz_lib_elimina(uuid) to authenticated;
grant execute on function public.quiz_lib_libera_immagini(uuid) to authenticated;
grant execute on function public.quiz_sessione_collega(uuid, uuid) to authenticated;
grant execute on function public.quiz_sessione_scollega(uuid) to authenticated;
grant execute on function public.quiz_sessione_libera_immagini(uuid) to authenticated;
grant execute on function public.quiz_evento_info(uuid) to authenticated;
grant execute on function public.quiz_entra(text, uuid) to authenticated;
grant execute on function public.quiz_stato(uuid) to authenticated;
grant execute on function public.quiz_staff_stato(uuid) to authenticated;
grant execute on function public.quiz_rispondi(uuid, uuid, jsonb) to authenticated;
grant execute on function public.quiz_regia(uuid, text) to authenticated;
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (7, '0007_modulo_quiz_t1.sql', 'e11de942bf9c8ac7130a4514f3bfa59e2084639af36b8acc45c569ba220e5ba6', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0008 (stesso testo di supabase/aggiornamenti/0008_quiz_stato_ordine.sql) ----
-- 0008_quiz_stato_ordine.sql — v41.32.0
-- Correzione: in quiz_stato_json la variabile «ordine» rendeva ambiguo il riferimento alla colonna ordine.
-- Generico, idempotente.

create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; idx int; nrisp int; dist jsonb; uid uuid := auth.uid();
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', coalesce(mio.punteggio, 0), 'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata);
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome, 'member_id', p.member_id) order by p.entrato_il)
        from public.quiz_partecipanti p where p.sessione_id = s.id), '[]'::jsonb));
  end if;
  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa','classifica') then
    select * into d from public.quiz_sessione_domande where sessione_id = s.id and quiz_sessione_domande.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      -- ordine delle opzioni mescolato per socio (stabile per la stessa domanda)
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      r := r || jsonb_build_object('domanda', jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', d.opzioni,
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'secondi_guida', d.secondi_guida, 'ordine', ordine,
        'n_risposte', nrisp,
        'mia_risposta', mia.risposta, 'mia_corretta', case when chiusa then mia.corretta end, 'miei_punti', case when chiusa then mia.punti end,
        'corrette', case when chiusa or p_staff then d.corrette end));
      if chiusa then
        select jsonb_agg(coalesce(c.k, 0) order by g.i) into dist
          from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
          left join (select (x)::int oi, count(*) k from public.quiz_risposte rr, jsonb_array_elements_text(rr.risposta) x
                      where rr.sessione_id = s.id and rr.domanda_id = d.id group by 1) c on c.oi = g.i;
        r := jsonb_set(r, '{domanda,distribuzione}', coalesce(dist, '[]'::jsonb));
      end if;
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if mio.user_id is not null and s.stato in ('classifica','conclusa') then
    r := r || jsonb_build_object('mia_posizione', (select count(*) + 1 from public.quiz_partecipanti p where p.sessione_id = s.id
        and (p.punteggio > mio.punteggio or (p.punteggio = mio.punteggio and p.risposte_giuste > mio.risposte_giuste))));
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
  end if;
  return r;
end $function$;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (8, '0008_quiz_stato_ordine.sql', '534dfa2853172e999ac1ce582b0ab9d252addbee89d41d1b3e32da5f6b4ef72b', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0009 (stesso testo di supabase/aggiornamenti/0009_quiz_corrette_nascoste.sql) ----
-- 0009_quiz_corrette_nascoste.sql — v41.32.0
-- Correzione: in quiz_stato_json la chiave «corrette» veniva mandata anche al giocatore mentre la domanda era aperta
-- (con valore null, quindi senza rivelare la risposta, ma la chiave non deve esserci). Ora la chiave compare solo
-- a domanda chiusa oppure per lo staff. Il resto della funzione è identico alla 0008.
-- Generico, idempotente.

create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; idx int; nrisp int; dist jsonb; uid uuid := auth.uid();
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', coalesce(mio.punteggio, 0), 'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata);
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome, 'member_id', p.member_id) order by p.entrato_il)
        from public.quiz_partecipanti p where p.sessione_id = s.id), '[]'::jsonb));
  end if;
  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa','classifica') then
    select * into d from public.quiz_sessione_domande where sessione_id = s.id and quiz_sessione_domande.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      -- ordine delle opzioni mescolato per socio (stabile per la stessa domanda)
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      r := r || jsonb_build_object('domanda', jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', d.opzioni,
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'secondi_guida', d.secondi_guida, 'ordine', ordine,
        'n_risposte', nrisp,
        'mia_risposta', mia.risposta, 'mia_corretta', case when chiusa then mia.corretta end, 'miei_punti', case when chiusa then mia.punti end)
        -- la risposta giusta compare solo a domanda chiusa o per lo staff (prima la chiave c'era, con valore null)
        || case when chiusa or p_staff then jsonb_build_object('corrette', d.corrette) else '{}'::jsonb end);
      if chiusa then
        select jsonb_agg(coalesce(c.k, 0) order by g.i) into dist
          from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
          left join (select (x)::int oi, count(*) k from public.quiz_risposte rr, jsonb_array_elements_text(rr.risposta) x
                      where rr.sessione_id = s.id and rr.domanda_id = d.id group by 1) c on c.oi = g.i;
        r := jsonb_set(r, '{domanda,distribuzione}', coalesce(dist, '[]'::jsonb));
      end if;
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if mio.user_id is not null and s.stato in ('classifica','conclusa') then
    r := r || jsonb_build_object('mia_posizione', (select count(*) + 1 from public.quiz_partecipanti p where p.sessione_id = s.id
        and (p.punteggio > mio.punteggio or (p.punteggio = mio.punteggio and p.risposte_giuste > mio.risposte_giuste))));
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
  end if;
  return r;
end $function$;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (9, '0009_quiz_corrette_nascoste.sql', '5962692d3ea7e7c87eb715cb1a097529d25e8a16131486f997cef42f563da472', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0010 (stesso testo di supabase/aggiornamenti/0010_modulo_quiz_t2.sql) ----
-- 0010_modulo_quiz_t2.sql — v41.33.0
-- Modulo Quiz (Tappa 2): quiz settimanali asincroni giocati dal socio quando vuole, con ordine di domande e opzioni
-- mescolato e salvato dal server, una sola domanda alla volta (mai le successive, mai le risposte giuste), tempo
-- controllato dal server, un solo tentativo per socio, classifica del quiz, classifica stagionale dei quiz ed
-- esperienza dei quiz asincroni nel profilo. Generico, nessun dato dell'associazione. Idempotente.

-- ======================= TABELLE =======================
create table if not exists public.quiz_asincroni (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid references public.quiz_libreria(id) on delete set null,
  titolo text not null,
  descrizione text,
  apre_il timestamptz not null default now(),
  chiude_il timestamptz not null,
  stato text not null default 'bozza',
  mostra_soluzioni_dopo_chiusura boolean not null default true,
  secondi_default integer not null default 20,
  creato_da uuid default auth.uid(),
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now(),
  constraint quiz_asincroni_titolo_chk check (char_length(btrim(titolo)) between 1 and 120 and public.txt_ok(titolo, 120)),
  constraint quiz_asincroni_descr_chk check (descrizione is null or (char_length(descrizione) <= 500 and public.txt_ok(descrizione, 500))),
  constraint quiz_asincroni_stato_chk check (stato in ('bozza','attivo','chiuso')),
  constraint quiz_asincroni_date_chk check (chiude_il > apre_il),
  constraint quiz_asincroni_sec_chk check (secondi_default between 5 and 120)
);
create index if not exists quiz_asincroni_quiz_idx on public.quiz_asincroni (quiz_id);

-- copia congelata delle domande della libreria (come per le sessioni live): cambiare la libreria non cambia un quiz già preparato
create table if not exists public.quiz_asincroni_domande (
  id uuid primary key default gen_random_uuid(),
  asincrono_id uuid not null references public.quiz_asincroni(id) on delete cascade,
  ordine integer not null,
  tipo text not null,
  testo text not null,
  opzioni jsonb not null,
  corrette jsonb not null default '[]'::jsonb,
  immagine text,
  punti_doppi boolean not null default false,
  secondi integer not null default 20,
  constraint quiz_async_dom_ordine_uq unique (asincrono_id, ordine),
  constraint quiz_async_dom_tipo_chk check (tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento')),
  constraint quiz_async_dom_sec_chk check (secondi between 5 and 120)
);

create table if not exists public.quiz_asincroni_tentativi (
  id uuid primary key default gen_random_uuid(),
  asincrono_id uuid not null references public.quiz_asincroni(id) on delete cascade,
  socio_id text not null references public.members(id) on delete cascade,
  user_id uuid not null default auth.uid(),
  nome text not null,
  ordine_domande jsonb not null,
  ordine_opzioni jsonb not null,
  indice_corrente integer not null default 0,
  domanda_aperta_il timestamptz,
  punteggio_totale integer not null default 0,
  corrette_count integer not null default 0,
  totale_domande integer not null,
  tab_switches integer not null default 0,
  iniziato_il timestamptz not null default now(),
  completato_il timestamptz,
  xp_assegnati integer not null default 0,
  constraint quiz_async_tent_uq unique (asincrono_id, socio_id),
  constraint quiz_async_tent_nome_chk check (public.txt_ok(nome, 80)),
  constraint quiz_async_tent_tab_chk check (tab_switches between 0 and 10000),
  constraint quiz_async_tent_xp_chk check (xp_assegnati between 0 and 50)
);
create index if not exists quiz_async_tent_socio_idx on public.quiz_asincroni_tentativi (socio_id);

create table if not exists public.quiz_asincroni_risposte (
  tentativo_id uuid not null references public.quiz_asincroni_tentativi(id) on delete cascade,
  domanda_id uuid not null references public.quiz_asincroni_domande(id) on delete cascade,
  risposte jsonb not null default '[]'::jsonb,
  corretta boolean not null default false,
  scaduta boolean not null default false,
  punti integer not null default 0,
  tempo_ms integer,
  risposto_il timestamptz not null default clock_timestamp(),
  primary key (tentativo_id, domanda_id),
  constraint quiz_async_risp_arr_chk check (jsonb_typeof(risposte) = 'array')
);

alter table public.quiz_asincroni enable row level security;
alter table public.quiz_asincroni_domande enable row level security;
alter table public.quiz_asincroni_tentativi enable row level security;
alter table public.quiz_asincroni_risposte enable row level security;
revoke all on table public.quiz_asincroni, public.quiz_asincroni_domande, public.quiz_asincroni_tentativi, public.quiz_asincroni_risposte
  from public, anon, authenticated;
grant all on table public.quiz_asincroni, public.quiz_asincroni_domande, public.quiz_asincroni_tentativi, public.quiz_asincroni_risposte
  to service_role;

-- ======================= SUPPORTO =======================
-- stato effettivo: un quiz attivo oltre la chiusura risulta chiuso
create or replace function public.quiz_async_stato_eff(a public.quiz_asincroni) returns text
 language sql stable set search_path = public, pg_temp as $function$
  select case when a.stato = 'attivo' and a.chiude_il <= now() then 'chiuso' else a.stato end;
$function$;
revoke all on function public.quiz_async_stato_eff(public.quiz_asincroni) from public, anon, authenticated;

create or replace function public.quiz_async_nome(m public.members) returns text
 language sql immutable set search_path = public, pg_temp as $function$
  select left(coalesce(nullif(btrim(m.soprannome), ''), btrim(m.nome || ' ' || coalesce(left(m.cognome, 1), '') || case when coalesce(m.cognome,'') <> '' then '.' else '' end)), 80);
$function$;
revoke all on function public.quiz_async_nome(public.members) from public, anon, authenticated;

-- copia le domande della libreria (i sondaggi non hanno risposta giusta: non entrano nei quiz settimanali)
create or replace function public.quiz_async_copia(p_asincrono uuid, p_libreria uuid) returns integer
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare n int; a public.quiz_asincroni;
begin
  select * into a from public.quiz_asincroni where id = p_asincrono;
  delete from public.quiz_asincroni_domande where asincrono_id = p_asincrono;
  insert into public.quiz_asincroni_domande(asincrono_id, ordine, tipo, testo, opzioni, corrette, immagine, punti_doppi, secondi)
  select p_asincrono, row_number() over (order by d.ordine) - 1, d.tipo, d.testo, d.opzioni, d.corrette, d.immagine, d.punti_doppi,
         case when d.secondi_guida between 5 and 120 then d.secondi_guida else a.secondi_default end
    from public.quiz_libreria_domande d where d.quiz_id = p_libreria and d.tipo <> 'sondaggio';
  get diagnostics n = row_count;
  return n;
end $function$;
revoke all on function public.quiz_async_copia(uuid, uuid) from public, anon, authenticated;

-- ======================= ELENCO =======================
create or replace function public.quiz_async_lista() returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare st boolean := public.is_staff(); m public.members; r jsonb;
begin
  perform public.require_privacy_ok();
  if not public.quiz_modulo_attivo() then return '[]'::jsonb; end if;
  m := public.quiz_mio_membro();
  if m.id is null and not st then raise exception 'Solo i soci attivi possono vedere i quiz' using errcode = '42501'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', a.id, 'titolo', a.titolo, 'descrizione', a.descrizione, 'apre_il', a.apre_il, 'chiude_il', a.chiude_il,
      'stato', public.quiz_async_stato_eff(a), 'aperto', a.apre_il <= now(),
      'n_domande', (select count(*) from public.quiz_asincroni_domande d where d.asincrono_id = a.id),
      'n_tentativi', case when st then (select count(*) from public.quiz_asincroni_tentativi t where t.asincrono_id = a.id) end,
      'mostra_soluzioni', a.mostra_soluzioni_dopo_chiusura, 'secondi_default', a.secondi_default,
      'quiz_id', case when st then a.quiz_id end,
      'mio', (select jsonb_build_object('tentativo_id', t.id, 'completato', t.completato_il is not null, 'indice', t.indice_corrente,
                 'punteggio', case when t.completato_il is not null or st then t.punteggio_totale end)
               from public.quiz_asincroni_tentativi t where t.asincrono_id = a.id and t.socio_id = m.id)
    ) order by (public.quiz_async_stato_eff(a) = 'bozza') desc, (public.quiz_async_stato_eff(a) = 'attivo') desc, a.chiude_il desc), '[]'::jsonb)
    into r
    from public.quiz_asincroni a
   where st or a.stato in ('attivo','chiuso');
  return r;
end $function$;

-- ======================= GESTIONE (staff) =======================
create or replace function public.quiz_async_salva(p_id uuid, p_quiz_id uuid, p_titolo text, p_descrizione text,
    p_apre_il timestamptz, p_chiude_il timestamptz, p_mostra_soluzioni boolean default true, p_secondi_default integer default 20) returns uuid
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni; t text := btrim(regexp_replace(coalesce(p_titolo, ''), '\s+', ' ', 'g'));
  ds text := nullif(btrim(coalesce(p_descrizione, '')), ''); nid uuid := p_id; n int; sec int := coalesce(p_secondi_default, 20);
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if t = '' and p_quiz_id is not null then select btrim(titolo) into t from public.quiz_libreria where id = p_quiz_id; t := coalesce(t, ''); end if;
  if t = '' or char_length(t) > 120 or not public.txt_ok(t, 120) or t ~ '[<>]' then
    raise exception 'Titolo del quiz mancante o troppo lungo (massimo 120 caratteri)' using errcode = '22023';
  end if;
  if ds is not null and (char_length(ds) > 500 or not public.txt_ok(ds, 500) or ds ~ '[<>]') then
    raise exception 'Descrizione troppo lunga (massimo 500 caratteri) o con caratteri non ammessi' using errcode = '22023';
  end if;
  if p_apre_il is null or p_chiude_il is null or p_chiude_il <= p_apre_il then
    raise exception 'La chiusura deve essere dopo l''apertura' using errcode = '22023';
  end if;
  if sec < 5 or sec > 120 then raise exception 'Tempo per domanda: da 5 a 120 secondi' using errcode = '22023'; end if;
  if nid is null then
    if p_quiz_id is null or not exists (select 1 from public.quiz_libreria where id = p_quiz_id) then
      raise exception 'Scegli un quiz dalla libreria' using errcode = '22023';
    end if;
    insert into public.quiz_asincroni(quiz_id, titolo, descrizione, apre_il, chiude_il, mostra_soluzioni_dopo_chiusura, secondi_default)
    values (p_quiz_id, t, ds, p_apre_il, p_chiude_il, coalesce(p_mostra_soluzioni, true), sec) returning id into nid;
    n := public.quiz_async_copia(nid, p_quiz_id);
    if n = 0 then raise exception 'Il quiz della libreria non ha domande adatte (i sondaggi non contano)' using errcode = '22023'; end if;
  else
    select * into a from public.quiz_asincroni where id = nid for update;
    if not found then raise exception 'Quiz settimanale non trovato' using errcode = '22023'; end if;
    update public.quiz_asincroni set titolo = t, descrizione = ds, apre_il = p_apre_il, chiude_il = p_chiude_il,
      mostra_soluzioni_dopo_chiusura = coalesce(p_mostra_soluzioni, true), secondi_default = sec, aggiornato_il = now() where id = nid;
    -- la libreria si può cambiare solo finché nessuno ha giocato e il quiz è in bozza
    if p_quiz_id is not null and p_quiz_id is distinct from a.quiz_id then
      if a.stato <> 'bozza' or exists (select 1 from public.quiz_asincroni_tentativi where asincrono_id = nid) then
        raise exception 'Il quiz della libreria si può cambiare solo in bozza e prima che qualcuno giochi' using errcode = '22023';
      end if;
      if not exists (select 1 from public.quiz_libreria where id = p_quiz_id) then raise exception 'Scegli un quiz dalla libreria' using errcode = '22023'; end if;
      update public.quiz_asincroni set quiz_id = p_quiz_id where id = nid;
      n := public.quiz_async_copia(nid, p_quiz_id);
      if n = 0 then raise exception 'Il quiz della libreria non ha domande adatte (i sondaggi non contano)' using errcode = '22023'; end if;
    elsif a.stato = 'bozza' and a.quiz_id is not null then
      perform public.quiz_async_copia(nid, a.quiz_id); -- in bozza la copia segue la libreria
    end if;
  end if;
  return nid;
end $function$;

create or replace function public.quiz_async_stato_set(p_id uuid, p_stato text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if p_stato is null or p_stato not in ('bozza','attivo','chiuso','elimina') then raise exception 'Stato non valido' using errcode = '22023'; end if;
  select * into a from public.quiz_asincroni where id = p_id for update;
  if not found then raise exception 'Quiz settimanale non trovato' using errcode = '22023'; end if;
  if p_stato = 'elimina' then
    if a.stato <> 'bozza' then raise exception 'Si può eliminare solo un quiz in bozza' using errcode = '22023'; end if;
    delete from public.quiz_asincroni where id = p_id;
    return jsonb_build_object('ok', true, 'eliminato', true);
  end if;
  if p_stato = 'attivo' then
    if not exists (select 1 from public.quiz_asincroni_domande where asincrono_id = p_id) then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
    if a.chiude_il <= now() then raise exception 'La chiusura è già passata: cambia le date prima di pubblicare' using errcode = '22023'; end if;
  end if;
  if p_stato = 'bozza' and exists (select 1 from public.quiz_asincroni_tentativi where asincrono_id = p_id) then
    raise exception 'Qualcuno ha già giocato: non si può tornare in bozza' using errcode = '22023';
  end if;
  update public.quiz_asincroni set stato = p_stato,
    chiude_il = case when p_stato = 'chiuso' and chiude_il > now() then greatest(now(), apre_il + interval '1 second') else chiude_il end,
    aggiornato_il = now() where id = p_id;
  return jsonb_build_object('ok', true, 'stato', p_stato);
end $function$;

-- ======================= GIOCO =======================
-- domanda corrente per il tentativo: solo quella, opzioni nell'ordine mescolato del tentativo, mai «corrette»
create or replace function public.quiz_async_domanda_json(t public.quiz_asincroni_tentativi) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni; d public.quiz_asincroni_domande; did uuid; perm jsonb; ops jsonb := '[]'::jsonb; k int;
begin
  select * into a from public.quiz_asincroni where id = t.asincrono_id;
  if t.completato_il is not null or t.indice_corrente >= t.totale_domande then
    return jsonb_build_object('tentativo_id', t.id, 'asincrono_id', t.asincrono_id, 'titolo', a.titolo, 'completato', true,
      'punteggio', t.punteggio_totale, 'corrette', t.corrette_count, 'totale', t.totale_domande, 'xp', t.xp_assegnati);
  end if;
  did := (t.ordine_domande ->> t.indice_corrente)::uuid;
  select * into d from public.quiz_asincroni_domande where id = did and asincrono_id = t.asincrono_id;
  if not found then raise exception 'Domanda non trovata' using errcode = '22023'; end if;
  perm := coalesce(t.ordine_opzioni -> did::text, '[]'::jsonb);
  if jsonb_array_length(perm) <> jsonb_array_length(d.opzioni) then
    select jsonb_agg(x order by x) into perm from generate_series(0, jsonb_array_length(d.opzioni) - 1) x;
  end if;
  for k in select (v #>> '{}')::int from jsonb_array_elements(perm) v loop
    ops := ops || jsonb_build_array(jsonb_build_object('i', k, 'testo', d.opzioni ->> k));
  end loop;
  return jsonb_build_object('tentativo_id', t.id, 'asincrono_id', t.asincrono_id, 'titolo', a.titolo, 'completato', false,
    'indice', t.indice_corrente, 'numero', t.indice_corrente + 1, 'totale', t.totale_domande,
    'domanda', jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'immagine', d.immagine, 'punti_doppi', d.punti_doppi,
       'secondi', d.secondi, 'opzioni', ops),
    'aperta_il', t.domanda_aperta_il, 'adesso', clock_timestamp(),
    'scadenza', t.domanda_aperta_il + make_interval(secs => d.secondi),
    'punteggio', t.punteggio_totale, 'tab_switches', t.tab_switches);
end $function$;
revoke all on function public.quiz_async_domanda_json(public.quiz_asincroni_tentativi) from public, anon, authenticated;

create or replace function public.quiz_async_inizia(p_asincrono_id uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni; m public.members; t public.quiz_asincroni_tentativi; od jsonb; oo jsonb := '{}'::jsonb; d record; n int;
begin
  perform public.require_privacy_ok();
  if not public.quiz_modulo_attivo() then raise exception 'Il modulo Quiz non è attivo' using errcode = '22023'; end if;
  m := public.quiz_mio_membro();
  if m.id is null then raise exception 'Solo i soci attivi possono giocare' using errcode = '42501'; end if;
  select * into a from public.quiz_asincroni where id = p_asincrono_id;
  if not found or (a.stato = 'bozza' and not public.is_staff()) then raise exception 'Quiz settimanale non trovato' using errcode = '22023'; end if;
  select * into t from public.quiz_asincroni_tentativi where asincrono_id = a.id and socio_id = m.id for update;
  if not found then
    if a.stato = 'bozza' then raise exception 'Il quiz non è ancora aperto' using errcode = '22023'; end if;
    if a.stato = 'chiuso' or a.chiude_il <= now() then raise exception 'Il quiz è chiuso' using errcode = '22023'; end if;
    if a.apre_il > now() then raise exception 'Il quiz non è ancora aperto' using errcode = '22023'; end if;
    select jsonb_agg(id order by random()), count(*) into od, n from public.quiz_asincroni_domande where asincrono_id = a.id;
    if coalesce(n, 0) = 0 then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
    for d in select id, opzioni from public.quiz_asincroni_domande where asincrono_id = a.id loop
      oo := oo || jsonb_build_object(d.id::text, (select jsonb_agg(x order by random()) from generate_series(0, jsonb_array_length(d.opzioni) - 1) x));
    end loop;
    insert into public.quiz_asincroni_tentativi(asincrono_id, socio_id, user_id, nome, ordine_domande, ordine_opzioni, totale_domande, domanda_aperta_il)
    values (a.id, m.id, auth.uid(), public.quiz_async_nome(m), od, oo, n, clock_timestamp())
    on conflict (asincrono_id, socio_id) do nothing;
    select * into t from public.quiz_asincroni_tentativi where asincrono_id = a.id and socio_id = m.id for update;
  end if;
  -- ripresa: l'ordine resta quello salvato; se la domanda corrente non era ancora stata aperta, si apre adesso
  if t.completato_il is null and t.domanda_aperta_il is null then
    update public.quiz_asincroni_tentativi set domanda_aperta_il = clock_timestamp() where id = t.id returning * into t;
  end if;
  return public.quiz_async_domanda_json(t);
end $function$;

create or replace function public.quiz_async_domanda_corrente(p_tentativo_id uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare t public.quiz_asincroni_tentativi; m public.members;
begin
  perform public.require_privacy_ok();
  m := public.quiz_mio_membro();
  select * into t from public.quiz_asincroni_tentativi where id = p_tentativo_id for update;
  if not found or m.id is null or t.socio_id <> m.id then raise exception 'Tentativo non trovato' using errcode = '42501'; end if;
  if t.completato_il is null and t.domanda_aperta_il is null then
    update public.quiz_asincroni_tentativi set domanda_aperta_il = clock_timestamp() where id = t.id returning * into t;
  end if;
  return public.quiz_async_domanda_json(t);
end $function$;

create or replace function public.quiz_async_rispondi(p_tentativo_id uuid, p_risposte jsonb, p_tab_switches integer default 0) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare t public.quiz_asincroni_tentativi; d public.quiz_asincroni_domande; did uuid; risp jsonb := '[]'::jsonb; v jsonb; k int; n int;
  t0 timestamptz := clock_timestamp(); ms int; scad boolean; ok boolean; pts int := 0; ultima boolean; xp int := 0; esito jsonb; pos int; npart int;
begin
  perform public.require_privacy_ok();
  select * into t from public.quiz_asincroni_tentativi where id = p_tentativo_id for update;
  if not found or t.user_id <> auth.uid() then raise exception 'Tentativo non trovato' using errcode = '42501'; end if;
  if t.completato_il is not null then raise exception 'Hai già completato questo quiz' using errcode = '22023'; end if;
  did := (t.ordine_domande ->> t.indice_corrente)::uuid;
  select * into d from public.quiz_asincroni_domande where id = did and asincrono_id = t.asincrono_id;
  if not found then raise exception 'Domanda non trovata' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_asincroni_risposte where tentativo_id = t.id and domanda_id = d.id) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  if p_risposte is null or jsonb_typeof(p_risposte) = 'null' then p_risposte := '[]'::jsonb; end if;
  if jsonb_typeof(p_risposte) <> 'array' or jsonb_array_length(p_risposte) > 4 then raise exception 'Risposta non valida' using errcode = '22023'; end if;
  n := jsonb_array_length(d.opzioni);
  for v in select * from jsonb_array_elements(p_risposte) loop
    if jsonb_typeof(v) <> 'number' or (v #>> '{}') !~ '^[0-9]+$' then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    k := (v #>> '{}')::int;
    if k < 0 or k >= n then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    if not risp @> to_jsonb(k) then risp := risp || to_jsonb(k); end if;
  end loop;
  if d.tipo <> 'multipla_tutti' and jsonb_array_length(risp) > 1 then raise exception 'Scegli una sola risposta' using errcode = '22023'; end if;
  select coalesce(jsonb_agg(x order by x), '[]'::jsonb) into risp from jsonb_array_elements(risp) x;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(t.domanda_aperta_il, t0))) * 1000)::int);
  scad := t.domanda_aperta_il is null or t0 - t.domanda_aperta_il > make_interval(secs => d.secondi + 3) or jsonb_array_length(risp) = 0;
  if scad then
    ok := false; pts := 0;
  else
    ok := risp = (select coalesce(jsonb_agg(x order by x), '[]'::jsonb) from jsonb_array_elements(d.corrette) x);
    if ok then
      pts := round(1000 - 500 * least(1, ms / (d.secondi * 1000.0))) * case when d.punti_doppi then 2 else 1 end;
    end if;
  end if;
  insert into public.quiz_asincroni_risposte(tentativo_id, domanda_id, risposte, corretta, scaduta, punti, tempo_ms, risposto_il)
  values (t.id, d.id, risp, ok, scad, pts, ms, t0);
  ultima := t.indice_corrente + 1 >= t.totale_domande;
  update public.quiz_asincroni_tentativi set
    punteggio_totale = punteggio_totale + pts,
    corrette_count = corrette_count + case when ok then 1 else 0 end,
    tab_switches = least(10000, greatest(tab_switches, coalesce(p_tab_switches, 0))),
    indice_corrente = indice_corrente + 1,
    domanda_aperta_il = case when ultima then null else clock_timestamp() end,
    completato_il = case when ultima then t0 else null end
  where id = t.id returning * into t;
  if ultima and t.xp_assegnati = 0 then
    -- esperienza come nei quiz live: 10 a chi completa + 5 per ogni risposta giusta (max 30) + bonus podio 15/10/5
    select r.pos, r.n into pos, npart from (select x.id, rank() over (order by x.punteggio_totale desc, x.corrette_count desc) pos, count(*) over () n
        from public.quiz_asincroni_tentativi x where x.asincrono_id = t.asincrono_id and x.completato_il is not null) r where r.id = t.id;
    xp := least(50, 10 + least(30, 5 * t.corrette_count) + case pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end);
    update public.quiz_asincroni_tentativi set xp_assegnati = xp where id = t.id and xp_assegnati = 0 returning * into t;
  end if;
  esito := jsonb_build_object('corretta', ok, 'scaduta', scad, 'punti', pts, 'punti_doppi', d.punti_doppi,
    'corrette', case when d.tipo = 'multipla_tutti' then d.corrette else d.corrette end);
  -- la risposta giusta della domanda appena chiusa si mostra solo a quiz chiuso e se previsto; allo staff sempre
  if not (public.is_staff() or exists (select 1 from public.quiz_asincroni a where a.id = t.asincrono_id
        and public.quiz_async_stato_eff(a) = 'chiuso' and a.mostra_soluzioni_dopo_chiusura)) then
    esito := esito - 'corrette';
  end if;
  return jsonb_build_object('esito', esito, 'prossima', public.quiz_async_domanda_json(t));
end $function$;

-- ======================= CLASSIFICHE =======================
create or replace function public.quiz_async_classifica(p_asincrono_id uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni; st boolean := public.is_staff(); m public.members; eff text; mio_finito boolean; vedi_sol boolean; cl jsonb; sol jsonb;
begin
  perform public.require_privacy_ok();
  m := public.quiz_mio_membro();
  select * into a from public.quiz_asincroni where id = p_asincrono_id;
  if not found or (a.stato = 'bozza' and not st) then raise exception 'Quiz settimanale non trovato' using errcode = '22023'; end if;
  eff := public.quiz_async_stato_eff(a);
  select exists (select 1 from public.quiz_asincroni_tentativi t where t.asincrono_id = a.id and t.socio_id = m.id and t.completato_il is not null) into mio_finito;
  if not (st or eff = 'chiuso' or mio_finito) then
    raise exception 'La classifica si vede dopo aver completato il quiz o alla chiusura' using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('pos', r.pos, 'nome', r.nome, 'member_id', r.socio_id, 'punteggio', r.punteggio_totale,
      'risposte_giuste', r.corrette_count, 'totale', r.totale_domande, 'io', r.socio_id = m.id,
      'completato_il', r.completato_il) || case when st then jsonb_build_object('tab_switches', r.tab_switches, 'xp', r.xp_assegnati) else '{}'::jsonb end
      order by r.pos, r.completato_il), '[]'::jsonb) into cl
    from (select t.*, rank() over (order by t.punteggio_totale desc, t.corrette_count desc) pos
            from public.quiz_asincroni_tentativi t where t.asincrono_id = a.id and t.completato_il is not null) r;
  vedi_sol := st or (eff = 'chiuso' and a.mostra_soluzioni_dopo_chiusura);
  if vedi_sol then
    select coalesce(jsonb_agg(jsonb_build_object('numero', d.ordine + 1, 'testo', d.testo, 'tipo', d.tipo, 'opzioni', d.opzioni, 'corrette', d.corrette,
       'immagine', d.immagine) order by d.ordine), '[]'::jsonb) into sol
      from public.quiz_asincroni_domande d where d.asincrono_id = a.id;
  end if;
  return jsonb_build_object('id', a.id, 'titolo', a.titolo, 'stato', eff, 'chiude_il', a.chiude_il, 'classifica', cl,
    'soluzioni_visibili', vedi_sol, 'staff', st) || case when vedi_sol then jsonb_build_object('soluzioni', sol) else '{}'::jsonb end;
end $function$;

create or replace function public.quiz_classifica_stagionale(p_anno integer default extract(year from now())::integer, p_filtro text default 'totale') returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare st boolean := public.is_staff(); m public.members; r jsonb; anni jsonb; y int := coalesce(p_anno, extract(year from now())::int);
  f text := coalesce(p_filtro, 'totale');
begin
  perform public.require_privacy_ok();
  m := public.quiz_mio_membro();
  if m.id is null and not st then raise exception 'Solo i soci attivi possono vedere la classifica' using errcode = '42501'; end if;
  if f not in ('totale','live','asincroni') then raise exception 'Filtro non valido' using errcode = '22023'; end if;
  if y < 2020 or y > 2100 then raise exception 'Anno non valido' using errcode = '22023'; end if;
  with live as (
    select p.member_id mid, p.punteggio pts,
      (select rank from (select pp.user_id, rank() over (order by pp.punteggio desc, pp.risposte_giuste desc) rank
                             from public.quiz_partecipanti pp where pp.sessione_id = s.id) z where z.user_id = p.user_id) pos
    from public.quiz_sessioni s join public.quiz_partecipanti p on p.sessione_id = s.id
    where s.stato = 'conclusa' and extract(year from (s.aggiornato_il at time zone 'Europe/Rome')) = y and f in ('totale','live')
  ), asi as (
    select t.socio_id mid, t.punteggio_totale pts,
      (select rank from (select tt.id, rank() over (order by tt.punteggio_totale desc, tt.corrette_count desc) rank
                             from public.quiz_asincroni_tentativi tt where tt.asincrono_id = t.asincrono_id and tt.completato_il is not null) z where z.id = t.id) pos
    from public.quiz_asincroni_tentativi t
    where t.completato_il is not null and extract(year from (t.completato_il at time zone 'Europe/Rome')) = y and f in ('totale','asincroni')
  ), u as (
    select mid, pts, pos from live union all select mid, pts, pos from asi
  ), g as (
    select u.mid, sum(u.pts)::int punti, count(*)::int giocati, count(*) filter (where u.pos <= 3)::int podi
    from u group by u.mid
  ), rr as (
    select g.*, rank() over (order by g.punti desc, g.podi desc) pos,
      coalesce(nullif(btrim(mm.soprannome), ''), btrim(mm.nome || ' ' || coalesce(left(mm.cognome, 1), '') || case when coalesce(mm.cognome,'') <> '' then '.' else '' end)) nome
    from g join public.members mm on mm.id = g.mid
  )
  select coalesce(jsonb_agg(jsonb_build_object('pos', pos, 'member_id', mid, 'nome', left(nome, 80), 'punti', punti, 'quiz_giocati', giocati,
     'podi', podi, 'io', mid = m.id) order by pos, nome), '[]'::jsonb) into r from rr;
  select coalesce(jsonb_agg(x order by x desc), '[]'::jsonb) into anni from (
    select distinct extract(year from (s.aggiornato_il at time zone 'Europe/Rome'))::int x from public.quiz_sessioni s where s.stato = 'conclusa'
    union select distinct extract(year from (t.completato_il at time zone 'Europe/Rome'))::int from public.quiz_asincroni_tentativi t where t.completato_il is not null
    union select extract(year from (now() at time zone 'Europe/Rome'))::int) q;
  return jsonb_build_object('anno', y, 'filtro', f, 'anni', anni, 'righe', r);
end $function$;

-- ======================= BADGE =======================
create or replace function public.quiz_badge_socio(p_member text) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare m public.members; comp int; camp int; plein int;
begin
  perform public.require_privacy_ok();
  m := public.quiz_mio_membro();
  if m.id is null and not public.is_staff() then raise exception 'Solo i soci attivi' using errcode = '42501'; end if;
  if p_member is null or char_length(p_member) > 80 then raise exception 'Socio non valido' using errcode = '22023'; end if;
  with live as (
    select s.id::text qid, p.risposte_giuste giuste,
      (select count(*) from public.quiz_sessione_domande d where d.sessione_id = s.id and d.tipo <> 'sondaggio')::int nq,
      (select count(*) from public.quiz_partecipanti pp where pp.sessione_id = s.id)::int npart,
      (select rank from (select x.user_id, rank() over (order by x.punteggio desc, x.risposte_giuste desc) rank from public.quiz_partecipanti x where x.sessione_id = s.id) z where z.user_id = p.user_id) pos
    from public.quiz_sessioni s join public.quiz_partecipanti p on p.sessione_id = s.id
    where s.stato = 'conclusa' and p.member_id = p_member
  ), asi as (
    select t.asincrono_id::text qid, t.corrette_count giuste, t.totale_domande nq,
      (select count(*) from public.quiz_asincroni_tentativi x where x.asincrono_id = t.asincrono_id and x.completato_il is not null)::int npart,
      (select rank from (select x.id, rank() over (order by x.punteggio_totale desc, x.corrette_count desc) rank from public.quiz_asincroni_tentativi x
                            where x.asincrono_id = t.asincrono_id and x.completato_il is not null) z where z.id = t.id) pos
    from public.quiz_asincroni_tentativi t where t.socio_id = p_member and t.completato_il is not null
  ), u as (select * from live union all select * from asi)
  select count(*), count(*) filter (where pos = 1 and npart >= 3), count(*) filter (where nq >= 5 and giuste >= nq) into comp, camp, plein from u;
  return jsonb_build_object('completati', coalesce(comp, 0), 'campione', coalesce(camp, 0), 'en_plein', coalesce(plein, 0));
end $function$;

-- ======================= ESPERIENZA NEL PROFILO =======================
create or replace function public.member_xp()
 returns table(member_id text, xp integer, level integer, dettaglio jsonb)
 language sql stable security definer set search_path = public, pg_temp as $function$
with b as (select * from public.member_xp_cp()),
s as (select proposto_da mid,count(*)::int n from desideri where stato='arrivato' group by 1),
p as (select member_id mid, sum(xp)::int px from public.poll_xp_grant group by 1),
q as (select * from public.squadra_xp()),
z as (select mid, sum(n)::int n, sum(zx)::int zx from (
        select member_id mid, count(*)::int n, sum(xp)::int zx from public.quiz_xp_grant group by 1
        union all
        select socio_id, count(*)::int, sum(xp_assegnati)::int from public.quiz_asincroni_tentativi where completato_il is not null and xp_assegnati > 0 group by 1
      ) zz group by mid),
x as (
  select b.*,
         s.n,
         coalesce(p.px,0) as px,
         q.n qn, coalesce(q.xp,0) qx,
         z.n zn, coalesce(z.zx,0) zx,
         (b.xp + coalesce(40*s.n,0) + case when s.n is not null then 100 else 0 end + coalesce(p.px,0) + coalesce(q.xp,0) + coalesce(z.zx,0))::int tot
    from b
    left join s on s.mid=b.member_id
    left join p on p.mid=b.member_id
    left join q on q.member_id=b.member_id
    left join z on z.mid=b.member_id
)
select member_id, tot,
  case when n is null and px=0 and qn is null and zn is null then level else public.level_for_xp(tot) end,
  case
    when n is null and px=0 and qn is null and zn is null then dettaglio
    else coalesce(dettaglio,'{}'::jsonb)
      || case when n is not null then jsonb_build_object(
           'scout', jsonb_build_array(n, 40*n),
           'badge', jsonb_build_array(
             coalesce((dettaglio->'badge'->>0)::int,0)+1,
             coalesce((dettaglio->'badge'->>1)::int,0)+100))
         else '{}'::jsonb end
      || case when px>0 then jsonb_build_object('sondaggi', jsonb_build_array(1, px)) else '{}'::jsonb end
      || case when qn is not null then jsonb_build_object('squadra', jsonb_build_array(qn, qx)) else '{}'::jsonb end
      || case when zn is not null then jsonb_build_object('quiz', jsonb_build_array(zn, zx)) else '{}'::jsonb end
  end
from x $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_async_lista() from public, anon;
revoke all on function public.quiz_async_salva(uuid, uuid, text, text, timestamptz, timestamptz, boolean, integer) from public, anon;
revoke all on function public.quiz_async_stato_set(uuid, text) from public, anon;
revoke all on function public.quiz_async_inizia(uuid) from public, anon;
revoke all on function public.quiz_async_domanda_corrente(uuid) from public, anon;
revoke all on function public.quiz_async_rispondi(uuid, jsonb, integer) from public, anon;
revoke all on function public.quiz_async_classifica(uuid) from public, anon;
revoke all on function public.quiz_classifica_stagionale(integer, text) from public, anon;
revoke all on function public.quiz_badge_socio(text) from public, anon;
grant execute on function public.quiz_async_lista() to authenticated;
grant execute on function public.quiz_async_salva(uuid, uuid, text, text, timestamptz, timestamptz, boolean, integer) to authenticated;
grant execute on function public.quiz_async_stato_set(uuid, text) to authenticated;
grant execute on function public.quiz_async_inizia(uuid) to authenticated;
grant execute on function public.quiz_async_domanda_corrente(uuid) to authenticated;
grant execute on function public.quiz_async_rispondi(uuid, jsonb, integer) to authenticated;
grant execute on function public.quiz_async_classifica(uuid) to authenticated;
grant execute on function public.quiz_classifica_stagionale(integer, text) to authenticated;
grant execute on function public.quiz_badge_socio(text) to authenticated;
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (10, '0010_modulo_quiz_t2.sql', 'f36e0db2ece7b44217f9b0d005c73de4a32ca815828ce06e12b82f322dc7a6ab', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0011 (stesso testo di supabase/aggiornamenti/0011_modulo_quiz_t3.sql) ----
-- 0011_modulo_quiz_t3.sql — v41.34.0
-- Modulo Quiz (Tappa 3): tre nuovi tipi di domanda (Pin sull'immagine, Stima numerica, Ordinamento) nella libreria, nelle
-- sessioni live e nei quiz settimanali; modificatore «Scommessa»; modalità Squadre per il quiz live con classifica a squadre
-- (media dei punti dei componenti, così squadre di dimensione diversa restano eque). Il punteggio resta calcolato solo dal
-- server; bersaglio del pin, valore esatto della stima e ordine giusto non arrivano mai al giocatore finché la domanda è aperta.
-- Generico, nessun dato dell'associazione. Idempotente.

-- ======================= COLONNE E VINCOLI =======================
alter table public.quiz_libreria_domande add column if not exists config jsonb not null default '{}'::jsonb;
alter table public.quiz_libreria_domande add column if not exists scommessa boolean not null default false;
alter table public.quiz_sessione_domande add column if not exists config jsonb not null default '{}'::jsonb;
alter table public.quiz_sessione_domande add column if not exists scommessa boolean not null default false;
alter table public.quiz_asincroni_domande add column if not exists config jsonb not null default '{}'::jsonb;
alter table public.quiz_asincroni_domande add column if not exists scommessa boolean not null default false;
alter table public.quiz_risposte add column if not exists scommessa text;
alter table public.quiz_asincroni_risposte add column if not exists scommessa text;
alter table public.quiz_sessioni add column if not exists modalita_squadre boolean not null default false;
alter table public.quiz_sessioni add column if not exists squadre jsonb not null default '[]'::jsonb;
alter table public.quiz_partecipanti add column if not exists squadra_id text;

alter table public.quiz_libreria_domande drop constraint if exists quiz_lib_dom_tipo_chk;
alter table public.quiz_libreria_domande add constraint quiz_lib_dom_tipo_chk check (tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio','pin','stima','ordine'));
alter table public.quiz_sessione_domande drop constraint if exists quiz_ses_dom_tipo_chk;
alter table public.quiz_sessione_domande add constraint quiz_ses_dom_tipo_chk check (tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio','pin','stima','ordine'));
alter table public.quiz_asincroni_domande drop constraint if exists quiz_async_dom_tipo_chk;
alter table public.quiz_asincroni_domande add constraint quiz_async_dom_tipo_chk check (tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','pin','stima','ordine'));

-- pin e stima non hanno risposte elencate: da 0 a 4 voci (la funzione di salvataggio controlla il resto)
alter table public.quiz_libreria_domande drop constraint if exists quiz_lib_dom_opz_chk;
alter table public.quiz_libreria_domande add constraint quiz_lib_dom_opz_chk check (jsonb_typeof(opzioni) = 'array' and jsonb_array_length(opzioni) between 0 and 4);
alter table public.quiz_sessione_domande drop constraint if exists quiz_ses_dom_opz_chk;
alter table public.quiz_sessione_domande add constraint quiz_ses_dom_opz_chk check (jsonb_typeof(opzioni) = 'array' and jsonb_array_length(opzioni) between 0 and 4);

-- la risposta del giocatore può essere un elenco (indici) oppure un oggetto (pin {x,y}, stima {valore})
alter table public.quiz_risposte drop constraint if exists quiz_risp_arr_chk;
alter table public.quiz_risposte add constraint quiz_risp_arr_chk check (jsonb_typeof(risposta) in ('array','object'));
alter table public.quiz_asincroni_risposte drop constraint if exists quiz_async_risp_arr_chk;
alter table public.quiz_asincroni_risposte add constraint quiz_async_risp_arr_chk check (jsonb_typeof(risposte) in ('array','object'));

alter table public.quiz_libreria_domande drop constraint if exists quiz_lib_dom_cfg_chk;
alter table public.quiz_libreria_domande add constraint quiz_lib_dom_cfg_chk check (jsonb_typeof(config) = 'object');
alter table public.quiz_sessione_domande drop constraint if exists quiz_ses_dom_cfg_chk;
alter table public.quiz_sessione_domande add constraint quiz_ses_dom_cfg_chk check (jsonb_typeof(config) = 'object');
alter table public.quiz_asincroni_domande drop constraint if exists quiz_async_dom_cfg_chk;
alter table public.quiz_asincroni_domande add constraint quiz_async_dom_cfg_chk check (jsonb_typeof(config) = 'object');
alter table public.quiz_risposte drop constraint if exists quiz_risp_scomm_chk;
alter table public.quiz_risposte add constraint quiz_risp_scomm_chk check (scommessa is null or scommessa in ('basso','normale','alto'));
alter table public.quiz_asincroni_risposte drop constraint if exists quiz_async_risp_scomm_chk;
alter table public.quiz_asincroni_risposte add constraint quiz_async_risp_scomm_chk check (scommessa is null or scommessa in ('basso','normale','alto'));
alter table public.quiz_sessioni drop constraint if exists quiz_sessioni_squadre_chk;
alter table public.quiz_sessioni add constraint quiz_sessioni_squadre_chk check (jsonb_typeof(squadre) = 'array' and jsonb_array_length(squadre) <= 6);
alter table public.quiz_partecipanti drop constraint if exists quiz_part_squadra_chk;
alter table public.quiz_partecipanti add constraint quiz_part_squadra_chk check (squadra_id is null or squadra_id ~ '^[a-z0-9_-]{1,20}$');

-- ======================= SUPPORTO (funzioni interne) =======================
-- numero da JSON, null se non è un numero
create or replace function public.quiz_num(v jsonb) returns numeric
 language sql immutable set search_path = public, pg_temp as $function$
  select case when jsonb_typeof(v) = 'number' then (v #>> '{}')::numeric end
$function$;

-- squadre predefinite del quiz live
create or replace function public.quiz_squadre_default() returns jsonb
 language sql immutable set search_path = public, pg_temp as $function$
  select '[{"id":"rosso","nome":"Rosso","colore":"#E5484D"},{"id":"blu","nome":"Blu","colore":"#2563EB"},{"id":"oro","nome":"Oro","colore":"#f2b134"},{"id":"verde","nome":"Verde","colore":"#10B981"}]'::jsonb
$function$;

-- controllo e pulizia di una domanda della libreria (tutti i tipi)
create or replace function public.quiz_domanda_norm(d jsonb) returns jsonb
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare
  tipo text := d->>'tipo';
  testo text := btrim(regexp_replace(coalesce(d->>'testo',''), '\s+', ' ', 'g'));
  opz jsonb := '[]'::jsonb; corr jsonb := '[]'::jsonb; cfg jsonb := '{}'::jsonb;
  o text; n int; k int; img text; sec int; v jsonb; cf jsonb; x numeric; y numeric; rg numeric;
  mn numeric; mx numeric; stp numeric; ve numeric; tl numeric; un text; viste int[] := '{}'; sc boolean;
begin
  if tipo is null or tipo not in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio','pin','stima','ordine') then
    raise exception 'Tipo di domanda non valido' using errcode = '22023';
  end if;
  if testo = '' or char_length(testo) > 300 or not public.txt_ok(testo, 300) or testo ~ '[<>]' then
    raise exception 'Testo della domanda mancante o troppo lungo (massimo 300 caratteri)' using errcode = '22023';
  end if;
  cf := case when jsonb_typeof(d->'config') = 'object' then d->'config' else '{}'::jsonb end;
  if tipo = 'vero_falso' then
    opz := '["Vero","Falso"]'::jsonb;
  elsif tipo in ('pin','stima') then
    opz := '[]'::jsonb;
  else
    if jsonb_typeof(d->'opzioni') is distinct from 'array' then raise exception 'Servono le risposte' using errcode = '22023'; end if;
    for v in select * from jsonb_array_elements(d->'opzioni') loop
      o := btrim(regexp_replace(coalesce(v #>> '{}',''), '\s+', ' ', 'g'));
      if o = '' or char_length(o) > 120 or not public.txt_ok(o, 120) or o ~ '[<>]' then
        raise exception 'Ogni risposta deve avere da 1 a 120 caratteri' using errcode = '22023';
      end if;
      opz := opz || to_jsonb(o);
    end loop;
  end if;
  n := jsonb_array_length(opz);
  if tipo in ('pin','stima') then
    null;
  elsif tipo = 'ordine' then
    if n < 3 or n > 4 then raise exception 'L''ordinamento ha bisogno di 3 o 4 elementi' using errcode = '22023'; end if;
  elsif n < 2 or n > 4 then raise exception 'Servono da 2 a 4 risposte' using errcode = '22023';
  end if;

  if tipo = 'pin' then
    x := public.quiz_num(cf->'x'); y := public.quiz_num(cf->'y'); rg := coalesce(public.quiz_num(cf->'raggio'), 12);
    if x is null or y is null or x < 0 or x > 100 or y < 0 or y > 100 then
      raise exception 'Pin: tocca l''immagine per mettere il bersaglio' using errcode = '22023';
    end if;
    if rg < 5 or rg > 25 then raise exception 'Pin: raggio di tolleranza da 5 a 25' using errcode = '22023'; end if;
    cfg := jsonb_build_object('x', round(x, 2), 'y', round(y, 2), 'raggio', round(rg, 2));
  elsif tipo = 'stima' then
    mn := public.quiz_num(cf->'min'); mx := public.quiz_num(cf->'max'); stp := coalesce(public.quiz_num(cf->'step'), 1);
    ve := public.quiz_num(cf->'valore_esatto'); tl := coalesce(public.quiz_num(cf->'tolleranza'), 0);
    if mn is null or mx is null or mn >= mx or abs(mn) > 1e9 or abs(mx) > 1e9 then
      raise exception 'Stima: indica un minimo e un massimo validi (minimo minore del massimo)' using errcode = '22023';
    end if;
    if stp <= 0 or stp > mx - mn then raise exception 'Stima: passo non valido' using errcode = '22023'; end if;
    if ve is null or ve < mn or ve > mx then raise exception 'Stima: il valore esatto deve stare tra minimo e massimo' using errcode = '22023'; end if;
    if tl < 0 or tl > mx - mn then raise exception 'Stima: tolleranza non valida' using errcode = '22023'; end if;
    un := nullif(btrim(regexp_replace(coalesce(cf->>'unita',''), '\s+', ' ', 'g')), '');
    if un is not null and (char_length(un) > 20 or not public.txt_ok(un, 20) or un ~ '[<>]') then
      raise exception 'Stima: unità di misura troppo lunga (massimo 20 caratteri)' using errcode = '22023';
    end if;
    cfg := jsonb_build_object('min', mn, 'max', mx, 'step', stp, 'valore_esatto', ve, 'tolleranza', tl) || case when un is not null then jsonb_build_object('unita', un) else '{}'::jsonb end;
  elsif tipo = 'ordine' then
    -- gli elementi si scrivono nell'ordine giusto: l'ordine corretto è 0, 1, 2(, 3)
    if jsonb_typeof(d->'corrette') = 'array' and jsonb_array_length(d->'corrette') > 0 then
      for v in select * from jsonb_array_elements(d->'corrette') loop
        if jsonb_typeof(v) <> 'number' or (v #>> '{}') !~ '^[0-9]+$' then raise exception 'Ordine giusto non valido' using errcode = '22023'; end if;
        corr := corr || v;
      end loop;
      if jsonb_array_length(corr) <> n or (select count(distinct e) from jsonb_array_elements(corr) e) <> n
         or exists (select 1 from jsonb_array_elements_text(corr) e where e::int >= n) then
        raise exception 'Ordine giusto non valido' using errcode = '22023';
      end if;
    else
      select jsonb_agg(g - 1 order by g) into corr from generate_series(1, n) g;
    end if;
  elsif tipo <> 'sondaggio' then
    if jsonb_typeof(d->'corrette') is distinct from 'array' then raise exception 'Indica la risposta giusta' using errcode = '22023'; end if;
    for v in select * from jsonb_array_elements(d->'corrette') loop
      if jsonb_typeof(v) <> 'number' or (v #>> '{}') !~ '^[0-9]+$' then raise exception 'Risposta giusta non valida' using errcode = '22023'; end if;
      k := (v #>> '{}')::int;
      if k < 0 or k >= n then raise exception 'Risposta giusta non valida' using errcode = '22023'; end if;
      if not corr @> to_jsonb(k) then corr := corr || to_jsonb(k); end if;
    end loop;
    if jsonb_array_length(corr) = 0 then raise exception 'Indica la risposta giusta' using errcode = '22023'; end if;
    if tipo <> 'multipla_tutti' and jsonb_array_length(corr) <> 1 then raise exception 'Indica una sola risposta giusta' using errcode = '22023'; end if;
    select coalesce(jsonb_agg(e order by e), '[]'::jsonb) into corr from jsonb_array_elements(corr) e;
  end if;
  img := nullif(btrim(coalesce(d->>'immagine','')), '');
  if img is not null and img !~ '^quiz/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$' then
    raise exception 'Immagine non valida' using errcode = '22023';
  end if;
  if tipo = 'immagine_svelamento' and img is null then
    raise exception 'La domanda a svelamento ha bisogno di un''immagine' using errcode = '22023';
  end if;
  if tipo = 'pin' and img is null then
    raise exception 'La domanda Pin ha bisogno di un''immagine' using errcode = '22023';
  end if;
  sec := coalesce(nullif(d->>'secondi_guida','')::int, 20);
  if sec < 5 or sec > 120 then raise exception 'Tempo guida: da 5 a 120 secondi' using errcode = '22023'; end if;
  sc := coalesce((d->>'scommessa')::boolean, false) and tipo <> 'sondaggio';
  return jsonb_build_object('tipo', tipo, 'testo', testo, 'opzioni', opz, 'corrette', corr, 'immagine', img, 'config', cfg,
    'punti_doppi', coalesce((d->>'punti_doppi')::boolean, false), 'scommessa', sc, 'secondi_guida', sec);
end $function$;

-- quota di punti (0..1) di una risposta, per ogni tipo
create or replace function public.quiz_quota(p_tipo text, p_opzioni jsonb, p_corrette jsonb, p_config jsonb, p_risposta jsonb) returns numeric
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare q numeric := 0; dist numeric; rg numeric; diff numeric; tl numeric; n int; giusti int := 0; i int; risp jsonb;
begin
  if p_risposta is null or jsonb_typeof(p_risposta) = 'null' then return 0; end if;
  if p_tipo = 'sondaggio' then return 0; end if;
  if p_tipo = 'pin' then
    if jsonb_typeof(p_risposta) <> 'object' or public.quiz_num(p_risposta->'x') is null or public.quiz_num(p_risposta->'y') is null then return 0; end if;
    rg := coalesce(public.quiz_num(p_config->'raggio'), 12);
    dist := sqrt(power(public.quiz_num(p_risposta->'x') - public.quiz_num(p_config->'x'), 2) + power(public.quiz_num(p_risposta->'y') - public.quiz_num(p_config->'y'), 2));
    if dist <= rg / 2 then q := 1; elsif dist < rg then q := (rg - dist) / (rg / 2); else q := 0; end if;
    return round(q, 4);
  elsif p_tipo = 'stima' then
    if jsonb_typeof(p_risposta) <> 'object' or public.quiz_num(p_risposta->'valore') is null then return 0; end if;
    diff := abs(public.quiz_num(p_risposta->'valore') - public.quiz_num(p_config->'valore_esatto'));
    tl := coalesce(public.quiz_num(p_config->'tolleranza'), 0);
    if diff = 0 then q := 1; elsif tl > 0 and diff < tl then q := 1 - diff / tl; else q := 0; end if;
    return round(q, 4);
  elsif p_tipo = 'ordine' then
    if jsonb_typeof(p_risposta) <> 'array' then return 0; end if;
    n := jsonb_array_length(p_corrette);
    if jsonb_array_length(p_risposta) <> n or n = 0 then return 0; end if;
    for i in 0 .. n - 1 loop
      if (p_risposta ->> i) = (p_corrette ->> i) then giusti := giusti + 1; end if;
    end loop;
    if giusti = n then return 1; end if;
    return round(giusti::numeric / n, 4);
  end if;
  if jsonb_typeof(p_risposta) <> 'array' then return 0; end if;
  select coalesce(jsonb_agg(e order by e), '[]'::jsonb) into risp from jsonb_array_elements(p_risposta) e;
  return case when risp = (select coalesce(jsonb_agg(e order by e), '[]'::jsonb) from jsonb_array_elements(p_corrette) e) then 1 else 0 end;
end $function$;

-- punti di una risposta: base da 1000 (subito) a 500 (allo scadere del tempo guida) × quota × punti doppi × scommessa.
-- Scommessa alta sbagliata del tutto: si perde metà della base (mai sotto 0 il totale del giocatore).
create or replace function public.quiz_punti_calc(p_quota numeric, p_ms integer, p_secondi integer, p_doppi boolean, p_scommessa text) returns integer
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare base numeric; m numeric := 1;
begin
  base := round(1000 - 500 * least(1, greatest(0, coalesce(p_ms, 0)) / (greatest(1, coalesce(p_secondi, 20)) * 1000.0)));
  if p_scommessa = 'basso' then m := 0.5; elsif p_scommessa = 'alto' then m := 2; end if;
  if coalesce(p_quota, 0) > 0 then
    return round(base * p_quota * case when p_doppi then 2 else 1 end * m);
  end if;
  if p_scommessa = 'alto' then return -round(base * 0.5 * case when p_doppi then 2 else 1 end); end if;
  return 0;
end $function$;

-- controllo della risposta di un giocatore secondo il tipo; restituisce la risposta ripulita
create or replace function public.quiz_risposta_norm(p_tipo text, p_opzioni jsonb, p_config jsonb, p_risposta jsonb, p_vuota_ok boolean) returns jsonb
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare risp jsonb := '[]'::jsonb; v jsonb; k int; n int; x numeric; y numeric;
begin
  n := jsonb_array_length(p_opzioni);
  if p_tipo = 'pin' then
    if p_risposta is null or jsonb_typeof(p_risposta) = 'null' or (jsonb_typeof(p_risposta) = 'array' and jsonb_array_length(p_risposta) = 0) then
      if p_vuota_ok then return '[]'::jsonb; end if;
      raise exception 'Tocca l''immagine per mettere il pin' using errcode = '22023';
    end if;
    if jsonb_typeof(p_risposta) <> 'object' then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    x := public.quiz_num(p_risposta->'x'); y := public.quiz_num(p_risposta->'y');
    if x is null or y is null or x < 0 or x > 100 or y < 0 or y > 100 then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    return jsonb_build_object('x', round(x, 2), 'y', round(y, 2));
  elsif p_tipo = 'stima' then
    if p_risposta is null or jsonb_typeof(p_risposta) = 'null' or (jsonb_typeof(p_risposta) = 'array' and jsonb_array_length(p_risposta) = 0) then
      if p_vuota_ok then return '[]'::jsonb; end if;
      raise exception 'Scegli un valore' using errcode = '22023';
    end if;
    if jsonb_typeof(p_risposta) <> 'object' then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    x := public.quiz_num(p_risposta->'valore');
    if x is null or x < public.quiz_num(p_config->'min') or x > public.quiz_num(p_config->'max') then raise exception 'Valore fuori dall''intervallo' using errcode = '22023'; end if;
    return jsonb_build_object('valore', x);
  end if;
  if p_risposta is null or jsonb_typeof(p_risposta) = 'null' then p_risposta := '[]'::jsonb; end if;
  if jsonb_typeof(p_risposta) <> 'array' or jsonb_array_length(p_risposta) > 4 then raise exception 'Risposta non valida' using errcode = '22023'; end if;
  if jsonb_array_length(p_risposta) = 0 then
    if p_vuota_ok then return '[]'::jsonb; end if;
    raise exception 'Scegli una risposta' using errcode = '22023';
  end if;
  for v in select * from jsonb_array_elements(p_risposta) loop
    if jsonb_typeof(v) <> 'number' or (v #>> '{}') !~ '^[0-9]+$' then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    k := (v #>> '{}')::int;
    if k < 0 or k >= n then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    if risp @> to_jsonb(k) then
      if p_tipo = 'ordine' then raise exception 'Ordine non valido' using errcode = '22023'; end if;
    else risp := risp || to_jsonb(k); end if;
  end loop;
  if p_tipo = 'ordine' then
    if jsonb_array_length(risp) <> n then raise exception 'Metti in ordine tutti gli elementi' using errcode = '22023'; end if;
    return risp; -- l'ordine scelto conta: non si riordina
  end if;
  if p_tipo <> 'multipla_tutti' and jsonb_array_length(risp) <> 1 then raise exception 'Scegli una sola risposta' using errcode = '22023'; end if;
  select coalesce(jsonb_agg(e order by e), '[]'::jsonb) into risp from jsonb_array_elements(risp) e;
  return risp;
end $function$;

-- parte della configurazione che il giocatore può vedere mentre risponde (mai bersaglio, raggio o valore esatto)
create or replace function public.quiz_config_pubblica(p_tipo text, p_config jsonb) returns jsonb
 language sql immutable set search_path = public, pg_temp as $function$
  select case when p_tipo = 'stima' then jsonb_build_object('min', p_config->'min', 'max', p_config->'max', 'step', p_config->'step')
      || case when p_config ? 'unita' then jsonb_build_object('unita', p_config->'unita') else '{}'::jsonb end
    else '{}'::jsonb end
$function$;

revoke all on function public.quiz_num(jsonb) from public, anon, authenticated;
revoke all on function public.quiz_squadre_default() from public, anon, authenticated;
revoke all on function public.quiz_domanda_norm(jsonb) from public, anon, authenticated;
revoke all on function public.quiz_quota(text, jsonb, jsonb, jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.quiz_punti_calc(numeric, integer, integer, boolean, text) from public, anon, authenticated;
revoke all on function public.quiz_risposta_norm(text, jsonb, jsonb, jsonb, boolean) from public, anon, authenticated;
revoke all on function public.quiz_config_pubblica(text, jsonb) from public, anon, authenticated;

-- ======================= LIBRERIA (staff) =======================
create or replace function public.quiz_lib_salva(p_id uuid, p_titolo text, p_domande jsonb) returns uuid
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare t text := btrim(regexp_replace(coalesce(p_titolo,''), '\s+', ' ', 'g')); d jsonb; nd jsonb; i int := 0; nid uuid := p_id;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if t = '' or char_length(t) > 120 or not public.txt_ok(t, 120) or t ~ '[<>]' then
    raise exception 'Titolo del quiz mancante o troppo lungo (massimo 120 caratteri)' using errcode = '22023';
  end if;
  if jsonb_typeof(p_domande) is distinct from 'array' or jsonb_array_length(p_domande) < 1 or jsonb_array_length(p_domande) > 50 then
    raise exception 'Il quiz deve avere da 1 a 50 domande' using errcode = '22023';
  end if;
  if nid is null then
    insert into public.quiz_libreria(titolo) values (t) returning id into nid;
  else
    update public.quiz_libreria set titolo = t, aggiornato_il = now() where id = nid;
    if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
    delete from public.quiz_libreria_domande where quiz_id = nid;
  end if;
  for d in select * from jsonb_array_elements(p_domande) loop
    nd := public.quiz_domanda_norm(d);
    insert into public.quiz_libreria_domande(quiz_id, ordine, tipo, testo, opzioni, corrette, immagine, punti_doppi, secondi_guida, config, scommessa)
    values (nid, i, nd->>'tipo', nd->>'testo', nd->'opzioni', nd->'corrette', nd->>'immagine', (nd->>'punti_doppi')::boolean, (nd->>'secondi_guida')::int,
      nd->'config', (nd->>'scommessa')::boolean);
    i := i + 1;
  end loop;
  return nid;
end $function$;

create or replace function public.quiz_lib_leggi(p_id uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare r jsonb;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select jsonb_build_object('id', q.id, 'titolo', q.titolo, 'domande', coalesce((
      select jsonb_agg(jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', d.opzioni, 'corrette', d.corrette,
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'secondi_guida', d.secondi_guida, 'config', d.config, 'scommessa', d.scommessa) order by d.ordine)
      from public.quiz_libreria_domande d where d.quiz_id = q.id), '[]'::jsonb))
    into r from public.quiz_libreria q where q.id = p_id;
  if r is null then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  return r;
end $function$;

-- le immagini delle domande Pin servono sempre, come quelle a svelamento
create or replace function public.quiz_lib_libera_immagini(p_id uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare paths text[];
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if not exists (select 1 from public.quiz_libreria where id = p_id) then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_libreria_domande where quiz_id = p_id and tipo in ('immagine_svelamento','pin') and immagine is not null) then
    raise exception 'Questo quiz ha domande a svelamento o Pin: le loro immagini non si possono liberare' using errcode = '22023';
  end if;
  select coalesce(array_agg(distinct immagine), '{}') into paths from public.quiz_libreria_domande where quiz_id = p_id and immagine is not null;
  update public.quiz_libreria_domande set immagine = null where quiz_id = p_id and immagine is not null;
  return public.quiz_img_orfane(paths);
end $function$;

create or replace function public.quiz_sessione_libera_immagini(p_sessione uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare paths text[];
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if not exists (select 1 from public.quiz_sessioni where id = p_sessione) then raise exception 'Sessione non trovata' using errcode = '22023'; end if;
  select coalesce(array_agg(distinct immagine), '{}') into paths from public.quiz_sessione_domande
   where sessione_id = p_sessione and immagine is not null and tipo not in ('immagine_svelamento','pin');
  update public.quiz_sessione_domande set immagine = null
   where sessione_id = p_sessione and immagine is not null and tipo not in ('immagine_svelamento','pin');
  return public.quiz_img_orfane(paths);
end $function$;

-- ======================= SESSIONI SUGLI EVENTI (staff) =======================
create or replace function public.quiz_sessione_collega(p_evento uuid, p_libreria uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; tit text; n int;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  perform 1 from public.eventi where id = p_evento for update;
  if not found then raise exception 'Evento non trovato' using errcode = '22023'; end if;
  select titolo into tit from public.quiz_libreria where id = p_libreria;
  if tit is null then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_libreria_domande where quiz_id = p_libreria;
  if n = 0 then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
  select * into s from public.quiz_sessioni where evento_id = p_evento for update;
  if found then
    if s.stato <> 'bozza' or exists (select 1 from public.quiz_partecipanti p where p.sessione_id = s.id) then
      raise exception 'Il quiz di questo evento è già iniziato: non si può sostituire' using errcode = '22023';
    end if;
    delete from public.quiz_sessione_domande where sessione_id = s.id;
    update public.quiz_sessioni set libreria_id = p_libreria, titolo = tit, aggiornato_il = now() where id = s.id returning * into s;
  else
    insert into public.quiz_sessioni(evento_id, libreria_id, titolo, codice_stanza)
    values (p_evento, p_libreria, tit, public.quiz_codice_nuovo()) returning * into s;
  end if;
  -- copia congelata delle domande
  insert into public.quiz_sessione_domande(sessione_id, ordine, tipo, testo, opzioni, corrette, immagine, punti_doppi, secondi_guida, config, scommessa)
  select s.id, d.ordine, d.tipo, d.testo, d.opzioni, d.corrette, d.immagine, d.punti_doppi, d.secondi_guida, d.config, d.scommessa
    from public.quiz_libreria_domande d where d.quiz_id = p_libreria order by d.ordine;
  return jsonb_build_object('id', s.id, 'codice_stanza', s.codice_stanza, 'stato', s.stato, 'titolo', s.titolo, 'n_domande', n);
end $function$;

-- ======================= SQUADRE (live) =======================
create or replace function public.quiz_squadre_imposta(p_sessione uuid, p_attiva boolean, p_squadre jsonb default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; sq jsonb := '[]'::jsonb; v jsonb; sid text; nm text; col text; ids text[] := '{}';
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza','lobby') then raise exception 'Le squadre si impostano solo prima di iniziare il quiz' using errcode = '22023'; end if;
  if p_squadre is null or jsonb_typeof(p_squadre) = 'null' then
    sq := case when jsonb_array_length(s.squadre) > 0 then s.squadre else public.quiz_squadre_default() end;
  else
    if jsonb_typeof(p_squadre) <> 'array' or jsonb_array_length(p_squadre) < 2 or jsonb_array_length(p_squadre) > 6 then
      raise exception 'Servono da 2 a 6 squadre' using errcode = '22023';
    end if;
    for v in select * from jsonb_array_elements(p_squadre) loop
      if jsonb_typeof(v) <> 'object' then raise exception 'Squadra non valida' using errcode = '22023'; end if;
      sid := lower(btrim(coalesce(v->>'id', '')));
      nm := btrim(regexp_replace(coalesce(v->>'nome', ''), '\s+', ' ', 'g'));
      col := btrim(coalesce(v->>'colore', ''));
      if sid !~ '^[a-z0-9_-]{1,20}$' or sid = any(ids) then raise exception 'Squadra non valida' using errcode = '22023'; end if;
      if nm = '' or char_length(nm) > 24 or not public.txt_ok(nm, 24) or nm ~ '[<>]' then
        raise exception 'Nome della squadra mancante o troppo lungo (massimo 24 caratteri)' using errcode = '22023';
      end if;
      if col !~ '^#[0-9A-Fa-f]{6}$' then raise exception 'Colore della squadra non valido' using errcode = '22023'; end if;
      ids := ids || sid;
      sq := sq || jsonb_build_array(jsonb_build_object('id', sid, 'nome', nm, 'colore', col));
    end loop;
  end if;
  update public.quiz_sessioni set modalita_squadre = coalesce(p_attiva, false),
    squadre = case when coalesce(p_attiva, false) then sq else s.squadre end, aggiornato_il = now() where id = s.id;
  -- chi era in una squadra che non esiste più torna senza squadra
  update public.quiz_partecipanti p set squadra_id = null where p.sessione_id = s.id and p.squadra_id is not null
    and not exists (select 1 from jsonb_array_elements(sq) e where e->>'id' = p.squadra_id);
  return public.quiz_stato_json(s.id, true);
end $function$;

create or replace function public.quiz_squadra_scegli(p_sessione uuid, p_squadra text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; sid text := lower(btrim(coalesce(p_squadra, '')));
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if not s.modalita_squadre then raise exception 'Questo quiz non è a squadre' using errcode = '22023'; end if;
  if s.stato not in ('bozza','lobby') then raise exception 'La squadra si sceglie solo nella lobby' using errcode = '22023'; end if;
  if not exists (select 1 from public.quiz_partecipanti where sessione_id = s.id and user_id = auth.uid()) then
    raise exception 'Prima entra nel quiz' using errcode = '42501';
  end if;
  if sid = '' then
    update public.quiz_partecipanti set squadra_id = null where sessione_id = s.id and user_id = auth.uid();
  else
    if not exists (select 1 from jsonb_array_elements(s.squadre) e where e->>'id' = sid) then raise exception 'Squadra non valida' using errcode = '22023'; end if;
    update public.quiz_partecipanti set squadra_id = sid where sessione_id = s.id and user_id = auth.uid();
  end if;
  return public.quiz_stato_json(s.id, false);
end $function$;

-- classifica a squadre: media dei punti dei componenti (squadre di dimensione diversa restano eque), totale e numero di giocatori
create or replace function public.quiz_classifica_squadre_json(p_sessione uuid) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object('pos', r.pos, 'id', r.id, 'nome', r.nome, 'colore', r.colore, 'media', r.media,
           'totale', r.totale, 'n_giocatori', r.n, 'mia', r.id = (select p.squadra_id from public.quiz_partecipanti p where p.sessione_id = p_sessione and p.user_id = auth.uid()))
         order by r.pos, r.nome), '[]'::jsonb)
  from (select t.*, rank() over (order by t.media desc, t.totale desc) pos from (
      select e->>'id' id, e->>'nome' nome, e->>'colore' colore,
        count(p.user_id)::int n, coalesce(sum(p.punteggio), 0)::int totale,
        case when count(p.user_id) = 0 then 0 else round(avg(p.punteggio))::int end media
      from public.quiz_sessioni s cross join jsonb_array_elements(s.squadre) e
      left join public.quiz_partecipanti p on p.sessione_id = s.id and p.squadra_id = e->>'id'
      where s.id = p_sessione group by e->>'id', e->>'nome', e->>'colore') t) r
$function$;

drop function if exists public.quiz_entra(text, uuid);
create or replace function public.quiz_entra(p_codice text default null, p_sessione uuid default null, p_squadra text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; m public.members; c text := upper(btrim(coalesce(p_codice, ''))); sid text := lower(btrim(coalesce(p_squadra, '')));
begin
  perform public.require_privacy_ok();
  if not public.quiz_modulo_attivo() then raise exception 'Il modulo Quiz non è attivo' using errcode = '22023'; end if;
  m := public.quiz_mio_membro();
  if m.id is null then raise exception 'Solo i soci attivi possono partecipare al quiz' using errcode = '42501'; end if;
  if p_sessione is not null then
    select * into s from public.quiz_sessioni where id = p_sessione;
  else
    if c !~ '^PG-[A-Z0-9]{4}$' then raise exception 'Codice stanza non valido (es. PG-AB12)' using errcode = '22023'; end if;
    select * into s from public.quiz_sessioni where codice_stanza = c;
  end if;
  if s.id is null then raise exception 'Quiz non trovato: controlla il codice' using errcode = '22023'; end if;
  if s.stato = 'bozza' and not public.is_staff() then raise exception 'Il quiz non è ancora aperto' using errcode = '22023'; end if;
  if sid <> '' and (not s.modalita_squadre or not exists (select 1 from jsonb_array_elements(s.squadre) e where e->>'id' = sid)) then sid := ''; end if;
  if s.stato <> 'conclusa' or public.is_staff() then
    insert into public.quiz_partecipanti(sessione_id, user_id, member_id, nome, squadra_id)
    values (s.id, auth.uid(), m.id, left(coalesce(nullif(btrim(m.soprannome), ''), btrim(m.nome || ' ' || coalesce(left(m.cognome, 1), '') || case when coalesce(m.cognome,'') <> '' then '.' else '' end)), 80),
      case when sid <> '' and s.stato in ('bozza','lobby') then sid end)
    on conflict (sessione_id, user_id) do nothing;
  end if;
  return public.quiz_stato_json(s.id, false);
end $function$;

-- ======================= STATO DEL QUIZ LIVE =======================
create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; nrisp int; dist jsonb; uid uuid := auth.uid(); dj jsonb; vede boolean;
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', coalesce(mio.punteggio, 0), 'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata,
    'modalita_squadre', s.modalita_squadre);
  if s.modalita_squadre then
    r := r || jsonb_build_object('squadre', s.squadre, 'mia_squadra', mio.squadra_id);
  end if;
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome, 'member_id', p.member_id)
        || case when s.modalita_squadre then jsonb_build_object('squadra_id', p.squadra_id) else '{}'::jsonb end order by p.entrato_il)
        from public.quiz_partecipanti p where p.sessione_id = s.id), '[]'::jsonb));
  end if;
  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa','classifica') then
    select * into d from public.quiz_sessione_domande where sessione_id = s.id and quiz_sessione_domande.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      vede := chiusa or p_staff;
      -- ordine delle opzioni mescolato per socio (stabile per la stessa domanda)
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      dj := jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', d.opzioni,
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'scommessa', d.scommessa, 'secondi_guida', d.secondi_guida, 'ordine', coalesce(ordine, '[]'::jsonb),
        'n_risposte', nrisp,
        'mia_risposta', mia.risposta, 'mia_corretta', case when chiusa then mia.corretta end, 'miei_punti', case when chiusa then mia.punti end,
        'mia_scommessa', mia.scommessa,
        -- configurazione: al giocatore solo la parte pubblica (mai bersaglio, raggio, valore esatto) finché la domanda è aperta
        'config', case when vede then d.config else public.quiz_config_pubblica(d.tipo, d.config) end)
        -- la risposta giusta compare solo a domanda chiusa o per lo staff (prima la chiave c'era, con valore null)
        || case when vede then jsonb_build_object('corrette', d.corrette) else '{}'::jsonb end;
      if chiusa then
        if d.tipo in ('pin','stima') then
          dist := '[]'::jsonb;
          -- risultati: i pin o i valori dei giocatori (solo a domanda chiusa)
          dj := dj || jsonb_build_object('risposte_giocatori', coalesce((select jsonb_agg(rr.risposta) from public.quiz_risposte rr
              where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'object'), '[]'::jsonb));
        elsif d.tipo = 'ordine' then
          dist := '[]'::jsonb;
        else
          select jsonb_agg(coalesce(c.k, 0) order by g.i) into dist
            from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
            left join (select (x)::int oi, count(*) k from public.quiz_risposte rr, jsonb_array_elements_text(rr.risposta) x
                        where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'array' group by 1) c on c.oi = g.i;
        end if;
        dj := dj || jsonb_build_object('distribuzione', coalesce(dist, '[]'::jsonb));
        if d.tipo = 'ordine' then
          dj := dj || jsonb_build_object('n_esatte', (select count(*) from public.quiz_risposte rr where rr.sessione_id = s.id and rr.domanda_id = d.id and rr.corretta));
        end if;
      end if;
      r := r || jsonb_build_object('domanda', dj);
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if s.modalita_squadre and (s.stato in ('classifica','conclusa') or p_staff) then
    r := r || jsonb_build_object('classifica_squadre', public.quiz_classifica_squadre_json(s.id));
  end if;
  if mio.user_id is not null and s.stato in ('classifica','conclusa') then
    r := r || jsonb_build_object('mia_posizione', (select count(*) + 1 from public.quiz_partecipanti p where p.sessione_id = s.id
        and (p.punteggio > mio.punteggio or (p.punteggio = mio.punteggio and p.risposte_giuste > mio.risposte_giuste))));
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
    if s.modalita_squadre then r := r || jsonb_build_object('podio_squadre', public.quiz_classifica_squadre_json(s.id)); end if;
  end if;
  return r;
end $function$;

-- ======================= RISPOSTA LIVE =======================
drop function if exists public.quiz_rispondi(uuid, uuid, jsonb);
create or replace function public.quiz_rispondi(p_sessione uuid, p_domanda uuid, p_risposta jsonb, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; risp jsonb;
  ok boolean; pts int := 0; ms int; quota numeric; sc text; t0 timestamptz := clock_timestamp();
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for share;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if not exists (select 1 from public.quiz_partecipanti where sessione_id = s.id and user_id = auth.uid()) then
    raise exception 'Prima entra nel quiz' using errcode = '42501';
  end if;
  if s.stato <> 'domanda_aperta' then raise exception 'La domanda non è aperta' using errcode = '22023'; end if;
  select * into d from public.quiz_sessione_domande where id = p_domanda and sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found then raise exception 'Questa non è la domanda in corso' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = auth.uid()) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposta, false);
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa or d.tipo = 'sondaggio' then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(s.domanda_aperta_il, t0))) * 1000)::int);
  if d.tipo = 'sondaggio' then
    ok := null; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi_guida, d.punti_doppi, sc);
  end if;
  insert into public.quiz_risposte(sessione_id, domanda_id, user_id, risposta, corretta, punti, ms, risposto_il, scommessa)
  values (s.id, d.id, auth.uid(), risp, ok, pts, ms, t0, sc);
  update public.quiz_partecipanti set punteggio = greatest(0, punteggio + pts), risposte_giuste = risposte_giuste + case when ok then 1 else 0 end
   where sessione_id = s.id and user_id = auth.uid();
  return jsonb_build_object('ok', true);
exception when unique_violation then
  raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
end $function$;

-- ======================= QUIZ SETTIMANALI =======================
create or replace function public.quiz_async_copia(p_asincrono uuid, p_libreria uuid) returns integer
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare n int; a public.quiz_asincroni;
begin
  select * into a from public.quiz_asincroni where id = p_asincrono;
  delete from public.quiz_asincroni_domande where asincrono_id = p_asincrono;
  insert into public.quiz_asincroni_domande(asincrono_id, ordine, tipo, testo, opzioni, corrette, immagine, punti_doppi, secondi, config, scommessa)
  select p_asincrono, row_number() over (order by d.ordine) - 1, d.tipo, d.testo, d.opzioni, d.corrette, d.immagine, d.punti_doppi,
         case when d.secondi_guida between 5 and 120 then d.secondi_guida else a.secondi_default end, d.config, d.scommessa
    from public.quiz_libreria_domande d where d.quiz_id = p_libreria and d.tipo <> 'sondaggio';
  get diagnostics n = row_count;
  return n;
end $function$;

create or replace function public.quiz_async_domanda_json(t quiz_asincroni_tentativi) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni; d public.quiz_asincroni_domande; did uuid; perm jsonb; ops jsonb := '[]'::jsonb; k int;
begin
  select * into a from public.quiz_asincroni where id = t.asincrono_id;
  if t.completato_il is not null or t.indice_corrente >= t.totale_domande then
    return jsonb_build_object('tentativo_id', t.id, 'asincrono_id', t.asincrono_id, 'titolo', a.titolo, 'completato', true,
      'punteggio', t.punteggio_totale, 'corrette', t.corrette_count, 'totale', t.totale_domande, 'xp', t.xp_assegnati);
  end if;
  did := (t.ordine_domande ->> t.indice_corrente)::uuid;
  select * into d from public.quiz_asincroni_domande where id = did and asincrono_id = t.asincrono_id;
  if not found then raise exception 'Domanda non trovata' using errcode = '22023'; end if;
  perm := coalesce(t.ordine_opzioni -> did::text, '[]'::jsonb);
  if jsonb_array_length(perm) <> jsonb_array_length(d.opzioni) then
    select jsonb_agg(x order by x) into perm from generate_series(0, jsonb_array_length(d.opzioni) - 1) x;
  end if;
  for k in select (v #>> '{}')::int from jsonb_array_elements(coalesce(perm, '[]'::jsonb)) v loop
    ops := ops || jsonb_build_array(jsonb_build_object('i', k, 'testo', d.opzioni ->> k));
  end loop;
  return jsonb_build_object('tentativo_id', t.id, 'asincrono_id', t.asincrono_id, 'titolo', a.titolo, 'completato', false,
    'indice', t.indice_corrente, 'numero', t.indice_corrente + 1, 'totale', t.totale_domande,
    'domanda', jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'immagine', d.immagine, 'punti_doppi', d.punti_doppi,
       'scommessa', d.scommessa, 'secondi', d.secondi, 'opzioni', ops, 'config', public.quiz_config_pubblica(d.tipo, d.config)),
    'aperta_il', t.domanda_aperta_il, 'adesso', clock_timestamp(),
    'scadenza', t.domanda_aperta_il + make_interval(secs => d.secondi),
    'punteggio', t.punteggio_totale, 'tab_switches', t.tab_switches);
end $function$;

drop function if exists public.quiz_async_rispondi(uuid, jsonb, integer);
create or replace function public.quiz_async_rispondi(p_tentativo_id uuid, p_risposte jsonb, p_tab_switches integer default 0, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare t public.quiz_asincroni_tentativi; d public.quiz_asincroni_domande; did uuid; risp jsonb;
  t0 timestamptz := clock_timestamp(); ms int; scad boolean; ok boolean; pts int := 0; ultima boolean; xp int := 0; esito jsonb; pos int; npart int;
  quota numeric; sc text; vuota boolean;
begin
  perform public.require_privacy_ok();
  select * into t from public.quiz_asincroni_tentativi where id = p_tentativo_id for update;
  if not found or t.user_id <> auth.uid() then raise exception 'Tentativo non trovato' using errcode = '42501'; end if;
  if t.completato_il is not null then raise exception 'Hai già completato questo quiz' using errcode = '22023'; end if;
  did := (t.ordine_domande ->> t.indice_corrente)::uuid;
  select * into d from public.quiz_asincroni_domande where id = did and asincrono_id = t.asincrono_id;
  if not found then raise exception 'Domanda non trovata' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_asincroni_risposte where tentativo_id = t.id and domanda_id = d.id) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  -- nei settimanali la risposta vuota è ammessa (tempo scaduto): vale 0 punti
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposte, true);
  vuota := risp = '[]'::jsonb;
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(t.domanda_aperta_il, t0))) * 1000)::int);
  scad := t.domanda_aperta_il is null or t0 - t.domanda_aperta_il > make_interval(secs => d.secondi + 3) or vuota;
  if scad then
    ok := false; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi, d.punti_doppi, sc);
  end if;
  insert into public.quiz_asincroni_risposte(tentativo_id, domanda_id, risposte, corretta, scaduta, punti, tempo_ms, risposto_il, scommessa)
  values (t.id, d.id, risp, ok, scad, pts, ms, t0, sc);
  ultima := t.indice_corrente + 1 >= t.totale_domande;
  update public.quiz_asincroni_tentativi set
    punteggio_totale = greatest(0, punteggio_totale + pts),
    corrette_count = corrette_count + case when ok then 1 else 0 end,
    tab_switches = least(10000, greatest(tab_switches, coalesce(p_tab_switches, 0))),
    indice_corrente = indice_corrente + 1,
    domanda_aperta_il = case when ultima then null else clock_timestamp() end,
    completato_il = case when ultima then t0 else null end
  where id = t.id returning * into t;
  if ultima and t.xp_assegnati = 0 then
    -- esperienza come nei quiz live: 10 a chi completa + 5 per ogni risposta giusta (max 30) + bonus podio 15/10/5
    select r.pos, r.n into pos, npart from (select x.id, rank() over (order by x.punteggio_totale desc, x.corrette_count desc) pos, count(*) over () n
        from public.quiz_asincroni_tentativi x where x.asincrono_id = t.asincrono_id and x.completato_il is not null) r where r.id = t.id;
    xp := least(50, 10 + least(30, 5 * t.corrette_count) + case pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end);
    update public.quiz_asincroni_tentativi set xp_assegnati = xp where id = t.id and xp_assegnati = 0 returning * into t;
  end if;
  esito := jsonb_build_object('corretta', ok, 'scaduta', scad, 'punti', pts, 'punti_doppi', d.punti_doppi, 'tipo', d.tipo, 'scommessa', sc,
    'parziale', (not ok and pts > 0), 'corrette', d.corrette, 'config', d.config);
  -- la risposta giusta della domanda appena chiusa si mostra solo a quiz chiuso e se previsto; allo staff sempre
  if not (public.is_staff() or exists (select 1 from public.quiz_asincroni a where a.id = t.asincrono_id
        and public.quiz_async_stato_eff(a) = 'chiuso' and a.mostra_soluzioni_dopo_chiusura)) then
    esito := esito - 'corrette' - 'config';
  end if;
  return jsonb_build_object('esito', esito, 'prossima', public.quiz_async_domanda_json(t));
end $function$;

-- soluzioni del quiz settimanale: anche configurazione (bersaglio, valore esatto) quando le soluzioni sono visibili
create or replace function public.quiz_async_classifica(p_asincrono_id uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni; st boolean := public.is_staff(); m public.members; eff text; mio_finito boolean; vedi_sol boolean; cl jsonb; sol jsonb;
begin
  perform public.require_privacy_ok();
  m := public.quiz_mio_membro();
  select * into a from public.quiz_asincroni where id = p_asincrono_id;
  if not found or (a.stato = 'bozza' and not st) then raise exception 'Quiz settimanale non trovato' using errcode = '22023'; end if;
  eff := public.quiz_async_stato_eff(a);
  select exists (select 1 from public.quiz_asincroni_tentativi t where t.asincrono_id = a.id and t.socio_id = m.id and t.completato_il is not null) into mio_finito;
  if not (st or eff = 'chiuso' or mio_finito) then
    raise exception 'La classifica si vede dopo aver completato il quiz o alla chiusura' using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('pos', r.pos, 'nome', r.nome, 'member_id', r.socio_id, 'punteggio', r.punteggio_totale,
      'risposte_giuste', r.corrette_count, 'totale', r.totale_domande, 'io', r.socio_id = m.id,
      'completato_il', r.completato_il) || case when st then jsonb_build_object('tab_switches', r.tab_switches, 'xp', r.xp_assegnati) else '{}'::jsonb end
      order by r.pos, r.completato_il), '[]'::jsonb) into cl
    from (select t.*, rank() over (order by t.punteggio_totale desc, t.corrette_count desc) pos
            from public.quiz_asincroni_tentativi t where t.asincrono_id = a.id and t.completato_il is not null) r;
  vedi_sol := st or (eff = 'chiuso' and a.mostra_soluzioni_dopo_chiusura);
  if vedi_sol then
    select coalesce(jsonb_agg(jsonb_build_object('numero', d.ordine + 1, 'testo', d.testo, 'tipo', d.tipo, 'opzioni', d.opzioni, 'corrette', d.corrette,
       'immagine', d.immagine, 'config', d.config) order by d.ordine), '[]'::jsonb) into sol
      from public.quiz_asincroni_domande d where d.asincrono_id = a.id;
  end if;
  return jsonb_build_object('id', a.id, 'titolo', a.titolo, 'stato', eff, 'chiude_il', a.chiude_il, 'classifica', cl,
    'soluzioni_visibili', vedi_sol, 'staff', st) || case when vedi_sol then jsonb_build_object('soluzioni', sol) else '{}'::jsonb end;
end $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_async_copia(uuid, uuid) from public, anon, authenticated;
revoke all on function public.quiz_async_domanda_json(quiz_asincroni_tentativi) from public, anon, authenticated;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;
revoke all on function public.quiz_classifica_squadre_json(uuid) from public, anon, authenticated;
revoke all on function public.quiz_lib_salva(uuid, text, jsonb) from public, anon;
revoke all on function public.quiz_lib_leggi(uuid) from public, anon;
revoke all on function public.quiz_lib_libera_immagini(uuid) from public, anon;
revoke all on function public.quiz_sessione_libera_immagini(uuid) from public, anon;
revoke all on function public.quiz_sessione_collega(uuid, uuid) from public, anon;
revoke all on function public.quiz_entra(text, uuid, text) from public, anon;
revoke all on function public.quiz_rispondi(uuid, uuid, jsonb, text) from public, anon;
revoke all on function public.quiz_async_rispondi(uuid, jsonb, integer, text) from public, anon;
revoke all on function public.quiz_async_classifica(uuid) from public, anon;
revoke all on function public.quiz_squadre_imposta(uuid, boolean, jsonb) from public, anon;
revoke all on function public.quiz_squadra_scegli(uuid, text) from public, anon;
grant execute on function public.quiz_lib_salva(uuid, text, jsonb) to authenticated;
grant execute on function public.quiz_lib_leggi(uuid) to authenticated;
grant execute on function public.quiz_lib_libera_immagini(uuid) to authenticated;
grant execute on function public.quiz_sessione_libera_immagini(uuid) to authenticated;
grant execute on function public.quiz_sessione_collega(uuid, uuid) to authenticated;
grant execute on function public.quiz_entra(text, uuid, text) to authenticated;
grant execute on function public.quiz_rispondi(uuid, uuid, jsonb, text) to authenticated;
grant execute on function public.quiz_async_rispondi(uuid, jsonb, integer, text) to authenticated;
grant execute on function public.quiz_async_classifica(uuid) to authenticated;
grant execute on function public.quiz_squadre_imposta(uuid, boolean, jsonb) to authenticated;
grant execute on function public.quiz_squadra_scegli(uuid, text) to authenticated;

notify pgrst, 'reload schema';
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (11, '0011_modulo_quiz_t3.sql', '96433ab5c4b3e31301be80561a1c0350bfc74e09ef2596b7245f37fc2c4c4f8d', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0012 (stesso testo di supabase/aggiornamenti/0012_modulo_quiz_t3_fix.sql) ----
-- 0012_modulo_quiz_t3_fix.sql — v41.34.0
-- Modulo Quiz (Tappa 3), correzioni trovate con la prova sul database di test:
-- 1) quiz settimanali: una domanda Pin o Stima (senza risposte elencate) salvava «null» nell'ordine delle opzioni del tentativo e
--    quiz_async_inizia / quiz_async_domanda_corrente fallivano («cannot get array length of a scalar»). Ora un ordine che non è un
--    elenco vale come elenco vuoto.
-- 2) Ordinamento: gli elementi sono salvati nell'ordine giusto, quindi la loro posizione originale (indice) rivelava la soluzione.
--    Al giocatore, finché la domanda è aperta, gli elementi arrivano mescolati e rinumerati per posizione mostrata (0, 1, 2…);
--    la risposta arriva come posizioni mostrate e il server la riporta agli indici originali prima di calcolare il punteggio.
--    A domanda chiusa (o per lo staff) tutto resta come prima: indici originali e ordine giusto.
-- Generico, nessun dato dell'associazione. Idempotente.

-- ordine delle opzioni salvato nel tentativo per una domanda: sempre un elenco
create or replace function public.quiz_async_perm(t public.quiz_asincroni_tentativi, p_domanda uuid, p_n integer) returns jsonb
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare perm jsonb := t.ordine_opzioni -> p_domanda::text;
begin
  if perm is null or jsonb_typeof(perm) <> 'array' or jsonb_array_length(perm) <> p_n
     or (select count(distinct e) from jsonb_array_elements_text(perm) e) <> p_n
     or exists (select 1 from jsonb_array_elements_text(perm) e where e !~ '^[0-9]+$' or e::int >= p_n) then
    select coalesce(jsonb_agg(x order by x), '[]'::jsonb) into perm from generate_series(0, p_n - 1) x;
  end if;
  return perm;
end $function$;

-- da posizioni mostrate a indici originali: ogni posizione p diventa perm[p]
create or replace function public.quiz_ordine_da_mostrato(p_perm jsonb, p_risposta jsonb) returns jsonb
 language sql immutable set search_path = public, pg_temp as $function$
  select case when jsonb_typeof(p_risposta) = 'array' then
    coalesce((select jsonb_agg(p_perm -> ((e #>> '{}')::int) order by n.pos)
                from jsonb_array_elements(p_risposta) with ordinality n(e, pos)
               where jsonb_typeof(e) = 'number' and (e #>> '{}') ~ '^[0-9]+$' and (e #>> '{}')::int < jsonb_array_length(p_perm)), '[]'::jsonb)
    else p_risposta end
$function$;

revoke all on function public.quiz_async_perm(public.quiz_asincroni_tentativi, uuid, integer) from public, anon, authenticated;
revoke all on function public.quiz_ordine_da_mostrato(jsonb, jsonb) from public, anon, authenticated;

-- ======================= SETTIMANALI: domanda corrente =======================
create or replace function public.quiz_async_domanda_json(t quiz_asincroni_tentativi) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni; d public.quiz_asincroni_domande; did uuid; perm jsonb; ops jsonb := '[]'::jsonb; k int; pos int := 0;
begin
  select * into a from public.quiz_asincroni where id = t.asincrono_id;
  if t.completato_il is not null or t.indice_corrente >= t.totale_domande then
    return jsonb_build_object('tentativo_id', t.id, 'asincrono_id', t.asincrono_id, 'titolo', a.titolo, 'completato', true,
      'punteggio', t.punteggio_totale, 'corrette', t.corrette_count, 'totale', t.totale_domande, 'xp', t.xp_assegnati);
  end if;
  did := (t.ordine_domande ->> t.indice_corrente)::uuid;
  select * into d from public.quiz_asincroni_domande where id = did and asincrono_id = t.asincrono_id;
  if not found then raise exception 'Domanda non trovata' using errcode = '22023'; end if;
  perm := public.quiz_async_perm(t, did, jsonb_array_length(d.opzioni));
  for k in select (v #>> '{}')::int from jsonb_array_elements(perm) v loop
    -- ordinamento: l'indice mostrato è la posizione nella lista mescolata, non la posizione giusta
    ops := ops || jsonb_build_array(jsonb_build_object('i', case when d.tipo = 'ordine' then pos else k end, 'testo', d.opzioni ->> k));
    pos := pos + 1;
  end loop;
  return jsonb_build_object('tentativo_id', t.id, 'asincrono_id', t.asincrono_id, 'titolo', a.titolo, 'completato', false,
    'indice', t.indice_corrente, 'numero', t.indice_corrente + 1, 'totale', t.totale_domande,
    'domanda', jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'immagine', d.immagine, 'punti_doppi', d.punti_doppi,
       'scommessa', d.scommessa, 'secondi', d.secondi, 'opzioni', ops, 'config', public.quiz_config_pubblica(d.tipo, d.config)),
    'aperta_il', t.domanda_aperta_il, 'adesso', clock_timestamp(),
    'scadenza', t.domanda_aperta_il + make_interval(secs => d.secondi),
    'punteggio', t.punteggio_totale, 'tab_switches', t.tab_switches);
end $function$;

-- ======================= SETTIMANALI: risposta =======================
create or replace function public.quiz_async_rispondi(p_tentativo_id uuid, p_risposte jsonb, p_tab_switches integer default 0, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare t public.quiz_asincroni_tentativi; d public.quiz_asincroni_domande; did uuid; risp jsonb;
  t0 timestamptz := clock_timestamp(); ms int; scad boolean; ok boolean; pts int := 0; ultima boolean; xp int := 0; esito jsonb; pos int; npart int;
  quota numeric; sc text; vuota boolean;
begin
  perform public.require_privacy_ok();
  select * into t from public.quiz_asincroni_tentativi where id = p_tentativo_id for update;
  if not found or t.user_id <> auth.uid() then raise exception 'Tentativo non trovato' using errcode = '42501'; end if;
  if t.completato_il is not null then raise exception 'Hai già completato questo quiz' using errcode = '22023'; end if;
  did := (t.ordine_domande ->> t.indice_corrente)::uuid;
  select * into d from public.quiz_asincroni_domande where id = did and asincrono_id = t.asincrono_id;
  if not found then raise exception 'Domanda non trovata' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_asincroni_risposte where tentativo_id = t.id and domanda_id = d.id) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  -- ordinamento: il giocatore manda le posizioni mostrate (lista mescolata), si torna agli indici originali
  if d.tipo = 'ordine' and jsonb_typeof(p_risposte) = 'array' and jsonb_array_length(p_risposte) > 0 then
    p_risposte := public.quiz_ordine_da_mostrato(public.quiz_async_perm(t, d.id, jsonb_array_length(d.opzioni)), p_risposte);
  end if;
  -- nei settimanali la risposta vuota è ammessa (tempo scaduto): vale 0 punti
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposte, true);
  vuota := risp = '[]'::jsonb;
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(t.domanda_aperta_il, t0))) * 1000)::int);
  scad := t.domanda_aperta_il is null or t0 - t.domanda_aperta_il > make_interval(secs => d.secondi + 3) or vuota;
  if scad then
    ok := false; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi, d.punti_doppi, sc);
  end if;
  insert into public.quiz_asincroni_risposte(tentativo_id, domanda_id, risposte, corretta, scaduta, punti, tempo_ms, risposto_il, scommessa)
  values (t.id, d.id, risp, ok, scad, pts, ms, t0, sc);
  ultima := t.indice_corrente + 1 >= t.totale_domande;
  update public.quiz_asincroni_tentativi set
    punteggio_totale = greatest(0, punteggio_totale + pts),
    corrette_count = corrette_count + case when ok then 1 else 0 end,
    tab_switches = least(10000, greatest(tab_switches, coalesce(p_tab_switches, 0))),
    indice_corrente = indice_corrente + 1,
    domanda_aperta_il = case when ultima then null else clock_timestamp() end,
    completato_il = case when ultima then t0 else null end
  where id = t.id returning * into t;
  if ultima and t.xp_assegnati = 0 then
    -- esperienza come nei quiz live: 10 a chi completa + 5 per ogni risposta giusta (max 30) + bonus podio 15/10/5
    select r.pos, r.n into pos, npart from (select x.id, rank() over (order by x.punteggio_totale desc, x.corrette_count desc) pos, count(*) over () n
        from public.quiz_asincroni_tentativi x where x.asincrono_id = t.asincrono_id and x.completato_il is not null) r where r.id = t.id;
    xp := least(50, 10 + least(30, 5 * t.corrette_count) + case pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end);
    update public.quiz_asincroni_tentativi set xp_assegnati = xp where id = t.id and xp_assegnati = 0 returning * into t;
  end if;
  esito := jsonb_build_object('corretta', ok, 'scaduta', scad, 'punti', pts, 'punti_doppi', d.punti_doppi, 'tipo', d.tipo, 'scommessa', sc,
    'parziale', (not ok and pts > 0), 'corrette', d.corrette, 'config', d.config);
  -- la risposta giusta della domanda appena chiusa si mostra solo a quiz chiuso e se previsto; allo staff sempre
  if not (public.is_staff() or exists (select 1 from public.quiz_asincroni a where a.id = t.asincrono_id
        and public.quiz_async_stato_eff(a) = 'chiuso' and a.mostra_soluzioni_dopo_chiusura)) then
    esito := esito - 'corrette' - 'config';
  end if;
  return jsonb_build_object('esito', esito, 'prossima', public.quiz_async_domanda_json(t));
end $function$;

-- ======================= LIVE: stato =======================
create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; nrisp int; dist jsonb; uid uuid := auth.uid(); dj jsonb; vede boolean; ops jsonb;
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', coalesce(mio.punteggio, 0), 'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata,
    'modalita_squadre', s.modalita_squadre);
  if s.modalita_squadre then
    r := r || jsonb_build_object('squadre', s.squadre, 'mia_squadra', mio.squadra_id);
  end if;
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome, 'member_id', p.member_id)
        || case when s.modalita_squadre then jsonb_build_object('squadra_id', p.squadra_id) else '{}'::jsonb end order by p.entrato_il)
        from public.quiz_partecipanti p where p.sessione_id = s.id), '[]'::jsonb));
  end if;
  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa','classifica') then
    select * into d from public.quiz_sessione_domande where sessione_id = s.id and quiz_sessione_domande.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      vede := chiusa or p_staff;
      -- ordine delle opzioni mescolato per socio (stabile per la stessa domanda)
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      ops := d.opzioni;
      -- ordinamento aperto, per il giocatore: elementi già mescolati e rinumerati 0, 1, 2… (la posizione originale è quella giusta)
      if d.tipo = 'ordine' and not vede and ordine is not null then
        select jsonb_agg(d.opzioni -> (e #>> '{}')::int order by n.pos) into ops from jsonb_array_elements(ordine) with ordinality n(e, pos);
        select jsonb_agg(g - 1 order by g) into ordine from generate_series(1, jsonb_array_length(d.opzioni)) g;
      end if;
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      dj := jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', coalesce(ops, d.opzioni),
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'scommessa', d.scommessa, 'secondi_guida', d.secondi_guida, 'ordine', coalesce(ordine, '[]'::jsonb),
        'n_risposte', nrisp,
        'mia_risposta', mia.risposta, 'mia_corretta', case when chiusa then mia.corretta end, 'miei_punti', case when chiusa then mia.punti end,
        'mia_scommessa', mia.scommessa,
        -- configurazione: al giocatore solo la parte pubblica (mai bersaglio, raggio, valore esatto) finché la domanda è aperta
        'config', case when vede then d.config else public.quiz_config_pubblica(d.tipo, d.config) end)
        -- la risposta giusta compare solo a domanda chiusa o per lo staff (prima la chiave c'era, con valore null)
        || case when vede then jsonb_build_object('corrette', d.corrette) else '{}'::jsonb end;
      if chiusa then
        if d.tipo in ('pin','stima') then
          dist := '[]'::jsonb;
          -- risultati: i pin o i valori dei giocatori (solo a domanda chiusa)
          dj := dj || jsonb_build_object('risposte_giocatori', coalesce((select jsonb_agg(rr.risposta) from public.quiz_risposte rr
              where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'object'), '[]'::jsonb));
        elsif d.tipo = 'ordine' then
          dist := '[]'::jsonb;
        else
          select jsonb_agg(coalesce(c.k, 0) order by g.i) into dist
            from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
            left join (select (x)::int oi, count(*) k from public.quiz_risposte rr, jsonb_array_elements_text(rr.risposta) x
                        where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'array' group by 1) c on c.oi = g.i;
        end if;
        dj := dj || jsonb_build_object('distribuzione', coalesce(dist, '[]'::jsonb));
        if d.tipo = 'ordine' then
          dj := dj || jsonb_build_object('n_esatte', (select count(*) from public.quiz_risposte rr where rr.sessione_id = s.id and rr.domanda_id = d.id and rr.corretta));
        end if;
      end if;
      r := r || jsonb_build_object('domanda', dj);
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if s.modalita_squadre and (s.stato in ('classifica','conclusa') or p_staff) then
    r := r || jsonb_build_object('classifica_squadre', public.quiz_classifica_squadre_json(s.id));
  end if;
  if mio.user_id is not null and s.stato in ('classifica','conclusa') then
    r := r || jsonb_build_object('mia_posizione', (select count(*) + 1 from public.quiz_partecipanti p where p.sessione_id = s.id
        and (p.punteggio > mio.punteggio or (p.punteggio = mio.punteggio and p.risposte_giuste > mio.risposte_giuste))));
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
    if s.modalita_squadre then r := r || jsonb_build_object('podio_squadre', public.quiz_classifica_squadre_json(s.id)); end if;
  end if;
  return r;
end $function$;

-- ======================= LIVE: risposta =======================
create or replace function public.quiz_rispondi(p_sessione uuid, p_domanda uuid, p_risposta jsonb, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; risp jsonb; perm jsonb;
  ok boolean; pts int := 0; ms int; quota numeric; sc text; t0 timestamptz := clock_timestamp();
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for share;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if not exists (select 1 from public.quiz_partecipanti where sessione_id = s.id and user_id = auth.uid()) then
    raise exception 'Prima entra nel quiz' using errcode = '42501';
  end if;
  if s.stato <> 'domanda_aperta' then raise exception 'La domanda non è aperta' using errcode = '22023'; end if;
  select * into d from public.quiz_sessione_domande where id = p_domanda and sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found then raise exception 'Questa non è la domanda in corso' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = auth.uid()) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  -- ordinamento: il giocatore manda le posizioni mostrate (lista mescolata per lui), si torna agli indici originali
  if d.tipo = 'ordine' and jsonb_typeof(p_risposta) = 'array' and jsonb_array_length(p_risposta) > 0 then
    select jsonb_agg(g.i - 1 order by md5(d.id::text || auth.uid()::text || g.i::text)) into perm
      from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
    p_risposta := public.quiz_ordine_da_mostrato(perm, p_risposta);
  end if;
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposta, false);
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa or d.tipo = 'sondaggio' then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(s.domanda_aperta_il, t0))) * 1000)::int);
  if d.tipo = 'sondaggio' then
    ok := null; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi_guida, d.punti_doppi, sc);
  end if;
  insert into public.quiz_risposte(sessione_id, domanda_id, user_id, risposta, corretta, punti, ms, risposto_il, scommessa)
  values (s.id, d.id, auth.uid(), risp, ok, pts, ms, t0, sc);
  update public.quiz_partecipanti set punteggio = greatest(0, punteggio + pts), risposte_giuste = risposte_giuste + case when ok then 1 else 0 end
   where sessione_id = s.id and user_id = auth.uid();
  return jsonb_build_object('ok', true);
exception when unique_violation then
  raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
end $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_async_domanda_json(quiz_asincroni_tentativi) from public, anon, authenticated;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;
revoke all on function public.quiz_rispondi(uuid, uuid, jsonb, text) from public, anon;
revoke all on function public.quiz_async_rispondi(uuid, jsonb, integer, text) from public, anon;
grant execute on function public.quiz_rispondi(uuid, uuid, jsonb, text) to authenticated;
grant execute on function public.quiz_async_rispondi(uuid, jsonb, integer, text) to authenticated;

notify pgrst, 'reload schema';
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (12, '0012_modulo_quiz_t3_fix.sql', '24779276fe2fe2c0afe124ac215f0ef525db08bf115848300e172f91d4bf6e0e', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0013 (stesso testo di supabase/aggiornamenti/0013_quiz_multipla_parziale.sql) ----
-- 0013_quiz_multipla_parziale.sql — v41.34.2
-- Modulo Quiz: nelle domande «Seleziona tutte le giuste» (multipla_tutti) anche una risposta in parte giusta dà qualche punto.
-- Regola approvata:
--  - tutte le giuste e nessun errore: 100% dei punti + bonus velocità (come prima, corretta = true);
--  - risposta parziale, solo se le giuste trovate superano gli errori (giuste_trovate > sbagliate e > 0):
--    ROUND(1000 × 0,35 × (giuste_trovate − sbagliate) / tot_giuste), senza bonus velocità, × punti doppi × scommessa (0,5 / 1 / 2);
--  - altrimenti (nessuna giusta, oppure errori >= giuste, es. tutte spuntate a caso): 0 punti, o la penalità della scommessa alta come in 0011.
-- Vale per i quiz live (quiz_rispondi) e per i quiz settimanali (quiz_async_rispondi).
-- Generico, nessun dato dell'associazione. Idempotente.

create or replace function public.quiz_multipla_parziale(p_corrette jsonb, p_risposta jsonb, p_doppi boolean, p_scommessa text) returns integer
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare tot int; trovate int := 0; sbagliate int := 0; m numeric := 1; v jsonb; corr jsonb;
begin
  if p_corrette is null or jsonb_typeof(p_corrette) <> 'array' or p_risposta is null or jsonb_typeof(p_risposta) <> 'array' then return 0; end if;
  select coalesce(jsonb_agg(distinct e), '[]'::jsonb) into corr from jsonb_array_elements(p_corrette) e;
  tot := jsonb_array_length(corr);
  if tot = 0 then return 0; end if;
  for v in select distinct e from jsonb_array_elements(p_risposta) e loop
    if corr @> v then trovate := trovate + 1; else sbagliate := sbagliate + 1; end if;
  end loop;
  if trovate = tot and sbagliate = 0 then return 0; end if; -- risposta completa: punteggio pieno calcolato come prima
  if trovate <= 0 or trovate <= sbagliate then return 0; end if;
  if p_scommessa = 'basso' then m := 0.5; elsif p_scommessa = 'alto' then m := 2; end if;
  return round(1000 * 0.35 * (trovate - sbagliate)::numeric / tot * case when p_doppi then 2 else 1 end * m);
end $function$;

revoke all on function public.quiz_multipla_parziale(jsonb, jsonb, boolean, text) from public, anon, authenticated;

-- ======================= LIVE: risposta =======================
create or replace function public.quiz_rispondi(p_sessione uuid, p_domanda uuid, p_risposta jsonb, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; risp jsonb; perm jsonb;
  ok boolean; pts int := 0; ms int; quota numeric; sc text; t0 timestamptz := clock_timestamp();
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for share;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if not exists (select 1 from public.quiz_partecipanti where sessione_id = s.id and user_id = auth.uid()) then
    raise exception 'Prima entra nel quiz' using errcode = '42501';
  end if;
  if s.stato <> 'domanda_aperta' then raise exception 'La domanda non è aperta' using errcode = '22023'; end if;
  select * into d from public.quiz_sessione_domande where id = p_domanda and sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found then raise exception 'Questa non è la domanda in corso' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = auth.uid()) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  -- ordinamento: il giocatore manda le posizioni mostrate (lista mescolata per lui), si torna agli indici originali
  if d.tipo = 'ordine' and jsonb_typeof(p_risposta) = 'array' and jsonb_array_length(p_risposta) > 0 then
    select jsonb_agg(g.i - 1 order by md5(d.id::text || auth.uid()::text || g.i::text)) into perm
      from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
    p_risposta := public.quiz_ordine_da_mostrato(perm, p_risposta);
  end if;
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposta, false);
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa or d.tipo = 'sondaggio' then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(s.domanda_aperta_il, t0))) * 1000)::int);
  if d.tipo = 'sondaggio' then
    ok := null; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi_guida, d.punti_doppi, sc);
    -- 0013: «Seleziona tutte le giuste» in parte giusta: punti parziali senza bonus velocità
    if d.tipo = 'multipla_tutti' and not ok then
      pts := coalesce(nullif(public.quiz_multipla_parziale(d.corrette, risp, d.punti_doppi, sc), 0), pts);
    end if;
  end if;
  insert into public.quiz_risposte(sessione_id, domanda_id, user_id, risposta, corretta, punti, ms, risposto_il, scommessa)
  values (s.id, d.id, auth.uid(), risp, ok, pts, ms, t0, sc);
  update public.quiz_partecipanti set punteggio = greatest(0, punteggio + pts), risposte_giuste = risposte_giuste + case when ok then 1 else 0 end
   where sessione_id = s.id and user_id = auth.uid();
  return jsonb_build_object('ok', true);
exception when unique_violation then
  raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
end $function$;

-- ======================= SETTIMANALI: risposta =======================
create or replace function public.quiz_async_rispondi(p_tentativo_id uuid, p_risposte jsonb, p_tab_switches integer default 0, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare t public.quiz_asincroni_tentativi; d public.quiz_asincroni_domande; did uuid; risp jsonb;
  t0 timestamptz := clock_timestamp(); ms int; scad boolean; ok boolean; pts int := 0; ultima boolean; xp int := 0; esito jsonb; pos int; npart int;
  quota numeric; sc text; vuota boolean;
begin
  perform public.require_privacy_ok();
  select * into t from public.quiz_asincroni_tentativi where id = p_tentativo_id for update;
  if not found or t.user_id <> auth.uid() then raise exception 'Tentativo non trovato' using errcode = '42501'; end if;
  if t.completato_il is not null then raise exception 'Hai già completato questo quiz' using errcode = '22023'; end if;
  did := (t.ordine_domande ->> t.indice_corrente)::uuid;
  select * into d from public.quiz_asincroni_domande where id = did and asincrono_id = t.asincrono_id;
  if not found then raise exception 'Domanda non trovata' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_asincroni_risposte where tentativo_id = t.id and domanda_id = d.id) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  -- ordinamento: il giocatore manda le posizioni mostrate (lista mescolata), si torna agli indici originali
  if d.tipo = 'ordine' and jsonb_typeof(p_risposte) = 'array' and jsonb_array_length(p_risposte) > 0 then
    p_risposte := public.quiz_ordine_da_mostrato(public.quiz_async_perm(t, d.id, jsonb_array_length(d.opzioni)), p_risposte);
  end if;
  -- nei settimanali la risposta vuota è ammessa (tempo scaduto): vale 0 punti
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposte, true);
  vuota := risp = '[]'::jsonb;
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(t.domanda_aperta_il, t0))) * 1000)::int);
  scad := t.domanda_aperta_il is null or t0 - t.domanda_aperta_il > make_interval(secs => d.secondi + 3) or vuota;
  if scad then
    ok := false; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi, d.punti_doppi, sc);
    -- 0013: «Seleziona tutte le giuste» in parte giusta: punti parziali senza bonus velocità
    if d.tipo = 'multipla_tutti' and not ok then
      pts := coalesce(nullif(public.quiz_multipla_parziale(d.corrette, risp, d.punti_doppi, sc), 0), pts);
    end if;
  end if;
  insert into public.quiz_asincroni_risposte(tentativo_id, domanda_id, risposte, corretta, scaduta, punti, tempo_ms, risposto_il, scommessa)
  values (t.id, d.id, risp, ok, scad, pts, ms, t0, sc);
  ultima := t.indice_corrente + 1 >= t.totale_domande;
  update public.quiz_asincroni_tentativi set
    punteggio_totale = greatest(0, punteggio_totale + pts),
    corrette_count = corrette_count + case when ok then 1 else 0 end,
    tab_switches = least(10000, greatest(tab_switches, coalesce(p_tab_switches, 0))),
    indice_corrente = indice_corrente + 1,
    domanda_aperta_il = case when ultima then null else clock_timestamp() end,
    completato_il = case when ultima then t0 else null end
  where id = t.id returning * into t;
  if ultima and t.xp_assegnati = 0 then
    -- esperienza come nei quiz live: 10 a chi completa + 5 per ogni risposta giusta (max 30) + bonus podio 15/10/5
    select r.pos, r.n into pos, npart from (select x.id, rank() over (order by x.punteggio_totale desc, x.corrette_count desc) pos, count(*) over () n
        from public.quiz_asincroni_tentativi x where x.asincrono_id = t.asincrono_id and x.completato_il is not null) r where r.id = t.id;
    xp := least(50, 10 + least(30, 5 * t.corrette_count) + case pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end);
    update public.quiz_asincroni_tentativi set xp_assegnati = xp where id = t.id and xp_assegnati = 0 returning * into t;
  end if;
  esito := jsonb_build_object('corretta', ok, 'scaduta', scad, 'punti', pts, 'punti_doppi', d.punti_doppi, 'tipo', d.tipo, 'scommessa', sc,
    'parziale', (not ok and pts > 0), 'corrette', d.corrette, 'config', d.config);
  -- la risposta giusta della domanda appena chiusa si mostra solo a quiz chiuso e se previsto; allo staff sempre
  if not (public.is_staff() or exists (select 1 from public.quiz_asincroni a where a.id = t.asincrono_id
        and public.quiz_async_stato_eff(a) = 'chiuso' and a.mostra_soluzioni_dopo_chiusura)) then
    esito := esito - 'corrette' - 'config';
  end if;
  return jsonb_build_object('esito', esito, 'prossima', public.quiz_async_domanda_json(t));
end $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_rispondi(uuid, uuid, jsonb, text) from public, anon;
revoke all on function public.quiz_async_rispondi(uuid, jsonb, integer, text) from public, anon;
grant execute on function public.quiz_rispondi(uuid, uuid, jsonb, text) to authenticated;
grant execute on function public.quiz_async_rispondi(uuid, jsonb, integer, text) to authenticated;

notify pgrst, 'reload schema';
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (13, '0013_quiz_multipla_parziale.sql', '8f38721a04ec99b9c2518616ce8d97df29d61914d944f2fa1afde773a4c3a153', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0014 (stesso testo di supabase/aggiornamenti/0014_quiz_scommessa_rischio.sql) ----
-- 0014_quiz_scommessa_rischio.sql — v41.34.3
-- Modulo Quiz: Scommessa a 3 livelli con rischio crescente (regola approvata), per le domande con scommessa = true.
--  - Prudente (basso): se la risposta vale punti → 0,5× punti; se sbagli del tutto (0 punti) → 0 (nessuna penalità);
--  - Normale:          se la risposta vale punti → 1× punti;   se sbagli del tutto (0 punti) → −25% dei punti base (1000), × punti doppi (es. −250 / −500);
--  - Alto:             se la risposta vale punti → 2× punti;   se sbagli del tutto (0 punti) → −75% dei punti base (1000), × punti doppi (es. −750 / −1500).
-- Il punteggio totale del giocatore non scende mai sotto zero (greatest(0, …) già presente in quiz_rispondi e quiz_async_rispondi).
-- Vale per i quiz live (quiz_rispondi) e per i quiz settimanali (quiz_async_rispondi), che calcolano i punti con quiz_punti_calc.
-- Generico, nessun dato dell'associazione. Idempotente.

-- punti di una risposta: base da 1000 (subito) a 500 (allo scadere del tempo guida) × quota × punti doppi × scommessa.
-- Scommessa sbagliata del tutto (quota 0): Prudente 0, Normale −25%, Alto −75% dei punti base della domanda (1000 × punti doppi).
create or replace function public.quiz_punti_calc(p_quota numeric, p_ms integer, p_secondi integer, p_doppi boolean, p_scommessa text) returns integer
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare base numeric; m numeric := 1;
begin
  base := round(1000 - 500 * least(1, greatest(0, coalesce(p_ms, 0)) / (greatest(1, coalesce(p_secondi, 20)) * 1000.0)));
  if p_scommessa = 'basso' then m := 0.5; elsif p_scommessa = 'alto' then m := 2; end if;
  if coalesce(p_quota, 0) > 0 then
    return round(base * p_quota * case when p_doppi then 2 else 1 end * m);
  end if;
  -- 0014: penalità solo se la domanda ha la scommessa (p_scommessa non nullo) e la risposta è sbagliata del tutto
  if p_scommessa = 'normale' then return -round(1000 * 0.25 * case when p_doppi then 2 else 1 end); end if;
  if p_scommessa = 'alto' then return -round(1000 * 0.75 * case when p_doppi then 2 else 1 end); end if;
  return 0;
end $function$;

revoke all on function public.quiz_punti_calc(numeric, integer, integer, boolean, text) from public, anon, authenticated;

notify pgrst, 'reload schema';
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (14, '0014_quiz_scommessa_rischio.sql', '1b6fb27e31d8858f956332e6c2c557b4f78604f3d1d8be224a1895a7b3503197', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0015 (stesso testo di supabase/aggiornamenti/0015_quiz_effetti_precisione_squadre.sql) ----
-- 0015_quiz_effetti_precisione_squadre.sql — v41.35.0
-- Modulo Quiz:
--  1) Modalità Precisione (modalita_precisione boolean): disattiva il bonus velocità in quiz_punti_calc
--     (chi risponde giusto prende sempre 1000 × quota × punti doppi × scommessa).
--  2) Modalità Squadre · Somma punteggi (squadre_calcolo in ('media','somma')): opzione aggiuntiva
--     affiancata alla media (default 'media'), impostabile in quiz_squadre_imposta.
--  3) Avatar app/meeple del socio esposto in lobby, classifica e podio (solo codice validato da rc_avatar_ok,
--     MAI foto profilo private o dati personali).
--  4) Posizione attuale e distanza dal posto sopra esposti anche in risposta_chiusa per il feedback sul telefono.
-- Generico, nessun dato dell'associazione. Idempotente.

-- ======================= COLONNE SU quiz_sessioni =======================
alter table public.quiz_sessioni add column if not exists modalita_precisione boolean not null default false;
alter table public.quiz_sessioni add column if not exists squadre_calcolo text not null default 'media';

do $i$ begin
  if not exists (select 1 from pg_constraint where conname = 'quiz_sessioni_squadre_calcolo_chk' and conrelid = 'public.quiz_sessioni'::regclass) then
    alter table public.quiz_sessioni add constraint quiz_sessioni_squadre_calcolo_chk check (squadre_calcolo in ('media', 'somma'));
  end if;
end $i$;

-- ======================= PUNTEGGIO (con Precisione) =======================
-- Con p_precisione = true la base è sempre 1000 (nessun bonus/malus velocità).
-- Con p_precisione = false resta identico a 0014 (1000 → 500 lungo il tempo guida).
-- Backward compatible con le chiamate a 5 argomenti (es. quiz_async_rispondi).
drop function if exists public.quiz_punti_calc(numeric, integer, integer, boolean, text);
create or replace function public.quiz_punti_calc(
  p_quota numeric, p_ms integer, p_secondi integer, p_doppi boolean, p_scommessa text,
  p_precisione boolean default false
) returns integer
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare base numeric; m numeric := 1;
begin
  if coalesce(p_precisione, false) then
    base := 1000;
  else
    base := round(1000 - 500 * least(1, greatest(0, coalesce(p_ms, 0)) / (greatest(1, coalesce(p_secondi, 20)) * 1000.0)));
  end if;
  if p_scommessa = 'basso' then m := 0.5; elsif p_scommessa = 'alto' then m := 2; end if;
  if coalesce(p_quota, 0) > 0 then
    return round(base * p_quota * case when p_doppi then 2 else 1 end * m);
  end if;
  -- 0014: penalità solo se la domanda ha la scommessa (p_scommessa non nullo) e la risposta è sbagliata del tutto
  if p_scommessa = 'normale' then return -round(1000 * 0.25 * case when p_doppi then 2 else 1 end); end if;
  if p_scommessa = 'alto' then return -round(1000 * 0.75 * case when p_doppi then 2 else 1 end); end if;
  return 0;
end $function$;

-- ======================= CLASSIFICA INDIVIDUALE (con avatar app) =======================
create or replace function public.quiz_classifica_json(p_sessione uuid, p_limite int default 50) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
           'pos', r.pos, 'nome', r.nome, 'member_id', r.member_id, 'punteggio', r.punteggio,
           'risposte_giuste', r.risposte_giuste, 'io', r.user_id = auth.uid(),
           'avatar', r.avatar) order by r.pos, r.nome), '[]'::jsonb)
  from (select p.*,
          case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end as avatar,
          rank() over (order by p.punteggio desc, p.risposte_giuste desc) pos
        from public.quiz_partecipanti p
        left join public.members m on m.id = p.member_id
        where p.sessione_id = p_sessione) r
  where r.pos <= p_limite or r.user_id = auth.uid();
$function$;

-- ======================= CLASSIFICA A SQUADRE (Media o Somma) =======================
create or replace function public.quiz_classifica_squadre_json(p_sessione uuid) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
           'pos', r.pos, 'id', r.id, 'nome', r.nome, 'colore', r.colore,
           'media', r.media, 'totale', r.totale,
           'punteggio', case when r.calcolo = 'somma' then r.totale else r.media end,
           'calcolo', r.calcolo,
           'n_giocatori', r.n,
           'mia', r.id = (select p.squadra_id from public.quiz_partecipanti p where p.sessione_id = p_sessione and p.user_id = auth.uid()))
         order by r.pos, r.nome), '[]'::jsonb)
  from (select t.*,
          rank() over (
            order by case when t.calcolo = 'somma' then t.totale else t.media end desc,
                     case when t.calcolo = 'somma' then t.media else t.totale end desc
          ) pos
        from (
          select e->>'id' id, e->>'nome' nome, e->>'colore' colore, s.squadre_calcolo calcolo,
            count(p.user_id)::int n, coalesce(sum(p.punteggio), 0)::int totale,
            case when count(p.user_id) = 0 then 0 else round(avg(p.punteggio))::int end media
          from public.quiz_sessioni s cross join jsonb_array_elements(s.squadre) e
          left join public.quiz_partecipanti p on p.sessione_id = s.id and p.squadra_id = e->>'id'
          where s.id = p_sessione group by e->>'id', e->>'nome', e->>'colore', s.squadre_calcolo) t) r
$function$;

-- ======================= STATO DEL QUIZ LIVE =======================
create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; ops jsonb; nrisp int; dist jsonb; uid uuid := auth.uid(); dj jsonb; vede boolean;
  mia_pos int; sop_pos int; sop_dist int;
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', coalesce(mio.punteggio, 0), 'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata,
    'modalita_squadre', s.modalita_squadre, 'squadre_calcolo', s.squadre_calcolo, 'modalita_precisione', s.modalita_precisione);
  if s.modalita_squadre then
    r := r || jsonb_build_object('squadre', s.squadre, 'mia_squadra', mio.squadra_id);
  end if;
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((
      select jsonb_agg(
        jsonb_build_object('nome', p.nome, 'member_id', p.member_id,
          'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end)
        || case when s.modalita_squadre then jsonb_build_object('squadra_id', p.squadra_id) else '{}'::jsonb end
        order by p.entrato_il)
      from public.quiz_partecipanti p
      left join public.members m on m.id = p.member_id
      where p.sessione_id = s.id), '[]'::jsonb));
  end if;
  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa','classifica') then
    select * into d from public.quiz_sessione_domande where sessione_id = s.id and quiz_sessione_domande.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      vede := chiusa or p_staff;
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      ops := d.opzioni;
      if d.tipo = 'ordine' and not vede and ordine is not null then
        select jsonb_agg(d.opzioni -> (e #>> '{}')::int order by n.pos) into ops from jsonb_array_elements(ordine) with ordinality n(e, pos);
        select jsonb_agg(g - 1 order by g) into ordine from generate_series(1, jsonb_array_length(d.opzioni)) g;
      end if;
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      dj := jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', coalesce(ops, d.opzioni),
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'scommessa', d.scommessa, 'secondi_guida', d.secondi_guida, 'ordine', coalesce(ordine, '[]'::jsonb),
        'n_risposte', nrisp,
        'mia_risposta', mia.risposta, 'mia_corretta', case when chiusa then mia.corretta end, 'miei_punti', case when chiusa then mia.punti end,
        'mia_scommessa', mia.scommessa,
        'config', case when vede then d.config else public.quiz_config_pubblica(d.tipo, d.config) end)
        || case when vede then jsonb_build_object('corrette', d.corrette) else '{}'::jsonb end;
      if chiusa then
        if d.tipo in ('pin','stima') then
          dist := '[]'::jsonb;
          dj := dj || jsonb_build_object('risposte_giocatori', coalesce((select jsonb_agg(rr.risposta) from public.quiz_risposte rr
              where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'object'), '[]'::jsonb));
        elsif d.tipo = 'ordine' then
          dist := '[]'::jsonb;
        else
          select jsonb_agg(coalesce(c.k, 0) order by g.i) into dist
            from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
            left join (select (x)::int oi, count(*) k from public.quiz_risposte rr, jsonb_array_elements_text(rr.risposta) x
                        where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'array' group by 1) c on c.oi = g.i;
        end if;
        dj := dj || jsonb_build_object('distribuzione', coalesce(dist, '[]'::jsonb));
        if d.tipo = 'ordine' then
          dj := dj || jsonb_build_object('n_esatte', (select count(*) from public.quiz_risposte rr where rr.sessione_id = s.id and rr.domanda_id = d.id and rr.corretta));
        end if;
      end if;
      r := r || jsonb_build_object('domanda', dj);
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if s.modalita_squadre and (s.stato in ('classifica','conclusa') or p_staff) then
    r := r || jsonb_build_object('classifica_squadre', public.quiz_classifica_squadre_json(s.id));
  end if;
  if mio.user_id is not null and s.stato in ('risposta_chiusa','classifica','conclusa') then
    select count(*) + 1 into mia_pos from public.quiz_partecipanti p where p.sessione_id = s.id
      and (p.punteggio > mio.punteggio or (p.punteggio = mio.punteggio and p.risposte_giuste > mio.risposte_giuste));
    r := r || jsonb_build_object('mia_posizione', mia_pos);
    if mia_pos > 1 then
      select r2.pos, greatest(0, r2.punteggio - mio.punteggio) into sop_pos, sop_dist
        from (select p.punteggio, p.risposte_giuste,
                rank() over (order by p.punteggio desc, p.risposte_giuste desc) pos
              from public.quiz_partecipanti p where p.sessione_id = s.id) r2
       where r2.pos < mia_pos
       order by r2.pos desc, r2.punteggio asc
       limit 1;
      if sop_pos is not null then
        r := r || jsonb_build_object('posto_sopra', sop_pos, 'distanza_sopra', sop_dist);
      end if;
    end if;
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
    if s.modalita_squadre then r := r || jsonb_build_object('podio_squadre', public.quiz_classifica_squadre_json(s.id)); end if;
  end if;
  return r;
end $function$;

-- ======================= RIEPILOGO EVENTO =======================
create or replace function public.quiz_evento_info(p_evento uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; st boolean := public.is_staff();
begin
  perform public.require_privacy_ok();
  if not public.quiz_modulo_attivo() then return null; end if;
  select * into s from public.quiz_sessioni where evento_id = p_evento;
  if not found then return null; end if;
  return jsonb_build_object('id', s.id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'modalita_precisione', s.modalita_precisione, 'modalita_squadre', s.modalita_squadre, 'squadre_calcolo', s.squadre_calcolo,
    'codice_stanza', case when st or s.stato <> 'bozza' then s.codice_stanza end,
    'n_domande', (select count(*) from public.quiz_sessione_domande d where d.sessione_id = s.id),
    'n_immagini', case when st then (select count(*) from public.quiz_sessione_domande d where d.sessione_id = s.id and d.immagine is not null) end,
    'partecipo', exists (select 1 from public.quiz_partecipanti p where p.sessione_id = s.id and p.user_id = auth.uid()),
    'staff', st);
end $function$;

-- ======================= IMPOSTA MODALITÀ PRECISIONE (staff) =======================
create or replace function public.quiz_precisione_imposta(p_sessione uuid, p_attiva boolean) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza','lobby') then raise exception 'La modalità Precisione si imposta solo prima di iniziare il quiz' using errcode = '22023'; end if;
  update public.quiz_sessioni set modalita_precisione = coalesce(p_attiva, false), aggiornato_il = now() where id = s.id;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= IMPOSTA SQUADRE + CALCOLO (staff) =======================
drop function if exists public.quiz_squadre_imposta(uuid, boolean, jsonb);
create or replace function public.quiz_squadre_imposta(
  p_sessione uuid, p_attiva boolean, p_squadre jsonb default null, p_calcolo text default null
) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; sq jsonb := '[]'::jsonb; v jsonb; sid text; nm text; col text; ids text[] := '{}';
  calc text;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza','lobby') then raise exception 'Le squadre si impostano solo prima di iniziare il quiz' using errcode = '22023'; end if;
  if p_calcolo is null or btrim(p_calcolo) = '' then
    calc := coalesce(s.squadre_calcolo, 'media');
  else
    calc := lower(btrim(p_calcolo));
    if calc not in ('media', 'somma') then
      raise exception 'Calcolo squadre non valido' using errcode = '22023';
    end if;
  end if;
  if p_squadre is null or jsonb_typeof(p_squadre) = 'null' then
    sq := case when jsonb_array_length(s.squadre) > 0 then s.squadre else public.quiz_squadre_default() end;
  else
    if jsonb_typeof(p_squadre) <> 'array' or jsonb_array_length(p_squadre) < 2 or jsonb_array_length(p_squadre) > 6 then
      raise exception 'Servono da 2 a 6 squadre' using errcode = '22023';
    end if;
    for v in select * from jsonb_array_elements(p_squadre) loop
      if jsonb_typeof(v) <> 'object' then raise exception 'Squadra non valida' using errcode = '22023'; end if;
      sid := lower(btrim(coalesce(v->>'id', '')));
      nm := btrim(regexp_replace(coalesce(v->>'nome', ''), '\s+', ' ', 'g'));
      col := btrim(coalesce(v->>'colore', ''));
      if sid !~ '^[a-z0-9_-]{1,20}$' or sid = any(ids) then raise exception 'Squadra non valida' using errcode = '22023'; end if;
      if nm = '' or char_length(nm) > 24 or not public.txt_ok(nm, 24) or nm ~ '[<>]' then
        raise exception 'Nome della squadra mancante o troppo lungo (massimo 24 caratteri)' using errcode = '22023';
      end if;
      if col !~ '^#[0-9A-Fa-f]{6}$' then raise exception 'Colore della squadra non valido' using errcode = '22023'; end if;
      ids := ids || sid;
      sq := sq || jsonb_build_array(jsonb_build_object('id', sid, 'nome', nm, 'colore', col));
    end loop;
  end if;
  update public.quiz_sessioni set modalita_squadre = coalesce(p_attiva, false),
    squadre = case when coalesce(p_attiva, false) then sq else s.squadre end,
    squadre_calcolo = calc,
    aggiornato_il = now() where id = s.id;
  update public.quiz_partecipanti p set squadra_id = null where p.sessione_id = s.id and p.squadra_id is not null
    and not exists (select 1 from jsonb_array_elements(sq) e where e->>'id' = p.squadra_id);
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= LIVE: risposta (con Precisione) =======================
create or replace function public.quiz_rispondi(p_sessione uuid, p_domanda uuid, p_risposta jsonb, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; risp jsonb; perm jsonb;
  ok boolean; pts int := 0; ms int; quota numeric; sc text; t0 timestamptz := clock_timestamp();
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for share;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if not exists (select 1 from public.quiz_partecipanti where sessione_id = s.id and user_id = auth.uid()) then
    raise exception 'Prima entra nel quiz' using errcode = '42501';
  end if;
  if s.stato <> 'domanda_aperta' then raise exception 'La domanda non è aperta' using errcode = '22023'; end if;
  select * into d from public.quiz_sessione_domande where id = p_domanda and sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found then raise exception 'Questa non è la domanda in corso' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = auth.uid()) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  if d.tipo = 'ordine' and jsonb_typeof(p_risposta) = 'array' and jsonb_array_length(p_risposta) > 0 then
    select jsonb_agg(g.i - 1 order by md5(d.id::text || auth.uid()::text || g.i::text)) into perm
      from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
    p_risposta := public.quiz_ordine_da_mostrato(perm, p_risposta);
  end if;
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposta, false);
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa or d.tipo = 'sondaggio' then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(s.domanda_aperta_il, t0))) * 1000)::int);
  if d.tipo = 'sondaggio' then
    ok := null; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi_guida, d.punti_doppi, sc, s.modalita_precisione);
    -- 0013: «Seleziona tutte le giuste» in parte giusta: punti parziali senza bonus velocità
    if d.tipo = 'multipla_tutti' and not ok then
      pts := coalesce(nullif(public.quiz_multipla_parziale(d.corrette, risp, d.punti_doppi, sc), 0), pts);
    end if;
  end if;
  insert into public.quiz_risposte(sessione_id, domanda_id, user_id, risposta, corretta, punti, ms, risposto_il, scommessa)
  values (s.id, d.id, auth.uid(), risp, ok, pts, ms, t0, sc);
  update public.quiz_partecipanti set punteggio = greatest(0, punteggio + pts), risposte_giuste = risposte_giuste + case when ok then 1 else 0 end
   where sessione_id = s.id and user_id = auth.uid();
  return jsonb_build_object('ok', true);
exception when unique_violation then
  raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
end $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_punti_calc(numeric, integer, integer, boolean, text, boolean) from public, anon, authenticated;
revoke all on function public.quiz_classifica_json(uuid, int) from public, anon, authenticated;
revoke all on function public.quiz_classifica_squadre_json(uuid) from public, anon, authenticated;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;

revoke all on function public.quiz_evento_info(uuid) from public, anon;
revoke all on function public.quiz_precisione_imposta(uuid, boolean) from public, anon;
revoke all on function public.quiz_squadre_imposta(uuid, boolean, jsonb, text) from public, anon;
revoke all on function public.quiz_rispondi(uuid, uuid, jsonb, text) from public, anon;

grant execute on function public.quiz_evento_info(uuid) to authenticated;
grant execute on function public.quiz_precisione_imposta(uuid, boolean) to authenticated;
grant execute on function public.quiz_squadre_imposta(uuid, boolean, jsonb, text) to authenticated;
grant execute on function public.quiz_rispondi(uuid, uuid, jsonb, text) to authenticated;

notify pgrst, 'reload schema';
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (15, '0015_quiz_effetti_precisione_squadre.sql', '2d084163b2ab5e72fd2b269f329845ebbe65b0a3843a98b5eab94d58b3b3b0f5', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0016 (stesso testo di supabase/aggiornamenti/0016_quiz_modalita_forzieri.sql) ----
-- 0016_quiz_modalita_forzieri.sql — v41.36.0
-- Modulo Quiz — Prima modalità di gioco speciale: Forzieri & Carte Imprevisto.
--  1) Colonna modalita_gioco su quiz_sessioni ('classica' | 'forzieri'), impostabile dallo staff
--     in bozza/lobby via quiz_modalita_imposta(p_sessione, p_modalita).
--  2) Colonne punti_bonus, moltiplicatore_prossima, scudo_attivo su quiz_partecipanti.
--     REGOLA TASSATIVA: punti_bonus e moltiplicatore valgono SOLO per la classifica della serata
--     (punteggio_serata = greatest(0, punteggio + punti_bonus)); l'EXP finale in quiz_regia('concludi')
--     usa ESCLUSIVAMENTE quiz_partecipanti.punteggio e risposte_giuste (identico alla modalità Classica).
--  3) Tabella quiz_forzieri (RLS attiva, nessun accesso diretto) e RPC idempotente server-side
--     quiz_forziere_apri(p_sessione, p_scelta) con 5 effetti equilibrati (bonus_250, moltiplicatore,
--     scudo, regalo, scambio). Gli imprevisti non tolgono mai punti a nessuno.
-- Generico, nessun dato dell'associazione. Idempotente.

-- ======================= COLONNE SU quiz_sessioni E quiz_partecipanti =======================
alter table public.quiz_sessioni add column if not exists modalita_gioco text not null default 'classica';

do $i$ begin
  if not exists (select 1 from pg_constraint where conname = 'quiz_sessioni_modalita_gioco_chk' and conrelid = 'public.quiz_sessioni'::regclass) then
    alter table public.quiz_sessioni add constraint quiz_sessioni_modalita_gioco_chk check (modalita_gioco in ('classica', 'forzieri'));
  end if;
end $i$;

alter table public.quiz_partecipanti add column if not exists punti_bonus integer not null default 0;
alter table public.quiz_partecipanti add column if not exists moltiplicatore_prossima numeric(3,2) not null default 1.00;
alter table public.quiz_partecipanti add column if not exists scudo_attivo boolean not null default false;

do $i$ begin
  if not exists (select 1 from pg_constraint where conname = 'quiz_part_molt_chk' and conrelid = 'public.quiz_partecipanti'::regclass) then
    alter table public.quiz_partecipanti add constraint quiz_part_molt_chk check (moltiplicatore_prossima between 1.00 and 3.00);
  end if;
end $i$;

-- ======================= TABELLA quiz_forzieri =======================
create table if not exists public.quiz_forzieri (
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  domanda_idx integer not null,
  partecipante_id uuid not null,
  scelta integer not null,
  effetto text not null,
  punti_delta integer not null default 0,
  bersaglio_id uuid,
  bersaglio_nome text,
  bloccato_da_scudo boolean not null default false,
  dettaglio text not null default '',
  creato_il timestamptz not null default now(),
  constraint quiz_forzieri_uq unique (sessione_id, domanda_idx, partecipante_id),
  constraint quiz_forzieri_part_fk foreign key (sessione_id, partecipante_id) references public.quiz_partecipanti(sessione_id, user_id) on delete cascade,
  constraint quiz_forzieri_scelta_chk check (scelta between 1 and 3),
  constraint quiz_forzieri_effetto_chk check (effetto in ('bonus_250', 'moltiplicatore', 'scudo', 'regalo', 'scambio'))
);
create index if not exists quiz_forzieri_ses_dom_idx on public.quiz_forzieri (sessione_id, domanda_idx, creato_il desc);

alter table public.quiz_forzieri enable row level security;
revoke all on table public.quiz_forzieri from public, anon, authenticated;

-- ======================= CLASSIFICA INDIVIDUALE (punteggio serata = base + bonus) =======================
create or replace function public.quiz_classifica_json(p_sessione uuid, p_limite int default 50) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
           'pos', r.pos, 'nome', r.nome, 'member_id', r.member_id, 'punteggio', r.punteggio_serata,
           'punti_base', r.punteggio, 'punti_bonus', r.punti_bonus,
           'scudo_attivo', r.scudo_attivo, 'moltiplicatore_prossima', r.moltiplicatore_prossima,
           'risposte_giuste', r.risposte_giuste, 'io', r.user_id = auth.uid(),
           'avatar', r.avatar) order by r.pos, r.nome), '[]'::jsonb)
  from (select p.*,
          greatest(0, p.punteggio + p.punti_bonus) as punteggio_serata,
          case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end as avatar,
          rank() over (order by greatest(0, p.punteggio + p.punti_bonus) desc, p.risposte_giuste desc) pos
        from public.quiz_partecipanti p
        left join public.members m on m.id = p.member_id
        where p.sessione_id = p_sessione) r
  where r.pos <= p_limite or r.user_id = auth.uid();
$function$;

-- ======================= CLASSIFICA A SQUADRE (punteggio serata = base + bonus) =======================
create or replace function public.quiz_classifica_squadre_json(p_sessione uuid) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
           'pos', r.pos, 'id', r.id, 'nome', r.nome, 'colore', r.colore,
           'media', r.media, 'totale', r.totale,
           'punteggio', case when r.calcolo = 'somma' then r.totale else r.media end,
           'calcolo', r.calcolo,
           'n_giocatori', r.n,
           'mia', r.id = (select p.squadra_id from public.quiz_partecipanti p where p.sessione_id = p_sessione and p.user_id = auth.uid()))
         order by r.pos, r.nome), '[]'::jsonb)
  from (select t.*,
          rank() over (
            order by case when t.calcolo = 'somma' then t.totale else t.media end desc,
                     case when t.calcolo = 'somma' then t.media else t.totale end desc
          ) pos
        from (
          select e->>'id' id, e->>'nome' nome, e->>'colore' colore, s.squadre_calcolo calcolo,
            count(p.user_id)::int n,
            coalesce(sum(greatest(0, p.punteggio + p.punti_bonus)), 0)::int totale,
            case when count(p.user_id) = 0 then 0 else round(avg(greatest(0, p.punteggio + p.punti_bonus)))::int end media
          from public.quiz_sessioni s cross join jsonb_array_elements(s.squadre) e
          left join public.quiz_partecipanti p on p.sessione_id = s.id and p.squadra_id = e->>'id'
          where s.id = p_sessione group by e->>'id', e->>'nome', e->>'colore', s.squadre_calcolo) t) r
$function$;

-- ======================= STATO DEL QUIZ LIVE (con Forzieri & Imprevisti) =======================
create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; ops jsonb; nrisp int; dist jsonb; uid uuid := auth.uid(); dj jsonb; vede boolean;
  mia_pos int; sop_pos int; sop_dist int; mio_serata int;
  mf public.quiz_forzieri; mf_json jsonb; fa_json jsonb; n_aventi int;
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  mio_serata := case when mio.user_id is not null then greatest(0, mio.punteggio + mio.punti_bonus) else 0 end;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'modalita_gioco', s.modalita_gioco,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', mio_serata,
    'miei_punti_base', coalesce(mio.punteggio, 0), 'miei_punti_bonus', coalesce(mio.punti_bonus, 0),
    'moltiplicatore_prossima', coalesce(mio.moltiplicatore_prossima, 1.00),
    'scudo_attivo', coalesce(mio.scudo_attivo, false),
    'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata,
    'modalita_squadre', s.modalita_squadre, 'squadre_calcolo', s.squadre_calcolo, 'modalita_precisione', s.modalita_precisione);
  if s.modalita_squadre then
    r := r || jsonb_build_object('squadre', s.squadre, 'mia_squadra', mio.squadra_id);
  end if;
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((
      select jsonb_agg(
        jsonb_build_object('nome', p.nome, 'member_id', p.member_id,
          'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end)
        || case when s.modalita_squadre then jsonb_build_object('squadra_id', p.squadra_id) else '{}'::jsonb end
        order by p.entrato_il)
      from public.quiz_partecipanti p
      left join public.members m on m.id = p.member_id
      where p.sessione_id = s.id), '[]'::jsonb));
  end if;
  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa') then
    select * into d from public.quiz_sessione_domande sd where sd.sessione_id = s.id and sd.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      vede := chiusa or p_staff;
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      ops := d.opzioni;
      if d.tipo = 'ordine' and not vede and ordine is not null then
        select jsonb_agg(d.opzioni -> (e #>> '{}')::int order by n.pos) into ops from jsonb_array_elements(ordine) with ordinality n(e, pos);
        select jsonb_agg(g - 1 order by g) into ordine from generate_series(1, jsonb_array_length(d.opzioni)) g;
      end if;
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      dj := jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', coalesce(ops, d.opzioni),
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'scommessa', d.scommessa, 'secondi_guida', d.secondi_guida, 'ordine', coalesce(ordine, '[]'::jsonb),
        'n_risposte', nrisp,
        'mia_risposta', mia.risposta, 'mia_corretta', case when chiusa then mia.corretta end, 'miei_punti', case when chiusa then mia.punti end,
        'mia_scommessa', mia.scommessa,
        'config', case when vede then d.config else public.quiz_config_pubblica(d.tipo, d.config) end)
        || case when vede then jsonb_build_object('corrette', d.corrette) else '{}'::jsonb end;
      if chiusa then
        if d.tipo in ('pin','stima') then
          dist := '[]'::jsonb;
          dj := dj || jsonb_build_object('risposte_giocatori', coalesce((select jsonb_agg(rr.risposta) from public.quiz_risposte rr
              where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'object'), '[]'::jsonb));
        elsif d.tipo = 'ordine' then
          dist := '[]'::jsonb;
        else
          select jsonb_agg(coalesce(c.k, 0) order by g.i) into dist
            from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
            left join (select (x)::int oi, count(*) k from public.quiz_risposte rr, jsonb_array_elements_text(rr.risposta) x
                        where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'array' group by 1) c on c.oi = g.i;
        end if;
        dj := dj || jsonb_build_object('distribuzione', coalesce(dist, '[]'::jsonb));
        if d.tipo = 'ordine' then
          dj := dj || jsonb_build_object('n_esatte', (select count(*) from public.quiz_risposte rr where rr.sessione_id = s.id and rr.domanda_id = d.id and rr.corretta));
        end if;
        -- Dati Forzieri & Carte Imprevisto sulla domanda chiusa
        if s.modalita_gioco = 'forzieri' and d.tipo <> 'sondaggio' then
          select * into mf from public.quiz_forzieri
           where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and partecipante_id = uid;
          if found then
            mf_json := jsonb_build_object(
              'scelta', mf.scelta, 'effetto', mf.effetto, 'punti_delta', mf.punti_delta,
              'bersaglio_nome', mf.bersaglio_nome, 'bloccato_da_scudo', mf.bloccato_da_scudo,
              'dettaglio', mf.dettaglio);
          else
            mf_json := null;
          end if;
          select count(*)::int into n_aventi from public.quiz_risposte rr
           where rr.sessione_id = s.id and rr.domanda_id = d.id and (coalesce(rr.corretta, false) or coalesce(rr.punti, 0) > 0);
          select coalesce(jsonb_agg(jsonb_build_object(
                   'nome', p.nome,
                   'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end,
                   'effetto', f.effetto, 'punti_delta', f.punti_delta,
                   'bersaglio_nome', f.bersaglio_nome, 'bloccato_da_scudo', f.bloccato_da_scudo,
                   'dettaglio', f.dettaglio, 'io', f.partecipante_id = uid
                 ) order by f.creato_il desc), '[]'::jsonb) into fa_json
            from public.quiz_forzieri f
            join public.quiz_partecipanti p on p.sessione_id = f.sessione_id and p.user_id = f.partecipante_id
            left join public.members m on m.id = p.member_id
           where f.sessione_id = s.id and f.domanda_idx = s.domanda_corrente_idx;
          r := r || jsonb_build_object(
            'mio_forziere', mf_json,
            'puo_aprire_forziere', (mio.user_id is not null and mia.user_id is not null
              and (coalesce(mia.corretta, false) or coalesce(mia.punti, 0) > 0) and mf_json is null),
            'forzieri_aperti', fa_json,
            'n_aventi_diritto_forziere', coalesce(n_aventi, 0));
        end if;
      end if;
      r := r || jsonb_build_object('domanda', dj);
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if s.modalita_squadre and (s.stato in ('classifica','conclusa') or p_staff) then
    r := r || jsonb_build_object('classifica_squadre', public.quiz_classifica_squadre_json(s.id));
  end if;
  if mio.user_id is not null and s.stato in ('risposta_chiusa','classifica','conclusa') then
    select count(*) + 1 into mia_pos from public.quiz_partecipanti p where p.sessione_id = s.id
      and (greatest(0, p.punteggio + p.punti_bonus) > mio_serata
           or (greatest(0, p.punteggio + p.punti_bonus) = mio_serata and p.risposte_giuste > mio.risposte_giuste));
    r := r || jsonb_build_object('mia_posizione', mia_pos);
    if mia_pos > 1 then
      select r2.pos, greatest(0, r2.ps - mio_serata) into sop_pos, sop_dist
        from (select greatest(0, p.punteggio + p.punti_bonus) as ps, p.risposte_giuste,
                rank() over (order by greatest(0, p.punteggio + p.punti_bonus) desc, p.risposte_giuste desc) pos
              from public.quiz_partecipanti p where p.sessione_id = s.id) r2
       where r2.pos < mia_pos
       order by r2.pos desc, r2.ps asc
       limit 1;
      if found then
        r := r || jsonb_build_object('posto_sopra', sop_pos, 'distanza_sopra', sop_dist);
      end if;
    end if;
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
    if s.modalita_squadre then
      r := r || jsonb_build_object('podio_squadre', public.quiz_classifica_squadre_json(s.id));
    end if;
  end if;
  return r;
end $function$;

-- ======================= INFO EVENTO (espone modalita_gioco) =======================
create or replace function public.quiz_evento_info(p_evento uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; n int;
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where evento_id = p_evento;
  if not found then return null; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  return jsonb_build_object('id', s.id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'modalita_gioco', s.modalita_gioco,
    'codice_stanza', case when public.is_staff() or s.stato <> 'bozza' then s.codice_stanza end,
    'n_domande', n, 'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id),
    'modalita_squadre', s.modalita_squadre, 'squadre_calcolo', s.squadre_calcolo,
    'modalita_precisione', s.modalita_precisione, 'exp_assegnata', s.exp_assegnata);
end $function$;

-- ======================= IMPOSTAZIONE MODALITÀ DI GIOCO (solo staff) =======================
create or replace function public.quiz_modalita_imposta(p_sessione uuid, p_modalita text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; m text;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  m := lower(btrim(coalesce(p_modalita, '')));
  if m not in ('classica', 'forzieri') then
    raise exception 'Modalità di gioco non valida' using errcode = '22023';
  end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza', 'lobby') then
    raise exception 'La modalità di gioco si cambia prima dell''inizio' using errcode = '22023';
  end if;
  update public.quiz_sessioni set modalita_gioco = m, aggiornato_il = now() where id = s.id;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= RISPONDI (applica moltiplicatore_prossima SOLO a punti_bonus) =======================
create or replace function public.quiz_rispondi(p_sessione uuid, p_domanda uuid, p_risposta jsonb, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; p public.quiz_partecipanti;
  t0 timestamptz := clock_timestamp(); ms int; ok boolean; pts int := 0; extra int := 0;
  risp jsonb; quota numeric; sc text; perm jsonb;
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato <> 'domanda_aperta' then raise exception 'La domanda non è aperta' using errcode = '22023'; end if;
  select * into p from public.quiz_partecipanti where sessione_id = s.id and user_id = auth.uid() for update;
  if not found then raise exception 'Non partecipi a questo quiz' using errcode = '42501'; end if;
  select * into d from public.quiz_sessione_domande where id = p_domanda and sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found then raise exception 'Non è la domanda attuale' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = auth.uid()) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  if d.tipo = 'ordine' and jsonb_typeof(p_risposta) = 'array' and jsonb_array_length(p_risposta) > 0 then
    select jsonb_agg(g.i - 1 order by md5(d.id::text || auth.uid()::text || g.i::text)) into perm
      from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
    p_risposta := public.quiz_ordine_da_mostrato(perm, p_risposta);
  end if;
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposta, false);
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa or d.tipo = 'sondaggio' then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(s.domanda_aperta_il, t0))) * 1000)::int);
  if d.tipo = 'sondaggio' then
    ok := null; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi_guida, d.punti_doppi, sc, s.modalita_precisione);
    -- 0013: «Seleziona tutte le giuste» in parte giusta: punti parziali senza bonus velocità
    if d.tipo = 'multipla_tutti' and not ok then
      pts := coalesce(nullif(public.quiz_multipla_parziale(d.corrette, risp, d.punti_doppi, sc), 0), pts);
    end if;
  end if;
  insert into public.quiz_risposte(sessione_id, domanda_id, user_id, risposta, corretta, punti, ms, risposto_il, scommessa)
  values (s.id, d.id, auth.uid(), risp, ok, pts, ms, t0, sc);
  -- Moltiplicatore da forziere: si applica SOLO alla parte bonus serata, mai ai punti base (e quindi mai all'EXP)
  if s.modalita_gioco = 'forzieri' and d.tipo <> 'sondaggio' and pts > 0 and p.moltiplicatore_prossima > 1.00 then
    extra := round(pts * (p.moltiplicatore_prossima - 1.00))::int;
    update public.quiz_partecipanti
       set punteggio = greatest(0, punteggio + pts),
           punti_bonus = punti_bonus + extra,
           moltiplicatore_prossima = 1.00,
           risposte_giuste = risposte_giuste + case when ok then 1 else 0 end
     where sessione_id = s.id and user_id = auth.uid();
  else
    update public.quiz_partecipanti
       set punteggio = greatest(0, punteggio + pts),
           risposte_giuste = risposte_giuste + case when ok then 1 else 0 end
     where sessione_id = s.id and user_id = auth.uid();
  end if;
  return jsonb_build_object('ok', true, 'bonus_moltiplicatore', extra);
exception when unique_violation then
  raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
end $function$;

-- ======================= APRI FORZIERE (100% server-side, idempotente) =======================
create or replace function public.quiz_forziere_apri(p_sessione uuid, p_scelta int) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; mio public.quiz_partecipanti;
  r_mio public.quiz_risposte; f public.quiz_forzieri; altro public.quiz_partecipanti;
  uid uuid := auth.uid(); roll int; eff text; pdelta int := 0;
  bid uuid := null; bnome text := null; bloccato boolean := false; det text := '';
  altro_pts int := 0; mio_pts int := 0; diff int := 0;
begin
  perform public.require_privacy_ok();
  if p_scelta is null or p_scelta not between 1 and 3 then
    raise exception 'Scegli un forziere tra 1 e 3' using errcode = '22023';
  end if;
  -- Serializza le aperture sulla sessione per evitare deadlock su regali/scambi concorrenti
  perform pg_advisory_xact_lock(hashtext(p_sessione::text));
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.modalita_gioco <> 'forzieri' then
    raise exception 'I forzieri non sono attivi in questo quiz' using errcode = '22023';
  end if;
  if s.stato <> 'risposta_chiusa' then
    raise exception 'I forzieri si aprono solo quando la risposta è mostrata' using errcode = '22023';
  end if;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  if not found then raise exception 'Non partecipi a questo quiz' using errcode = '42501'; end if;

  -- Idempotenza: se già aperto per questa domanda, restituisce lo stesso esito senza rigenerare
  select * into f from public.quiz_forzieri
   where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and partecipante_id = uid;
  if found then
    return jsonb_build_object(
      'idempotente', true, 'scelta', f.scelta, 'effetto', f.effetto, 'punti_delta', f.punti_delta,
      'bersaglio_nome', f.bersaglio_nome, 'bloccato_da_scudo', f.bloccato_da_scudo, 'dettaglio', f.dettaglio,
      'mio_punteggio', greatest(0, mio.punteggio + mio.punti_bonus),
      'miei_punti_bonus', mio.punti_bonus,
      'moltiplicatore_prossima', mio.moltiplicatore_prossima,
      'scudo_attivo', mio.scudo_attivo);
  end if;

  select * into d from public.quiz_sessione_domande where sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found or d.tipo = 'sondaggio' then
    raise exception 'Nessun forziere disponibile per questa domanda' using errcode = '22023';
  end if;
  select * into r_mio from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
  if not found or not (coalesce(r_mio.corretta, false) or coalesce(r_mio.punti, 0) > 0) then
    raise exception 'Puoi aprire un forziere solo se hai risposto bene' using errcode = '22023';
  end if;

  -- Estrazione casuale server-side tra i 5 effetti equilibrati
  roll := floor(random() * 5)::int;
  if roll = 0 then
    eff := 'bonus_250'; pdelta := 250;
    update public.quiz_partecipanti set punti_bonus = punti_bonus + 250 where sessione_id = s.id and user_id = uid;
    det := '+250 pt aggiunti alla classifica della serata';
  elsif roll = 1 then
    eff := 'moltiplicatore';
    if mio.moltiplicatore_prossima > 1.00 then
      pdelta := 150;
      update public.quiz_partecipanti set punti_bonus = punti_bonus + 150 where sessione_id = s.id and user_id = uid;
      det := 'Hai già ×1,5 attivo: +150 pt extra per la serata';
    else
      pdelta := 0;
      update public.quiz_partecipanti set moltiplicatore_prossima = 1.50 where sessione_id = s.id and user_id = uid;
      det := '×1,5 sulla prossima risposta giusta (solo classifica serata)';
    end if;
  elsif roll = 2 then
    eff := 'scudo';
    if mio.scudo_attivo then
      pdelta := 150;
      update public.quiz_partecipanti set punti_bonus = punti_bonus + 150 where sessione_id = s.id and user_id = uid;
      det := 'Hai già uno Scudo attivo: +150 pt extra per la serata';
    else
      pdelta := 0;
      update public.quiz_partecipanti set scudo_attivo = true where sessione_id = s.id and user_id = uid;
      det := 'Scudo attivo: ti protegge dal prossimo imprevisto';
    end if;
  elsif roll = 3 then
    eff := 'regalo'; pdelta := 100;
    select * into altro from public.quiz_partecipanti where sessione_id = s.id and user_id <> uid order by random() limit 1;
    if found then
      bid := altro.user_id; bnome := altro.nome;
      update public.quiz_partecipanti set punti_bonus = punti_bonus + 100 where sessione_id = s.id and user_id = altro.user_id;
      det := 'Carta Imprevisto: hai regalato +100 pt a ' || altro.nome;
    else
      update public.quiz_partecipanti set punti_bonus = punti_bonus + 100 where sessione_id = s.id and user_id = uid;
      det := 'Carta Imprevisto: +100 pt bonus per la serata';
    end if;
  else
    eff := 'scambio';
    select * into altro from public.quiz_partecipanti where sessione_id = s.id and user_id <> uid order by random() limit 1;
    mio_pts := coalesce(r_mio.punti, 0);
    if found then
      select coalesce(rr.punti, 0) into altro_pts
        from public.quiz_risposte rr where rr.sessione_id = s.id and rr.domanda_id = d.id and rr.user_id = altro.user_id;
      altro_pts := coalesce(altro_pts, 0);
      if altro_pts > mio_pts then
        diff := altro_pts - mio_pts;
        bid := altro.user_id; bnome := altro.nome;
        if altro.scudo_attivo then
          bloccato := true; pdelta := 0;
          update public.quiz_partecipanti set scudo_attivo = false where sessione_id = s.id and user_id = altro.user_id;
          det := 'Lo Scudo di ' || altro.nome || ' ha bloccato lo scambio!';
        else
          pdelta := diff;
          update public.quiz_partecipanti set punti_bonus = punti_bonus + diff where sessione_id = s.id and user_id = uid;
          det := 'Scambio del round con ' || altro.nome || ': +' || diff || ' pt per la serata';
        end if;
      else
        pdelta := 100;
        update public.quiz_partecipanti set punti_bonus = punti_bonus + 100 where sessione_id = s.id and user_id = uid;
        det := 'Scambio del round: eri già al top, +100 pt extra';
      end if;
    else
      pdelta := 100;
      update public.quiz_partecipanti set punti_bonus = punti_bonus + 100 where sessione_id = s.id and user_id = uid;
      det := 'Scambio del round: +100 pt bonus per la serata';
    end if;
  end if;

  insert into public.quiz_forzieri(sessione_id, domanda_idx, partecipante_id, scelta, effetto, punti_delta, bersaglio_id, bersaglio_nome, bloccato_da_scudo, dettaglio)
  values (s.id, s.domanda_corrente_idx, uid, p_scelta, eff, pdelta, bid, bnome, bloccato, det);

  -- Segnala al Proiettore in tempo reale l'apertura del forziere
  update public.quiz_segnali set versione = versione + 1, aggiornato_il = clock_timestamp() where sessione_id = s.id;

  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  return jsonb_build_object(
    'idempotente', false, 'scelta', p_scelta, 'effetto', eff, 'punti_delta', pdelta,
    'bersaglio_nome', bnome, 'bloccato_da_scudo', bloccato, 'dettaglio', det,
    'mio_punteggio', greatest(0, mio.punteggio + mio.punti_bonus),
    'miei_punti_bonus', mio.punti_bonus,
    'moltiplicatore_prossima', mio.moltiplicatore_prossima,
    'scudo_attivo', mio.scudo_attivo);
end $function$;

-- ======================= REGIA (azzera forzieri su rigioca; EXP invariata sui soli punti base) =======================
create or replace function public.quiz_regia(p_sessione uuid, p_azione text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; n int;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  if p_azione = 'lobby' then
    if s.stato not in ('bozza','conclusa') then raise exception 'La lobby si apre solo da un quiz in preparazione o concluso' using errcode = '22023'; end if;
    if n = 0 then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
    if s.stato = 'conclusa' then
      -- rigioca: azzera risposte, forzieri e punteggi; l'esperienza già data non si dà due volte
      delete from public.quiz_forzieri where sessione_id = s.id;
      delete from public.quiz_risposte where sessione_id = s.id;
      update public.quiz_partecipanti
         set punteggio = 0, punti_bonus = 0, moltiplicatore_prossima = 1.00, scudo_attivo = false, risposte_giuste = 0
       where sessione_id = s.id;
    end if;
    update public.quiz_sessioni set stato = 'lobby', domanda_corrente_idx = -1, domanda_aperta_il = null, aggiornato_il = now() where id = s.id;
  elsif p_azione = 'apri' then
    if s.stato <> 'lobby' then raise exception 'Si può aprire la prima domanda solo dalla lobby' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = 0, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
  elsif p_azione = 'chiudi' then
    if s.stato <> 'domanda_aperta' then raise exception 'Nessuna domanda aperta' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'risposta_chiusa', aggiornato_il = now() where id = s.id;
  elsif p_azione = 'classifica' then
    if s.stato <> 'risposta_chiusa' then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'classifica', aggiornato_il = now() where id = s.id;
  elsif p_azione = 'prossima' then
    if s.stato not in ('risposta_chiusa','classifica') then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    if s.domanda_corrente_idx + 1 >= n then raise exception 'Era l''ultima domanda: termina il quiz' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = domanda_corrente_idx + 1, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
  elsif p_azione = 'concludi' then
    if s.stato in ('bozza','conclusa') then raise exception 'Il quiz non è in corso' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'conclusa', aggiornato_il = now() where id = s.id;
    if not s.exp_assegnata then
      -- esperienza: 10 a chi partecipa + 5 per ogni risposta giusta (max 40) + bonus podio 15/10/5
      -- Calcolata ESCLUSIVAMENTE sui punti base delle risposte giuste (p.punteggio), MAI sui punti_bonus dei forzieri.
      insert into public.quiz_xp_grant(sessione_id, member_id, xp)
      select s.id, r.member_id, least(50, 10 + least(30, 5 * r.risposte_giuste) + case r.pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end)
        from (select p.member_id, p.risposte_giuste, rank() over (order by p.punteggio desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r
      on conflict do nothing;
      update public.quiz_sessioni set exp_assegnata = true where id = s.id;
    end if;
  else
    raise exception 'Azione non valida' using errcode = '22023';
  end if;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_classifica_json(uuid, int) from public, anon, authenticated;
revoke all on function public.quiz_classifica_squadre_json(uuid) from public, anon, authenticated;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;

revoke all on function public.quiz_evento_info(uuid) from public, anon;
revoke all on function public.quiz_modalita_imposta(uuid, text) from public, anon;
revoke all on function public.quiz_rispondi(uuid, uuid, jsonb, text) from public, anon;
revoke all on function public.quiz_forziere_apri(uuid, int) from public, anon;
revoke all on function public.quiz_regia(uuid, text) from public, anon;

grant execute on function public.quiz_evento_info(uuid) to authenticated;
grant execute on function public.quiz_modalita_imposta(uuid, text) to authenticated;
grant execute on function public.quiz_rispondi(uuid, uuid, jsonb, text) to authenticated;
grant execute on function public.quiz_forziere_apri(uuid, int) to authenticated;
grant execute on function public.quiz_regia(uuid, text) to authenticated;

notify pgrst, 'reload schema';
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (16, '0016_quiz_modalita_forzieri.sql', 'c31461cd6a6a33d1e5d607b2c894e806201eec563e0d476261d3484f71578d89', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0017 (stesso testo di supabase/aggiornamenti/0017_quiz_modalita_torre.sql) ----
-- 0017_quiz_modalita_torre.sql — v41.37.0
-- Modulo Quiz — Seconda modalità di gioco speciale: Torre di Scatole.
--  1) Estende quiz_sessioni.modalita_gioco con 'torre' + colonna torre_elaborata_idx.
--  2) Colonne scatole, torre_serie, torre_x2, torre_ultimo_delta, torre_ultimo_evento su quiz_partecipanti
--     (riusa scudo_attivo da 0016).
--  3) Tabelle quiz_torre_squadre e quiz_torre_carte (RLS attiva, nessun accesso diretto).
--  4) Meccanica 100% server-side in quiz_regia('chiudi'):
--     - Individuale: risposta giusta +1 scatola (+2 se torre_x2 attivo); errore o nessuna risposta -1 scatola
--       (mai sotto 0, bloccato dallo Scudo che si consuma). Ogni 2 giuste di fila si sblocca una Carta Bonus
--       (e la serie riparte da 0).
--     - A squadre: +1 scatola alla torre di squadra per ogni risposta giusta di un componente (x2 se carta attiva);
--       la squadra perde 1 scatola solo se almeno metà dei componenti sbaglia o non risponde (bloccato da Scudo);
--       Carta Bonus dopo 2 domande di fila con almeno metà squadra giusta, scelta a turno tra i componenti.
--  5) RPC idempotente quiz_torre_carta_scegli(p_sessione, p_carta): 1 di 3 carte scoperte (x2, scudo, ruba)
--     o scelta casuale server-side se p_carta è null/'auto' (timeout ~8s). Ruba 1 scatola al 1° (o al 2° se chi
--     la usa è già 1°; bloccata dallo Scudo del bersaglio).
--  6) Classifica serata in modalità 'torre' ordinata per scatole (a parità punteggio quiz).
--     EXP in concludi INVARIATA: calcolata ESCLUSIVAMENTE sui punti base delle risposte giuste.
-- Generico, nessun dato dell'associazione. Idempotente.

-- ======================= COLONNE SU quiz_sessioni E quiz_partecipanti =======================
do $i$ begin
  if exists (select 1 from pg_constraint where conname = 'quiz_sessioni_modalita_gioco_chk' and conrelid = 'public.quiz_sessioni'::regclass) then
    alter table public.quiz_sessioni drop constraint quiz_sessioni_modalita_gioco_chk;
  end if;
  alter table public.quiz_sessioni add constraint quiz_sessioni_modalita_gioco_chk
    check (modalita_gioco in ('classica', 'forzieri', 'torre'));
end $i$;

alter table public.quiz_sessioni add column if not exists torre_elaborata_idx integer not null default -1;

alter table public.quiz_partecipanti add column if not exists scatole integer not null default 0;
alter table public.quiz_partecipanti add column if not exists torre_serie integer not null default 0;
alter table public.quiz_partecipanti add column if not exists torre_x2 boolean not null default false;
alter table public.quiz_partecipanti add column if not exists torre_ultimo_delta integer not null default 0;
alter table public.quiz_partecipanti add column if not exists torre_ultimo_evento text not null default '';

do $i$ begin
  if not exists (select 1 from pg_constraint where conname = 'quiz_part_scatole_chk' and conrelid = 'public.quiz_partecipanti'::regclass) then
    alter table public.quiz_partecipanti add constraint quiz_part_scatole_chk check (scatole >= 0 and torre_serie >= 0);
  end if;
end $i$;

-- ======================= TABELLE quiz_torre_squadre E quiz_torre_carte =======================
create table if not exists public.quiz_torre_squadre (
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  squadra_id text not null,
  scatole integer not null default 0,
  serie integer not null default 0,
  scudo_attivo boolean not null default false,
  x2_attivo boolean not null default false,
  turno_idx integer not null default 0,
  ultimo_delta integer not null default 0,
  ultimo_evento text not null default '',
  primary key (sessione_id, squadra_id),
  constraint quiz_torre_sq_chk check (scatole >= 0 and serie >= 0 and turno_idx >= 0)
);

alter table public.quiz_torre_squadre enable row level security;
revoke all on table public.quiz_torre_squadre from public, anon, authenticated;

create table if not exists public.quiz_torre_carte (
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  domanda_idx integer not null,
  soggetto_tipo text not null,
  soggetto_id text not null,
  sceglitore_id uuid not null,
  carta text,
  bersaglio_nome text,
  bloccato_da_scudo boolean not null default false,
  dettaglio text not null default '',
  auto_scelta boolean not null default false,
  creato_il timestamptz not null default now(),
  scelta_il timestamptz,
  primary key (sessione_id, domanda_idx, soggetto_tipo, soggetto_id),
  constraint quiz_torre_carte_tipo_chk check (soggetto_tipo in ('giocatore', 'squadra')),
  constraint quiz_torre_carte_carta_chk check (carta is null or carta in ('x2', 'scudo', 'ruba'))
);
create index if not exists quiz_torre_carte_ses_dom_idx on public.quiz_torre_carte (sessione_id, domanda_idx, scelta_il desc);

alter table public.quiz_torre_carte enable row level security;
revoke all on table public.quiz_torre_carte from public, anon, authenticated;

-- ======================= HELPER INTERNO: APPLICA CARTA BONUS TORRE =======================
create or replace function public.quiz_torre_applica_carta(
  p_sessione uuid, p_domanda_idx int, p_soggetto_tipo text, p_soggetto_id text, p_carta text, p_auto boolean
) returns public.quiz_torre_carte
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  c public.quiz_torre_carte;
  p_uid uuid;
  mio public.quiz_partecipanti;
  bers_p public.quiz_partecipanti;
  sq_mio public.quiz_torre_squadre;
  bers_sq record;
  bnome text := null;
  blocc boolean := false;
  det text := '';
begin
  perform public.require_privacy_ok();
  select * into c from public.quiz_torre_carte
   where sessione_id = p_sessione and domanda_idx = p_domanda_idx
     and soggetto_tipo = p_soggetto_tipo and soggetto_id = p_soggetto_id
   for update;
  if not found then
    raise exception 'Carta bonus non trovata' using errcode = '22023';
  end if;
  if c.carta is not null then
    return c;
  end if;

  if p_soggetto_tipo = 'giocatore' then
    p_uid := p_soggetto_id::uuid;
    select * into mio from public.quiz_partecipanti where sessione_id = p_sessione and user_id = p_uid for update;
    if p_carta = 'x2' then
      update public.quiz_partecipanti set torre_x2 = true where sessione_id = p_sessione and user_id = p_uid;
      det := 'Scatola Gigante ×2: la prossima risposta giusta vale 2 scatole';
    elsif p_carta = 'scudo' then
      if mio.scudo_attivo then
        det := 'Avevi già lo Scudo anti-crollo attivo (non cumulabile)';
      else
        update public.quiz_partecipanti set scudo_attivo = true where sessione_id = p_sessione and user_id = p_uid;
        det := 'Scudo anti-crollo attivo: blocca il prossimo crollo o furto';
      end if;
    else -- ruba
      select p.* into bers_p
        from public.quiz_partecipanti p
       where p.sessione_id = p_sessione and p.user_id <> p_uid and p.scatole > 0
       order by p.scatole desc, greatest(0, p.punteggio + p.punti_bonus) desc, p.risposte_giuste desc, p.nome asc
       limit 1
       for update;
      if found then
        bnome := bers_p.nome;
        if bers_p.scudo_attivo then
          blocc := true;
          update public.quiz_partecipanti set scudo_attivo = false where sessione_id = p_sessione and user_id = bers_p.user_id;
          det := 'Lo Scudo di ' || bers_p.nome || ' ha bloccato il furto!';
        else
          update public.quiz_partecipanti
             set scatole = greatest(0, scatole - 1),
                 torre_ultimo_delta = torre_ultimo_delta - 1,
                 torre_ultimo_evento = 'rubato'
           where sessione_id = p_sessione and user_id = bers_p.user_id;
          update public.quiz_partecipanti
             set scatole = scatole + 1,
                 torre_ultimo_delta = torre_ultimo_delta + 1,
                 torre_ultimo_evento = 'ruba'
           where sessione_id = p_sessione and user_id = p_uid;
          det := 'Hai rubato 1 scatola a ' || bers_p.nome || '!';
        end if;
      else
        update public.quiz_partecipanti
           set scatole = scatole + 1,
               torre_ultimo_delta = torre_ultimo_delta + 1,
               torre_ultimo_evento = '+1'
         where sessione_id = p_sessione and user_id = p_uid;
        det := 'Nessuna torre da derubare: +1 scatola bonus!';
      end if;
    end if;
  else -- squadra
    select * into sq_mio from public.quiz_torre_squadre
     where sessione_id = p_sessione and squadra_id = p_soggetto_id for update;
    if p_carta = 'x2' then
      update public.quiz_torre_squadre set x2_attivo = true where sessione_id = p_sessione and squadra_id = p_soggetto_id;
      det := 'Scatola Gigante ×2 per la squadra sulla prossima domanda!';
    elsif p_carta = 'scudo' then
      if sq_mio.scudo_attivo then
        det := 'La squadra aveva già lo Scudo anti-crollo attivo';
      else
        update public.quiz_torre_squadre set scudo_attivo = true where sessione_id = p_sessione and squadra_id = p_soggetto_id;
        det := 'Scudo anti-crollo attivo per la squadra!';
      end if;
    else -- ruba
      select ts.squadra_id, ts.scudo_attivo, coalesce(e->>'nome', ts.squadra_id) as nome
        into bers_sq
        from public.quiz_torre_squadre ts
        join public.quiz_sessioni s on s.id = ts.sessione_id
        left join lateral jsonb_array_elements(s.squadre) e on e->>'id' = ts.squadra_id
       where ts.sessione_id = p_sessione and ts.squadra_id <> p_soggetto_id and ts.scatole > 0
       order by ts.scatole desc, ts.squadra_id asc
       limit 1;
      if found then
        bnome := bers_sq.nome;
        if bers_sq.scudo_attivo then
          blocc := true;
          update public.quiz_torre_squadre set scudo_attivo = false where sessione_id = p_sessione and squadra_id = bers_sq.squadra_id;
          det := 'Lo Scudo della squadra ' || bers_sq.nome || ' ha bloccato il furto!';
        else
          update public.quiz_torre_squadre
             set scatole = greatest(0, scatole - 1), ultimo_delta = ultimo_delta - 1, ultimo_evento = 'rubato'
           where sessione_id = p_sessione and squadra_id = bers_sq.squadra_id;
          update public.quiz_torre_squadre
             set scatole = scatole + 1, ultimo_delta = ultimo_delta + 1, ultimo_evento = 'ruba'
           where sessione_id = p_sessione and squadra_id = p_soggetto_id;
          det := 'Rubata 1 scatola alla squadra ' || bers_sq.nome || '!';
        end if;
      else
        update public.quiz_torre_squadre
           set scatole = scatole + 1, ultimo_delta = ultimo_delta + 1, ultimo_evento = '+1'
         where sessione_id = p_sessione and squadra_id = p_soggetto_id;
        det := 'Nessuna torre avversaria da derubare: +1 scatola bonus!';
      end if;
    end if;
  end if;

  update public.quiz_torre_carte
     set carta = p_carta, bersaglio_nome = bnome, bloccato_da_scudo = blocc,
         dettaglio = det, auto_scelta = p_auto, scelta_il = now()
   where sessione_id = p_sessione and domanda_idx = p_domanda_idx
     and soggetto_tipo = p_soggetto_tipo and soggetto_id = p_soggetto_id
   returning * into c;
  return c;
end $function$;

-- ======================= HELPER INTERNO: ELABORA DOMANDA TORRE SU CHIUDI =======================
create or replace function public.quiz_torre_elabora_domanda(p_sessione uuid) returns void
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni;
  d public.quiz_sessione_domande;
  p record;
  sq record;
  r_ok boolean;
  v_add int;
  v_sub int;
  v_new_scat int;
  v_new_ser int;
  v_ev text;
  v_n_membri int;
  v_n_giuste int;
  v_n_sbagl int;
  v_picker uuid;
  ts public.quiz_torre_squadre;
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found or s.modalita_gioco <> 'torre' then return; end if;
  if s.domanda_corrente_idx < 0 or s.torre_elaborata_idx = s.domanda_corrente_idx then return; end if;

  select * into d from public.quiz_sessione_domande
   where sessione_id = s.id and ordine = s.domanda_corrente_idx;
  update public.quiz_sessioni set torre_elaborata_idx = s.domanda_corrente_idx where id = s.id;
  if not found or d.tipo = 'sondaggio' then return; end if;

  if not s.modalita_squadre then
    for p in select * from public.quiz_partecipanti where sessione_id = s.id order by entrato_il, user_id loop
      select coalesce(rr.corretta, false) into r_ok
        from public.quiz_risposte rr
       where rr.sessione_id = s.id and rr.domanda_id = d.id and rr.user_id = p.user_id;
      r_ok := coalesce(r_ok, false);
      if r_ok then
        v_add := case when p.torre_x2 then 2 else 1 end;
        v_new_scat := p.scatole + v_add;
        v_new_ser := p.torre_serie + 1;
        if v_new_ser >= 2 then
          insert into public.quiz_torre_carte(sessione_id, domanda_idx, soggetto_tipo, soggetto_id, sceglitore_id)
          values (s.id, s.domanda_corrente_idx, 'giocatore', p.user_id::text, p.user_id)
          on conflict do nothing;
          v_new_ser := 0;
        end if;
        update public.quiz_partecipanti
           set scatole = v_new_scat,
               torre_serie = v_new_ser,
               torre_x2 = false,
               torre_ultimo_delta = v_add,
               torre_ultimo_evento = case when v_add = 2 then '+2' else '+1' end
         where sessione_id = s.id and user_id = p.user_id;
      else
        if p.scudo_attivo and p.scatole > 0 then
          update public.quiz_partecipanti
             set torre_serie = 0,
                 scudo_attivo = false,
                 torre_ultimo_delta = 0,
                 torre_ultimo_evento = 'scudo'
           where sessione_id = s.id and user_id = p.user_id;
        elsif p.scatole > 0 then
          update public.quiz_partecipanti
             set scatole = greatest(0, scatole - 1),
                 torre_serie = 0,
                 torre_ultimo_delta = -1,
                 torre_ultimo_evento = '-1'
           where sessione_id = s.id and user_id = p.user_id;
        else
          update public.quiz_partecipanti
             set torre_serie = 0,
                 torre_ultimo_delta = 0,
                 torre_ultimo_evento = '0'
           where sessione_id = s.id and user_id = p.user_id;
        end if;
      end if;
    end loop;
  else
    for sq in select e->>'id' as id from jsonb_array_elements(s.squadre) e loop
      insert into public.quiz_torre_squadre(sessione_id, squadra_id)
      values (s.id, sq.id) on conflict do nothing;
      select * into ts from public.quiz_torre_squadre
       where sessione_id = s.id and squadra_id = sq.id for update;

      select count(*)::int,
             count(*) filter (where coalesce(rr.corretta, false))::int
        into v_n_membri, v_n_giuste
        from public.quiz_partecipanti pp
        left join public.quiz_risposte rr on rr.sessione_id = s.id and rr.domanda_id = d.id and rr.user_id = pp.user_id
       where pp.sessione_id = s.id and pp.squadra_id = sq.id;

      if v_n_membri = 0 then
        update public.quiz_torre_squadre set ultimo_delta = 0, ultimo_evento = '0'
         where sessione_id = s.id and squadra_id = sq.id;
        continue;
      end if;

      v_n_sbagl := v_n_membri - v_n_giuste;
      v_add := case when v_n_giuste > 0 and ts.x2_attivo then v_n_giuste * 2 else v_n_giuste end;
      v_sub := 0;
      v_ev := case when v_add > 0 then '+' || v_add::text else '0' end;

      -- La squadra perde 1 scatola solo se almeno metà dei componenti sbaglia o non risponde
      if v_n_sbagl * 2 >= v_n_membri and (ts.scatole + v_add) > 0 then
        if ts.scudo_attivo then
          ts.scudo_attivo := false;
          v_ev := 'scudo';
        else
          v_sub := 1;
          if v_add = 0 then v_ev := '-1'; end if;
        end if;
      end if;

      v_new_scat := greatest(0, ts.scatole + v_add - v_sub);

      -- Carta Bonus dopo 2 domande di fila con almeno metà squadra giusta, scelta a turno
      if v_n_giuste * 2 >= v_n_membri then
        v_new_ser := ts.serie + 1;
        if v_new_ser >= 2 then
          select pp.user_id into v_picker
            from public.quiz_partecipanti pp
           where pp.sessione_id = s.id and pp.squadra_id = sq.id
           order by pp.entrato_il, pp.user_id
           offset (ts.turno_idx % v_n_membri) limit 1;
          if v_picker is not null then
            insert into public.quiz_torre_carte(sessione_id, domanda_idx, soggetto_tipo, soggetto_id, sceglitore_id)
            values (s.id, s.domanda_corrente_idx, 'squadra', sq.id, v_picker)
            on conflict do nothing;
          end if;
          v_new_ser := 0;
          ts.turno_idx := ts.turno_idx + 1;
        end if;
      else
        v_new_ser := 0;
      end if;

      update public.quiz_torre_squadre
         set scatole = v_new_scat,
             serie = v_new_ser,
             scudo_attivo = ts.scudo_attivo,
             x2_attivo = case when v_n_giuste > 0 then false else ts.x2_attivo end,
             turno_idx = ts.turno_idx,
             ultimo_delta = v_new_scat - ts.scatole,
             ultimo_evento = v_ev
       where sessione_id = s.id and squadra_id = sq.id;
    end loop;
  end if;
end $function$;

-- ======================= HELPER INTERNO: RISOLVE CARTE NON SCELTE A FINE ROUND =======================
create or replace function public.quiz_torre_risolvi_pendenti(p_sessione uuid) returns void
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni;
  c record;
  scelta_auto text;
  opz text[] := array['x2', 'scudo', 'ruba'];
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found or s.modalita_gioco <> 'torre' or s.domanda_corrente_idx < 0 then return; end if;
  for c in
    select * from public.quiz_torre_carte
     where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and carta is null
     order by creato_il, soggetto_id
  loop
    scelta_auto := opz[1 + floor(random() * 3)::int];
    perform public.quiz_torre_applica_carta(s.id, c.domanda_idx, c.soggetto_tipo, c.soggetto_id, scelta_auto, true);
  end loop;
end $function$;

-- ======================= RPC: SCEGLI CARTA BONUS TORRE (idempotente) =======================
create or replace function public.quiz_torre_carta_scegli(p_sessione uuid, p_carta text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni;
  c public.quiz_torre_carte;
  uid uuid := auth.uid();
  sc text;
  is_auto boolean := false;
  opz text[] := array['x2', 'scudo', 'ruba'];
begin
  perform public.require_privacy_ok();
  perform pg_advisory_xact_lock(hashtext(p_sessione::text));
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.modalita_gioco <> 'torre' then
    raise exception 'La Torre di Scatole non è attiva in questo quiz' using errcode = '22023';
  end if;
  if s.stato <> 'risposta_chiusa' then
    raise exception 'La Carta Bonus si sceglie quando la risposta è mostrata' using errcode = '22023';
  end if;

  select * into c from public.quiz_torre_carte
   where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and sceglitore_id = uid
   limit 1;
  if not found then
    raise exception 'Nessuna Carta Bonus disponibile per te in questa domanda' using errcode = '22023';
  end if;

  -- Idempotenza: se già scelta, ritorna lo stesso esito senza riapplicare
  if c.carta is not null then
    return jsonb_build_object(
      'idempotente', true, 'carta', c.carta, 'dettaglio', c.dettaglio,
      'bersaglio_nome', c.bersaglio_nome, 'bloccato_da_scudo', c.bloccato_da_scudo,
      'auto_scelta', c.auto_scelta, 'soggetto_tipo', c.soggetto_tipo);
  end if;

  sc := lower(btrim(coalesce(p_carta, '')));
  if sc = '' or sc = 'auto' then
    sc := opz[1 + floor(random() * 3)::int];
    is_auto := true;
  elsif sc not in ('x2', 'scudo', 'ruba') then
    raise exception 'Carta Bonus non valida' using errcode = '22023';
  end if;

  c := public.quiz_torre_applica_carta(s.id, c.domanda_idx, c.soggetto_tipo, c.soggetto_id, sc, is_auto);
  update public.quiz_segnali set versione = versione + 1, aggiornato_il = clock_timestamp() where sessione_id = s.id;

  return jsonb_build_object(
    'idempotente', false, 'carta', c.carta, 'dettaglio', c.dettaglio,
    'bersaglio_nome', c.bersaglio_nome, 'bloccato_da_scudo', c.bloccato_da_scudo,
    'auto_scelta', c.auto_scelta, 'soggetto_tipo', c.soggetto_tipo);
end $function$;

-- ======================= CLASSIFICA INDIVIDUALE (supporta Torre di Scatole) =======================
create or replace function public.quiz_classifica_json(p_sessione uuid, p_limite int default 50) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
           'pos', r.pos, 'nome', r.nome, 'member_id', r.member_id, 'punteggio', r.punteggio_serata,
           'punti_base', r.punteggio, 'punti_bonus', r.punti_bonus,
           'scudo_attivo', r.scudo_attivo, 'moltiplicatore_prossima', r.moltiplicatore_prossima,
           'scatole', r.scatole, 'torre_serie', r.torre_serie, 'torre_x2', r.torre_x2,
           'torre_ultimo_delta', r.torre_ultimo_delta, 'torre_ultimo_evento', r.torre_ultimo_evento,
           'risposte_giuste', r.risposte_giuste, 'io', r.user_id = auth.uid(),
           'avatar', r.avatar) order by r.pos, r.nome), '[]'::jsonb)
  from (select p.*,
          greatest(0, p.punteggio + p.punti_bonus) as punteggio_serata,
          case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end as avatar,
          rank() over (
            order by
              case when s.modalita_gioco = 'torre' then p.scatole else 0 end desc,
              greatest(0, p.punteggio + p.punti_bonus) desc,
              p.risposte_giuste desc
          ) pos
        from public.quiz_partecipanti p
        join public.quiz_sessioni s on s.id = p.sessione_id
        left join public.members m on m.id = p.member_id
        where p.sessione_id = p_sessione) r
  where r.pos <= p_limite or r.user_id = auth.uid();
$function$;

-- ======================= CLASSIFICA A SQUADRE (supporta Torre di Scatole) =======================
create or replace function public.quiz_classifica_squadre_json(p_sessione uuid) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
           'pos', r.pos, 'id', r.id, 'nome', r.nome, 'colore', r.colore,
           'media', r.media, 'totale', r.totale,
           'punteggio', case when r.calcolo = 'somma' then r.totale else r.media end,
           'calcolo', r.calcolo,
           'n_giocatori', r.n,
           'scatole', r.scatole, 'scudo_attivo', r.scudo_attivo, 'x2_attivo', r.x2_attivo,
           'ultimo_delta', r.ultimo_delta, 'ultimo_evento', r.ultimo_evento,
           'mia', r.id = (select p.squadra_id from public.quiz_partecipanti p where p.sessione_id = p_sessione and p.user_id = auth.uid()))
         order by r.pos, r.nome), '[]'::jsonb)
  from (select t.*,
          rank() over (
            order by
              case when t.mod = 'torre' then t.scatole else 0 end desc,
              case when t.calcolo = 'somma' then t.totale else t.media end desc,
              case when t.calcolo = 'somma' then t.media else t.totale end desc
          ) pos
        from (
          select e->>'id' id, e->>'nome' nome, e->>'colore' colore, s.squadre_calcolo calcolo, s.modalita_gioco mod,
            count(p.user_id)::int n,
            coalesce(sum(greatest(0, p.punteggio + p.punti_bonus)), 0)::int totale,
            case when count(p.user_id) = 0 then 0 else round(avg(greatest(0, p.punteggio + p.punti_bonus)))::int end media,
            coalesce(ts.scatole, 0)::int scatole,
            coalesce(ts.scudo_attivo, false) scudo_attivo,
            coalesce(ts.x2_attivo, false) x2_attivo,
            coalesce(ts.ultimo_delta, 0)::int ultimo_delta,
            coalesce(ts.ultimo_evento, '') ultimo_evento
          from public.quiz_sessioni s cross join jsonb_array_elements(s.squadre) e
          left join public.quiz_partecipanti p on p.sessione_id = s.id and p.squadra_id = e->>'id'
          left join public.quiz_torre_squadre ts on ts.sessione_id = s.id and ts.squadra_id = e->>'id'
          where s.id = p_sessione
          group by e->>'id', e->>'nome', e->>'colore', s.squadre_calcolo, s.modalita_gioco,
                   ts.scatole, ts.scudo_attivo, ts.x2_attivo, ts.ultimo_delta, ts.ultimo_evento) t) r
$function$;

-- ======================= STATO DEL QUIZ LIVE (con Torre di Scatole) =======================
create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; ops jsonb; nrisp int; dist jsonb; uid uuid := auth.uid(); dj jsonb; vede boolean;
  mia_pos int; sop_pos int; sop_dist int; mio_serata int;
  mf public.quiz_forzieri; mf_json jsonb; fa_json jsonb; n_aventi int;
  mc public.quiz_torre_carte; mc_json jsonb; tc_json jsonb;
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  mio_serata := case when mio.user_id is not null then greatest(0, mio.punteggio + mio.punti_bonus) else 0 end;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'modalita_gioco', s.modalita_gioco,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', mio_serata,
    'miei_punti_base', coalesce(mio.punteggio, 0), 'miei_punti_bonus', coalesce(mio.punti_bonus, 0),
    'moltiplicatore_prossima', coalesce(mio.moltiplicatore_prossima, 1.00),
    'scudo_attivo', coalesce(mio.scudo_attivo, false),
    'mie_scatole', coalesce(mio.scatole, 0), 'mia_serie_torre', coalesce(mio.torre_serie, 0),
    'mio_x2_torre', coalesce(mio.torre_x2, false),
    'mio_torre_delta', coalesce(mio.torre_ultimo_delta, 0), 'mio_torre_evento', coalesce(mio.torre_ultimo_evento, ''),
    'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata,
    'modalita_squadre', s.modalita_squadre, 'squadre_calcolo', s.squadre_calcolo, 'modalita_precisione', s.modalita_precisione);
  if s.modalita_squadre then
    r := r || jsonb_build_object('squadre', s.squadre, 'mia_squadra', mio.squadra_id);
  end if;
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((
      select jsonb_agg(
        jsonb_build_object('nome', p.nome, 'member_id', p.member_id,
          'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end)
        || case when s.modalita_squadre then jsonb_build_object('squadra_id', p.squadra_id) else '{}'::jsonb end
        order by p.entrato_il)
      from public.quiz_partecipanti p
      left join public.members m on m.id = p.member_id
      where p.sessione_id = s.id), '[]'::jsonb));
  end if;
  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa') then
    select * into d from public.quiz_sessione_domande sd where sd.sessione_id = s.id and sd.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      vede := chiusa or p_staff;
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      ops := d.opzioni;
      if d.tipo = 'ordine' and not vede and ordine is not null then
        select jsonb_agg(d.opzioni -> (e #>> '{}')::int order by n.pos) into ops from jsonb_array_elements(ordine) with ordinality n(e, pos);
        select jsonb_agg(g - 1 order by g) into ordine from generate_series(1, jsonb_array_length(d.opzioni)) g;
      end if;
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      dj := jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', coalesce(ops, d.opzioni),
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'secondi_guida', d.secondi_guida, 'scommessa', d.scommessa,
        'ordine_opzioni', case when d.tipo in ('scelta_multipla','multipla_tutti','immagine_svelamento','sondaggio') then ordine else null end,
        'config', case when vede then d.config
                       when d.tipo = 'stima' then jsonb_build_object('min', d.config->'min', 'max', d.config->'max', 'unita', coalesce(d.config->'unita','""'::jsonb))
                       else '{}'::jsonb end,
        'n_risposte', nrisp,
        'mia_risposta', case when mia.user_id is not null then mia.risposta else null end,
        'mia_scommessa', case when mia.user_id is not null then mia.scommessa else null end);
      if vede then
        dj := dj || jsonb_build_object('corrette', d.corrette);
      end if;
      if chiusa then
        if d.tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio') then
          select coalesce(jsonb_agg(coalesce(cnt.c, 0) order by g.i), '[]'::jsonb) into dist
            from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
            left join (select (e #>> '{}')::int idx, count(*)::int c from public.quiz_risposte qr, jsonb_array_elements(qr.risposta) e
                        where qr.sessione_id = s.id and qr.domanda_id = d.id group by 1) cnt on cnt.idx = g.i;
          dj := dj || jsonb_build_object('distribuzione', dist);
        elsif d.tipo = 'pin' then
          select coalesce(jsonb_agg(jsonb_build_object('x', (qr.risposta->>'x')::numeric, 'y', (qr.risposta->>'y')::numeric, 'ok', qr.corretta)), '[]'::jsonb) into dist
            from public.quiz_risposte qr where qr.sessione_id = s.id and qr.domanda_id = d.id;
          dj := dj || jsonb_build_object('risposte_pin', dist);
        elsif d.tipo = 'stima' then
          select coalesce(jsonb_agg((qr.risposta->>'valore')::numeric order by (qr.risposta->>'valore')::numeric), '[]'::jsonb) into dist
            from public.quiz_risposte qr where qr.sessione_id = s.id and qr.domanda_id = d.id;
          dj := dj || jsonb_build_object('risposte_stima', dist);
        elsif d.tipo = 'ordine' then
          select jsonb_build_object('perfette', count(*) filter (where qr.corretta), 'totale', count(*)) into dist
            from public.quiz_risposte qr where qr.sessione_id = s.id and qr.domanda_id = d.id;
          dj := dj || jsonb_build_object('risposte_ordine', dist);
        end if;
        if mia.user_id is not null then
          dj := dj || jsonb_build_object('mia_corretta', mia.corretta, 'miei_punti', mia.punti);
        end if;

        if s.modalita_gioco = 'forzieri' and d.tipo <> 'sondaggio' then
          select * into mf from public.quiz_forzieri
           where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and partecipante_id = uid;
          if found then
            mf_json := jsonb_build_object('scelta', mf.scelta, 'effetto', mf.effetto, 'punti_delta', mf.punti_delta,
              'bersaglio_nome', mf.bersaglio_nome, 'bloccato_da_scudo', mf.bloccato_da_scudo, 'dettaglio', mf.dettaglio);
          else
            mf_json := null;
          end if;
          select count(*)::int into n_aventi from public.quiz_risposte rr
           where rr.sessione_id = s.id and rr.domanda_id = d.id and (coalesce(rr.corretta, false) or coalesce(rr.punti, 0) > 0);
          select coalesce(jsonb_agg(jsonb_build_object(
                   'nome', p.nome,
                   'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end,
                   'effetto', f.effetto, 'punti_delta', f.punti_delta,
                   'bersaglio_nome', f.bersaglio_nome, 'bloccato_da_scudo', f.bloccato_da_scudo,
                   'dettaglio', f.dettaglio, 'io', f.partecipante_id = uid
                 ) order by f.creato_il desc), '[]'::jsonb) into fa_json
            from public.quiz_forzieri f
            join public.quiz_partecipanti p on p.sessione_id = f.sessione_id and p.user_id = f.partecipante_id
            left join public.members m on m.id = p.member_id
           where f.sessione_id = s.id and f.domanda_idx = s.domanda_corrente_idx;
          r := r || jsonb_build_object(
            'mio_forziere', mf_json,
            'puo_aprire_forziere', (mio.user_id is not null and mia.user_id is not null
              and (coalesce(mia.corretta, false) or coalesce(mia.punti, 0) > 0) and mf_json is null),
            'forzieri_aperti', fa_json,
            'n_aventi_diritto_forziere', coalesce(n_aventi, 0));
        elsif s.modalita_gioco = 'torre' and d.tipo <> 'sondaggio' then
          select * into mc from public.quiz_torre_carte
           where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and sceglitore_id = uid
           limit 1;
          if found then
            mc_json := jsonb_build_object('carta', mc.carta, 'dettaglio', mc.dettaglio,
              'bersaglio_nome', mc.bersaglio_nome, 'bloccato_da_scudo', mc.bloccato_da_scudo,
              'auto_scelta', mc.auto_scelta, 'soggetto_tipo', mc.soggetto_tipo);
          else
            mc_json := null;
          end if;
          select coalesce(jsonb_agg(jsonb_build_object(
                   'nome', p.nome,
                   'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end,
                   'carta', c.carta, 'dettaglio', c.dettaglio, 'bersaglio_nome', c.bersaglio_nome,
                   'bloccato_da_scudo', c.bloccato_da_scudo, 'soggetto_tipo', c.soggetto_tipo
                 ) order by c.scelta_il desc), '[]'::jsonb) into tc_json
            from public.quiz_torre_carte c
            join public.quiz_partecipanti p on p.sessione_id = c.sessione_id and p.user_id = c.sceglitore_id
            left join public.members m on m.id = p.member_id
           where c.sessione_id = s.id and c.domanda_idx = s.domanda_corrente_idx and c.carta is not null;
          r := r || jsonb_build_object(
            'mia_carta_torre', mc_json,
            'puo_scegliere_carta_torre', (mc_json is not null and mc.carta is null),
            'torre_carte_round', tc_json);
        end if;
      end if;
      r := r || jsonb_build_object('domanda', dj);
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if s.modalita_squadre and (s.stato in ('classifica','conclusa') or p_staff) then
    r := r || jsonb_build_object('classifica_squadre', public.quiz_classifica_squadre_json(s.id));
  end if;
  if mio.user_id is not null and s.stato in ('risposta_chiusa','classifica','conclusa') then
    if s.modalita_gioco = 'torre' then
      select count(*) + 1 into mia_pos from public.quiz_partecipanti p where p.sessione_id = s.id
        and (p.scatole > mio.scatole
             or (p.scatole = mio.scatole and greatest(0, p.punteggio + p.punti_bonus) > mio_serata)
             or (p.scatole = mio.scatole and greatest(0, p.punteggio + p.punti_bonus) = mio_serata and p.risposte_giuste > mio.risposte_giuste));
      r := r || jsonb_build_object('mia_posizione', mia_pos);
      if mia_pos > 1 then
        select r2.pos, greatest(0, r2.sc - mio.scatole) into sop_pos, sop_dist
          from (select p.scatole as sc, greatest(0, p.punteggio + p.punti_bonus) as ps,
                  rank() over (order by p.scatole desc, greatest(0, p.punteggio + p.punti_bonus) desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r2
         where r2.pos < mia_pos
         order by r2.pos desc, r2.sc asc, r2.ps asc
         limit 1;
        if found then
          r := r || jsonb_build_object('posto_sopra', sop_pos, 'distanza_sopra', sop_dist);
        end if;
      end if;
    else
      select count(*) + 1 into mia_pos from public.quiz_partecipanti p where p.sessione_id = s.id
        and (greatest(0, p.punteggio + p.punti_bonus) > mio_serata
             or (greatest(0, p.punteggio + p.punti_bonus) = mio_serata and p.risposte_giuste > mio.risposte_giuste));
      r := r || jsonb_build_object('mia_posizione', mia_pos);
      if mia_pos > 1 then
        select r2.pos, greatest(0, r2.ps - mio_serata) into sop_pos, sop_dist
          from (select greatest(0, p.punteggio + p.punti_bonus) as ps, p.risposte_giuste,
                  rank() over (order by greatest(0, p.punteggio + p.punti_bonus) desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r2
         where r2.pos < mia_pos
         order by r2.pos desc, r2.ps asc
         limit 1;
        if found then
          r := r || jsonb_build_object('posto_sopra', sop_pos, 'distanza_sopra', sop_dist);
        end if;
      end if;
    end if;
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
    if s.modalita_squadre then
      r := r || jsonb_build_object('podio_squadre', public.quiz_classifica_squadre_json(s.id));
    end if;
  end if;
  return r;
end $function$;

-- ======================= IMPOSTAZIONE MODALITÀ DI GIOCO (estesa con 'torre') =======================
create or replace function public.quiz_modalita_imposta(p_sessione uuid, p_modalita text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; m text;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  m := lower(btrim(coalesce(p_modalita, '')));
  if m not in ('classica', 'forzieri', 'torre') then
    raise exception 'Modalità di gioco non valida' using errcode = '22023';
  end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza', 'lobby') then
    raise exception 'La modalità di gioco si cambia prima dell''inizio' using errcode = '22023';
  end if;
  update public.quiz_sessioni set modalita_gioco = m, aggiornato_il = now() where id = s.id;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= REGIA (elabora Torre su chiudi; azzera su rigioca; EXP invariata) =======================
create or replace function public.quiz_regia(p_sessione uuid, p_azione text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; n int;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  if p_azione = 'lobby' then
    if s.stato not in ('bozza','conclusa') then raise exception 'La lobby si apre solo da un quiz in preparazione o concluso' using errcode = '22023'; end if;
    if n = 0 then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
    if s.stato = 'conclusa' then
      delete from public.quiz_forzieri where sessione_id = s.id;
      delete from public.quiz_torre_carte where sessione_id = s.id;
      delete from public.quiz_torre_squadre where sessione_id = s.id;
      delete from public.quiz_risposte where sessione_id = s.id;
      update public.quiz_partecipanti
         set punteggio = 0, punti_bonus = 0, moltiplicatore_prossima = 1.00, scudo_attivo = false,
             scatole = 0, torre_serie = 0, torre_x2 = false, torre_ultimo_delta = 0, torre_ultimo_evento = '',
             risposte_giuste = 0
       where sessione_id = s.id;
    end if;
    update public.quiz_sessioni
       set stato = 'lobby', domanda_corrente_idx = -1, domanda_aperta_il = null,
           torre_elaborata_idx = -1, aggiornato_il = now()
     where id = s.id;
  elsif p_azione = 'apri' then
    if s.stato <> 'lobby' then raise exception 'Si può aprire la prima domanda solo dalla lobby' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = 0, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
  elsif p_azione = 'chiudi' then
    if s.stato <> 'domanda_aperta' then raise exception 'Nessuna domanda aperta' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'risposta_chiusa', aggiornato_il = now() where id = s.id;
    if s.modalita_gioco = 'torre' then
      perform public.quiz_torre_elabora_domanda(s.id);
    end if;
  elsif p_azione = 'classifica' then
    if s.stato <> 'risposta_chiusa' then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    if s.modalita_gioco = 'torre' then perform public.quiz_torre_risolvi_pendenti(s.id); end if;
    update public.quiz_sessioni set stato = 'classifica', aggiornato_il = now() where id = s.id;
  elsif p_azione = 'prossima' then
    if s.stato not in ('risposta_chiusa','classifica') then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    if s.domanda_corrente_idx + 1 >= n then raise exception 'Era l''ultima domanda: termina il quiz' using errcode = '22023'; end if;
    if s.modalita_gioco = 'torre' then perform public.quiz_torre_risolvi_pendenti(s.id); end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = domanda_corrente_idx + 1, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
  elsif p_azione = 'concludi' then
    if s.stato in ('bozza','conclusa') then raise exception 'Il quiz non è in corso' using errcode = '22023'; end if;
    if s.modalita_gioco = 'torre' then perform public.quiz_torre_risolvi_pendenti(s.id); end if;
    update public.quiz_sessioni set stato = 'conclusa', aggiornato_il = now() where id = s.id;
    if not s.exp_assegnata then
      -- EXP calcolata ESCLUSIVAMENTE sui punti base delle risposte giuste (p.punteggio), MAI su scatole o bonus.
      insert into public.quiz_xp_grant(sessione_id, member_id, xp)
      select s.id, r.member_id, least(50, 10 + least(30, 5 * r.risposte_giuste) + case r.pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end)
        from (select p.member_id, p.risposte_giuste, rank() over (order by p.punteggio desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r
      on conflict do nothing;
      update public.quiz_sessioni set exp_assegnata = true where id = s.id;
    end if;
  else
    raise exception 'Azione non valida' using errcode = '22023';
  end if;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_torre_applica_carta(uuid, int, text, text, text, boolean) from public, anon, authenticated;
revoke all on function public.quiz_torre_elabora_domanda(uuid) from public, anon, authenticated;
revoke all on function public.quiz_torre_risolvi_pendenti(uuid) from public, anon, authenticated;
revoke all on function public.quiz_classifica_json(uuid, int) from public, anon, authenticated;
revoke all on function public.quiz_classifica_squadre_json(uuid) from public, anon, authenticated;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;

revoke all on function public.quiz_torre_carta_scegli(uuid, text) from public, anon;
revoke all on function public.quiz_modalita_imposta(uuid, text) from public, anon;
revoke all on function public.quiz_regia(uuid, text) from public, anon;

grant execute on function public.quiz_torre_carta_scegli(uuid, text) to authenticated;
grant execute on function public.quiz_modalita_imposta(uuid, text) to authenticated;
grant execute on function public.quiz_regia(uuid, text) to authenticated;

notify pgrst, 'reload schema';
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (17, '0017_quiz_modalita_torre.sql', '11dffc443c4c8d78d18b582c5a43234d22dca271b7d418b041a40a7bda678981', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0018 (stesso testo di supabase/aggiornamenti/0018_quiz_modalita_copertina.sql) ----
-- 0018_quiz_modalita_copertina.sql — v41.38.0
-- Modulo Quiz — Terza modalità di gioco speciale: Copertina Misteriosa (100% competitiva, «Indovina prima degli altri»).
--  1) Estende quiz_sessioni.modalita_gioco con 'copertina' + colonne di configurazione e stato griglia 4x4 (16 tessere).
--  2) Tabella quiz_copertina_tentativi (RLS attiva, nessun accesso diretto) con PK (sessione_id, partecipante_id):
--     garantisce al massimo 1 tentativo per giocatore per tutta la partita.
--  3) RPC staff quiz_copertina_imposta(p_sessione, p_immagine, p_opzioni, p_corretta, p_domanda):
--     carica riferimento immagine dal bucket privato quiz-immagini, 4 opzioni A/B/C/D e risposta giusta,
--     e genera lato server l'ordine casuale delle 16 tessere.
--  4) Sicurezza anti-spoiler: ai telefoni (p_staff = false) copertina.immagine e copertina.corretta sono NULL
--     fino allo stato 'conclusa'; il Proiettore autenticato (p_staff = true) riceve l'immagine solo dietro la
--     maschera 4x4 con le tessere scoperte, e mai la risposta giusta durante la partita.
--  5) Dopo ogni domanda chiusa (esclusi sondaggi) si scoprono 2 tessere, lasciandone sempre almeno 2 coperte
--     fino alla fine (max 14/16). RPC idempotente quiz_copertina_tenta(p_sessione, p_scelta):
--     se indovini prendi 100 pt × tessere ancora coperte su punti_bonus (solo classifica serata);
--     se sbagli bruci il tentativo con 0 pt (mai negativi). EXP in concludi INVARIATA sui soli punti base.
-- Generico, nessun dato dell'associazione. Idempotente.

-- ======================= COLONNE SU quiz_sessioni =======================
do $i$ begin
  if exists (select 1 from pg_constraint where conname = 'quiz_sessioni_modalita_gioco_chk' and conrelid = 'public.quiz_sessioni'::regclass) then
    alter table public.quiz_sessioni drop constraint quiz_sessioni_modalita_gioco_chk;
  end if;
  alter table public.quiz_sessioni add constraint quiz_sessioni_modalita_gioco_chk
    check (modalita_gioco in ('classica', 'forzieri', 'torre', 'copertina'));
end $i$;

alter table public.quiz_sessioni add column if not exists copertina_immagine text;
alter table public.quiz_sessioni add column if not exists copertina_domanda text not null default 'Qual è il gioco misterioso?';
alter table public.quiz_sessioni add column if not exists copertina_opzioni jsonb not null default '[]'::jsonb;
alter table public.quiz_sessioni add column if not exists copertina_corretta integer;
alter table public.quiz_sessioni add column if not exists copertina_ordine jsonb not null default '[]'::jsonb;
alter table public.quiz_sessioni add column if not exists copertina_scoperte integer not null default 0;
alter table public.quiz_sessioni add column if not exists copertina_elaborata_idx integer not null default -1;

do $i$ begin
  if not exists (select 1 from pg_constraint where conname = 'quiz_sessioni_cop_chk' and conrelid = 'public.quiz_sessioni'::regclass) then
    alter table public.quiz_sessioni add constraint quiz_sessioni_cop_chk
      check ((copertina_corretta is null or copertina_corretta between 0 and 3) and copertina_scoperte between 0 and 16);
  end if;
end $i$;

-- ======================= TABELLA quiz_copertina_tentativi =======================
create table if not exists public.quiz_copertina_tentativi (
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  partecipante_id uuid not null,
  domanda_idx integer not null,
  scelta integer not null,
  corretta boolean not null,
  tessere_coperte integer not null,
  punti_assegnati integer not null default 0,
  creato_il timestamptz not null default now(),
  primary key (sessione_id, partecipante_id),
  constraint quiz_cop_tent_part_fk foreign key (sessione_id, partecipante_id) references public.quiz_partecipanti(sessione_id, user_id) on delete cascade,
  constraint quiz_cop_tent_scelta_chk check (scelta between 0 and 3 and punti_assegnati >= 0 and tessere_coperte between 0 and 16)
);
create index if not exists quiz_cop_tent_ses_idx on public.quiz_copertina_tentativi (sessione_id, domanda_idx, creato_il);

alter table public.quiz_copertina_tentativi enable row level security;
revoke all on table public.quiz_copertina_tentativi from public, anon, authenticated;

-- ======================= RPC STAFF: CONFIGURA COPERTINA MISTERIOSA =======================
create or replace function public.quiz_copertina_imposta(
  p_sessione uuid, p_immagine text, p_opzioni jsonb, p_corretta int, p_domanda text default 'Qual è il gioco misterioso?'
) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni;
  img text;
  dom text;
  ops jsonb := '[]'::jsonb;
  i int;
  v text;
  ord jsonb;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza', 'lobby') then
    raise exception 'La Copertina Misteriosa si configura prima dell''inizio' using errcode = '22023';
  end if;

  img := btrim(coalesce(p_immagine, ''));
  if img = '' or img like '%..%' or img like '%://%' or img !~ '^[A-Za-z0-9/_-]+\.(webp|jpe?g|png)$' then
    raise exception 'Immagine della copertina non valida' using errcode = '22023';
  end if;
  if p_opzioni is null or jsonb_typeof(p_opzioni) <> 'array' or jsonb_array_length(p_opzioni) <> 4 then
    raise exception 'Inserisci esattamente 4 opzioni A/B/C/D' using errcode = '22023';
  end if;
  for i in 0..3 loop
    v := btrim(coalesce(p_opzioni->>i, ''));
    if v = '' or length(v) > 80 then
      raise exception 'Ogni opzione A/B/C/D deve avere tra 1 e 80 caratteri' using errcode = '22023';
    end if;
    ops := ops || jsonb_build_array(v);
  end loop;
  if p_corretta is null or p_corretta not between 0 and 3 then
    raise exception 'Indica quale opzione (A/B/C/D) è quella giusta' using errcode = '22023';
  end if;
  dom := btrim(coalesce(p_domanda, ''));
  if dom = '' then dom := 'Qual è il gioco misterioso?'; end if;
  if length(dom) > 140 then raise exception 'Testo della domanda troppo lungo (max 140 caratteri)' using errcode = '22023'; end if;

  select jsonb_agg(g order by random()) into ord from generate_series(0, 15) g;

  update public.quiz_sessioni
     set copertina_immagine = img,
         copertina_domanda = dom,
         copertina_opzioni = ops,
         copertina_corretta = p_corretta,
         copertina_ordine = ord,
         copertina_scoperte = 0,
         copertina_elaborata_idx = -1,
         aggiornato_il = now()
   where id = s.id;
  update public.quiz_segnali set versione = versione + 1, aggiornato_il = clock_timestamp() where sessione_id = s.id;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= HELPER INTERNO: SCOPRI 2 TESSERE A FINE DOMANDA =======================
create or replace function public.quiz_copertina_scopri_round(p_sessione uuid) returns void
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni;
  d public.quiz_sessione_domande;
  ord jsonb;
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found or s.modalita_gioco <> 'copertina' then return; end if;
  if s.domanda_corrente_idx < 0 or s.copertina_elaborata_idx = s.domanda_corrente_idx then return; end if;

  select * into d from public.quiz_sessione_domande
   where sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found or d.tipo = 'sondaggio' then
    update public.quiz_sessioni set copertina_elaborata_idx = s.domanda_corrente_idx where id = s.id;
    return;
  end if;

  ord := s.copertina_ordine;
  if ord is null or jsonb_typeof(ord) <> 'array' or jsonb_array_length(ord) <> 16 then
    select jsonb_agg(g order by random()) into ord from generate_series(0, 15) g;
  end if;

  -- Scopre 2 tessere dopo ogni domanda, lasciandone sempre almeno 2 coperte (max 14/16) fino a concludi
  update public.quiz_sessioni
     set copertina_ordine = ord,
         copertina_scoperte = least(14, s.copertina_scoperte + 2),
         copertina_elaborata_idx = s.domanda_corrente_idx
   where id = s.id;
end $function$;

-- ======================= RPC GIOCATORE: TENTA DI INDOVINARE LA COPERTINA (1 SOLA VOLTA) =======================
create or replace function public.quiz_copertina_tenta(p_sessione uuid, p_scelta int) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni;
  mio public.quiz_partecipanti;
  t public.quiz_copertina_tentativi;
  uid uuid := auth.uid();
  v_ok boolean;
  v_cop int;
  v_pts int;
begin
  perform public.require_privacy_ok();
  if p_scelta is null or p_scelta not between 0 and 3 then
    raise exception 'Scegli un''opzione tra A, B, C e D' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtext(p_sessione::text));
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.modalita_gioco <> 'copertina' then
    raise exception 'La Copertina Misteriosa non è attiva in questo quiz' using errcode = '22023';
  end if;
  if s.stato not in ('risposta_chiusa', 'classifica') then
    raise exception 'Puoi tentare di indovinare la copertina solo dopo una domanda' using errcode = '22023';
  end if;
  if s.copertina_immagine is null or s.copertina_corretta is null or jsonb_array_length(s.copertina_opzioni) <> 4 then
    raise exception 'La Copertina Misteriosa non è configurata' using errcode = '22023';
  end if;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  if not found then raise exception 'Non partecipi a questo quiz' using errcode = '42501'; end if;

  -- Idempotenza / tentativo unico per tutta la partita
  select * into t from public.quiz_copertina_tentativi
   where sessione_id = s.id and partecipante_id = uid;
  if found then
    return jsonb_build_object(
      'idempotente', true, 'scelta', t.scelta, 'corretta', t.corretta,
      'punti_assegnati', t.punti_assegnati, 'tessere_coperte', t.tessere_coperte,
      'domanda_idx', t.domanda_idx,
      'mio_punteggio', greatest(0, mio.punteggio + mio.punti_bonus));
  end if;

  v_cop := greatest(1, 16 - s.copertina_scoperte);
  v_ok := (p_scelta = s.copertina_corretta);
  v_pts := case when v_ok then 100 * v_cop else 0 end;

  insert into public.quiz_copertina_tentativi(sessione_id, partecipante_id, domanda_idx, scelta, corretta, tessere_coperte, punti_assegnati)
  values (s.id, uid, greatest(0, s.domanda_corrente_idx), p_scelta, v_ok, v_cop, v_pts);

  -- Punti SOLO su punti_bonus (classifica della serata), MAI su punteggio base / EXP
  if v_pts > 0 then
    update public.quiz_partecipanti
       set punti_bonus = punti_bonus + v_pts
     where sessione_id = s.id and user_id = uid;
  end if;

  update public.quiz_segnali set versione = versione + 1, aggiornato_il = clock_timestamp() where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;

  return jsonb_build_object(
    'idempotente', false, 'scelta', p_scelta, 'corretta', v_ok,
    'punti_assegnati', v_pts, 'tessere_coperte', v_cop,
    'domanda_idx', greatest(0, s.domanda_corrente_idx),
    'mio_punteggio', greatest(0, mio.punteggio + mio.punti_bonus));
end $function$;

-- ======================= STATO DEL QUIZ LIVE (aggiunge blocco copertina anti-spoiler) =======================
create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; ops jsonb; nrisp int; dist jsonb; uid uuid := auth.uid(); dj jsonb; vede boolean;
  mia_pos int; sop_pos int; sop_dist int; mio_serata int;
  mf public.quiz_forzieri; mf_json jsonb; fa_json jsonb; n_aventi int;
  mc public.quiz_torre_carte; mc_json jsonb; tc_json jsonb;
  cop_cfg boolean; cop_n int; cop_tess jsonb; cop_mio public.quiz_copertina_tentativi; cop_mio_json jsonb; cop_ind jsonb; cop_nt int; cop_ni int;
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  mio_serata := case when mio.user_id is not null then greatest(0, mio.punteggio + mio.punti_bonus) else 0 end;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'modalita_gioco', s.modalita_gioco,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', mio_serata,
    'miei_punti_base', coalesce(mio.punteggio, 0), 'miei_punti_bonus', coalesce(mio.punti_bonus, 0),
    'moltiplicatore_prossima', coalesce(mio.moltiplicatore_prossima, 1.00),
    'scudo_attivo', coalesce(mio.scudo_attivo, false),
    'mie_scatole', coalesce(mio.scatole, 0), 'mia_serie_torre', coalesce(mio.torre_serie, 0),
    'mio_x2_torre', coalesce(mio.torre_x2, false),
    'mio_torre_delta', coalesce(mio.torre_ultimo_delta, 0), 'mio_torre_evento', coalesce(mio.torre_ultimo_evento, ''),
    'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata,
    'modalita_squadre', s.modalita_squadre, 'squadre_calcolo', s.squadre_calcolo, 'modalita_precisione', s.modalita_precisione);
  if s.modalita_squadre then
    r := r || jsonb_build_object('squadre', s.squadre, 'mia_squadra', mio.squadra_id);
  end if;
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((
      select jsonb_agg(
        jsonb_build_object('nome', p.nome, 'member_id', p.member_id,
          'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end)
        || case when s.modalita_squadre then jsonb_build_object('squadra_id', p.squadra_id) else '{}'::jsonb end
        order by p.entrato_il)
      from public.quiz_partecipanti p
      left join public.members m on m.id = p.member_id
      where p.sessione_id = s.id), '[]'::jsonb));
  end if;

  if s.modalita_gioco = 'copertina' then
    cop_cfg := (s.copertina_immagine is not null and s.copertina_corretta is not null and jsonb_array_length(s.copertina_opzioni) = 4);
    cop_n := case when s.stato = 'conclusa' then 16 else least(16, greatest(0, s.copertina_scoperte)) end;
    if cop_n = 16 then
      select jsonb_agg(g) into cop_tess from generate_series(0, 15) g;
    elsif cop_n > 0 and jsonb_typeof(s.copertina_ordine) = 'array' then
      select coalesce(jsonb_agg((e #>> '{}')::int), '[]'::jsonb) into cop_tess
        from jsonb_array_elements(s.copertina_ordine) with ordinality x(e, pos)
       where x.pos <= cop_n;
    else
      cop_tess := '[]'::jsonb;
    end if;
    select * into cop_mio from public.quiz_copertina_tentativi
     where sessione_id = s.id and partecipante_id = uid;
    if found then
      cop_mio_json := jsonb_build_object('domanda_idx', cop_mio.domanda_idx, 'scelta', cop_mio.scelta,
        'corretta', cop_mio.corretta, 'punti_assegnati', cop_mio.punti_assegnati, 'tessere_coperte', cop_mio.tessere_coperte);
    else
      cop_mio_json := null;
    end if;
    select count(*)::int, count(*) filter (where corretta)::int into cop_nt, cop_ni
      from public.quiz_copertina_tentativi where sessione_id = s.id;
    if s.stato = 'conclusa' then
      select coalesce(jsonb_agg(jsonb_build_object(
               'nome', p.nome,
               'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end,
               'domanda_idx', ct.domanda_idx, 'corretta', ct.corretta,
               'punti_assegnati', ct.punti_assegnati, 'tessere_coperte', ct.tessere_coperte
             ) order by ct.corretta desc, ct.punti_assegnati desc, ct.creato_il asc), '[]'::jsonb) into cop_ind
        from public.quiz_copertina_tentativi ct
        join public.quiz_partecipanti p on p.sessione_id = ct.sessione_id and p.user_id = ct.partecipante_id
        left join public.members m on m.id = p.member_id
       where ct.sessione_id = s.id;
    else
      cop_ind := '[]'::jsonb;
    end if;
    r := r || jsonb_build_object('copertina', jsonb_build_object(
      'configurata', cop_cfg,
      'domanda', s.copertina_domanda,
      'opzioni', s.copertina_opzioni,
      -- SICUREZZA: immagine MAI esposta ai telefoni prima di conclusa; corretta MAI esposta durante la partita
      'immagine', case when p_staff or s.stato = 'conclusa' then s.copertina_immagine else null end,
      'corretta', case when s.stato = 'conclusa' or (p_staff and s.stato in ('bozza','lobby')) then s.copertina_corretta else null end,
      'tessere_scoperte', coalesce(cop_tess, '[]'::jsonb),
      'n_scoperte', cop_n,
      'n_coperte', greatest(0, 16 - cop_n),
      'punti_potenziali', 100 * greatest(1, 16 - cop_n),
      'mio_tentativo', cop_mio_json,
      'puo_tentare', (mio.user_id is not null and cop_cfg and s.stato in ('risposta_chiusa','classifica') and cop_mio_json is null),
      'n_tentativi', coalesce(cop_nt, 0),
      'n_indovinati', coalesce(cop_ni, 0),
      'risultati_finali', cop_ind));
  end if;

  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa') then
    select * into d from public.quiz_sessione_domande sd where sd.sessione_id = s.id and sd.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      vede := chiusa or p_staff;
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      ops := d.opzioni;
      if d.tipo = 'ordine' and not vede and ordine is not null then
        select jsonb_agg(d.opzioni -> (e #>> '{}')::int order by n.pos) into ops from jsonb_array_elements(ordine) with ordinality n(e, pos);
        select jsonb_agg(g - 1 order by g) into ordine from generate_series(1, jsonb_array_length(d.opzioni)) g;
      end if;
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      dj := jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', coalesce(ops, d.opzioni),
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'secondi_guida', d.secondi_guida, 'scommessa', d.scommessa,
        'ordine_opzioni', case when d.tipo in ('scelta_multipla','multipla_tutti','immagine_svelamento','sondaggio') then ordine else null end,
        'config', case when vede then d.config
                       when d.tipo = 'stima' then jsonb_build_object('min', d.config->'min', 'max', d.config->'max', 'unita', coalesce(d.config->'unita','""'::jsonb))
                       else '{}'::jsonb end,
        'n_risposte', nrisp,
        'mia_risposta', case when mia.user_id is not null then mia.risposta else null end,
        'mia_scommessa', case when mia.user_id is not null then mia.scommessa else null end);
      if vede then
        dj := dj || jsonb_build_object('corrette', d.corrette);
      end if;
      if chiusa then
        if d.tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio') then
          select coalesce(jsonb_agg(coalesce(cnt.c, 0) order by g.i), '[]'::jsonb) into dist
            from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
            left join (select (e #>> '{}')::int idx, count(*)::int c from public.quiz_risposte qr, jsonb_array_elements(qr.risposta) e
                        where qr.sessione_id = s.id and qr.domanda_id = d.id group by 1) cnt on cnt.idx = g.i;
          dj := dj || jsonb_build_object('distribuzione', dist);
        elsif d.tipo = 'pin' then
          select coalesce(jsonb_agg(jsonb_build_object('x', (qr.risposta->>'x')::numeric, 'y', (qr.risposta->>'y')::numeric, 'ok', qr.corretta)), '[]'::jsonb) into dist
            from public.quiz_risposte qr where qr.sessione_id = s.id and qr.domanda_id = d.id;
          dj := dj || jsonb_build_object('risposte_pin', dist);
        elsif d.tipo = 'stima' then
          select coalesce(jsonb_agg((qr.risposta->>'valore')::numeric order by (qr.risposta->>'valore')::numeric), '[]'::jsonb) into dist
            from public.quiz_risposte qr where qr.sessione_id = s.id and qr.domanda_id = d.id;
          dj := dj || jsonb_build_object('risposte_stima', dist);
        elsif d.tipo = 'ordine' then
          select jsonb_build_object('perfette', count(*) filter (where qr.corretta), 'totale', count(*)) into dist
            from public.quiz_risposte qr where qr.sessione_id = s.id and qr.domanda_id = d.id;
          dj := dj || jsonb_build_object('risposte_ordine', dist);
        end if;
        if mia.user_id is not null then
          dj := dj || jsonb_build_object('mia_corretta', mia.corretta, 'miei_punti', mia.punti);
        end if;

        if s.modalita_gioco = 'forzieri' and d.tipo <> 'sondaggio' then
          select * into mf from public.quiz_forzieri
           where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and partecipante_id = uid;
          if found then
            mf_json := jsonb_build_object('scelta', mf.scelta, 'effetto', mf.effetto, 'punti_delta', mf.punti_delta,
              'bersaglio_nome', mf.bersaglio_nome, 'bloccato_da_scudo', mf.bloccato_da_scudo, 'dettaglio', mf.dettaglio);
          else
            mf_json := null;
          end if;
          select count(*)::int into n_aventi from public.quiz_risposte rr
           where rr.sessione_id = s.id and rr.domanda_id = d.id and (coalesce(rr.corretta, false) or coalesce(rr.punti, 0) > 0);
          select coalesce(jsonb_agg(jsonb_build_object(
                   'nome', p.nome,
                   'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end,
                   'effetto', f.effetto, 'punti_delta', f.punti_delta,
                   'bersaglio_nome', f.bersaglio_nome, 'bloccato_da_scudo', f.bloccato_da_scudo,
                   'dettaglio', f.dettaglio, 'io', f.partecipante_id = uid
                 ) order by f.creato_il desc), '[]'::jsonb) into fa_json
            from public.quiz_forzieri f
            join public.quiz_partecipanti p on p.sessione_id = f.sessione_id and p.user_id = f.partecipante_id
            left join public.members m on m.id = p.member_id
           where f.sessione_id = s.id and f.domanda_idx = s.domanda_corrente_idx;
          r := r || jsonb_build_object(
            'mio_forziere', mf_json,
            'puo_aprire_forziere', (mio.user_id is not null and mia.user_id is not null
              and (coalesce(mia.corretta, false) or coalesce(mia.punti, 0) > 0) and mf_json is null),
            'forzieri_aperti', fa_json,
            'n_aventi_diritto_forziere', coalesce(n_aventi, 0));
        elsif s.modalita_gioco = 'torre' and d.tipo <> 'sondaggio' then
          select * into mc from public.quiz_torre_carte
           where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and sceglitore_id = uid
           limit 1;
          if found then
            mc_json := jsonb_build_object('carta', mc.carta, 'dettaglio', mc.dettaglio,
              'bersaglio_nome', mc.bersaglio_nome, 'bloccato_da_scudo', mc.bloccato_da_scudo,
              'auto_scelta', mc.auto_scelta, 'soggetto_tipo', mc.soggetto_tipo);
          else
            mc_json := null;
          end if;
          select coalesce(jsonb_agg(jsonb_build_object(
                   'nome', p.nome,
                   'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end,
                   'carta', c.carta, 'dettaglio', c.dettaglio, 'bersaglio_nome', c.bersaglio_nome,
                   'bloccato_da_scudo', c.bloccato_da_scudo, 'soggetto_tipo', c.soggetto_tipo
                 ) order by c.scelta_il desc), '[]'::jsonb) into tc_json
            from public.quiz_torre_carte c
            join public.quiz_partecipanti p on p.sessione_id = c.sessione_id and p.user_id = c.sceglitore_id
            left join public.members m on m.id = p.member_id
           where c.sessione_id = s.id and c.domanda_idx = s.domanda_corrente_idx and c.carta is not null;
          r := r || jsonb_build_object(
            'mia_carta_torre', mc_json,
            'puo_scegliere_carta_torre', (mc_json is not null and mc.carta is null),
            'torre_carte_round', tc_json);
        end if;
      end if;
      r := r || jsonb_build_object('domanda', dj);
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if s.modalita_squadre and (s.stato in ('classifica','conclusa') or p_staff) then
    r := r || jsonb_build_object('classifica_squadre', public.quiz_classifica_squadre_json(s.id));
  end if;
  if mio.user_id is not null and s.stato in ('risposta_chiusa','classifica','conclusa') then
    if s.modalita_gioco = 'torre' then
      select count(*) + 1 into mia_pos from public.quiz_partecipanti p where p.sessione_id = s.id
        and (p.scatole > mio.scatole
             or (p.scatole = mio.scatole and greatest(0, p.punteggio + p.punti_bonus) > mio_serata)
             or (p.scatole = mio.scatole and greatest(0, p.punteggio + p.punti_bonus) = mio_serata and p.risposte_giuste > mio.risposte_giuste));
      r := r || jsonb_build_object('mia_posizione', mia_pos);
      if mia_pos > 1 then
        select r2.pos, greatest(0, r2.sc - mio.scatole) into sop_pos, sop_dist
          from (select p.scatole as sc, greatest(0, p.punteggio + p.punti_bonus) as ps,
                  rank() over (order by p.scatole desc, greatest(0, p.punteggio + p.punti_bonus) desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r2
         where r2.pos < mia_pos
         order by r2.pos desc, r2.sc asc, r2.ps asc
         limit 1;
        if found then
          r := r || jsonb_build_object('posto_sopra', sop_pos, 'distanza_sopra', sop_dist);
        end if;
      end if;
    else
      select count(*) + 1 into mia_pos from public.quiz_partecipanti p where p.sessione_id = s.id
        and (greatest(0, p.punteggio + p.punti_bonus) > mio_serata
             or (greatest(0, p.punteggio + p.punti_bonus) = mio_serata and p.risposte_giuste > mio.risposte_giuste));
      r := r || jsonb_build_object('mia_posizione', mia_pos);
      if mia_pos > 1 then
        select r2.pos, greatest(0, r2.ps - mio_serata) into sop_pos, sop_dist
          from (select greatest(0, p.punteggio + p.punti_bonus) as ps, p.risposte_giuste,
                  rank() over (order by greatest(0, p.punteggio + p.punti_bonus) desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r2
         where r2.pos < mia_pos
         order by r2.pos desc, r2.ps asc
         limit 1;
        if found then
          r := r || jsonb_build_object('posto_sopra', sop_pos, 'distanza_sopra', sop_dist);
        end if;
      end if;
    end if;
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
    if s.modalita_squadre then
      r := r || jsonb_build_object('podio_squadre', public.quiz_classifica_squadre_json(s.id));
    end if;
  end if;
  return r;
end $function$;

-- ======================= IMPOSTAZIONE MODALITÀ DI GIOCO (estesa con 'copertina') =======================
create or replace function public.quiz_modalita_imposta(p_sessione uuid, p_modalita text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; m text;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  m := lower(btrim(coalesce(p_modalita, '')));
  if m not in ('classica', 'forzieri', 'torre', 'copertina') then
    raise exception 'Modalità di gioco non valida' using errcode = '22023';
  end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza', 'lobby') then
    raise exception 'La modalità di gioco si cambia prima dell''inizio' using errcode = '22023';
  end if;
  update public.quiz_sessioni set modalita_gioco = m, aggiornato_il = now() where id = s.id;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= REGIA (scopre 2 tessere su chiudi, svela tutto su concludi, azzera su rigioca) =======================
create or replace function public.quiz_regia(p_sessione uuid, p_azione text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; n int; ord jsonb;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  if p_azione = 'lobby' then
    if s.stato not in ('bozza','conclusa') then raise exception 'La lobby si apre solo da un quiz in preparazione o concluso' using errcode = '22023'; end if;
    if n = 0 then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
    if s.stato = 'conclusa' then
      delete from public.quiz_forzieri where sessione_id = s.id;
      delete from public.quiz_torre_carte where sessione_id = s.id;
      delete from public.quiz_torre_squadre where sessione_id = s.id;
      delete from public.quiz_copertina_tentativi where sessione_id = s.id;
      delete from public.quiz_risposte where sessione_id = s.id;
      update public.quiz_partecipanti
         set punteggio = 0, punti_bonus = 0, moltiplicatore_prossima = 1.00, scudo_attivo = false,
             scatole = 0, torre_serie = 0, torre_x2 = false, torre_ultimo_delta = 0, torre_ultimo_evento = '',
             risposte_giuste = 0
       where sessione_id = s.id;
      select jsonb_agg(g order by random()) into ord from generate_series(0, 15) g;
      update public.quiz_sessioni
         set copertina_scoperte = 0, copertina_elaborata_idx = -1,
             copertina_ordine = case when s.copertina_immagine is not null then ord else s.copertina_ordine end
       where id = s.id;
    end if;
    update public.quiz_sessioni
       set stato = 'lobby', domanda_corrente_idx = -1, domanda_aperta_il = null,
           torre_elaborata_idx = -1, aggiornato_il = now()
     where id = s.id;
  elsif p_azione = 'apri' then
    if s.stato <> 'lobby' then raise exception 'Si può aprire la prima domanda solo dalla lobby' using errcode = '22023'; end if;
    if s.modalita_gioco = 'copertina' and (s.copertina_immagine is null or s.copertina_corretta is null or jsonb_array_length(s.copertina_opzioni) <> 4) then
      raise exception 'Configura prima la Copertina Misteriosa (immagine e 4 opzioni A/B/C/D)' using errcode = '22023';
    end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = 0, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
  elsif p_azione = 'chiudi' then
    if s.stato <> 'domanda_aperta' then raise exception 'Nessuna domanda aperta' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'risposta_chiusa', aggiornato_il = now() where id = s.id;
    if s.modalita_gioco = 'torre' then
      perform public.quiz_torre_elabora_domanda(s.id);
    elsif s.modalita_gioco = 'copertina' then
      perform public.quiz_copertina_scopri_round(s.id);
    end if;
  elsif p_azione = 'classifica' then
    if s.stato <> 'risposta_chiusa' then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    if s.modalita_gioco = 'torre' then perform public.quiz_torre_risolvi_pendenti(s.id); end if;
    update public.quiz_sessioni set stato = 'classifica', aggiornato_il = now() where id = s.id;
  elsif p_azione = 'prossima' then
    if s.stato not in ('risposta_chiusa','classifica') then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    if s.domanda_corrente_idx + 1 >= n then raise exception 'Era l''ultima domanda: termina il quiz' using errcode = '22023'; end if;
    if s.modalita_gioco = 'torre' then perform public.quiz_torre_risolvi_pendenti(s.id); end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = domanda_corrente_idx + 1, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
  elsif p_azione = 'concludi' then
    if s.stato in ('bozza','conclusa') then raise exception 'Il quiz non è in corso' using errcode = '22023'; end if;
    if s.modalita_gioco = 'torre' then perform public.quiz_torre_risolvi_pendenti(s.id); end if;
    update public.quiz_sessioni
       set stato = 'conclusa',
           copertina_scoperte = case when s.modalita_gioco = 'copertina' then 16 else s.copertina_scoperte end,
           aggiornato_il = now()
     where id = s.id;
    if not s.exp_assegnata then
      -- EXP calcolata ESCLUSIVAMENTE sui punti base delle risposte giuste (p.punteggio), MAI sui bonus copertina.
      insert into public.quiz_xp_grant(sessione_id, member_id, xp)
      select s.id, r.member_id, least(50, 10 + least(30, 5 * r.risposte_giuste) + case r.pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end)
        from (select p.member_id, p.risposte_giuste, rank() over (order by p.punteggio desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r
      on conflict do nothing;
      update public.quiz_sessioni set exp_assegnata = true where id = s.id;
    end if;
  else
    raise exception 'Azione non valida' using errcode = '22023';
  end if;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_copertina_scopri_round(uuid) from public, anon, authenticated;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;

revoke all on function public.quiz_copertina_imposta(uuid, text, jsonb, int, text) from public, anon;
revoke all on function public.quiz_copertina_tenta(uuid, int) from public, anon;
revoke all on function public.quiz_modalita_imposta(uuid, text) from public, anon;
revoke all on function public.quiz_regia(uuid, text) from public, anon;

grant execute on function public.quiz_copertina_imposta(uuid, text, jsonb, int, text) to authenticated;
grant execute on function public.quiz_copertina_tenta(uuid, int) to authenticated;
grant execute on function public.quiz_modalita_imposta(uuid, text) to authenticated;
grant execute on function public.quiz_regia(uuid, text) to authenticated;

notify pgrst, 'reload schema';
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (18, '0018_quiz_modalita_copertina.sql', 'f51cc66676cbcb001b4de10473fabac6478ec7bdba310af3c67e07cf5eab95e9', 'installazione') on conflict (numero) do nothing;

-- ---- aggiornamento 0019 (stesso testo di supabase/aggiornamenti/0019_quiz_modalita_territori.sql) ----
-- 0019_quiz_modalita_territori.sql — v41.39.0
-- Modulo Quiz — Quarta modalità di gioco speciale: Conquista Territori (solo a squadre, 2–6 squadre).
--  1) Estende quiz_sessioni.modalita_gioco con 'territori' + colonna territori_elaborata_idx (idempotenza per domanda).
--  2) Tabelle quiz_territori_esagoni e quiz_territori_mosse (RLS attiva, nessun accesso diretto).
--  3) Plancia di 19 esagoni (raggio 2, coordinate assiali q,r) con adiacenze deterministiche (distanza cubica = 1)
--     e basi protette (non conquistabili) distribuite in modo equilibrato sul bordo per 2–6 squadre.
--  4) Alla chiusura di ogni domanda (esclusi sondaggi), solo la squadra con la percentuale più alta di risposte giuste
--     fa 1 mossa (a pari merito muovono tutte le squadre a pari; con 0 risposte giuste nessuna mossa).
--     Regola deterministica di scelta dell'esagono:
--       (1) adiacente libero -> conquista;
--       (2) adiacente avversario non-base e non fortificato -> conquista;
--       (3) un proprio esagono non-base non fortificato -> fortifica (fortezza), preferendo frontiera;
--       (4) adiacente avversario non-base fortificato -> breccia (toglie solo la fortificazione).
--     A parità di categoria: più vicino al centro (distanza cubica da 0,0), poi hex_id più basso.
--  5) Classifica squadre serata ordinata per territori (a parità decide il punteggio squadra).
--     I territori valgono SOLO per la classifica della serata: l'EXP resta legata esclusivamente alle risposte giuste.
-- Generico, nessun dato dell'associazione. Idempotente.

-- ======================= COLONNA E VINCOLO SU quiz_sessioni =======================
do $i$ begin
  if exists (select 1 from pg_constraint where conname = 'quiz_sessioni_modalita_gioco_chk' and conrelid = 'public.quiz_sessioni'::regclass) then
    alter table public.quiz_sessioni drop constraint quiz_sessioni_modalita_gioco_chk;
  end if;
  alter table public.quiz_sessioni add constraint quiz_sessioni_modalita_gioco_chk
    check (modalita_gioco in ('classica', 'forzieri', 'torre', 'copertina', 'territori'));
end $i$;

alter table public.quiz_sessioni add column if not exists territori_elaborata_idx integer not null default -1;

-- ======================= TABELLE CONQUISTA TERRITORI =======================
create table if not exists public.quiz_territori_esagoni (
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  hex_id integer not null,
  q integer not null,
  r integer not null,
  squadra_id text,
  e_base boolean not null default false,
  fortificato boolean not null default false,
  ultimo_idx integer not null default -1,
  ultimo_evento text not null default '',
  primary key (sessione_id, hex_id),
  constraint quiz_terr_hex_chk check (
    hex_id between 0 and 18
    and greatest(abs(q), abs(r), abs(q + r)) <= 2
    and (not e_base or squadra_id is not null)
    and (not fortificato or (squadra_id is not null and not e_base))
    and ultimo_evento in ('', 'conquista', 'fortifica', 'breccia')
  )
);
create index if not exists quiz_terr_hex_sq_idx on public.quiz_territori_esagoni (sessione_id, squadra_id);

create table if not exists public.quiz_territori_mosse (
  sessione_id uuid not null references public.quiz_sessioni(id) on delete cascade,
  domanda_idx integer not null,
  squadra_id text not null,
  azione text not null,
  hex_id integer,
  da_squadra_id text,
  perc_giuste numeric(5,2) not null default 0,
  giuste integer not null default 0,
  totale_squadra integer not null default 0,
  creato_il timestamptz not null default now(),
  primary key (sessione_id, domanda_idx, squadra_id),
  constraint quiz_terr_mosse_chk check (
    azione in ('conquista_libero', 'conquista_nemico', 'breccia', 'fortifica', 'nessuna')
    and (hex_id is null or hex_id between 0 and 18)
    and perc_giuste between 0 and 100
    and giuste >= 0 and totale_squadra >= 0
  )
);
create index if not exists quiz_terr_mosse_ses_idx on public.quiz_territori_mosse (sessione_id, domanda_idx);

alter table public.quiz_territori_esagoni enable row level security;
alter table public.quiz_territori_mosse enable row level security;
revoke all on table public.quiz_territori_esagoni from public, anon, authenticated;
revoke all on table public.quiz_territori_mosse from public, anon, authenticated;

-- ======================= HELPER INTERNO: INIZIALIZZA PLANCIA 19 ESAGONI =======================
create or replace function public.quiz_territori_inizializza(p_sessione uuid) returns void
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni;
  n_sq int;
  basi int[];
  i int;
  tid text;
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found or s.modalita_gioco <> 'territori' then return; end if;
  if not s.modalita_squadre or s.squadre is null or jsonb_typeof(s.squadre) <> 'array' then
    raise exception 'Conquista Territori funziona solo a squadre (2–6 squadre)' using errcode = '22023';
  end if;
  n_sq := jsonb_array_length(s.squadre);
  if n_sq < 2 or n_sq > 6 then
    raise exception 'Conquista Territori richiede da 2 a 6 squadre' using errcode = '22023';
  end if;

  if exists (select 1 from public.quiz_territori_esagoni where sessione_id = s.id) then
    return;
  end if;

  -- Plancia di 19 esagoni (raggio 2, coordinate assiali q,r):
  --  0: centro (0,0)
  --  1..6: anello interno
  --  7..18: anello esterno in senso orario
  insert into public.quiz_territori_esagoni(sessione_id, hex_id, q, r)
  values
    (s.id,  0,  0,  0),
    (s.id,  1,  1,  0), (s.id,  2,  1, -1), (s.id,  3,  0, -1),
    (s.id,  4, -1,  0), (s.id,  5, -1,  1), (s.id,  6,  0,  1),
    (s.id,  7,  2,  0), (s.id,  8,  2, -1), (s.id,  9,  2, -2),
    (s.id, 10,  1, -2), (s.id, 11,  0, -2), (s.id, 12, -1, -1),
    (s.id, 13, -2,  0), (s.id, 14, -2,  1), (s.id, 15, -2,  2),
    (s.id, 16, -1,  2), (s.id, 17,  0,  2), (s.id, 18,  1,  1)
  on conflict (sessione_id, hex_id) do nothing;

  -- Basi equilibrate sul bordo esterno (anello 7..18)
  basi := case n_sq
    when 2 then array[13, 7]
    when 3 then array[11, 7, 15]
    when 4 then array[13, 10, 7, 16]
    when 5 then array[7, 9, 12, 14, 17]
    else        array[7, 9, 11, 13, 15, 17]
  end;

  for i in 1..n_sq loop
    tid := s.squadre->(i - 1)->>'id';
    update public.quiz_territori_esagoni
       set squadra_id = tid, e_base = true, fortificato = false, ultimo_idx = -1, ultimo_evento = ''
     where sessione_id = s.id and hex_id = basi[i];
  end loop;
end $function$;

-- ======================= HELPER INTERNO: ELABORA ROUND CONQUISTA TERRITORI =======================
create or replace function public.quiz_territori_elabora_round(p_sessione uuid) returns void
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni;
  d public.quiz_sessione_domande;
  v_max_perc numeric(5,2) := 0;
  rec record;
  v_target int;
  v_old_sq text;
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found or s.modalita_gioco <> 'territori' then return; end if;
  if s.domanda_corrente_idx < 0 or s.territori_elaborata_idx = s.domanda_corrente_idx then return; end if;

  select * into d from public.quiz_sessione_domande
   where sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found or d.tipo = 'sondaggio' then
    update public.quiz_sessioni set territori_elaborata_idx = s.domanda_corrente_idx where id = s.id;
    return;
  end if;

  perform public.quiz_territori_inizializza(s.id);

  -- Calcola la percentuale massima di risposte giuste tra le squadre (solo chi ha > 0 risposte giuste)
  with sq as (
    select e->>'id' as squadra_id, ord::int as pos,
           count(p.user_id)::int as tot,
           count(qr.user_id) filter (where coalesce(qr.corretta, false))::int as giuste
      from jsonb_array_elements(s.squadre) with ordinality as x(e, ord)
      left join public.quiz_partecipanti p on p.sessione_id = s.id and p.squadra_id = e->>'id'
      left join public.quiz_risposte qr on qr.sessione_id = s.id and qr.domanda_id = d.id and qr.user_id = p.user_id
     group by e->>'id', ord
  ),
  calc as (
    select squadra_id, pos, tot, giuste,
           case when tot > 0 then round((giuste::numeric * 100.0) / tot::numeric, 2) else 0::numeric(5,2) end as perc
      from sq
  )
  select coalesce(max(perc) filter (where giuste > 0), 0) into v_max_perc from calc;

  if v_max_perc <= 0 then
    update public.quiz_sessioni set territori_elaborata_idx = s.domanda_corrente_idx where id = s.id;
    return;
  end if;

  -- Muovono tutte le squadre a pari merito con la percentuale massima (> 0), in ordine deterministico
  for rec in
    with sq as (
      select e->>'id' as squadra_id, ord::int as pos,
             count(p.user_id)::int as tot,
             count(qr.user_id) filter (where coalesce(qr.corretta, false))::int as giuste
        from jsonb_array_elements(s.squadre) with ordinality as x(e, ord)
        left join public.quiz_partecipanti p on p.sessione_id = s.id and p.squadra_id = e->>'id'
        left join public.quiz_risposte qr on qr.sessione_id = s.id and qr.domanda_id = d.id and qr.user_id = p.user_id
       group by e->>'id', ord
    ),
    calc as (
      select squadra_id, pos, tot, giuste,
             case when tot > 0 then round((giuste::numeric * 100.0) / tot::numeric, 2) else 0::numeric(5,2) end as perc
        from sq
    )
    select * from calc where giuste > 0 and perc = v_max_perc order by pos
  loop
    v_target := null;
    v_old_sq := null;

    -- Priorità 1: esagono adiacente LIBERO (più vicino al centro, poi hex_id più basso)
    select h.hex_id into v_target
      from public.quiz_territori_esagoni h
     where h.sessione_id = s.id and h.squadra_id is null
       and exists (
         select 1 from public.quiz_territori_esagoni mio
          where mio.sessione_id = s.id and mio.squadra_id = rec.squadra_id
            and greatest(abs(h.q - mio.q), abs(h.r - mio.r), abs((h.q + h.r) - (mio.q + mio.r))) = 1
       )
     order by greatest(abs(h.q), abs(h.r), abs(h.q + h.r)) asc, h.hex_id asc
     limit 1;

    if v_target is not null then
      update public.quiz_territori_esagoni
         set squadra_id = rec.squadra_id, fortificato = false,
             ultimo_idx = s.domanda_corrente_idx, ultimo_evento = 'conquista'
       where sessione_id = s.id and hex_id = v_target;
      insert into public.quiz_territori_mosse(sessione_id, domanda_idx, squadra_id, azione, hex_id, perc_giuste, giuste, totale_squadra)
      values (s.id, s.domanda_corrente_idx, rec.squadra_id, 'conquista_libero', v_target, rec.perc, rec.giuste, rec.tot)
      on conflict do nothing;
      continue;
    end if;

    -- Priorità 2: esagono adiacente AVVERSARIO NON-BASE e NON FORTIFICATO (più vicino al centro, poi hex_id più basso)
    select h.hex_id, h.squadra_id into v_target, v_old_sq
      from public.quiz_territori_esagoni h
     where h.sessione_id = s.id
       and h.squadra_id is not null and h.squadra_id <> rec.squadra_id
       and not h.e_base and not h.fortificato
       and exists (
         select 1 from public.quiz_territori_esagoni mio
          where mio.sessione_id = s.id and mio.squadra_id = rec.squadra_id
            and greatest(abs(h.q - mio.q), abs(h.r - mio.r), abs((h.q + h.r) - (mio.q + mio.r))) = 1
       )
     order by greatest(abs(h.q), abs(h.r), abs(h.q + h.r)) asc, h.hex_id asc
     limit 1;

    if v_target is not null then
      update public.quiz_territori_esagoni
         set squadra_id = rec.squadra_id, fortificato = false,
             ultimo_idx = s.domanda_corrente_idx, ultimo_evento = 'conquista'
       where sessione_id = s.id and hex_id = v_target;
      insert into public.quiz_territori_mosse(sessione_id, domanda_idx, squadra_id, azione, hex_id, da_squadra_id, perc_giuste, giuste, totale_squadra)
      values (s.id, s.domanda_corrente_idx, rec.squadra_id, 'conquista_nemico', v_target, v_old_sq, rec.perc, rec.giuste, rec.tot)
      on conflict do nothing;
      continue;
    end if;

    -- Priorità 3: se non può conquistare, FORTIFICA un proprio esagono non-base non fortificato
    -- (preferendo quelli di frontiera adiacenti a un nemico, poi più vicino al centro, poi hex_id più basso)
    select h.hex_id into v_target
      from public.quiz_territori_esagoni h
     where h.sessione_id = s.id
       and h.squadra_id = rec.squadra_id
       and not h.e_base and not h.fortificato
     order by
       exists (
         select 1 from public.quiz_territori_esagoni av
          where av.sessione_id = s.id and av.squadra_id is not null and av.squadra_id <> rec.squadra_id
            and greatest(abs(h.q - av.q), abs(h.r - av.r), abs((h.q + h.r) - (av.q + av.r))) = 1
       ) desc,
       greatest(abs(h.q), abs(h.r), abs(h.q + h.r)) asc,
       h.hex_id asc
     limit 1;

    if v_target is not null then
      update public.quiz_territori_esagoni
         set fortificato = true, ultimo_idx = s.domanda_corrente_idx, ultimo_evento = 'fortifica'
       where sessione_id = s.id and hex_id = v_target;
      insert into public.quiz_territori_mosse(sessione_id, domanda_idx, squadra_id, azione, hex_id, perc_giuste, giuste, totale_squadra)
      values (s.id, s.domanda_corrente_idx, rec.squadra_id, 'fortifica', v_target, rec.perc, rec.giuste, rec.tot)
      on conflict do nothing;
      continue;
    end if;

    -- Priorità 4: attacco a una FORTEZZA avversaria adiacente (non-base) -> toglie SOLO la fortificazione (breccia)
    select h.hex_id, h.squadra_id into v_target, v_old_sq
      from public.quiz_territori_esagoni h
     where h.sessione_id = s.id
       and h.squadra_id is not null and h.squadra_id <> rec.squadra_id
       and not h.e_base and h.fortificato
       and exists (
         select 1 from public.quiz_territori_esagoni mio
          where mio.sessione_id = s.id and mio.squadra_id = rec.squadra_id
            and greatest(abs(h.q - mio.q), abs(h.r - mio.r), abs((h.q + h.r) - (mio.q + mio.r))) = 1
       )
     order by greatest(abs(h.q), abs(h.r), abs(h.q + h.r)) asc, h.hex_id asc
     limit 1;

    if v_target is not null then
      update public.quiz_territori_esagoni
         set fortificato = false, ultimo_idx = s.domanda_corrente_idx, ultimo_evento = 'breccia'
       where sessione_id = s.id and hex_id = v_target;
      insert into public.quiz_territori_mosse(sessione_id, domanda_idx, squadra_id, azione, hex_id, da_squadra_id, perc_giuste, giuste, totale_squadra)
      values (s.id, s.domanda_corrente_idx, rec.squadra_id, 'breccia', v_target, v_old_sq, rec.perc, rec.giuste, rec.tot)
      on conflict do nothing;
      continue;
    end if;

    -- Caso limite (plancia completamente satura di basi e fortezze proprie)
    insert into public.quiz_territori_mosse(sessione_id, domanda_idx, squadra_id, azione, perc_giuste, giuste, totale_squadra)
    values (s.id, s.domanda_corrente_idx, rec.squadra_id, 'nessuna', rec.perc, rec.giuste, rec.tot)
    on conflict do nothing;
  end loop;

  update public.quiz_sessioni set territori_elaborata_idx = s.domanda_corrente_idx where id = s.id;
end $function$;

-- ======================= CLASSIFICA A SQUADRE (supporta Conquista Territori) =======================
create or replace function public.quiz_classifica_squadre_json(p_sessione uuid) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
           'pos', r.pos, 'id', r.id, 'nome', r.nome, 'colore', r.colore,
           'media', r.media, 'totale', r.totale,
           'punteggio', case when r.calcolo = 'somma' then r.totale else r.media end,
           'calcolo', r.calcolo,
           'n_giocatori', r.n,
           'scatole', r.scatole, 'scudo_attivo', r.scudo_attivo, 'x2_attivo', r.x2_attivo,
           'ultimo_delta', r.ultimo_delta, 'ultimo_evento', r.ultimo_evento,
           'territori', r.territori, 'fortezze', r.fortezze,
           'mia', r.id = (select p.squadra_id from public.quiz_partecipanti p where p.sessione_id = p_sessione and p.user_id = auth.uid()))
         order by r.pos, r.nome), '[]'::jsonb)
  from (select t.*,
          rank() over (
            order by
              case when t.mod = 'territori' then t.territori else 0 end desc,
              case when t.mod = 'torre' then t.scatole else 0 end desc,
              case when t.calcolo = 'somma' then t.totale else t.media end desc,
              case when t.calcolo = 'somma' then t.media else t.totale end desc
          ) pos
        from (
          select e->>'id' id, e->>'nome' nome, e->>'colore' colore, s.squadre_calcolo calcolo, s.modalita_gioco mod,
            count(p.user_id)::int n,
            coalesce(sum(greatest(0, p.punteggio + p.punti_bonus)), 0)::int totale,
            case when count(p.user_id) = 0 then 0 else round(avg(greatest(0, p.punteggio + p.punti_bonus)))::int end media,
            coalesce(ts.scatole, 0)::int scatole,
            coalesce(ts.scudo_attivo, false) scudo_attivo,
            coalesce(ts.x2_attivo, false) x2_attivo,
            coalesce(ts.ultimo_delta, 0)::int ultimo_delta,
            coalesce(ts.ultimo_evento, '') ultimo_evento,
            coalesce(th.territori, 0)::int territori,
            coalesce(th.fortezze, 0)::int fortezze
          from public.quiz_sessioni s cross join jsonb_array_elements(s.squadre) e
          left join public.quiz_partecipanti p on p.sessione_id = s.id and p.squadra_id = e->>'id'
          left join public.quiz_torre_squadre ts on ts.sessione_id = s.id and ts.squadra_id = e->>'id'
          left join (
            select sessione_id, squadra_id,
                   count(*)::int as territori,
                   count(*) filter (where fortificato)::int as fortezze
              from public.quiz_territori_esagoni
             where squadra_id is not null
             group by sessione_id, squadra_id
          ) th on th.sessione_id = s.id and th.squadra_id = e->>'id'
          where s.id = p_sessione
          group by e->>'id', e->>'nome', e->>'colore', s.squadre_calcolo, s.modalita_gioco,
                   ts.scatole, ts.scudo_attivo, ts.x2_attivo, ts.ultimo_delta, ts.ultimo_evento,
                   th.territori, th.fortezze) t) r
$function$;

-- ======================= STATO DEL QUIZ LIVE (aggiunge blocco territori) =======================
create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; ops jsonb; nrisp int; dist jsonb; uid uuid := auth.uid(); dj jsonb; vede boolean;
  mia_pos int; sop_pos int; sop_dist int; mio_serata int;
  mf public.quiz_forzieri; mf_json jsonb; fa_json jsonb; n_aventi int;
  mc public.quiz_torre_carte; mc_json jsonb; tc_json jsonb;
  cop_cfg boolean; cop_n int; cop_tess jsonb; cop_mio public.quiz_copertina_tentativi; cop_mio_json jsonb; cop_ind jsonb; cop_nt int; cop_ni int;
  terr_es jsonb; terr_lib int; terr_mos jsonb;
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  mio_serata := case when mio.user_id is not null then greatest(0, mio.punteggio + mio.punti_bonus) else 0 end;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'modalita_gioco', s.modalita_gioco,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', mio_serata,
    'miei_punti_base', coalesce(mio.punteggio, 0), 'miei_punti_bonus', coalesce(mio.punti_bonus, 0),
    'moltiplicatore_prossima', coalesce(mio.moltiplicatore_prossima, 1.00),
    'scudo_attivo', coalesce(mio.scudo_attivo, false),
    'mie_scatole', coalesce(mio.scatole, 0), 'mia_serie_torre', coalesce(mio.torre_serie, 0),
    'mio_x2_torre', coalesce(mio.torre_x2, false),
    'mio_torre_delta', coalesce(mio.torre_ultimo_delta, 0), 'mio_torre_evento', coalesce(mio.torre_ultimo_evento, ''),
    'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata,
    'modalita_squadre', s.modalita_squadre, 'squadre_calcolo', s.squadre_calcolo, 'modalita_precisione', s.modalita_precisione);
  if s.modalita_squadre then
    r := r || jsonb_build_object('squadre', s.squadre, 'mia_squadra', mio.squadra_id);
  end if;
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((
      select jsonb_agg(
        jsonb_build_object('nome', p.nome, 'member_id', p.member_id,
          'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end)
        || case when s.modalita_squadre then jsonb_build_object('squadra_id', p.squadra_id) else '{}'::jsonb end
        order by p.entrato_il)
      from public.quiz_partecipanti p
      left join public.members m on m.id = p.member_id
      where p.sessione_id = s.id), '[]'::jsonb));
  end if;

  if s.modalita_gioco = 'copertina' then
    cop_cfg := (s.copertina_immagine is not null and s.copertina_corretta is not null and jsonb_array_length(s.copertina_opzioni) = 4);
    cop_n := case when s.stato = 'conclusa' then 16 else least(16, greatest(0, s.copertina_scoperte)) end;
    if cop_n = 16 then
      select jsonb_agg(g) into cop_tess from generate_series(0, 15) g;
    elsif cop_n > 0 and jsonb_typeof(s.copertina_ordine) = 'array' then
      select coalesce(jsonb_agg((e #>> '{}')::int), '[]'::jsonb) into cop_tess
        from jsonb_array_elements(s.copertina_ordine) with ordinality x(e, pos)
       where x.pos <= cop_n;
    else
      cop_tess := '[]'::jsonb;
    end if;
    select * into cop_mio from public.quiz_copertina_tentativi
     where sessione_id = s.id and partecipante_id = uid;
    if found then
      cop_mio_json := jsonb_build_object('domanda_idx', cop_mio.domanda_idx, 'scelta', cop_mio.scelta,
        'corretta', cop_mio.corretta, 'punti_assegnati', cop_mio.punti_assegnati, 'tessere_coperte', cop_mio.tessere_coperte);
    else
      cop_mio_json := null;
    end if;
    select count(*)::int, count(*) filter (where corretta)::int into cop_nt, cop_ni
      from public.quiz_copertina_tentativi where sessione_id = s.id;
    if s.stato = 'conclusa' then
      select coalesce(jsonb_agg(jsonb_build_object(
               'nome', p.nome,
               'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end,
               'domanda_idx', ct.domanda_idx, 'corretta', ct.corretta,
               'punti_assegnati', ct.punti_assegnati, 'tessere_coperte', ct.tessere_coperte
             ) order by ct.corretta desc, ct.punti_assegnati desc, ct.creato_il asc), '[]'::jsonb) into cop_ind
        from public.quiz_copertina_tentativi ct
        join public.quiz_partecipanti p on p.sessione_id = ct.sessione_id and p.user_id = ct.partecipante_id
        left join public.members m on m.id = p.member_id
       where ct.sessione_id = s.id;
    else
      cop_ind := '[]'::jsonb;
    end if;
    r := r || jsonb_build_object('copertina', jsonb_build_object(
      'configurata', cop_cfg,
      'domanda', s.copertina_domanda,
      'opzioni', s.copertina_opzioni,
      -- SICUREZZA: immagine MAI esposta ai telefoni prima di conclusa; corretta MAI esposta durante la partita
      'immagine', case when p_staff or s.stato = 'conclusa' then s.copertina_immagine else null end,
      'corretta', case when s.stato = 'conclusa' or (p_staff and s.stato in ('bozza','lobby')) then s.copertina_corretta else null end,
      'tessere_scoperte', coalesce(cop_tess, '[]'::jsonb),
      'n_scoperte', cop_n,
      'n_coperte', greatest(0, 16 - cop_n),
      'punti_potenziali', 100 * greatest(1, 16 - cop_n),
      'mio_tentativo', cop_mio_json,
      'puo_tentare', (mio.user_id is not null and cop_cfg and s.stato in ('risposta_chiusa','classifica') and cop_mio_json is null),
      'n_tentativi', coalesce(cop_nt, 0),
      'n_indovinati', coalesce(cop_ni, 0),
      'risultati_finali', cop_ind));
  end if;

  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa') then
    select * into d from public.quiz_sessione_domande sd where sd.sessione_id = s.id and sd.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      vede := chiusa or p_staff;
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      ops := d.opzioni;
      if d.tipo = 'ordine' and not vede and ordine is not null then
        select jsonb_agg(d.opzioni -> (e #>> '{}')::int order by n.pos) into ops from jsonb_array_elements(ordine) with ordinality n(e, pos);
        select jsonb_agg(g - 1 order by g) into ordine from generate_series(1, jsonb_array_length(d.opzioni)) g;
      end if;
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      dj := jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', coalesce(ops, d.opzioni),
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'secondi_guida', d.secondi_guida, 'scommessa', d.scommessa,
        'ordine_opzioni', case when d.tipo in ('scelta_multipla','multipla_tutti','immagine_svelamento','sondaggio') then ordine else null end,
        'config', case when vede then d.config
                       when d.tipo = 'stima' then jsonb_build_object('min', d.config->'min', 'max', d.config->'max', 'unita', coalesce(d.config->'unita','""'::jsonb))
                       else '{}'::jsonb end,
        'n_risposte', nrisp,
        'mia_risposta', case when mia.user_id is not null then mia.risposta else null end,
        'mia_scommessa', case when mia.user_id is not null then mia.scommessa else null end);
      if vede then
        dj := dj || jsonb_build_object('corrette', d.corrette);
      end if;
      if chiusa then
        if d.tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio') then
          select coalesce(jsonb_agg(coalesce(cnt.c, 0) order by g.i), '[]'::jsonb) into dist
            from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
            left join (select (e #>> '{}')::int idx, count(*)::int c from public.quiz_risposte qr, jsonb_array_elements(qr.risposta) e
                        where qr.sessione_id = s.id and qr.domanda_id = d.id group by 1) cnt on cnt.idx = g.i;
          dj := dj || jsonb_build_object('distribuzione', dist);
        elsif d.tipo = 'pin' then
          select coalesce(jsonb_agg(jsonb_build_object('x', (qr.risposta->>'x')::numeric, 'y', (qr.risposta->>'y')::numeric, 'ok', qr.corretta)), '[]'::jsonb) into dist
            from public.quiz_risposte qr where qr.sessione_id = s.id and qr.domanda_id = d.id;
          dj := dj || jsonb_build_object('risposte_pin', dist);
        elsif d.tipo = 'stima' then
          select coalesce(jsonb_agg((qr.risposta->>'valore')::numeric order by (qr.risposta->>'valore')::numeric), '[]'::jsonb) into dist
            from public.quiz_risposte qr where qr.sessione_id = s.id and qr.domanda_id = d.id;
          dj := dj || jsonb_build_object('risposte_stima', dist);
        elsif d.tipo = 'ordine' then
          select jsonb_build_object('perfette', count(*) filter (where qr.corretta), 'totale', count(*)) into dist
            from public.quiz_risposte qr where qr.sessione_id = s.id and qr.domanda_id = d.id;
          dj := dj || jsonb_build_object('risposte_ordine', dist);
        end if;
        if mia.user_id is not null then
          dj := dj || jsonb_build_object('mia_corretta', mia.corretta, 'miei_punti', mia.punti);
        end if;

        if s.modalita_gioco = 'forzieri' and d.tipo <> 'sondaggio' then
          select * into mf from public.quiz_forzieri
           where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and partecipante_id = uid;
          if found then
            mf_json := jsonb_build_object('scelta', mf.scelta, 'effetto', mf.effetto, 'punti_delta', mf.punti_delta,
              'bersaglio_nome', mf.bersaglio_nome, 'bloccato_da_scudo', mf.bloccato_da_scudo, 'dettaglio', mf.dettaglio);
          else
            mf_json := null;
          end if;
          select count(*)::int into n_aventi from public.quiz_risposte rr
           where rr.sessione_id = s.id and rr.domanda_id = d.id and (coalesce(rr.corretta, false) or coalesce(rr.punti, 0) > 0);
          select coalesce(jsonb_agg(jsonb_build_object(
                   'nome', p.nome,
                   'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end,
                   'effetto', f.effetto, 'punti_delta', f.punti_delta,
                   'bersaglio_nome', f.bersaglio_nome, 'bloccato_da_scudo', f.bloccato_da_scudo,
                   'dettaglio', f.dettaglio, 'io', f.partecipante_id = uid
                 ) order by f.creato_il desc), '[]'::jsonb) into fa_json
            from public.quiz_forzieri f
            join public.quiz_partecipanti p on p.sessione_id = f.sessione_id and p.user_id = f.partecipante_id
            left join public.members m on m.id = p.member_id
           where f.sessione_id = s.id and f.domanda_idx = s.domanda_corrente_idx;
          r := r || jsonb_build_object(
            'mio_forziere', mf_json,
            'puo_aprire_forziere', (mio.user_id is not null and mia.user_id is not null
              and (coalesce(mia.corretta, false) or coalesce(mia.punti, 0) > 0) and mf_json is null),
            'forzieri_aperti', fa_json,
            'n_aventi_diritto_forziere', coalesce(n_aventi, 0));
        elsif s.modalita_gioco = 'torre' and d.tipo <> 'sondaggio' then
          select * into mc from public.quiz_torre_carte
           where sessione_id = s.id and domanda_idx = s.domanda_corrente_idx and sceglitore_id = uid
           limit 1;
          if found then
            mc_json := jsonb_build_object('carta', mc.carta, 'dettaglio', mc.dettaglio,
              'bersaglio_nome', mc.bersaglio_nome, 'bloccato_da_scudo', mc.bloccato_da_scudo,
              'auto_scelta', mc.auto_scelta, 'soggetto_tipo', mc.soggetto_tipo);
          else
            mc_json := null;
          end if;
          select coalesce(jsonb_agg(jsonb_build_object(
                   'nome', p.nome,
                   'avatar', case when m.avatar is not null and public.rc_avatar_ok(m.avatar) then m.avatar else null end,
                   'carta', c.carta, 'dettaglio', c.dettaglio, 'bersaglio_nome', c.bersaglio_nome,
                   'bloccato_da_scudo', c.bloccato_da_scudo, 'soggetto_tipo', c.soggetto_tipo
                 ) order by c.scelta_il desc), '[]'::jsonb) into tc_json
            from public.quiz_torre_carte c
            join public.quiz_partecipanti p on p.sessione_id = c.sessione_id and p.user_id = c.sceglitore_id
            left join public.members m on m.id = p.member_id
           where c.sessione_id = s.id and c.domanda_idx = s.domanda_corrente_idx and c.carta is not null;
          r := r || jsonb_build_object(
            'mia_carta_torre', mc_json,
            'puo_scegliere_carta_torre', (mc_json is not null and mc.carta is null),
            'torre_carte_round', tc_json);
        end if;
      end if;
      r := r || jsonb_build_object('domanda', dj);
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if s.modalita_gioco = 'territori' then
    select coalesce(jsonb_agg(jsonb_build_object(
             'id', h.hex_id, 'q', h.q, 'r', h.r,
             'squadra_id', h.squadra_id, 'e_base', h.e_base, 'fortificato', h.fortificato,
             'ultimo_idx', h.ultimo_idx, 'ultimo_evento', h.ultimo_evento
           ) order by h.hex_id), '[]'::jsonb),
           count(*) filter (where h.squadra_id is null)::int
      into terr_es, terr_lib
      from public.quiz_territori_esagoni h
     where h.sessione_id = s.id;
    select coalesce(jsonb_agg(jsonb_build_object(
             'squadra_id', tm.squadra_id,
             'squadra_nome', coalesce((select e->>'nome' from jsonb_array_elements(s.squadre) e where e->>'id' = tm.squadra_id limit 1), tm.squadra_id),
             'colore', coalesce((select e->>'colore' from jsonb_array_elements(s.squadre) e where e->>'id' = tm.squadra_id limit 1), '#888888'),
             'azione', tm.azione, 'hex_id', tm.hex_id, 'da_squadra_id', tm.da_squadra_id,
             'perc_giuste', tm.perc_giuste, 'giuste', tm.giuste, 'totale_squadra', tm.totale_squadra
           ) order by tm.creato_il, tm.squadra_id), '[]'::jsonb)
      into terr_mos
      from public.quiz_territori_mosse tm
     where tm.sessione_id = s.id and tm.domanda_idx = s.domanda_corrente_idx;
    r := r || jsonb_build_object('territori', jsonb_build_object(
      'esagoni', coalesce(terr_es, '[]'::jsonb),
      'liberi', coalesce(terr_lib, 0),
      'mosse_round', coalesce(terr_mos, '[]'::jsonb),
      'elaborata_idx', s.territori_elaborata_idx));
  end if;
  if s.modalita_squadre and (s.stato in ('classifica','conclusa') or p_staff or (s.modalita_gioco = 'territori' and s.stato = 'risposta_chiusa')) then
    r := r || jsonb_build_object('classifica_squadre', public.quiz_classifica_squadre_json(s.id));
  end if;
  if mio.user_id is not null and s.stato in ('risposta_chiusa','classifica','conclusa') then
    if s.modalita_gioco = 'torre' then
      select count(*) + 1 into mia_pos from public.quiz_partecipanti p where p.sessione_id = s.id
        and (p.scatole > mio.scatole
             or (p.scatole = mio.scatole and greatest(0, p.punteggio + p.punti_bonus) > mio_serata)
             or (p.scatole = mio.scatole and greatest(0, p.punteggio + p.punti_bonus) = mio_serata and p.risposte_giuste > mio.risposte_giuste));
      r := r || jsonb_build_object('mia_posizione', mia_pos);
      if mia_pos > 1 then
        select r2.pos, greatest(0, r2.sc - mio.scatole) into sop_pos, sop_dist
          from (select p.scatole as sc, greatest(0, p.punteggio + p.punti_bonus) as ps,
                  rank() over (order by p.scatole desc, greatest(0, p.punteggio + p.punti_bonus) desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r2
         where r2.pos < mia_pos
         order by r2.pos desc, r2.sc asc, r2.ps asc
         limit 1;
        if found then
          r := r || jsonb_build_object('posto_sopra', sop_pos, 'distanza_sopra', sop_dist);
        end if;
      end if;
    else
      select count(*) + 1 into mia_pos from public.quiz_partecipanti p where p.sessione_id = s.id
        and (greatest(0, p.punteggio + p.punti_bonus) > mio_serata
             or (greatest(0, p.punteggio + p.punti_bonus) = mio_serata and p.risposte_giuste > mio.risposte_giuste));
      r := r || jsonb_build_object('mia_posizione', mia_pos);
      if mia_pos > 1 then
        select r2.pos, greatest(0, r2.ps - mio_serata) into sop_pos, sop_dist
          from (select greatest(0, p.punteggio + p.punti_bonus) as ps, p.risposte_giuste,
                  rank() over (order by greatest(0, p.punteggio + p.punti_bonus) desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r2
         where r2.pos < mia_pos
         order by r2.pos desc, r2.ps asc
         limit 1;
        if found then
          r := r || jsonb_build_object('posto_sopra', sop_pos, 'distanza_sopra', sop_dist);
        end if;
      end if;
    end if;
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
    if s.modalita_squadre then
      r := r || jsonb_build_object('podio_squadre', public.quiz_classifica_squadre_json(s.id));
    end if;
  end if;
  return r;
end $function$;

-- ======================= IMPOSTAZIONE MODALITÀ DI GIOCO (estesa con 'territori', solo a squadre) =======================
create or replace function public.quiz_modalita_imposta(p_sessione uuid, p_modalita text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; m text;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  m := lower(btrim(coalesce(p_modalita, '')));
  if m not in ('classica', 'forzieri', 'torre', 'copertina', 'territori') then
    raise exception 'Modalità di gioco non valida' using errcode = '22023';
  end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza', 'lobby') then
    raise exception 'La modalità di gioco si cambia prima dell''inizio' using errcode = '22023';
  end if;
  if m = 'territori' and (not s.modalita_squadre or s.squadre is null or jsonb_typeof(s.squadre) <> 'array' or jsonb_array_length(s.squadre) < 2) then
    raise exception 'Conquista Territori funziona solo a squadre: attiva prima la Modalità Squadre (2–6 squadre)' using errcode = '22023';
  end if;
  update public.quiz_sessioni set modalita_gioco = m, aggiornato_il = now() where id = s.id;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= IMPOSTA SQUADRE (riporta a classica se si disattivano le squadre in Conquista Territori) =======================
create or replace function public.quiz_squadre_imposta(
  p_sessione uuid, p_attiva boolean, p_squadre jsonb default null, p_calcolo text default null
) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; sq jsonb := '[]'::jsonb; v jsonb; sid text; nm text; col text; ids text[] := '{}';
  calc text;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza','lobby') then raise exception 'Le squadre si impostano solo prima di iniziare il quiz' using errcode = '22023'; end if;
  if p_calcolo is null or btrim(p_calcolo) = '' then
    calc := coalesce(s.squadre_calcolo, 'media');
  else
    calc := lower(btrim(p_calcolo));
    if calc not in ('media', 'somma') then
      raise exception 'Calcolo squadre non valido' using errcode = '22023';
    end if;
  end if;
  if p_squadre is null or jsonb_typeof(p_squadre) = 'null' then
    sq := case when jsonb_array_length(s.squadre) > 0 then s.squadre else public.quiz_squadre_default() end;
  else
    if jsonb_typeof(p_squadre) <> 'array' or jsonb_array_length(p_squadre) < 2 or jsonb_array_length(p_squadre) > 6 then
      raise exception 'Servono da 2 a 6 squadre' using errcode = '22023';
    end if;
    for v in select * from jsonb_array_elements(p_squadre) loop
      if jsonb_typeof(v) <> 'object' then raise exception 'Squadra non valida' using errcode = '22023'; end if;
      sid := lower(btrim(coalesce(v->>'id', '')));
      nm := btrim(regexp_replace(coalesce(v->>'nome', ''), '\s+', ' ', 'g'));
      col := btrim(coalesce(v->>'colore', ''));
      if sid !~ '^[a-z0-9_-]{1,20}$' or sid = any(ids) then raise exception 'Squadra non valida' using errcode = '22023'; end if;
      if nm = '' or char_length(nm) > 24 or not public.txt_ok(nm, 24) or nm ~ '[<>]' then
        raise exception 'Nome della squadra mancante o troppo lungo (massimo 24 caratteri)' using errcode = '22023';
      end if;
      if col !~ '^#[0-9A-Fa-f]{6}$' then raise exception 'Colore della squadra non valido' using errcode = '22023'; end if;
      ids := ids || sid;
      sq := sq || jsonb_build_array(jsonb_build_object('id', sid, 'nome', nm, 'colore', col));
    end loop;
  end if;
  update public.quiz_sessioni
     set modalita_squadre = coalesce(p_attiva, false),
         squadre = case when coalesce(p_attiva, false) then sq else s.squadre end,
         squadre_calcolo = calc,
         modalita_gioco = case when not coalesce(p_attiva, false) and s.modalita_gioco = 'territori' then 'classica' else s.modalita_gioco end,
         aggiornato_il = now()
   where id = s.id;
  update public.quiz_partecipanti p set squadra_id = null where p.sessione_id = s.id and p.squadra_id is not null
    and not exists (select 1 from jsonb_array_elements(sq) e where e->>'id' = p.squadra_id);
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= REGIA (inizializza plancia su apri, muove su chiudi, azzera su rigioca) =======================
create or replace function public.quiz_regia(p_sessione uuid, p_azione text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; n int; ord jsonb;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  if p_azione = 'lobby' then
    if s.stato not in ('bozza','conclusa') then raise exception 'La lobby si apre solo da un quiz in preparazione o concluso' using errcode = '22023'; end if;
    if n = 0 then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
    if s.stato = 'conclusa' then
      delete from public.quiz_forzieri where sessione_id = s.id;
      delete from public.quiz_torre_carte where sessione_id = s.id;
      delete from public.quiz_torre_squadre where sessione_id = s.id;
      delete from public.quiz_copertina_tentativi where sessione_id = s.id;
      delete from public.quiz_territori_esagoni where sessione_id = s.id;
      delete from public.quiz_territori_mosse where sessione_id = s.id;
      delete from public.quiz_risposte where sessione_id = s.id;
      update public.quiz_partecipanti
         set punteggio = 0, punti_bonus = 0, moltiplicatore_prossima = 1.00, scudo_attivo = false,
             scatole = 0, torre_serie = 0, torre_x2 = false, torre_ultimo_delta = 0, torre_ultimo_evento = '',
             risposte_giuste = 0
       where sessione_id = s.id;
      select jsonb_agg(g order by random()) into ord from generate_series(0, 15) g;
      update public.quiz_sessioni
         set copertina_scoperte = 0, copertina_elaborata_idx = -1,
             territori_elaborata_idx = -1,
             copertina_ordine = case when s.copertina_immagine is not null then ord else s.copertina_ordine end
       where id = s.id;
    end if;
    update public.quiz_sessioni
       set stato = 'lobby', domanda_corrente_idx = -1, domanda_aperta_il = null,
           torre_elaborata_idx = -1, territori_elaborata_idx = -1, aggiornato_il = now()
     where id = s.id;
  elsif p_azione = 'apri' then
    if s.stato <> 'lobby' then raise exception 'Si può aprire la prima domanda solo dalla lobby' using errcode = '22023'; end if;
    if s.modalita_gioco = 'copertina' and (s.copertina_immagine is null or s.copertina_corretta is null or jsonb_array_length(s.copertina_opzioni) <> 4) then
      raise exception 'Configura prima la Copertina Misteriosa (immagine e 4 opzioni A/B/C/D)' using errcode = '22023';
    end if;
    if s.modalita_gioco = 'territori' and (not s.modalita_squadre or s.squadre is null or jsonb_typeof(s.squadre) <> 'array' or jsonb_array_length(s.squadre) < 2) then
      raise exception 'Conquista Territori funziona solo a squadre (2–6 squadre)' using errcode = '22023';
    end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = 0, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
    if s.modalita_gioco = 'territori' then
      delete from public.quiz_territori_esagoni where sessione_id = s.id;
      delete from public.quiz_territori_mosse where sessione_id = s.id;
      perform public.quiz_territori_inizializza(s.id);
    end if;
  elsif p_azione = 'chiudi' then
    if s.stato <> 'domanda_aperta' then raise exception 'Nessuna domanda aperta' using errcode = '22023'; end if;
    update public.quiz_sessioni set stato = 'risposta_chiusa', aggiornato_il = now() where id = s.id;
    if s.modalita_gioco = 'torre' then
      perform public.quiz_torre_elabora_domanda(s.id);
    elsif s.modalita_gioco = 'copertina' then
      perform public.quiz_copertina_scopri_round(s.id);
    elsif s.modalita_gioco = 'territori' then
      perform public.quiz_territori_elabora_round(s.id);
    end if;
  elsif p_azione = 'classifica' then
    if s.stato <> 'risposta_chiusa' then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    if s.modalita_gioco = 'torre' then perform public.quiz_torre_risolvi_pendenti(s.id); end if;
    update public.quiz_sessioni set stato = 'classifica', aggiornato_il = now() where id = s.id;
  elsif p_azione = 'prossima' then
    if s.stato not in ('risposta_chiusa','classifica') then raise exception 'Prima chiudi la domanda' using errcode = '22023'; end if;
    if s.domanda_corrente_idx + 1 >= n then raise exception 'Era l''ultima domanda: termina il quiz' using errcode = '22023'; end if;
    if s.modalita_gioco = 'torre' then perform public.quiz_torre_risolvi_pendenti(s.id); end if;
    update public.quiz_sessioni set stato = 'domanda_aperta', domanda_corrente_idx = domanda_corrente_idx + 1, domanda_aperta_il = clock_timestamp(), aggiornato_il = now() where id = s.id;
  elsif p_azione = 'concludi' then
    if s.stato in ('bozza','conclusa') then raise exception 'Il quiz non è in corso' using errcode = '22023'; end if;
    if s.modalita_gioco = 'torre' then perform public.quiz_torre_risolvi_pendenti(s.id); end if;
    update public.quiz_sessioni
       set stato = 'conclusa',
           copertina_scoperte = case when s.modalita_gioco = 'copertina' then 16 else s.copertina_scoperte end,
           aggiornato_il = now()
     where id = s.id;
    if not s.exp_assegnata then
      -- EXP calcolata ESCLUSIVAMENTE sui punti base delle risposte giuste (p.punteggio), MAI sui territori.
      insert into public.quiz_xp_grant(sessione_id, member_id, xp)
      select s.id, r.member_id, least(50, 10 + least(30, 5 * r.risposte_giuste) + case r.pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end)
        from (select p.member_id, p.risposte_giuste, rank() over (order by p.punteggio desc, p.risposte_giuste desc) pos
                from public.quiz_partecipanti p where p.sessione_id = s.id) r
      on conflict do nothing;
      update public.quiz_sessioni set exp_assegnata = true where id = s.id;
    end if;
  else
    raise exception 'Azione non valida' using errcode = '22023';
  end if;
  return public.quiz_stato_json(s.id, true);
end $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_territori_inizializza(uuid) from public, anon, authenticated;
revoke all on function public.quiz_territori_elabora_round(uuid) from public, anon, authenticated;
revoke all on function public.quiz_classifica_squadre_json(uuid) from public, anon, authenticated;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;

revoke all on function public.quiz_modalita_imposta(uuid, text) from public, anon;
revoke all on function public.quiz_squadre_imposta(uuid, boolean, jsonb, text) from public, anon;
revoke all on function public.quiz_regia(uuid, text) from public, anon;

grant execute on function public.quiz_modalita_imposta(uuid, text) to authenticated;
grant execute on function public.quiz_squadre_imposta(uuid, boolean, jsonb, text) to authenticated;
grant execute on function public.quiz_regia(uuid, text) to authenticated;

notify pgrst, 'reload schema';
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (19, '0019_quiz_modalita_territori.sql', '3d58de7f7cfc5302b88293d640c994010e9d8d59397aa00758b80807fbfcde1f', 'installazione') on conflict (numero) do nothing;

-- fine schema
