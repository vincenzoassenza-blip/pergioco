// node tests/v41.27.3-podio.test.js — v41.27.3: podio Classifica XP a gradini: 1° più alto del 2°, 2° più alto del 3°,
// con i fondi allineati, anche con nomi lunghi e su schermi stretti (320–412 px).
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  for(const W of [320,360,390,412]){
    const ctx=await b.newContext({serviceWorkers:'block',viewport:{width:W,height:800},locale:'it-IT',timezoneId:'Europe/Rome',isMobile:true,hasTouch:true});
    const p=await ctx.newPage();p.on('pageerror',e=>errs.push(e.message));
    await p.route(/supabase|jsdelivr/,r=>r.abort());
    await p.goto('http://localhost:'+P(8799)+'/');await p.waitForTimeout(1000);
    await p.evaluate(()=>{document.body.classList.remove('gate');localStorage.clear();sessionStorage.clear();localStorage.setItem('pergioco-mode','socio');admin=false;
      const ms=[{id:'m1',nome:'Gaetano Maria',cognome:'Fazio',active:true,userId:'u1'},{id:'m2',nome:'Giulia Maria Alberta',cognome:'Corsini',active:true,userId:'u2'},{id:'m3',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u3'},{id:'m4',nome:'Luca',cognome:'Bianchi',active:true,userId:'u4'},{id:'m5',nome:'Marco',cognome:'Rossi',active:true,userId:'u5'}];
      DB.games=async()=>[];DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];EV.list=async()=>[];EV.mine=async()=>[];
      XP.p=Promise.resolve();XP.map={m1:{member_id:'m1',xp:720,level:4},m2:{member_id:'m2',xp:695,level:4},m3:{member_id:'m3',xp:665,level:4},m4:{member_id:'m4',xp:600,level:3},m5:{member_id:'m5',xp:500,level:3}};XP.me='m5';
    });
    await p.evaluate(()=>go('record'));await p.waitForTimeout(1500);
    const pod=await p.evaluate(()=>[...document.querySelectorAll('.clpod .clp')].map(x=>{const r=x.getBoundingClientRect();const md=x.querySelector('.md').getBoundingClientRect();
      return{c:x.className,t:+r.top.toFixed(1),b:+r.bottom.toFixed(1),h:+r.height.toFixed(1),md:+(md.top-r.top).toFixed(1),txt:x.textContent}}));
    const g=k=>pod.find(x=>new RegExp('\\b'+k+'\\b').test(x.c));
    const p1=g('p1'),p2=g('p2'),p3=g('p3');
    chk(pod.length===3&&p1&&p2&&p3,W+': podio con 3 schede');
    if(p1&&p2&&p3){
      const bs=[p1.b,p2.b,p3.b];chk(Math.max(...bs)-Math.min(...bs)<=0.5,W+': fondi allineati ('+bs.join(', ')+')');
      chk(p1.h>=p2.h+14,W+`: 1° più alto del 2° (${p1.h} vs ${p2.h})`);
      chk(p2.h>=p3.h+12,W+`: 2° più alto del 3° (${p2.h} vs ${p3.h})`);
      chk(p1.t<p2.t&&p2.t<p3.t,W+`: cime a scaletta (${p1.t} < ${p2.t} < ${p3.t})`);
      chk(p1.md<=14&&p2.md<=14&&p3.md<=14,W+`: contenuti in alto in ogni scheda (${p1.md}, ${p2.md}, ${p3.md})`);
    }
    chk(pod.some(x=>/Giulia Maria Alberta/.test(x.txt)),W+': nome lungo presente');
    await ctx.close();
  }
  chk(errs.length===0,'nessun errore JS: '+errs.join(' | '));
  await b.close();
  console.log(`v41.27.3-podio: ${ok}/${n} ok`);process.exit(ok===n?0:1);
})();
