#!/usr/bin/env bash
# Applica gli aggiornamenti numerati (supabase/aggiornamenti) mancanti al database di una associazione, con backup prima.
# Esempi:
#   scripts/aggiorna-associazione.sh --ref REF --backup-dir /percorso/backup            (API di gestione, token in SUPABASE_ACCESS_TOKEN o nel file persistente)
#   scripts/aggiorna-associazione.sh --db-url 'postgresql://…' --backup-dir /percorso/backup
#   aggiungere --dry-run per vedere cosa verrebbe applicato senza scrivere nulla.
# Per il progetto di produzione di PerGioco serve in più --consenti-produzione (solo con il via esplicito di Vincenzo).
# Dettagli e regole: python3 scripts/aggiorna-associazione.py --help. Il token e le password non vengono mai stampati.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/lib-supabase-token.sh
exec python3 scripts/aggiorna-associazione.py "$@"
