#!/usr/bin/env bash
# Prove sul database di TEST (richiedono il token Supabase in ~/.config/pergioco/supabase-token e la rete): NON fanno parte di test-all.sh.
# Le prove con scritture (db-test-v41.23/24) lavorano dentro una transazione che viene sempre annullata (RAISE finale), quindi non lasciano dati;
# prima di lanciarle conviene comunque un backup (vedi /workspace/pergioco-v41.23-work/backup-test-v4124.py).
# Mai produzione: gli script rifiutano l'ID del progetto di produzione.
set -u; cd "$(dirname "$0")/.."; rc=0
for t in db-test-v41.23.py db-test-v41.24.py db-test-v41.27.py db-test-v41.27.2.py db-test-v41.27.3.py db-test-sicurezza.py; do echo "== $t"; python3 "scripts/$t" || rc=1; done
exit $rc
