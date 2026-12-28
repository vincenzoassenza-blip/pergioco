// node tests/v41.34.1-quiz-layout-proiettore.test.js — v41.34.1: modale «Quiz dell'evento» ordinata; Proiettore con «Telecomando» in nuova finestra e comandi rapidi a scomparsa (solo staff, senza risposte).
const {APP_VERSION,swCache,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
chk(APP_VERSION==='41.34.1'||/^41\.(3[5-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.34.1 o successiva ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
const js=read('quiz.js'),css=read('quiz.css'),ix=read('index.html');
chk(/quiz\.css\?v=41\.34\.1/.test(ix)&&/quiz\.js\?v=41\.34\.1/.test(ix),'quiz.css e quiz.js con ?v=41.34.1 in index.html');
// modale
chk(js.includes('class="qzset-opt"')&&js.includes('class="qzset-cur"')&&js.includes('class="qzset-hd"')&&js.includes('class="qzset-foot"'),'modale Quiz dell\'evento con card, opzioni, intestazione libreria e footer');
chk(/\.qzset \.qzset-opt input\[type=radio\]\{width:18px[^}]*flex:0 0 18px/.test(css),'radio della libreria con larghezza fissa (non 100%)');
chk(/\.qzset-hd\{display:flex;justify-content:space-between/.test(css),'intestazione «Libreria quiz» con pulsante a destra');
chk(!/club|ludoteca/i.test(js.slice(js.indexOf('impostazioni(e,info){'),js.indexOf('// ---------- editor'))),'nessuna parola club/ludoteca nella modale');
// proiettore
chk(js.includes('data-qz-telecomando')&&js.includes('data-qz-cmd'),'pulsanti Telecomando e Comandi sul Proiettore');
chk(/function testaProj\(\)\{if\(!V\|\|V\.ruolo!=='proj'\|\|!staff\(\)\)return ''/.test(js),'pulsanti del Proiettore solo per lo staff');
chk(js.includes("location.origin+location.pathname+'?quiz_regia='+encodeURIComponent(v.sid)")&&js.includes("window.open(u,'_blank','noopener')"),'URL del Telecomando relativo alla pagina corrente, nuova finestra');
chk(js.includes("searchParams.delete('quiz_regia')")&&js.includes('history.replaceState'),'parametro quiz_regia ripulito dopo l\'apertura');
chk(/if\(!staff\(\)\)\{toast\('Il Telecomando Regia è riservato allo staff'\);return\}/.test(js),'link quiz_regia apre il Telecomando solo allo staff');
const ap=js.slice(js.indexOf('function azioniProj'),js.indexOf('function barraProj'));
chk(ap.includes("'Apri la lobby'")&&ap.includes("'Inizia: apri la prima domanda'")&&ap.includes("'Chiudi domanda e mostra risposta'")&&ap.includes("'Mostra classifica / Podio'")&&ap.includes("'Prossima domanda'")&&ap.includes("'Termina e mostra il podio finale'")&&ap.includes("'Riapri la lobby"),'azioni rapide per ogni stato');
const bp=js.slice(js.indexOf('function barraProj'),js.indexOf('function legaProj'));
chk(!/corrett|staff-corr|soluzione/.test(ap+bp),'la barra comandi del Proiettore non mostra la risposta giusta');
chk(bp.includes('!V.projCmd'),'barra comandi chiusa finché non si apre');
chk(js.includes("a==='concludi'&&!await modal('Terminare il quiz?"),'conferma prima di terminare');
chk(!js.includes('V.projCmd=false'),'stato aperto/chiuso conservato tra i ridisegni');
console.log('v41.34.1-quiz-layout-proiettore: '+ok+'/'+n);process.exit(ok===n?0:1);
