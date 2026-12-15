// node tests/screenshots-v41.29.js — schermate di v41.29.0 (dati finti, RPC simulate): suggerimenti (socio, staff, superadmin) e ospiti inseriti dallo staff.
// Serve il sito da http://localhost:8799/ (python3 -m http.server 8799 nella cartella dell'app). OUT = cartella di destinazione.
const pw=require('playwright-core');const OUT=process.env.OUT||'/workspace/pergioco-test-info/screens-v41.29/';
const ms="[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'Rossi',active:true},{id:'m3',nome:'Marta',cognome:'Moderatrice',active:true}]";
async function page(b,staff,h){const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:430,height:h||1100},deviceScaleFactor:2,locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();
 p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>{if(m.type()==='error'&&!/Failed to load resource|net::ERR/.test(m.text()))console.log('CONSOLE',m.text())});
 await p.route(/supabase|jsdelivr/,r=>r.abort());await p.goto('http://localhost:8799/');await p.waitForTimeout(1200);
 await p.evaluate(([staff,ms])=>{document.body.classList.remove('gate');localStorage.clear();admin=!!staff;localStorage.setItem('pergioco-mode',staff?'admin':'socio');const M=eval(ms);
  DB.games=async()=>[];DB.members=async()=>M;DB.plays=async()=>[];DB.allTables=async()=>[];DB.legacyNames=async()=>[];DB.status='online';const R=DB.remote||{};R.user=async()=>({id:'u1'});R.isAdmin=async()=>!!staff;DB.remote=R;
  const S=[{id:'s1',testo:'Si potrebbe fare una serata dedicata ai giochi cooperativi?',stato:'nuovo',creato_il:'2026-12-14T18:00:00Z'},{id:'s2',testo:'Più sedie al tavolo grande, quando siamo in sei si sta stretti.',stato:'valutazione',creato_il:'2026-12-12T20:10:00Z'},{id:'s3',testo:'Un angolo con i giochi per principianti',stato:'fatto',creato_il:'2026-12-01T09:00:00Z'}];
  window.CP_CLIENT={rpc:async(n,a)=>{if(n==='suggerimenti_miei')return{data:{puo_inviare:!!staff,ultimo:staff?null:{id:'s1',testo:'Si potrebbe fare una serata dedicata ai giochi cooperativi?',stato:'nuovo',nascosto:false,creato_il:'2026-12-14T18:00:00Z'}},error:null};
   if(n==='suggerimenti_staff')return{data:{superadmin:staff==='super',lista:staff==='super'?S.concat([{id:'s4',testo:'(messaggio offensivo nascosto)',stato:'scartato',nascosto:true,creato_il:'2026-12-10T10:00:00Z'}]).map(x=>Object.assign({nascosto:false},x)):S},error:null};
   if(n==='des_lista')return{data:null,error:{message:'x'}};return{data:null,error:null}}};},[staff,ms]);
 await p.evaluate(()=>go('giocatori'));await p.waitForTimeout(1500);return p}
(async()=>{const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
 // socio: riquadro con suggerimento «nuovo» (modulo bloccato) e con modulo libero
 let p=await page(b,false);await p.evaluate(()=>document.querySelector('#suggerimenti').scrollIntoView());await p.waitForTimeout(300);await (await p.$('#suggerimenti')).screenshot({path:OUT+'1-suggerimenti-socio-in-attesa.png'});
 await p.evaluate(()=>{window.CP_CLIENT.rpc=(o=>async(n,a)=>n==='suggerimenti_miei'?{data:{puo_inviare:true,ultimo:{id:'s2',testo:'Più sedie al tavolo grande.',stato:'valutazione',nascosto:false,creato_il:'2026-12-12T20:10:00Z'}},error:null}:o(n,a))(window.CP_CLIENT.rpc);return SG41.draw()});await p.waitForTimeout(600);
 await p.fill('#sgtxt','Un\'idea: una serata al mese per chi vuole provare giochi nuovi.');await (await p.$('#suggerimenti')).screenshot({path:OUT+'2-suggerimenti-socio-modulo.png'});
 // staff (moderatore) e superadmin
 p=await page(b,'mod',1300);await p.evaluate(()=>{SG41.SG.aperto=true;return SG41.draw()});await p.waitForTimeout(500);await (await p.$('#suggerimenti')).screenshot({path:OUT+'3-suggerimenti-staff-moderatore.png'});
 p=await page(b,'super',1500);await p.evaluate(()=>{SG41.SG.aperto=true;SG41.SG.riv['s4']='Giulia Rossi · «Giu» · giulia@esempio.it';return SG41.draw()});await p.waitForTimeout(500);await (await p.$('#suggerimenti')).screenshot({path:OUT+'4-suggerimenti-superadmin.png'});
 // ospiti inseriti dallo staff (pannello Gestisci prenotazioni)
 p=await page(b,'mod',1500);await p.evaluate(()=>{const e={id:'e1',titolo:'Serata Torneo di Natale',inizio:new Date(Date.now()+3*864e5).toISOString(),chiusura:new Date(Date.now()+2*864e5).toISOString(),posti:12,max_ospiti:2,quota:5,quota_ospiti:8,caparra:null};
  EV.prenotati=async()=>[{id:'p1',evento_id:'e1',member_id:'m2',stato:'confermata',presente:false,created_at:new Date().toISOString(),ospiti_nomi:['Luca Bianchi']}];
  EV.ospitiStaff=async()=>[{id:'o1',nome:'Paolo Verdi',inserito_member:'m3',inserito_nome:'Marta Moderatrice',stato:'confermata',presente:false,creato_il:new Date().toISOString()},{id:'o2',nome:'Anna Neri',inserito_member:'m1',inserito_nome:'Vincenzo Assenza',stato:'confermata',presente:true,creato_il:new Date().toISOString()}];
  return evStaff(e)});await p.waitForTimeout(800);await p.fill('#osnomi','Carlo Gialli');await p.screenshot({path:OUT+'5-ospiti-staff-pannello.png',fullPage:false});
 await b.close();console.log('ok')})();
