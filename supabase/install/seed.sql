-- =====================================================================================
-- PerGioco — dati iniziali MINIMI per una nuova associazione (nessun dato di PerGioco, nessun dato personale).
-- Si esegue DOPO schema.sql, dallo script scripts/installa-associazione.sh, che prima crea la tabella
-- temporanea _inst(k,v) con i parametri (già con le virgolette protette). Idempotente: non sovrascrive mai
-- impostazioni già presenti (se rilanciato dopo che l'associazione ha personalizzato logo, testi o informativa, non cambia nulla).
-- =====================================================================================
set client_min_messages = warning;
set search_path = public, extensions;

do $seed$
declare
  p jsonb := (select jsonb_object_agg(k, v) from _inst);
  brand jsonb; priv text;
begin
  if p is null or coalesce(p->>'nome','') = '' or coalesce(p->>'admin_email','') = '' then
    raise exception 'Parametri di installazione mancanti (nome, admin_email)';
  end if;

  -- primo superadmin: potrà registrarsi nell'app con questa email anche senza codice socio (poi crea gli altri soci)
  insert into public.admins(email, super) values (lower(btrim(p->>'admin_email')), true) on conflict (email) do nothing;

  -- identità dell'associazione (nome, colori, logo): modificabile poi dall'app, Altro > Configurazione
  brand := jsonb_build_object(
    'nome', p->>'nome', 'motto', coalesce(p->>'motto',''), 'citta', coalesce(p->>'citta',''),
    'email', coalesce(p->>'email',''), 'instagram', coalesce(p->>'instagram',''),
    'logo', p->>'logo', 'logo_barra', p->>'logo',
    'colori', jsonb_build_object('primario', p->>'c_primario', 'secondario', p->>'c_secondario', 'accento', p->>'c_accento', 'sfondo', p->>'c_sfondo'));
  if not public.brand_valid(brand) then raise exception 'Identità non valida (nome 2-40 caratteri, colori #RRGGBB, logo svg/png/jpeg/webp sotto 100 KB)'; end if;
  insert into public.app_settings(key, value) values ('brand', brand) on conflict (key) do nothing;

  insert into public.app_settings(key, value) values
    ('moduli', '{"coppa": {"desc": "Torneo svizzero dell''associazione", "nome": "Coppa", "attivo": true}, "libri": {"attivo": true}, "sfida": {"desc": "Torneo tra meccaniche (staff)", "nome": "Sfida", "attivo": false}}'::jsonb),
    ('testi', jsonb_build_object('ente_nome', left(coalesce(nullif(p->>'nome_completo',''), p->>'nome'), 80), 'ente_cf', '')),
    ('tavoli_cfg', '{"pieno_msg": "I tavoli {tipo} per questa serata sono al completo. Per ulteriori prenotazioni contatta lo staff nel gruppo WhatsApp.", "ora_default": "21:00", "whatsapp_url": ""}'::jsonb),
    ('gdr_rec', '{"rec": {"ore": {"nome": "Ore di gioco"}, "mese": {"nome": "Più sessioni in un mese"}, "master": {"nome": "Master più attivo"}, "oneshot": {"nome": "Più one-shot"}, "sistemi": {"nome": "Sistemi diversi"}, "campagne": {"nome": "Campagne concluse"}, "sessioni": {"nome": "Sessioni giocate"}}, "badge": {"gc1": {"desc": "Concludi una campagna", "nome": "Prima campagna", "soglia": 1}, "gc3": {"desc": "Concludi 3 campagne", "nome": "Saga completa", "soglia": 3}, "gh3": {"desc": "Accumula 3 ore di gioco di ruolo", "nome": "Primo veglione", "soglia": 3}, "gm1": {"desc": "Conduci la prima sessione da master", "nome": "Dietro lo schermo", "soglia": 1}, "gm5": {"desc": "Conduci 5 sessioni da master", "nome": "Narratore assiduo", "soglia": 5}, "go5": {"desc": "Gioca 5 one-shot", "nome": "Storia in una sera", "soglia": 5}, "gs1": {"desc": "Gioca la prima sessione GDR", "nome": "Prima sessione", "soglia": 1}, "gs5": {"desc": "Gioca 5 sessioni GDR", "nome": "Cantastorie", "soglia": 5}, "gy3": {"desc": "Prova 3 sistemi di gioco diversi", "nome": "Esploratore di mondi", "soglia": 3}, "gy8": {"desc": "Prova 8 sistemi di gioco diversi", "nome": "Atlante dei regni", "soglia": 8}, "gh10": {"desc": "Accumula 10 ore di gioco di ruolo", "nome": "Veglia notturna", "soglia": 10}, "gh30": {"desc": "Accumula 30 ore di gioco di ruolo", "nome": "Maratona epica", "soglia": 30}, "gm15": {"desc": "Conduci 15 sessioni da master", "nome": "Archimago della gilda", "soglia": 15}, "gmo4": {"desc": "Gioca 4 sessioni GDR nello stesso mese", "nome": "Mese d''avventura", "soglia": 4}, "gpg5": {"desc": "Interpreta 5 personaggi diversi", "nome": "Molteplici identità", "soglia": 5}, "gs10": {"desc": "Gioca 10 sessioni GDR", "nome": "Lanterna accesa", "soglia": 10}, "gs25": {"desc": "Gioca 25 sessioni GDR", "nome": "Veterano del dungeon", "soglia": 25}}, "attivo": true}'::jsonb),
    ('wrapped', jsonb_build_object('anno', extract(year from now())::int, 'attivo', false))
  on conflict (key) do nothing;

  -- informativa privacy: modello con segnaposto per il titolare (da far approvare prima dell'apertura ai soci)
  priv := p->>'privacy_modello';
  priv := replace(priv, '{{TITOLARE}}', coalesce(nullif(p->>'titolare',''), '[DA COMPLETARE: denominazione, sede e codice fiscale dell''associazione titolare del trattamento]'));
  priv := replace(priv, '{{EMAIL_CONTATTO}}', coalesce(nullif(p->>'email',''), '[DA COMPLETARE: email di contatto del titolare]'));
  priv := replace(priv, '{{FORNITORE_SW}}', coalesce(nullif(p->>'fornitore_sw',''), '[DA COMPLETARE: chi fornisce il software]'));
  priv := replace(priv, '{{HOSTING_WEB}}', coalesce(nullif(p->>'hosting_web',''), 'GitHub Pages'));
  perform set_config('pergioco.privacy_write', 'on', true);
  insert into public.app_settings(key, value)
  values ('privacy', jsonb_build_object('version', '1', 'text', priv, 'titolare', left(coalesce(p->>'titolare',''), 200), 'updated_at', now()))
  on conflict (key) do nothing;

  -- tipi di tavolo di base (modificabili dall'app)
  insert into public.table_types(id, nome, icona, sort, capacity_default, kind) values
    ('board', 'Giochi da tavolo', '🎲', 10, 5, 'board'),
    ('gdr', 'GDR', '🐉', 20, 3, 'gdr'),
    ('war', 'Wargame', '⚔️', 30, 2, 'war')
  on conflict (id) do nothing;
end $seed$;
