// node tests/v41.25-config.test.js — v41.25: configurazione unica (config.js)
//  A) PerGioco IDENTICO: con il suo config.js tutti i valori di prima (nome, ente, CF, indirizzo, email, link, moduli, lore, testi del benvenuto, informativa)
//  B) un sito GENERATO per un'associazione fittizia (scripts/crea-sito-associazione.py) non mostra mai «PerGioco» (né Antero, CF, indirizzo, dominio, ref) in nessuna schermata
//  C) senza config.js (default del codice) niente nomi di PerGioco
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core'),fs=require('fs'),os=require('os'),path=require('path'),http=require('http'),cp=require('child_process');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const ROOT=path.join(__dirname,'..');
const serve=dir=>new Promise(res=>{const s=http.createServer((q,r)=>{let p=decodeURIComponent(q.url.split('?')[0]);if(p.endsWith('/'))p+='index.html';const f=path.join(dir,p);if(!f.startsWith(dir)||!fs.existsSync(f)||fs.statSync(f).isDirectory()){r.writeHead(404);return r.end()}
 const t={'.js':'text/javascript','.html':'text/html','.css':'text/css','.json':'application/json','.svg':'image/svg+xml','.png':'image/png'}[path.extname(f)]||'application/octet-stream';r.writeHead(200,{'content-type':t});fs.createReadStream(f).pipe(r)});s.listen(0,'127.0.0.1',()=>res(s))});
(async()=>{const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
const open=async(url,pre)=>{const ctx=await b.newContext({serviceWorkers:'block',viewport:{width:460,height:1000},locale:'it-IT'});const p=await ctx.newPage();p.errs=[];p.on('pageerror',e=>p.errs.push(e.message));
 await p.route(/supabase|jsdelivr/,r=>r.abort());if(pre)await p.addInitScript(pre);await p.goto(url);await p.waitForTimeout(1200);return p};
// ---------- A) PerGioco identico
let p=await open('http://localhost:'+P(8799)+'/');
let r=await p.evaluate(()=>({cfg:CFG,def:BRAND_DEF,txt:TXT_DEF,mod:[MOD_DEF.coppa.nome,MOD_DEF.sfida.nome],link:APP_LINK,lore:TXT.lore("Sant'Antero e l'antero"),priv:PRIV.TESTO_DEF,
 w:(()=>{TXT.v=TXT.norm({});return PGW.T.passi.map(x=>x.tit+'|'+x.tx).join('\n').replace(/\{nome\}/g,BRAND.v.nome).replace(/\{ente\}/g,TXT.g('ente_nome'))})(),title:document.title,brand:document.querySelector('header .brand').textContent}));
chk(r.def.nome==='PerGioco'&&r.def.motto==='Gioca, prenota, condividi'&&r.def.citta==='Ragusa'&&r.def.instagram==='pergiocoets'&&r.def.email==='info@pergioco.org','A: BRAND_DEF di PerGioco identico');
chk(r.txt.ente_nome==='PerGioco APS'&&r.txt.ente_cf==='92052290886'&&r.txt.santo==="Sant'Antero"&&r.txt.festa==='01-03'&&r.txt.antero==='antero'&&r.txt.anteri==='anteri','A: TXT_DEF (ente, CF, lore) identico');
chk(r.mod[0]==='Coppa Antero'&&r.mod[1]==='Sfida di Antero','A: moduli Coppa Antero / Sfida di Antero come prima');
chk(r.link==='https://app.pergioco.org','A: APP_LINK identico');chk(r.lore==="Sant'Antero e l'antero",'A: lore invariata (identità) per PerGioco');
chk(r.priv.includes("PerGioco APS\nCodice fiscale: 92052290886\nSede legale: Via Alessandro Volta 26, 97100 Ragusa\nEmail per l'esercizio dei diritti e per ogni richiesta sulla privacy: privacy@pergioco.org\n\nI dati personali trattati tramite questa app appartengono a PerGioco APS,")&&r.priv.includes('Per esercitare i diritti scrivi a privacy@pergioco.org.')&&!/\{\{(ENTE|EMAIL)/.test(r.priv),'A: informativa di default identica');
chk(/Benvenuto in PerGioco!\|Questa è l'app di PerGioco APS\./.test(r.w)&&/I dati dei soci sono di PerGioco APS, titolare del trattamento\./.test(r.w),'A: testi del benvenuto identici');
chk(r.title==='PerGioco – Gioca, prenota, condividi'&&r.brand==='PerGioco','A: titolo e intestazione identici');chk(!p.errs.length,'A: nessun errore JS '+p.errs.join(';'));
// ---------- B) sito generato per un'associazione fittizia
const out=fs.mkdtempSync(path.join(os.tmpdir(),'sito-gen-'));fs.rmSync(out,{recursive:true});
const g=cp.spawnSync('python3',[path.join(ROOT,'scripts/crea-sito-associazione.py'),'--ref','abcdefghijklmnopqrst','--anon-key','sb_publishable_FINTA','--nome','Dadi Rotanti','--nome-completo','Associazione Dadi Rotanti APS',
 '--app-url','https://app.dadirotanti.example','--motto','Si gioca insieme','--citta','Torino','--instagram','dadirotanti','--email','info@dadirotanti.example','--ente-cf','01234567890','--ente-sede','Via Prova 1, 10100 Torino','--cname','--out',out],{encoding:'utf8'});
chk(g.status===0,'B: il generatore termina senza errori '+(g.stderr||'').slice(0,200));
const rd=f=>fs.readFileSync(path.join(out,f),'utf8');
const html=rd('index.html'),man=JSON.parse(rd('manifest.json')),cfgjs=rd('config.js');
chk(/<title>Dadi Rotanti – Si gioca insieme<\/title>/.test(html)&&html.includes('abcdefghijklmnopqrst.supabase.co')&&!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|PerGioco/i.test(html),'B: index.html (titolo, CSP con il ref giusto, niente PerGioco)');
chk(man.short_name==='Dadi Rotanti'&&!/PerGioco/i.test(JSON.stringify(man)),'B: manifest');chk(rd('CNAME').trim()==='app.dadirotanti.example','B: CNAME');
chk(/abcdefghijklmnopqrst\.supabase\.co/.test(cfgjs)&&!/PerGioco|92052290886|egmrtc/i.test(cfgjs.replace('PERGIOCO_CONFIG','')),'B: config.js generato');
chk(['icon-192.png','icon-512.png','icon-maskable-512.png','apple-touch-icon.png'].every(f=>fs.existsSync(path.join(out,'icons',f))&&fs.statSync(path.join(out,'icons',f)).size>200),'B: icone create');
chk(!fs.existsSync(path.join(out,'tests'))&&!fs.existsSync(path.join(out,'scripts'))&&!fs.existsSync(path.join(out,'supabase')),'B: niente test/script/migrazioni nel sito');
const srv=await serve(out);const url='http://127.0.0.1:'+srv.address().port+'/';
p=await open(url);
const BAD=/pergioco|ragusa|antero|92052290886|volta 26|egmrtc|oosqs/i;
const ev=await p.evaluate(()=>({title:document.title,brand:document.querySelector('header .brand').textContent,sub:document.querySelector('header .sub').textContent,link:APP_LINK,ente:TXT.g('ente_nome'),cf:TXT.g('ente_cf'),coppa:MOD.nome('coppa'),sfida:MOD.nome('sfida'),
 priv:PRIV.TESTO_DEF,lore:TXT.lore("Sant'Antero e la Sfida di Antero con gli anteri; Coppa Antero"),cp:TXT.cp('Coppa Antero vinta'),
 badges:BADGES.map(x=>x[2]+' '+x[3]).join(' '),xp:XP_SRC.map(x=>x[1]).join(' '),w:(()=>PGW.T.passi.map(x=>x.tit+'|'+x.tx).join('\n').replace(/\{nome\}/g,BRAND.v.nome).replace(/\{ente\}/g,TXT.g('ente_nome')))(),def:JSON.stringify(BRAND_DEF),slug:CFG.slug}));
chk(ev.title==='Dadi Rotanti – Si gioca insieme'&&ev.brand==='Dadi Rotanti'&&ev.sub==='Si gioca insieme','B: titolo e intestazione dell\'associazione');
chk(ev.link==='https://app.dadirotanti.example'&&ev.ente==='Associazione Dadi Rotanti APS'&&ev.cf==='01234567890','B: link, ente, CF dalla configurazione');
chk(/Benvenuto in Dadi Rotanti!\|Questa è l'app di Associazione Dadi Rotanti APS\./.test(ev.w),'B: benvenuto con il nome dell\'associazione');chk(ev.coppa==='Coppa'&&ev.sfida==='Sfida','B: moduli con nome neutro configurabile');
chk(ev.priv.includes('Associazione Dadi Rotanti APS\nCodice fiscale: 01234567890\nSede legale: Via Prova 1, 10100 Torino\nEmail per l\'esercizio dei diritti e per ogni richiesta sulla privacy: info@dadirotanti.example')&&!/\{\{|\[DA COMPLETARE\]/.test(ev.priv),'B: informativa con i dati dell\'associazione');
for(const k of ['title','brand','sub','link','ente','cf','coppa','sfida','priv','lore','cp','badges','xp','w','def'])chk(!BAD.test(ev[k]),'B: niente PerGioco/Antero in «'+k+'»: '+(ev[k].match(BAD)||[''])[0]);
// tutte le schermate come amministratore
const txt=await p.evaluate(async()=>{document.body.classList.remove('gate');admin=true;localStorage.setItem('pergioco-mode','admin');DB.games=async()=>[];DB.members=async()=>[];DB.plays=async()=>[];DB.allTables=async()=>[];DB.legacyNames=async()=>[];DB.hasPin=async()=>true;DB.status='online';
 let o=[];for(const v of Object.keys(views)){try{go(v)}catch(e){}await new Promise(r=>setTimeout(r,350));o.push(V.innerText+' '+V.innerHTML.replace(/<[^>]+>/g,' '))}
 try{PGW.welcome()}catch(e){}await new Promise(r=>setTimeout(r,300));o.push(document.body.innerText);return o.join('\n')});
chk(txt.length>500&&!BAD.test(txt),'B: nessuna schermata mostra PerGioco/Antero/dati dell\'ente di PerGioco '+(txt.match(BAD)||[''])[0]);
chk(!p.errs.length,'B: nessun errore JS '+p.errs.slice(0,2).join(';'));
srv.close();
// ---------- C) niente config.js: default neutri
const dir2=fs.mkdtempSync(path.join(os.tmpdir(),'sito-nocfg-'));fs.rmSync(dir2,{recursive:true});fs.cpSync(out,dir2,{recursive:true});fs.writeFileSync(path.join(dir2,'config.js'),'');
const s2=await serve(dir2);p=await open('http://127.0.0.1:'+s2.address().port+'/');
r=await p.evaluate(()=>({d:JSON.stringify(BRAND_DEF)+TXT_DEF.ente_nome+TXT_DEF.ente_cf+APP_LINK+MOD_DEF.coppa.nome+PRIV.TESTO_DEF}));chk(!/pergioco|ragusa|antero|92052290886/i.test(r.d),'C: senza config.js nessun valore di PerGioco nei default');chk(/\[DA COMPLETARE\]/.test(r.d),'C: i dati mancanti dell\'ente restano segnaposto visibili');
s2.close();await b.close();fs.rmSync(out,{recursive:true,force:true});fs.rmSync(dir2,{recursive:true,force:true});
console.log(`v41.25-config: ${ok}/${n}`);process.exit(ok===n?0:1)})();
