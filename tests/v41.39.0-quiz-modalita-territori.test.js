// node tests/v41.39.0-quiz-modalita-territori.test.js — v41.39.0: Modalità Conquista Territori (0019)
const fs=require('fs'),crypto=require('crypto');
const read=p=>fs.readFileSync(p,'utf8');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.error('FAIL:',m)};

const br=read('brand.js'),ix=read('index.html'),sw=read('sw.js'),av=read('avviso-db.js');
const mv=br.match(/APP_VERSION='([^']+)'/);const APP_VERSION=mv?mv[1]:'';
chk(APP_VERSION==='41.39.0'||/^41\.([4-9]\d)/.test(APP_VERSION),'APP_VERSION >= 41.39.0 ('+APP_VERSION+')');
chk(/DB_AGG_ATTESO=(19|[2-9]\d)/.test(av),'avviso-db.js: DB_AGG_ATTESO >= 19');
chk(/const C='pergioco-v41\.(39|[4-9]\d)/.test(sw),'sw.js: cache >= 41.39.0');
for(const f of ['styles.css','quiz.css','brand.js','quiz.js','avviso-db.js']){
 chk(new RegExp(f.replace('.','\\.')+'\\?v=41\\.(39|[4-9]\\d)').test(ix),'index.html: '+f+'?v>=41.39.0');
 chk(new RegExp(f.replace('.','\\.')+'\\?v=41\\.(39|[4-9]\\d)').test(sw),'sw.js: '+f+'?v>=41.39.0');
}

const s19=read('supabase/aggiornamenti/0019_quiz_modalita_territori.sql');
const schema=read('supabase/install/schema.sql');
chk(schema.includes(s19.trim())&&schema.includes(sha(s19)),'schema.sql contiene 0019 con checksum');
chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|pergioco\.org|assenza|vincenzo/i.test(s19),'0019 generica senza dati associazione');
chk(s19.includes("'territori'")&&s19.includes('territori_elaborata_idx'),'0019 estende modalita_gioco con territori e idempotenza');
chk(s19.includes('create table if not exists public.quiz_territori_esagoni')&&s19.includes('create table if not exists public.quiz_territori_mosse'),'0019 crea tabelle esagoni e mosse');
chk(s19.includes('alter table public.quiz_territori_esagoni enable row level security')&&s19.includes('alter table public.quiz_territori_mosse enable row level security'),'0019 attiva RLS su nuove tabelle');
chk(s19.includes('revoke all on table public.quiz_territori_esagoni from public, anon, authenticated')&&s19.includes('revoke all on table public.quiz_territori_mosse from public, anon, authenticated'),'0019 revoca accesso diretto alle tabelle');
chk(s19.includes('function public.quiz_territori_inizializza(p_sessione uuid)')&&s19.includes('function public.quiz_territori_elabora_round(p_sessione uuid)'),'0019 definisce helper plancia e round');
chk(s19.includes('revoke all on function public.quiz_territori_inizializza(uuid) from public, anon, authenticated')&&s19.includes('revoke all on function public.quiz_territori_elabora_round(uuid) from public, anon, authenticated'),'0019 revoca helper interni anche ad authenticated');
chk(s19.includes('function public.quiz_classifica_squadre_json(p_sessione uuid)')&&s19.includes("case when t.mod = 'territori' then t.territori else 0 end desc"),'0019 ordina classifica squadre per territori');
chk(s19.includes("if m = 'territori' and (not s.modalita_squadre"),'0019 rifiuta territori senza squadre lato server');
chk(s19.includes('order by p.punteggio desc, p.risposte_giuste desc'),'0019 mantiene EXP sui soli punti base');

const q=read('quiz.js'),css=read('quiz.css');
chk(q.includes('territoriProjHtml')&&q.includes('territoriPlayHtml')&&q.includes('Conquista Territori'),'quiz.js contiene vista Proiettore, Telefono e Regia per Conquista Territori');
chk(q.includes('Solo per la serata:')&&q.includes('EXP resta legata alle sole risposte giuste'),'quiz.js mostra nota solo-serata / EXP invariata');
chk(q.includes('qz-hex-anim')&&css.includes('@keyframes qzHexPop')&&css.includes('prefers-reduced-motion'),'animazione conquista solo su cambio stato + prefers-reduced-motion');
chk(!/\b(club|ludoteca)\b/i.test(q.slice(q.indexOf('v41.39.0'),q.indexOf('legaSceltaSquadra'))),'nessuna parola vietata nei nuovi testi');

console.log(ok+'/'+n+' v41.39.0-quiz-modalita-territori');
if(ok!==n)process.exit(1);
