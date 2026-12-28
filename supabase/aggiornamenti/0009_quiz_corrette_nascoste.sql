-- 0009_quiz_corrette_nascoste.sql — v41.32.0
-- Correzione: in quiz_stato_json la chiave «corrette» veniva mandata anche al giocatore mentre la domanda era aperta
-- (con valore null, quindi senza rivelare la risposta, ma la chiave non deve esserci). Ora la chiave compare solo
-- a domanda chiusa oppure per lo staff. Il resto della funzione è identico alla 0008.
-- Generico, idempotente.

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
    select * into d from public.quiz_sessione_domande where sessione_id = s.id and quiz_sessione_domande.ordine = s.domanda_corrente_idx;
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
        'mia_risposta', mia.risposta, 'mia_corretta', case when chiusa then mia.corretta end, 'miei_punti', case when chiusa then mia.punti end)
        -- la risposta giusta compare solo a domanda chiusa o per lo staff (prima la chiave c'era, con valore null)
        || case when chiusa or p_staff then jsonb_build_object('corrette', d.corrette) else '{}'::jsonb end);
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
