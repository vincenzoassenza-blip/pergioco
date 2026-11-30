# Sorgente, non eseguire:  . scripts/lib-supabase-token.sh
# Carica SUPABASE_ACCESS_TOKEN dall'ambiente, oppure dal file persistente
# fuori dal repo ($HOME/.config/pergioco/supabase-token, mode 600).
# Non stampare mai il valore.
if [ -z "${SUPABASE_ACCESS_TOKEN:-}" ]; then
  _pg_tok="${PERGIOCO_SUPABASE_TOKEN_FILE:-$HOME/.config/pergioco/supabase-token}"
  if [ -f "$_pg_tok" ]; then
    SUPABASE_ACCESS_TOKEN="$(cat "$_pg_tok")"
    export SUPABASE_ACCESS_TOKEN
  fi
  unset _pg_tok
fi
