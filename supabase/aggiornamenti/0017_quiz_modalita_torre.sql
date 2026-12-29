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
