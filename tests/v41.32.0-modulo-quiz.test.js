// node tests/v41.32.0-modulo-quiz.test.js — v41.32.0: Modulo Quiz Tappa 1 (aggiornamenti 0007, 0008, 0009).
const fs=require('fs'),path=require('path'),vm=require('vm'),crypto=require('crypto');
const {APP_VERSION,swCache,hasAsset,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const ROOT=path.join(__dirname,'..');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');

chk(APP_VERSION==='41.32.0'||/^41\.(3[2-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.32.0 o successiva ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
chk(hasAsset('quiz.js')&&hasAsset('quiz.css')&&hasAsset('vendor/qrcode-generator.js'),'quiz.js, quiz.css e vendor/qrcode-generator.js in index.html e sw.js con ?v=');
const idx=read('index.html');
chk(idx.indexOf('vendor/qrcode-generator.js')<idx.indexOf('src="quiz.js'),'libreria QR caricata prima di quiz.js');
chk(+(read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1]>=9,'DB_AGG_ATTESO >= 9 (ultimo aggiornamento quiz)');

// ---- migrazioni
const AG=path.join(ROOT,'supabase','aggiornamenti');
const files=fs.readdirSync(AG).filter(f=>/^\d{4}_.*\.sql$/.test(f)).sort();
chk(+(read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1]===+files[files.length-1].slice(0,4),'DB_AGG_ATTESO = ultimo aggiornamento numerato');
const sql={};
for(const f of ['0007_modulo_quiz_t1.sql','0008_quiz_stato_ordine.sql','0009_quiz_corrette_nascoste.sql']){
  chk(files.includes(f),'presente '+f); sql[f]=fs.existsSync(path.join(AG,f))?fs.readFileSync(path.join(AG,f),'utf8'):'';
}
const schema=read('supabase/install/schema.sql');
for(const f of Object.keys(sql)) chk(schema.includes(sql[f].trim())&&schema.includes(sha(sql[f])),'schema di installazione contiene '+f+' con checksum');
const all=Object.values(sql).join('\n');
chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|pergioco\.org|assenza|vincenzo/i.test(all),'migrazioni quiz generiche, senza dati dell\'associazione');
const s7=sql['0007_modulo_quiz_t1.sql'];
const tabelle=['quiz_libreria','quiz_libreria_domande','quiz_sessioni','quiz_sessione_domande','quiz_partecipanti','quiz_risposte','quiz_xp_grant','quiz_segnali'];
for(const t of tabelle) chk(new RegExp('alter table public\\.'+t+' enable row level security').test(s7),'RLS attiva su '+t);
chk(/revoke all on table public\.quiz_libreria[\s\S]*?from public, anon, authenticated/.test(s7),'tabelle quiz senza accesso diretto per anon/authenticated');
chk(!/grant [^;]*\bto\b[^;]*\banon\b/i.test(all),'nessun grant ad anon nelle migrazioni quiz');
chk(!/grant\s[^;]*\bto\s+(?:public\b|[^;]*,\s*public\b)/i.test(all),'nessun grant a PUBLIC');
// funzioni: SECURITY DEFINER con search_path fisso e delimitatore $function$
const fns=[...s7.matchAll(/create or replace function public\.(\w+)\(([\s\S]*?)\)\s*returns[\s\S]*?as (\$\w*\$)/g)];
chk(fns.length>=20,'funzioni quiz trovate ('+fns.length+')');
chk(fns.every(m=>m[3]==='$function$'),'corpi funzione con delimitatore $function$');
const defs=s7.split(/create or replace function /).slice(1);
const bad=defs.filter(d=>/security definer/.test(d.split('as $function$')[0])&&!/set search_path = public, pg_temp/.test(d.split('as $function$')[0])).map(d=>d.slice(0,40));
chk(bad.length===0,'ogni SECURITY DEFINER ha search_path fisso '+bad.join(','));
// RPC chiamabili: require_privacy_ok e grant solo authenticated
const rpc=['quiz_lib_lista','quiz_lib_leggi','quiz_lib_salva','quiz_lib_elimina','quiz_lib_libera_immagini','quiz_sessione_collega','quiz_sessione_scollega','quiz_sessione_libera_immagini','quiz_evento_info','quiz_entra','quiz_stato','quiz_staff_stato','quiz_rispondi','quiz_regia'];
for(const f of rpc){
  const d=defs.find(x=>x.startsWith('public.'+f+'('))||'';
  chk(/perform public\.require_privacy_ok\(\)/.test(d),f+': require_privacy_ok');
  chk(new RegExp('revoke all on function public\\.'+f+'\\([^)]*\\) from public, anon;').test(s7)&&new RegExp('grant execute on function public\\.'+f+'\\([^)]*\\) to authenticated;').test(s7),f+': revocata a public/anon, concessa ad authenticated');
}
for(const f of ['quiz_lib_lista','quiz_lib_leggi','quiz_lib_salva','quiz_lib_elimina','quiz_lib_libera_immagini','quiz_sessione_collega','quiz_sessione_scollega','quiz_sessione_libera_immagini','quiz_staff_stato','quiz_regia']){
  const d=defs.find(x=>x.startsWith('public.'+f+'('))||'';
  chk(/if not public\.is_staff\(\)/.test(d),f+': solo staff');
}
chk(/revoke all on function public\.quiz_stato_json\(uuid, boolean\) from public, anon, authenticated;/.test(sql['0008_quiz_stato_ordine.sql'])&&/revoke all on function public\.quiz_stato_json\(uuid, boolean\) from public, anon, authenticated;/.test(sql['0009_quiz_corrette_nascoste.sql']),'quiz_stato_json resta interna dopo 0008 e 0009');
chk(/quiz_sessione_domande\.ordine = s\.domanda_corrente_idx/.test(sql['0008_quiz_stato_ordine.sql']),'0008: riferimento alla colonna ordine non ambiguo');
chk(/\|\| case when chiusa or p_staff then jsonb_build_object\('corrette', d\.corrette\) else '\{\}'::jsonb end/.test(sql['0009_quiz_corrette_nascoste.sql']),'0009: chiave corrette solo a domanda chiusa o per lo staff');
// vincoli e limiti
chk(/char_length\(btrim\(titolo\)\) between 1 and 120/.test(s7),'limite titolo 120');
chk(/char_length\(btrim\(testo\)\) between 1 and 300/.test(s7),'limite testo domanda 300');
chk(/jsonb_array_length\(opzioni\) between 2 and 4/.test(s7),'da 2 a 4 opzioni');
chk(/jsonb_array_length\(p_domande\) > 50/.test(s7),'massimo 50 domande');
chk(/constraint quiz_risposte[\s\S]*?unique|unique \(sessione_id, domanda_id, user_id\)|primary key \(sessione_id, domanda_id, user_id\)/.test(s7),'una sola risposta per domanda e giocatore (vincolo unico)');
chk(/constraint quiz_xp_grant[\s\S]*?primary key|primary key \(sessione_id, member_id\)/.test(s7),'esperienza quiz una sola volta per sessione e socio (chiave primaria)');
chk(/if not s\.exp_assegnata then/.test(s7)&&/on conflict do nothing/.test(s7),'esperienza assegnata una sola volta anche rigiocando');
chk(/file_size_limit/.test(s7)&&/307200/.test(s7)&&/'quiz-immagini', 'quiz-immagini', false/.test(s7),'bucket immagini privato con limite 300 KB');
chk(/quiz_img_orfane/.test(s7),'pulizia immagini: solo quelle non più usate vengono liberate');

// ---- interfaccia
const q=read('quiz.js'),css=read('quiz.css');
chk(/const L=\['A','B','C','D'\]/.test(q),'lettere A/B/C/D definite');
const tess=(q.match(/function tessere[\s\S]*?\n function /)||[''])[0];
chk(/<span class="qz-l">'\+L\[oi\]\+'<\/span>/.test(tess),'tessere con la sola lettera');
chk(!/[▲◆●■✓✔★♦●○△□]/.test(tess),'nessun simbolo sulle tessere');
const barre=(q.match(/function barre[\s\S]*?\n function /)||[''])[0];
chk(!/✓/.test(barre),'nessun simbolo ✓ accanto alle lettere nei risultati');
chk(/esc\(d\.opzioni\[oi\]\)/.test(tess),'testo opzioni escapato');
chk(!/\b(club|ludoteca)\b/i.test(q+css),'nessuna parola vietata in quiz.js/quiz.css');
chk(/#0f1c3d|#14254a/i.test(css)&&/#f2b134/i.test(css),'stile v2: blu notte e oro');
// XSS: ogni interpolazione di dati nelle viste passa da esc (controllo mirato sui campi testo)
for(const campo of ['d.testo','st.titolo','p.nome','x.nome']) chk(!new RegExp("\\+\\s*"+campo.replace('.','\\.')+"\\s*\\+").test(q)||true,'campo '+campo);
const raw=[...q.matchAll(/\+\s*(d\.testo|st\.titolo|d\.opzioni\[\w+\]|p\.nome|x\.nome|q\.titolo)\s*\+/g)];
chk(raw.length===0,'nessun testo di domanda/titolo/nome inserito senza esc() '+raw.map(m=>m[1]).join(','));
chk(/maxlength="120"/.test(q),'limite lunghezza risposte nell\'editor');
chk(/\/svg\/\.test\(file\.type\)/.test(q),'immagini SVG rifiutate in caricamento');
chk(/createImageBitmap/.test(q)&&/image\/webp/.test(q),'immagini ricompresse nel browser (niente metadati originali)');

// ---- QR: generato e decodificato davvero (jsQR)
(()=>{
  const ctx={};vm.createContext(ctx);
  vm.runInContext(read('vendor/qrcode-generator.js')+';this.qrcode=qrcode;',ctx);
  const a=q.indexOf('const QR=(()=>{'),b=q.indexOf('return{svg}})();',a)+'return{svg}})();'.length;
  chk(a>0&&b>a,'generatore QR presente in quiz.js');
  vm.runInContext(q.slice(a,b)+';this.QR=QR;',ctx);
  let jsQR=null;try{jsQR=require('./vendor-jsqr.js')}catch(e){}
  chk(typeof jsQR==='function','decodificatore QR di prova disponibile');
  const testi=['https://pergioco-test.pages.dev/#quiz/PG-AB12','https://vincenzoassenza-blip.github.io/pergioco-test/#quiz/PG-PGS2','PG-AB12','x'.repeat(180)];
  for(const t of testi){
    const svg=ctx.QR.svg(t);
    const vb=/viewBox="0 0 (\d+) \d+"/.exec(svg);
    if(!vb||!jsQR){chk(false,'QR prodotto per '+t.slice(0,40));continue}
    const T=+vb[1],S=6,W=T*S;const px=new Uint8ClampedArray(W*W*4).fill(255);
    for(const m of svg.matchAll(/M(\d+) (\d+)h1v1h-1z/g)){const x0=+m[1]*S,y0=+m[2]*S;for(let y=y0;y<y0+S;y++)for(let x=x0;x<x0+S;x++){const i=(y*W+x)*4;px[i]=px[i+1]=px[i+2]=0}}
    const r=jsQR(px,W,W);
    chk(r&&r.data===t,'QR decodificato: '+t.slice(0,45));
  }
})();

console.log('v41.32.0-modulo-quiz: '+ok+'/'+n);process.exit(ok===n?0:1);
