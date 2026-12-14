// node tests/v41.28.2-bgg-origini-fornitore.test.js — funzioni BGG: origini ammesse da ALLOWED_ORIGINS e User-Agent generico;
// crea-sito-associazione.py --fornitore-sw: finisce in config.js e nell'informativa predefinita; PerGioco invariato.
const cp=require('child_process'),fs=require('fs'),os=require('os'),path=require('path'),http=require('http'),pw=require('playwright-core');
const ROOT=path.join(__dirname,'..');let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const R=p=>fs.readFileSync(path.join(ROOT,p),'utf8');
// 1) funzioni
for(const f of ['supabase/functions/bgg-meta/index.ts','supabase/functions/bgg-collection/index.ts']){const s=R(f);
 chk(/corsHeaders/.test(s)&&!/const ORIGINS/.test(s)&&!/pergioco/i.test(s),f+': usa corsHeaders, niente origini/nomi fissi');}
const shared=R('supabase/functions/_shared/bgg.ts');
chk(!/pergioco/i.test(shared)&&/BGG_USER_AGENT/.test(shared)&&/BoardGameApp\/1\.0/.test(shared),'User-Agent generico e configurabile, senza PerGioco');
const cors=R('supabase/functions/_shared/cors.ts');chk(/ALLOWED_ORIGINS/.test(cors),'cors.ts legge ALLOWED_ORIGINS');
const deno=['/tmp/deno',process.env.DENO_BIN].find(p=>p&&fs.existsSync(p));
if(deno){const t=path.join(os.tmpdir(),'cors-test-'+process.pid+'.ts');
 const src=["import { allowedOrigins, corsHeaders } from "+JSON.stringify(path.join(ROOT,'supabase/functions/_shared/cors.ts'))+";",
 'const raw="https://a.example, https://b.example/";const o=(x:string|null,r:string|undefined)=>corsHeaders(x,r)["Access-Control-Allow-Origin"]??null;',
 "const res=[allowedOrigins(raw).join('|')==='https://a.example|https://b.example',o('https://a.example',raw)==='https://a.example',o('https://b.example',raw)==='https://b.example',o('https://evil.example',raw)===null,o('https://a.example',undefined)===null,allowedOrigins('javascript:x, cattivo').length===0];",
 "console.log(res.every(Boolean)?'CORS_OK':'CORS_KO '+JSON.stringify(res));"].join('\n');
 fs.writeFileSync(t,src);
 const r=cp.spawnSync(deno,['run','--allow-env',t],{encoding:'utf8'});chk(/CORS_OK/.test(r.stdout),'cors.ts: origini ammesse sì, sconosciute e senza segreto no '+(r.stdout+r.stderr).slice(0,200));fs.rmSync(t,{force:true});
} else console.log('deno non disponibile: prova di cors.ts saltata');
chk(/ALLOWED_ORIGINS/.test(R('docs/INSTALLAZIONE.md')),'guida di installazione: spiega ALLOWED_ORIGINS');
// 2) --fornitore-sw
const gen=(extra,out)=>cp.spawnSync('python3',[path.join(ROOT,'scripts/crea-sito-associazione.py'),'--ref','abcdefghijklmnopqrst','--anon-key','sb_publishable_FINTA','--nome','Dadi Rossi','--nome-completo','Associazione Dadi Rossi APS','--app-url','https://app.dadirossi.example','--email','info@dadirossi.example','--out',out,...extra],{encoding:'utf8'});
const d1=fs.mkdtempSync(path.join(os.tmpdir(),'sito-fs-'));fs.rmSync(d1,{recursive:true});
const d2=fs.mkdtempSync(path.join(os.tmpdir(),'sito-nf-'));fs.rmSync(d2,{recursive:true});
chk(gen(['--fornitore-sw','Studio Esempio'],d1).status===0,'generazione con --fornitore-sw');
chk(gen([],d2).status===0,'generazione senza --fornitore-sw');
chk(/"fornitoreSw": "Studio Esempio"/.test(fs.readFileSync(path.join(d1,'config.js'),'utf8')),'config.js contiene fornitoreSw');
chk(!/fornitoreSw|softwareTesto/.test(fs.readFileSync(path.join(d2,'config.js'),'utf8')),'senza opzione config.js non ha fornitoreSw né softwareTesto');
chk(gen(['--fornitore-sw','x'.repeat(121)],fs.mkdtempSync(path.join(os.tmpdir(),'sito-lungo-'))).status!==0,'--fornitore-sw oltre 120 caratteri rifiutato');
const up=cp.spawnSync('python3',[path.join(ROOT,'scripts/crea-sito-associazione.py'),'--aggiorna','--fornitore-sw','Altro','--out',d1],{encoding:'utf8'});
chk(up.status!==0&&/"fornitoreSw": "Studio Esempio"/.test(fs.readFileSync(path.join(d1,'config.js'),'utf8')),'--aggiorna con --fornitore-sw: rifiutato e config.js invariato');
chk(/softwareTesto/.test(R('config.js')),'config.js di PerGioco conserva softwareTesto');
chk(/--fornitore-sw/.test(cp.spawnSync('python3',[path.join(ROOT,'scripts/crea-sito-associazione.py'),'--help'],{encoding:'utf8'}).stdout),'--help documenta --fornitore-sw');
const serve=dir=>new Promise(res=>{const s=http.createServer((q,r)=>{let p=decodeURIComponent(q.url.split('?')[0]);if(p.endsWith('/'))p+='index.html';const f=path.join(dir,p);if(!f.startsWith(dir)||!fs.existsSync(f)||fs.statSync(f).isDirectory()){r.writeHead(404);return r.end()}
 r.writeHead(200,{'content-type':{'.js':'text/javascript','.html':'text/html','.css':'text/css'}[path.extname(f)]||'text/plain'});fs.createReadStream(f).pipe(r)});s.listen(0,'127.0.0.1',()=>res(s))});
(async()=>{const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
 const priv=async dir=>{const s=await serve(dir);const p=await b.newPage({serviceWorkers:'block'});await p.route(/supabase|jsdelivr/,r=>r.abort());await p.goto('http://127.0.0.1:'+s.address().port+'/');await p.waitForTimeout(1200);const t=await p.evaluate(()=>PRIV.TESTO_DEF);await p.close();s.close();return t};
 const a=await priv(d1),c=await priv(d2),p=await priv(ROOT);
 chk(/Il software è fornito da Studio Esempio e chi lo fornisce resta titolare dei diritti sul codice, ma non è titolare/.test(a),'informativa: «Il software è fornito da Studio Esempio …»');
 chk(/Il software è fornito da chi lo realizza/.test(c),'informativa senza opzione: testo neutro');
 chk(!/vincenzo|assenza|pergioco/i.test(a+c),'nessun nome di PerGioco/Vincenzo nelle informative generate');
 chk(p.includes("Il software è stato realizzato e viene mantenuto da Vincenzo Assenza, che lo concede all'associazione in uso gratuito. Vincenzo Assenza resta titolare dei diritti sul codice, ma non è titolare"),'PerGioco: informativa invariata');
 await b.close();for(const d of [d1,d2])fs.rmSync(d,{recursive:true,force:true});
 console.log('v41.28.2-bgg-origini-fornitore: '+ok+'/'+n);process.exit(ok===n?0:1)})();
