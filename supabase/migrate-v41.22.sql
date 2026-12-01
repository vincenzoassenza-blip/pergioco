-- v41.22 — Esito senza punteggio per le partite competitive.
-- Colonna plays.scoring: 'points' (default, come oggi) o 'winloss' (solo vittoria/sconfitta).
-- Nelle partite winloss i punteggi restano vuoti; i vincitori stanno in players.winner.
-- Le partite cooperative e le sessioni GDR non usano winloss (restano com'erano).
-- Idempotente. Nessuna modifica ai dati esistenti (default 'points').
-- Nessuna nuova RPC di scrittura: restano RLS e require_privacy_ok già in vigore.

alter table public.plays add column if not exists scoring text;

update public.plays set scoring = 'points' where scoring is null;

alter table public.plays alter column scoring set default 'points';
alter table public.plays alter column scoring set not null;

alter table public.plays drop constraint if exists plays_scoring_chk;
alter table public.plays add constraint plays_scoring_chk check (scoring in ('points', 'winloss'));

create or replace function public.plays_scoring_check()
returns trigger
language plpgsql
as $$
begin
  if new.scoring is null then
    new.scoring := 'points';
  end if;
  if new.scoring not in ('points', 'winloss') then
    raise exception 'Esito non valido.';
  end if;
  if new.scoring = 'winloss' then
    if coalesce(new.coop, false) then
      raise exception 'La modalita cooperativa non usa la sola vittoria o sconfitta.';
    end if;
    if exists (
      select 1
        from jsonb_array_elements(
          case when jsonb_typeof(new.players) = 'array' then new.players else '[]'::jsonb end
        ) x
       where x->>'score' is not null and x->>'score' <> ''
    ) then
      raise exception 'Nelle partite senza punteggio i punti devono restare vuoti.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists plays_scoring_trg on public.plays;
create trigger plays_scoring_trg
  before insert or update on public.plays
  for each row execute function public.plays_scoring_check();

revoke all on function public.plays_scoring_check() from public, anon;
-- Il trigger parte dal proprietario della tabella; nessun EXECUTE ad anon.

revoke all on table public.plays from public, anon;
grant select (scoring), insert (scoring), update (scoring) on public.plays to authenticated;
