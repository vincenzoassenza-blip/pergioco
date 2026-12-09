-- v41.27.3 — Copertine degli eventi caricate dall'app (invece del solo link).
-- Bucket pubblico in lettura «copertine» (file ≤ 600 KB, solo WebP/JPEG/PNG); scrivere (caricare, sostituire, cancellare) può solo lo staff.
-- Percorso dei file: eventi/<id evento>/<codice casuale>.webp  (il codice cambia a ogni caricamento: niente cache vecchia).
-- Il campo eventi.immagine accetta ancora qualunque link https; se il link punta a uno Storage Supabase deve essere
-- una copertina di QUESTO evento nel bucket «copertine» (stessa forma del percorso sopra).
-- Nessuna nuova funzione RPC: lo staff scrive direttamente su eventi (RLS eventi_staff) e sul bucket (policy sotto).
-- SOLO test; produzione dopo il via di Vincenzo. Idempotente. Backup del test: /workspace/pergioco-backups/pre-v41.27.3-test/

-- 1) Bucket
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('copertine', 'copertine', true, 614400, array['image/webp','image/jpeg','image/png'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- 2) Policy su storage.objects: solo staff, con privacy accettata, solo percorsi eventi/<uuid>/<codice>.<ext>
--    La lettura dei file è pubblica tramite l'URL del bucket pubblico (non serve una policy SELECT per anon e soci:
--    non possono nemmeno elencare i file). La SELECT per lo staff serve a sostituire/cancellare (DELETE ... RETURNING).
drop policy if exists copertine_select on storage.objects;
create policy copertine_select on storage.objects
  for select to authenticated
  using (bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff());

drop policy if exists copertine_insert on storage.objects;
create policy copertine_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff()
    and name ~ '^eventi/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$'
  );

drop policy if exists copertine_update on storage.objects;
create policy copertine_update on storage.objects
  for update to authenticated
  using (bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff())
  with check (
    bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff()
    and name ~ '^eventi/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$'
  );

drop policy if exists copertine_delete on storage.objects;
create policy copertine_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'copertine' and public.privacy_is_ok() and public.is_staff());

-- 3) Il link della copertina: se è uno Storage Supabase, deve essere una copertina di QUESTO evento
alter table public.eventi drop constraint if exists eventi_immagine_storage_chk;
alter table public.eventi add constraint eventi_immagine_storage_chk check (
  immagine is null
  or immagine !~* '^https://[^/]*supabase\.(co|in)(/|$)'
  or immagine ~ ('^https://[a-z0-9]{20}\.supabase\.co/storage/v1/object/public/copertine/eventi/' || id::text || '/[a-z0-9]{6,20}\.(webp|jpg|png)$')
);

-- 4) Traccia nel registro eventi quando lo staff cambia o toglie una copertina caricata
create or replace function public.eventi_copertina_log() returns trigger
 language plpgsql security definer set search_path = public as $$
begin
  if new.immagine is distinct from old.immagine
     and (coalesce(old.immagine,'') ~ '/storage/v1/object/public/copertine/' or coalesce(new.immagine,'') ~ '/storage/v1/object/public/copertine/') then
    perform public.ev_log('copertina_cambiata', new.id,
      null, jsonb_build_object('caricata', coalesce(new.immagine,'') ~ '/storage/v1/object/public/copertine/',
                               'prima', coalesce(old.immagine,'') ~ '/storage/v1/object/public/copertine/'));
  end if;
  return null;
end $$;
revoke all on function public.eventi_copertina_log() from public, anon, authenticated;
drop trigger if exists eventi_copertina_log on public.eventi;
create trigger eventi_copertina_log after update of immagine on public.eventi
  for each row execute function public.eventi_copertina_log();
