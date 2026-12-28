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
