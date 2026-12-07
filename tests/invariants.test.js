// node tests/invariants.test.js — controlli GLOBALI che prima erano ripetuti (e fragili, con numeri di versione scritti a mano) in ~35 test:
//  • versione in brand.js = cache del service worker; ogni file caricato da index.html esiste, è pinnato con ?v= e ha lo stesso pin nella cache del SW;
//  • il SW precarica solo file che esistono; noflash.js è l'ultimo script; niente script esterni oltre a supabase-js (e la sua versione fissa);
//  • ogni script di index.html è sintatticamente valido; niente riferimenti al database di test nel codice del repository.
// (I controlli di contenuto di ogni file — innerHTML, «club», XSS — restano nei test di quella schermata.)
const fs=require('fs'),path=require('path');
const ROOT=path.join(__dirname,'..'),rd=f=>fs.readFileSync(path.join(ROOT,f),'utf8');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const brand=rd('brand.js'),idx=rd('index.html'),sw=rd('sw.js');
const V=(brand.match(/APP_VERSION='([^']+)'/)||[])[1]||'';
chk(/^\d+\.\d+(\.\d+)?$/.test(V),'APP_VERSION ben formata: '+V);
chk(sw.includes("const C='pergioco-v"+V+"'"),'cache del service worker = APP_VERSION ('+V+')');
// asset locali di index.html
const tags=[...idx.matchAll(/<(?:script|link)[^>]*?(?:src|href)="([^"?]+)\?v=([0-9.]+)"/g)].map(m=>({f:m[1],v:m[2]}));
chk(tags.length>=40,'index.html carica gli asset con ?v= ('+tags.length+')');
const miss=tags.filter(t=>!fs.existsSync(path.join(ROOT,t.f))).map(t=>t.f);chk(!miss.length,'file di index.html che non esistono: '+miss.join(','));
const nosw=tags.filter(t=>!sw.includes("./"+t.f+"?v="+t.v+"'")).map(t=>t.f+'?v='+t.v);chk(!nosw.length,'pin di index.html assenti o diversi nel SW: '+nosw.join(','));
chk(idx.includes('brand.js?v='+V)&&sw.includes('brand.js?v='+V),'brand.js e styles.css pinnati alla versione corrente (il bump li aggiorna sempre)');
chk(idx.includes('styles.css?v='+V)&&sw.includes('styles.css?v='+V),'styles.css pinnato alla versione corrente');
// precache del SW: tutto esiste
const A=(sw.match(/const A=\[([^\]]*)\]/)||[])[1]||'';const ents=[...A.matchAll(/'\.\/([^'?]*)/g)].map(m=>m[1]).filter(Boolean);
const gone=ents.filter(e=>!fs.existsSync(path.join(ROOT,e)));chk(ents.length>40&&!gone.length,'il SW precarica solo file esistenti '+gone.join(','));
// ogni script locale di index è precaricato
const scripts=[...idx.matchAll(/<script[^>]*src="([^"]+)"/g)].map(m=>m[1]);
const ext=scripts.filter(s=>/^https?:/.test(s));
chk(ext.length===1&&/@supabase\/supabase-js@\d+\.\d+\.\d+\//.test(ext[0]),'unico script esterno: supabase-js con versione fissa');
const local=scripts.filter(s=>!/^https?:/.test(s));chk(local[local.length-1].startsWith('noflash.js'),'noflash.js è l\'ultimo script');
chk(local.indexOf(local.find(s=>s.startsWith('data.js')))<local.indexOf(local.find(s=>s.startsWith('sb.js')))&&local.findIndex(s=>s.startsWith('sb.js'))<local.findIndex(s=>s.startsWith('app.js')),'ordine di caricamento data → sb → app');
chk(local.findIndex(s=>s.startsWith('sondaggi.js'))<local.findIndex(s=>s.startsWith('community.js')),'sondaggi.js prima di community.js');
chk(local.findIndex(s=>s.startsWith('altro.js'))<local.findIndex(s=>s.startsWith('header.js')),'altro.js prima di header.js');
// ogni file .js dell'app caricato deve essere sintatticamente valido (evita di pubblicare uno script rotto)
let bad=[];for(const s of local){const f=s.split('?')[0];try{new (require('vm').Script)(rd(f),{filename:f})}catch(e){bad.push(f+': '+e.message)}}
chk(!bad.length,'script di index con errori di sintassi: '+bad.join(' | '));
// manifest e service worker: nessun riferimento a produzione/test nel codice servito
const tst='oosqsjbtlixufqscdwou';
const served=['index.html','sw.js','manifest.json',...local.map(s=>s.split('?')[0])].map(rd).join('\n');
chk(!served.includes(tst),'nessun riferimento al database di TEST nel codice del repository');
// v41.26 — Duotone ovunque: nessuna emoji NUOVA nell'interfaccia. Le emoji dell'UI vanno scritte con PGICO.m('…') (testo) o PGICO.i('…') (HTML).
// Qui si contano le emoji con icona (PGICO.MAP) rimaste «nude» nel codice: devono restare entro la lista ammessa (avatar, set di badge/premi, giochi GDR/Antero,
// icone scelte dall'admin, recap wrapped/ig, option/placeholder/value, commenti e logica di confronto). Per ammetterne una in più: aggiornare ALLOWED qui, con motivo.
{const vmm=require('vm');const sb={console};sb.window=sb;sb.document={createElement(){return{}},addEventListener(){},documentElement:{},body:null};sb.MutationObserver=class{observe(){}};
 vmm.createContext(sb);vmm.runInContext(rd('icone.js'),sb);const P=sb.PGICO;
 if(!P||!P.MAP)chk(false,'PGICO.MAP disponibile per il controllo emoji');else{
  const rx=new RegExp('('+Object.keys(P.MAP).map(k=>k.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')).sort((a,b)=>b.length-a.length).join('|')+')\\uFE0F?','gu');
  const ALLOWED={"altro.js":1,"antero.js":22,"app.js":10,"brand.js":5,"classifica.js":10,"community.js":2,"config2.js":2,"coppa.js":11,"desideri.js":4,"desktop.js":1,"gdr-rec.js":19,"giochi-oggi.js":1,"giochi.js":3,"ig.js":1,"libri.js":1,"mie-partite.js":1,"partita.js":3,"profilo.js":8,"ricompense.js":1,"stats.js":1,"tavoli-tipi.js":8,"wrapped.js":26,"xp.js":3,"consigliere.js":1};
  const skip=new Set(['icone.js','data.js','config.js']);const over=[];
  for(const f of require('fs').readdirSync(ROOT).filter(f=>f.endsWith('.js')&&!skip.has(f))){
    const s=rd(f).replace(/PGICO\.(?:m|i)\(\s*(['"`])((?:\\.|(?!\1)[^\\])*)\1/g,'PGICO.x(');const m=s.match(rx);const c=m?m.length:0;
    if(c>(ALLOWED[f]||0))over.push(f+': '+c+' > '+(ALLOWED[f]||0));}
  chk(!over.length,'emoji UI nude oltre la lista ammessa (usa PGICO.m/PGICO.i): '+over.join(' | '));}}
console.log(`invariants: ${ok}/${n}`);process.exit(ok===n?0:1);
