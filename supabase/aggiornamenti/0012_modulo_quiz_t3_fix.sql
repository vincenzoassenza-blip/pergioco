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
