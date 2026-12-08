# Sorgente, non eseguire:  . scripts/lib-pg-locale.sh
# Avvia (se serve) un Postgres LOCALE usa-e-getta per i test di installazione. Nessuna rete, nessun progetto Supabase.
PG_BIN="$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)"
export PATH="$PG_BIN:$PATH"
PGL_DIR="${PERGIOCO_PG_DIR:-/tmp/pergioco-pg-locale}"
PGL_PORT="${PERGIOCO_PG_PORT:-54329}"
PGL_SOCK="$PGL_DIR/sock"
export PGHOST="$PGL_SOCK" PGPORT="$PGL_PORT" PGUSER=postgres
pgl_start() {
  command -v initdb >/dev/null || { echo "Postgres non installato (serve il pacchetto postgresql)"; return 1; }
  if [ ! -d "$PGL_DIR/data" ]; then
    mkdir -p "$PGL_SOCK"; initdb -D "$PGL_DIR/data" -U postgres --auth=trust -E UTF8 >/dev/null
  fi
  pg_isready -q || pg_ctl -D "$PGL_DIR/data" -o "-p $PGL_PORT -k $PGL_SOCK -c listen_addresses=''" -l "$PGL_DIR/log" -w start >/dev/null
}
pgl_stop() { pg_ctl -D "$PGL_DIR/data" -m fast stop >/dev/null 2>&1 || true; }
pgl_reset_db() { # $1 = nome db
  psql -qAt -d postgres -c "drop database if exists $1 with (force)" -c "create database $1" >/dev/null
  psql -q -d "$1" -v ON_ERROR_STOP=1 -f "$(dirname "${BASH_SOURCE[0]}")/../supabase/install/emulazione-supabase.sql" >/dev/null
}
