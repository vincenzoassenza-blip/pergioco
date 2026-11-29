// node tests/v41.22-esito.test.js — registrazione partita solo vittoria/sconfitta
const pw=require('playwright-core');
const {setup,fill}=require('./screenshots-partita.js');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const p=await setup(b,'staff');p.on('pageerror',e=>errs.push(e.message));

  chk(await p.evaluate(()=>!!document.getElementById('scbox')&&!!document.getElementById('scmode')&&!document.getElementById('scbox').hidden),'scelta esito visibile in competitiva');
  chk(await p.evaluate(()=>[...document.querySelectorAll('#pth2,.pth')].map(x=>x.innerText.replace(/\s+/g,' ').trim()).join('|').includes('2 Giocatori e punti')),'default: Giocatori e punti');

  await fill(p);
  await p.click('#scmode [data-sc="winloss"]');
  await p.waitForTimeout(250);

  chk(await p.evaluate(()=>document.querySelector('#pth2').innerText.replace(/\s+/g,' ').trim()==='2 Giocatori e esito'),'titolo: Giocatori e esito');
  const st=await p.evaluate(()=>{
    const rows=[...document.querySelectorAll('#pl .prow')].map(r=>({
      hidden:!(r.querySelector('.ps'))||r.querySelector('.ps').hidden,
      win:!!r.querySelector('.ptres [data-w="1"].on'),
      trophy: (r.querySelector('.pttr')||{}).textContent||''
    }));
    const w=document.getElementById('ptw');
    return {rows, warn:!w||w.hidden, scbox:!!document.querySelector('#pth2~.ptsec #scbox')};
  });
  chk(st.scbox,'scelta esito nel passo 2');
  chk(st.rows.length===4&&st.rows.every(r=>r.hidden),'campi punti nascosti');
  chk(st.rows.filter(r=>r.win).length===1&&st.rows[1].win&&st.rows[1].trophy==='🏆','vincitore dal punteggio più alto, con coppa');
  chk(st.warn,'niente avviso punti mancanti');

  // senza vincitori non salva
  await p.evaluate(()=>{window._add=[];DB.addPlay=async x=>{_add.push(x);return{...x,id:'n1'}};
    document.querySelectorAll('#pl .ptres [data-w="0"]').forEach(b=>b.click());
  });
  await p.waitForTimeout(200);
  await p.click('#save');await p.waitForTimeout(400);
  chk(await p.evaluate(()=>_add.length===0&&[...document.querySelectorAll('.toast')].some(x=>/E-PARTITA-V5/.test(x.textContent))),
    'senza vincitori: non salva '+await p.evaluate(()=>[...document.querySelectorAll('.toast')].map(x=>x.textContent).join('|')||'no-toast'));

  // chiudi eventuale toast/modale e indica un vincitore
  await p.evaluate(()=>document.querySelectorAll('.mdl button, .toast button').forEach(b=>b.click()));
  await p.evaluate(()=>{
    const r=document.querySelectorAll('#pl .prow')[0];
    const b=r.querySelector('.ptres [data-w="1"]');if(b)b.click();
  });
  await p.waitForTimeout(200);
  await p.click('#save');await p.waitForTimeout(800);
  const saved=await p.evaluate(()=>window._add&&_add[0]);
  chk(!!saved&&saved.scoring==='winloss'&&saved.coop===false,'salva scoring=winloss');
  chk(!!saved&&saved.players.every(x=>x.score==null)&&saved.players.some(x=>x.winner)&&saved.players.filter(x=>x.winner).length>=1,
    'punti vuoti e almeno un vincitore '+JSON.stringify(saved&&saved.players));

  // cooperativa: la scelta scompare, resta l'esito di gruppo
  await p.context().close();
  const p2=await setup(b,'staff');p2.on('pageerror',e=>errs.push(e.message));
  await p2.evaluate(()=>{const sel=document.getElementById('g');sel.value='g4';sel.dispatchEvent(new Event('change'))});
  await p2.waitForTimeout(300);
  chk(await p2.evaluate(()=>{
    const box=document.getElementById('scbox');
    const coop=document.getElementById('coop');
    return box&&box.hidden&&coop&&!coop.hidden&&!!document.getElementById('res');
  }),'cooperativa: nasconde la scelta punteggio, resta Vittoria/Sconfitta di gruppo');

  await p2.context().close();
  chk(!errs.length,'nessun errore JS '+errs.join('|'));
  console.log(`v41.22-esito: ${ok}/${n}`);
  await b.close();
  process.exit(ok===n?0:1);
})();
