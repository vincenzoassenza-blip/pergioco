-- v41.27.1 — «Grazie 🙌»: chi è nella squadra può ringraziare i compagni, ma il suo «Grazie» non conta per lui stesso.
-- Corretto anche un errore: la prenotazione di un socio che aveva portato ospiti (colonna ospite piena) non veniva riconosciuta.
-- SOLO test; produzione dopo il via di Vincenzo. Idempotente. Backup del test: /workspace/pergioco-backups/pre-v41.27.1-test/

create or replace function public.ev_puo_ringraziare(p_evento uuid, p_member text) returns boolean
 language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.eventi e where e.id=p_evento and e.inizio<=now() and not coalesce(e.annullato,false))
     -- c'è almeno un compagno da ringraziare (un membro della squadra diverso da me)
     and exists(select 1 from public.evento_squadra s where s.evento_id=p_evento and s.member_id<>p_member)
     and (
       -- sono nella squadra
       exists(select 1 from public.evento_squadra s where s.evento_id=p_evento and s.member_id=p_member)
       -- oppure ho partecipato: prenotazione confermata o presenza segnata
       or exists(select 1 from public.evento_pren p join public.members m on m.id=p_member
                 where p.evento_id=p_evento and (p.member_id=p_member or (p.member_id is null and p.user_id=m.user_id and m.user_id is not null))
                   and (p.presente or p.stato='confermata'))) $$;
revoke all on function public.ev_puo_ringraziare(uuid,text) from public, anon, authenticated;
grant execute on function public.ev_puo_ringraziare(uuid,text) to service_role;

-- «Grazie» ricevuti da un socio: quelli dati dagli altri, non il proprio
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
    where g.member_id<>p_member
      and exists(select 1 from public.evento_squadra s where s.evento_id=g.evento_id and s.member_id=p_member)
      and exists(select 1 from public.eventi e where e.id=g.evento_id and not coalesce(e.annullato,false));
  return jsonb_build_object('n',ntot,'eventi',lst,'fam',fam,'grazie',gr,'svolti',nsv);
end $$;
revoke all on function public.socio_contributi(text) from public, anon;
grant execute on function public.socio_contributi(text) to authenticated, service_role;
