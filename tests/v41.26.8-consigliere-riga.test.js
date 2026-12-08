// node tests/v41.26.8-consigliere-riga.test.js — v41.26.8 Giochi: riga «✨ Non sai cosa scegliere? · Consigliami ›» sotto Tutto / Giochi da tavolo / GDR,
// niente card dopo il 4° gioco, una sola riga, nascosta con la collezione vuota, apre il consigliere, nessuna sovrapposizione a 320/360/412 px.
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');const fs=require('fs'),path=require('path');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
(async()=>{
  const css=fs.readFileSync(path.join(__dirname,'../styles.css'),'utf8'),ux=fs.readFileSync(path.join(__dirname,'../ux40.js'),'utf8');
  chk(!/its\[3\]\|\|its\[its\.length-1\]\)\.after\(k\)/.test(ux),'codice: niente più card dopo il 4° gioco');
  chk(/.uxconsB \.ucbt{[^}]*text-overflow:ellipsis/.test(css),'css: testo con puntini se non ci sta');
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  for(const W of [320,360,412]){
    const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:W,height:800},locale:'it-IT',isMobile:true,hasTouch:true})).newPage();
    p.on('pageerror',e=>errs.push(e.message));
    await p.route(/supabase|jsdelivr/,r=>r.abort());
    await p.goto('http://localhost:'+P(8799)+'/');await p.waitForTimeout(1000);
    const seed=async nG=>p.evaluate(nG=>{document.body.classList.remove('gate');localStorage.clear();sessionStorage.clear();localStorage.setItem('pergioco-mode','socio');admin=false;
      DB.games=async()=>[...Array(nG)].map((_,i)=>({id:'g'+i,name:'Gioco '+(i+1),min:2,max:4}));DB.members=async()=>[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'}];DB.plays=async()=>[];DB.allTables=async()=>[];EV.list=async()=>[];EV.mine=async()=>[];
      go('ludoteca')},nG);
    await seed(12);await p.waitForTimeout(1800);
    const st=()=>p.evaluate(()=>{const rows=[...document.querySelectorAll('#uxcons')];const k=rows[0];const r=k&&k.getBoundingClientRect();
      const t=k&&k.querySelector('.ucbt'),g=k&&k.querySelector('.ucbgo'),ic=k&&k.querySelector('.ucbi');
      const tb=t&&t.getBoundingClientRect(),gb=g&&g.getBoundingClientRect(),ib=ic&&ic.getBoundingClientRect();
      return{n:rows.length,inList:!!document.querySelector('#gl #uxcons'),afterSeg:!!(k&&k.previousElementSibling&&k.previousElementSibling.id==='gmac'),inCard:!!(k&&k.closest('.gflt')),
        hidden:k?k.hidden:null,vis:!!(k&&k.offsetParent),h:r?+r.height.toFixed(1):0,top:r?+r.top.toFixed(1):0,
        role:k&&k.getAttribute('role'),tab:k&&k.tabIndex,aria:k&&k.getAttribute('aria-label'),txt:k?k.textContent.replace(/\s+/g,' ').trim():'',
        gapTxtGo:tb&&gb?+(gb.left-tb.right).toFixed(1):null,gapIcTxt:ib&&tb?+(tb.left-ib.right).toFixed(1):null,
        txtClipped:t?t.scrollWidth>t.clientWidth+1:null,rowClipped:k?k.scrollWidth>k.clientWidth+1:null}});
    let s=await st();
    chk(s.n===1,W+': una sola riga consigliere');chk(!s.inList,W+': niente consigliere nella lista');
    chk(s.afterSeg&&s.inCard,W+': riga sotto le schede, dentro la card della ricerca');
    chk(s.vis&&!s.hidden,W+': riga visibile');chk(s.h>=38&&s.h<=44,W+': altezza ~40 px ('+s.h+')');
    chk(s.top<800-80,W+': riga sopra la barra in basso, nella prima schermata');
    chk(s.role==='button'&&s.tab===0&&/Consigliami un gioco/.test(s.aria||''),W+': accessibile (role, tabindex, aria-label)');
    chk(/Non sai cosa scegliere\?/.test(s.txt)&&/Consigliami ›/.test(s.txt),W+': testi della riga');
    chk(s.gapTxtGo>=4,W+': niente sovrapposizioni (spazio testo→Consigliami '+s.gapTxtGo+')');
    chk(await p.evaluate(()=>{const t=document.querySelector('.ucbt .ico');return !!t&&t.getBoundingClientRect().width>0}),W+': icona ✨ presente accanto al testo');
    chk(!s.txtClipped&&!s.rowClipped,W+': testo intero, non tagliato');
    // ridisegno della lista (ricerca) → nessuna duplicazione
    await p.fill('#q','Gioco 1');await p.waitForTimeout(700);await p.fill('#q','');await p.waitForTimeout(700);
    s=await st();chk(s.n===1&&!s.inList,W+': dopo ricerca nessuna duplicazione');
    // tastiera
    await p.evaluate(()=>document.getElementById('uxcons').focus());await p.keyboard.press('Enter');await p.waitForTimeout(800);
    chk(await p.evaluate(()=>!!document.querySelector('.cwz')),W+': Invio apre il consigliere');
    await p.evaluate(()=>go('ludoteca'));await p.waitForTimeout(1200);
    await p.click('#uxcons');await p.waitForTimeout(800);
    chk(await p.evaluate(()=>!!document.querySelector('.cwz')),W+': tocco apre il consigliere');
    // collezione vuota: riga nascosta
    await seed(0);await p.waitForTimeout(1800);
    const e=await p.evaluate(()=>{const k=document.getElementById('uxcons');return{n:document.querySelectorAll('#uxcons').length,vis:!!(k&&k.offsetParent),items:document.querySelectorAll('#gl .gitem').length}});
    chk(e.items===0&&!e.vis,W+': collezione vuota → riga nascosta');
    await p.close();
  }
  chk(errs.length===0,'nessun errore JS: '+errs.join(' | '));
  await b.close();
  console.log(`v41.26.8-consigliere-riga: ${ok}/${n} ok`);process.exit(ok===n?0:1);
})();
