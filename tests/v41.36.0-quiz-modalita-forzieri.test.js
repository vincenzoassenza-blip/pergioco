// node tests/v41.36.0-quiz-modalita-forzieri.test.js — v41.36.0: Modalità Forzieri & Carte Imprevisto (0016)
const {APP_VERSION,swCache,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};

chk(APP_VERSION==='41.36.0'||/^41\.(3[7-9]|[4-9]\d)/.test(APP_VERSION)||/^41\.(3[6-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.36.0 o successiva ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
const js=read('quiz.js'),css=read('quiz.css'),ix=read('index.html'),avd=read('avviso-db.js');
for(const f of ['quiz.css','quiz.js','brand.js','avviso-db.js'])
  chk(new RegExp(f.replace('.','\\.')+'\\?v=41\\.(3[6-9]|[4-9]\\d)').test(ix),'index.html: '+f+'?v>=41.36.0');
chk(+((avd.match(/DB_AGG_ATTESO=(\d+)/)||[])[1])>=16,'DB_AGG_ATTESO >= 16');

// 1) Migrazione 0016: colonne, tabella RLS, RPC sicure e idempotenti
const m=read('supabase/aggiornamenti/0016_quiz_modalita_forzieri.sql');
chk(m.includes("modalita_gioco text not null default 'classica'")&&m.includes("check (modalita_gioco in ('classica', 'forzieri'))"),'0016: modalita_gioco su quiz_sessioni');
chk(m.includes('punti_bonus integer not null default 0')&&m.includes('moltiplicatore_prossima numeric(3,2) not null default 1.00')&&m.includes('scudo_attivo boolean not null default false'),'0016: colonne bonus/moltiplicatore/scudo su quiz_partecipanti');
chk(m.includes('create table if not exists public.quiz_forzieri')&&m.includes('alter table public.quiz_forzieri enable row level security')&&m.includes('revoke all on table public.quiz_forzieri from public, anon, authenticated'),'0016: tabella quiz_forzieri con RLS chiusa');
chk(m.includes('create or replace function public.quiz_modalita_imposta(')&&m.includes('public.is_staff()')&&m.includes('public.require_privacy_ok()'),'0016: RPC quiz_modalita_imposta solo staff + privacy');
chk(m.includes('create or replace function public.quiz_forziere_apri(')&&m.includes("s.stato <> 'risposta_chiusa'")&&m.includes("s.modalita_gioco <> 'forzieri'"),'0016: RPC quiz_forziere_apri server-side con controlli stato e modalità');
for(const eff of ['bonus_250','moltiplicatore','scudo','regalo','scambio'])
  chk(m.includes("'"+eff+"'"),'0016: effetto '+eff+' presente');
chk(m.includes('rank() over (order by p.punteggio desc, p.risposte_giuste desc) pos'),'0016: EXP in quiz_regia(concludi) calcolata SOLO su p.punteggio (mai punti_bonus)');
chk(m.includes('delete from public.quiz_forzieri where sessione_id = s.id'),'0016: rigioca azzera quiz_forzieri');
chk(m.includes('public.rc_avatar_ok(m.avatar)')&&!m.includes('photo_url'),'0016: solo codice avatar app validato, mai photo_url');
chk(!/\$\$/.test(m),'0016: nessun delimitatore $$');
chk(m.includes('revoke all on function public.quiz_forziere_apri(uuid, int) from public, anon')&&m.includes('grant execute on function public.quiz_forziere_apri(uuid, int) to authenticated'),'0016: privilegi quiz_forziere_apri');
chk(m.includes('revoke all on function public.quiz_modalita_imposta(uuid, text) from public, anon')&&m.includes('grant execute on function public.quiz_modalita_imposta(uuid, text) to authenticated'),'0016: privilegi quiz_modalita_imposta');

// 2) Schema di installazione allineato a 0016
const sch=read('supabase/install/schema.sql');
chk(sch.includes('-- ---- aggiornamento 0016 ')&&sch.includes("values (16, '0016_quiz_modalita_forzieri.sql'"),'schema.sql allineato a 0016');

// 3) UI Telefono, Proiettore e Regia in quiz.js + quiz.css
chk(js.includes('quiz_modalita_imposta')&&js.includes('name="qzmodgioco"'),'Regia: selettore modalità Classica / Forzieri & Imprevisti');
chk(js.includes('quiz_forziere_apri')&&js.includes('forzieriPlayHtml')&&js.includes('forzieriProjHtml'),'UI: Telefono (3 forzieri + timer) e Proiettore (feed sala)');
chk(js.includes('statoForzieriBadgeHtml')&&js.includes('×1,5 attivo')&&js.includes('Scudo attivo'),'UI Telefono: badge di stato attivi (×1,5, Scudo)');
chk(js.includes('Forzieri &amp; Imprevisti')&&js.includes('EXP resta sulle risposte giuste'),'UI: badge modalità e nota EXP');
chk(css.includes('.qz-fz-card.open.qz-anim')&&css.includes('@keyframes qzFzFlip')&&css.includes('@media (prefers-reduced-motion: reduce)'),'CSS: animazione flip forziere e prefers-reduced-motion');

// 4) Nessuna parola vietata
for(const [nm,src] of [['quiz.js',js],['quiz.css',css],['0016',m]])
  chk(!/\b(club|ludoteca)\b/i.test(src),nm+': niente club/ludoteca');

console.log('v41.36.0-quiz-modalita-forzieri: '+ok+'/'+n);process.exit(ok===n?0:1);
