-- 0005_badge_donatori.sql — v41.30.0
-- Badge per chi sostiene l'associazione con donazioni (in denaro o in oggetti): 4 livelli assegnati A MANO dallo staff,
-- senza soglie. Un solo livello per socio; lo staff può alzarlo, abbassarlo o toglierlo (livello 0).
-- Nell'app NON si salvano importi né dettagli delle donazioni: solo il livello, come ricompensa del sistema esistente.
-- Riusa il sistema delle ricompense (ricompense, socio_ricompense, socio_ricompensa_scelte, ricompense_stato).
--   - nuove icone ammesse: gemma-ametista, gemma-rubino, gemma-diamante, lavatrice (riservate ai livelli donatore)
--   - nuovo avatar ammesso: lavatrice-av (riservato al livello 4, sbloccato solo da quel livello)
--   - ricompense donatore-1 … donatore-4: si gestiscono SOLO con staff_donatore_livello (le funzioni generiche le rifiutano)
--   - vincolo DB: al massimo un livello donatore per socio (indice unico parziale)
-- Righe di catalogo: questo file NON inserisce dati. Le 4 righe donatore-1…4 le crea (o riallinea) la funzione
-- staff_donatore_livello al primo uso, dentro la stessa transazione dell'assegnazione (vedi README, «Eccezioni»).
-- Generico, nessun dato dell'associazione. Idempotente. Tutto dentro la transazione dello script di aggiornamento.

-- ---- elenchi chiusi di icone e avatar ----
create or replace function public.rc_icona_ok(p text)
 returns boolean language sql immutable set search_path = public as $function$
  select p is null or p in (
    'socio-fondatore-b','pioniere','tester','dado-5','dado-5-past',
    'coppa','d20','pergamena','clessidra','lanterna',
    'gemma-ametista','gemma-rubino','gemma-diamante','lavatrice'
  );
$function$;
create or replace function public.rc_avatar_ok(p text)
 returns boolean language sql immutable set search_path = public as $function$
  select p is null or p in (
    'custode-arco','esploratore-e','re-dei-meeple','inventore','golem-dadi',
    'cartografa','cavaliere','maga','ladra','drago','pirata','alchimista',
    'base-meeple-navy','base-meeple-oro','base-meeple-teal',
    'lavatrice-av'
  );
$function$;
-- restano eseguibili da authenticated (usate nei vincoli CHECK e in update_my_profile), mai da anon/PUBLIC
revoke all on function public.rc_icona_ok(text) from public, anon;
grant execute on function public.rc_icona_ok(text) to authenticated, service_role;
revoke all on function public.rc_avatar_ok(text) from public, anon;
grant execute on function public.rc_avatar_ok(text) to authenticated, service_role;

alter table public.ricompense drop constraint if exists ricompense_avatar_chk;
alter table public.ricompense add constraint ricompense_avatar_chk CHECK (((cardinality(avatar_sbloccati) <= 8) AND ((cardinality(avatar_sbloccati) = 0) OR (avatar_sbloccati <@ ARRAY['custode-arco'::text, 'esploratore-e'::text, 're-dei-meeple'::text, 'inventore'::text, 'golem-dadi'::text, 'cartografa'::text, 'cavaliere'::text, 'maga'::text, 'ladra'::text, 'drago'::text, 'pirata'::text, 'alchimista'::text, 'base-meeple-navy'::text, 'base-meeple-oro'::text, 'base-meeple-teal'::text, 'lavatrice-av'::text]))));

-- ---- livelli donatore: identificativi, icone e avatar riservati ----
create or replace function public.rc_donatore_id(p text)
 returns boolean language sql immutable set search_path = public as $function$
  select coalesce(p ~ '^donatore-[1-4]$', false);
$function$;
create or replace function public.rc_donatore_riservato(p text)
 returns boolean language sql immutable set search_path = public as $function$
  select coalesce(p in ('gemma-ametista','gemma-rubino','gemma-diamante','lavatrice','lavatrice-av'), false);
$function$;
revoke all on function public.rc_donatore_id(text) from public, anon, authenticated;
revoke all on function public.rc_donatore_riservato(text) from public, anon, authenticated;

-- al massimo UN livello donatore per socio (vale anche per scritture concorrenti)
create unique index if not exists socio_ricompense_un_donatore on public.socio_ricompense (member_id)
  where ricompensa_id ~ '^donatore-[1-4]$';

-- catalogo dei 4 livelli: crea o riallinea le righe (chiamata solo da staff_donatore_livello)
create or replace function public.rc_donatori_catalogo()
 returns void language plpgsql set search_path = public as $function$
begin
  insert into public.ricompense(id,nome,titolo,icona,colore_nome,cornice,sfondo,avatar_sbloccati,visibile,modo,modo_param,priorita)
  values
    ('donatore-1','Sostenitore','Sostenitore','gemma-ametista',null,null,null,'{}'::text[],true,'manuale','{}'::jsonb,40),
    ('donatore-2','Mecenate','Mecenate','gemma-rubino',null,null,null,'{}'::text[],true,'manuale','{}'::jsonb,45),
    ('donatore-3','Benefattore','Benefattore','gemma-diamante',null,null,null,'{}'::text[],true,'manuale','{}'::jsonb,50),
    ('donatore-4','Chi più spende meno spende','Chi più spende meno spende','lavatrice',null,'oro',null,array['lavatrice-av'],true,'manuale','{}'::jsonb,55)
  on conflict (id) do update set
    nome=excluded.nome, titolo=excluded.titolo, icona=excluded.icona, colore_nome=excluded.colore_nome,
    cornice=excluded.cornice, sfondo=excluded.sfondo, avatar_sbloccati=excluded.avatar_sbloccati,
    visibile=excluded.visibile, modo=excluded.modo, modo_param=excluded.modo_param, priorita=excluded.priorita;
end
$function$;
revoke all on function public.rc_donatori_catalogo() from public, anon, authenticated;

-- ---- RPC dello staff: imposta il livello donatore (0 = nessun badge) ----
create or replace function public.staff_donatore_livello(p_member text, p_livello integer)
 returns jsonb language plpgsql security definer set search_path = public as $function$
declare
  v_id text;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if p_member is null or p_member !~ '^[A-Za-z0-9_-]{1,64}$' then raise exception 'Socio non valido'; end if;
  if p_livello is null or p_livello not between 0 and 4 then raise exception 'Livello non valido: scegli da 0 a 4'; end if;
  -- blocca la riga del socio: due modifiche contemporanee sullo stesso socio vanno in fila
  perform 1 from public.members where id=p_member for update;
  if not found then raise exception 'Socio non trovato'; end if;
  perform public.rc_donatori_catalogo();
  v_id := case when p_livello > 0 then 'donatore-' || p_livello end;
  delete from public.socio_ricompensa_scelte
   where member_id=p_member and public.rc_donatore_id(ricompensa_id) and ricompensa_id is distinct from v_id;
  delete from public.socio_ricompense
   where member_id=p_member and public.rc_donatore_id(ricompensa_id) and ricompensa_id is distinct from v_id;
  if v_id is not null then
    insert into public.socio_ricompense(member_id, ricompensa_id, assegnata_da, auto)
    values (p_member, v_id, auth.uid(), false)
    on conflict (member_id, ricompensa_id) do nothing;
  end if;
  -- avatar riservato a un livello che il socio non ha più: torna alle iniziali o alla foto
  update public.members m set avatar=null
   where m.id=p_member and m.avatar is not null and public.rc_donatore_riservato(m.avatar)
     and not exists (select 1 from public.socio_ricompense a join public.ricompense r on r.id=a.ricompensa_id
                     where a.member_id=p_member and r.visibile and m.avatar = any(r.avatar_sbloccati));
  return jsonb_build_object('member_id', p_member, 'livello', p_livello);
end
$function$;
revoke all on function public.staff_donatore_livello(text, integer) from public, anon;
grant execute on function public.staff_donatore_livello(text, integer) to authenticated, service_role;

-- ---- le funzioni generiche delle ricompense non toccano i livelli donatore ----
CREATE OR REPLACE FUNCTION public.ricompensa_assegna(p_member text, p_ricompensa text, p_on boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if p_member is null or p_member !~ '^[A-Za-z0-9_-]{1,64}$' then raise exception 'Socio non valido'; end if;
  if p_ricompensa is null or p_ricompensa !~ '^[a-z0-9-]{2,40}$' then raise exception 'Ricompensa non valida'; end if;
  if public.rc_donatore_id(p_ricompensa) then
    raise exception 'Il badge donatore si cambia dal profilo del socio (Badge donatore)';
  end if;
  if public.rc_solo_admin(p_ricompensa) and not public.is_admin() then
    raise exception 'Solo gli admin possono assegnare o revocare questa ricompensa' using errcode='42501';
  end if;
  if not exists (select 1 from public.members where id=p_member) then raise exception 'Socio non trovato'; end if;
  if not exists (select 1 from public.ricompense where id=p_ricompensa) then raise exception 'Ricompensa non trovata'; end if;
  if coalesce(p_on, true) then
    insert into public.socio_ricompense(member_id, ricompensa_id, assegnata_da, auto)
    values (p_member, p_ricompensa, auth.uid(), false)
    on conflict (member_id, ricompensa_id) do nothing;
  else
    delete from public.socio_ricompense where member_id=p_member and ricompensa_id=p_ricompensa;
    delete from public.socio_ricompensa_scelte where member_id=p_member and ricompensa_id=p_ricompensa;
  end if;
end
$function$;
CREATE OR REPLACE FUNCTION public.ricompensa_elimina(p_id text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if p_id is null or p_id !~ '^[a-z0-9-]{2,40}$' then raise exception 'Identificativo non valido'; end if;
  if public.rc_donatore_id(p_id) then
    raise exception 'I livelli donatore non si eliminano: si tolgono ai soci dal loro profilo';
  end if;
  if public.rc_solo_admin(p_id) and not public.is_admin() then
    raise exception 'Solo gli admin possono modificare questa ricompensa' using errcode='42501';
  end if;
  delete from public.ricompense where id=p_id;
  if not found then raise exception 'Ricompensa non trovata'; end if;
end
$function$;
CREATE OR REPLACE FUNCTION public.ricompensa_salva(p jsonb)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_id text;
  v_nome text;
  v_titolo text;
  v_icona text;
  v_colore text;
  v_cornice text;
  v_sfondo text;
  v_avatar text[];
  v_vis boolean;
  v_modo text;
  v_param jsonb;
  v_pri integer;
  v_av text;
begin
  perform public.require_privacy_ok();
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Solo admin o moderatori' using errcode='42501';
  end if;
  if public.rc_solo_admin(lower(btrim(coalesce(p->>'id','')))) and not public.is_admin() then
    raise exception 'Solo gli admin possono modificare questa ricompensa' using errcode='42501';
  end if;
  if p is null or jsonb_typeof(p)<>'object' then
    raise exception 'Dati non validi';
  end if;
  v_id := lower(btrim(coalesce(p->>'id','')));
  if v_id is null or v_id !~ '^[a-z0-9-]{2,40}$' then
    raise exception 'Identificativo non valido';
  end if;
  if public.rc_donatore_id(v_id) then
    raise exception 'I livelli donatore sono fissi e non si modificano da qui';
  end if;
  v_nome := left(btrim(coalesce(p->>'nome','')), 60);
  if char_length(v_nome) not between 2 and 60 then
    raise exception 'Nome non valido';
  end if;
  v_titolo := nullif(left(btrim(coalesce(p->>'titolo','')), 60), '');
  v_icona := nullif(btrim(coalesce(p->>'icona','')), '');
  if not public.rc_icona_ok(v_icona) then raise exception 'Icona non valida'; end if;
  if public.rc_donatore_riservato(v_icona) then raise exception 'Icona riservata ai livelli donatore'; end if;
  v_colore := nullif(lower(btrim(coalesce(p->>'colore',''))), '');
  if not public.rc_colore_ok(v_colore) then raise exception 'Colore non valido'; end if;
  v_cornice := nullif(btrim(coalesce(p->>'cornice','')), '');
  if v_cornice is not null and v_cornice not in ('oro','navy','doppio','alloro') then
    raise exception 'Cornice non valida';
  end if;
  v_sfondo := nullif(btrim(coalesce(p->>'sfondo','')), '');
  if v_sfondo is not null and v_sfondo not in ('navy-gold','navy','gold','teal','verde','bordeaux','viola') then
    raise exception 'Sfondo non valido';
  end if;
  v_avatar := array[]::text[];
  if p ? 'avatar' and jsonb_typeof(p->'avatar')='array' then
    if jsonb_array_length(p->'avatar')>8 then raise exception 'Troppi avatar'; end if;
    for v_av in select jsonb_array_elements_text(p->'avatar') loop
      v_av := btrim(v_av);
      if not public.rc_avatar_ok(v_av) then raise exception 'Avatar non valido'; end if;
      if public.rc_donatore_riservato(v_av) then raise exception 'Avatar riservato ai livelli donatore'; end if;
      if not (v_av = any(v_avatar)) then v_avatar := v_avatar || v_av; end if;
    end loop;
  end if;
  v_vis := coalesce((p->>'visibile')::boolean, true);
  v_modo := coalesce(nullif(btrim(p->>'modo'),''), 'manuale');
  if v_modo not in ('manuale','tessera_entro','ruolo') then raise exception 'Modo non valido'; end if;
  v_param := coalesce(p->'modo_param', '{}'::jsonb);
  if jsonb_typeof(v_param)<>'object' then raise exception 'Parametri non validi'; end if;
  if v_modo='tessera_entro' then
    if coalesce(v_param->>'entro','') !~ '^\d{4}-\d{2}-\d{2}$' then
      raise exception 'Data di scadenza non valida';
    end if;
  end if;
  v_pri := coalesce(nullif(p->>'priorita','')::int, 0);
  if v_pri not between 0 and 1000 then raise exception 'Priorità non valida'; end if;

  insert into public.ricompense(id,nome,titolo,icona,colore_nome,cornice,sfondo,avatar_sbloccati,visibile,modo,modo_param,priorita)
  values (v_id,v_nome,v_titolo,v_icona,v_colore,v_cornice,v_sfondo,v_avatar,v_vis,v_modo,v_param,v_pri)
  on conflict (id) do update set
    nome=excluded.nome, titolo=excluded.titolo, icona=excluded.icona,
    colore_nome=excluded.colore_nome, cornice=excluded.cornice, sfondo=excluded.sfondo,
    avatar_sbloccati=excluded.avatar_sbloccati, visibile=excluded.visibile,
    modo=excluded.modo, modo_param=excluded.modo_param, priorita=excluded.priorita;
  return v_id;
end
$function$;
