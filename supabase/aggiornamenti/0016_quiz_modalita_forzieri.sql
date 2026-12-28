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
