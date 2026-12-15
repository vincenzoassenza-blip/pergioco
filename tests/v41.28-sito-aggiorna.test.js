// node tests/v41.28-sito-aggiorna.test.js — scripts/crea-sito-associazione.py --aggiorna: un sito già creato si aggiorna col codice nuovo
// SENZA perdere config.js, CNAME, icone e logo dell'associazione; il resto (codice dell'app) viene aggiornato; niente PerGioco nel sito.
const cp=require('child_process'),fs=require('fs'),os=require('os'),path=require('path');
const ROOT=path.join(__dirname,'..');let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const out=fs.mkdtempSync(path.join(os.tmpdir(),'sito-agg-'));fs.rmSync(out,{recursive:true});
const run=a=>cp.spawnSync('python3',[path.join(ROOT,'scripts/crea-sito-associazione.py'),...a],{encoding:'utf8'});
const g=run(['--ref','abcdefghijklmnopqrst','--anon-key','sb_publishable_FINTA','--nome','Dadi Rotanti','--nome-completo','Associazione Dadi Rotanti APS','--app-url','https://app.dadirotanti.example','--motto','Si gioca insieme','--citta','Torino','--email','info@dadirotanti.example','--cname','--out',out]);
chk(g.status===0,'creazione iniziale '+(g.stderr||'').slice(0,200));
const P=f=>path.join(out,f);
// l'associazione personalizza: config, CNAME, icona, logo; e un file dell'app diventa «vecchio»
fs.appendFileSync(P('config.js'),'// riga aggiunta a mano dall\'associazione\n');
fs.writeFileSync(P('CNAME'),'app.personalizzato.example\n');
fs.mkdirSync(P('icons'),{recursive:true});fs.writeFileSync(P('icons/icon-192.png'),Buffer.from('ICONA-PERSONALE'));
fs.writeFileSync(P('img/logo-barra.svg'),'<svg xmlns="http://www.w3.org/2000/svg"><!--logo personale--></svg>');
fs.writeFileSync(P('app.js'),'// versione vecchia');
const prima={cfg:fs.readFileSync(P('config.js')),cn:fs.readFileSync(P('CNAME')),ic:fs.readFileSync(P('icons/icon-192.png')),lg:fs.readFileSync(P('img/logo-barra.svg'))};
chk(run(['--out',out]).status!==0,'senza --aggiorna una cartella piena viene rifiutata');
const u=run(['--aggiorna','--out',out]);
chk(u.status===0,'--aggiorna termina senza errori '+(u.stderr||'').slice(0,300));
chk(prima.cfg.equals(fs.readFileSync(P('config.js'))),'config.js identico byte per byte');
chk(prima.cn.equals(fs.readFileSync(P('CNAME'))),'CNAME conservato');
chk(prima.ic.equals(fs.readFileSync(P('icons/icon-192.png'))),'icone conservate');
chk(prima.lg.equals(fs.readFileSync(P('img/logo-barra.svg'))),'logo conservato');
const PG_NOMI={'icons/icon-2027-maskable-512.png':'icons/icon-maskable-512.png','icons/icon-2027-192.png':'icons/icon-192.png','icons/icon-2027-512.png':'icons/icon-512.png','icons/apple-touch-icon-2027.png':'icons/apple-touch-icon.png','img/logo-2027.svg':'img/logo-barra.svg'};
let attesoApp=fs.readFileSync(path.join(ROOT,'app.js'),'utf8');for(const [a,b] of Object.entries(PG_NOMI))attesoApp=attesoApp.split(a).join(b);
chk(fs.readFileSync(P('app.js'),'utf8')===attesoApp,'il codice dell\'app è aggiornato (v41.29.4: con i nomi standard delle icone)');
chk(fs.readFileSync(P('index.html'),'utf8').includes('icons/icon-192.png')&&fs.readFileSync(P('index.html'),'utf8').includes('img/logo-barra.svg')&&!/2027|scritta-intestazione/.test(fs.readFileSync(P('index.html'),'utf8')+fs.readFileSync(P('sw.js'),'utf8'))&&!fs.existsSync(P('img/logo-2027.svg'))&&!fs.existsSync(P('icons/icon-2027-192.png'))&&!fs.existsSync(P('img/scritta-intestazione.svg')),'sito aggiornato: nomi standard di icone e logo, nessun file del logo di PerGioco');
chk(!fs.readFileSync(P('config.js'),'utf8').includes('intestazioneWordmark'),'config dell\'associazione senza scritta di PerGioco');
const html=fs.readFileSync(P('index.html'),'utf8');
chk(/<title>Dadi Rotanti – Si gioca insieme<\/title>/.test(html)&&html.includes('abcdefghijklmnopqrst.supabase.co')&&!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|PerGioco/i.test(html),'index.html con titolo e CSP dell\'associazione, niente PerGioco');
const man=JSON.parse(fs.readFileSync(P('manifest.json'),'utf8'));chk(man.short_name==='Dadi Rotanti'&&!/PerGioco/i.test(JSON.stringify(man)),'manifest dell\'associazione');
chk(!fs.existsSync(P('tests'))&&!fs.existsSync(P('scripts'))&&!fs.existsSync(P('supabase')),'niente test/script/migrazioni nel sito');
chk(run(['--aggiorna','--out',path.join(os.tmpdir(),'non-esiste-'+process.pid)]).status!==0,'--aggiorna su una cartella senza config.js: errore');
fs.rmSync(out,{recursive:true,force:true});
console.log('v41.28-sito-aggiorna: '+ok+'/'+n);process.exit(ok===n?0:1);
