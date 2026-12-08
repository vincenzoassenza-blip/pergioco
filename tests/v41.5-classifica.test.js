// node tests/v41.5-classifica.test.js — v41.5: Classifica (tab Record) secondo il mockup approvato, punti 1-6
const pw=require('playwright-core'),fs=require('fs');const {setup}=require('./screenshots-classifica.js');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};const W=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
 for(const role of ['socio','staff']){const errs=[];let alerted=false;const R=s=>`[${role}] ${s}`;
  const p=await setup(b,role,1600);p.on('pageerror',e=>errs.push(e.message));p.on('dialog',d=>{alerted=true;d.dismiss()});const q=f=>p.evaluate(f);
  chk(await q(()=>document.querySelector('#view h2').textContent==='Record'),R('titolo invariato «Record» (punto 7 in sospeso)'));
  // 2 periodo
  chk(await q(()=>{const s=document.getElementById('clper');return s&&s.options[s.selectedIndex].textContent.includes('Tutto')&&s.options.length===Object.keys(PF_L).length&&!document.querySelector('.pfchips')&&document.querySelector('.pfbar').hidden}),R('un solo menu Periodo con «Tutto», chip nascosti'));
  chk(await q(async()=>{const s=document.getElementById('clper');s.value='1m';s.dispatchEvent(new Event('change'));await new Promise(r=>setTimeout(r,2500));const a=pfGet().k==='1m'&&document.getElementById('clper').value==='1m'&&document.querySelectorAll('.clhd').length===1&&document.querySelectorAll('.clrec:not(#gdrrec)').length===1;
   const t=document.getElementById('clper');t.value='c';t.dispatchEvent(new Event('change'));await new Promise(r=>setTimeout(r,2500));const c=!document.querySelector('.pfbar').hidden&&!!document.getElementById('pfda');
   const u=document.getElementById('clper');u.value='all';u.dispatchEvent(new Event('change'));await new Promise(r=>setTimeout(r,2500));return a&&c&&pfGet().k==='all'}),R('cambio periodo ri-disegna una volta; Personalizzato mostra le date'));
  // 1 podio
  chk(await q(()=>{const d=document.querySelector('details.accx');const c=[...document.querySelectorAll('.clp')];return d.open&&d.previousElementSibling.classList.contains('clhd')&&c.map(x=>x.querySelector('b').textContent).join('|')==='Marco B.|Giulia R.|Tu'&&c[1].classList.contains('p1')&&c[2].classList.contains('me')&&c.every(x=>x.dataset.pv)}),R('podio aperto in cima, ordine 2°/1°/3°, «Tu» evidenziato'));
  chk(await q(()=>document.querySelector('.clme').textContent.includes('Tu: 3°')&&document.querySelector('.clme').textContent.includes('820 XP')&&document.querySelector('.xptop').hidden),R('riga «Tu» con posizione, lista completa chiusa'));
  chk(await q(async()=>{const r=document.querySelector('.clall');r.click();const a=!document.querySelector('.xptop').hidden&&r.textContent.includes('▾')&&r.getAttribute('aria-expanded')==='true';r.click();const c=document.querySelector('.xptop').hidden&&r.textContent.includes('▸');document.querySelector('.clme').click();await new Promise(r=>setTimeout(r,100));return a&&c&&!document.querySelector('.xptop').hidden}),R('«Tutta la classifica» ▸/▾ e «Tu» apre la lista'));
  // 3 record
  chk(await q(()=>{const L=[...document.querySelectorAll('.clrec>.clrw .t small')].map(s=>s.textContent);return L.join('|')==='Più presente|Più vittorie|Più partite|Miglior % di vittorie|Più giochi diversi|Gioco più giocato'}),R('6 record principali in ordine'));
  chk(await q(()=>{const m=document.querySelector('.clmore');return m&&/Altri record\s*\(?\d+/.test(m.textContent)&&m.textContent.includes('▸')&&!document.querySelector('.clsub')&&document.querySelector('.rov').hidden}),R('«Altri record (N) ▸» chiuso'));
  // 4 pareggi + testi brevi
  chk(await q(()=>{const r=[...document.querySelectorAll('.clrow')].find(x=>x.textContent.includes('Gioco più giocato'));return /^\+\d+$/.test(r.querySelector('.tie').textContent)&&r.querySelectorAll('.who').length===1}),R('pareggi come +N con un solo nome'));
  chk(await q(()=>[...document.querySelectorAll('.clrow .pill')].every(p=>!p.textContent.includes('(')&&p.textContent.length<=24)),R('pill del valore brevi, senza parentesi'));
  // 6 righe cliccabili
  chk(await q(async()=>{const r=document.querySelector('.clrec .clrow');const a=r.textContent.includes('▸')&&!r.dataset.pv&&getComputedStyle(r).textDecorationLine==='none'&&r.getAttribute('role')==='button';r.click();await new Promise(r=>setTimeout(r,50));const r2=document.querySelector('.clrec .clrow');const d=r2.parentElement.querySelector('.cldet');const o=r2.textContent.includes('▾')&&d&&d.querySelector('[data-pv]');r2.click();return a&&o&&!document.querySelector('.clrec .cldet')}),R('riga ▸ apre ▾ dettaglio con link, si richiude'));
  chk(await q(async()=>{document.querySelector('.clmore').click();await new Promise(r=>setTimeout(r,50));const s=document.querySelector('.clsub');const t=[...s.querySelectorAll('small')].map(x=>x.textContent);const ok=t.includes('Pioniere')&&!t.some(x=>x.length>30)&&document.querySelector('.clmore').textContent.includes('▾');document.querySelector('.clmore').click();return ok}),R('Altri record si apre ▾ con etichette brevi'));
  chk(await q(()=>{const r=document.querySelector('.clrec .clrow');r.dispatchEvent(new KeyboardEvent('keydown',{key:'Enter'}));const o=!!document.querySelector('.clrec .cldet');document.querySelector('.clrec .clrow').click();return o}),R('righe apribili da tastiera'));
  // 5 icone
  chk(await q(()=>{const c=[...document.querySelectorAll('.clp')];return c[0]&&c[0].querySelector('use[href="#i-medaglia2-s"]')&&c[1].querySelector('use[href="#i-medaglia1-s"]')&&c[2].querySelector('use[href="#i-medaglia3-s"]')&&c[1].querySelector('.ico').getBoundingClientRect().height>c[0].querySelector('.ico').getBoundingClientRect().height}),R('podio: medaglie 2/1/3 con numero, prima più grande'));
  {const r=await q(async()=>{const m=document.querySelector('.clmore');if(m)m.click();await new Promise(t=>setTimeout(t,50));
    const card={};document.querySelectorAll('.rov .roc').forEach(c=>{const u=c.querySelector('.roi use[href$="-s"]');if(u)card[c.querySelector('.rot').textContent.trim()]=u.getAttribute('href')});
    const diff=[];let n=0;document.querySelectorAll('.clrec .clrow:not(.clmore)').forEach(r=>{const lab=(r.querySelector('small')||r).textContent.trim(),u=r.querySelector('.ic use[href$="-s"]');if(!u||!(lab in card))return;n++;if(card[lab]!==u.getAttribute('href'))diff.push(lab+' '+card[lab]+' vs '+u.getAttribute('href'))});
    if(m)m.click();return{n,diff}});chk(r.n>=4&&r.diff.length===0,R('stesso record, stessa icona in scheda e in riga')+' '+JSON.stringify(r)); }
  // medaglie: stile unico (disco pieno, numero bianco, nastrino), oro con contrasto >= 3:1, nessun rosso fuori da Esci/Elimina/errori
  {const ix=require('fs').readFileSync(__dirname+'/../index.html','utf8'),ic=require('fs').readFileSync(__dirname+'/../icone.js','utf8'),cs=require('fs').readFileSync(__dirname+'/../styles.css','utf8');
   const sym=n=>(ix.match(new RegExp('<symbol id="i-'+n+'-s".*?</symbol>','s'))||[''])[0];
   chk(['medaglia1','medaglia2','medaglia3','medaglia'].every(n=>/<circle[^>]*r="7\.6"[^>]*fill="currentColor"/.test(sym(n))&&/stroke="#fff"/.test(sym(n))&&/stroke-linejoin/.test(sym(n))),'medaglie: disco pieno + numero/stella bianchi + nastrino, tutte nello stesso stile');
   const lum=h=>{const c=[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255).map(v=>v<=.03928?v/12.92:Math.pow((v+.055)/1.055,2.4));return .2126*c[0]+.7152*c[1]+.0722*c[2]};
   const col=(cs.match(/--ic-oro:(#[0-9a-f]{6})/)||[])[1];chk(col&&1.05/(lum(col)+.05)>=3,'oro su bianco con contrasto >= 3:1 ('+col+')');
   const rossi=(ic.match(/'[^']+':\['[^']+','esci'\]/g)||[]).map(x=>x.slice(1,x.indexOf("'",1)));
   chk(rossi.every(e=>['⛔','🚫','🗑','❌'].includes(e)),'rosso (tinta esci) solo per divieti/elimina/chiudi: '+rossi.join(' '));
   chk(/<symbol id="i-mago-s"/.test(ix)&&/<symbol id="i-mago-s"[^>]*>.*?(C|c)[^]*?<\/symbol>/s.test(ix),'cappello da mago presente (tesa + cono + stella)');}
  {const r=await q(async()=>{const m=document.querySelector('.clmore');if(m)m.click();await new Promise(t=>setTimeout(t,50));
    const rows=[...document.querySelectorAll('.clrec .clrow:not(.clmore)')];
    const i=rows.map(r=>{const u=r.querySelector('.ic use[href$="-s"]');return u?u.getAttribute('href'):''});
    const labs=rows.map(r=>((r.querySelector('small')||r.querySelector('b')||r).textContent||'').trim());
    const map={};i.forEach((h,k)=>{if(!h)return;(map[h]=map[h]||[]).push(labs[k]||String(k))});
    const dup=Object.entries(map).filter(([,l])=>new Set(l).size>1||(l.length>1&&new Set(l).size===1&&!/^Statistiche/.test(l[0])));
    // stessa etichetta ripetuta (lista) è ammessa; etichette diverse con la stessa icona no
    const bad=Object.entries(map).filter(([,l])=>new Set(l).size>1);
    if(m)m.click();return{n:i.filter(Boolean).length,bad};});chk(r.n>=8&&r.bad.length===0,R('icone tutte diverse tra record e Record GDR')+' '+JSON.stringify(r.bad)+' n='+r.n);}
  // sezioni + escaping
  chk(await q(()=>document.querySelector('#rgames>summary b').textContent.trim().startsWith('Statistiche per gioco')&&!!document.querySelector('#rgames>summary b use[href="#i-grafico-s"]')&&!!document.querySelector('#uxnums>summary b use[href="#i-edificio-s"]')&&document.getElementById('view').lastElementChild.id==='uxnums'),R('sezioni con icone, #uxnums in fondo'));
  chk(await q(async()=>{document.querySelector('.clmore').click();await new Promise(r=>setTimeout(r,50));const v=document.getElementById('view');const x=!v.querySelector('.clrec b b,.clrec img')&&v.querySelector('.clrec').textContent.includes('<b>Neri</b>');document.querySelector('.clmore').click();return x}),R('nomi con HTML mostrati come testo'));
  chk(await q(()=>(document.querySelector('[data-act="go:stats"]')!==null)===(document.body.dataset.r==='staff'||admin)),R('pulsante statistiche admin solo staff'));
  chk(!alerted&&!errs.length,R('nessun errore/alert: '+errs.join(';')));await p.close()}
 const s=fs.readFileSync(__dirname+'/../sw.js','utf8'),h=fs.readFileSync(__dirname+'/../index.html','utf8'),c=fs.readFileSync(__dirname+'/../classifica.js','utf8');
 
 const {cssBlock}=require('./appver');const css51=cssBlock('v41.5');chk(css51&&!/#[0-9a-f]{3,6}\b|rgb\(/i.test(css51)&&!/text-decoration:\s*underline/.test(css51),'CSS v41.5 solo variabili, niente sottolineature');
 chk(!/innerHTML|insertAdjacentHTML/.test(c)&&!/\bclub\b|ludoteca/i.test(c),'classifica.js senza innerHTML e senza club/ludoteca');
 console.log(`${ok}/${n}`);await b.close();process.exit(ok===n?0:1)})();
