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
