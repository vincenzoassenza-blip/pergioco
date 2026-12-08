// node tests/v41.23-nav-stasera.test.js — BP-16 barra a 5 schede, menu avatar, avviso, vecchi link, «Stasera»; BP-14 benvenuto e tessera
const P=n=>n+(+process.env.PGT_BASE||0); // porta spostata dal lanciatore per girare in parallelo (PGT_BASE=0 = porte originali)
const pw=require('playwright-core');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const W=ms=>new Promise(r=>setTimeout(r,ms));
const seed=async(p,o)=>{
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  await p.goto('http://localhost:'+P(8799)+'/'+(o.hash||''));
  await p.waitForTimeout(900);
  await p.evaluate(o=>{
    document.body.classList.remove('gate');
    if(!o.keepLS){localStorage.clear();sessionStorage.clear()}
    if(o.welcome)sessionStorage.setItem('pg-welcome','login');
    const staff=!!o.staff;admin=staff;localStorage.setItem('pergioco-mode',staff?'admin':'socio');
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'Rossi',active:true},{id:'m3',nome:'<img src=x onerror=alert(1)>',cognome:'X',active:true}];
    const gs=[{id:'g1',name:'Catan',min:3,max:4},{id:'g2',name:'Azul',min:2,max:4}];
    const td=romeEveningDate();
    window._TS=o.tables?[
      {id:'t1',date:td,hostId:'m2',seats:4,gameId:'g1',typeId:'board',players:[{memberId:'m2'}],status:'open'},
      ...(o.tables>1?[{id:'t2',date:td,hostId:'m3',seats:2,gameId:'g2',typeId:'board',players:[{memberId:'m3'}],status:'open'}]:[])]:[];
    window._EVS=o.event?[{id:'e1',titolo:'Torneo di Catan',inizio:td+'T20:30:00+01:00',annullato:false}]:[];
    window._seat=[];window._rpc=[];window._ci=[];
    DB.games=async()=>gs;DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>window._TS;
    DB.seat=async(id,a,m)=>{window._seat.push([id,a,m]);const t=window._TS.find(x=>x.id===id);if(t&&a==='join')t.players.push({memberId:m});return t};
    DB.saveTable=async t=>t;
    const q=d=>{const r={select:()=>r,eq:()=>r,order:()=>Promise.resolve({data:d,error:null}),then:f=>f({data:d,error:null})};return r};
    const client={rpc:async(fn,a)=>{window._rpc.push(fn);
        if(fn==='serata_ci_sono'){if(a.p_on){if(!window._ci.includes('m1'))window._ci.push('m1')}else window._ci=window._ci.filter(x=>x!=='m1');return{data:{n:window._ci.length},error:null}}
        if(fn==='serata_ci_sono_lista')return{data:{giorno:td,ids:window._ci.slice()},error:null};
        if(fn==='my_tessera')return{data:o.tessera||{nome:'<b>Vincenzo</b>',cognome:'Assenza',numero:'A-12',anno:2026,stato:'valida',foto:null},error:null};
        return{data:null,error:null}},
      from:t=>q(t==='eventi'?window._EVS:[]),storage:{from:()=>({createSignedUrls:async()=>({data:[],error:null})})}};
    const R=DB.remote||{};R.user=async()=>({id:'u1',email:'socio@example.com'});R.isAdmin=async()=>staff;R.modCached=false;R.adminCached=staff;R.client=client;
    DB.remote=R;DB.status='online';
    if(typeof drawModeBtn==='function')drawModeBtn();
  },o);
  await p.waitForTimeout(400);
  if(o.noHint)await p.evaluate(()=>{const k=(typeof PGW!=='undefined'&&PGW.hintKey)?PGW.hintKey('u1'):'pg-hint-nav:41.23:u1';localStorage.setItem(k,'1');const h=document.getElementById('pghint');if(h)h.remove()});
};
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async()=>{const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:390,height:844},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();p.on('pageerror',e=>errs.push(e.message));p.on('dialog',d=>d.dismiss());return p};

  // --- Barra e menu avatar (socio) ---
  let p=await ctx();await seed(p,{tables:0});
  await p.evaluate(()=>go('ludoteca'));await W(600);
  const nav=await p.evaluate(()=>[...document.querySelectorAll('#tabs button')].map(x=>({v:x.dataset.v,t:x.querySelector('span').textContent,fs:getComputedStyle(x.querySelector('span')).fontSize})));
  chk(nav.map(x=>x.t).join(',')==='Giochi,Agenda,Partita,Record,Community','5 schede nell\'ordine giusto');
  chk(nav[2].v==='nuova','Partita al centro');
  chk(nav.every(x=>x.fs==='12px'),'etichette 12px');
  const av=await p.evaluate(()=>{const r=document.getElementById('avbtn').getBoundingClientRect();return[r.width,r.height]});
  chk(av[0]>=44&&av[1]>=44,'avatar ≥ 44px: '+av);
  chk(await p.evaluate(()=>!!document.getElementById('pghint')&&/Il tuo profilo ora è qui/.test(document.getElementById('pghint').textContent)),'avviso «Il tuo profilo ora è qui»');
  await p.click('#avbtn');await W(200);
  chk(!await p.$('#pghint'),'toccando l\'avatar l\'avviso sparisce');
  chk(await p.evaluate(()=>localStorage.getItem('pg-hint-nav:41.23:u1')==='1'),'avviso ricordato per questo utente e questa versione');
  const labs=await p.evaluate(()=>[...document.querySelectorAll('#havmenu [role=menuitem]')].map(x=>x.dataset.hav));
  chk(labs.join(',')==='profilo,tessera,altro,esci','menu socio: Profilo, Tessera, Info e account, Esci ('+labs+')');
  await p.click('#havmenu [data-hav="profilo"]');await W(700);
  chk(await p.evaluate(()=>window._cur==='profilo'&&document.getElementById('avbtn').classList.contains('on')),'Profilo dal menu avatar, avatar evidenziato');
  await W(400);
  chk(await p.evaluate(()=>!!document.getElementById('pgprofb')&&!!document.getElementById('pgrivedi')),'Profilo: «La mia tessera» e «Rivedi il benvenuto»');
  // tessera
  await p.evaluate(()=>PGW.tessera());await W(400);
  const tes=await p.evaluate(()=>{const d=document.getElementById('pgtes');return d&&{t:d.textContent,img:d.querySelectorAll('img').length,b:d.querySelectorAll('b').length}});
  chk(tes&&/Valida/.test(tes.t)&&/A-12/.test(tes.t)&&/2026/.test(tes.t)&&!/scad/i.test(tes.t),'tessera: stato Valida, numero, anno, niente scadenza');
  chk(tes&&/<b>Vincenzo<\/b>/.test(tes.t)&&tes.b===0,'tessera: nome come testo (XSS)');
  await p.evaluate(()=>document.getElementById('pgtes').close());
  // vecchi link
  await p.evaluate(()=>{location.hash='#altro'});await W(800);
  chk(await p.evaluate(()=>window._cur==='altro'),'vecchio link #altro funziona');
  await p.evaluate(()=>{location.hash='#profilo'});await W(800);
  chk(await p.evaluate(()=>window._cur==='profilo'),'vecchio link #profilo funziona');
  await p.context().close();

  // --- staff: Gestione nel menu ---
  p=await ctx();await seed(p,{staff:true,noHint:true});await p.evaluate(()=>go('ludoteca'));await W(500);
  await p.click('#avbtn');await W(200);
  const sl=await p.evaluate(()=>[...document.querySelectorAll('#havmenu [role=menuitem]')].map(x=>x.textContent));
  chk(sl.includes('Gestione')&&sl.some(x=>/modalità/.test(x)),'menu staff: Gestione e cambio modalità');
  await p.evaluate(()=>[...document.querySelectorAll('#havmenu [role=menuitem]')].find(x=>/Gestione/.test(x.textContent)).click());await W(800);
  chk(await p.evaluate(()=>window._cur==='altro'),'Gestione apre la pagina staff');
  await p.context().close();

  // --- Benvenuto al primo accesso ---
  p=await ctx();await seed(p,{welcome:true,noHint:true});
  await p.evaluate(()=>PGW.maybeWelcome());await W(300);
  chk(await p.evaluate(()=>!!document.getElementById('pgwel')&&/1 di 3/.test(document.getElementById('pgwel').textContent)),'benvenuto: passo 1 di 3');
  const eqH=async()=>p.evaluate(()=>{const b=[...document.querySelectorAll('#pgwel .pgwbt button')].map(x=>Math.round(x.getBoundingClientRect().height));return b.length===2&&b[0]===b[1]&&b[0]>=44});
  chk(await eqH(),'benvenuto passo 1: tasti stessa altezza ≥44 px');
  await p.click('#pgwnext');await W(100);
  chk(await eqH(),'benvenuto passo 2: tasti stessa altezza ≥44 px');
  await p.click('#pgwnext');await W(100);
  chk(await p.evaluate(()=>/3 di 3/.test(document.getElementById('pgwel').textContent)&&/Iniziamo/.test(document.getElementById('pgwnext').textContent)),'benvenuto: passo 3');
  await p.click('#pgwnext');await W(200);
  chk(await p.evaluate(()=>!document.getElementById('pgwel')&&localStorage.getItem('pg-welcome-done:u1')==='1'&&!sessionStorage.getItem('pg-welcome')),'benvenuto chiuso e ricordato, chiave pg-welcome consumata');
  chk(await p.evaluate(async()=>{sessionStorage.setItem('pg-welcome','login');return (await PGW.maybeWelcome())===false&&!document.getElementById('pgwel')}),'non si ripresenta allo stesso utente');
  await p.evaluate(()=>PGW.welcome());await W(200);
  chk(await p.evaluate(()=>!!document.getElementById('pgwel')),'si riapre a richiesta (Profilo)');
  await p.context().close();

  // --- Stasera: con tavoli ed evento ---
  p=await ctx();await seed(p,{tables:2,event:true,noHint:true});
  await p.evaluate(()=>STASERA.start());await W(1200);
  // v41.26.6: con un evento nuovo (anche di oggi) si apre la scheda «Eventi»; poi si passa a Tavoli/Stasera per i controlli sotto
  chk(await p.evaluate(()=>window._cur==='eventi'),'oggi ci sono tavoli e un evento nuovo: si apre «Eventi» (v41.26.6)');
  await p.evaluate(()=>go('stasera'));await W(1200);
  chk(await p.evaluate(()=>document.querySelector('#tabs [data-v="serata"]').classList.contains('on')),'Stasera evidenzia Agenda');
  const sx=await p.evaluate(()=>{const s=document.getElementById('stx');return s&&{t:s.textContent,sit:!!document.getElementById('stsit')&&!document.getElementById('stsit').disabled,open:!!document.getElementById('stopen'),ci:!!document.getElementById('stci'),list:!!document.querySelector('#tl .agt'),h:document.getElementById('stsit').getBoundingClientRect().height}});
  chk(sx&&/2 tavoli aperti/.test(sx.t)&&/4 posti liberi/.test(sx.t),'riepilogo tavoli e posti liberi');
  chk(sx&&!/Torneo di Catan/.test(sx.t),'nessun riquadro evento dentro Stasera/Tavoli (v41.26.6)');
  chk(sx&&sx.sit&&sx.h>=48,'«Siediti» grande e attivo');
  chk(sx&&sx.open,'«Apri un tavolo»');
  chk(sx&&sx.list,'sotto c\'è l\'Agenda di oggi (stessi dati)');
  await p.click('#stsit');await W(300);
  chk(await p.evaluate(()=>!!document.querySelector('.stov')&&document.querySelectorAll('.stov .stsrow').length===2),'più tavoli: si sceglie dove sedersi');
  chk(await p.evaluate(()=>{const r=[...document.querySelectorAll('.stov .stsrow')].map(x=>x.innerHTML).join('');return !/<img src=x/.test(r)}),'nomi nel foglio escaped');
  await p.evaluate(()=>document.querySelector('.stov .stsrow button').click());await W(1000);
  chk(await p.evaluate(()=>window._seat.length===1&&window._seat[0][1]==='join'&&window._seat[0][2]==='m1'),'«Siediti» usa la stessa azione dell\'Agenda');
  chk(await p.evaluate(()=>window._cur==='stasera'&&/Sei già seduto/.test(document.getElementById('stsit').textContent)),'dopo: resta su Stasera, già seduto');
  await p.click('#stci');await W(500);
  chk(await p.evaluate(()=>{const n=document.getElementById('stcin'),t=document.querySelector('.stcit');return document.getElementById('stci').getAttribute('aria-pressed')==='true'&&n&&!n.hidden&&n.textContent==='Ci sono 1'&&/Vincenzo A\./.test(t.textContent)&&!/Assenza/.test(t.textContent)&&!t.querySelector('img')}),'«Ci sono»: numero e nome');
  await p.click('#stci');await W(500);
  chk(await p.evaluate(()=>{const n=document.getElementById('stcin');return document.getElementById('stci').getAttribute('aria-pressed')==='false'&&n.hidden&&/Nessuno ha ancora detto/.test(document.querySelector('.stcit').textContent)}),'«Ci sono» si toglie, elenco vuoto');
  await p.evaluate(()=>{const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'Rossi',active:true},{id:'m3',nome:'<img src=x onerror=alert(1)>',cognome:'X',active:true},{id:'m4',nome:'Luca',cognome:'Bianchi',active:true},{id:'m5',nome:'Sara',cognome:'Neri',active:true},{id:'m6',nome:'Paolo',cognome:'Verdi',active:true},{id:'m7',nome:'Elena',cognome:'Gialli',active:true}];DB.members=async()=>ms;window._ci=ms.map(m=>m.id);const x=document.getElementById('stx');if(x)x.remove()});
  await p.evaluate(()=>go('stasera'));await W(1000);
  chk(await p.evaluate(()=>{const n=document.getElementById('stcin'),t=document.querySelector('.stcit');return n&&n.textContent==='Ci sono 7'&&/Vincenzo A\./.test(t.textContent)&&/\+2$/.test(t.textContent)&&!t.querySelector('img')&&t.textContent.includes('<img src=x')}),'«Ci sono»: elenco compatto +N, nome come testo');
  chk(await p.evaluate(()=>window._rpc.includes('serata_ci_sono')&&window._rpc.includes('serata_ci_sono_lista')),'via RPC');
  // azione dell'Agenda dentro Stasera: tipo/lascia -> resta su Stasera
  await p.evaluate(()=>{const b=document.querySelector('[data-lv]');if(b)b.click()});await W(1000);
  chk(await p.evaluate(()=>window._cur==='stasera'),'«Lascia il posto» dall\'Agenda resta su Stasera');
  await p.context().close();

  // --- un solo tavolo: Siediti diretto ---
  p=await ctx();await seed(p,{tables:1,noHint:true});await p.evaluate(()=>go('stasera'));await W(1000);
  await p.click('#stsit');await W(900);
  chk(await p.evaluate(()=>window._seat.length===1&&window._seat[0][0]==='t1'&&!document.querySelector('.stov')),'un solo tavolo: «Siediti» diretto');
  await p.context().close();

  // --- giorno senza niente: si apre Giochi ---
  p=await ctx();await seed(p,{tables:0,event:false});await p.evaluate(()=>STASERA.start());await W(900);
  chk(await p.evaluate(()=>window._cur==='ludoteca'),'giorno senza tavoli né eventi: Giochi come sempre');
  await p.context().close();

  // --- solo evento ---
  p=await ctx();await seed(p,{tables:0,event:true});await p.evaluate(()=>STASERA.start());await W(1000);
  chk(await p.evaluate(()=>window._cur==='eventi'),'solo evento (nuovo): si apre la scheda «Eventi» (v41.26.6)');
  await p.evaluate(()=>go('stasera'));await W(1200);
  chk(await p.evaluate(()=>document.getElementById('stsit').disabled&&/Nessun tavolo/.test(document.getElementById('stx').textContent)&&!document.querySelector('.stev')),'Stasera senza tavoli: «Siediti» disattivato, nessun riquadro evento');
  await p.context().close();

  // home #ludoteca + tavoli oggi → Stasera (è così che si comporta un refresh sulla home)
  p=await ctx();await seed(p,{tables:2,noHint:true});await p.evaluate(()=>STASERA.start());await W(1200);
  chk(await p.evaluate(()=>window._cur==='stasera'),'refresh sulla home (Giochi) con tavoli oggi: si apre Stasera');
  await p.context().close();

  // stato vuoto: #stasera sempre raggiungibile, con «Apri un tavolo»
  p=await ctx();await seed(p,{tables:0,event:false,noHint:true});await p.evaluate(()=>{window.tFabGo=()=>{window._fab=1};go('stasera')});await W(1000);
  chk(await p.evaluate(()=>window._cur==='stasera'&&/Nessun tavolo/.test(document.getElementById('stx').textContent)&&!!document.getElementById('stopen')),'Stasera vuota: messaggio utile e «Apri un tavolo»');
  await p.click('#stopen');await W(200);
  chk(await p.evaluate(()=>window._fab===1),'«Apri un tavolo» nello stato vuoto funziona');
  await p.context().close();

  // la vecchia chiave globale non basta: dopo l'aggiornamento l'avviso si rivede una volta
  p=await ctx();await seed(p,{});await p.evaluate(()=>{localStorage.setItem('pg-hint-avatar','1');const h=document.getElementById('pghint');if(h)h.remove()});
  await p.evaluate(()=>PGW.hint());await W(300);
  chk(await p.evaluate(()=>!!document.getElementById('pghint')),'chi aveva già chiuso il vecchio avviso lo rivede una volta dopo l\'aggiornamento');
  await p.context().close();

  chk(!errs.length,'nessun errore JS: '+errs.join(' | '));
  await b.close();
  console.log(`v41.23 nav-stasera: ${ok}/${n}`);process.exit(ok===n?0:1);
})().catch(e=>{console.error(e);process.exit(1)});
