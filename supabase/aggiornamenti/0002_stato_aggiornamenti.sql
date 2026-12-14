-- 0002_stato_aggiornamenti.sql — lo staff può sapere a che punto è il database (ultimo aggiornamento numerato applicato).
-- L'app lo confronta con il numero che si aspetta e, se il database è indietro, avvisa solo lo staff.
-- Generico, nessun dato. Idempotente. Funzione di sola lettura: SECURITY DEFINER con search_path fisso, controllo staff,
-- niente anon; il registro resta illeggibile dal client (la funzione lo legge con i diritti del proprietario).

create or replace function public.aggiornamenti_stato() returns jsonb
 language plpgsql stable security definer set search_path = public as $function$
begin
  if not public.is_staff() then raise exception 'Solo admin o moderatori'; end if;
  return jsonb_build_object('ultimo', coalesce((select max(numero) from public.aggiornamenti_applicati), 0));
end $function$;

revoke all on function public.aggiornamenti_stato() from public, anon, authenticated, service_role;
grant execute on function public.aggiornamenti_stato() to authenticated, service_role;
