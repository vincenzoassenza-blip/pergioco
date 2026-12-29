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
