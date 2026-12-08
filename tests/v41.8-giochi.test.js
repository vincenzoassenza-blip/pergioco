// node tests/v41.8-giochi.test.js — v41.8 Giochi: striscia Oggi (solo numeri) e Ordina nel titolo
const pw=require('playwright-core'),fs=require('fs');const{gio}=require('./screenshots-giochi.js');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};const {until,seen}=require('./wait.js');
(async()=>{const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
 for(const role of['socio','staff']){const p=await gio(b,role,'oggi',900);const errs=[];p.on('pageerror',e=>errs.push(e.message));const q=f=>p.evaluate(f);
  const s=await q(()=>{const e=document.getElementById('g8s');return e&&{t:e.textContent,ic:!!e.querySelector('use[href="#i-agenda-s"]'),first:e.nextElementSibling&&(e.nextElementSibling.id==='uxtop'||!!e.nextElementSibling.querySelector('#uxtop')),tag:e.tagName,td:getComputedStyle(e).textDecorationLine,soft:e.classList.contains('g8soft')}});
  chk(s&&s.t.trim()==='Oggi · 2 tavoli · 4 posti liberi▸'&&s.ic,role+': striscia Oggi '+(s&&s.t));
  chk(s&&s.first&&s.tag==='BUTTON'&&s.td==='none'&&!s.soft,role+': in cima, pulsante senza sottolineatura');
  chk(await q(()=>!/Vincenzo|Giulia|Marco|Sara|Neri|Catan|Dixit|<b>/.test(document.getElementById('g8s').textContent)),role+': nessun nome nella striscia');
  const h=await q(()=>{const h3=document.querySelector('.uxcolh h3'),s=h3&&h3.querySelector('select#so');return h3&&{t:h3.textContent.replace(/\s+/g,' ').trim(),sel:!!s,lbl:s&&s.getAttribute('aria-label'),one:h3.getBoundingClientRect().height<40,ico:!!h3.querySelector('use[href="#i-libro-s"]'),und:getComputedStyle(s).textDecorationLine}});
  chk(h&&h.sel&&/^La nostra collezione · 6 giochi · Per nome/.test(h.t.trim())&&h.ico&&!/Ordina:/.test(h.t),role+': Ordina sulla riga del titolo '+(h&&h.t));
  chk(h&&h.lbl==='Ordina'&&h.one&&h.und==='none',role+': una riga, accessibile');
  await q(()=>{const s=document.getElementById('so');s.value='p';s.dispatchEvent(new Event('change',{bubbles:true}))});await until(p,()=>document.querySelector('.uxcolh h3 #so')&&document.querySelector('.uxcolh h3 #so').value==='p');
  chk(await q(()=>document.querySelector('.uxcolh h3 #so').value==='p'&&document.querySelector('#gl .gitem')),role+': Ordina funziona');
  chk(await q(()=>{const c=document.getElementById('uxcons');return c&&!c.hidden&&c.previousElementSibling===document.getElementById('gmac')&&!document.querySelector('#gl #uxcons')}),role+': consigliere sotto le schede, non nella lista (v41.26.8)');
  chk(await q(()=>{const ig=document.querySelector('#view>.igcard');return !ig||ig.previousElementSibling===document.getElementById('gl')}),role+': Instagram in fondo');
  await p.click('#g8s');await until(p,()=>!!document.getElementById('stx')||!!document.querySelector('.agdays [data-d].on'));chk(await q(()=>!!document.querySelector('.agdays [data-d].on')&&document.querySelector('.agdays [data-d].on').dataset.d===romeEveningDate()&&document.querySelector('nav [data-v="serata"]').classList.contains('on')),role+': tocco → Agenda su Oggi');
  chk(errs.length===0,role+': nessun errore JS '+errs.join('|'));await p.context().close()}
 {const p=await gio(b,'socio','prossimo',900);const q=f=>p.evaluate(f);const s=await q(()=>{const e=document.getElementById('g8s');return e&&{t:e.textContent,soft:e.classList.contains('g8soft'),d:e.dataset.d}});
  chk(s&&s.soft&&s.t.trim()==='Oggi · nessun tavolo ancora▸'&&s.d===await q(()=>romeEveningDate()),'senza tavoli oggi: striscia Oggi con stato vuoto '+(s&&s.t));
  await p.click('#g8s');await until(p,()=>!!document.getElementById('stx')||!!document.querySelector('.agdays [data-d].on'));chk(await q(()=>{if(document.getElementById('stx'))return true;const on=document.querySelector('.agdays [data-d].on');return on&&on.dataset.d===romeEveningDate()}),'senza tavoli oggi: tocco → Stasera o Agenda su Oggi');await p.context().close()}
 {const p=await gio(b,'socio','nessuno',900);chk(await p.evaluate(()=>{const e=document.getElementById('g8s');return e&&e.classList.contains('g8soft')&&e.textContent.trim()==='Oggi · nessun tavolo ancora▸'&&!!document.querySelector('.uxcolh h3 #so')}),'nessun tavolo in vista: striscia Oggi con stato vuoto');await p.context().close()}
 {const p=await gio(b,'socio','oggi',900);const q=f=>p.evaluate(f);await q(()=>{_TS.splice(1);_TS[0].players=[1,2,3,4].map(i=>({memberId:'m'+i}));go('ludoteca')});await seen(p,'#g8s, #gl, #uxtop');
  chk(await q(()=>document.getElementById('g8s').textContent.trim()==='Oggi · 1 tavolo · nessun posto libero▸'&&document.querySelectorAll('#g8s').length===1),'singolare e tavolo pieno, una sola striscia');
  await q(()=>{TXT.v=Object.assign({},TXT.v||{},{g8_oggi:'<i>Stasera</i>'});go('ludoteca')});await seen(p,'#g8s, #gl, #uxtop');
  chk(await q(()=>document.querySelector('#g8s .g8h').textContent==='<i>Stasera</i>'&&!document.querySelector('#g8s i')),'testi dalla config, come testo');await p.context().close()}

 {const p=await gio(b,'staff','oggi',900);const q=f=>p.evaluate(f);
  chk(await q(()=>['collezione','g8_oggi','g8_prox','g8_tav1','g8_tavn','g8_lib1','g8_libn','g8_pieni'].every(k=>TXT_DEF[k]&&TXT.ok(k,TXT_DEF[k]))&&TXT_DEF.collezione==='📚 La nostra collezione'&&TXT_DEF.g8_oggi==='📅 Oggi'&&TXT_DEF.g8_libn==='posti liberi'),'default identici a oggi');
  chk(await q(()=>!TXT.ok('collezione','<b>x</b>')&&!TXT.ok('g8_oggi','a"b')&&TXT.errors(TXT.norm({})).length===0),'validazione testi Giochi');
  await q(()=>{TXT.v=TXT.norm({collezione:'🎲 I nostri giochi',g8_tavn:'tavolate',g8_libn:'sedie libere'});go('ludoteca')});await seen(p,'#g8s, .uxcolh');
  chk(await q(()=>/^I nostri giochi · 6 giochi · /.test(document.querySelector('.uxcolh h3').textContent.replace(/\s+/g,' ').trim())&&!!document.querySelector('.uxcolh h3 use[href="#i-dado-s"]')&&document.getElementById('g8s').textContent.trim()==='Oggi · 2 tavolate · 4 sedie libere▸'&&!!document.querySelector('#g8s use[href="#i-agenda-s"]')),'testi Giochi dalla config');
  await q(()=>go('config'));await until(p,()=>!!document.getElementById('ct-collezione'));chk(await q(()=>['collezione','g8_oggi','g8_prox','g8_tav1','g8_tavn','g8_lib1','g8_libn','g8_pieni'].every(k=>document.getElementById('ct-'+k))&&/Pagina Giochi/.test(document.getElementById('cftx').textContent)),'Configurazione › Testi avanzati › Pagina Giochi');
  await p.context().close()}
 chk(fs.existsSync(__dirname+'/../supabase/migrate-v41.8.sql')&&fs.readFileSync(__dirname+'/../supabase/migrate-v41.8.sql','utf8').includes('"g8_pieni":[2,40]'),'migrazione testi_valid pronta');
 const css=fs.readFileSync(__dirname+'/../styles.css','utf8'),js=fs.readFileSync(__dirname+'/../giochi-oggi.js','utf8'),h=fs.readFileSync(__dirname+'/../index.html','utf8'),sw=fs.readFileSync(__dirname+'/../sw.js','utf8');
 const {cssBlock}=require('./appver');const blk=cssBlock('v41.8');chk(blk.length>100&&!/#[0-9a-f]{3,6}\b(?!f)/i.test(blk.replace(/#fff\b/g,'')),'CSS v41.8: colori da variabili');
 chk(!/innerHTML|insertAdjacentHTML|outerHTML/.test(js)&&!/club|ludoteca/i.test(js.replace(/'ludoteca'/g,'')),'giochi-oggi.js: solo textContent');
 
 await b.close();console.log(`${ok}/${n}`);process.exit(ok===n?0:1)})();
