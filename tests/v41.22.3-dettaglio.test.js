// node tests/v41.22.3-dettaglio.test.js — aprire il dettaglio da elenco, profilo e record/gioco
const pw=require('playwright-core');
const {setup,fill}=require('./screenshots-partita.js');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const p=await setup(b,'staff');p.on('pageerror',e=>errs.push(e.message));

  // prepara una partita a squadre già salvata e vai al dettaglio
  await p.evaluate(()=>{
    const plays=[{
      id:'px1',gameId:'g1',date:'2026-11-20',coop:false,scoring:'points',
      teams:[{id:'a',name:'Rossi',score:10,winner:false},{id:'b',name:'Blu',score:18,winner:true}],
      players:[{memberId:'m1',teamId:'a',score:null,winner:false},{memberId:'m2',teamId:'b',score:null,winner:true},{memberId:'m3',teamId:'a',score:null,winner:false}],
      note:'Serata di prova',explainedMemberId:'m1',duration:75
    },{
      id:'px2',gameId:'g1',date:'2026-11-18',coop:false,scoring:'points',
      players:[{memberId:'m1',score:12,winner:true},{memberId:'m2',score:8,winner:false}]
    }];
    const prev=DB.plays;
    DB.plays=async()=>plays;
    window._pid='px1';
  });
  await p.evaluate(async()=>{if(typeof openPlay==='function')openPlay('px1');else{window._pid='px1';await views.partita()}});
  await p.waitForTimeout(500);
  const d=await p.evaluate(()=>{
    const txt=(document.querySelector('.pdd')||document.getElementById('view')||{}).innerText||'';
    return {cur:window._cur,hash:location.hash,txt,hasEmail:/@/.test(txt)||/socio@/.test(txt)};
  });
  chk(d.cur==='partita'&&d.hash==='#partita/px1','hash #partita/px1');
  chk(/Catan/.test(d.txt)&&/20 nov|20\/11|2026/.test(d.txt),'mostra gioco e data');
  chk(/A squadre/.test(d.txt)&&/Con punteggio/.test(d.txt),'mostra la modalità');
  chk(/Rossi/.test(d.txt)&&/Blu/.test(d.txt)&&/18/.test(d.txt),'mostra le squadre e i punti di squadra');
  chk(/Vincenzo/.test(d.txt)&&/Giulia/.test(d.txt)&&/Marco/.test(d.txt),'mostra i nomi dei giocatori');
  chk(/Ha spiegato/.test(d.txt)&&/Serata di prova/.test(d.txt)&&/75 min/.test(d.txt),'spiegatore, nota e durata');
  chk(!d.hasEmail,'nessuna email');

  // partita inesistente
  await p.evaluate(async()=>{window._pid='no-such';await views.partita()});
  await p.waitForTimeout(200);
  chk(await p.evaluate(()=>/non trovata/i.test(document.getElementById('view').innerText)),'partita assente: messaggio chiaro');

  // riga «Ultime partite» della scheda gioco
  await p.evaluate(async()=>{window._gid='g1';await views.gioco()});
  await p.waitForTimeout(500);
  const hasRow=await p.evaluate(()=>!!document.querySelector('.rec.prow[data-pid="px1"]'));
  chk(hasRow,'Ultime partite: riga con data-pid');
  if(hasRow){
    await p.click('.rec.prow[data-pid="px1"]');
    await p.waitForTimeout(500);
    chk(await p.evaluate(()=>window._cur==='partita'&&location.hash==='#partita/px1'),'dal gioco si apre il dettaglio');
  }

  await p.context().close();
  chk(!errs.length,'nessun errore JS '+errs.join('|'));
  console.log(`v41.22.3-dettaglio: ${ok}/${n}`);
  await b.close();
  process.exit(ok===n?0:1);
})();
