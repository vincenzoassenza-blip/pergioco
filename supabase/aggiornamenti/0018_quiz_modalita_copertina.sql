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
