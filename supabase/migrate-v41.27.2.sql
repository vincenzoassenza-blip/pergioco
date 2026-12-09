-- v41.27.2 — avviso dei nuovi badge (elenco «già visti» sul server), «Chiudi evento» / «Riapri evento» per lo staff,
-- pagina pubblica minimale di un evento aperto a tutti (condivisione). Idempotente.

-- ============ 1) Badge già visti ============
create or replace function public.badge_chiavi_ok(a text[]) returns boolean
 language sql immutable set search_path = public as $$
  select a is not null and cardinality(a)<=600
     and coalesce((select bool_and(k is not null and k ~ '^[A-Za-z0-9][A-Za-z0-9:._-]{0,79}$') from unnest(a) k),true) $$;
revoke all on function public.badge_chiavi_ok(text[]) from public, anon, authenticated;
grant execute on function public.badge_chiavi_ok(text[]) to authenticated, service_role;

create table if not exists public.badge_visti(
  member_id text primary key references public.members(id) on delete cascade,
  chiavi text[] not null default '{}'::text[],
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now(),
  constraint badge_visti_chiavi_ok check (public.badge_chiavi_ok(chiavi))
);
alter table public.badge_visti enable row level security;
alter table public.badge_visti force row level security;
revoke all on table public.badge_visti from public, anon, authenticated;
grant all on table public.badge_visti to service_role;
-- nessuna policy: solo le due funzioni qui sotto (SECURITY DEFINER) leggono e scrivono, e solo la riga del proprio socio

create or replace function public.badge_visti_leggi() returns jsonb
 language plpgsql stable security definer set search_path = public as $$
declare mid text; r public.badge_visti;
begin
  perform public.require_privacy_ok();
  mid:=public.require_active_member();
  if mid is null then raise exception 'Account non collegato a un socio' using errcode='42501'; end if;
  select * into r from public.badge_visti where member_id=mid;
  if not found then return jsonb_build_object('inizializzato',false,'chiavi','[]'::jsonb); end if;
  return jsonb_build_object('inizializzato',true,'chiavi',to_jsonb(r.chiavi));
end $$;

create or replace function public.badge_visti_segna(p_chiavi text[]) returns jsonb
 language plpgsql security definer set search_path = public as $$
declare mid text; v text[]; tot text[]; nn int;
begin
  perform public.require_privacy_ok();
  mid:=public.require_active_member();
  if mid is null then raise exception 'Account non collegato a un socio' using errcode='42501'; end if;
  if p_chiavi is null or cardinality(p_chiavi)>300 or not public.badge_chiavi_ok(p_chiavi) then
    raise exception 'Elenco badge non valido (massimo 300 chiavi da 1 a 80 caratteri)' using errcode='22023'; end if;
  select chiavi into v from public.badge_visti where member_id=mid for update;
  v:=coalesce(v,'{}'::text[]);
  tot:=array(select distinct k from unnest(v||p_chiavi) k order by k);
  if cardinality(tot)>600 then raise exception 'Troppi badge registrati (massimo 600)' using errcode='22023'; end if;
  nn:=cardinality(tot)-cardinality(v);
  insert into public.badge_visti(member_id,chiavi) values (mid,tot)
    on conflict (member_id) do update set chiavi=excluded.chiavi, aggiornato_il=now();
  return jsonb_build_object('nuove',nn,'totale',cardinality(tot));
end $$;
revoke all on function public.badge_visti_leggi() from public, anon, authenticated;
revoke all on function public.badge_visti_segna(text[]) from public, anon, authenticated;
grant execute on function public.badge_visti_leggi() to authenticated, service_role;
grant execute on function public.badge_visti_segna(text[]) to authenticated, service_role;

-- ============ 2) Chiudi / riapri evento ============
alter table public.eventi add column if not exists concluso_il timestamptz;
alter table public.eventi add column if not exists concluso_da text;

-- guardia: concluso_il/concluso_da cambiano solo da evento_chiudi/evento_riapri; un evento concluso non si modifica
create or replace function public.eventi_guard() returns trigger
 language plpgsql set search_path = public as $$
declare rpc boolean:=coalesce(current_setting('pergioco.ev_concludi',true),'')='1';
begin
 if tg_op='INSERT' and not rpc then new.concluso_il:=null; new.concluso_da:=null; end if;
 if tg_op='UPDATE' then
  if not rpc and (new.concluso_il is distinct from old.concluso_il or new.concluso_da is distinct from old.concluso_da) then
   raise exception 'Per chiudere o riaprire un evento usa «Chiudi evento» o «Riapri evento»' using errcode='42501'; end if;
  if old.concluso_il is not null and new.concluso_il is not null then
   raise exception 'Evento concluso: riaprilo per modificarlo' using errcode='22023'; end if;
 end if;
 if (tg_op='INSERT' or new.inizio is distinct from old.inizio) and new.inizio<now() then
  raise exception 'La data dell''evento non può essere nel passato' using errcode='22023'; end if;
 if tg_op='INSERT' then new.created_by:=auth.uid(); end if;
 return new; end $$;

create or replace function public.evento_chiudi(p_evento uuid) returns jsonb
 language plpgsql security definer set search_path = public as $$
declare e public.eventi; chi text:=left(coalesce(auth.jwt()->>'email','staff'),200);
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  select * into e from public.eventi where id=p_evento for update;
  if not found then raise exception 'Evento non trovato' using errcode='22023'; end if;
  if coalesce(e.annullato,false) then raise exception 'L''evento è annullato: non si può chiudere' using errcode='22023'; end if;
  if e.inizio>now() then raise exception 'L''evento non è ancora iniziato: puoi chiuderlo solo dopo l''inizio' using errcode='22023'; end if;
  if e.concluso_il is not null then raise exception 'Evento già concluso' using errcode='22023'; end if;
  perform set_config('pergioco.ev_concludi','1',true);
  update public.eventi set concluso_il=now(), concluso_da=chi where id=p_evento;
  perform set_config('pergioco.ev_concludi','',true);
  perform public.ev_log('evento_chiuso',p_evento,null,jsonb_build_object('presenti',(select count(*) from public.evento_pren where evento_id=p_evento and presente)));
  return jsonb_build_object('concluso_il',now(),'concluso_da',chi);
end $$;

create or replace function public.evento_riapri(p_evento uuid) returns void
 language plpgsql security definer set search_path = public as $$
declare e public.eventi;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  select * into e from public.eventi where id=p_evento for update;
  if not found then raise exception 'Evento non trovato' using errcode='22023'; end if;
  if e.concluso_il is null then raise exception 'L''evento non è concluso' using errcode='22023'; end if;
  perform set_config('pergioco.ev_concludi','1',true);
  update public.eventi set concluso_il=null, concluso_da=null where id=p_evento;
  perform set_config('pergioco.ev_concludi','',true);
  perform public.ev_log('evento_riaperto',p_evento,null,jsonb_build_object('concluso_il',e.concluso_il,'concluso_da',e.concluso_da));
end $$;
revoke all on function public.evento_chiudi(uuid) from public, anon, authenticated;
revoke all on function public.evento_riapri(uuid) from public, anon, authenticated;
grant execute on function public.evento_chiudi(uuid) to authenticated, service_role;
grant execute on function public.evento_riapri(uuid) to authenticated, service_role;

-- svolto = iniziato, non annullato e (concluso dallo staff oppure almeno un presente)
create or replace function public.ev_svolto(p_evento uuid) returns boolean
 language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.eventi e where e.id=p_evento and e.inizio<now() and not coalesce(e.annullato,false)
                and (e.concluso_il is not null or exists(select 1 from public.evento_pren p where p.evento_id=e.id and p.presente))) $$;

create or replace function public.squadra_xp() returns table(member_id text, n integer, xp integer)
 language sql stable security definer set search_path = public as $$
  with r as (select s.member_id mid, s.evento_id, coalesce(e.torneo,false) t, count(*)::int k
             from public.evento_squadra s join public.eventi e on e.id=s.evento_id join public.members m on m.id=s.member_id and m.active
             where e.inizio<now() and not coalesce(e.annullato,false)
               and (e.concluso_il is not null or exists(select 1 from public.evento_pren p where p.evento_id=e.id and p.presente))
             group by 1,2,3)
  select mid, count(*)::int, sum(least(case when t then 20 else 15 end + 5*(k-1), case when t then 30 else 25 end))::int from r group by mid $$;

-- prenotazioni bloccate sugli eventi conclusi
create or replace function public.evento_prenota(p_evento uuid, p_ospiti text[] default '{}'::text[]) returns text
 language plpgsql security definer set search_path = public as $$
declare ev public.eventi; m text; st text; pid uuid; g text[]; n int;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  if p_ospiti is not null and cardinality(p_ospiti) > 10 then raise exception 'Troppi ospiti' using errcode='22023'; end if;
  g := coalesce(array(select btrim(regexp_replace(t, '\s+', ' ', 'g')) from unnest(coalesce(p_ospiti, '{}'::text[])) with ordinality u(t, i) order by i), '{}'::text[]);
  if exists (select 1 from unnest(g) t where t is null or t = '') then raise exception 'Scrivi il nome di ogni ospite' using errcode='22023'; end if;
  if not public.ev_nomi_ok(g) then raise exception 'Nome ospite non valido (massimo 80 caratteri)' using errcode='22023'; end if;
  n := cardinality(g);
  select * into ev from public.eventi where id = p_evento for update;
  if not found or ev.annullato then raise exception 'Evento non disponibile' using errcode='22023'; end if;
  if ev.concluso_il is not null then raise exception 'Evento concluso: prenotazioni chiuse' using errcode='22023'; end if;
  if now() > ev.chiusura then raise exception 'Prenotazioni chiuse' using errcode='22023'; end if;
  select id into m from public.members where user_id = auth.uid() limit 1;
  if ev.solo_soci and (m is null or not public.socio_in_regola(m)) then raise exception 'Evento riservato ai soci in regola con la quota' using errcode='42501'; end if;
  if n > 0 and ev.max_ospiti = 0 then raise exception 'Ospiti non ammessi' using errcode='22023'; end if;
  if n > ev.max_ospiti then raise exception 'Puoi portare al massimo % ospiti', ev.max_ospiti using errcode='22023'; end if;
  if 1 + n > ev.posti then raise exception 'Posti insufficienti: l''evento ha % posti', ev.posti using errcode='22023'; end if;
  if exists (select 1 from public.evento_pren where evento_id = p_evento and user_id = auth.uid() and stato in ('confermata','in_attesa_conferma','attesa')) then raise exception 'Sei già prenotato' using errcode='23505'; end if;
  if exists (select 1 from public.evento_pren where evento_id = p_evento and stato = 'attesa') or public.ev_occupati(p_evento) + 1 + n > ev.posti then st := 'attesa';
  elsif coalesce(ev.quota,0) > 0 or coalesce(ev.caparra,0) > 0 or (n > 0 and coalesce(ev.quota_ospiti,0) > 0) then st := 'in_attesa_conferma'; else st := 'confermata'; end if;
  insert into public.evento_pren(evento_id, user_id, member_id, ospite, ospiti_nomi, stato) values (p_evento, auth.uid(), m, g[1], g, st) returning id into pid;
  return st; end $$;

create or replace function public.evento_annulla(p_evento uuid) returns void
 language plpgsql security definer set search_path = public as $$
declare ev public.eventi;
begin
  perform public.require_privacy_ok();
 select * into ev from public.eventi where id=p_evento;
 if not found then raise exception 'Evento non trovato'; end if;
 if ev.concluso_il is not null then raise exception 'Evento concluso: la prenotazione non si può più annullare' using errcode='22023'; end if;
 if now()>ev.chiusura then raise exception 'Prenotazioni chiuse: non è più possibile annullare' using errcode='22023'; end if;
 update public.evento_pren set stato='annullata',updated_at=now() where evento_id=p_evento and user_id=auth.uid() and stato in ('confermata','in_attesa_conferma','attesa');
 if not found then raise exception 'Nessuna prenotazione da annullare'; end if; end $$;

-- staff: niente modifiche a prenotazioni, caparre, presenze o squadra di un evento concluso (prima va riaperto)
create or replace function public.ev_non_concluso(p_evento uuid) returns void
 language plpgsql stable security definer set search_path = public as $$
begin
  if exists(select 1 from public.eventi where id=p_evento and concluso_il is not null) then
    raise exception 'Evento concluso: riaprilo con «Riapri evento» per modificarlo' using errcode='22023'; end if;
end $$;
revoke all on function public.ev_non_concluso(uuid) from public, anon, authenticated;
grant execute on function public.ev_non_concluso(uuid) to service_role;

-- (niente trigger su evento_pren/evento_squadra: le cancellazioni a cascata di soci o eventi devono restare possibili)
CREATE OR REPLACE FUNCTION public.evento_staff(p_pren uuid, p_azione text, p_importo numeric DEFAULT NULL::numeric, p_presente boolean DEFAULT NULL::boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r public.evento_pren; chi text:=coalesce(auth.jwt()->>'email','staff');
begin
  perform public.require_privacy_ok();
 if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
 select * into r from public.evento_pren where id=p_pren for update; if not found then raise exception 'Prenotazione non trovata'; end if;
 perform public.ev_non_concluso(r.evento_id);
 if p_azione in ('conferma_caparra','correggi_importo') and (p_importo is null or p_importo<0 or p_importo>10000 or p_importo<>round(p_importo,2)) then
  raise exception 'Importo non valido (tra 0 e 10000 €, massimo 2 decimali)' using errcode='22023'; end if;
 if p_azione='conferma_caparra' then
  if r.stato<>'in_attesa_conferma' then raise exception 'La prenotazione non è in attesa di conferma'; end if;
  update public.evento_pren set stato='confermata',caparra_importo=p_importo,caparra_da=chi,caparra_at=now(),updated_at=now() where id=p_pren;
  perform public.ev_log('caparra_confermata',r.evento_id,p_pren,jsonb_build_object('importo',p_importo));
 elsif p_azione='annulla_caparra' then
  if r.stato<>'confermata' or r.caparra_at is null then raise exception 'Nessuna caparra confermata da annullare'; end if;
  -- resta un posto occupato (in_attesa_conferma): il trigger promuove solo su annullata/rifiutata
  update public.evento_pren set stato='in_attesa_conferma',presente=false,caparra_importo=null,caparra_da=null,caparra_at=null,
   caparra_mod_da=chi,caparra_mod_at=now(),updated_at=now() where id=p_pren;
  perform public.ev_log('caparra_annullata',r.evento_id,p_pren,jsonb_build_object('importo_prima',r.caparra_importo,'confermata_da',r.caparra_da,'confermata_il',r.caparra_at));
 elsif p_azione='correggi_importo' then
  if r.stato<>'confermata' or r.caparra_at is null then raise exception 'Nessuna caparra confermata da correggere'; end if;
  update public.evento_pren set caparra_importo=p_importo,caparra_mod_da=chi,caparra_mod_at=now(),updated_at=now() where id=p_pren;
  perform public.ev_log('caparra_corretta',r.evento_id,p_pren,jsonb_build_object('importo_prima',r.caparra_importo,'importo',p_importo));
 elsif p_azione='rifiuta' then
  if r.stato not in ('confermata','in_attesa_conferma','attesa') then raise exception 'Prenotazione già chiusa'; end if;
  update public.evento_pren set stato='rifiutata',updated_at=now() where id=p_pren;
  perform public.ev_log('prenotazione_annullata_staff',r.evento_id,p_pren,jsonb_build_object('stato_prima',r.stato));
 elsif p_azione='presente' then
  update public.evento_pren set presente=coalesce(p_presente,true),updated_at=now() where id=p_pren;
  perform public.ev_log(case when coalesce(p_presente,true) then 'presente' else 'assente' end,r.evento_id,p_pren,null);
 else raise exception 'Azione sconosciuta'; end if; end $function$;

CREATE OR REPLACE FUNCTION public.evento_squadra_aggiungi(p_evento uuid, p_member text, p_ruolo text, p_libero text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare nid uuid; lib text:=nullif(btrim(regexp_replace(coalesce(p_libero,''),'\s+',' ','g')),'');
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  if not exists(select 1 from public.eventi where id=p_evento) then raise exception 'Evento non trovato' using errcode='22023'; end if;
  perform public.ev_non_concluso(p_evento);
  if not exists(select 1 from public.members where id=p_member) then raise exception 'Socio non trovato' using errcode='22023'; end if;
  if p_ruolo is null or p_ruolo not in ('ideatore','organizzatore','narratore','arbitro','locandina','allestimento','aiuto','libero') then
    raise exception 'Ruolo non valido' using errcode='22023'; end if;
  if p_ruolo='libero' then
    if lib is null or char_length(lib)>40 or not public.txt_ok(lib,40) or lib ~ '[<>]' then
      raise exception 'Scrivi il ruolo (da 1 a 40 caratteri, senza < >)' using errcode='22023'; end if;
  else lib:=null; end if;
  if (select count(*) from public.evento_squadra where evento_id=p_evento)>=60 then
    raise exception 'Squadra al completo (massimo 60 ruoli per evento)' using errcode='22023'; end if;
  if exists(select 1 from public.evento_squadra where evento_id=p_evento and member_id=p_member and ruolo=p_ruolo and lower(coalesce(ruolo_libero,''))=lower(coalesce(lib,''))) then
    raise exception 'Questo socio ha già questo ruolo nell''evento' using errcode='23505'; end if;
  insert into public.evento_squadra(evento_id,member_id,ruolo,ruolo_libero) values (p_evento,p_member,p_ruolo,lib) returning id into nid;
  perform public.ev_log('squadra_aggiunta',p_evento,null,jsonb_build_object('member_id',p_member,'ruolo',p_ruolo,'libero',lib));
  return nid;
end $function$;

CREATE OR REPLACE FUNCTION public.evento_squadra_togli(p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r public.evento_squadra;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  select * into r from public.evento_squadra where id=p_id;
  if found then perform public.ev_non_concluso(r.evento_id); end if;
  delete from public.evento_squadra where id=p_id returning * into r;
  if not found then raise exception 'Ruolo non trovato' using errcode='22023'; end if;
  perform public.ev_log('squadra_tolta',r.evento_id,null,jsonb_build_object('member_id',r.member_id,'ruolo',r.ruolo,'libero',r.ruolo_libero));
end $function$;

-- ============ 3) Pagina pubblica dell'evento (condivisione) ============
-- Solo per id (niente elenco), solo eventi «aperti a tutti» non annullati e non più vecchi di 60 giorni.
-- Restituisce SOLO titolo, data/ora, luogo, descrizione e locandina (https): nessun dato di soci, squadra, partecipanti, quote o posti.
create or replace function public.evento_pubblico(p_id uuid) returns jsonb
 language sql stable security definer set search_path = public as $$
  select jsonb_build_object('titolo',left(e.titolo,120),'inizio',e.inizio,'luogo',left(e.luogo,150),'descrizione',left(e.descrizione,3000),
           'immagine',case when char_length(e.immagine)<=500 and e.immagine ~ '^https://[^\s<>"''\\]+$' then e.immagine end,'concluso',e.concluso_il is not null)
    from public.eventi e
   where e.id=p_id and not coalesce(e.annullato,false) and not coalesce(e.solo_soci,false) and e.inizio>now()-interval '60 days' $$;
revoke all on function public.evento_pubblico(uuid) from public;
grant execute on function public.evento_pubblico(uuid) to anon, authenticated, service_role;
