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
