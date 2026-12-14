// v41.28.2 — CORS delle funzioni BGG: origini ammesse dal segreto ALLOWED_ORIGINS (elenco separato da virgole,
// es. "https://app.esempio.it,https://nome.github.io"). Nessun nome o indirizzo di una singola associazione nel codice.
// Se il segreto manca o è vuoto nessuna origine del browser è ammessa. Un'origine sconosciuta non riceve l'intestazione
// Access-Control-Allow-Origin (il browser blocca la risposta). Le richieste senza Origin (server, cron) non sono toccate.
export function allowedOrigins(raw: string | undefined | null): string[] {
  return String(raw || "").split(",").map((s) => s.trim().replace(/\/+$/, "")).filter((s) => /^https?:\/\/[a-z0-9.-]+(:\d{1,5})?$/i.test(s)).slice(0, 20);
}
export function corsHeaders(origin: string | null, raw: string | undefined | null = typeof Deno !== "undefined" ? Deno.env.get("ALLOWED_ORIGINS") : undefined) {
  const list = allowedOrigins(raw);
  const h: Record<string, string> = {
    "Access-Control-Allow-Headers": "authorization, content-type, apikey, x-client-info",
    "Access-Control-Allow-Methods": "POST, OPTIONS", Vary: "Origin",
  };
  if (origin && list.includes(origin.replace(/\/+$/, ""))) h["Access-Control-Allow-Origin"] = origin;
  return h;
}
