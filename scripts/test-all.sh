#!/usr/bin/env bash
# Suite completa (unit + Playwright), in parallelo. Obbligatoria e verde prima di ogni pubblicazione.
# Uso: scripts/test-all.sh [-j CORSIE] [-t SECONDI] [filtro ...]   oppure   npm test
# Dettagli (porte per corsia, log per test, riprova dei blocchi, tempi): scripts/test-runner.py
exec python3 "$(dirname "$0")/test-runner.py" "$@"
