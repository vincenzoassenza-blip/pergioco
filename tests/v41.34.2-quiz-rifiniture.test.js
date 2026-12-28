// node tests/v41.34.2-quiz-rifiniture.test.js — v41.34.2: conferma «Termina» sopra il quiz, Stima comoda, Tempo guida allineato,
// punti parziali su «Seleziona tutte le giuste» (0013), spiegazioni dei formati e Scommessa spiegata, libreria su mobile, singolare/plurale.
const {APP_VERSION,swCache,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
chk(APP_VERSION==='41.34.2'||/^41\.(3[5-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.34.2 o successiva ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
const js=read('quiz.js'),ws=read('quiz-settimanali.js'),css=read('quiz.css'),ix=read('index.html'),sw=read('sw.js');
for(const f of ['styles.css','quiz.css','quiz.js','quiz-settimanali.js','brand.js'])
  chk(new RegExp(f.replace('.','\\.')+'\\?v=41\\.34\\.2').test(ix),'index.html: '+f+'?v=41.34.2');
chk(/quiz-settimanali\.js\?v=41\.34\.2/.test(sw),'sw.js: quiz-settimanali.js?v=41.34.2');

// 1) conferma «Termina e mostra il podio finale» sopra la schermata del quiz
const av=js.slice(js.indexOf('async function apriVista('),js.indexOf('async function aggiorna('));
chk(av.includes("document.body.classList.add('qz-open')"),'apriVista aggiunge qz-open al body');
chk(/body\.qz-open \.mdl\{z-index:9300\}/.test(css),'body.qz-open .mdl sopra .qz (9300)');
chk((js.match(/await modal\('Terminare il quiz\?/g)||[]).length>=2,'conferma di fine quiz presente su Telecomando e Proiettore');

// 2) Stima comoda (live e settimanali)
for(const [nome,src] of [['live',js],['settimanali',ws]]){
  chk(src.includes('data-stn')&&src.includes('type="number" inputmode="decimal"'),nome+': campo numerico editabile');
  chk(src.includes('class="qz-stima-sl"'),nome+': slider su riga dedicata');
  chk(src.includes('data-stm10')&&src.includes('data-stp10'),nome+': −10/+10');
  chk(src.includes('pointerdown')&&src.includes('tenuto'),nome+': pressione prolungata su −/+');
}
chk(/\.qz-stima input\[type=range\]\.qz-stima-sl\{[^}]*width:100%/.test(css),'slider a tutta larghezza');
chk(/\.qz-stima-btns \.qz-pm\{flex:0 0 auto;width:52px/.test(css),'pulsanti −/+ compatti');
chk(!js.includes('class="qz-btn sec qz-pm" data-stm aria-label="Diminuisci"\'+(dis?\' disabled\':\'\')+\'>−</button>\'+\n   \'<input type="range" data-str'),'vecchio layout con −/+ ai lati dello slider rimosso');

// 3) Tempo guida allineato
chk(js.includes('<div class="qz-dhead">\'+timerHtml()'),'intestazione domanda del telefono con qz-dhead');
chk(/\.qz-phone \.qz-dhead\{display:flex;align-items:center/.test(css),'qz-dhead allineata');

// 4) punti parziali 0013
const m=read('supabase/aggiornamenti/0013_quiz_multipla_parziale.sql');
chk(m.includes('create or replace function public.quiz_multipla_parziale'),'0013: funzione punti parziali');
chk((m.match(/quiz_multipla_parziale\(d\.corrette, risp, d\.punti_doppi, sc\)/g)||[]).length===2,'0013: usata da quiz_rispondi e quiz_async_rispondi');
chk(m.includes('1000 * 0.35 * (trovate - sbagliate)::numeric / tot'),'0013: formula 35% × (giuste − sbagliate) / tot');
chk(m.includes('trovate <= sbagliate'),'0013: errori >= giuste → 0');
chk((m.match(/\$function\$/g)||[]).length>=6&&!/\$\$/.test(m.replace(/\$function\$/g,'')),'0013: corpo funzioni con $function$');
chk(/revoke all on function public\.quiz_multipla_parziale[^;]*from public, anon, authenticated/.test(m),'0013: funzione interna non eseguibile dai client');
chk(/grant execute on function public\.quiz_rispondi\(uuid, uuid, jsonb, text\) to authenticated/.test(m)&&/revoke all on function public\.quiz_rispondi\(uuid, uuid, jsonb, text\) from public, anon/.test(m),'0013: permessi quiz_rispondi');
chk((m.match(/require_privacy_ok\(\)/g)||[]).length===2,'0013: require_privacy_ok nelle due RPC');
chk(read('supabase/install/schema.sql').includes('-- ---- aggiornamento 0013 '),'schema di installazione con 0013');
chk(+((read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1])>=13,'DB_AGG_ATTESO >= 13');
chk(js.includes('Risposta parziale: +'),'live: messaggio «Risposta parziale»');
chk(ws.includes("'Risposta parziale: +'"),'settimanali: messaggio «Risposta parziale»');

// 5) spiegazioni e Scommessa
for(const [nome,src] of [['live',js],['settimanali',ws]]){
  for(const k of ['multipla_tutti','vero_falso','sondaggio','pin','stima','ordine'])
    chk(new RegExp('\\n\\s+'+k+':\'').test(src.slice(src.indexOf('const SPIEGA='),src.indexOf('const SC_TESTO='))),nome+': spiegazione per '+k);
  chk(src.includes('data-help')&&src.includes('spiegazioneHtml(d,'),'nome: fascia spiegazione con ?');
  chk(src.includes('data-sc-nota')&&src.includes('perdi metà dei punti della domanda'),nome+': Scommessa spiegata, anche la penalità dell\'Alto');
}
chk(js.includes('spiegazioneHtml(d,V.spieg)')&&ws.includes('spiegazioneHtml(d,g.spieg)'),'fascia mostrata durante la domanda');

// 6) libreria mobile e plurali
chk(/\.qzset-item \.qzset-bar\{flex-wrap:nowrap/.test(css),'libreria mobile: 3 pulsanti su una riga');
chk(!/n_immagini\)?\+' immagini/.test(js)&&!/n_domande\+' domande/.test(js+ws),'niente «1 immagini» / «1 domande»');
chk(js.includes("===1?'immagine':'immagini'")&&js.includes("===1?'domanda':'domande'"),'singolare/plurale nella finestra Quiz dell\'evento');
console.log('v41.34.2-quiz-rifiniture: '+ok+'/'+n);process.exit(ok===n?0:1);
