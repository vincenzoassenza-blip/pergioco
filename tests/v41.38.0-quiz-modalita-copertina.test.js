// node tests/v41.38.0-quiz-modalita-copertina.test.js — v41.38.0: Modalità Copertina Misteriosa (0018)
const crypto=require('crypto'),{APP_VERSION,swCache,read}=require('./appver');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};

chk(APP_VERSION==='41.38.0'||/^41\.(39|[4-9]\d)/.test(APP_VERSION),'APP_VERSION >= 41.38.0 ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
const js=read('quiz.js'),css=read('quiz.css'),ix=read('index.html'),avd=read('avviso-db.js');
for(const f of ['styles.css','quiz.css','quiz.js','brand.js','avviso-db.js'])
  chk(new RegExp(f.replace('.','\\.')+'\\?v=41\\.(3[8-9]|[4-9]\\d)').test(ix),'index.html: '+f+'?v>=41.38.0');
chk(+((avd.match(/DB_AGG_ATTESO=(\d+)/)||[])[1])>=18,'DB_AGG_ATTESO >= 18');

const m18=read('supabase/aggiornamenti/0018_quiz_modalita_copertina.sql');
const schema=read('supabase/install/schema.sql');
chk(schema.includes(m18.trim())&&schema.includes(sha(m18)),'schema.sql contiene 0018 con checksum');
chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|pergioco\.org|assenza|vincenzo/i.test(m18),'0018 generica, senza dati associazione');
chk(/quiz_sessioni_modalita_gioco_chk[\s\S]*'copertina'/.test(m18),'0018: modalita_gioco estesa con copertina');
chk(/create table if not exists public\.quiz_copertina_tentativi/.test(m18),'0018: tabella quiz_copertina_tentativi');
chk(/primary key \(sessione_id, partecipante_id\)/.test(m18),'0018: tentativo unico per giocatore per partita');
chk(/alter table public\.quiz_copertina_tentativi enable row level security/.test(m18)&&/revoke all on table public\.quiz_copertina_tentativi from public, anon, authenticated/.test(m18),'0018: RLS e nessun accesso diretto su quiz_copertina_tentativi');
chk(/create or replace function public\.quiz_copertina_imposta\(/.test(m18)&&/create or replace function public\.quiz_copertina_tenta\(/.test(m18),'0018: RPC copertina_imposta e copertina_tenta');
chk(/case when p_staff or s\.stato = 'conclusa' then s\.copertina_immagine else null end/.test(m18),'0018: immagine MAI esposta ai telefoni prima di conclusa');
chk(/case when s\.stato = 'conclusa' or \(p_staff and s\.stato in \('bozza','lobby'\)\) then s\.copertina_corretta else null end/.test(m18),'0018: risposta giusta MAI esposta durante la partita');
chk(/least\(14, s\.copertina_scoperte \+ 2\)/.test(m18),'0018: scopre 2 tessere a domanda lasciandone almeno 2 coperte');
chk(/revoke all on function public\.quiz_copertina_scopri_round\(uuid\) from public, anon, authenticated/.test(m18),'0018: helper interno revocato anche ad authenticated');
chk(/order by p\.punteggio desc, p\.risposte_giuste desc/.test(m18),'0018: EXP invariata sui soli punti base');

chk(/Copertina Misteriosa/.test(js)&&/quiz_copertina_imposta/.test(js)&&/quiz_copertina_tenta/.test(js),'quiz.js: UI Copertina Misteriosa e RPC');
chk(/Solo per la serata:.*Copertina Misteriosa.*EXP/.test(js),'quiz.js: nota bonus solo serata / EXP invariata');
chk(/\.qz-cop-grid/.test(css)&&/prefers-reduced-motion/.test(css),'quiz.css: griglia 4x4 e prefers-reduced-motion');
chk(!/\b(club|ludoteca)\b/i.test(js.replace(/\/\/.*$/gm,'')),'quiz.js: nessuna parola vietata');

console.log(ok+'/'+n+' v41.38.0-quiz-modalita-copertina');
if(ok!==n)process.exit(1);
