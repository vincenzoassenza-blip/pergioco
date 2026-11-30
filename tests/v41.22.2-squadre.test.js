// node tests/v41.22.2-squadre.test.js — registrazione partita a squadre
const pw=require('playwright-core');
const {setup,fill}=require('./screenshots-partita.js');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const p=await setup(b,'staff');p.on('pageerror',e=>errs.push(e.message));

  chk(await p.evaluate(()=>!!document.getElementById('teambox')&&!!document.getElementById('tmmode')&&!document.getElementById('teambox').hidden),'scelta Individuale/A squadre visibile in competitiva');
  chk(await p.evaluate(()=>document.getElementById('tmlist')&&document.getElementById('tmlist').hidden),'default individuale: elenco squadre nascosto');

  await fill(p);
  await p.click('#tmmode [data-tm="1"]');
  await p.waitForTimeout(250);

  chk(await p.evaluate(()=>document.querySelector('#pth2')&&document.querySelector('#pth2').innerText.replace(/\s+/g,' ').trim()==='2 Giocatori e squadre'),'titolo: Giocatori e squadre');
  const st=await p.evaluate(()=>{
    const rows=[...document.querySelectorAll('#pl .prow')].map(r=>({
      hidden:!(r.querySelector('.ps'))||r.querySelector('.ps').hidden,
      teams:[...r.querySelectorAll('.tmassign [data-tid]')].map(b=>b.dataset.tid),
      on:(r.querySelector('.tmassign [data-tid].on')||{}).dataset.tid||''
    }));
    const nTeams=document.querySelectorAll('#tmlist .tmrow').length;
    const tbox=!!document.querySelector('#pth2~.ptsec #teambox');
    const names=[...document.querySelectorAll('#tmlist .tmnm')].map(i=>i.value);
    return {rows,nTeams,tbox,names};
  });
  chk(st.tbox,'scelta squadre nel passo 2');
  chk(st.nTeams===2&&st.names.includes('Squadra A')&&st.names.includes('Squadra B'),'due squadre di default A e B '+JSON.stringify(st.names));
  chk(st.rows.length===4&&st.rows.every(r=>r.hidden),'punti individuali nascosti');
  chk(st.rows.every(r=>r.teams.join(',')==='a,b')&&st.rows.every(r=>r.on)&&new Set(st.rows.map(r=>r.on)).size===2,'ogni giocatore assegnato, entrambe le squadre usate');

  // senza punteggi di squadra si può salvare? Yes, all null scores, setWinners: no winners? s.length=0, no winners. That's ok for points mode (like individual empty scores).
  // Fill team scores: A=10, B=20
  await p.evaluate(()=>{
    const ins=[...document.querySelectorAll('#tmlist .tmsc')];
    [10,20].forEach((v,i)=>{if(ins[i]){ins[i].value=String(v);ins[i].dispatchEvent(new Event('input',{bubbles:true}))}});
  });
  await p.evaluate(()=>{window._add=[];DB.addPlay=async x=>{if(typeof setWinners==='function')setWinners(x);_add.push(x);return{...x,id:'n1'}}});
  await p.click('#save');await p.waitForTimeout(800);
  // playWarn Catan min 3 with 4 players should be ok
  const saved=await p.evaluate(()=>window._add&&_add[0]);
  chk(!!saved&&Array.isArray(saved.teams)&&saved.teams.length===2&&!saved.coop,'salva plays.teams');
  chk(!!saved&&saved.teams[1].winner&&!saved.teams[0].winner&&+saved.teams[1].score===20,'vince la squadra con più punti '+JSON.stringify(saved&&saved.teams));
  chk(!!saved&&saved.players.every(x=>x.score==null)&&saved.players.every(x=>x.teamId)&&saved.players.filter(x=>x.winner).length>=1&&saved.players.filter(x=>x.winner).every(x=>x.teamId===saved.teams.find(t=>t.winner).id),
    'membri della squadra vincente ereditano, punti giocatore vuoti');

  // nuova: winloss a squadre, senza squadra vincitrice non salva
  await p.context().close();
  const p2=await setup(b,'staff');p2.on('pageerror',e=>errs.push(e.message));
  await fill(p2);
  await p2.click('#tmmode [data-tm="1"]');
  await p2.waitForTimeout(200);
  await p2.click('#scmode [data-sc="winloss"]');
  await p2.waitForTimeout(250);
  chk(await p2.evaluate(()=>document.querySelectorAll('#tmlist .tmres').length===2&&[...document.querySelectorAll('#pl .ptres')].length===0),'esito sulla squadra, non sul giocatore');
  await p2.evaluate(()=>{window._add=[];DB.addPlay=async x=>{_add.push(x);return{...x,id:'n2'}};
    document.querySelectorAll('#tmlist .tmres [data-w="0"]').forEach(b=>b.click());
  });
  await p2.waitForTimeout(200);
  await p2.click('#save');await p2.waitForTimeout(400);
  chk(await p2.evaluate(()=>_add.length===0&&[...document.querySelectorAll('.toast')].some(x=>/E-PARTITA-V5/.test(x.textContent))),
    'senza squadra vincitrice: non salva '+await p2.evaluate(()=>[...document.querySelectorAll('.toast')].map(x=>x.textContent).join('|')||'no-toast'));

  await p2.evaluate(()=>document.querySelectorAll('.mdl button, .toast button').forEach(b=>b.click()));
  await p2.evaluate(()=>{
    const b=document.querySelector('#tmlist .tmres [data-w="1"]');if(b)b.click();
  });
  await p2.waitForTimeout(200);
  await p2.evaluate(()=>{window._add=[];DB.addPlay=async x=>{if(typeof setWinners==='function')setWinners(x);_add.push(x);return{...x,id:'n3'}}});
  await p2.click('#save');await p2.waitForTimeout(800);
  const saved2=await p2.evaluate(()=>window._add&&_add[0]);
  chk(!!saved2&&saved2.scoring==='winloss'&&saved2.teams&&saved2.teams.some(t=>t.winner)&&saved2.teams.every(t=>t.score==null),
    'salva winloss a squadre, punti squadra vuoti '+JSON.stringify(saved2&&saved2.teams));

  // cooperativa: la scelta squadre scompare
  await p2.context().close();
  const p3=await setup(b,'staff');p3.on('pageerror',e=>errs.push(e.message));
  await p3.evaluate(()=>{const sel=document.getElementById('g');sel.value='g4';sel.dispatchEvent(new Event('change'))});
  await p3.waitForTimeout(300);
  chk(await p3.evaluate(()=>{
    const box=document.getElementById('teambox');
    const sc=document.getElementById('scbox');
    const coop=document.getElementById('coop');
    return box&&box.hidden&&sc&&sc.hidden&&coop&&!coop.hidden;
  }),'cooperativa: nasconde squadre e punteggio, resta l\'esito di gruppo');

  await p3.context().close();
  chk(!errs.length,'nessun errore JS '+errs.join('|'));
  console.log(`v41.22.2-squadre: ${ok}/${n}`);
  await b.close();
  process.exit(ok===n?0:1);
})();
