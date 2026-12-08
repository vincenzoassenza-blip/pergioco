// node tests/v41.26.6-prossimi-tavoli.test.js — v41.26.6 Agenda (Tavoli): badge arancioni sui giorni con tavoli aperti, bottoni giorno senza mese,
// calendario fisso a destra, riga «Prossimi giorni: N tavoli · …» sotto la fila dei giorni (entro 7 giorni) che apre il giorno più vicino
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const W=ms=>new Promise(r=>setTimeout(r,ms));
const seed=async(p,o)=>{
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  await p.goto('http://localhost:'+P(8799)+'/');
  await p.waitForTimeout(900);
  await p.evaluate(o=>{
    document.body.classList.remove('gate');localStorage.clear();sessionStorage.clear();
    localStorage.setItem('pergioco-mode','socio');admin=false;
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'Rossi',active:true,userId:'u2'}];
    const gs=[{id:'g1',name:'Catan',min:3,max:4},{id:'g2',name:'Cascadia',min:2,max:4}];
    const D=n=>{const x=new Date(romeEveningDate()+'T12:00');x.setDate(x.getDate()+n);return `${x.getFullYear()}-${String(x.getMonth()+1).padStart(2,'0')}-${String(x.getDate()).padStart(2,'0')}`};
    window.D=D;
    const mk=(id,n,g,st)=>({id,date:D(n),status:st||'open',seats:4,gameId:g||'g1',hostId:'m2',players:[{memberId:'m2'}],time:'21:00'});
    window._TS=(o.t||[]).map(a=>mk(...a));
    DB.games=async()=>gs;DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>window._TS;DB.saveTable=async t=>t;
    EV.list=async()=>[];EV.mine=async()=>[];
    const R=DB.remote||{};R.user=async()=>({id:'u1'});R.isAdmin=async()=>false;R.client={rpc:async()=>({data:null,error:null}),from:()=>{const r={select:()=>r,eq:()=>r,order:()=>Promise.resolve({data:[],error:null}),then:f=>f({data:[],error:null})};return r}};
    DB.remote=R;DB.status='online';window._ser=null;window._eve=null;
  },o);
  await p.waitForTimeout(300);
};
const st=p=>p.evaluate(()=>{const row=document.querySelector('.agdays');const sc=row.querySelector('.agscroll');const cal=document.getElementById('agcal');const ln=document.getElementById('agpross');
 return{chips:[...row.querySelectorAll('[data-d]')].map(b=>({d:b.dataset.d,txt:[...b.childNodes].filter(x=>x.nodeType===3).map(x=>x.nodeValue).join('').trim(),badge:b.querySelector('.agcnt')?b.querySelector('.agcnt').textContent:null,on:b.classList.contains('on'),aria:b.getAttribute('aria-label')})),
  wrapped:!!sc,calInScroll:!!(sc&&cal&&sc.contains(cal)),calRight:cal?Math.round(cal.getBoundingClientRect().right):null,rowRight:Math.round(row.getBoundingClientRect().right),
  line:ln?ln.textContent.replace(/\s+/g,' ').trim():null,lineD:ln?ln.dataset.d:null,lineTop:ln?Math.round(ln.getBoundingClientRect().top):null,rowBottom:Math.round(row.getBoundingClientRect().bottom),
  tfTop:(()=>{const t=document.getElementById('agtf');return t?Math.round(t.getBoundingClientRect().top):null})(),
  head:(()=>{const h=document.querySelector('#tl .agsec:not([hidden]) .agday');return h?h.textContent.trim():null})(),hash:location.hash}});
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async()=>{const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:390,height:844},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();p.on('pageerror',e=>errs.push(e.message));p.on('dialog',d=>d.dismiss());return p};
  let p,s;
  // 1) oggi vuoto, tavoli futuri: 2 tra 3 giorni, 1 tra 4, 2 tra 6, 1 tra 9 (oltre 7)
  p=await ctx();await seed(p,{t:[['f1',3],['f2',3,'g2'],['f3',4],['f4',6],['f5',6,'g2'],['f6',9]]});
  await p.evaluate(()=>go('serata'));await W(1500);s=await st(p);
  const fut=s.chips.filter(c=>c.txt!=='Oggi');
  chk(s.wrapped&&!s.calInScroll,'giorni in un contenitore scorrevole, calendario fuori');
  chk(fut.length===4&&fut.every(c=>/^(dom|lun|mar|mer|gio|ven|sab) \d{1,2}$/.test(c.txt)),'bottoni giorno senza mese ('+fut.map(c=>c.txt).join(' | ')+')');
  chk(JSON.stringify(fut.map(c=>c.badge))===JSON.stringify(['2','1','2','1']),'badge con il numero di tavoli aperti per giorno ('+fut.map(c=>c.badge)+')');
  chk(s.chips[0].badge===null,'Oggi senza tavoli: nessun badge');
  chk(s.calRight<=s.rowRight+1&&s.calRight>340,'calendario visibile a destra ('+s.calRight+')');
  chk(/^Prossimi giorni: 5 tavoli · /.test(s.line||''),'riga «Prossimi giorni: 5 tavoli · …» (solo entro 7 giorni) ('+s.line+')');
  chk((s.line.match(/,/g)||[]).length===2,'tre giorni elencati nella riga ('+s.line+')');
  chk(s.lineTop>=s.rowBottom-1&&(s.tfTop==null||s.lineTop<s.tfTop),'riga subito sotto la fila dei giorni');
  const d3=await p.evaluate(()=>window.D(3));
  chk(s.lineD===d3,'la riga punta al giorno più vicino con tavoli');
  await p.click('#agpross');await W(600);s=await st(p);
  chk(s.chips.find(c=>c.on).d===d3&&/#serata\//.test(s.hash),'tocco sulla riga: si apre quel giorno ('+s.hash+')');
  chk(/^(Domenica|Lunedì|Martedì|Mercoledì|Giovedì|Venerdì|Sabato) \d{1,2} (gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre)/.test(s.head||''),'titolo del giorno con la data intera ('+s.head+')');

  // 2) oggi con tavoli: badge anche su Oggi
  p=await ctx();await seed(p,{t:[['o1',0],['o2',0,'g2'],['f1',3]]});
  await p.evaluate(()=>go('serata'));await W(1500);s=await st(p);
  chk(s.chips[0].txt==='Oggi'&&s.chips[0].badge==='2','Oggi con 2 tavoli: badge 2 ('+s.chips[0].badge+')');
  chk(/Oggi, 2 tavoli aperti/.test(s.chips[0].aria||''),'etichetta accessibile del badge ('+s.chips[0].aria+')');
  chk(/^Prossimi giorni: 1 tavolo · /.test(s.line||''),'singolare «1 tavolo» ('+s.line+')');

  // 3) nessun tavolo futuro: nessuna riga
  p=await ctx();await seed(p,{t:[['o1',0]]});
  await p.evaluate(()=>go('serata'));await W(1500);s=await st(p);
  chk(s.line===null,'nessun tavolo nei prossimi giorni: nessuna riga');

  // 4) solo tavoli oltre 7 giorni: nessuna riga, ma il giorno compare con badge
  p=await ctx();await seed(p,{t:[['f6',9]]});
  await p.evaluate(()=>go('serata'));await W(1500);s=await st(p);
  chk(s.line===null&&s.chips.some(c=>c.badge==='1'),'tavolo tra 9 giorni: nessuna riga, badge sul giorno');

  // 5) tavoli chiusi non contano
  p=await ctx();await seed(p,{t:[['c1',3,null,'closed']]});
  await p.evaluate(()=>go('serata'));await W(1500);s=await st(p);
  chk(s.line===null&&!s.chips.some(c=>c.badge),'tavolo chiuso: nessun badge, nessuna riga');

  // 6) Stasera (vista Tavoli) mostra la stessa riga; Eventi no
  p=await ctx();await seed(p,{t:[['f1',3]]});
  await p.evaluate(()=>go('stasera'));await W(1800);s=await st(p);
  chk(/^Prossimi giorni: 1 tavolo/.test(s.line||''),'Stasera: riga presente');
  await p.evaluate(()=>go('eventi'));await W(1500);
  chk(await p.evaluate(()=>!document.getElementById('agpross')),'Eventi: nessuna riga «Prossimi giorni»');

  chk(!errs.length,'nessun errore JS: '+errs.slice(0,2));
  await b.close();
  console.log(`v41.26.6 prossimi tavoli: ${ok}/${n}`);process.exit(ok===n?0:1);
})();
