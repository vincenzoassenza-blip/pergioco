// node tests/v41.35.0-quiz-effetti-precisione-squadre.test.js — v41.35.0: Podio 3->2->1, Reveal+Feedback, Audio Proiettore, Avatar meeple, Precisione, Squadre Somma (0015)
const {APP_VERSION,swCache,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};

chk(APP_VERSION==='41.35.0'||/^41\.(3[6-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.35.0 o successiva ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
const js=read('quiz.js'),css=read('quiz.css'),ix=read('index.html'),avd=read('avviso-db.js');
for(const f of ['quiz.css','quiz.js','brand.js','avviso-db.js'])
  chk(new RegExp(f.replace('.','\\.')+'\\?v=41\\.(3[5-9]|[4-9]\\d)').test(ix),'index.html: '+f+'?v>=41.35.0');
chk(+((avd.match(/DB_AGG_ATTESO=(\d+)/)||[])[1])>=15,'DB_AGG_ATTESO >= 15');

// 1) Podio 3° -> 2° -> 1° con suspense, coppa PGICO e prefers-reduced-motion
const d3=parseFloat((css.match(/\.qz-podio\.qz-anim \.qz-pd\.p3 \.qz-pb\{animation-delay:([0-9.]+)s/)||[])[1]);
const d2=parseFloat((css.match(/\.qz-podio\.qz-anim \.qz-pd\.p2 \.qz-pb\{animation-delay:([0-9.]+)s/)||[])[1]);
const d1=parseFloat((css.match(/\.qz-podio\.qz-anim \.qz-pd\.p1 \.qz-pb\{animation-delay:([0-9.]+)s/)||[])[1]);
chk(d3<d2&&d2<d1&&(d1-d2)>=0.8,'podio: ordine 3° ('+d3+'s) -> 2° ('+d2+'s) -> pausa -> 1° ('+d1+'s)');
chk(js.includes('img/ricompense/icone/coppa.svg'),'podio: coppa PGICO sul 1° posto');
chk(css.includes('@media (prefers-reduced-motion: reduce)'),'CSS: rispetta prefers-reduced-motion');

// 2) Reveal + feedback telefono + scritta rapida tipo domanda + animazioni solo al cambio stato
chk(js.includes('V.animKey')&&js.includes('V.nuovoStato'),'animazioni: tracciate solo al cambio stato/domanda');
chk(css.includes('@keyframes qzBarSu{from{transform:scaleX(0)')&&!css.includes('transition:width .9s'),'reveal barre: solo transform/opacity (scaleX)');
chk(js.includes('qz-tipo-banner')&&js.includes('TIPI[d.tipo]'),'domanda aperta: scritta rapida tipo domanda senza pausa');
chk(js.includes('qz-pts-pop')&&js.includes('posPillHtml')&&js.includes('distanza_sopra')&&js.includes('posto_sopra'),'feedback telefono: +punti animati, posizione e distanza dal posto sopra');

// 3) Audio opzionale solo Proiettore, spento di default
chk(js.includes('audioOn:false')&&js.includes('data-qz-audio')&&js.includes('Audio OFF')&&js.includes('Audio ON'),'audio Proiettore: spento di default con tasto 1-click');
chk(js.includes("V.ruolo==='proj'&&V.audioOn")&&js.includes('AudioContext'),'audio: Web Audio API solo su Proiettore');

// 4) Avatar app/meeple (mai foto profilo private)
chk(js.includes('img/ricompense/avatar/')&&js.includes('avCodice')&&!js.includes('photo_url'),'avatar: solo meeple/avatar app, mai photo_url');

// 5) Precisione + Squadre Somma (affiancata alla media)
chk(js.includes('data-precatt')&&js.includes('quiz_precisione_imposta')&&js.includes('modalita_precisione'),'UI Precisione: toggle staff e badge');
chk(js.includes('name="qzsqcalc"')&&js.includes('Squadre · Media')&&js.includes('Squadre · Somma')&&js.includes('p_calcolo'),'UI Squadre: opzione Somma affiancata alla Media');

// 6) Migrazione 0015 e schema.sql
const m=read('supabase/aggiornamenti/0015_quiz_effetti_precisione_squadre.sql');
chk(m.includes('modalita_precisione boolean not null default false'),'0015: colonna modalita_precisione');
chk(m.includes("squadre_calcolo text not null default 'media'")&&m.includes("check (squadre_calcolo in ('media', 'somma'))"),'0015: colonna squadre_calcolo con check');
chk(m.includes('p_precisione boolean default false')&&m.includes('if coalesce(p_precisione, false) then'),'0015: quiz_punti_calc con p_precisione');
chk(m.includes('create or replace function public.quiz_precisione_imposta('),'0015: RPC quiz_precisione_imposta');
chk(m.includes('create or replace function public.quiz_squadre_imposta(')&&m.includes('p_calcolo text default null'),'0015: quiz_squadre_imposta con p_calcolo');
chk(m.includes('public.rc_avatar_ok(m.avatar)')&&!m.includes('photo_url'),'0015: espone solo codice avatar app validato, mai photo_url');
chk(!/\$\$/.test(m),'0015: nessun delimitatore $$');
chk(m.includes('revoke all on function public.quiz_punti_calc(numeric, integer, integer, boolean, text, boolean) from public, anon, authenticated'),'0015: quiz_punti_calc revocata ai client');
chk(m.includes('revoke all on function public.quiz_classifica_squadre_json(uuid) from public, anon, authenticated'),'0015: quiz_classifica_squadre_json revocata ai client');
chk(m.includes('revoke all on function public.quiz_precisione_imposta(uuid, boolean) from public, anon')&&m.includes('grant execute on function public.quiz_precisione_imposta(uuid, boolean) to authenticated'),'0015: privilegi quiz_precisione_imposta');
chk(m.includes('revoke all on function public.quiz_squadre_imposta(uuid, boolean, jsonb, text) from public, anon')&&m.includes('grant execute on function public.quiz_squadre_imposta(uuid, boolean, jsonb, text) to authenticated'),'0015: privilegi quiz_squadre_imposta');
const sch=read('supabase/install/schema.sql');
chk(sch.includes('-- ---- aggiornamento 0015 ')&&sch.includes("values (15, '0015_quiz_effetti_precisione_squadre.sql'"),'schema.sql allineato a 0015');

// 7) Nessuna parola vietata
for(const [nm,src] of [['quiz.js',js],['quiz.css',css],['0015',m]])
  chk(!/\b(club|ludoteca)\b/i.test(src),nm+': niente club/ludoteca');

console.log('v41.35.0-quiz-effetti-precisione-squadre: '+ok+'/'+n);process.exit(ok===n?0:1);
