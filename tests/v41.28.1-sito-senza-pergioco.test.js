// node tests/v41.28.1-sito-senza-pergioco.test.js — un sito generato per un'altra associazione («Associazione Dadi Rossi») non mostra «PerGioco»,
// app.pergioco.org, i riferimenti dei progetti PerGioco né dati personali di Vincenzo, né nei file né nelle pagine viste nel browser:
// index.html, pagina pubblica evento.html (titolo, meta og:/twitter, testi, invito), Condividi, informativa privacy, manifest, service worker, icone/logo.
// PerGioco resta identico: l'informativa di PerGioco è confrontata con il testo di riferimento.
const cp=require('child_process'),fs=require('fs'),os=require('os'),path=require('path'),http=require('http'),pw=require('playwright-core');
const ROOT=path.join(__dirname,'..');let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const out=fs.mkdtempSync(path.join(os.tmpdir(),'sito-dr-'));fs.rmSync(out,{recursive:true});
const g=cp.spawnSync('python3',[path.join(ROOT,'scripts/crea-sito-associazione.py'),'--ref','abcdefghijklmnopqrst','--anon-key','sb_publishable_FINTA','--nome','Dadi Rossi','--nome-completo','Associazione Dadi Rossi APS',
 '--app-url','https://app.dadirossi.example','--motto','Si gioca insieme','--citta','Torino','--instagram','dadirossi','--email','info@dadirossi.example','--out',out],{encoding:'utf8'});
chk(g.status===0,'il generatore termina senza errori '+(g.stderr||'').slice(0,200));
// 1) file: parole vietate, ignorando solo nomi interni non visibili (chiavi di memoria locale, variabile PERGIOCO_CONFIG, commenti)
const BAD=/pergioco|app\.pergioco\.org|egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|vincenzo|assenza|ragusa|92052290886|volta 26/i;
const interni=s=>s.replace(/PERGIOCO_CONFIG/g,'').replace(/['"]pergioco-[a-z0-9._-]*['"]/gi,'').replace(/pergioco-refreshed/gi,'').replace(/\[PerGioco\]/g,'').replace(/pergioco-v[\d.]+/gi,'');
const files=[];(function walk(d){for(const f of fs.readdirSync(d)){const p=path.join(d,f);if(fs.statSync(p).isDirectory()){if(f!=='vendor')walk(p)}else if(/\.(js|html|json|css|svg|txt|webmanifest)$/.test(f))files.push(p)}})(out);
chk(files.length>40,'file di testo trovati: '+files.length);
let leaks=[];
for(const p of files){const rel=path.relative(out,p);for(const l of fs.readFileSync(p,'utf8').split('\n')){const t=l.trim();if(t.startsWith('//')||t.startsWith('/*')||t.startsWith('*')||t.startsWith('<!--'))continue;
  const s=interni(l);if(BAD.test(s))leaks.push(rel+': '+(s.match(BAD)||[''])[0]+' | '+t.slice(0,90))}}
chk(leaks.length===0,'file senza riferimenti a PerGioco/Vincenzo:\n  '+leaks.join('\n  '));
chk(!/softwareTesto/.test(fs.readFileSync(path.join(out,'config.js'),'utf8')),'il config.js generato non porta il testo dell\'informativa di PerGioco');
// icone e logo: diversi da quelli di PerGioco
for(const f of [['icons/icon-192.png','icons/icon-2027-192.png'],['icons/icon-512.png','icons/icon-2027-512.png'],['icons/apple-touch-icon.png','icons/apple-touch-icon-2027.png'],['img/logo-barra.svg','img/logo-2027.svg']])chk(!fs.readFileSync(path.join(out,f[0])).equals(fs.readFileSync(path.join(ROOT,f[1]))),f[0]+' non è quello di PerGioco');
const man=JSON.parse(fs.readFileSync(path.join(out,'manifest.json'),'utf8'));chk(man.short_name==='Dadi Rossi'&&!BAD.test(JSON.stringify(man)),'manifest con il nome dell\'associazione');
// 2) browser
const serve=dir=>new Promise(res=>{const s=http.createServer((q,r)=>{let p=decodeURIComponent(q.url.split('?')[0]);if(p.endsWith('/'))p+='index.html';const f=path.join(dir,p);if(!f.startsWith(dir)||!fs.existsSync(f)||fs.statSync(f).isDirectory()){r.writeHead(404);return r.end()}
 r.writeHead(200,{'content-type':{'.js':'text/javascript','.html':'text/html','.css':'text/css','.json':'application/json','.svg':'image/svg+xml','.png':'image/png'}[path.extname(f)]||'text/plain'});fs.createReadStream(f).pipe(r)});s.listen(0,'127.0.0.1',()=>res(s))});
(async()=>{const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});const srv=await serve(out);const base='http://127.0.0.1:'+srv.address().port+'/';
 const p=await b.newPage({serviceWorkers:'block'});await p.route(/supabase|jsdelivr/,r=>r.abort());const errs=[];p.on('pageerror',e=>errs.push(e.message));
 const page=async()=>p.evaluate(()=>({title:document.title,meta:[...document.querySelectorAll('meta,link')].map(m=>[...m.attributes].map(a=>a.value).join('=')).join(' | '),
   body:document.body.innerText+' '+document.body.innerHTML.replace(/<script[\s\S]*?<\/script>/g,'').replace(/<[^>]+>/g,' ')}));
 for(const u of ['evento.html','evento.html?id=11111111-2222-3333-4444-555555555555','evento.html?id=x']){await p.goto(base+u);await p.waitForTimeout(1000);const t=await page();
  for(const k of ['title','meta','body'])chk(!BAD.test(t[k]),'evento.html '+u+' — '+k+' senza PerGioco '+(t[k].match(BAD)||[''])[0]);
  chk(/Dadi Rossi/.test(t.title+t.body),'evento.html '+u+' mostra il nome dell\'associazione')}
 await p.goto(base);await p.waitForTimeout(1500);
 const t=await page();for(const k of ['title','meta','body'])chk(!BAD.test(t[k]),'index.html — '+k+' senza PerGioco '+(t[k].match(BAD)||[''])[0]);
 const r=await p.evaluate(async()=>{const o={};const e={id:'11111111-2222-3333-4444-555555555555',titolo:'Serata giochi',inizio:new Date().toISOString(),luogo:'Sala',solo_soci:false};
  try{o.share=JSON.stringify([EVSH.testo(e),EVSH.link(e),EVSH.voci(e)]);e.solo_soci=true;o.share+=JSON.stringify([EVSH.testo(e),EVSH.link(e),EVSH.voci(e)])}catch(x){o.share='ERRORE '+x.message}
  try{o.tavolo=JSON.stringify(tavoloShareText({gameId:'g',date:'2026-12-20',time:'21:00',seats:4,players:[]},[{id:'g',name:'Gioco'}]))}catch(x){o.tavolo='ERRORE '+x.message}
  try{o.priv=PRIV.TESTO_DEF}catch(x){o.priv='ERRORE '+x.message}
  document.body.classList.remove('gate');admin=true;localStorage.setItem('pergioco-mode','admin');DB.games=async()=>[];DB.members=async()=>[];DB.plays=async()=>[];DB.allTables=async()=>[];DB.legacyNames=async()=>[];DB.hasPin=async()=>true;DB.status='online';
  let s=[];for(const v of Object.keys(views)){try{go(v)}catch(e){}await new Promise(r=>setTimeout(r,250));s.push(document.body.innerText+' '+document.body.innerHTML.replace(/<script[\s\S]*?<\/script>/g,'').replace(/<[^>]+>/g,' '))}
  try{PGW.welcome()}catch(e){}await new Promise(r=>setTimeout(r,300));s.push(document.body.innerText);o.screens=s.join('\n');return o});
 for(const k of ['share','tavolo','priv','screens'])chk(!/^ERRORE/.test(r[k])&&!BAD.test(r[k]),'«'+k+'» senza PerGioco/Vincenzo '+(/^ERRORE/.test(r[k])?r[k]:(r[k].match(BAD)||[''])[0]));
 chk(/Dadi Rossi/.test(r.share)&&/app\.dadirossi\.example/.test(r.tavolo),'Condividi usa nome e indirizzo dell\'associazione');
 chk(/Il software è fornito da chi lo realizza/.test(r.priv),'informativa: testo neutro su chi fornisce il software');
 chk(!errs.length,'nessun errore JS '+errs.slice(0,2).join(';'));
 // 3) PerGioco: l'informativa resta quella di prima
 const srv2=await serve(ROOT);const q=await b.newPage({serviceWorkers:'block'});await q.route(/supabase|jsdelivr/,r=>r.abort());await q.goto('http://127.0.0.1:'+srv2.address().port+'/');await q.waitForTimeout(1500);
 const pg=await q.evaluate(()=>PRIV.TESTO_DEF);
 chk(pg.includes("Il software è stato realizzato e viene mantenuto da Vincenzo Assenza, che lo concede all'associazione in uso gratuito. Vincenzo Assenza resta titolare dei diritti sul codice, ma non è titolare del trattamento dei dati:"),'PerGioco: informativa identica a prima');
 await b.close();srv.close();srv2.close();fs.rmSync(out,{recursive:true,force:true});
 console.log('v41.28.1-sito-senza-pergioco: '+ok+'/'+n);process.exit(ok===n?0:1)})();
