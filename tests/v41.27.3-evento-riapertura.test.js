// node tests/v41.27.3-evento-riapertura.test.js — v41.27.3: la schermata (pannello) dell'evento non si riapre più da sola dopo essere stata chiusa.
// Prima: chiudendo il pannello l'indirizzo restava #eventi/<id> e window._evid restava impostato, quindi ogni ridisegno della lista Eventi
// (cambio modalità admin/utente, aggiornamento dati, Prenota, Chiudi/Riapri evento) riapriva il pannello.
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const BASE='http://localhost:'+P(8799)+'/';
const seed=async(p,o={})=>{
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  await p.goto(BASE+(o.hash||''));await p.waitForTimeout(900);
  await p.evaluate(o=>{
    document.body.classList.remove('gate');localStorage.clear();sessionStorage.clear();localStorage.setItem('pg-hint-nav:41.23:u1','1');
    const staff=!!o.staff;admin=staff;localStorage.setItem('pergioco-mode',staff?'admin':'socio');
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'A.',active:true,userId:'u1'}];
    const iso=h=>new Date(Date.now()+h*36e5).toISOString();
    window._EVS=[{id:'e1',titolo:'Serata giochi',descrizione:null,luogo:'Sede',immagine:null,inizio:iso(o.past?-1:48),chiusura:iso(o.past?-2:24),posti:20,solo_soci:false,torneo:false,annullato:false,quota:null,caparra:null,quota_ospiti:null,max_ospiti:0,concluso_il:null,concluso_da:null}];
    window._mine=[];
    DB.games=async()=>[];DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];
    const res=d=>Promise.resolve({data:d,error:null});
    const q=t=>{const d=()=>t==='eventi'?window._EVS:[];const r={select:()=>r,eq:()=>r,order:()=>res(d()),then:f=>f({data:d(),error:null})};return r};
    const client={rpc:async(fn)=>{
      if(fn==='evento_info')return{data:{occupati:3,attesa:0,presenti:2,nomi:[]},error:null};
      if(fn==='evento_squadra_info')return{data:{squadra:[],grazie:0,mio:false,puo:false,iniziato:true,svolto:true},error:null};
      if(fn==='evento_prenota'){window._mine=[{evento_id:'e1',stato:'confermata'}];return{data:'confermata',error:null}}
      if(fn==='evento_annulla'){window._mine=[];return{data:null,error:null}}
      if(fn==='evento_chiudi'){window._EVS[0].concluso_il=new Date().toISOString();return{data:{},error:null}}
      if(fn==='evento_riapri'){window._EVS[0].concluso_il=null;return{data:null,error:null}}
      return{data:null,error:null}},from:q,storage:{from:()=>({createSignedUrls:async()=>({data:[],error:null})})}};
    const R=DB.remote||{};R.user=async()=>({id:'u1',email:'socio@example.com'});R.isAdmin=async()=>staff;R.modCached=false;R.adminCached=staff;R.client=client;
    DB.remote=R;DB.status='online';EV.mine=async()=>window._mine;
  },o);
  await p.waitForTimeout(300);
};
const st=p=>p.evaluate(()=>({hash:location.hash,evid:window._evid,panels:document.querySelectorAll('.mdl[data-evdetail]').length,mdl:document.querySelectorAll('.mdl').length,
  staff:!!document.querySelector('.mdl[data-evdetail] #evpr'),riapri:!!document.querySelector('#evriapri'),canc:!!document.querySelector('#evcanc'),hist:history.length}));
const boot=p=>p.evaluate(()=>{const r=applyRoute(START);if((!r.v||r.v==='ludoteca')&&typeof STASERA!=='undefined')STASERA.start();else go(views[r.v]?r.v:'ludoteca')});
const link=async p=>{await p.evaluate(()=>{const a=document.createElement('a');a.href='#eventi/e1';a.id='lnk';a.textContent='x';document.body.append(a)});await p.click('#lnk');await p.waitForTimeout(1800);await p.evaluate(()=>document.getElementById('lnk').remove())};
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async()=>{const c=await b.newContext({serviceWorkers:'block',viewport:{width:360,height:800},locale:'it-IT',timezoneId:'Europe/Rome'});const p=await c.newPage();p.on('pageerror',e=>errs.push(e.message));return p};
  let p,s;
  // --- pannello chiuso con «Chiudi»: cambio modalità e aggiornamento dati non lo riaprono; indirizzo torna #eventi
  p=await ctx();await seed(p,{staff:true});
  await p.evaluate(()=>go('ludoteca'));await p.waitForTimeout(500);
  await p.evaluate(()=>go('eventi'));await p.waitForTimeout(800);
  await p.click('[data-ev="e1"]');await p.waitForTimeout(1500);s=await st(p);
  chk(s.panels===1&&s.hash==='#eventi/e1','tocco su un evento: il pannello si apre e l\'indirizzo è #eventi/<id>');
  await p.click('.mdl[data-evdetail] [data-close]');await p.waitForTimeout(800);s=await st(p);
  chk(s.panels===0&&s.hash==='#eventi'&&!s.evid,'«Chiudi»: pannello chiuso, indirizzo #eventi, _evid azzerato');
  await p.evaluate(()=>setMode('user'));await p.waitForTimeout(1500);s=await st(p);chk(s.panels===0,'cambio in modalità utente: il pannello non si riapre');
  await p.evaluate(()=>setMode('admin'));await p.waitForTimeout(1500);s=await st(p);chk(s.panels===0,'cambio in modalità admin: il pannello non si riapre');
  await p.evaluate(()=>document.dispatchEvent(new Event('pergioco-refreshed')));await p.waitForTimeout(1500);s=await st(p);chk(s.panels===0,'aggiornamento dati (pergioco-refreshed): il pannello non si riapre');
  // --- tocco fuori dal pannello
  await p.click('[data-ev="e1"]');await p.waitForTimeout(1500);s=await st(p);chk(s.panels===1,'si può riaprire l\'evento toccandolo di nuovo');
  await p.mouse.click(3,400);await p.waitForTimeout(800);s=await st(p);chk(s.panels===0&&s.hash==='#eventi'&&!s.evid,'tocco fuori: pannello chiuso, indirizzo #eventi');
  await p.evaluate(()=>setMode('user'));await p.waitForTimeout(1500);s=await st(p);chk(s.panels===0,'dopo il tocco fuori, cambio modalità: il pannello non si riapre');
  await p.close();
  // --- pannello ancora aperto: i ridisegni lo aggiornano sul posto, senza doppioni
  p=await ctx();await seed(p,{staff:true});
  await p.evaluate(()=>go('eventi'));await p.waitForTimeout(800);
  await p.click('[data-ev="e1"]');await p.waitForTimeout(1500);
  await p.evaluate(()=>setMode('user'));await p.waitForTimeout(1500);s=await st(p);
  chk(s.panels===1&&s.mdl===1&&!s.staff,'pannello aperto + modalità utente: un solo pannello, aggiornato (niente pulsanti staff)');
  await p.evaluate(()=>setMode('admin'));await p.waitForTimeout(1500);s=await st(p);
  chk(s.panels===1&&s.mdl===1&&s.staff,'pannello aperto + modalità admin: un solo pannello, di nuovo con i pulsanti staff');
  await p.goBack();await p.waitForTimeout(1000);s=await st(p);chk(s.panels===0&&s.hash==='#eventi','tasto Indietro: chiude il pannello aperto (e l\'indirizzo torna #eventi)');
  await p.close();
  // --- link condiviso #eventi/<id> mentre l'app è aperta, e all'avvio a freddo
  p=await ctx();await seed(p,{staff:false});
  await p.evaluate(()=>go('ludoteca'));await p.waitForTimeout(500);
  await link(p);s=await st(p);chk(s.panels===1,'link #eventi/<id> con l\'app aperta: apre l\'evento una volta');
  await p.click('.mdl[data-evdetail] [data-close]');await p.waitForTimeout(800);
  await p.evaluate(()=>setMode('admin'));await p.waitForTimeout(1500);s=await st(p);chk(s.panels===0&&s.hash==='#eventi','link: dopo la chiusura, cambio modalità non riapre');
  await p.close();
  p=await ctx();await seed(p,{staff:false,hash:'#eventi/e1'});
  await boot(p);await p.waitForTimeout(2500);s=await st(p);chk(s.panels===1,'avvio a freddo con #eventi/<id>: apre l\'evento');
  await p.close();
  // --- Prenota e conferma, Annulla prenotazione: il pannello chiuso dall'azione non si riapre
  p=await ctx();await seed(p,{staff:false});
  await p.evaluate(()=>go('eventi'));await p.waitForTimeout(800);
  await p.click('[data-ev="e1"]');await p.waitForTimeout(1500);
  await p.click('#evbook');await p.waitForTimeout(1200);s=await st(p);chk(s.panels===0&&s.mdl===1,'Prenota: il pannello si chiude e compare il messaggio di conferma');
  await p.click('.mdl:not([data-evdetail]) [data-k="1"]');await p.waitForTimeout(1500);s=await st(p);chk(s.panels===0&&s.mdl===0&&s.hash==='#eventi','chiuso il messaggio di conferma: il pannello dell\'evento non si riapre');
  await p.click('[data-ev="e1"]');await p.waitForTimeout(1500);s=await st(p);chk(s.panels===1&&s.canc,'riaprendo l\'evento si vede «Annulla prenotazione»');
  await p.click('#evcanc');await p.waitForTimeout(500);await p.click('.mdl [data-k="1"]');await p.waitForTimeout(1500);s=await st(p);
  chk(s.panels===0&&s.mdl===0,'Annulla prenotazione: il pannello non si riapre');
  await p.close();
  // --- Chiudi evento / Riapri evento (staff)
  p=await ctx();await seed(p,{staff:true,past:true});
  await p.evaluate(()=>go('eventi'));await p.waitForTimeout(800);
  await p.click('[data-ev="e1"]');await p.waitForTimeout(1500);
  await p.click('#evchiudi');await p.waitForTimeout(500);await p.click('.mdl:not([data-evdetail]) [data-k="1"]');await p.waitForTimeout(1500);s=await st(p);
  chk(s.panels===0&&s.mdl===0&&s.hash==='#eventi','«Chiudi evento»: il pannello non si riapre');
  // Riapri evento: l'evento concluso è nell'Archivio (staff); lo riapro da lì, poi «Riapri evento»
  await p.click('[data-ar="1"]');await p.waitForTimeout(1200);
  await p.click('[data-ev="e1"]');await p.waitForTimeout(1500);s=await st(p);
  chk(s.panels===1&&s.riapri,'evento concluso riaperto dall Archivio: c e Riapri evento');
  await p.click('#evriapri');await p.waitForTimeout(500);await p.click('.mdl:not([data-evdetail]) [data-k="1"]');await p.waitForTimeout(1500);s=await st(p);
  chk(s.panels===0&&s.mdl===0&&!/^#eventi\//.test(s.hash)&&!s.evid,'«Riapri evento»: il pannello non si riapre');
  await p.evaluate(()=>setMode('user'));await p.waitForTimeout(1500);s=await st(p);
  chk(s.panels===0,'dopo «Riapri evento», cambio modalità: il pannello non si riapre');
  await p.close();
  // --- cronologia: aperto dalla lista, dopo la chiusura si torna alla voce #eventi precedente (niente due #eventi di fila)
  p=await ctx();await seed(p,{staff:false});
  const dump=()=>p.evaluate(()=>navigation.entries().map(e=>e.index+':'+(new URL(e.url).hash||'-')).join(' ')+' [cur '+navigation.currentEntry.index+']');
  await p.evaluate(()=>go('ludoteca'));await p.waitForTimeout(500);
  await p.evaluate(()=>go('eventi'));await p.waitForTimeout(800);
  await p.click('[data-ev="e1"]');await p.waitForTimeout(1500);
  await p.click('.mdl[data-evdetail] [data-close]');await p.waitForTimeout(1200);
  let d=await dump();console.log('  cronologia dopo Chiudi:',d);
  chk(d.includes("2:#eventi")&&d.endsWith("[cur 2]"),'cronologia: dopo «Chiudi» si è sulla voce #eventi della lista');
  await p.goBack();await p.waitForTimeout(1000);s=await st(p);d=await dump();console.log('  cronologia dopo Indietro:',d);
  chk(s.hash==='#ludoteca'&&s.panels===0,'Indietro dopo la chiusura: torna a Giochi (nessun Indietro «morto»)');
  await p.close();
  chk(!errs.length,'nessun errore JS: '+errs.join(' | '));
  await b.close();console.log(`v41.27.3 riapertura evento: ${ok}/${n}`);process.exit(ok===n?0:1)})().catch(e=>{console.log('ERR',e);process.exit(1)});
