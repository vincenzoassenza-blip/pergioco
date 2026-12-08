-- v41.27 — «Squadra dell'evento»: chi ha ideato, organizzato, narrato o dato una mano a ogni evento;
-- «Grazie 🙌» dei partecipanti, badge bronzo/argento/oro, «Albo degli eventi» e un piccolo bonus di esperienza.
-- SOLO test per ora; produzione dopo il via di Vincenzo. Idempotente. Backup del test: /workspace/pergioco-backups/pre-v41.27-test/
--
-- Tabelle nuove (RLS attiva, nessun accesso diretto: si legge e si scrive solo con le funzioni qui sotto)
--   evento_squadra(evento_id, member_id, ruolo, ruolo_libero)   ruolo fra quelli proposti oppure 'libero' + testo 1–40 caratteri
--   evento_grazie(evento_id, member_id)                          un «Grazie» per socio per evento
-- Regole decise:
--   • squadra: la modifica lo staff (admin o moderatori), anche per eventi passati; massimo 60 righe per evento
--   • «Grazie»: solo dopo l'inizio, evento non annullato, con almeno una persona in squadra, da chi ha una prenotazione
--     confermata o è stato segnato presente; chi è nella squadra di quell'evento non può ringraziare (non ci si ringrazia da soli)
--   • evento «svolto»: iniziato, non annullato, con almeno 1 presenza segnata → vale per badge ed esperienza
--   • esperienza: 15 XP per il primo ruolo (20 se torneo) + 5 per ogni altro ruolo nello stesso evento; tetto 25 a evento (30 se torneo)
--   • badge (nessuna esperienza extra): Ideatore, Organizzatore, Narratore, Braccio destro → bronzo 1, argento 5, oro 15 eventi svolti;
--     Prima volta → 1 evento svolto in squadra; Il più ringraziato → bronzo 10, argento 50, oro 150 «Grazie» ricevuti

-- 1) tabelle
create table if not exists public.evento_squadra(
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null references public.eventi(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  ruolo text not null,
  ruolo_libero text,
  created_at timestamptz not null default now(),
  created_by uuid default auth.uid()
);
create table if not exists public.evento_grazie(
  evento_id uuid not null references public.eventi(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (evento_id, member_id)
);
do $m$ begin
  if not exists (select 1 from pg_constraint where conname='evento_squadra_ruolo_chk') then
    alter table public.evento_squadra add constraint evento_squadra_ruolo_chk check (
      (ruolo in ('ideatore','organizzatore','narratore','arbitro','locandina','allestimento','aiuto') and ruolo_libero is null)
      or (ruolo='libero' and ruolo_libero is not null and char_length(btrim(ruolo_libero)) between 1 and 40
          and ruolo_libero = btrim(ruolo_libero) and public.txt_ok(ruolo_libero,40) and ruolo_libero !~ '[<>]'));
  end if;
end $m$;
create unique index if not exists evento_squadra_uni on public.evento_squadra(evento_id, member_id, ruolo, lower(coalesce(ruolo_libero,'')));
create index if not exists evento_squadra_member on public.evento_squadra(member_id);
create index if not exists evento_grazie_member on public.evento_grazie(member_id);
alter table public.evento_squadra enable row level security;
alter table public.evento_grazie enable row level security;
revoke all on table public.evento_squadra from public, anon, authenticated;
revoke all on table public.evento_grazie from public, anon, authenticated;
grant all on table public.evento_squadra to service_role;
grant all on table public.evento_grazie to service_role;

-- 2) funzioni di supporto (interne)
create or replace function public.ev_svolto(p_evento uuid) returns boolean
 language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.eventi e where e.id=p_evento and e.inizio<now() and not coalesce(e.annullato,false)
                and exists(select 1 from public.evento_pren p where p.evento_id=e.id and p.presente)) $$;
create or replace function public.ev_famiglia(r text) returns text language sql immutable set search_path = public as $$
  select case when r in ('ideatore','organizzatore','narratore') then r else 'braccio' end $$;
revoke all on function public.ev_svolto(uuid) from public, anon, authenticated;
revoke all on function public.ev_famiglia(text) from public, anon, authenticated;
grant execute on function public.ev_svolto(uuid) to service_role;
grant execute on function public.ev_famiglia(text) to service_role;

-- 3) staff: aggiungi / togli
create or replace function public.evento_squadra_aggiungi(p_evento uuid, p_member text, p_ruolo text, p_libero text default null)
 returns uuid language plpgsql security definer set search_path = public as $$
declare nid uuid; lib text:=nullif(btrim(regexp_replace(coalesce(p_libero,''),'\s+',' ','g')),'');
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  if not exists(select 1 from public.eventi where id=p_evento) then raise exception 'Evento non trovato' using errcode='22023'; end if;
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
end $$;
create or replace function public.evento_squadra_togli(p_id uuid)
 returns void language plpgsql security definer set search_path = public as $$
declare r public.evento_squadra;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode='42501'; end if;
  delete from public.evento_squadra where id=p_id returning * into r;
  if not found then raise exception 'Ruolo non trovato' using errcode='22023'; end if;
  perform public.ev_log('squadra_tolta',r.evento_id,null,jsonb_build_object('member_id',r.member_id,'ruolo',r.ruolo,'libero',r.ruolo_libero));
end $$;

-- 4) lettura per la pagina evento: squadra (solo id socio + ruolo), conteggio grazie, se posso / ho ringraziato
create or replace function public.evento_squadra_info(p_evento uuid)
 returns jsonb language plpgsql stable security definer set search_path = public as $$
declare e public.eventi; mid text; st boolean:=public.is_staff(); n int; mio boolean:=false; puo boolean:=false; sq jsonb;
begin
  if auth.uid() is null or not public.can_read_app() then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  select * into e from public.eventi where id=p_evento;
  if not found or (coalesce(e.annullato,false) and not st) then return jsonb_build_object('squadra','[]'::jsonb,'grazie',0,'mio',false,'puo',false); end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'m',s.member_id,'r',s.ruolo,'l',s.ruolo_libero) order by s.created_at,s.id),'[]'::jsonb)
    into sq from public.evento_squadra s join public.members m on m.id=s.member_id where s.evento_id=p_evento and (m.active or st);
  select count(*) into n from public.evento_grazie where evento_id=p_evento;
  select id into mid from public.members where user_id=auth.uid() and user_id is not null order by id limit 1;
  if mid is not null then
    mio:=exists(select 1 from public.evento_grazie where evento_id=p_evento and member_id=mid);
    puo:=public.ev_puo_ringraziare(p_evento, mid);
  end if;
  return jsonb_build_object('squadra',sq,'grazie',n,'mio',mio,'puo',puo or mio,'iniziato',e.inizio<=now(),'svolto',public.ev_svolto(p_evento));
end $$;

create or replace function public.ev_puo_ringraziare(p_evento uuid, p_member text) returns boolean
 language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.eventi e where e.id=p_evento and e.inizio<=now() and not coalesce(e.annullato,false))
     and exists(select 1 from public.evento_squadra s where s.evento_id=p_evento)
     and not exists(select 1 from public.evento_squadra s where s.evento_id=p_evento and s.member_id=p_member)
     and exists(select 1 from public.evento_pren p join public.members m on m.id=p_member
                where p.evento_id=p_evento and p.ospite is null and (p.member_id=p_member or (p.member_id is null and p.user_id=m.user_id and m.user_id is not null))
                  and (p.presente or p.stato='confermata')) $$;
revoke all on function public.ev_puo_ringraziare(uuid,text) from public, anon, authenticated;
grant execute on function public.ev_puo_ringraziare(uuid,text) to service_role;

-- 5) «Grazie 🙌» (interruttore: un tocco mette, un altro toglie)
create or replace function public.evento_grazie_toggle(p_evento uuid)
 returns jsonb language plpgsql security definer set search_path = public as $$
declare mid text; dato boolean;
begin
  perform public.require_privacy_ok();
  mid:=public.require_active_member();
  if mid is null then raise exception 'Account non collegato a un socio' using errcode='42501'; end if;
  perform 1 from public.eventi where id=p_evento for update;
  if exists(select 1 from public.evento_grazie where evento_id=p_evento and member_id=mid) then
    delete from public.evento_grazie where evento_id=p_evento and member_id=mid; dato:=false;
  else
    if not public.ev_puo_ringraziare(p_evento, mid) then
      raise exception 'Puoi ringraziare la squadra solo dopo l''inizio di un evento a cui hai partecipato' using errcode='42501'; end if;
    insert into public.evento_grazie(evento_id,member_id) values (p_evento,mid) on conflict do nothing; dato:=true;
  end if;
  return jsonb_build_object('mio',dato,'grazie',(select count(*) from public.evento_grazie where evento_id=p_evento));
end $$;

-- 6) «Albo degli eventi»: eventi passati non annullati, più recenti per primi, con la squadra
create or replace function public.eventi_albo(p_limit int default 20, p_offset int default 0)
 returns jsonb language plpgsql stable security definer set search_path = public as $$
declare lim int:=least(greatest(coalesce(p_limit,20),1),50); off int:=least(greatest(coalesce(p_offset,0),0),10000); st boolean:=public.is_staff(); r jsonb;
begin
  if auth.uid() is null or not public.can_read_app() then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  select coalesce(jsonb_agg(x order by x->>'inizio' desc),'[]'::jsonb) into r from (
    select jsonb_build_object('id',e.id,'titolo',e.titolo,'inizio',e.inizio,'torneo',coalesce(e.torneo,false),
      'grazie',(select count(*) from public.evento_grazie g where g.evento_id=e.id),
      'squadra',(select coalesce(jsonb_agg(jsonb_build_object('m',s.member_id,'r',s.ruolo,'l',s.ruolo_libero) order by s.created_at,s.id),'[]'::jsonb)
                 from public.evento_squadra s join public.members m on m.id=s.member_id where s.evento_id=e.id and (m.active or st))) x
    from public.eventi e where e.inizio<now() and not coalesce(e.annullato,false)
    order by e.inizio desc, e.id limit lim offset off) z;
  return jsonb_build_object('eventi',r,'altri',(select count(*) from public.eventi e where e.inizio<now() and not coalesce(e.annullato,false))>off+lim);
end $$;

-- 7) profilo: contributi e badge di un socio
create or replace function public.socio_contributi(p_member text)
 returns jsonb language plpgsql stable security definer set search_path = public as $$
declare st boolean:=public.is_staff(); lst jsonb; fam jsonb; gr int; nsv int; ntot int;
begin
  if auth.uid() is null or not public.can_read_app() then raise exception 'Accesso richiesto' using errcode='42501'; end if;
  if not exists(select 1 from public.members where id=p_member and (active or st)) then return jsonb_build_object('n',0,'eventi','[]'::jsonb,'fam','{}'::jsonb,'grazie',0,'svolti',0); end if;
  with ev as (select e.id,e.titolo,e.inizio,coalesce(e.torneo,false) torneo,
                jsonb_agg(jsonb_build_object('r',s.ruolo,'l',s.ruolo_libero) order by s.created_at,s.id) ruoli
              from public.evento_squadra s join public.eventi e on e.id=s.evento_id
              where s.member_id=p_member and e.inizio<now() and not coalesce(e.annullato,false)
              group by e.id,e.titolo,e.inizio,e.torneo)
  select count(*), coalesce(jsonb_agg(jsonb_build_object('id',id,'titolo',titolo,'inizio',inizio,'torneo',torneo,'ruoli',ruoli) order by inizio desc),'[]'::jsonb)
    into ntot, lst from (select * from ev order by inizio desc limit 100) z;
  select count(distinct evento_id)::int into ntot from public.evento_squadra s join public.eventi e on e.id=s.evento_id
    where s.member_id=p_member and e.inizio<now() and not coalesce(e.annullato,false);
  select coalesce(jsonb_object_agg(f,n),'{}'::jsonb) into fam from (
    select public.ev_famiglia(s.ruolo) f, count(distinct s.evento_id)::int n from public.evento_squadra s
     where s.member_id=p_member and public.ev_svolto(s.evento_id) group by 1) z;
  select count(distinct s.evento_id)::int into nsv from public.evento_squadra s where s.member_id=p_member and public.ev_svolto(s.evento_id);
  select count(*)::int into gr from public.evento_grazie g
    where exists(select 1 from public.evento_squadra s where s.evento_id=g.evento_id and s.member_id=p_member)
      and exists(select 1 from public.eventi e where e.id=g.evento_id and not coalesce(e.annullato,false));
  return jsonb_build_object('n',ntot,'eventi',lst,'fam',fam,'grazie',gr,'svolti',nsv);
end $$;

-- 8) esperienza: member_xp() = come prima + «squadra» (eventi svolti, con tetto per evento)
create or replace function public.squadra_xp()
 returns table(member_id text, n int, xp int) language sql stable security definer set search_path = public as $$
  with r as (select s.member_id mid, s.evento_id, coalesce(e.torneo,false) t, count(*)::int k
             from public.evento_squadra s join public.eventi e on e.id=s.evento_id join public.members m on m.id=s.member_id and m.active
             where e.inizio<now() and not coalesce(e.annullato,false)
               and exists(select 1 from public.evento_pren p where p.evento_id=e.id and p.presente)
             group by 1,2,3)
  select mid, count(*)::int, sum(least(case when t then 20 else 15 end + 5*(k-1), case when t then 30 else 25 end))::int from r group by mid $$;
revoke all on function public.squadra_xp() from public, anon, authenticated;
grant execute on function public.squadra_xp() to service_role;

create or replace function public.member_xp()
 returns table(member_id text, xp integer, level integer, dettaglio jsonb)
 language sql stable security definer set search_path to 'public' as $function$
with b as (select * from public.member_xp_cp()),
s as (select proposto_da mid,count(*)::int n from desideri where stato='arrivato' group by 1),
p as (select member_id mid, sum(xp)::int px from public.poll_xp_grant group by 1),
q as (select * from public.squadra_xp()),
x as (
  select b.*,
         s.n,
         coalesce(p.px,0) as px,
         q.n qn, coalesce(q.xp,0) qx,
         (b.xp + coalesce(40*s.n,0) + case when s.n is not null then 100 else 0 end + coalesce(p.px,0) + coalesce(q.xp,0))::int tot
    from b
    left join s on s.mid=b.member_id
    left join p on p.mid=b.member_id
    left join q on q.member_id=b.member_id
)
select member_id, tot,
  case when n is null and px=0 and qn is null then level else public.level_for_xp(tot) end,
  case
    when n is null and px=0 and qn is null then dettaglio
    else coalesce(dettaglio,'{}'::jsonb)
      || case when n is not null then jsonb_build_object(
           'scout', jsonb_build_array(n, 40*n),
           'badge', jsonb_build_array(
             coalesce((dettaglio->'badge'->>0)::int,0)+1,
             coalesce((dettaglio->'badge'->>1)::int,0)+100))
         else '{}'::jsonb end
      || case when px>0 then jsonb_build_object('sondaggi', jsonb_build_array(1, px)) else '{}'::jsonb end
      || case when qn is not null then jsonb_build_object('squadra', jsonb_build_array(qn, qx)) else '{}'::jsonb end
  end
from x $function$;

-- 9) permessi: solo utenti autenticati, mai anon/public
do $m$ declare f text; begin
  foreach f in array array['public.evento_squadra_aggiungi(uuid,text,text,text)','public.evento_squadra_togli(uuid)','public.evento_squadra_info(uuid)',
    'public.evento_grazie_toggle(uuid)','public.eventi_albo(integer,integer)','public.socio_contributi(text)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated, service_role', f);
  end loop;
end $m$;
