-- v41.22.2 — Partite a squadre.
-- Colonna plays.teams: elenco di squadre della partita (null = individuale, come oggi).
-- I giocatori indicano team_id in players.teamId; i vincitori restano in players.winner
-- (ereditati dalla squadra). Idempotente. Nessuna nuova RPC di scrittura: restano RLS e require_privacy_ok già in vigore.

alter table public.plays add column if not exists teams jsonb;

create or replace function public.plays_teams_check()
returns trigger
language plpgsql
as $$
declare
  n int;
  bad boolean;
begin
  if new.teams is null then
    if exists (
      select 1
        from jsonb_array_elements(
          case when jsonb_typeof(new.players) = 'array' then new.players else '[]'::jsonb end
        ) x
       where x->>'teamId' is not null and x->>'teamId' <> ''
    ) then
      raise exception 'Una partita individuale non puo avere giocatori assegnati a una squadra.';
    end if;
    return new;
  end if;

  if jsonb_typeof(new.teams) <> 'array' then
    raise exception 'Elenco squadre non valido.';
  end if;

  n := jsonb_array_length(new.teams);
  if n < 2 or n > 8 then
    raise exception 'Servono da 2 a 8 squadre.';
  end if;

  if coalesce(new.coop, false) or coalesce(new.play_kind, 'board') = 'gdr' then
    raise exception 'La modalita cooperativa e le sessioni GDR non usano le squadre.';
  end if;

  if exists (
    select 1 from jsonb_array_elements(new.teams) t
     where t->>'id' is null or t->>'id' !~ '^[a-z0-9]{1,16}$'
        or t->>'name' is null
        or char_length(btrim(t->>'name')) < 1
        or char_length(btrim(t->>'name')) > 30
        or (t->>'name') ~ '[<>]'
  ) then
    raise exception 'Nome o codice squadra non valido.';
  end if;

  if exists (
    select 1 from (
      select t->>'id' as id, count(*) as c
        from jsonb_array_elements(new.teams) t
       group by 1
    ) s where s.c > 1
  ) then
    raise exception 'Codice squadra duplicato.';
  end if;

  if new.scoring = 'winloss' and exists (
    select 1 from jsonb_array_elements(new.teams) t
     where t->>'score' is not null and t->>'score' <> ''
  ) then
    raise exception 'Nelle partite senza punteggio i punti delle squadre devono restare vuoti.';
  end if;

  if exists (
    select 1 from jsonb_array_elements(new.teams) t
     where t->>'score' is not null and t->>'score' <> ''
       and not (t->>'score' ~ '^-?[0-9]+([.,][0-9]+)?$' and abs(replace(t->>'score', ',', '.')::numeric) <= 99999)
  ) then
    raise exception 'Punteggio di squadra non valido.';
  end if;

  if exists (
    select 1
      from jsonb_array_elements(
        case when jsonb_typeof(new.players) = 'array' then new.players else '[]'::jsonb end
      ) x
     where x->>'teamId' is null or x->>'teamId' = ''
        or not exists (
          select 1 from jsonb_array_elements(new.teams) t
           where t->>'id' = x->>'teamId'
        )
  ) then
    raise exception 'Ogni giocatore deve appartenere a una squadra.';
  end if;

  if exists (
    select 1 from jsonb_array_elements(new.teams) t
     where not exists (
       select 1
         from jsonb_array_elements(
           case when jsonb_typeof(new.players) = 'array' then new.players else '[]'::jsonb end
         ) x
        where x->>'teamId' = t->>'id'
     )
  ) then
    raise exception 'Ogni squadra deve avere almeno un giocatore.';
  end if;

  return new;
end;
$$;

drop trigger if exists plays_teams_trg on public.plays;
create trigger plays_teams_trg
  before insert or update on public.plays
  for each row execute function public.plays_teams_check();

revoke all on function public.plays_teams_check() from public, anon;
revoke all on table public.plays from public, anon;
grant select (teams), insert (teams), update (teams) on public.plays to authenticated;
