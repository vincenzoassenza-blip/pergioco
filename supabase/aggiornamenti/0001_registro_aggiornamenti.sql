-- 0001_registro_aggiornamenti.sql — registro degli aggiornamenti applicati (primo aggiornamento = punto di partenza / «baseline»).
-- Generico: nessun dato, nessun nome, indirizzo o riferimento di una singola associazione.
-- Idempotente: si può rieseguire senza errori e senza cambiare le righe già presenti.
-- Eseguire dentro UNA transazione (begin … commit): lo farà lo script di aggiornamento.

-- 1) Registro: una riga per ogni aggiornamento numerato applicato a questo database.
create table if not exists public.aggiornamenti_applicati (
  numero        integer     not null,
  nome          text        not null,
  checksum      text        not null,
  applicato_il  timestamptz not null default now(),
  applicato_da  text
);

do $agg$ begin
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_pkey' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_pkey primary key (numero);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_numero_chk' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_numero_chk check (numero > 0);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_nome_chk' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_nome_chk check (nome ~ '^[0-9]{4}_[a-z0-9_]{1,80}\.sql$');
  end if;
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_checksum_chk' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_checksum_chk check (checksum ~ '^[0-9a-f]{64}$');
  end if;
  if not exists (select 1 from pg_constraint where conname = 'aggiornamenti_applicati_da_chk' and conrelid = 'public.aggiornamenti_applicati'::regclass) then
    alter table public.aggiornamenti_applicati add constraint aggiornamenti_applicati_da_chk check (applicato_da is null or char_length(applicato_da) between 1 and 80);
  end if;
end $agg$;

comment on table public.aggiornamenti_applicati is 'Registro degli aggiornamenti numerati applicati al database. Lo scrivono solo gli script di aggiornamento; nessuna lettura o scrittura dall''app.';

-- 2) Sicurezza: RLS attiva e NESSUNA policy; nessun privilegio per public, anon e authenticated.
--    (Il proprietario della tabella e gli script che usano l'API di gestione scrivono comunque.)
alter table public.aggiornamenti_applicati enable row level security;
revoke all on table public.aggiornamenti_applicati from public, anon, authenticated;
grant all on table public.aggiornamenti_applicati to service_role;

-- 3) Punto di partenza: questo aggiornamento risulta applicato.
--    checksum = sha256 (esadecimale minuscolo) di QUESTO file, calcolato con il valore del checksum sostituito da 64 zeri
--    (così il file può contenere il proprio checksum). Se la riga esiste già non viene toccata.
insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da)
values (1, '0001_registro_aggiornamenti.sql', 'af1a91326fe537ca8e00c917fdafaccc46dcd6cbfb5eb9bc730add4dcd07c85d', 'baseline')
on conflict (numero) do nothing;
