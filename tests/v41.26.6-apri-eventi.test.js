// node tests/v41.26.6-apri-eventi.test.js — v41.26.6: con un evento nuovo (oggi o entro 7 giorni, non visto) la pagina Agenda si apre sulla scheda «Eventi»,
// con il numero arancione sulla linguetta «Eventi» e l'evento nuovo per primo ed evidenziato («Nuovo»). Niente riquadro evento dentro Stasera/Tavoli.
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
    const staff=!!o.staff;admin=staff;localStorage.setItem('pergioco-mode',staff?'admin':'socio');
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'}];
    const gs=[{id:'g1',name:'Catan',min:3,max:4}];
    window.EVD=n=>{const t=romeEveningDate().split('-').map(Number);return new Date(Date.UTC(t[0],t[1]-1,t[2]+n,19,0)).toISOString()};
    window._EVS=(o.ev||[]).map(([id,n,extra])=>Object.assign({id,titolo:'Evento '+id,inizio:window.EVD(n),chiusura:window.EVD(n),annullato:false},extra||{}));
    window._TS=o.ts||[];window._rpc=[];
    DB.games=async()=>gs;DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>window._TS;DB.saveTable=async t=>t;
    EV.mine=async()=>[];EV.info=async()=>({occupati:0,attesa:0,presenti:0});EV.presenze=async()=>({eventi:0,tornei:0});
    const q=d=>{const r={select:()=>r,eq:()=>r,order:()=>Promise.resolve({data:d(),error:null}),then:f=>f({data:d(),error:null})};return r};
    const client={rpc:async fn=>{window._rpc.push(fn);if(fn==='serata_ci_sono_lista')return{data:{giorno:'',ids:[]},error:null};return{data:null,error:null}},
      from:t=>q(()=>t==='eventi'?window._EVS:[]),storage:{from:()=>({createSignedUrls:async()=>({data:[],error:null})})}};
    const R=DB.remote||{};R.user=async()=>({id:'u1',email:'socio@example.com'});R.isAdmin=async()=>staff;R.modCached=false;R.adminCached=staff;R.client=client;
    DB.remote=R;DB.status=o.offline?'offline':'online';
    const k=(typeof PGW!=='undefined'&&PGW.hintKey)?PGW.hintKey('u1'):'pg-hint-nav:41.23:u1';localStorage.setItem(k,'1');
  },o);
  await p.waitForTimeout(300);
};
const state=p=>p.evaluate(()=>{const b=document.querySelector('#tabs button[data-v="serata"]');const seg=document.querySelector('.evseg');
  const eb=seg&&seg.querySelector('[data-sv="eventi"]');const cards=[...document.querySelectorAll('#view .evc')];
  return{cur:window._cur,dot:!!b.querySelector('.navdot'),stx:!!document.getElementById('stx'),stev:!!document.querySelector('.stev'),
   seg:!!seg,badge:eb&&eb.querySelector('.evcnt')?eb.querySelector('.evcnt').textContent:null,badgeAria:eb?eb.getAttribute('aria-label'):null,
   cards:cards.map(c=>c.dataset.ev),nuovo:cards.filter(c=>c.classList.contains('evnuovo')).map(c=>c.dataset.ev),label:cards.filter(c=>c.querySelector('.evnuovolab')).map(c=>c.querySelector('.evnuovolab').textContent)}});

(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async()=>{const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:390,height:844},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();p.on('pageerror',e=>errs.push(e.message));p.on('dialog',d=>d.dismiss());return p};
  const start=async p=>{await p.evaluate(()=>STASERA.start());await W(1500)};
  let p,s;

  // 1) evento tra 3 giorni non visto: si apre Eventi, badge «1», evento evidenziato «Nuovo»
  p=await ctx();await seed(p,{ev:[['e3',3]]});await start(p);s=await state(p);
  chk(s.cur==='eventi','evento tra 3 giorni non visto: si apre Eventi ('+s.cur+')');
  chk(s.badge==='1','badge «1» sulla linguetta Eventi ('+s.badge+')');
  chk(/nuovo evento/.test(s.badgeAria||''),'etichetta accessibile del badge ('+s.badgeAria+')');
  chk(s.nuovo.join()==='e3'&&s.label.join()==='Nuovo','evento nuovo evidenziato con «Nuovo» ('+JSON.stringify([s.nuovo,s.label])+')');
  chk(s.dot,'pallino rosso sull\'icona Agenda nella barra in basso resta');

  // 2) limite 7 giorni
  p=await ctx();await seed(p,{ev:[['e7',7]]});await start(p);s=await state(p);
  chk(s.cur==='eventi'&&s.badge==='1','evento tra 7 giorni: Eventi con badge');
  p=await ctx();await seed(p,{ev:[['e8',8]]});await start(p);s=await state(p);
  chk(s.cur==='ludoteca'&&s.dot,'evento tra 8 giorni: Giochi, pallino Agenda comunque');

  // 3) evento di oggi non visto → Eventi; visto → Stasera (come prima), senza riquadro evento
  p=await ctx();await seed(p,{ev:[['e0',0]]});await start(p);s=await state(p);
  chk(s.cur==='eventi'&&s.nuovo.join()==='e0','evento di oggi non visto: Eventi, evidenziato');
  await p.evaluate(()=>STASERA.seen(window._EVS[0]));await p.evaluate(()=>go('ludoteca'));await start(p);s=await state(p);
  chk(s.cur==='stasera','evento di oggi già visto: Stasera come prima ('+s.cur+')');
  chk(s.stx&&!s.stev,'Stasera senza riquadro evento ('+JSON.stringify([s.stx,s.stev])+')');
  chk(s.badge===null&&!s.dot,'visto: badge Eventi e pallino spariti');

  // 4) evento futuro visto, nessun tavolo: Giochi
  p=await ctx();await seed(p,{ev:[['e3',3]]});
  await p.evaluate(()=>STASERA.seen(window._EVS[0]));await start(p);s=await state(p);
  chk(s.cur==='ludoteca','evento futuro visto: Giochi ('+s.cur+')');

  // 5) più eventi: il più vicino nuovo per primo; annullati ignorati; conteggio badge
  p=await ctx();await seed(p,{ev:[['e5',5],['e2',2],['e4',4]]});await start(p);s=await state(p);
  chk(s.cur==='eventi'&&s.cards[0]==='e2'&&s.nuovo.join()==='e2','più eventi: il più vicino nuovo per primo ('+s.cards.join()+')');
  chk(s.badge==='3','badge = 3 eventi nuovi ('+s.badge+')');
  await p.evaluate(()=>STASERA.seen(window._EVS.find(e=>e.id==='e2')));await p.evaluate(()=>go('eventi'));await W(1200);s=await state(p);
  chk(s.badge==='2'&&s.nuovo.join()==='e4','visto e2: badge 2, evidenziato e4 ('+s.badge+' '+s.nuovo+')');
  p=await ctx();await seed(p,{ev:[['ec',2,{annullato:true}]]});await start(p);s=await state(p);
  chk(s.cur==='ludoteca'&&!s.dot,'evento annullato: niente Eventi, niente pallino');

  // 6) barra in basso «Agenda»
  p=await ctx();await seed(p,{ev:[['e3',3]]});await p.evaluate(()=>go('record'));await W(800);
  await p.click('#tabs button[data-v="serata"]');await W(1800);s=await state(p);
  chk(s.cur==='eventi','tocco Agenda in basso con evento nuovo: Eventi ('+s.cur+')');
  await p.click('.evseg [data-sv="serata"]');await W(1500);s=await state(p);
  chk(s.cur==='serata'&&!s.stev,'linguetta Tavoli: tavoli, nessun riquadro evento ('+s.cur+')');
  await p.evaluate(()=>STASERA.seen(window._EVS[0]));await p.evaluate(()=>go('record'));await W(600);
  await p.click('#tabs button[data-v="serata"]');await W(1800);s=await state(p);
  chk(s.cur==='serata','evento visto: tocco Agenda apre Tavoli ('+s.cur+')');

  // 7) staff: interruttore Prossimi/Archivio e Coppa sotto l'evento nuovo
  p=await ctx();await seed(p,{ev:[['e3',3]],staff:true});await start(p);await W(800);
  const st=await p.evaluate(()=>{const nv=document.querySelector('.evc.evnuovo');const ar=document.querySelector('[data-ar]');const cp=document.querySelector('.cpc');
   const top=e=>e?Math.round(e.getBoundingClientRect().top):null;return{nv:top(nv),ar:top(ar),cp:top(cp)}});
  chk(st.nv!=null&&(st.ar==null||st.nv<st.ar)&&(st.cp==null||st.nv<st.cp),'staff: evento nuovo sopra Prossimi/Archivio e Coppa ('+JSON.stringify(st)+')');

  // 8) senza rete
  p=await ctx();await seed(p,{ev:[['e2',2]],offline:true});await start(p);s=await state(p);
  chk(s.cur==='ludoteca','senza collegamento: Giochi');

  // 9) titolo malevolo mostrato come testo
  p=await ctx();await seed(p,{ev:[['ex',2,{titolo:'<img src=x onerror=alert(1)>Serata'}]]});await start(p);
  const x=await p.evaluate(()=>{const c=document.querySelector('.evc.evnuovo');return{imgs:c?c.querySelectorAll('img').length:-1,t:c?c.textContent:''}});
  chk(x.imgs===0&&/<img src=x/.test(x.t),'titolo evento come testo, nessun HTML');

  // 10) indirizzo specifico resta
  p=await ctx();await seed(p,{ev:[['e2',2]],hash:'#record'});await p.evaluate(()=>go('record'));await W(800);s=await state(p);
  chk(s.cur==='record','#record: non si viene portati su Eventi');

  chk(!errs.length,'nessun errore JS: '+errs.slice(0,2));
  await b.close();
  console.log(`v41.26.6 apri eventi: ${ok}/${n}`);process.exit(ok===n?0:1);
})();
