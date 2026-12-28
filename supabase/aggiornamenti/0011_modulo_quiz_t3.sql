-- 0011_modulo_quiz_t3.sql — v41.34.0
-- Modulo Quiz (Tappa 3): tre nuovi tipi di domanda (Pin sull'immagine, Stima numerica, Ordinamento) nella libreria, nelle
-- sessioni live e nei quiz settimanali; modificatore «Scommessa»; modalità Squadre per il quiz live con classifica a squadre
-- (media dei punti dei componenti, così squadre di dimensione diversa restano eque). Il punteggio resta calcolato solo dal
-- server; bersaglio del pin, valore esatto della stima e ordine giusto non arrivano mai al giocatore finché la domanda è aperta.
-- Generico, nessun dato dell'associazione. Idempotente.

-- ======================= COLONNE E VINCOLI =======================
alter table public.quiz_libreria_domande add column if not exists config jsonb not null default '{}'::jsonb;
alter table public.quiz_libreria_domande add column if not exists scommessa boolean not null default false;
alter table public.quiz_sessione_domande add column if not exists config jsonb not null default '{}'::jsonb;
alter table public.quiz_sessione_domande add column if not exists scommessa boolean not null default false;
alter table public.quiz_asincroni_domande add column if not exists config jsonb not null default '{}'::jsonb;
alter table public.quiz_asincroni_domande add column if not exists scommessa boolean not null default false;
alter table public.quiz_risposte add column if not exists scommessa text;
alter table public.quiz_asincroni_risposte add column if not exists scommessa text;
alter table public.quiz_sessioni add column if not exists modalita_squadre boolean not null default false;
alter table public.quiz_sessioni add column if not exists squadre jsonb not null default '[]'::jsonb;
alter table public.quiz_partecipanti add column if not exists squadra_id text;

alter table public.quiz_libreria_domande drop constraint if exists quiz_lib_dom_tipo_chk;
alter table public.quiz_libreria_domande add constraint quiz_lib_dom_tipo_chk check (tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio','pin','stima','ordine'));
alter table public.quiz_sessione_domande drop constraint if exists quiz_ses_dom_tipo_chk;
alter table public.quiz_sessione_domande add constraint quiz_ses_dom_tipo_chk check (tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio','pin','stima','ordine'));
alter table public.quiz_asincroni_domande drop constraint if exists quiz_async_dom_tipo_chk;
alter table public.quiz_asincroni_domande add constraint quiz_async_dom_tipo_chk check (tipo in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','pin','stima','ordine'));

-- pin e stima non hanno risposte elencate: da 0 a 4 voci (la funzione di salvataggio controlla il resto)
alter table public.quiz_libreria_domande drop constraint if exists quiz_lib_dom_opz_chk;
alter table public.quiz_libreria_domande add constraint quiz_lib_dom_opz_chk check (jsonb_typeof(opzioni) = 'array' and jsonb_array_length(opzioni) between 0 and 4);
alter table public.quiz_sessione_domande drop constraint if exists quiz_ses_dom_opz_chk;
alter table public.quiz_sessione_domande add constraint quiz_ses_dom_opz_chk check (jsonb_typeof(opzioni) = 'array' and jsonb_array_length(opzioni) between 0 and 4);

-- la risposta del giocatore può essere un elenco (indici) oppure un oggetto (pin {x,y}, stima {valore})
alter table public.quiz_risposte drop constraint if exists quiz_risp_arr_chk;
alter table public.quiz_risposte add constraint quiz_risp_arr_chk check (jsonb_typeof(risposta) in ('array','object'));
alter table public.quiz_asincroni_risposte drop constraint if exists quiz_async_risp_arr_chk;
alter table public.quiz_asincroni_risposte add constraint quiz_async_risp_arr_chk check (jsonb_typeof(risposte) in ('array','object'));

alter table public.quiz_libreria_domande drop constraint if exists quiz_lib_dom_cfg_chk;
alter table public.quiz_libreria_domande add constraint quiz_lib_dom_cfg_chk check (jsonb_typeof(config) = 'object');
alter table public.quiz_sessione_domande drop constraint if exists quiz_ses_dom_cfg_chk;
alter table public.quiz_sessione_domande add constraint quiz_ses_dom_cfg_chk check (jsonb_typeof(config) = 'object');
alter table public.quiz_asincroni_domande drop constraint if exists quiz_async_dom_cfg_chk;
alter table public.quiz_asincroni_domande add constraint quiz_async_dom_cfg_chk check (jsonb_typeof(config) = 'object');
alter table public.quiz_risposte drop constraint if exists quiz_risp_scomm_chk;
alter table public.quiz_risposte add constraint quiz_risp_scomm_chk check (scommessa is null or scommessa in ('basso','normale','alto'));
alter table public.quiz_asincroni_risposte drop constraint if exists quiz_async_risp_scomm_chk;
alter table public.quiz_asincroni_risposte add constraint quiz_async_risp_scomm_chk check (scommessa is null or scommessa in ('basso','normale','alto'));
alter table public.quiz_sessioni drop constraint if exists quiz_sessioni_squadre_chk;
alter table public.quiz_sessioni add constraint quiz_sessioni_squadre_chk check (jsonb_typeof(squadre) = 'array' and jsonb_array_length(squadre) <= 6);
alter table public.quiz_partecipanti drop constraint if exists quiz_part_squadra_chk;
alter table public.quiz_partecipanti add constraint quiz_part_squadra_chk check (squadra_id is null or squadra_id ~ '^[a-z0-9_-]{1,20}$');

-- ======================= SUPPORTO (funzioni interne) =======================
-- numero da JSON, null se non è un numero
create or replace function public.quiz_num(v jsonb) returns numeric
 language sql immutable set search_path = public, pg_temp as $function$
  select case when jsonb_typeof(v) = 'number' then (v #>> '{}')::numeric end
$function$;

-- squadre predefinite del quiz live
create or replace function public.quiz_squadre_default() returns jsonb
 language sql immutable set search_path = public, pg_temp as $function$
  select '[{"id":"rosso","nome":"Rosso","colore":"#E5484D"},{"id":"blu","nome":"Blu","colore":"#2563EB"},{"id":"oro","nome":"Oro","colore":"#f2b134"},{"id":"verde","nome":"Verde","colore":"#10B981"}]'::jsonb
$function$;

-- controllo e pulizia di una domanda della libreria (tutti i tipi)
create or replace function public.quiz_domanda_norm(d jsonb) returns jsonb
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare
  tipo text := d->>'tipo';
  testo text := btrim(regexp_replace(coalesce(d->>'testo',''), '\s+', ' ', 'g'));
  opz jsonb := '[]'::jsonb; corr jsonb := '[]'::jsonb; cfg jsonb := '{}'::jsonb;
  o text; n int; k int; img text; sec int; v jsonb; cf jsonb; x numeric; y numeric; rg numeric;
  mn numeric; mx numeric; stp numeric; ve numeric; tl numeric; un text; viste int[] := '{}'; sc boolean;
begin
  if tipo is null or tipo not in ('scelta_multipla','vero_falso','multipla_tutti','immagine_svelamento','sondaggio','pin','stima','ordine') then
    raise exception 'Tipo di domanda non valido' using errcode = '22023';
  end if;
  if testo = '' or char_length(testo) > 300 or not public.txt_ok(testo, 300) or testo ~ '[<>]' then
    raise exception 'Testo della domanda mancante o troppo lungo (massimo 300 caratteri)' using errcode = '22023';
  end if;
  cf := case when jsonb_typeof(d->'config') = 'object' then d->'config' else '{}'::jsonb end;
  if tipo = 'vero_falso' then
    opz := '["Vero","Falso"]'::jsonb;
  elsif tipo in ('pin','stima') then
    opz := '[]'::jsonb;
  else
    if jsonb_typeof(d->'opzioni') is distinct from 'array' then raise exception 'Servono le risposte' using errcode = '22023'; end if;
    for v in select * from jsonb_array_elements(d->'opzioni') loop
      o := btrim(regexp_replace(coalesce(v #>> '{}',''), '\s+', ' ', 'g'));
      if o = '' or char_length(o) > 120 or not public.txt_ok(o, 120) or o ~ '[<>]' then
        raise exception 'Ogni risposta deve avere da 1 a 120 caratteri' using errcode = '22023';
      end if;
      opz := opz || to_jsonb(o);
    end loop;
  end if;
  n := jsonb_array_length(opz);
  if tipo in ('pin','stima') then
    null;
  elsif tipo = 'ordine' then
    if n < 3 or n > 4 then raise exception 'L''ordinamento ha bisogno di 3 o 4 elementi' using errcode = '22023'; end if;
  elsif n < 2 or n > 4 then raise exception 'Servono da 2 a 4 risposte' using errcode = '22023';
  end if;

  if tipo = 'pin' then
    x := public.quiz_num(cf->'x'); y := public.quiz_num(cf->'y'); rg := coalesce(public.quiz_num(cf->'raggio'), 12);
    if x is null or y is null or x < 0 or x > 100 or y < 0 or y > 100 then
      raise exception 'Pin: tocca l''immagine per mettere il bersaglio' using errcode = '22023';
    end if;
    if rg < 5 or rg > 25 then raise exception 'Pin: raggio di tolleranza da 5 a 25' using errcode = '22023'; end if;
    cfg := jsonb_build_object('x', round(x, 2), 'y', round(y, 2), 'raggio', round(rg, 2));
  elsif tipo = 'stima' then
    mn := public.quiz_num(cf->'min'); mx := public.quiz_num(cf->'max'); stp := coalesce(public.quiz_num(cf->'step'), 1);
    ve := public.quiz_num(cf->'valore_esatto'); tl := coalesce(public.quiz_num(cf->'tolleranza'), 0);
    if mn is null or mx is null or mn >= mx or abs(mn) > 1e9 or abs(mx) > 1e9 then
      raise exception 'Stima: indica un minimo e un massimo validi (minimo minore del massimo)' using errcode = '22023';
    end if;
    if stp <= 0 or stp > mx - mn then raise exception 'Stima: passo non valido' using errcode = '22023'; end if;
    if ve is null or ve < mn or ve > mx then raise exception 'Stima: il valore esatto deve stare tra minimo e massimo' using errcode = '22023'; end if;
    if tl < 0 or tl > mx - mn then raise exception 'Stima: tolleranza non valida' using errcode = '22023'; end if;
    un := nullif(btrim(regexp_replace(coalesce(cf->>'unita',''), '\s+', ' ', 'g')), '');
    if un is not null and (char_length(un) > 20 or not public.txt_ok(un, 20) or un ~ '[<>]') then
      raise exception 'Stima: unità di misura troppo lunga (massimo 20 caratteri)' using errcode = '22023';
    end if;
    cfg := jsonb_build_object('min', mn, 'max', mx, 'step', stp, 'valore_esatto', ve, 'tolleranza', tl) || case when un is not null then jsonb_build_object('unita', un) else '{}'::jsonb end;
  elsif tipo = 'ordine' then
    -- gli elementi si scrivono nell'ordine giusto: l'ordine corretto è 0, 1, 2(, 3)
    if jsonb_typeof(d->'corrette') = 'array' and jsonb_array_length(d->'corrette') > 0 then
      for v in select * from jsonb_array_elements(d->'corrette') loop
        if jsonb_typeof(v) <> 'number' or (v #>> '{}') !~ '^[0-9]+$' then raise exception 'Ordine giusto non valido' using errcode = '22023'; end if;
        corr := corr || v;
      end loop;
      if jsonb_array_length(corr) <> n or (select count(distinct e) from jsonb_array_elements(corr) e) <> n
         or exists (select 1 from jsonb_array_elements_text(corr) e where e::int >= n) then
        raise exception 'Ordine giusto non valido' using errcode = '22023';
      end if;
    else
      select jsonb_agg(g - 1 order by g) into corr from generate_series(1, n) g;
    end if;
  elsif tipo <> 'sondaggio' then
    if jsonb_typeof(d->'corrette') is distinct from 'array' then raise exception 'Indica la risposta giusta' using errcode = '22023'; end if;
    for v in select * from jsonb_array_elements(d->'corrette') loop
      if jsonb_typeof(v) <> 'number' or (v #>> '{}') !~ '^[0-9]+$' then raise exception 'Risposta giusta non valida' using errcode = '22023'; end if;
      k := (v #>> '{}')::int;
      if k < 0 or k >= n then raise exception 'Risposta giusta non valida' using errcode = '22023'; end if;
      if not corr @> to_jsonb(k) then corr := corr || to_jsonb(k); end if;
    end loop;
    if jsonb_array_length(corr) = 0 then raise exception 'Indica la risposta giusta' using errcode = '22023'; end if;
    if tipo <> 'multipla_tutti' and jsonb_array_length(corr) <> 1 then raise exception 'Indica una sola risposta giusta' using errcode = '22023'; end if;
    select coalesce(jsonb_agg(e order by e), '[]'::jsonb) into corr from jsonb_array_elements(corr) e;
  end if;
  img := nullif(btrim(coalesce(d->>'immagine','')), '');
  if img is not null and img !~ '^quiz/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[a-z0-9]{6,20}\.(webp|jpg|png)$' then
    raise exception 'Immagine non valida' using errcode = '22023';
  end if;
  if tipo = 'immagine_svelamento' and img is null then
    raise exception 'La domanda a svelamento ha bisogno di un''immagine' using errcode = '22023';
  end if;
  if tipo = 'pin' and img is null then
    raise exception 'La domanda Pin ha bisogno di un''immagine' using errcode = '22023';
  end if;
  sec := coalesce(nullif(d->>'secondi_guida','')::int, 20);
  if sec < 5 or sec > 120 then raise exception 'Tempo guida: da 5 a 120 secondi' using errcode = '22023'; end if;
  sc := coalesce((d->>'scommessa')::boolean, false) and tipo <> 'sondaggio';
  return jsonb_build_object('tipo', tipo, 'testo', testo, 'opzioni', opz, 'corrette', corr, 'immagine', img, 'config', cfg,
    'punti_doppi', coalesce((d->>'punti_doppi')::boolean, false), 'scommessa', sc, 'secondi_guida', sec);
end $function$;

-- quota di punti (0..1) di una risposta, per ogni tipo
create or replace function public.quiz_quota(p_tipo text, p_opzioni jsonb, p_corrette jsonb, p_config jsonb, p_risposta jsonb) returns numeric
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare q numeric := 0; dist numeric; rg numeric; diff numeric; tl numeric; n int; giusti int := 0; i int; risp jsonb;
begin
  if p_risposta is null or jsonb_typeof(p_risposta) = 'null' then return 0; end if;
  if p_tipo = 'sondaggio' then return 0; end if;
  if p_tipo = 'pin' then
    if jsonb_typeof(p_risposta) <> 'object' or public.quiz_num(p_risposta->'x') is null or public.quiz_num(p_risposta->'y') is null then return 0; end if;
    rg := coalesce(public.quiz_num(p_config->'raggio'), 12);
    dist := sqrt(power(public.quiz_num(p_risposta->'x') - public.quiz_num(p_config->'x'), 2) + power(public.quiz_num(p_risposta->'y') - public.quiz_num(p_config->'y'), 2));
    if dist <= rg / 2 then q := 1; elsif dist < rg then q := (rg - dist) / (rg / 2); else q := 0; end if;
    return round(q, 4);
  elsif p_tipo = 'stima' then
    if jsonb_typeof(p_risposta) <> 'object' or public.quiz_num(p_risposta->'valore') is null then return 0; end if;
    diff := abs(public.quiz_num(p_risposta->'valore') - public.quiz_num(p_config->'valore_esatto'));
    tl := coalesce(public.quiz_num(p_config->'tolleranza'), 0);
    if diff = 0 then q := 1; elsif tl > 0 and diff < tl then q := 1 - diff / tl; else q := 0; end if;
    return round(q, 4);
  elsif p_tipo = 'ordine' then
    if jsonb_typeof(p_risposta) <> 'array' then return 0; end if;
    n := jsonb_array_length(p_corrette);
    if jsonb_array_length(p_risposta) <> n or n = 0 then return 0; end if;
    for i in 0 .. n - 1 loop
      if (p_risposta ->> i) = (p_corrette ->> i) then giusti := giusti + 1; end if;
    end loop;
    if giusti = n then return 1; end if;
    return round(giusti::numeric / n, 4);
  end if;
  if jsonb_typeof(p_risposta) <> 'array' then return 0; end if;
  select coalesce(jsonb_agg(e order by e), '[]'::jsonb) into risp from jsonb_array_elements(p_risposta) e;
  return case when risp = (select coalesce(jsonb_agg(e order by e), '[]'::jsonb) from jsonb_array_elements(p_corrette) e) then 1 else 0 end;
end $function$;

-- punti di una risposta: base da 1000 (subito) a 500 (allo scadere del tempo guida) × quota × punti doppi × scommessa.
-- Scommessa alta sbagliata del tutto: si perde metà della base (mai sotto 0 il totale del giocatore).
create or replace function public.quiz_punti_calc(p_quota numeric, p_ms integer, p_secondi integer, p_doppi boolean, p_scommessa text) returns integer
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare base numeric; m numeric := 1;
begin
  base := round(1000 - 500 * least(1, greatest(0, coalesce(p_ms, 0)) / (greatest(1, coalesce(p_secondi, 20)) * 1000.0)));
  if p_scommessa = 'basso' then m := 0.5; elsif p_scommessa = 'alto' then m := 2; end if;
  if coalesce(p_quota, 0) > 0 then
    return round(base * p_quota * case when p_doppi then 2 else 1 end * m);
  end if;
  if p_scommessa = 'alto' then return -round(base * 0.5 * case when p_doppi then 2 else 1 end); end if;
  return 0;
end $function$;

-- controllo della risposta di un giocatore secondo il tipo; restituisce la risposta ripulita
create or replace function public.quiz_risposta_norm(p_tipo text, p_opzioni jsonb, p_config jsonb, p_risposta jsonb, p_vuota_ok boolean) returns jsonb
 language plpgsql immutable set search_path = public, pg_temp as $function$
declare risp jsonb := '[]'::jsonb; v jsonb; k int; n int; x numeric; y numeric;
begin
  n := jsonb_array_length(p_opzioni);
  if p_tipo = 'pin' then
    if p_risposta is null or jsonb_typeof(p_risposta) = 'null' or (jsonb_typeof(p_risposta) = 'array' and jsonb_array_length(p_risposta) = 0) then
      if p_vuota_ok then return '[]'::jsonb; end if;
      raise exception 'Tocca l''immagine per mettere il pin' using errcode = '22023';
    end if;
    if jsonb_typeof(p_risposta) <> 'object' then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    x := public.quiz_num(p_risposta->'x'); y := public.quiz_num(p_risposta->'y');
    if x is null or y is null or x < 0 or x > 100 or y < 0 or y > 100 then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    return jsonb_build_object('x', round(x, 2), 'y', round(y, 2));
  elsif p_tipo = 'stima' then
    if p_risposta is null or jsonb_typeof(p_risposta) = 'null' or (jsonb_typeof(p_risposta) = 'array' and jsonb_array_length(p_risposta) = 0) then
      if p_vuota_ok then return '[]'::jsonb; end if;
      raise exception 'Scegli un valore' using errcode = '22023';
    end if;
    if jsonb_typeof(p_risposta) <> 'object' then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    x := public.quiz_num(p_risposta->'valore');
    if x is null or x < public.quiz_num(p_config->'min') or x > public.quiz_num(p_config->'max') then raise exception 'Valore fuori dall''intervallo' using errcode = '22023'; end if;
    return jsonb_build_object('valore', x);
  end if;
  if p_risposta is null or jsonb_typeof(p_risposta) = 'null' then p_risposta := '[]'::jsonb; end if;
  if jsonb_typeof(p_risposta) <> 'array' or jsonb_array_length(p_risposta) > 4 then raise exception 'Risposta non valida' using errcode = '22023'; end if;
  if jsonb_array_length(p_risposta) = 0 then
    if p_vuota_ok then return '[]'::jsonb; end if;
    raise exception 'Scegli una risposta' using errcode = '22023';
  end if;
  for v in select * from jsonb_array_elements(p_risposta) loop
    if jsonb_typeof(v) <> 'number' or (v #>> '{}') !~ '^[0-9]+$' then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    k := (v #>> '{}')::int;
    if k < 0 or k >= n then raise exception 'Risposta non valida' using errcode = '22023'; end if;
    if risp @> to_jsonb(k) then
      if p_tipo = 'ordine' then raise exception 'Ordine non valido' using errcode = '22023'; end if;
    else risp := risp || to_jsonb(k); end if;
  end loop;
  if p_tipo = 'ordine' then
    if jsonb_array_length(risp) <> n then raise exception 'Metti in ordine tutti gli elementi' using errcode = '22023'; end if;
    return risp; -- l'ordine scelto conta: non si riordina
  end if;
  if p_tipo <> 'multipla_tutti' and jsonb_array_length(risp) <> 1 then raise exception 'Scegli una sola risposta' using errcode = '22023'; end if;
  select coalesce(jsonb_agg(e order by e), '[]'::jsonb) into risp from jsonb_array_elements(risp) e;
  return risp;
end $function$;

-- parte della configurazione che il giocatore può vedere mentre risponde (mai bersaglio, raggio o valore esatto)
create or replace function public.quiz_config_pubblica(p_tipo text, p_config jsonb) returns jsonb
 language sql immutable set search_path = public, pg_temp as $function$
  select case when p_tipo = 'stima' then jsonb_build_object('min', p_config->'min', 'max', p_config->'max', 'step', p_config->'step')
      || case when p_config ? 'unita' then jsonb_build_object('unita', p_config->'unita') else '{}'::jsonb end
    else '{}'::jsonb end
$function$;

revoke all on function public.quiz_num(jsonb) from public, anon, authenticated;
revoke all on function public.quiz_squadre_default() from public, anon, authenticated;
revoke all on function public.quiz_domanda_norm(jsonb) from public, anon, authenticated;
revoke all on function public.quiz_quota(text, jsonb, jsonb, jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.quiz_punti_calc(numeric, integer, integer, boolean, text) from public, anon, authenticated;
revoke all on function public.quiz_risposta_norm(text, jsonb, jsonb, jsonb, boolean) from public, anon, authenticated;
revoke all on function public.quiz_config_pubblica(text, jsonb) from public, anon, authenticated;

-- ======================= LIBRERIA (staff) =======================
create or replace function public.quiz_lib_salva(p_id uuid, p_titolo text, p_domande jsonb) returns uuid
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare t text := btrim(regexp_replace(coalesce(p_titolo,''), '\s+', ' ', 'g')); d jsonb; nd jsonb; i int := 0; nid uuid := p_id;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if t = '' or char_length(t) > 120 or not public.txt_ok(t, 120) or t ~ '[<>]' then
    raise exception 'Titolo del quiz mancante o troppo lungo (massimo 120 caratteri)' using errcode = '22023';
  end if;
  if jsonb_typeof(p_domande) is distinct from 'array' or jsonb_array_length(p_domande) < 1 or jsonb_array_length(p_domande) > 50 then
    raise exception 'Il quiz deve avere da 1 a 50 domande' using errcode = '22023';
  end if;
  if nid is null then
    insert into public.quiz_libreria(titolo) values (t) returning id into nid;
  else
    update public.quiz_libreria set titolo = t, aggiornato_il = now() where id = nid;
    if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
    delete from public.quiz_libreria_domande where quiz_id = nid;
  end if;
  for d in select * from jsonb_array_elements(p_domande) loop
    nd := public.quiz_domanda_norm(d);
    insert into public.quiz_libreria_domande(quiz_id, ordine, tipo, testo, opzioni, corrette, immagine, punti_doppi, secondi_guida, config, scommessa)
    values (nid, i, nd->>'tipo', nd->>'testo', nd->'opzioni', nd->'corrette', nd->>'immagine', (nd->>'punti_doppi')::boolean, (nd->>'secondi_guida')::int,
      nd->'config', (nd->>'scommessa')::boolean);
    i := i + 1;
  end loop;
  return nid;
end $function$;

create or replace function public.quiz_lib_leggi(p_id uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare r jsonb;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select jsonb_build_object('id', q.id, 'titolo', q.titolo, 'domande', coalesce((
      select jsonb_agg(jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', d.opzioni, 'corrette', d.corrette,
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'secondi_guida', d.secondi_guida, 'config', d.config, 'scommessa', d.scommessa) order by d.ordine)
      from public.quiz_libreria_domande d where d.quiz_id = q.id), '[]'::jsonb))
    into r from public.quiz_libreria q where q.id = p_id;
  if r is null then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  return r;
end $function$;

-- le immagini delle domande Pin servono sempre, come quelle a svelamento
create or replace function public.quiz_lib_libera_immagini(p_id uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare paths text[];
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if not exists (select 1 from public.quiz_libreria where id = p_id) then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_libreria_domande where quiz_id = p_id and tipo in ('immagine_svelamento','pin') and immagine is not null) then
    raise exception 'Questo quiz ha domande a svelamento o Pin: le loro immagini non si possono liberare' using errcode = '22023';
  end if;
  select coalesce(array_agg(distinct immagine), '{}') into paths from public.quiz_libreria_domande where quiz_id = p_id and immagine is not null;
  update public.quiz_libreria_domande set immagine = null where quiz_id = p_id and immagine is not null;
  return public.quiz_img_orfane(paths);
end $function$;

create or replace function public.quiz_sessione_libera_immagini(p_sessione uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare paths text[];
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  if not exists (select 1 from public.quiz_sessioni where id = p_sessione) then raise exception 'Sessione non trovata' using errcode = '22023'; end if;
  select coalesce(array_agg(distinct immagine), '{}') into paths from public.quiz_sessione_domande
   where sessione_id = p_sessione and immagine is not null and tipo not in ('immagine_svelamento','pin');
  update public.quiz_sessione_domande set immagine = null
   where sessione_id = p_sessione and immagine is not null and tipo not in ('immagine_svelamento','pin');
  return public.quiz_img_orfane(paths);
end $function$;

-- ======================= SESSIONI SUGLI EVENTI (staff) =======================
create or replace function public.quiz_sessione_collega(p_evento uuid, p_libreria uuid) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; tit text; n int;
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  perform 1 from public.eventi where id = p_evento for update;
  if not found then raise exception 'Evento non trovato' using errcode = '22023'; end if;
  select titolo into tit from public.quiz_libreria where id = p_libreria;
  if tit is null then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_libreria_domande where quiz_id = p_libreria;
  if n = 0 then raise exception 'Il quiz non ha domande' using errcode = '22023'; end if;
  select * into s from public.quiz_sessioni where evento_id = p_evento for update;
  if found then
    if s.stato <> 'bozza' or exists (select 1 from public.quiz_partecipanti p where p.sessione_id = s.id) then
      raise exception 'Il quiz di questo evento è già iniziato: non si può sostituire' using errcode = '22023';
    end if;
    delete from public.quiz_sessione_domande where sessione_id = s.id;
    update public.quiz_sessioni set libreria_id = p_libreria, titolo = tit, aggiornato_il = now() where id = s.id returning * into s;
  else
    insert into public.quiz_sessioni(evento_id, libreria_id, titolo, codice_stanza)
    values (p_evento, p_libreria, tit, public.quiz_codice_nuovo()) returning * into s;
  end if;
  -- copia congelata delle domande
  insert into public.quiz_sessione_domande(sessione_id, ordine, tipo, testo, opzioni, corrette, immagine, punti_doppi, secondi_guida, config, scommessa)
  select s.id, d.ordine, d.tipo, d.testo, d.opzioni, d.corrette, d.immagine, d.punti_doppi, d.secondi_guida, d.config, d.scommessa
    from public.quiz_libreria_domande d where d.quiz_id = p_libreria order by d.ordine;
  return jsonb_build_object('id', s.id, 'codice_stanza', s.codice_stanza, 'stato', s.stato, 'titolo', s.titolo, 'n_domande', n);
end $function$;

-- ======================= SQUADRE (live) =======================
create or replace function public.quiz_squadre_imposta(p_sessione uuid, p_attiva boolean, p_squadre jsonb default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; sq jsonb := '[]'::jsonb; v jsonb; sid text; nm text; col text; ids text[] := '{}';
begin
  perform public.require_privacy_ok();
  if not public.is_staff() then raise exception 'Solo admin e moderatori' using errcode = '42501'; end if;
  select * into s from public.quiz_sessioni where id = p_sessione for update;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if s.stato not in ('bozza','lobby') then raise exception 'Le squadre si impostano solo prima di iniziare il quiz' using errcode = '22023'; end if;
  if p_squadre is null or jsonb_typeof(p_squadre) = 'null' then
    sq := case when jsonb_array_length(s.squadre) > 0 then s.squadre else public.quiz_squadre_default() end;
  else
    if jsonb_typeof(p_squadre) <> 'array' or jsonb_array_length(p_squadre) < 2 or jsonb_array_length(p_squadre) > 6 then
      raise exception 'Servono da 2 a 6 squadre' using errcode = '22023';
    end if;
    for v in select * from jsonb_array_elements(p_squadre) loop
      if jsonb_typeof(v) <> 'object' then raise exception 'Squadra non valida' using errcode = '22023'; end if;
      sid := lower(btrim(coalesce(v->>'id', '')));
      nm := btrim(regexp_replace(coalesce(v->>'nome', ''), '\s+', ' ', 'g'));
      col := btrim(coalesce(v->>'colore', ''));
      if sid !~ '^[a-z0-9_-]{1,20}$' or sid = any(ids) then raise exception 'Squadra non valida' using errcode = '22023'; end if;
      if nm = '' or char_length(nm) > 24 or not public.txt_ok(nm, 24) or nm ~ '[<>]' then
        raise exception 'Nome della squadra mancante o troppo lungo (massimo 24 caratteri)' using errcode = '22023';
      end if;
      if col !~ '^#[0-9A-Fa-f]{6}$' then raise exception 'Colore della squadra non valido' using errcode = '22023'; end if;
      ids := ids || sid;
      sq := sq || jsonb_build_array(jsonb_build_object('id', sid, 'nome', nm, 'colore', col));
    end loop;
  end if;
  update public.quiz_sessioni set modalita_squadre = coalesce(p_attiva, false),
    squadre = case when coalesce(p_attiva, false) then sq else s.squadre end, aggiornato_il = now() where id = s.id;
  -- chi era in una squadra che non esiste più torna senza squadra
  update public.quiz_partecipanti p set squadra_id = null where p.sessione_id = s.id and p.squadra_id is not null
    and not exists (select 1 from jsonb_array_elements(sq) e where e->>'id' = p.squadra_id);
  return public.quiz_stato_json(s.id, true);
end $function$;

create or replace function public.quiz_squadra_scegli(p_sessione uuid, p_squadra text) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; sid text := lower(btrim(coalesce(p_squadra, '')));
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if not s.modalita_squadre then raise exception 'Questo quiz non è a squadre' using errcode = '22023'; end if;
  if s.stato not in ('bozza','lobby') then raise exception 'La squadra si sceglie solo nella lobby' using errcode = '22023'; end if;
  if not exists (select 1 from public.quiz_partecipanti where sessione_id = s.id and user_id = auth.uid()) then
    raise exception 'Prima entra nel quiz' using errcode = '42501';
  end if;
  if sid = '' then
    update public.quiz_partecipanti set squadra_id = null where sessione_id = s.id and user_id = auth.uid();
  else
    if not exists (select 1 from jsonb_array_elements(s.squadre) e where e->>'id' = sid) then raise exception 'Squadra non valida' using errcode = '22023'; end if;
    update public.quiz_partecipanti set squadra_id = sid where sessione_id = s.id and user_id = auth.uid();
  end if;
  return public.quiz_stato_json(s.id, false);
end $function$;

-- classifica a squadre: media dei punti dei componenti (squadre di dimensione diversa restano eque), totale e numero di giocatori
create or replace function public.quiz_classifica_squadre_json(p_sessione uuid) returns jsonb
 language sql stable security definer set search_path = public, pg_temp as $function$
  select coalesce(jsonb_agg(jsonb_build_object('pos', r.pos, 'id', r.id, 'nome', r.nome, 'colore', r.colore, 'media', r.media,
           'totale', r.totale, 'n_giocatori', r.n, 'mia', r.id = (select p.squadra_id from public.quiz_partecipanti p where p.sessione_id = p_sessione and p.user_id = auth.uid()))
         order by r.pos, r.nome), '[]'::jsonb)
  from (select t.*, rank() over (order by t.media desc, t.totale desc) pos from (
      select e->>'id' id, e->>'nome' nome, e->>'colore' colore,
        count(p.user_id)::int n, coalesce(sum(p.punteggio), 0)::int totale,
        case when count(p.user_id) = 0 then 0 else round(avg(p.punteggio))::int end media
      from public.quiz_sessioni s cross join jsonb_array_elements(s.squadre) e
      left join public.quiz_partecipanti p on p.sessione_id = s.id and p.squadra_id = e->>'id'
      where s.id = p_sessione group by e->>'id', e->>'nome', e->>'colore') t) r
$function$;

drop function if exists public.quiz_entra(text, uuid);
create or replace function public.quiz_entra(p_codice text default null, p_sessione uuid default null, p_squadra text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare s public.quiz_sessioni; m public.members; c text := upper(btrim(coalesce(p_codice, ''))); sid text := lower(btrim(coalesce(p_squadra, '')));
begin
  perform public.require_privacy_ok();
  if not public.quiz_modulo_attivo() then raise exception 'Il modulo Quiz non è attivo' using errcode = '22023'; end if;
  m := public.quiz_mio_membro();
  if m.id is null then raise exception 'Solo i soci attivi possono partecipare al quiz' using errcode = '42501'; end if;
  if p_sessione is not null then
    select * into s from public.quiz_sessioni where id = p_sessione;
  else
    if c !~ '^PG-[A-Z0-9]{4}$' then raise exception 'Codice stanza non valido (es. PG-AB12)' using errcode = '22023'; end if;
    select * into s from public.quiz_sessioni where codice_stanza = c;
  end if;
  if s.id is null then raise exception 'Quiz non trovato: controlla il codice' using errcode = '22023'; end if;
  if s.stato = 'bozza' and not public.is_staff() then raise exception 'Il quiz non è ancora aperto' using errcode = '22023'; end if;
  if sid <> '' and (not s.modalita_squadre or not exists (select 1 from jsonb_array_elements(s.squadre) e where e->>'id' = sid)) then sid := ''; end if;
  if s.stato <> 'conclusa' or public.is_staff() then
    insert into public.quiz_partecipanti(sessione_id, user_id, member_id, nome, squadra_id)
    values (s.id, auth.uid(), m.id, left(coalesce(nullif(btrim(m.soprannome), ''), btrim(m.nome || ' ' || coalesce(left(m.cognome, 1), '') || case when coalesce(m.cognome,'') <> '' then '.' else '' end)), 80),
      case when sid <> '' and s.stato in ('bozza','lobby') then sid end)
    on conflict (sessione_id, user_id) do nothing;
  end if;
  return public.quiz_stato_json(s.id, false);
end $function$;

-- ======================= STATO DEL QUIZ LIVE =======================
create or replace function public.quiz_stato_json(p_sessione uuid, p_staff boolean) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; n int; r jsonb; mio public.quiz_partecipanti; mia public.quiz_risposte;
  chiusa boolean; ordine jsonb; nrisp int; dist jsonb; uid uuid := auth.uid(); dj jsonb; vede boolean;
begin
  select * into s from public.quiz_sessioni where id = p_sessione;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  select count(*) into n from public.quiz_sessione_domande where sessione_id = s.id;
  select * into mio from public.quiz_partecipanti where sessione_id = s.id and user_id = uid;
  r := jsonb_build_object('id', s.id, 'evento_id', s.evento_id, 'titolo', s.titolo, 'stato', s.stato, 'modalita', s.modalita,
    'codice_stanza', case when p_staff or s.stato <> 'bozza' then s.codice_stanza end,
    'idx', s.domanda_corrente_idx, 'n_domande', n, 'aperta_il', s.domanda_aperta_il, 'ora', clock_timestamp(),
    'partecipo', mio.user_id is not null, 'mio_punteggio', coalesce(mio.punteggio, 0), 'mie_giuste', coalesce(mio.risposte_giuste, 0),
    'n_partecipanti', (select count(*) from public.quiz_partecipanti where sessione_id = s.id), 'staff', p_staff, 'exp_assegnata', s.exp_assegnata,
    'modalita_squadre', s.modalita_squadre);
  if s.modalita_squadre then
    r := r || jsonb_build_object('squadre', s.squadre, 'mia_squadra', mio.squadra_id);
  end if;
  if p_staff or s.stato = 'lobby' then
    r := r || jsonb_build_object('partecipanti', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome, 'member_id', p.member_id)
        || case when s.modalita_squadre then jsonb_build_object('squadra_id', p.squadra_id) else '{}'::jsonb end order by p.entrato_il)
        from public.quiz_partecipanti p where p.sessione_id = s.id), '[]'::jsonb));
  end if;
  if s.domanda_corrente_idx >= 0 and s.stato in ('domanda_aperta','risposta_chiusa','classifica') then
    select * into d from public.quiz_sessione_domande where sessione_id = s.id and quiz_sessione_domande.ordine = s.domanda_corrente_idx;
    if found then
      chiusa := s.stato <> 'domanda_aperta';
      vede := chiusa or p_staff;
      -- ordine delle opzioni mescolato per socio (stabile per la stessa domanda)
      select jsonb_agg(g.i - 1 order by md5(d.id::text || uid::text || g.i::text)) into ordine
        from generate_series(1, jsonb_array_length(d.opzioni)) g(i);
      select * into mia from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = uid;
      select count(*) into nrisp from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id;
      dj := jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'opzioni', d.opzioni,
        'immagine', d.immagine, 'punti_doppi', d.punti_doppi, 'scommessa', d.scommessa, 'secondi_guida', d.secondi_guida, 'ordine', coalesce(ordine, '[]'::jsonb),
        'n_risposte', nrisp,
        'mia_risposta', mia.risposta, 'mia_corretta', case when chiusa then mia.corretta end, 'miei_punti', case when chiusa then mia.punti end,
        'mia_scommessa', mia.scommessa,
        -- configurazione: al giocatore solo la parte pubblica (mai bersaglio, raggio, valore esatto) finché la domanda è aperta
        'config', case when vede then d.config else public.quiz_config_pubblica(d.tipo, d.config) end)
        -- la risposta giusta compare solo a domanda chiusa o per lo staff (prima la chiave c'era, con valore null)
        || case when vede then jsonb_build_object('corrette', d.corrette) else '{}'::jsonb end;
      if chiusa then
        if d.tipo in ('pin','stima') then
          dist := '[]'::jsonb;
          -- risultati: i pin o i valori dei giocatori (solo a domanda chiusa)
          dj := dj || jsonb_build_object('risposte_giocatori', coalesce((select jsonb_agg(rr.risposta) from public.quiz_risposte rr
              where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'object'), '[]'::jsonb));
        elsif d.tipo = 'ordine' then
          dist := '[]'::jsonb;
        else
          select jsonb_agg(coalesce(c.k, 0) order by g.i) into dist
            from generate_series(0, jsonb_array_length(d.opzioni) - 1) g(i)
            left join (select (x)::int oi, count(*) k from public.quiz_risposte rr, jsonb_array_elements_text(rr.risposta) x
                        where rr.sessione_id = s.id and rr.domanda_id = d.id and jsonb_typeof(rr.risposta) = 'array' group by 1) c on c.oi = g.i;
        end if;
        dj := dj || jsonb_build_object('distribuzione', coalesce(dist, '[]'::jsonb));
        if d.tipo = 'ordine' then
          dj := dj || jsonb_build_object('n_esatte', (select count(*) from public.quiz_risposte rr where rr.sessione_id = s.id and rr.domanda_id = d.id and rr.corretta));
        end if;
      end if;
      r := r || jsonb_build_object('domanda', dj);
    end if;
  end if;
  if s.stato in ('classifica','conclusa') or (p_staff and s.stato = 'risposta_chiusa') then
    r := r || jsonb_build_object('classifica', public.quiz_classifica_json(s.id, case when p_staff then 10 else 5 end));
  end if;
  if s.modalita_squadre and (s.stato in ('classifica','conclusa') or p_staff) then
    r := r || jsonb_build_object('classifica_squadre', public.quiz_classifica_squadre_json(s.id));
  end if;
  if mio.user_id is not null and s.stato in ('classifica','conclusa') then
    r := r || jsonb_build_object('mia_posizione', (select count(*) + 1 from public.quiz_partecipanti p where p.sessione_id = s.id
        and (p.punteggio > mio.punteggio or (p.punteggio = mio.punteggio and p.risposte_giuste > mio.risposte_giuste))));
  end if;
  if s.stato = 'conclusa' then
    r := r || jsonb_build_object('podio', public.quiz_classifica_json(s.id, 3));
    if s.modalita_squadre then r := r || jsonb_build_object('podio_squadre', public.quiz_classifica_squadre_json(s.id)); end if;
  end if;
  return r;
end $function$;

-- ======================= RISPOSTA LIVE =======================
drop function if exists public.quiz_rispondi(uuid, uuid, jsonb);
create or replace function public.quiz_rispondi(p_sessione uuid, p_domanda uuid, p_risposta jsonb, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare
  s public.quiz_sessioni; d public.quiz_sessione_domande; risp jsonb;
  ok boolean; pts int := 0; ms int; quota numeric; sc text; t0 timestamptz := clock_timestamp();
begin
  perform public.require_privacy_ok();
  select * into s from public.quiz_sessioni where id = p_sessione for share;
  if not found then raise exception 'Quiz non trovato' using errcode = '22023'; end if;
  if not exists (select 1 from public.quiz_partecipanti where sessione_id = s.id and user_id = auth.uid()) then
    raise exception 'Prima entra nel quiz' using errcode = '42501';
  end if;
  if s.stato <> 'domanda_aperta' then raise exception 'La domanda non è aperta' using errcode = '22023'; end if;
  select * into d from public.quiz_sessione_domande where id = p_domanda and sessione_id = s.id and ordine = s.domanda_corrente_idx;
  if not found then raise exception 'Questa non è la domanda in corso' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_risposte where sessione_id = s.id and domanda_id = d.id and user_id = auth.uid()) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposta, false);
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa or d.tipo = 'sondaggio' then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(s.domanda_aperta_il, t0))) * 1000)::int);
  if d.tipo = 'sondaggio' then
    ok := null; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi_guida, d.punti_doppi, sc);
  end if;
  insert into public.quiz_risposte(sessione_id, domanda_id, user_id, risposta, corretta, punti, ms, risposto_il, scommessa)
  values (s.id, d.id, auth.uid(), risp, ok, pts, ms, t0, sc);
  update public.quiz_partecipanti set punteggio = greatest(0, punteggio + pts), risposte_giuste = risposte_giuste + case when ok then 1 else 0 end
   where sessione_id = s.id and user_id = auth.uid();
  return jsonb_build_object('ok', true);
exception when unique_violation then
  raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
end $function$;

-- ======================= QUIZ SETTIMANALI =======================
create or replace function public.quiz_async_copia(p_asincrono uuid, p_libreria uuid) returns integer
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare n int; a public.quiz_asincroni;
begin
  select * into a from public.quiz_asincroni where id = p_asincrono;
  delete from public.quiz_asincroni_domande where asincrono_id = p_asincrono;
  insert into public.quiz_asincroni_domande(asincrono_id, ordine, tipo, testo, opzioni, corrette, immagine, punti_doppi, secondi, config, scommessa)
  select p_asincrono, row_number() over (order by d.ordine) - 1, d.tipo, d.testo, d.opzioni, d.corrette, d.immagine, d.punti_doppi,
         case when d.secondi_guida between 5 and 120 then d.secondi_guida else a.secondi_default end, d.config, d.scommessa
    from public.quiz_libreria_domande d where d.quiz_id = p_libreria and d.tipo <> 'sondaggio';
  get diagnostics n = row_count;
  return n;
end $function$;

create or replace function public.quiz_async_domanda_json(t quiz_asincroni_tentativi) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni; d public.quiz_asincroni_domande; did uuid; perm jsonb; ops jsonb := '[]'::jsonb; k int;
begin
  select * into a from public.quiz_asincroni where id = t.asincrono_id;
  if t.completato_il is not null or t.indice_corrente >= t.totale_domande then
    return jsonb_build_object('tentativo_id', t.id, 'asincrono_id', t.asincrono_id, 'titolo', a.titolo, 'completato', true,
      'punteggio', t.punteggio_totale, 'corrette', t.corrette_count, 'totale', t.totale_domande, 'xp', t.xp_assegnati);
  end if;
  did := (t.ordine_domande ->> t.indice_corrente)::uuid;
  select * into d from public.quiz_asincroni_domande where id = did and asincrono_id = t.asincrono_id;
  if not found then raise exception 'Domanda non trovata' using errcode = '22023'; end if;
  perm := coalesce(t.ordine_opzioni -> did::text, '[]'::jsonb);
  if jsonb_array_length(perm) <> jsonb_array_length(d.opzioni) then
    select jsonb_agg(x order by x) into perm from generate_series(0, jsonb_array_length(d.opzioni) - 1) x;
  end if;
  for k in select (v #>> '{}')::int from jsonb_array_elements(coalesce(perm, '[]'::jsonb)) v loop
    ops := ops || jsonb_build_array(jsonb_build_object('i', k, 'testo', d.opzioni ->> k));
  end loop;
  return jsonb_build_object('tentativo_id', t.id, 'asincrono_id', t.asincrono_id, 'titolo', a.titolo, 'completato', false,
    'indice', t.indice_corrente, 'numero', t.indice_corrente + 1, 'totale', t.totale_domande,
    'domanda', jsonb_build_object('id', d.id, 'tipo', d.tipo, 'testo', d.testo, 'immagine', d.immagine, 'punti_doppi', d.punti_doppi,
       'scommessa', d.scommessa, 'secondi', d.secondi, 'opzioni', ops, 'config', public.quiz_config_pubblica(d.tipo, d.config)),
    'aperta_il', t.domanda_aperta_il, 'adesso', clock_timestamp(),
    'scadenza', t.domanda_aperta_il + make_interval(secs => d.secondi),
    'punteggio', t.punteggio_totale, 'tab_switches', t.tab_switches);
end $function$;

drop function if exists public.quiz_async_rispondi(uuid, jsonb, integer);
create or replace function public.quiz_async_rispondi(p_tentativo_id uuid, p_risposte jsonb, p_tab_switches integer default 0, p_scommessa text default null) returns jsonb
 language plpgsql security definer set search_path = public, pg_temp as $function$
declare t public.quiz_asincroni_tentativi; d public.quiz_asincroni_domande; did uuid; risp jsonb;
  t0 timestamptz := clock_timestamp(); ms int; scad boolean; ok boolean; pts int := 0; ultima boolean; xp int := 0; esito jsonb; pos int; npart int;
  quota numeric; sc text; vuota boolean;
begin
  perform public.require_privacy_ok();
  select * into t from public.quiz_asincroni_tentativi where id = p_tentativo_id for update;
  if not found or t.user_id <> auth.uid() then raise exception 'Tentativo non trovato' using errcode = '42501'; end if;
  if t.completato_il is not null then raise exception 'Hai già completato questo quiz' using errcode = '22023'; end if;
  did := (t.ordine_domande ->> t.indice_corrente)::uuid;
  select * into d from public.quiz_asincroni_domande where id = did and asincrono_id = t.asincrono_id;
  if not found then raise exception 'Domanda non trovata' using errcode = '22023'; end if;
  if exists (select 1 from public.quiz_asincroni_risposte where tentativo_id = t.id and domanda_id = d.id) then
    raise exception 'Hai già risposto a questa domanda' using errcode = '23505';
  end if;
  -- nei settimanali la risposta vuota è ammessa (tempo scaduto): vale 0 punti
  risp := public.quiz_risposta_norm(d.tipo, d.opzioni, d.config, p_risposte, true);
  vuota := risp = '[]'::jsonb;
  sc := lower(btrim(coalesce(p_scommessa, '')));
  if not d.scommessa then sc := null;
  elsif sc = '' then sc := 'normale';
  elsif sc not in ('basso','normale','alto') then raise exception 'Scommessa non valida' using errcode = '22023';
  end if;
  ms := greatest(0, (extract(epoch from (t0 - coalesce(t.domanda_aperta_il, t0))) * 1000)::int);
  scad := t.domanda_aperta_il is null or t0 - t.domanda_aperta_il > make_interval(secs => d.secondi + 3) or vuota;
  if scad then
    ok := false; pts := 0;
  else
    quota := public.quiz_quota(d.tipo, d.opzioni, d.corrette, d.config, risp);
    ok := quota >= 1;
    pts := public.quiz_punti_calc(quota, ms, d.secondi, d.punti_doppi, sc);
  end if;
  insert into public.quiz_asincroni_risposte(tentativo_id, domanda_id, risposte, corretta, scaduta, punti, tempo_ms, risposto_il, scommessa)
  values (t.id, d.id, risp, ok, scad, pts, ms, t0, sc);
  ultima := t.indice_corrente + 1 >= t.totale_domande;
  update public.quiz_asincroni_tentativi set
    punteggio_totale = greatest(0, punteggio_totale + pts),
    corrette_count = corrette_count + case when ok then 1 else 0 end,
    tab_switches = least(10000, greatest(tab_switches, coalesce(p_tab_switches, 0))),
    indice_corrente = indice_corrente + 1,
    domanda_aperta_il = case when ultima then null else clock_timestamp() end,
    completato_il = case when ultima then t0 else null end
  where id = t.id returning * into t;
  if ultima and t.xp_assegnati = 0 then
    -- esperienza come nei quiz live: 10 a chi completa + 5 per ogni risposta giusta (max 30) + bonus podio 15/10/5
    select r.pos, r.n into pos, npart from (select x.id, rank() over (order by x.punteggio_totale desc, x.corrette_count desc) pos, count(*) over () n
        from public.quiz_asincroni_tentativi x where x.asincrono_id = t.asincrono_id and x.completato_il is not null) r where r.id = t.id;
    xp := least(50, 10 + least(30, 5 * t.corrette_count) + case pos when 1 then 15 when 2 then 10 when 3 then 5 else 0 end);
    update public.quiz_asincroni_tentativi set xp_assegnati = xp where id = t.id and xp_assegnati = 0 returning * into t;
  end if;
  esito := jsonb_build_object('corretta', ok, 'scaduta', scad, 'punti', pts, 'punti_doppi', d.punti_doppi, 'tipo', d.tipo, 'scommessa', sc,
    'parziale', (not ok and pts > 0), 'corrette', d.corrette, 'config', d.config);
  -- la risposta giusta della domanda appena chiusa si mostra solo a quiz chiuso e se previsto; allo staff sempre
  if not (public.is_staff() or exists (select 1 from public.quiz_asincroni a where a.id = t.asincrono_id
        and public.quiz_async_stato_eff(a) = 'chiuso' and a.mostra_soluzioni_dopo_chiusura)) then
    esito := esito - 'corrette' - 'config';
  end if;
  return jsonb_build_object('esito', esito, 'prossima', public.quiz_async_domanda_json(t));
end $function$;

-- soluzioni del quiz settimanale: anche configurazione (bersaglio, valore esatto) quando le soluzioni sono visibili
create or replace function public.quiz_async_classifica(p_asincrono_id uuid) returns jsonb
 language plpgsql stable security definer set search_path = public, pg_temp as $function$
declare a public.quiz_asincroni; st boolean := public.is_staff(); m public.members; eff text; mio_finito boolean; vedi_sol boolean; cl jsonb; sol jsonb;
begin
  perform public.require_privacy_ok();
  m := public.quiz_mio_membro();
  select * into a from public.quiz_asincroni where id = p_asincrono_id;
  if not found or (a.stato = 'bozza' and not st) then raise exception 'Quiz settimanale non trovato' using errcode = '22023'; end if;
  eff := public.quiz_async_stato_eff(a);
  select exists (select 1 from public.quiz_asincroni_tentativi t where t.asincrono_id = a.id and t.socio_id = m.id and t.completato_il is not null) into mio_finito;
  if not (st or eff = 'chiuso' or mio_finito) then
    raise exception 'La classifica si vede dopo aver completato il quiz o alla chiusura' using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('pos', r.pos, 'nome', r.nome, 'member_id', r.socio_id, 'punteggio', r.punteggio_totale,
      'risposte_giuste', r.corrette_count, 'totale', r.totale_domande, 'io', r.socio_id = m.id,
      'completato_il', r.completato_il) || case when st then jsonb_build_object('tab_switches', r.tab_switches, 'xp', r.xp_assegnati) else '{}'::jsonb end
      order by r.pos, r.completato_il), '[]'::jsonb) into cl
    from (select t.*, rank() over (order by t.punteggio_totale desc, t.corrette_count desc) pos
            from public.quiz_asincroni_tentativi t where t.asincrono_id = a.id and t.completato_il is not null) r;
  vedi_sol := st or (eff = 'chiuso' and a.mostra_soluzioni_dopo_chiusura);
  if vedi_sol then
    select coalesce(jsonb_agg(jsonb_build_object('numero', d.ordine + 1, 'testo', d.testo, 'tipo', d.tipo, 'opzioni', d.opzioni, 'corrette', d.corrette,
       'immagine', d.immagine, 'config', d.config) order by d.ordine), '[]'::jsonb) into sol
      from public.quiz_asincroni_domande d where d.asincrono_id = a.id;
  end if;
  return jsonb_build_object('id', a.id, 'titolo', a.titolo, 'stato', eff, 'chiude_il', a.chiude_il, 'classifica', cl,
    'soluzioni_visibili', vedi_sol, 'staff', st) || case when vedi_sol then jsonb_build_object('soluzioni', sol) else '{}'::jsonb end;
end $function$;

-- ======================= PRIVILEGI =======================
revoke all on function public.quiz_async_copia(uuid, uuid) from public, anon, authenticated;
revoke all on function public.quiz_async_domanda_json(quiz_asincroni_tentativi) from public, anon, authenticated;
revoke all on function public.quiz_stato_json(uuid, boolean) from public, anon, authenticated;
revoke all on function public.quiz_classifica_squadre_json(uuid) from public, anon, authenticated;
revoke all on function public.quiz_lib_salva(uuid, text, jsonb) from public, anon;
revoke all on function public.quiz_lib_leggi(uuid) from public, anon;
revoke all on function public.quiz_lib_libera_immagini(uuid) from public, anon;
revoke all on function public.quiz_sessione_libera_immagini(uuid) from public, anon;
revoke all on function public.quiz_sessione_collega(uuid, uuid) from public, anon;
revoke all on function public.quiz_entra(text, uuid, text) from public, anon;
revoke all on function public.quiz_rispondi(uuid, uuid, jsonb, text) from public, anon;
revoke all on function public.quiz_async_rispondi(uuid, jsonb, integer, text) from public, anon;
revoke all on function public.quiz_async_classifica(uuid) from public, anon;
revoke all on function public.quiz_squadre_imposta(uuid, boolean, jsonb) from public, anon;
revoke all on function public.quiz_squadra_scegli(uuid, text) from public, anon;
grant execute on function public.quiz_lib_salva(uuid, text, jsonb) to authenticated;
grant execute on function public.quiz_lib_leggi(uuid) to authenticated;
grant execute on function public.quiz_lib_libera_immagini(uuid) to authenticated;
grant execute on function public.quiz_sessione_libera_immagini(uuid) to authenticated;
grant execute on function public.quiz_sessione_collega(uuid, uuid) to authenticated;
grant execute on function public.quiz_entra(text, uuid, text) to authenticated;
grant execute on function public.quiz_rispondi(uuid, uuid, jsonb, text) to authenticated;
grant execute on function public.quiz_async_rispondi(uuid, jsonb, integer, text) to authenticated;
grant execute on function public.quiz_async_classifica(uuid) to authenticated;
grant execute on function public.quiz_squadre_imposta(uuid, boolean, jsonb) to authenticated;
grant execute on function public.quiz_squadra_scegli(uuid, text) to authenticated;

notify pgrst, 'reload schema';
