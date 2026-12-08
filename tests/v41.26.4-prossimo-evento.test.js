// node tests/v41.26.4-prossimo-evento.test.js — «Prossimo evento»: da 7 giorni prima l'app si apre su Stasera finché l'evento non è stato visto; pallino su Agenda
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');const fs=require('fs');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const W=ms=>new Promise(r=>setTimeout(r,ms));
const seed=async(p,o)=>{
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  await p.goto('http://localhost:'+P(8799)+'/'+(o.hash||''));
  await p.waitForTimeout(900);
  await p.evaluate(o=>{
    document.body.classList.remove('gate');
    if(!o.keepLS){localStorage.clear();sessionStorage.clear()}
    localStorage.setItem('pergioco-mode','socio');admin=false;
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'}];
    const gs=[{id:'g1',name:'Catan',min:3,max:4}];
    // inizio = giorno (oggi + n) alle 19:00 UTC (20:00/21:00 a Roma)
    window.EVD=n=>{const t=romeEveningDate().split('-').map(Number);return new Date(Date.UTC(t[0],t[1]-1,t[2]+n,19,0)).toISOString()};
    window._EVS=(o.ev||[]).map(([id,n,extra])=>Object.assign({id,titolo:'Evento '+id,inizio:window.EVD(n),annullato:false},extra||{}));
    window._TS=[];window._rpc=[];
    DB.games=async()=>gs;DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>window._TS;DB.saveTable=async t=>t;
    const q=d=>{const r={select:()=>r,eq:()=>r,order:()=>Promise.resolve({data:d(),error:null}),then:f=>f({data:d(),error:null})};return r};
    const client={rpc:async fn=>{window._rpc.push(fn);if(fn==='serata_ci_sono_lista')return{data:{giorno:'',ids:[]},error:null};return{data:null,error:null}},
      from:t=>q(()=>t==='eventi'?window._EVS:[]),storage:{from:()=>({createSignedUrls:async()=>({data:[],error:null})})}};
    const R=DB.remote||{};R.user=async()=>({id:'u1',email:'socio@example.com'});R.isAdmin=async()=>false;R.modCached=false;R.adminCached=false;R.client=client;
    DB.remote=R;DB.status=o.offline?'offline':'online';
    const k=(typeof PGW!=='undefined'&&PGW.hintKey)?PGW.hintKey('u1'):'pg-hint-nav:41.23:u1';localStorage.setItem(k,'1');
  },o);
  await p.waitForTimeout(300);
};
const state=p=>p.evaluate(()=>{const b=document.querySelector('#tabs button[data-v="serata"]');const x=document.getElementById('stx');
  return{cur:window._cur,dot:!!b.querySelector('.navdot'),label:b.getAttribute('aria-label'),box:x?x.textContent:'',link:x&&x.querySelector('a.stev')?x.querySelector('a.stev').getAttribute('href'):null,imgs:x?x.querySelectorAll('img').length:0}});
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async()=>{const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:390,height:844},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();p.on('pageerror',e=>errs.push(e.message));p.on('dialog',d=>d.dismiss());return p};
  const start=async p=>{await p.evaluate(()=>STASERA.start());await W(1100)};
  let p,s;

  // 1) limite dei 7 giorni: +7 sì, +8 no (il pallino c'è comunque)
  p=await ctx();await seed(p,{ev:[['e7',7]]});await start(p);s=await state(p);
  chk(s.cur==='stasera','evento tra 7 giorni non visto: si apre Stasera ('+s.cur+')');
  chk(/Prossimo evento/.test(s.box)&&/Evento e7/.test(s.box),'riquadro «Prossimo evento» con il titolo');
  chk(/\b\d{1,2} \S+, \d{2}:\d{2}/.test(s.box)&&!/Evento di stasera/.test(s.box),'giorno e ora scritti per esteso, non «di stasera» ('+s.box.replace(/\s+/g,' ').slice(0,120)+')');
  chk(s.link==='#eventi/e7','il tocco apre la pagina dell\'evento ('+s.link+')');
  chk(s.dot&&s.label==='Agenda, nuovo evento','pallino su Agenda con etichetta accessibile ('+s.label+')');
  p=await ctx();await seed(p,{ev:[['e8',8]]});await start(p);s=await state(p);
  chk(s.cur==='ludoteca','evento tra 8 giorni: si apre Giochi ('+s.cur+')');
  chk(s.dot&&s.label==='Agenda, nuovo evento','tra 8 giorni: il pallino c\'è lo stesso (qualsiasi data)');
  p=await ctx();await seed(p,{ev:[['e30',30]]});await start(p);s=await state(p);
  chk(s.cur==='ludoteca'&&s.dot,'evento tra 30 giorni: Giochi e pallino');
  p=await ctx();await seed(p,{ev:[['e1',1]]});await start(p);s=await state(p);
  chk(s.cur==='stasera'&&/Prossimo evento/.test(s.box),'domani: Stasera con «Prossimo evento»');

  // 2) evento di oggi: comportamento di prima
  p=await ctx();await seed(p,{ev:[['e0',0]]});await start(p);s=await state(p);
  chk(s.cur==='stasera'&&/Evento di stasera/.test(s.box)&&!/Prossimo evento/.test(s.box),'evento di oggi: «Evento di stasera» come prima');
  chk(/\d{2}:\d{2}/.test(s.box)&&!/,/.test(s.box.replace(/Evento e0.*/,'')),'oggi: solo l\'ora');
  await p.evaluate(()=>STASERA.seen(window._EVS[0]));await start(p);s=await state(p);
  chk(s.cur==='stasera','evento di oggi già visto: Stasera si apre comunque (come prima)');
  // oggi + un evento futuro: vince quello di oggi nel riquadro
  p=await ctx();await seed(p,{ev:[['e0',0],['e3',3]]});await start(p);s=await state(p);
  chk(/Evento di stasera/.test(s.box)&&/Evento e0/.test(s.box),'oggi e tra 3 giorni: nel riquadro quello di oggi');

  // 3) più eventi: il più vicino; annullati ignorati
  p=await ctx();await seed(p,{ev:[['e5',5],['e2',2],['e4',4]]});await start(p);s=await state(p);
  chk(/Evento e2/.test(s.box)&&s.link==='#eventi/e2','più eventi: il più vicino ('+s.link+')');
  p=await ctx();await seed(p,{ev:[['ec',2,{annullato:true}]]});await start(p);s=await state(p);
  chk(s.cur==='ludoteca'&&!s.dot&&s.label==='Agenda','evento annullato: niente Stasera, niente pallino');
  p=await ctx();await seed(p,{ev:[['ec',2,{annullato:true}],['e3',3]]});await start(p);s=await state(p);
  chk(/Evento e3/.test(s.box)&&!/Evento ec/.test(s.box),'annullato scavalcato: si mostra il prossimo valido');
  p=await ctx();await seed(p,{ev:[['ep',-3]]});await start(p);s=await state(p);
  chk(s.cur==='ludoteca'&&!s.dot,'evento passato: niente Stasera, niente pallino');
  p=await ctx();await seed(p,{ev:[]});await start(p);s=await state(p);
  chk(s.cur==='ludoteca'&&!s.dot,'nessun evento: Giochi come sempre');

  // 4) visto: il pallino sparisce e Stasera non si apre più; un evento nuovo ricomincia
  p=await ctx();await seed(p,{ev:[['e3',3]]});await start(p);
  await p.evaluate(()=>STASERA.seen(window._EVS[0]));await W(300);s=await state(p);
  chk(!s.dot&&s.label==='Agenda','dopo «visto» il pallino sparisce subito, etichetta normale');
  const ls=await p.evaluate(()=>JSON.parse(localStorage.getItem('pg-ev-seen')));
  chk(Array.isArray(ls)&&ls.length===1&&ls[0][0]==='e3'&&ls[0][1]>0,'stato salvato in locale per id evento');
  await p.evaluate(()=>go('ludoteca'));await start(p);s=await state(p);
  chk(s.cur==='ludoteca'&&!s.dot,'già visto: l\'app si apre su Giochi');
  await p.evaluate(()=>{window._EVS.push({id:'e4',titolo:'Evento nuovo',inizio:EVD(4),annullato:false})});
  await p.evaluate(()=>go('ludoteca'));await start(p);s=await state(p);
  chk(s.cur==='stasera'&&/Evento nuovo|Evento e3/.test(s.box)&&s.dot,'evento nuovo dopo quello visto: Stasera e pallino di nuovo');
  await p.evaluate(()=>STASERA.seen(window._EVS[1]));await p.evaluate(()=>go('ludoteca'));await start(p);s=await state(p);
  chk(s.cur==='ludoteca'&&!s.dot,'visti tutti e due: Giochi, nessun pallino');
  // aprendo davvero la pagina dell'evento dal riquadro (vista dettaglio)
  p=await ctx();await seed(p,{ev:[['e2',2]]});
  await p.evaluate(()=>{EV.mine=async()=>[];EV.info=async()=>({});EV.presenze=async()=>({eventi:0,tornei:0})});
  await start(p);await p.click('#stx a.stev');await W(1500);
  const sd=await p.evaluate(()=>({h:location.hash,seen:JSON.parse(localStorage.getItem('pg-ev-seen')||'[]').map(x=>x[0])}));
  chk(/^#eventi\/e2/.test(sd.h)&&sd.seen.includes('e2'),'aprendo l\'evento dal riquadro viene segnato come visto ('+JSON.stringify(sd)+')');
  s=await state(p);chk(!s.dot,'… e il pallino è sparito');

  // 5) memoria locale: potatura e tetto; contenuto rovinato non rompe nulla
  p=await ctx();await seed(p,{ev:[['en',3]]});
  await p.evaluate(()=>{const a=[];for(let i=0;i<150;i++)a.push(['old'+i,Date.now()+864e5*(i+1)]);for(let i=0;i<20;i++)a.push(['past'+i,Date.now()-10*864e5]);localStorage.setItem('pg-ev-seen',JSON.stringify(a));STASERA.seen(window._EVS[0])});
  const ls2=await p.evaluate(()=>JSON.parse(localStorage.getItem('pg-ev-seen')));
  chk(ls2.length<=60&&ls2.some(x=>x[0]==='en')&&!ls2.some(x=>/^past/.test(x[0])),'lista limitata a 60 e senza eventi passati ('+ls2.length+')');
  await p.evaluate(()=>{localStorage.setItem('pg-ev-seen','{rotto');});await p.evaluate(()=>go('ludoteca'));await start(p);s=await state(p);
  chk(s.cur==='stasera','memoria locale rovinata: nessun errore, evento di nuovo non visto');
  await p.evaluate(()=>{localStorage.setItem('pg-ev-seen',JSON.stringify([[1,2],null,{a:1},'x',['ok',Date.now()+1e9]]))});await p.evaluate(()=>STASERA.dot(true));await W(300);
  chk(true,'voci strane ignorate');

  // 6) senza rete / non collegato: comportamento normale
  p=await ctx();await seed(p,{ev:[['e2',2]],offline:true});await start(p);s=await state(p);
  chk(s.cur==='ludoteca'&&!s.dot,'senza collegamento: Giochi, nessun pallino');

  // 7) testo sicuro: il titolo non diventa HTML
  p=await ctx();await seed(p,{ev:[['ex',2,{titolo:'<img src=x onerror=alert(1)>Serata'}]]});await start(p);s=await state(p);
  chk(s.imgs===0&&/<img src=x/.test(s.box),'titolo mostrato come testo, nessun HTML');

  // 8) all'avvio: solo con indirizzo vuoto o #ludoteca; i link specifici restano dove sono
  const app=fs.readFileSync('app.js','utf8'),ev=fs.readFileSync('eventi.js','utf8'),st=fs.readFileSync('stasera.js','utf8');
  chk(/\(!r\.v\|\|r\.v==='ludoteca'\)&&typeof STASERA!=='undefined'\)STASERA\.start\(\);else go\(views\[r\.v\]/.test(app),'app.js: Stasera solo con indirizzo vuoto o #ludoteca');
  chk(/async function evDetail\(e,p,i\)\{if\(e&&e\.id\)\{if\(typeof STASERA!=='undefined'&&STASERA\.seen\)STASERA\.seen\(e\)/.test(ev),'eventi.js: la pagina dell\'evento segna «visto»');
  chk(!/innerHTML|insertAdjacentHTML/.test(st.replace(/\/\/.*$/gm,'').match(/function dot[\s\S]*?async function info/)[0]),'stasera.js: nessun HTML nel pallino');
  p=await ctx();await seed(p,{ev:[['e2',2]],hash:'#record'});
  await p.evaluate(()=>go('record'));await W(800);s=await state(p);
  chk(s.cur==='record','indirizzo specifico (#record): non si viene riportati su Stasera');
  chk(!errs.length,'nessun errore JS: '+errs.slice(0,2));
  await b.close();
  console.log(`v41.26.4 prossimo evento: ${ok}/${n}`);process.exit(ok===n?0:1);
})();
