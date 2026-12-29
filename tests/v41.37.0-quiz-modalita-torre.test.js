// node tests/v41.37.0-quiz-modalita-torre.test.js — v41.37.0: Modalità Torre di Scatole (0017)
const crypto=require('crypto'),{APP_VERSION,swCache,read}=require('./appver');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};

chk(APP_VERSION==='41.37.0'||/^41\.(3[8-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION >= 41.37.0 ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
const js=read('quiz.js'),css=read('quiz.css'),ix=read('index.html'),avd=read('avviso-db.js');
for(const f of ['styles.css','quiz.css','quiz.js','brand.js','avviso-db.js'])
  chk(new RegExp(f.replace('.','\\.')+'\\?v=41\\.(3[7-9]|[4-9]\\d)').test(ix),'index.html: '+f+'?v>=41.37.0');
chk(+((avd.match(/DB_AGG_ATTESO=(\d+)/)||[])[1])>=17,'DB_AGG_ATTESO >= 17');

// 1) Migrazione 0017 e schema.sql
const m17=read('supabase/aggiornamenti/0017_quiz_modalita_torre.sql');
const schema=read('supabase/install/schema.sql');
chk(schema.includes(m17.trim())&&schema.includes(sha(m17)),'schema.sql contiene 0017 con checksum');
chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|pergioco\.org|assenza|vincenzo/i.test(m17),'0017 generica, senza dati associazione');
chk(/quiz_sessioni_modalita_gioco_chk[\s\S]*'torre'/.test(m17),'0017: modalita_gioco estesa con torre');
chk(/create table if not exists public\.quiz_torre_squadre/.test(m17)&&/create table if not exists public\.quiz_torre_carte/.test(m17),'0017: tabelle quiz_torre_squadre e quiz_torre_carte');
chk(/alter table public\.quiz_torre_squadre enable row level security/.test(m17)&&/revoke all on table public\.quiz_torre_squadre from public, anon, authenticated/.test(m17),'0017: RLS e nessun accesso diretto su quiz_torre_squadre');
chk(/alter table public\.quiz_torre_carte enable row level security/.test(m17)&&/revoke all on table public\.quiz_torre_carte from public, anon, authenticated/.test(m17),'0017: RLS e nessun accesso diretto su quiz_torre_carte');
chk(/create or replace function public\.quiz_torre_carta_scegli\(/.test(m17),'0017: RPC quiz_torre_carta_scegli');
chk(/pg_advisory_xact_lock/.test(m17),'0017: advisory lock per serializzare scelte/furti concorrenti');
chk(/perform public\.require_privacy_ok\(\)/.test(m17),'0017: require_privacy_ok nelle RPC');
chk(/revoke all on function public\.quiz_torre_applica_carta/.test(m17)&&/revoke all on function public\.quiz_torre_elabora_domanda/.test(m17),'0017: helper interni revocati anche ad authenticated');
chk(/revoke all on function public\.quiz_torre_carta_scegli\(uuid, text\) from public, anon/.test(m17)&&/grant execute on function public\.quiz_torre_carta_scegli\(uuid, text\) to authenticated/.test(m17),'0017: privilegi quiz_torre_carta_scegli solo authenticated');
chk(/order by p\.punteggio desc, p\.risposte_giuste desc/.test(m17),'0017: EXP in concludi calcolata SOLO su punti base (mai su scatole)');

// 2) UI: Regia con descrizioni, Telefono 3 carte scoperte + timer 8s, Proiettore torri di scatole
chk(/Torre di Scatole/.test(js)&&/quiz_torre_carta_scegli/.test(js),'quiz.js: modalità Torre di Scatole e RPC carta');
chk(/Scatola Gigante ×2/.test(js)&&/Scudo anti-crollo/.test(js)&&/Ruba 1 scatola/.test(js),'quiz.js: 3 carte scoperte');
chk(/Solo per la serata:.*scatole.*EXP/.test(js),'quiz.js: nota bonus solo serata / EXP invariata');
chk(/\.qz-tr-arena/.test(css)&&/prefers-reduced-motion/.test(css),'quiz.css: stile Torre e prefers-reduced-motion');
chk(!/\b(club|ludoteca)\b/i.test(js.replace(/\/\/.*$/gm,'')),'quiz.js: nessuna parola vietata');

console.log(ok+'/'+n+' v41.37.0-quiz-modalita-torre');
if(ok!==n)process.exit(1);
