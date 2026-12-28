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
