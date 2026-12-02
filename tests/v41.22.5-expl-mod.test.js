// node tests/v41.22.5-expl-mod.test.js — i moderatori indicano chi ha spiegato, in registrazione
const P=n=>n+(+process.env.PGT_BASE||0); // porta spostata dal lanciatore per girare in parallelo (PGT_BASE=0 = porte originali)
const pw=require('playwright-core');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const seed=async(p,role)=>{
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  await p.goto('http://localhost:'+P(8799)+'/');
  await p.waitForTimeout(1000);
  await p.evaluate(role=>{
    document.body.classList.remove('gate');localStorage.clear();
    const staffish=role==='staff'||role==='mod';
    admin=staffish;localStorage.setItem('pergioco-mode',staffish?'admin':'socio');
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'Rossi',active:true},{id:'m3',nome:'Marco',cognome:'Bianchi',active:true}];
    const gs=[{id:'g1',name:'Catan',min:3,max:4},{id:'g2',name:'Azul',min:2,max:4}];
    const td=(typeof romeEveningDate==='function'?romeEveningDate():'2026-12-01');
    window._TS=[
      {id:'t1',date:td,hostId:'m1',seats:4,gameId:'g1',typeId:'board',players:[{memberId:'m1'},{memberId:'m2'},{memberId:'m3'}],status:'open'},
      {id:'tw1',date:td,hostId:'m1',seats:2,typeId:'war',versione:'Warhammer 40.000 10ª edizione',players:[{memberId:'m1'}],status:'open'},
      {id:'tg1',date:td,hostId:'m1',seats:5,typeId:'gdr',gameName:'Last Sabbath',masterMemberId:'m1',players:[{memberId:'m1'}],status:'open'}
    ];
    window._PLAYS=[{id:'px1',gameId:'g1',date:td,coop:false,scoring:'points',players:[{memberId:'m1',score:10,winner:true},{memberId:'m2',score:8,winner:false}]}];
    window._add=[];
    DB.games=async()=>gs;DB.members=async()=>ms;DB.plays=async()=>window._PLAYS;
    DB.allTables=async()=>window._TS;
    DB.saveTable=async t=>t;
    DB.addPlay=async p=>{p.id='n1';if(typeof setWinners==='function')setWinners(p);window._add.push(p);window._PLAYS.push(p);return p};
    const R=DB.remote||{};
    R.user=async()=>({id:'u1',email:'mod@example.com'});
    R.isAdmin=async()=>staffish;
    R.modCached=role==='mod';
    R.adminCached=role==='staff';
    DB.remote=R;
    const types=[{id:'board',nome:'Gioco da tavolo',kind:'board',attivo:true,sort:10,capacity_default:5},{id:'gdr',nome:'GDR',kind:'gdr',attivo:true,sort:20,capacity_default:2},{id:'war',nome:'Warhammer',kind:'war',attivo:true,sort:30,capacity_default:2}];
    if(window.TT){TT.loaded=true;TT.types=types;TT.cfg={};TT.byId=id=>types.find(x=>x.id===id)||types[0]}
    if(typeof drawModeBtn==='function')drawModeBtn();
  },role);
};
const open=async(p,id)=>{
  await p.evaluate(async id=>{
    const t=window._TS.find(x=>x.id===id)||{};
    await views.nuova({fromTable:id,gameId:t.gameId,date:t.date,players:t.players||[]});
  },id);
  await p.waitForTimeout(500);
};
const pick=async(p,q)=>{
  await p.fill('#explq',q);
  await p.waitForTimeout(200);
  await p.evaluate(()=>{const b=document.querySelector('#expllist [data-id]');if(b)b.click()});
  await p.waitForTimeout(200);
};

(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async()=>{
    const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:430,height:1100},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();
    p.on('pageerror',e=>errs.push(e.message));
    return p;
  };

  // mod: registrazione normale e dal tavolo
  let p=await ctx();
  await seed(p,'mod');
  await p.evaluate(async()=>{await views.nuova()});await p.waitForTimeout(500);
  chk(await p.evaluate(()=>!!document.getElementById('explbox')&&!!document.getElementById('explq')&&/moderatori/.test(document.getElementById('explbox').innerText)),'mod: campo visibile in Registra una partita');
  await p.context().close();

  p=await ctx();
  await seed(p,'mod');await open(p,'t1');
  chk(await p.evaluate(()=>!!document.getElementById('explq')&&!!document.getElementById('explbox')),'mod: campo visibile in Chiudi e registra (gioco da tavolo)');
  await pick(p,'Giulia');
  await p.click('#save');await p.waitForTimeout(400);
  await p.evaluate(()=>{const b=[...document.querySelectorAll('button')].find(x=>/Salva lo stesso/.test(x.textContent));if(b)b.click()});
  await p.waitForTimeout(700);
  chk(await p.evaluate(()=>window._add[0]&&window._add[0].explainedMemberId==='m2'),'mod: salva lo spiegatore dal tavolo');
  await p.context().close();

  p=await ctx();
  await seed(p,'mod');await open(p,'tw1');
  chk(await p.evaluate(()=>!!document.getElementById('explq')),'mod: campo visibile su Warhammer');
  await pick(p,'Vincenzo');
  await p.click('#save');await p.waitForTimeout(700);
  chk(await p.evaluate(()=>window._add[0]&&window._add[0].explainedMemberId==='m1'),'mod: salva lo spiegatore su Warhammer');
  await p.context().close();

  p=await ctx();
  await seed(p,'mod');await open(p,'tg1');
  chk(await p.evaluate(()=>!!document.getElementById('explq')),'mod: campo visibile su sessione GDR');
  await pick(p,'Marco');
  await p.click('#save');await p.waitForTimeout(700);
  chk(await p.evaluate(()=>window._add[0]&&window._add[0].explainedMemberId==='m3'&&window._add[0].playKind==='gdr'),'mod: salva lo spiegatore su GDR');
  await p.context().close();

  // socio: niente campo
  p=await ctx();
  await seed(p,'socio');await open(p,'t1');
  chk(await p.evaluate(()=>!document.getElementById('explq')&&!document.getElementById('explbox')),'socio: niente campo spiegatore');
  await p.context().close();

  // dettaglio: Modifica solo admin, non mod
  p=await ctx();
  await seed(p,'mod');
  await p.evaluate(async()=>{window._pid='px1';await views.partita()});await p.waitForTimeout(500);
  chk(await p.evaluate(()=>![...document.querySelectorAll('button')].some(b=>/^Modifica$/.test(b.textContent.trim()))),'mod: niente pulsante Modifica sul dettaglio');
  await p.context().close();

  p=await ctx();
  await seed(p,'staff');
  await p.evaluate(async()=>{window._pid='px1';await views.partita()});await p.waitForTimeout(500);
  chk(await p.evaluate(()=>[...document.querySelectorAll('button')].some(b=>/^Modifica$/.test(b.textContent.trim()))),'admin: pulsante Modifica presente');
  await p.context().close();

  chk(!errs.length,'nessun errore JS '+errs.join('|'));
  console.log(`v41.22.5-expl-mod: ${ok}/${n}`);
  await b.close();
  process.exit(ok===n?0:1);
})();
