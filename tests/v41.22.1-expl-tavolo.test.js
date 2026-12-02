// node tests/v41.22.1-expl-tavolo.test.js — campo spiegatore quando si registra dal tavolo
const P=n=>n+(+process.env.PGT_BASE||0); // porta spostata dal lanciatore per girare in parallelo (PGT_BASE=0 = porte originali)
const pw=require('playwright-core');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const seed=async(p,role)=>{
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  await p.goto('http://localhost:'+P(8799)+'/');
  await p.waitForTimeout(1000);
  await p.evaluate(role=>{
    document.body.classList.remove('gate');localStorage.clear();
    admin=role==='staff';localStorage.setItem('pergioco-mode',role==='staff'?'admin':'socio');
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'Rossi',active:true},{id:'m3',nome:'Marco',cognome:'Bianchi',active:true}];
    const gs=[{id:'g1',name:'Catan',min:3,max:4},{id:'g2',name:'Azul',min:2,max:4}];
    const td=(typeof romeEveningDate==='function'?romeEveningDate():'2026-11-30');
    window._TS=[
      {id:'t1',date:td,hostId:'m1',seats:4,gameId:'g1',typeId:'board',players:[{memberId:'m1'},{memberId:'m2'},{memberId:'m3'}],status:'open'},
      {id:'tw1',date:td,hostId:'m1',seats:2,typeId:'war',versione:'Warhammer 40.000 10ª edizione',players:[{memberId:'m1'}],status:'open'},
      {id:'tg1',date:td,hostId:'m1',seats:5,typeId:'gdr',gameName:'Last Sabbath',masterMemberId:'m1',players:[{memberId:'m1'}],status:'open'}
    ];
    window._PLAYS=[];window._SAVED=[];
    DB.games=async()=>gs;DB.members=async()=>ms;DB.plays=async()=>window._PLAYS;
    DB.allTables=async()=>window._TS;
    DB.saveTable=async t=>{window._SAVED.push(t);return t};
    DB.addPlay=async p=>{p.id='n1';if(typeof setWinners==='function')setWinners(p);window._PLAYS.push(p);return p};
    if(DB.remote)DB.remote.user=async()=>({id:'u1'});else DB.remote={user:async()=>({id:'u1'}),isAdmin:async()=>role==='staff'};
    const types=[{id:'board',nome:'Gioco da tavolo',kind:'board',attivo:true,sort:10,capacity_default:5},{id:'gdr',nome:'GDR',kind:'gdr',attivo:true,sort:20,capacity_default:2},{id:'war',nome:'Warhammer',kind:'war',attivo:true,sort:30,capacity_default:2}];
    if(window.TT){TT.loaded=true;TT.types=types;TT.cfg={};TT.byId=id=>types.find(x=>x.id===id)||types[0]}
    if(typeof drawModeBtn==='function')drawModeBtn();
  },role);
};

(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const open=async(p,id)=>{
    await p.evaluate(async id=>{
      if(window.TT&&!TT.loaded){TT.loaded=true}
      await views.nuova({fromTable:id,gameId:(window._TS.find(t=>t.id===id)||{}).gameId,date:(window._TS.find(t=>t.id===id)||{}).date,players:(window._TS.find(t=>t.id===id)||{}).players||[]});
    },id);
    await p.waitForTimeout(500);
  };
  const pick=async(p,q)=>{
    await p.fill('#explq',q);
    await p.waitForTimeout(200);
    await p.evaluate(()=>{const b=document.querySelector('#expllist [data-id]');if(b)b.click()});
    await p.waitForTimeout(200);
  };

  // staff: tavolo gioco da tavolo
  let p=await (await b.newContext({serviceWorkers:'block',viewport:{width:430,height:1100},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();
  p.on('pageerror',e=>errs.push(e.message));
  await seed(p,'staff');await open(p,'t1');
  chk(await p.evaluate(()=>!!document.getElementById('explq')&&!!document.getElementById('explbox')&&!document.getElementById('explbox').hidden),'tavolo gioco da tavolo: campo visibile allo staff');
  chk(await p.evaluate(()=>!!document.querySelector('#pth2~.ptsec #explbox')||!!document.querySelector('.ptsec #explbox')),'campo nel passo giocatori, non nascosto');
  await pick(p,'Giulia');
  await p.evaluate(()=>{window._add=[];const orig=DB.addPlay;DB.addPlay=async x=>{_add.push(x);return orig(x)}});
  await p.click('#save');await p.waitForTimeout(400);
  await p.evaluate(()=>{const b=[...document.querySelectorAll('button')].find(x=>/Salva lo stesso/.test(x.textContent));if(b)b.click()});
  await p.waitForTimeout(700);
  chk(await p.evaluate(()=>_add[0]&&_add[0].explainedMemberId==='m2'&&_add[0].fromTable===undefined),'salva spiegatore (Giulia) dal tavolo '+await p.evaluate(()=>JSON.stringify(_add[0]&&{e:_add[0].explainedMemberId,g:_add[0].gameId})));
  await p.context().close();

  // staff: Warhammer (registraAltro)
  p=await (await b.newContext({serviceWorkers:'block',viewport:{width:430,height:1100},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();
  p.on('pageerror',e=>errs.push(e.message));
  await seed(p,'staff');await open(p,'tw1');
  chk(await p.evaluate(()=>!!document.querySelector('.ttreg')&&!!document.getElementById('explq')),'tavolo Warhammer: stesso campo spiegatore');
  await pick(p,'Vincenzo');
  await p.evaluate(()=>{window._add=[];const orig=DB.addPlay;DB.addPlay=async x=>{_add.push(x);return orig(x)}});
  await p.click('#save');await p.waitForTimeout(700);
  chk(await p.evaluate(()=>_add[0]&&_add[0].explainedMemberId==='m1'),'Warhammer: salva lo spiegatore');
  await p.context().close();

  // staff: GDR
  p=await (await b.newContext({serviceWorkers:'block',viewport:{width:430,height:1400},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();
  p.on('pageerror',e=>errs.push(e.message));
  await seed(p,'staff');await open(p,'tg1');
  chk(await p.evaluate(()=>/GDR/.test((document.querySelector('h2')||{}).textContent||'')&&!!document.getElementById('explq')),'sessione GDR: campo spiegatore presente');
  await pick(p,'Marco');
  await p.evaluate(()=>{window._add=[];const orig=DB.addPlay;DB.addPlay=async x=>{_add.push(x);return orig(x)}});
  await p.click('#save');await p.waitForTimeout(700);
  chk(await p.evaluate(()=>_add[0]&&_add[0].explainedMemberId==='m3'&&_add[0].playKind==='gdr'),'GDR: salva lo spiegatore');
  await p.context().close();

  // socio: il campo non c'è (solo staff)
  p=await (await b.newContext({serviceWorkers:'block',viewport:{width:430,height:1100},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();
  p.on('pageerror',e=>errs.push(e.message));
  await seed(p,'socio');await open(p,'t1');
  chk(await p.evaluate(()=>!document.getElementById('explq')&&!document.getElementById('explbox')),'socio: niente campo spiegatore');
  await p.context().close();

  chk(!errs.length,'nessun errore JS '+errs.join('|'));
  console.log(`v41.22.1-expl-tavolo: ${ok}/${n}`);
  await b.close();
  process.exit(ok===n?0:1);
})();
