-- 0006_eventi_prenota_socio_sostituisci_ospite.sql — v41.31.0
-- Prenotazione di un socio da parte dello staff (solo soci attivi con account; se evento pieno va in lista d'attesa)
-- e sostituzione di un ospite (portato da un socio o inserito dallo staff) con un socio registrato.
-- Generico, nessun dato dell'associazione. Idempotente. Tutto dentro la transazione dello script di aggiornamento.

-- ---- colonne facoltative di tracciabilità su evento_pren (user_id resta NOT NULL) ----
alter table public.evento_pren add column if not exists creata_da_staff text;
alter table public.evento_pren add column if not exists da_ospite text;

do $i$ begin
  if not exists (select 1 from pg_constraint where conname = 'evento_pren_creata_staff_chk' and conrelid = 'public.evento_pren'::regclass) then
    alter table public.evento_pren add constraint evento_pren_creata_staff_chk
      check (creata_da_staff is null or public.txt_ok(creata_da_staff, 200));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'evento_pren_da_ospite_chk' and conrelid = 'public.evento_pren'::regclass) then
    alter table public.evento_pren add constraint evento_pren_da_ospite_chk
      check (da_ospite is null or public.txt_ok(da_ospite, 80));
  end if;
end $i$;

-- ---- 1) Lo staff prenota un socio attivo con account (anche a prenotazioni chiuse, finché non concluso/annullato) ----
create or replace function public.evento_staff_prenota(
  p_evento uuid,
  p_member text,
  p_ospiti text[] default '{}'::text[]
) returns text
 language plpgsql security definer set search_path = public as $function$
declare
  ev public.eventi;
  mem record;
  g text[];
  n int;
  st text;
  pid uuid;
  chi text := left(coalesce(auth.jwt() ->> 'email', 'staff'), 200);
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then
    raise exception 'Solo admin e moderatori' using errcode = '42501';
  end if;

  if p_ospiti is not null and cardinality(p_ospiti) > 10 then
    raise exception 'Troppi ospiti' using errcode = '22023';
  end if;
  g := coalesce(
    array(select btrim(regexp_replace(t, '\s+', ' ', 'g'))
            from unnest(coalesce(p_ospiti, '{}'::text[])) with ordinality u(t, i) order by i),
    '{}'::text[]
  );
  if exists (select 1 from unnest(g) t where t is null or t = '') then
    raise exception 'Scrivi il nome di ogni ospite' using errcode = '22023';
  end if;
  if not public.ev_nomi_ok(g) then
    raise exception 'Nome ospite non valido (massimo 80 caratteri)' using errcode = '22023';
  end if;
  n := cardinality(g);

  select * into ev from public.eventi where id = p_evento for update;
  if not found or ev.annullato then
    raise exception 'Evento non disponibile' using errcode = '22023';
  end if;
  perform public.ev_non_concluso(p_evento);

  select id, user_id, active, sospeso into mem from public.members where id = p_member;
  if not found then
    raise exception 'Socio non trovato' using errcode = '22023';
  end if;
  if not mem.active or coalesce(mem.sospeso, false) then
    raise exception 'Socio non attivo' using errcode = '22023';
  end if;
  if mem.user_id is null then
    raise exception 'Il socio non ha ancora un account nell''app' using errcode = '22023';
  end if;

  if n > 0 and ev.max_ospiti = 0 then
    raise exception 'Ospiti non ammessi' using errcode = '22023';
  end if;
  if n > ev.max_ospiti then
    raise exception 'Puoi portare al massimo % ospiti', ev.max_ospiti using errcode = '22023';
  end if;
  if 1 + n > ev.posti then
    raise exception 'Posti insufficienti: l''evento ha % posti', ev.posti using errcode = '22023';
  end if;

  if exists (
    select 1 from public.evento_pren
     where evento_id = p_evento
       and (user_id = mem.user_id or member_id = mem.id)
       and stato in ('confermata', 'in_attesa_conferma', 'attesa')
  ) then
    raise exception 'Questo socio è già prenotato' using errcode = '23505';
  end if;

  if exists (select 1 from public.evento_pren where evento_id = p_evento and stato = 'attesa')
     or public.ev_occupati(p_evento) + 1 + n > ev.posti then
    st := 'attesa';
  elsif coalesce(ev.quota, 0) > 0 or coalesce(ev.caparra, 0) > 0
        or (n > 0 and coalesce(ev.quota_ospiti, 0) > 0) then
    st := 'in_attesa_conferma';
  else
    st := 'confermata';
  end if;

  insert into public.evento_pren(evento_id, user_id, member_id, ospite, ospiti_nomi, stato, creata_da_staff)
  values (p_evento, mem.user_id, mem.id, g[1], g, st, chi)
  returning id into pid;

  perform public.ev_log('prenotazione_da_staff', p_evento, pid,
    jsonb_build_object('member_id', mem.id, 'stato', st, 'n_ospiti', n));
  return st;
end $function$;

-- ---- 2) Lo staff sostituisce un ospite (di un socio o dello staff) con un socio attivo con account ----
create or replace function public.evento_ospite_sostituisci(
  p_evento uuid,
  p_tipo text,
  p_rif uuid,
  p_member text,
  p_indice integer default null
) returns text
 language plpgsql security definer set search_path = public as $function$
declare
  ev public.eventi;
  mem record;
  src public.evento_pren;
  os public.evento_ospiti_staff;
  esis public.evento_pren;
  nuovi_osp text[];
  nome_osp text;
  st_posto text;
  pres_osp boolean := false;
  pid uuid;
  esito text;
  chi text := left(coalesce(auth.jwt() ->> 'email', 'staff'), 200);
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then
    raise exception 'Solo admin e moderatori' using errcode = '42501';
  end if;
  if p_tipo is null or p_tipo not in ('socio', 'staff') then
    raise exception 'Tipo ospite non valido' using errcode = '22023';
  end if;

  select * into ev from public.eventi where id = p_evento for update;
  if not found or ev.annullato then
    raise exception 'Evento non disponibile' using errcode = '22023';
  end if;
  perform public.ev_non_concluso(p_evento);

  select id, user_id, active, sospeso into mem from public.members where id = p_member;
  if not found then
    raise exception 'Socio non trovato' using errcode = '22023';
  end if;
  if not mem.active or coalesce(mem.sospeso, false) then
    raise exception 'Socio non attivo' using errcode = '22023';
  end if;
  if mem.user_id is null then
    raise exception 'Il socio non ha ancora un account nell''app' using errcode = '22023';
  end if;

  if p_tipo = 'socio' then
    select * into src from public.evento_pren where id = p_rif and evento_id = p_evento for update;
    if not found or src.stato not in ('confermata', 'in_attesa_conferma', 'attesa') then
      raise exception 'Prenotazione ospitante non trovata o non attiva' using errcode = '22023';
    end if;
    if p_indice is null or p_indice < 1 or p_indice > cardinality(src.ospiti_nomi) then
      raise exception 'Ospite non trovato nella prenotazione' using errcode = '22023';
    end if;
    nome_osp := src.ospiti_nomi[p_indice];
    nuovi_osp := coalesce(
      array(select t from unnest(src.ospiti_nomi) with ordinality u(t, i) where i <> p_indice order by i),
      '{}'::text[]
    );
    update public.evento_pren
       set ospiti_nomi = nuovi_osp,
           ospite = nuovi_osp[1],
           updated_at = now()
     where id = src.id;
    st_posto := src.stato;
  else
    select * into os from public.evento_ospiti_staff where id = p_rif and evento_id = p_evento for update;
    if not found or os.stato <> 'confermata' then
      raise exception 'Ospite non trovato' using errcode = '22023';
    end if;
    nome_osp := os.nome;
    pres_osp := os.presente;
    update public.evento_ospiti_staff
       set stato = 'tolto',
           presente = false,
           tolto_il = now(),
           tolto_da = chi
     where id = os.id;
    st_posto := 'confermata';
  end if;

  select * into esis
    from public.evento_pren
   where evento_id = p_evento
     and (user_id = mem.user_id or member_id = mem.id)
     and stato in ('confermata', 'in_attesa_conferma', 'attesa')
     for update;

  if not found then
    insert into public.evento_pren(
      evento_id, user_id, member_id, ospite, ospiti_nomi, stato, presente, creata_da_staff, da_ospite
    ) values (
      p_evento, mem.user_id, mem.id, null, '{}'::text[], st_posto,
      (p_tipo = 'staff' and pres_osp and st_posto = 'confermata'),
      chi, left(nome_osp, 80)
    ) returning id into pid;
    esito := st_posto;
  elsif esis.stato = 'attesa' then
    pid := esis.id;
    if st_posto in ('confermata', 'in_attesa_conferma')
       and (cardinality(esis.ospiti_nomi) = 0
            or public.ev_occupati(p_evento) + 1 + cardinality(esis.ospiti_nomi) <= ev.posti) then
      update public.evento_pren
         set stato = st_posto,
             da_ospite = left(nome_osp, 80),
             updated_at = now()
       where id = esis.id;
      esito := 'promossa';
    else
      perform public.ev_promuovi(p_evento);
      esito := 'attesa';
    end if;
  else
    pid := esis.id;
    if st_posto in ('confermata', 'in_attesa_conferma') then
      perform public.ev_promuovi(p_evento);
    end if;
    esito := 'gia_prenotato';
  end if;

  perform public.ev_log('ospite_sostituito_da_socio', p_evento, pid,
    jsonb_build_object('tipo', p_tipo, 'rif', p_rif, 'ospite', left(nome_osp, 80), 'member_id', mem.id, 'esito', esito));
  return esito;
end $function$;

revoke all on function public.evento_staff_prenota(uuid, text, text[]) from public, anon, authenticated, service_role;
revoke all on function public.evento_ospite_sostituisci(uuid, text, uuid, text, integer) from public, anon, authenticated, service_role;
grant execute on function public.evento_staff_prenota(uuid, text, text[]) to authenticated, service_role;
grant execute on function public.evento_ospite_sostituisci(uuid, text, uuid, text, integer) to authenticated, service_role;
