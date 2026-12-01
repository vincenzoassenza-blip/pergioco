-- v41.23 (SOLO TEST finché Vincenzo non dà il via) — BP-13 foto private, BP-14 tessera, BP-16 «Ci sono» stasera
-- Idempotente. Backup obbligatorio prima di applicarla.

-- ===================== BP-13 — Foto profilo private =====================
-- Nel DB resta solo il percorso «<uuid>/avatar-xxxx.webp»: niente URL pubblici.
create or replace function public.photo_path_norm(p text)
returns text language sql immutable set search_path = public as $$
  select case
    when p is null or char_length(p) > 300 then null
    when p ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/avatar(-[a-z0-9]{6,20})?\.(webp|jpg|jpeg|png)$' then p
    when p ~ '^https://[a-z0-9]{20}\.supabase\.co/storage/v1/object/(public|sign|authenticated)/profile-photos/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/avatar(-[a-z0-9]{6,20})?\.(webp|jpg|jpeg|png)(\?[^#]*)?$'
      then regexp_replace(p, '^https://[a-z0-9]{20}\.supabase\.co/storage/v1/object/(public|sign|authenticated)/profile-photos/([^?]+)(\?.*)?$', '\2')
    else null end
$$;

create or replace function public.photo_path_valid(p text, uid uuid)
returns boolean language sql immutable set search_path = public as $$
  select p is not null and uid is not null and char_length(p) <= 120
     and p ~ ('^' || uid::text || '/avatar(-[a-z0-9]{6,20})?\.(webp|jpg|jpeg|png)$')
$$;

-- il vecchio vincolo accettava solo l'URL pubblico (con l'host del progetto scritto dentro): lo sostituisce members_photo_path_chk
alter table public.members drop constraint if exists members_photo_url_chk;

-- migrazione compatibile dei valori esistenti (URL pubblico -> percorso; il file resta dov'è)
update public.members set photo_url = public.photo_path_norm(photo_url) where photo_url is not null and photo_url is distinct from public.photo_path_norm(photo_url);
update public.members set photo_url = null where photo_url is not null and (user_id is null or not public.photo_path_valid(photo_url, user_id));

alter table public.members drop constraint if exists members_photo_path_chk;
alter table public.members add constraint members_photo_path_chk check (
  photo_url is null or (user_id is not null and char_length(photo_url) <= 120
    and photo_url ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/avatar(-[a-z0-9]{6,20})?\.(webp|jpg|jpeg|png)$'
    and split_part(photo_url, '/', 1) = user_id::text));

-- socio disattivato o scollegato: la foto non è più collegata (il file lo cancella l'app via Storage API)
create or replace function public.members_photo_off_trg()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.photo_url is not null and (new.active is not true or new.user_id is distinct from old.user_id) then
    new.photo_url := null;
  end if;
  return new;
end $$;
drop trigger if exists members_photo_off on public.members;
create trigger members_photo_off before update on public.members for each row execute function public.members_photo_off_trg();

create or replace function public.photo_in_use(p_name text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.members m where m.photo_url = p_name and m.active is true)
$$;
revoke all on function public.photo_in_use(text) from public, anon;
grant execute on function public.photo_in_use(text) to authenticated;

create or replace function public.update_my_profile(p_soprannome text, p_avatar text, p_color text, p_fav_game_id text, p_photo_url text)
returns void language plpgsql security definer set search_path = public as $$
declare v_photo text; v_av text; mid text;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null then raise exception 'Devi prima accedere'; end if;
  select id into mid from public.members where user_id = auth.uid();
  if mid is null then raise exception 'Account non collegato a nessuna scheda socio'; end if;
  v_av := nullif(left(coalesce(p_avatar, ''), 16), '');
  if v_av is not null and public.rc_avatar_ok(v_av) and not public.rc_base_avatar(v_av) then
    if not exists (select 1 from public.socio_ricompense a join public.ricompense r on r.id = a.ricompensa_id
                    where a.member_id = mid and r.visibile and v_av = any(r.avatar_sbloccati)) then
      raise exception 'Avatar non sbloccato';
    end if;
  end if;
  if p_photo_url is null or btrim(p_photo_url) = '' then
    v_photo := null;
  else
    v_photo := public.photo_path_norm(btrim(p_photo_url));
    if v_photo is null or not public.photo_path_valid(v_photo, auth.uid()) then raise exception 'Foto non valida'; end if;
    if not exists (select 1 from storage.objects o where o.bucket_id = 'profile-photos' and o.name = v_photo) then
      raise exception 'Foto non trovata: ricaricala';
    end if;
  end if;
  update public.members set
    soprannome = nullif(left(trim(coalesce(p_soprannome, '')), 40), ''),
    avatar = v_av,
    color = case when p_color ~ '^#[0-9a-fA-F]{6}$' then p_color else null end,
    fav_game_id = nullif(p_fav_game_id, ''),
    photo_url = v_photo
  where id = mid;
end $$;
revoke all on function public.update_my_profile(text,text,text,text,text) from public, anon;
grant execute on function public.update_my_profile(text,text,text,text,text) to authenticated;

-- file orfani (vecchie foto, soci disattivati/cancellati): solo admin, poi l'app li cancella via Storage API
create or replace function public.admin_photo_orphans()
returns setof text language plpgsql stable security definer set search_path = public as $$
begin
  perform public.require_privacy_ok();
  if not public.is_admin() then raise exception 'Solo gli admin' using errcode = '42501'; end if;
  return query select o.name from storage.objects o
   where o.bucket_id = 'profile-photos' and o.created_at < now() - interval '10 minutes'
     and not public.photo_in_use(o.name)
   order by o.created_at limit 200;
end $$;
revoke all on function public.admin_photo_orphans() from public, anon;
grant execute on function public.admin_photo_orphans() to authenticated;

update storage.buckets set public = false, file_size_limit = 524288, allowed_mime_types = array['image/webp','image/jpeg','image/png'] where id = 'profile-photos';

drop policy if exists profile_photos_select on storage.objects;
drop policy if exists profile_photos_insert on storage.objects;
drop policy if exists profile_photos_update on storage.objects;
drop policy if exists profile_photos_delete on storage.objects;
-- lettura: solo autenticati con privacy accettata e account attivo; le foto degli altri solo se in uso da un socio attivo
create policy profile_photos_select on storage.objects for select to authenticated using (
  bucket_id = 'profile-photos' and public.privacy_is_ok()
  and ((storage.foldername(name))[1] = auth.uid()::text or (public.can_read_app() and public.photo_in_use(name))));
-- scrittura: solo nella propria cartella, nome «avatar-xxxx.ext», niente sovrascritture
create policy profile_photos_insert on storage.objects for insert to authenticated with check (
  bucket_id = 'profile-photos' and public.privacy_is_ok() and public.can_read_app()
  and name ~ ('^' || auth.uid()::text || '/avatar-[a-z0-9]{6,20}\.(webp|jpg|jpeg|png)$'));
-- cancellazione: i propri file; gli admin solo i file non più in uso
create policy profile_photos_delete on storage.objects for delete to authenticated using (
  bucket_id = 'profile-photos' and public.privacy_is_ok()
  and ((storage.foldername(name))[1] = auth.uid()::text or (public.is_admin() and not public.photo_in_use(name))));

-- ===================== BP-14 — Tessera virtuale =====================
-- Dati minimi, solo del socio che la chiede. Nessuna scadenza.
create or replace function public.my_tessera()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare m public.members%rowtype; ls public.libro_soci%rowtype;
begin
  perform public.require_privacy_ok();
  select * into m from public.members where user_id = auth.uid() and user_id is not null order by id limit 1;
  if not found then raise exception 'Account non collegato a un socio' using errcode = '42501'; end if;
  select * into ls from public.libro_soci where member_id = m.id and data_uscita is null order by data_ammissione desc nulls last limit 1;
  return jsonb_build_object(
    'nome', m.nome, 'cognome', coalesce(m.cognome, ''),
    'numero', coalesce(nullif(ls.numero_tessera, ''), nullif(m.tessera, ''), ''),
    'anno', extract(year from (now() at time zone 'Europe/Rome'))::int,
    'stato', case when m.active is true and public.socio_in_regola(m.id) then 'valida' else 'non_in_regola' end,
    'foto', m.photo_url);
end $$;
revoke all on function public.my_tessera() from public, anon;
grant execute on function public.my_tessera() to authenticated;

-- ===================== BP-16 — «Ci sono» stasera =====================
create table if not exists public.serata_presenze (
  giorno date not null,
  member_id text not null references public.members(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (giorno, member_id),
  constraint serata_presenze_giorno_chk check (giorno >= date '2026-01-01' and giorno <= date '2100-01-01')
);
alter table public.serata_presenze enable row level security;
revoke all on public.serata_presenze from public, anon, authenticated;
-- nessuna policy: si legge e si scrive solo tramite le funzioni qui sotto

create or replace function public.serata_oggi()
returns date language sql stable set search_path = public as $$
  -- come romeEveningDate() nell'app: fino alle 8 del mattino vale ancora la serata di ieri
  select ((now() at time zone 'Europe/Rome') - interval '8 hours')::date
$$;

create or replace function public.serata_ci_sono(p_on boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare mid text; d date := public.serata_oggi();
begin
  perform public.require_privacy_ok();
  mid := public.require_active_member();
  if mid is null then raise exception 'Account non collegato a un socio' using errcode = '42501'; end if;
  if coalesce(p_on, false) then
    insert into public.serata_presenze(giorno, member_id) values (d, mid) on conflict do nothing;
  else
    delete from public.serata_presenze where giorno = d and member_id = mid;
  end if;
  delete from public.serata_presenze where giorno < d - 30; -- minimizzazione: niente storico
  return jsonb_build_object('giorno', d, 'on', coalesce(p_on, false),
    'n', (select count(*) from public.serata_presenze where giorno = d));
end $$;
revoke all on function public.serata_ci_sono(boolean) from public, anon;
grant execute on function public.serata_ci_sono(boolean) to authenticated;

create or replace function public.serata_ci_sono_lista()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare d date := public.serata_oggi();
begin
  perform public.require_privacy_ok();
  if not public.can_read_app() then raise exception 'Account disattivato' using errcode = '42501'; end if;
  return jsonb_build_object('giorno', d, 'ids', coalesce((
    select jsonb_agg(p.member_id order by p.created_at) from public.serata_presenze p
      join public.members m on m.id = p.member_id and m.active is true
     where p.giorno = d), '[]'::jsonb));
end $$;
revoke all on function public.serata_ci_sono_lista() from public, anon;
grant execute on function public.serata_ci_sono_lista() to authenticated;
revoke all on function public.serata_oggi() from public, anon;
grant execute on function public.serata_oggi() to authenticated;
