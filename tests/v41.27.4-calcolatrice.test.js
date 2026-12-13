// node tests/v41.27.4-calcolatrice.test.js — v41.27.4: calcolatrice per i punteggi del modulo partita
// Parte 1: parser sicuro (precedenza, negativi, decimali, arrotondamento, divisione per zero, limiti, input malformati, niente eval/Function).
// Parte 2: integrazione nel modulo partita (pulsante accanto a Punti, precompilazione, Applica, Applica e prossimo, squadre, nascosto in cooperativa e vittoria/sconfitta,
// stato sincronizzato, tastiera fisica, chiusura, XSS, layout mobile 360–430 px).
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core'),fs=require('fs'),path=require('path');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const SRC=fs.readFileSync(path.join(__dirname,'..','calcolatrice.js'),'utf8');

// ---------- parte 1: parser in Node ----------
const sansCommenti=SRC.split('\n').map(l=>l.replace(/^\s*\/\/.*$/,'')).join('\n');
chk(!/\beval\s*\(/.test(sansCommenti),'niente eval');
chk(!/new\s+Function|\bFunction\s*\(/.test(sansCommenti),'niente new Function / Function()');
chk(!/setTimeout\s*\(\s*['"]/.test(sansCommenti),'niente setTimeout con stringa');
chk(!/innerHTML\s*=[^;]*(nome|name)\b/.test(sansCommenti.replace(/E\(n\)/g,'')),'nessun nome in innerHTML senza esc');
const C=new Function(SRC.replace("if(typeof window","if(false&&typeof window").replace("document.addEventListener('click'","(()=>{})('click'")+';return CALC')();
const v=s=>C.valuta(s),val=s=>{const r=v(s);return r.ok?r.value:'ERR:'+r.code};
const casi=[['12+8+5-2',23],['2+3×4',14],['2+3*4',14],['10-2-3',5],['100÷4÷5',5],['100/4/5',5],['2×3+4×5',26],['8-2×3',2],['-5+2',-3],['5×-3',-15],['-5×-3',15],['--5',5],['7',7],['0',0],['-0',0],
 ['10÷4',2.5],['12,5×2',25],['12.5×2',25],['0,1+0,2',0.3],['0,1+0,7',0.8],['1,005×100',100.5],['10÷3',3.33],['2÷3',0.67],['1÷8',0.13],['0,5+0,25',0.75],['19,99+0,01',20],['3×0,1',0.3],['0,07×100',7],
 ['99999',99999],['-99999',-99999],['99998+1',99999],['0-99999',-99999],['1000×99',99000],['5.',5],['.5',0.5],[' 12 + 8 ',20],['12−4',8]];
for(const [s,e] of casi)chk(val(s)===e,'valuta('+JSON.stringify(s)+') = '+e+' (ottenuto '+val(s)+')');
chk(String(val('0,1+0,2'))==='0.3'&&!/0000/.test(String(val('10÷3'))),'nessun artefatto in virgola mobile');
chk(C.fmt(0.3)==='0,3'&&C.fmt(12)==='12'&&C.fmt(-2.5)==='-2,5'&&C.fmt(3.1)==='3,1'&&C.fmt(2.5e-1)==='0,25','fmt: virgola italiana, niente zeri finali');
chk(val('5÷0')==='ERR:div0'&&val('0÷0')==='ERR:div0'&&val('5÷0+3')==='ERR:div0'&&val('1+5÷(0)')==='ERR:sintassi','divisione per zero');
chk(val('100000')==='ERR:range'&&val('99999+1')==='ERR:range'&&val('-100000')==='ERR:range'&&val('0-99999-1')==='ERR:range'&&val('1000×1000')==='ERR:range'&&val(Array(60).fill('99999').join('×'))==='ERR:range','limiti -99999..99999 e overflow a Infinity');
const mal=['','   ','+','×','5+×3','5++3','abc','12abc','1..2','1,2,3','1 2','2×(3)','(1)','1;2','2**3','2^3','1e3','0x10','alert(1)','constructor','__proto__','this','window','1+','12+8+','5×','÷5','×5','*5','/5','1,','1.2.3','٣','12$','"5"','5%','5!','1_000','\u0000','-','- -','5-','1/*c*/2','//1'];
for(const s of mal){const r=v(s);chk(r.ok===false||/^(5\.|1,)$/.test(s)||s===' 5',JSON.stringify(s)+' respinto o valido '+JSON.stringify(r))}
chk(v('1+').ok===false&&C.valuta('1+',{parziale:true}).ok&&C.valuta('1+',{parziale:true}).value===1,'«1+» non è completo ma in parziale vale 1');
chk(C.valuta('',{parziale:true}).ok===false&&C.valuta('+',{parziale:true}).ok===false,'parziale su vuoto/solo operatore: non valido');
chk(v('-'.repeat(200)+'5').ok===false,'catena di meno troppo lunga: respinta senza crash');
chk(v('1+'.repeat(5000)+'1').ok===true&&v('1+'.repeat(5000)+'1').value===5001,'espressione lunga senza ricorsione profonda');
let g=0;global.__xss=0;for(const s of ['(function(){global.__xss=1})()','globalThis.__xss=1','process.exit()','require("fs")','`1`','1);global.__xss=1;(1'])try{v(s);g++}catch(e){}
chk(g===6&&global.__xss===0,'input ostile: nessuna eccezione, nessuna esecuzione');
// premi: scrittura dell'espressione
const tipo=(...k)=>k.reduce((e,x)=>C.premi(e,x),'');
chk(tipo('1','2','+','8')==='12+8'&&tipo('0','0','7')==='7'&&tipo('0','5')==='5','premi: cifre e zeri iniziali');
chk(tipo(',')==='0,'&&tipo('1',',',',')==='1,'&&tipo('1',',','5',',')==='1,5'&&tipo('1',',','5','+',',')==='1,5+0,','premi: virgola');
chk(tipo('5','+','×')==='5×'&&tipo('5','×','-')==='5×-'&&tipo('5','×','-','+')==='5+'&&tipo('+')===''&&tipo('-')==='-'&&tipo('-','-')==='-'&&tipo('-','+')==='-','premi: operatori (sostituzione, meno unario)');
chk(tipo('5',',','+')==='5+','premi: la virgola finale sparisce prima di un operatore');
chk(tipo('1','2','back')==='1'&&tipo('back')===''&&tipo('1','2','C')==='','premi: ⌫ e C');
chk(C.premi('1'.repeat(9),'1')==='1'.repeat(9)&&tipo(...'1,12345'.split(''))==='1,1234','premi: massimo 9 cifre, 4 decimali');
chk(C.mostra('12+8+5-2')==='12 + 8 + 5 - 2'&&C.mostra('-5+2')==='-5 + 2'&&C.mostra('5×-3')==='5 × -3','mostra: spazi attorno agli operatori');

// ---------- parte 2: DOM ----------
const {setup,fill}=require('./screenshots-partita.js');
(async()=>{
 const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});const errs=[];
 const novo=async(W,role)=>{const ctx=await b.newContext({serviceWorkers:'block',viewport:{width:W,height:844},deviceScaleFactor:2,locale:'it-IT',timezoneId:'Europe/Rome',isMobile:true,hasTouch:true});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push(e.message));
  await p.route(/supabase|jsdelivr/,r=>r.abort());await p.goto('http://localhost:'+P(8799)+'/');await p.waitForTimeout(1200);
  await p.evaluate(role=>{document.body.classList.remove('gate');localStorage.clear();admin=role==='staff';localStorage.setItem('pergioco-mode',role==='staff'?'admin':'socio');
   const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'Rossi',active:true},{id:'m3',nome:'Marco',cognome:'Bianchi',active:true}];
   const gs=[{id:'g1',name:'Catan',min:3,max:4},{id:'g2',name:'Azul',min:2,max:4},{id:'g4',name:'Pandemic',min:2,max:4,coop:true}];
   DB.games=async()=>gs;DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];DB.legacyNames=async()=>[];DB.hasPin=async()=>true;
   if(DB.remote)DB.remote.user=async()=>role==='staff'?null:{id:'u1'};else DB.remote={user:async()=>role==='staff'?null:{id:'u1'}};
   window.pickMembers=async()=>['m1','m2','m3'];window._add=[];DB.addPlay=async x=>{_add.push(JSON.parse(JSON.stringify(x)));return{...x,id:'n1',players:x.players.map(y=>({...y,winner:false}))}}},role);
  await p.evaluate(()=>go('nuova'));await p.waitForTimeout(900);
  await p.evaluate(async()=>{const g=document.getElementById('g');g.value='g1';g.dispatchEvent(new Event('change',{bubbles:true}));document.getElementById('pk')?.click();await new Promise(r=>setTimeout(r,300))});await p.waitForTimeout(300);
  return{p,ctx}};
 const key=async(p,...ks)=>{for(const k of ks)await p.click('.calcsh [data-k="'+k+'"]')};
 const disp=p=>p.evaluate(()=>({e:document.querySelector('.calce')?.textContent.trim(),r:document.querySelector('.calcr')?.textContent.trim(),t:document.querySelector('#calct')?.textContent,ap:document.querySelector('.calcap')?.disabled,nx:document.querySelector('.calcnx')&&!document.querySelector('.calcnx').hidden,nxd:document.querySelector('.calcnx')?.disabled}));
 const vis=(p,s)=>p.evaluate(s=>{const e=document.querySelector(s);if(!e)return false;const r=e.getBoundingClientRect();return r.width>0&&r.height>0&&getComputedStyle(e).display!=='none'&&getComputedStyle(e).visibility!=='hidden'},s);

 // --- pulsante accanto a Punti, giocatori ---
 let {p,ctx}=await novo(390,'staff');
 const riga=await p.evaluate(()=>[...document.querySelectorAll('#pl .prow')].map(r=>{const ps=r.querySelector('.ps'),c=r.querySelector('.pcalc');return{lab:c&&c.getAttribute('aria-label'),tipo:c&&c.type,svg:c&&c.querySelector('svg use')?.getAttribute('href'),dopo:!!(ps&&ps.nextElementSibling===c),nome:r.querySelector('.ptnm')?.textContent}}));
 chk(riga.length===3&&riga.every(r=>r.tipo==='button'&&r.dopo&&/^#i-calcolatrice-[fs]$/.test(r.svg||'')),'una calcolatrice (button, icona SVG) subito dopo ogni campo Punti '+JSON.stringify(riga));
 chk(riga.every(r=>/^Calcolatrice per /.test(r.lab||'')&&r.lab.includes(r.nome.replace(/ \(.*\)/,'').trim())),'aria-label «Calcolatrice per <nome>»: '+riga.map(r=>r.lab).join(' | '));
 chk(await p.evaluate(()=>!!document.getElementById('i-calcolatrice-f')&&!!document.getElementById('i-calcolatrice-s')&&!document.querySelector('.pcalc').textContent.trim()),'icona dello sprite, nessuna emoji nel pulsante');
 // apri sul secondo giocatore, campo vuoto
 await p.click('#pl .prow:nth-child(2) .pcalc');await p.waitForTimeout(300);
 let d=await disp(p);
 chk(await vis(p,'.calcsh')&&await p.evaluate(()=>document.querySelector('.calcsh').getAttribute('role')==='dialog'&&document.querySelector('.calcsh').getAttribute('aria-modal')==='true'),'si apre il tastierino (dialog modale)');
 chk(d.t==='Punti di Giulia Rossi','titolo «Punti di <nome>»: '+d.t);
 chk(d.e===''&&d.r==='= 0'&&d.ap===true,'campo vuoto: espressione vuota, Applica disattivato '+JSON.stringify(d));
 chk(await p.evaluate(()=>{const r=document.querySelector('.calcsh').getBoundingClientRect();return Math.abs(r.bottom-innerHeight)<2&&r.width<=innerWidth}),'bottom-sheet agganciato in basso');
 await key(p,'1','2','+','8','+','5');d=await disp(p);
 chk(d.e==='12 + 8 + 5'&&d.r==='= 25','espressione e totale in tempo reale: '+JSON.stringify(d));
 await key(p,'-','2');d=await disp(p);chk(d.e==='12 + 8 + 5 - 2'&&d.r==='= 23','12 + 8 + 5 - 2 = 23');
 await key(p,'back');await key(p,'back');d=await disp(p);chk(d.e==='12 + 8 + 5'&&d.r==='= 25','⌫ cancella');
 await key(p,'+');d=await disp(p);chk(d.r==='= 25'&&d.ap===false,'operatore finale: totale provvisorio, Applica attivo');
 await key(p,'C');d=await disp(p);chk(d.e===''&&d.ap===true,'C azzera');
 await key(p,'1',',','5','×','2');d=await disp(p);chk(d.e==='1,5 × 2'&&d.r==='= 3','decimali e ×');
 await key(p,'C','5','÷','0');d=await disp(p);chk(/dividere per zero/.test(d.r)&&d.ap===true,'divisione per zero: avviso e Applica disattivato '+JSON.stringify(d));
 chk(await p.evaluate(()=>document.querySelector('.calcr').classList.contains('err')),'avviso con stile di errore');
 await key(p,'C','9','9','9','9','9','+','1');d=await disp(p);chk(/fuori intervallo/.test(d.r)&&d.ap===true,'fuori intervallo: avviso e Applica disattivato');
 await key(p,'C','1','0','÷','3');d=await disp(p);chk(d.r==='= 3,33','arrotondamento a 2 decimali');
 await key(p,'C','1','2','+','8','+','5');
 chk(d.nx===true,'«Applica e prossimo» visibile con un altro campo Punti dopo');
 // Applica: scrive nel campo, evento input, chiude
 await p.evaluate(()=>{window._ev=[];document.querySelectorAll('.ps')[1].addEventListener('input',()=>window._ev.push('input'))});
 await p.click('.calcap');await p.waitForTimeout(200);
 chk(!(await vis(p,'.calcsh'))&&await p.evaluate(()=>!document.querySelector('.calcov')),'Applica chiude il tastierino');
 chk(await p.evaluate(()=>document.querySelectorAll('.ps')[1].value)==='25','Applica scrive 25 nel campo del giocatore giusto');
 chk(await p.evaluate(()=>window._ev.length>=1),'Applica emette l\'evento input');
 chk(await p.evaluate(()=>document.querySelectorAll('.ps')[1].classList.contains('ptv')&&/Punti mancanti per 2/.test(document.getElementById('ptw')?.textContent||'')),'lo stato derivato (campo evidenziato, avviso punti mancanti) si aggiorna');
 chk(await p.evaluate(()=>document.activeElement===document.querySelectorAll('.pcalc')[1]),'il focus torna al pulsante');
 // riapri: precompilato con 25
 await p.click('#pl .prow:nth-child(2) .pcalc');await p.waitForTimeout(200);d=await disp(p);
 chk(d.e==='25'&&d.r==='= 25','riapertura: precompilata con il valore del campo '+JSON.stringify(d));
 await key(p,'+','4');d=await disp(p);chk(d.e==='25 + 4'&&d.r==='= 29','+ 4 dopo il valore precompilato');
 await key(p,'C');d=await disp(p);chk(d.e===''&&d.r==='= 0','C cancella il valore precompilato');
 // chiusure senza applicare
 await p.keyboard.press('Escape');await p.waitForTimeout(200);
 chk(await p.evaluate(()=>!document.querySelector('.calcov'))&&await p.evaluate(()=>document.querySelectorAll('.ps')[1].value)==='25','Escape chiude senza modificare il campo');
 await p.click('#pl .prow:nth-child(2) .pcalc');await p.waitForTimeout(150);await p.click('.calcx');await p.waitForTimeout(150);
 chk(await p.evaluate(()=>!document.querySelector('.calcov')),'✕ chiude');
 await p.click('#pl .prow:nth-child(2) .pcalc');await p.waitForTimeout(150);await p.mouse.click(195,60);await p.waitForTimeout(150);
 chk(await p.evaluate(()=>!document.querySelector('.calcov'))&&await p.evaluate(()=>document.querySelectorAll('.ps')[1].value)==='25','tocco sullo sfondo chiude');
 // tastiera fisica
 await p.click('#pl .prow:nth-child(1) .pcalc');await p.waitForTimeout(150);
 await p.keyboard.type('12+8*2-1,5/3');d=await disp(p);chk(d.e==='12 + 8 × 2 - 1,5 ÷ 3'&&d.r==='= 27,5','tastiera fisica: cifre, + - * / , → '+JSON.stringify(d));
 await p.keyboard.press('Backspace');await p.keyboard.press('Backspace');await p.keyboard.type('.5');d=await disp(p);chk(d.e==='12 + 8 × 2 - 1,55'&&d.r==='= 26,45','Backspace e punto decimale → '+JSON.stringify(d));
 await p.keyboard.press('Enter');await p.waitForTimeout(200);
 chk(await p.evaluate(()=>!document.querySelector('.calcov')&&document.querySelectorAll('.ps')[0].value),'Invio applica e chiude → '+await p.evaluate(()=>document.querySelectorAll('.ps')[0].value));
 // Applica e prossimo
 await p.evaluate(()=>{document.querySelectorAll('.ps').forEach(i=>{i.value='';i.dispatchEvent(new Event('input',{bubbles:true}))})});
 await p.click('#pl .prow:nth-child(1) .pcalc');await p.waitForTimeout(150);await key(p,'1','0','+','2');
 await p.click('.calcnx');await p.waitForTimeout(300);d=await disp(p);
 chk(await p.evaluate(()=>document.querySelectorAll('.ps')[0].value)==='12','Applica e prossimo scrive nel campo corrente');
 chk(await vis(p,'.calcsh')&&d.t==='Punti di Giulia Rossi'&&d.e===''&&d.nx===true,'… e passa al giocatore successivo senza chiudere '+JSON.stringify(d));
 await key(p,'7','×','3');await p.click('.calcnx');await p.waitForTimeout(300);d=await disp(p);
 chk(await p.evaluate(()=>document.querySelectorAll('.ps')[1].value)==='21'&&d.t==='Punti di Marco Bianchi'&&d.nx===false,'secondo passaggio; sull\'ultimo giocatore «Applica e prossimo» sparisce '+JSON.stringify(d));
 await key(p,'4','5');await p.click('.calcap');await p.waitForTimeout(250);
 // stato sincronizzato: salva e controlla il payload
 await p.evaluate(()=>{const gn=document.getElementById('gn');});
 await p.click('#save');await p.waitForTimeout(600);await p.evaluate(()=>document.querySelectorAll('.mdl button[data-k="1"]').forEach(x=>x.click()));await p.waitForTimeout(600);
 const pay=await p.evaluate(()=>window._add[0]);
 chk(pay&&pay.players.map(x=>x.score).join(',')==='12,21,45','lo stato interno (sel) riceve i punteggi calcolati: '+JSON.stringify(pay&&pay.players.map(x=>x.score)));
 await ctx.close();

 // --- decimali: il valore applicato è accettato dalla validazione e dal salvataggio ---
 ({p,ctx}=await novo(390,'staff'));
 await p.click('#pl .prow:nth-child(1) .pcalc');await p.waitForTimeout(150);await key(p,'1','0','÷','4');await p.click('.calcap');await p.waitForTimeout(200);
 chk(await p.evaluate(()=>document.querySelectorAll('.ps')[0].value)==='2,5','2,5 nel campo (virgola italiana)');
 await p.evaluate(()=>{document.querySelectorAll('.ps')[1].value='1';document.querySelectorAll('.ps')[1].dispatchEvent(new Event('input',{bubbles:true}));document.querySelectorAll('.ps')[2].value='1';document.querySelectorAll('.ps')[2].dispatchEvent(new Event('input',{bubbles:true}))});
 await p.click('#save');await p.waitForTimeout(600);await p.evaluate(()=>document.querySelectorAll('.mdl button[data-k="1"]').forEach(x=>x.click()));await p.waitForTimeout(600);
 chk(await p.evaluate(()=>window._add.length===1&&+String(window._add[0].players[0].score).replace(',','.')===2.5),'il punteggio decimale passa la validazione e viene salvato');
 await ctx.close();

 // --- XSS nel nome dell'ospite ---
 ({p,ctx}=await novo(390,'staff'));
 await p.evaluate(async()=>{document.getElementById('ptob')?.click();const g=document.getElementById('gn');g.value='<img src=x onerror="window._x=1">"\'&';document.getElementById('ga').click();await new Promise(r=>setTimeout(r,200))});
 const last=await p.evaluate(()=>{const c=[...document.querySelectorAll('.pcalc')].pop();return{lab:c.getAttribute('aria-label'),nome:c.dataset.nome}});
 chk(last.nome.includes('<img src=x')&&await p.evaluate(()=>!document.querySelector('#pl img')&&!window._x),'XSS: nome ospite nel pulsante resta testo');
 await p.evaluate(()=>[...document.querySelectorAll('.pcalc')].pop().click());await p.waitForTimeout(250);
 chk(await p.evaluate(()=>!document.querySelector('.calcsh img')&&!window._x&&document.querySelector('#calct').textContent.includes('<img src=x')),'XSS: titolo del tastierino come testo, nessun elemento iniettato');
 await p.keyboard.press('Escape');await ctx.close();

 // --- cooperativa, vittoria/sconfitta, squadre ---
 ({p,ctx}=await novo(390,'staff'));
 await p.click('#mode [data-m="1"]');await p.waitForTimeout(300);
 chk(await p.evaluate(()=>[...document.querySelectorAll('.pcalc')].every(c=>getComputedStyle(c).display==='none'||c.getBoundingClientRect().width===0)),'cooperativa: calcolatrice nascosta');
 await p.click('#mode [data-m="0"]');await p.waitForTimeout(300);
 chk(await p.evaluate(()=>[...document.querySelectorAll('#pl .pcalc')].every(c=>c.getBoundingClientRect().width>0)),'competitiva: calcolatrice di nuovo visibile');
 await p.click('#scmode [data-sc="winloss"]');await p.waitForTimeout(300);
 chk(await p.evaluate(()=>document.querySelectorAll('#pl .pcalc').length===3&&[...document.querySelectorAll('#pl .pcalc')].every(c=>getComputedStyle(c).display==='none'||c.getBoundingClientRect().width===0)),'vittoria/sconfitta: calcolatrice nascosta');
 await p.click('#scmode [data-sc="points"]');await p.waitForTimeout(300);
 await p.click('#tmmode [data-tm="1"]');await p.waitForTimeout(400);
 chk(await p.evaluate(()=>[...document.querySelectorAll('#pl .pcalc')].every(c=>getComputedStyle(c).display==='none'||c.getBoundingClientRect().width===0)),'squadre: niente calcolatrice sulle righe dei giocatori');
 const tm=await p.evaluate(()=>[...document.querySelectorAll('#tmlist .tmrow')].map(r=>{const ps=r.querySelector('.tmsc'),c=r.querySelector('.pcalc');return{dopo:ps.nextElementSibling===c,lab:c&&c.getAttribute('aria-label'),w:c&&c.getBoundingClientRect().width}}));
 chk(tm.length>=2&&tm.every(t=>t.dopo&&t.w>0&&/^Calcolatrice per /.test(t.lab)),'ogni squadra ha la sua calcolatrice: '+JSON.stringify(tm));
 await p.fill('#tmlist .tmrow:nth-child(1) .tmnm','Rossi & C.');
 await p.click('#tmlist .tmrow:nth-child(1) .pcalc');await p.waitForTimeout(200);d=await disp(p);
 chk(d.t==='Punti di Rossi & C.'&&d.nx===true,'squadre: titolo con il nome attuale della squadra '+JSON.stringify(d));
 await key(p,'3','0','+','1','5');await p.click('.calcnx');await p.waitForTimeout(250);d=await disp(p);
 chk(await p.evaluate(()=>document.querySelector('#tmlist .tmsc').value)==='45'&&/Squadra B/.test(d.t),'Applica e prossimo tra le squadre → '+JSON.stringify(d));
 await key(p,'4','0');await p.click('.calcap');await p.waitForTimeout(250);
 await p.click('#save');await p.waitForTimeout(600);await p.evaluate(()=>document.querySelectorAll('.mdl button[data-k="1"]').forEach(x=>x.click()));await p.waitForTimeout(600);
 const tp=await p.evaluate(()=>window._add[0]);
 chk(tp&&Array.isArray(tp.teams)&&tp.teams.map(t=>t.score).join(',')==='45,40','punteggi delle squadre nel salvataggio: '+JSON.stringify(tp&&tp.teams&&tp.teams.map(t=>t.score)));
 await ctx.close();

 // --- layout mobile ---
 for(const W of [360,390,430]){
  ({p,ctx}=await novo(W,'staff'));
  await p.evaluate(async()=>{const g=document.getElementById('gn');document.getElementById('ptob')?.click();g.value='Alessandro Maria Concetta (nome lungo)';document.getElementById('ga').click();await new Promise(r=>setTimeout(r,200))});
  const L=await p.evaluate(()=>{const rows=[...document.querySelectorAll('#pl .prow')];return{ov:document.documentElement.scrollWidth-document.documentElement.clientWidth,rows:rows.map(r=>{const q=s=>{const e=r.querySelector(s);if(!e)return null;const b=e.getBoundingClientRect();return{l:b.left,r:b.right,t:b.top,b:b.bottom,w:b.width,h:b.height}};const rb=r.getBoundingClientRect();return{n:q('.ptn'),ps:q('.ps'),c:q('.pcalc'),x:q('button.s:not(.pcalc)'),row:{l:rb.left,r:rb.right,t:rb.top,b:rb.bottom}}})}});
  chk(L.ov<=0,W+': nessuno scorrimento orizzontale ('+L.ov+')');
  chk(L.rows.every(r=>r.ps&&r.c&&r.x&&r.n&&r.n.w>=60),W+': nome leggibile (≥60 px) '+L.rows.map(r=>Math.round(r.n.w)).join(','));
  chk(L.rows.every(r=>r.ps.r<=r.c.l+0.5&&r.c.r<=r.x.l+0.5&&r.n.r<=r.ps.l+0.5&&r.x.r<=r.row.r+0.5),W+': ordine nome | punti | calcolatrice | ✕ senza sovrapposizioni');
  chk(L.rows.every(r=>Math.abs((r.c.t+r.c.b)/2-(r.ps.t+r.ps.b)/2)<=3&&Math.abs((r.c.t+r.c.b)/2-(r.x.t+r.x.b)/2)<=3),W+': pulsanti allineati in verticale al campo');
  chk(L.rows.every(r=>r.c.w>=34&&r.c.h>=34),W+': pulsante grande almeno 34 px');
  chk(L.rows.every(r=>r.row.b-r.row.t<=60),W+': righe su una sola riga');
  await p.evaluate(()=>[...document.querySelectorAll('.pcalc')].pop().click());await p.waitForTimeout(300);
  const S=await p.evaluate(()=>{const s=document.querySelector('.calcsh').getBoundingClientRect();return{ov:document.documentElement.scrollWidth-document.documentElement.clientWidth,l:s.left,r:s.right,w:s.width,h:s.height,k:[...document.querySelectorAll('.calck')].map(k=>{const b=k.getBoundingClientRect();return[b.width,b.height,b.left,b.right]}),vw:innerWidth,vh:innerHeight}});
  chk(S.ov<=0&&S.r<=S.vw+0.5&&S.l>=-0.5&&S.h<=S.vh,W+': tastierino dentro lo schermo');
  chk(S.k.length===18&&S.k.every(k=>k[0]>=44&&k[1]>=44),W+': 18 tasti, tutti ≥44 px (pollice) '+JSON.stringify(S.k.map(k=>[Math.round(k[0]),Math.round(k[1])]).slice(0,3)));
  await p.keyboard.press('Escape');await ctx.close()}
 // focus trap e Tab
 ({p,ctx}=await novo(390,'staff'));
 await p.click('#pl .prow:nth-child(1) .pcalc');await p.waitForTimeout(150);
 for(let i=0;i<30;i++)await p.keyboard.press('Tab');
 chk(await p.evaluate(()=>!!document.activeElement.closest('.calcsh')),'Tab resta dentro il tastierino');
 await ctx.close();
 chk(errs.length===0,'nessun errore JS: '+errs.join(' | '));
 await b.close();
 console.log('v41.27.4-calcolatrice: '+ok+'/'+n+' ok');process.exit(ok===n?0:1)})();
