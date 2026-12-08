-- v41.24 (SOLO TEST finché Vincenzo non dà il via) — «Nome C.» anche lato server (versione B grafica)
-- Idempotente e SOLO ADDITIVA: non cambia tabelle, RLS né permessi esistenti, quindi la versione A continua a funzionare uguale.
-- Nuova funzione members_directory(): stesso elenco soci che la B leggeva dalla tabella members, ma
--   * staff (amministratori e moderatori): cognome intero, come prima;
--   * socio: cognome intero solo per la propria scheda (se ha accettato l'informativa), per gli altri «R.» (iniziale + punto);
--   * se due soci hanno lo stesso nome e la stessa iniziale, si aggiungono lettere finché si distinguono («Giuseppe Ru.» / «Giuseppe Ri.»),
--     con la stessa regola di nomeC() nell'app; se non bastano nemmeno tutte le lettere (nome e cognome uguali) resta il cognome intero.
-- Backup obbligatorio prima di applicarla.
create or replace function public.members_directory()
returns table(id text, nome text, cognome text, soprannome text, active boolean, sospeso boolean, created_at timestamptz,
              user_id uuid, avatar text, color text, fav_game_id text, stats_pubbliche boolean, photo_url text)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_column
declare v_staff boolean; v_ok boolean;
begin
  if auth.uid() is null then raise exception 'Accesso richiesto' using errcode = '42501'; end if;
  if not public.can_read_app() then raise exception 'Account disattivato' using errcode = '42501'; end if;
  v_staff := public.is_staff();
  v_ok := public.privacy_is_ok();
  return query
  with b as (
    select m.id, m.nome, m.cognome, m.soprannome, m.active, m.sospeso, m.created_at, m.user_id, m.avatar, m.color,
           m.fav_game_id, m.stats_pubbliche, m.photo_url,
           nullif(btrim(m.cognome), '') as c, lower(btrim(coalesce(m.nome, ''))) as n
      from public.members m),
  k as (
    select x.id,
           coalesce((select min(g) from generate_series(1, char_length(x.c)) g
                      where not exists (select 1 from b o
                                         where o.id <> x.id and o.n = x.n and o.c is not null
                                           and lower(left(o.c, g)) = lower(left(x.c, g)))), char_length(x.c)) as len
      from b x where x.c is not null)
  select b.id, b.nome,
         case when v_staff or b.c is null or (v_ok and b.user_id is not null and b.user_id = auth.uid()) then b.cognome
              when k.len >= char_length(b.c) then b.c
              else left(b.c, k.len) || '.' end,
         b.soprannome, b.active, b.sospeso, b.created_at, b.user_id, b.avatar, b.color, b.fav_game_id, b.stats_pubbliche, b.photo_url
    from b left join k on k.id = b.id;
end $$;
revoke all on function public.members_directory() from public, anon;
grant execute on function public.members_directory() to authenticated;
