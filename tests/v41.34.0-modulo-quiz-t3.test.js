// node tests/v41.34.0-modulo-quiz-t3.test.js — v41.34.0: Modulo Quiz Tappa 3 (aggiornamenti 0011/0012: pin, stima, ordine, scommessa, squadre, Import/Export JSON).
const fs=require('fs'),path=require('path'),crypto=require('crypto');
const {APP_VERSION,swCache,hasAsset,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const ROOT=path.join(__dirname,'..');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');

chk(/^41\.(3[4-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.34.0 o successiva ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
chk(hasAsset('quiz.js')&&hasAsset('quiz-settimanali.js'),'quiz.js e quiz-settimanali.js in index.html e sw.js con ?v=');

// migrazioni
const AG=path.join(ROOT,'supabase','aggiornamenti');
const files=fs.readdirSync(AG).filter(f=>/^\d{4}_.*\.sql$/.test(f)).sort();
chk(files.includes('0011_modulo_quiz_t3.sql')&&files.includes('0012_modulo_quiz_t3_fix.sql'),'presenti 0011 e 0012');
chk(+files[files.length-1].slice(0,4)>=12,'ultimo aggiornamento numerato >= 0012');
chk(+(read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1]>=12,'DB_AGG_ATTESO >= 12');
const s11=fs.readFileSync(path.join(AG,'0011_modulo_quiz_t3.sql'),'utf8'),s12=fs.readFileSync(path.join(AG,'0012_modulo_quiz_t3_fix.sql'),'utf8');
const schema=read('supabase/install/schema.sql');
for(const [f,s] of [['0011',s11],['0012',s12]]){
  chk(schema.includes(s.trim())&&schema.includes(sha(s)),'schema di installazione contiene '+f+' con checksum');
  chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|pergioco\.org|assenza|vincenzo/i.test(s),f+' generica, senza dati dell\'associazione');
  chk(!/grant [^;]*\bto\b[^;]*\banon\b/i.test(s)&&!/grant\s[^;]*\bto\s+(?:public\b|[^;]*,\s*public\b)/i.test(s),f+': nessun grant ad anon o PUBLIC');
  const defs=s.split(/create or replace function /).slice(1);
  const bad=defs.filter(d=>/security definer/.test(d.split(/as \$\w*\$/)[0])&&!/set search_path = public, pg_temp/.test(d.split(/as \$\w*\$/)[0]));
  chk(bad.length===0,f+': ogni SECURITY DEFINER ha search_path fisso');
}
for(const tb of ['quiz_libreria_domande','quiz_sessione_domande'])
  chk(new RegExp('alter table public\\.'+tb+' add column if not exists config jsonb').test(s11)&&new RegExp('alter table public\\.'+tb+' add column if not exists scommessa boolean').test(s11),'0011: colonne config e scommessa su '+tb);
for(const tipo of ['pin','stima','ordine']) chk(new RegExp("'"+tipo+"'").test(s11),'0011: tipo '+tipo);
for(const f of ['quiz_squadre_imposta','quiz_squadra_scegli','quiz_classifica_squadre_json']) chk(s11.includes('function public.'+f+'('),'0011: funzione '+f);
chk(/function public\.quiz_ordine_da_mostrato\(/.test(s12),'0012: ordine mostrato riportato agli indici originali');
const ta=read('scripts/test-aggiornamenti.sh');
chk(/0014_prova_tabella/.test(ta)&&/0015_prova_errore/.test(ta)&&!/0011_prova|0012_prova/.test(ta),'migrazioni finte di test-aggiornamenti a 0013/0014');

// interfaccia
const q=read('quiz.js'),qs=read('quiz-settimanali.js'),css=read('quiz.css');
const tipi=(q.match(/const TIPI=\{[^}]*\}/)||[''])[0];
for(const [k,l] of [['pin',"Pin sull'immagine"],['stima','Stima numerica'],['ordine','Ordinamento']]) chk(tipi.includes(k+":'"+l.replace(/'/g,"\\'")+"'"),'editor: tipo '+k+' ('+l+')');
chk(/if\(d\.tipo==='pin'\)/.test(q)&&/class="qzrag"/.test(q),'editor pin: bersaglio sull\'immagine e raggio');
chk(/if\(d\.tipo==='stima'\)/.test(q)&&/f\('valore_esatto','Valore esatto'/.test(q)&&/f\('tolleranza'/.test(q),'editor stima: valore esatto e tolleranza');
chk(/if\(d\.tipo==='ordine'\)return/.test(q)&&/ordine giusto/.test(q),'editor ordine: elementi nell\'ordine giusto');
chk(/class="qzsc"/.test(q)&&/> Scommessa<\/label>/.test(q)&&/d\.tipo!=='sondaggio'\?'<div><label class="lchk"[^\n]*qzsc/.test(q),'editor: casella Scommessa (non per il sondaggio)');
chk(/p_scommessa/.test(q)&&/function scommessaHtml/.test(q),'gioco: scommessa inviata e mostrata');
chk(/id="qzexp">Esporta JSON/.test(q)&&/id="qzimp">Importa JSON/.test(q)&&/id="qzimpf"/.test(q),'editor: pulsanti Esporta JSON e Importa JSON');
chk(/function importaQuiz/.test(q)&&/pergioco-quiz/.test(q),'importazione JSON con formato riconosciuto');
chk(/Importare «'\+esc\(q\.titolo\)/.test(q),'conferma di importazione: titolo escapato');
const raw=[...q.matchAll(/\+\s*(d\.testo|st\.titolo|d\.opzioni\[\w+\]|p\.nome|x\.nome|q\.titolo)\s*\+/g)];
chk(raw.length===0,'nessun testo di domanda/titolo/nome inserito senza esc() '+raw.map(m=>m[1]).join(','));
chk(/niente risposte a testo libero/.test(q)&&/TIPI_OK\.includes\(d\.tipo\)/.test(q),'importazione: tipi non ammessi rifiutati, niente testo libero');
chk(!/tipo:'testo_libero'|value="testo_libero"|risposta_libera/.test(q+qs+s11),'nessun tipo a testo libero');
chk(/Modalità Squadre/.test(q)&&/data-sqsave/.test(q)&&/quiz_squadre_imposta/.test(q)&&/quiz_squadra_scegli/.test(q),'modalità Squadre: configurazione staff e scelta del giocatore');
chk(/function podioSquadre/.test(q)&&/classifica_squadre/.test(q),'classifica e podio a squadre');
// «1 podio»: nella vista finale del giocatore il podio individuale compare una sola volta
const L_=q.split('\n'),iP=L_.findIndex(l=>l.includes("Quiz concluso!")),play=L_.slice(iP,iP+2).join('\n');
chk((play.match(/(?<![A-Za-z])podio\(/g)||[]).length===1,'vista finale del giocatore: 1 podio individuale');
// solo icone PGICO
for(const [f,src] of [['quiz.js',q],['quiz-settimanali.js',qs]]){
  const senza=src.replace(/PGICO\.[mi]\('[^']*'\)/g,'');
  chk(!/[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]/u.test(senza),f+': solo icone PGICO');
}
// editor sopra la modale «Quiz settimanali & Classifica»
chk(/\.mdl\.qz-mdl,body\.qz-open \.mdl\{z-index:9300\}/.test(css)&&/#qz|z-index:9000/.test(css),'editor e conferme sopra la modale (z-index 9300 > 9000)');
chk(!/\b(club|ludoteca)\b/i.test(q+qs+css+s11+s12),'nessuna parola vietata');

console.log('v41.34.0-modulo-quiz-t3: '+ok+'/'+n);process.exit(ok===n?0:1);
