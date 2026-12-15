-- 0004_chiudi_funzioni_servizio.sql — v41.29.2
-- Chiude 18 vecchie funzioni di servizio che chi non ha fatto l'accesso (anon) poteva eseguire solo per il permesso
-- predefinito di PostgreSQL a PUBLIC (=X), e in alcuni casi per un permesso esplicito ad anon.
-- Sono funzioni trigger, controlli dei vincoli CHECK o funzioni interne: nessuna è chiamata dall'app come RPC.
-- Regole: REVOKE da PUBLIC e anon per tutte; EXECUTE resta ad authenticated solo dove serve davvero, cioè per le funzioni
-- usate nei vincoli CHECK (il controllo gira con i diritti di chi scrive) o chiamate da funzioni SECURITY INVOKER usate nei CHECK.
-- Le funzioni trigger non hanno bisogno di alcun permesso. Restano invariate le 5 funzioni ammesse per anon:
-- evento_pubblico, privacy_testo, reset_password_with_code, plays_sfida_check, sfide_check.
-- Generico, nessun dato. Idempotente.

-- ---- funzioni trigger: nessun permesso necessario ----
revoke all on function public.antero_albo_fill() from public, anon, authenticated;
revoke all on function public.antero_mecc_norm() from public, anon, authenticated;
revoke all on function public.eventi_ospiti_sync() from public, anon, authenticated;
revoke all on function public.evento_pren_ospiti_sync() from public, anon, authenticated;
revoke all on function public.game_meta_check() from public, anon, authenticated;
revoke all on function public.members_photo_off_trg() from public, anon, authenticated;
revoke all on function public.mpg_stamp() from public, anon, authenticated;

-- ---- funzioni interne chiamate solo da funzioni SECURITY DEFINER (girano con i diritti del proprietario) o non usate ----
revoke all on function public.level_for_xp(integer) from public, anon, authenticated;
revoke all on function public.xp_for_level(integer) from public, anon, authenticated;
revoke all on function public.photo_path_norm(text) from public, anon, authenticated;
revoke all on function public.photo_path_valid(text, uuid) from public, anon, authenticated;
revoke all on function public.libro_norm(text) from public, anon, authenticated;

-- ---- funzioni usate nei vincoli CHECK: restano eseguibili dagli utenti che hanno fatto l'accesso ----
revoke all on function public.txt_ok(text, integer) from public, anon;
grant execute on function public.txt_ok(text, integer) to authenticated, service_role;
revoke all on function public.txt_arr_ok(text[], integer, integer) from public, anon;
grant execute on function public.txt_arr_ok(text[], integer, integer) to authenticated, service_role;
revoke all on function public.int_arr_ok(integer[], integer, integer, integer) from public, anon;
grant execute on function public.int_arr_ok(integer[], integer, integer, integer) to authenticated, service_role;
revoke all on function public.pg_valid_game_ids(text[]) from public, anon;
grant execute on function public.pg_valid_game_ids(text[]) to authenticated, service_role;
revoke all on function public.sf_valid_ids(text[], integer, integer) from public, anon;
grant execute on function public.sf_valid_ids(text[], integer, integer) to authenticated, service_role;
revoke all on function public.plays_scores_ok(jsonb) from public, anon;
grant execute on function public.plays_scores_ok(jsonb) to authenticated, service_role;

-- ---- nuove funzioni: non più eseguibili da PUBLIC per impostazione predefinita ----
-- Il permesso predefinito a PUBLIC è globale: va tolto senza IN SCHEMA (con IN SCHEMA non avrebbe effetto).
-- Vale per le funzioni create dal ruolo postgres, che è quello che crea le funzioni dell'app.
alter default privileges revoke execute on functions from public;
alter default privileges in schema public revoke execute on functions from anon;
