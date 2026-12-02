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
console.log(`invariants: ${ok}/${n}`);process.exit(ok===n?0:1);
