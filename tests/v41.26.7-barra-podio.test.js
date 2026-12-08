// node tests/v41.26.7-barra-podio.test.js — v41.26.7: barra in basso con icone un po' più grandi (27 px) e centrate sulla scritta
// (anche con la pillola attiva); podio Classifica XP con le tre schede allineate in basso, anche con nomi lunghi.
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');const fs=require('fs'),path=require('path');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
(async()=>{
  const css=fs.readFileSync(path.join(__dirname,'../styles.css'),'utf8');
  chk(/nav#tabs button>svg\.ico\{[^}]*margin:0/.test(css),'CSS: margini dell\'icona della barra azzerati');
  chk(/\.clp\.p1\{transform:none\}/.test(css),'CSS: podio, niente spostamento verso l\'alto del primo');
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  for(const W of [320,360,412]){
    const ctx=await b.newContext({serviceWorkers:'block',viewport:{width:W,height:800},locale:'it-IT',timezoneId:'Europe/Rome',isMobile:true,hasTouch:true});
    const p=await ctx.newPage();p.on('pageerror',e=>errs.push(e.message));
    await p.route(/supabase|jsdelivr/,r=>r.abort());
    await p.goto('http://localhost:'+P(8799)+'/');await p.waitForTimeout(1000);
    await p.evaluate(()=>{document.body.classList.remove('gate');localStorage.clear();sessionStorage.clear();localStorage.setItem('pergioco-mode','socio');admin=false;
      const ms=[{id:'m1',nome:'Gaetano Maria',cognome:'Fazio',active:true,userId:'u1'},{id:'m2',nome:'Giulia Maria Alberta',cognome:'Corsini',active:true,userId:'u2'},{id:'m3',nome:'Marco',cognome:'Rossi',active:true,userId:'u3'},{id:'m4',nome:'Luca',cognome:'Bianchi',active:true,userId:'u4'}];
      DB.games=async()=>[];DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];EV.list=async()=>[];EV.mine=async()=>[];
      XP.p=Promise.resolve();XP.map={m1:{member_id:'m1',xp:1250,level:5},m2:{member_id:'m2',xp:980,level:4},m3:{member_id:'m3',xp:760,level:4},m4:{member_id:'m4',xp:300,level:2}};XP.me='m4';
    });
    for(const v of ['ludoteca','giocatori']){
      await p.evaluate(v=>go(v),v);await p.waitForTimeout(900);
      const m=await p.evaluate(()=>[...document.querySelectorAll('#tabs button')].map(btn=>{const ic=btn.querySelector('svg.ico, .navplus');const sp=btn.querySelector('span');
        const a=btn.getBoundingClientRect(),i=ic.getBoundingClientRect(),s=sp.getBoundingClientRect();
        return{tab:btn.dataset.v,icon:ic.matches('svg.ico'),w:i.width,dB:(i.left+i.width/2)-(a.left+a.width/2),dL:(i.left+i.width/2)-(s.left+s.width/2),on:btn.classList.contains('on')}}));
      chk(m.length===5,W+' '+v+': 5 tasti nella barra');
      chk(m.some(x=>x.on&&x.tab===v),W+' '+v+': pillola attiva sul tasto scelto');
      for(const x of m){
        chk(Math.abs(x.dB)<=0.5&&Math.abs(x.dL)<=0.5,`${W} ${v} ${x.tab}: icona centrata su tasto e scritta (Δ ${x.dB.toFixed(2)} / ${x.dL.toFixed(2)})`);
        if(x.icon)chk(Math.abs(x.w-27)<=0.5,`${W} ${v} ${x.tab}: icona 27 px (${x.w})`);
      }
    }
    await p.evaluate(()=>go('record'));await p.waitForTimeout(1200);
    const pod=await p.evaluate(()=>[...document.querySelectorAll('.clpod .clp')].map(x=>{const r=x.getBoundingClientRect();return{c:x.className,b:r.bottom,h:r.height,t:x.textContent}}));
    chk(pod.length===3,W+': podio con 3 schede');
    const bs=pod.map(x=>x.b);chk(Math.max(...bs)-Math.min(...bs)<=0.5,W+': fondo delle tre schede allineato ('+bs.map(x=>x.toFixed(1)).join(', ')+')');
    const p1=pod.find(x=>/\bp1\b/.test(x.c)),p3=pod.find(x=>/\bp3\b/.test(x.c));chk(p1&&p3&&p1.h>p3.h+10,W+': il primo è più alto del terzo (medaglia grande)');
    chk(pod.some(x=>/Giulia Maria Alberta/.test(x.t)),W+': nome lungo presente nel podio');
    await ctx.close();
  }
  chk(errs.length===0,'nessun errore JS: '+errs.join(' | '));
  await b.close();
  console.log(`v41.26.7-barra-podio: ${ok}/${n} ok`);process.exit(ok===n?0:1);
})();
