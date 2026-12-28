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
