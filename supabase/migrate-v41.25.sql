-- v41.25 — Sicurezza (SOLO test per ora; produzione dopo il via di Vincenzo, insieme all'indurimento già previsto)
-- Idempotente. Backup di riferimento del test: /workspace/pergioco-backups/pre-v41.25-test/
--
-- 1) anon non deve poter leggere nessuna colonna di members (oggi aveva SELECT su photo_url e sospeso;
--    la RLS lo bloccava comunque, ma i privilegi vanno puliti).
revoke select (photo_url) on public.members from anon;
revoke select (sospeso)   on public.members from anon;
revoke all on public.members from anon;

-- 2) photo_url_valid: niente più ref di progetto scritto nel codice (c'era quello di PRODUZIONE anche sul test).
--    Ora il progetto è quello del token dell'utente (claim iss = https://REF.supabase.co/auth/v1): vale per ogni installazione.
--    (Oggi nessuna funzione la chiama: la foto passa da photo_path_norm/photo_path_valid. Resta corretta se riusata.)
create or replace function public.photo_url_valid(p_url text, p_uid uuid)
 returns boolean
 language sql
 stable
 set search_path to 'public'
as $function$
  select
    p_url is not null
    and p_uid is not null
    and char_length(p_url) between 80 and 300
    and p_url ~ '^https://[a-z0-9]{20}\.supabase\.co/storage/v1/object/public/profile-photos/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/avatar\.(webp|jpg|jpeg|png)$'
    and split_part(substr(p_url, 9), '.', 1) = split_part(split_part(coalesce(auth.jwt() ->> 'iss', ''), '//', 2), '.', 1)
    and p_url like '%/profile-photos/' || p_uid::text || '/avatar.%';
$function$;
revoke all on function public.photo_url_valid(text, uuid) from public, anon, authenticated, service_role;
grant execute on function public.photo_url_valid(text, uuid) to authenticated, service_role;
