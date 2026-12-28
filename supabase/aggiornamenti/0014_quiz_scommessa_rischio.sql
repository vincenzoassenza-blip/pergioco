-- 0014_quiz_scommessa_rischio.sql — v41.34.3
-- Modulo Quiz: Scommessa a 3 livelli con rischio crescente (regola approvata), per le domande con scommessa = true.
--  - Prudente (basso): se la risposta vale punti → 0,5× punti; se sbagli del tutto (0 punti) → 0 (nessuna penalità);
--  - Normale:          se la risposta vale punti → 1× punti;   se sbagli del tutto (0 punti) → −25% dei punti base (1000), × punti doppi (es. −250 / −500);
--  - Alto:             se la risposta vale punti → 2× punti;   se sbagli del tutto (0 punti) → −75% dei punti base (1000), × punti doppi (es. −750 / −1500).
-- Il punteggio totale del giocatore non scende mai sotto zero (greatest(0, …) già presente in quiz_rispondi e quiz_async_rispondi).
-- Vale per i quiz live (quiz_rispondi) e per i quiz settimanali (quiz_async_rispondi), che calcolano i punti con quiz_punti_calc.
-- Generico, nessun dato dell'associazione. Idempotente.

-- punti di una risposta: base da 1000 (subito) a 500 (allo scadere del tempo guida) × quota × punti doppi × scommessa.
-- Scommessa sbagliata del tutto (quota 0): Prudente 0, Normale −25%, Alto −75% dei punti base della domanda (1000 × punti doppi).
create or replace function public.quiz_punti_calc(p_quota numeric, p_ms integer, p_secondi integer, p_doppi boolean, p_scommessa text) returns integer
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare base numeric; m numeric := 1;
begin
  base := round(1000 - 500 * least(1, greatest(0, coalesce(p_ms, 0)) / (greatest(1, coalesce(p_secondi, 20)) * 1000.0)));
  if p_scommessa = 'basso' then m := 0.5; elsif p_scommessa = 'alto' then m := 2; end if;
  if coalesce(p_quota, 0) > 0 then
    return round(base * p_quota * case when p_doppi then 2 else 1 end * m);
  end if;
  -- 0014: penalità solo se la domanda ha la scommessa (p_scommessa non nullo) e la risposta è sbagliata del tutto
  if p_scommessa = 'normale' then return -round(1000 * 0.25 * case when p_doppi then 2 else 1 end); end if;
  if p_scommessa = 'alto' then return -round(1000 * 0.75 * case when p_doppi then 2 else 1 end); end if;
  return 0;
end $function$;

revoke all on function public.quiz_punti_calc(numeric, integer, integer, boolean, text) from public, anon, authenticated;

notify pgrst, 'reload schema';
