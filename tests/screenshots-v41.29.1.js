// node tests/screenshots-v41.29.1.js — schermate di v41.29.1 (dati finti, RPC simulate, 360 px): tab «Idee» (socio, staff, superadmin) e finestra «Gestisci prenotazioni».
// Serve il sito da http://localhost:8799/ (python3 -m http.server 8799). OUT = cartella di destinazione.
const pw=require('playwright-core');const OUT=process.env.OUT||'/workspace/pergioco-test-info/screens-v41.29.1/';
const now=Date.now(),D=d=>new Date(now-d*864e5).toISOString();
async function page(b,role,h){const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:360,height:h||780},deviceScaleFactor:2,locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();
 p.on('pageerror',e=>console.log('ERR',e.message));await p.route(/supabase|jsdelivr/,r=>r.abort());await p.goto('http://localhost:8799/');await p.waitForTimeout(1200);
 await p.evaluate(([role,D1])=>{const st=role!=='socio',sup=role==='super';document.body.classList.remove('gate');localStorage.clear();admin=st;localStorage.setItem('pergioco-mode',st?'admin':'socio');
  const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'Rossi',active:true},{id:'m3',nome:'Marta',cognome:'Moderatrice',active:true}];
  DB.games=async()=>[];DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];DB.legacyNames=async()=>[];DB.status='online';const R=DB.remote||{};R.user=async()=>({id:'u1'});R.isAdmin=async()=>st;DB.remote=R;
  const L=[{id:'a1',testo:'Si potrebbe fare una serata dedicata ai giochi cooperativi?',stato:'nuovo',creato_il:D1[0]},{id:'a2',testo:'Più sedie al tavolo grande, quando siamo in sei si sta stretti.',stato:'valutazione',creato_il:D1[1]},{id:'a3',testo:'Un angolo con i giochi per principianti, con le regole in una pagina.',stato:'fatto',creato_il:D1[2]},{id:'a4',testo:'Torneo di Natale con premi simbolici',stato:'scartato',creato_il:D1[3]},{id:'a5',testo:'Altro gioco cooperativo da comprare per le serate',stato:'nuovo',creato_il:D1[4]},{id:'a6',testo:'(messaggio offensivo, nascosto dal responsabile)',stato:'scartato',nascosto:true,creato_il:D1[5]}];
  window.CP_CLIENT={rpc:async(n,a)=>{
   if(n==='des_lista')return{data:{me:'m1',staff:st,periodo:null,ultimo:null,desideri:[],scout:[]},error:null};
   if(n==='suggerimenti_miei')return{data:{puo_inviare:role!=='socio-attesa',ultimo:role==='socio-attesa'?{id:'a2',testo:'Più sedie al tavolo grande.',stato:'valutazione',nascosto:false,creato_il:D1[1]}:null},error:null};
   if(n==='suggerimenti_staff')return{data:{superadmin:sup,lista:JSON.parse(JSON.stringify(L.filter(x=>sup||!x.nascosto)))},error:null};
   if(n==='suggerimento_stato'){L.find(y=>y.id===a.p_id).stato=a.p_stato;return{data:null,error:null}}
   if(n==='suggerimento_rivela')return{data:{member_id:'m2',nome:'Giulia Rossi',soprannome:'Giu',email:'giulia@esempio.it'},error:null};
   if(n==='suggerimenti_log_lista')return{data:[{suggerimento_id:'a6',azione:'rivelato',quando:new Date().toISOString(),chi:'presidente@esempio.it'}],error:null};
   return{data:null,error:null}}};},[role==='socio-attesa'?'socio-attesa':role,[D(1),D(3),D(10),D(40),D(2),D(5)]]);
 await p.evaluate(()=>go('giocatori'));await p.waitForTimeout(1500);return p}
(async()=>{const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
 let p=await page(b,'socio');await p.click('[data-cmt="suggerimenti"]');await p.waitForTimeout(500);await p.fill('#sgtxt','Una serata al mese per chi vuole provare giochi nuovi.');await p.screenshot({path:OUT+'1-tab-idee-socio.png'});
 p=await page(b,'socio-attesa');await p.click('[data-cmt="suggerimenti"]');await p.waitForTimeout(500);await p.screenshot({path:OUT+'2-tab-idee-socio-con-suggerimento-attivo.png'});
 p=await page(b,'mod');await p.screenshot({path:OUT+'3-barra-tab-staff-con-pallino.png',clip:{x:0,y:0,width:360,height:260}});await p.click('[data-cmt="suggerimenti"]');await p.waitForTimeout(500);await p.screenshot({path:OUT+'4-tab-idee-staff-scheda.png'});
 await p.click('#sgcard');await p.waitForTimeout(500);await p.screenshot({path:OUT+'5-finestra-staff-moderatore.png'});
 await p.fill('#sgq','cooperativ');await p.waitForTimeout(300);await p.screenshot({path:OUT+'6-finestra-staff-ricerca.png'});
 p=await page(b,'super',900);await p.click('[data-cmt="suggerimenti"]');await p.waitForTimeout(400);await p.click('#sgcard');await p.waitForTimeout(500);await p.selectOption('#sgnasc','tutti');await p.waitForTimeout(300);await p.screenshot({path:OUT+'7-finestra-superadmin.png'});
 await p.evaluate(()=>{const l=document.getElementById('sgov').querySelector('.sgbody,.sgl,#sgl');(document.getElementById('sglogd')||l).scrollIntoView()});await p.click('#sglogd summary').catch(()=>{});await p.waitForTimeout(500);await p.screenshot({path:OUT+'8-finestra-superadmin-registro.png'});
 // evento: modale con «Gestisci prenotazioni» e pannello
 p=await page(b,'mod',900);const m=await p.evaluate(async()=>{const e={id:'e1',titolo:'Serata Torneo di Natale',inizio:new Date(Date.now()+3*864e5).toISOString(),chiusura:new Date(Date.now()+2*864e5).toISOString(),posti:12,max_ospiti:2,quota:5,quota_ospiti:8,luogo:'Sede PerGioco'};
  EV.info=async()=>({nomi:[],ospiti_staff:0});window._e=e;await evDetail(e,null,{nomi:[],ospiti_staff:0});await new Promise(r=>setTimeout(r,500));const a=document.getElementById('evpr'),c=document.getElementById('evedit');const ra=a.getBoundingClientRect(),rc=c.getBoundingClientRect();a.scrollIntoView();return{a:[ra.x,ra.y,ra.width,ra.height],c:[rc.x,rc.y,rc.width,rc.height],lab:a.textContent.trim(),sw:a.scrollWidth<=a.clientWidth+1}});
 console.log('bottone',JSON.stringify(m));await p.waitForTimeout(300);await p.screenshot({path:OUT+'9-evento-modale-gestisci-prenotazioni.png'});
 await p.evaluate(()=>{EV.prenotati=async()=>[{id:'p1',evento_id:'e1',member_id:'m2',stato:'confermata',presente:false,created_at:new Date().toISOString(),ospiti_nomi:['Luca Bianchi']}];EV.ospitiStaff=async()=>[{id:'o1',nome:'Paolo Verdi',inserito_member:'m3',inserito_nome:'Marta Moderatrice',stato:'confermata',presente:false,creato_il:new Date().toISOString()}];document.getElementById('evpr').click()});await p.waitForTimeout(900);await p.screenshot({path:OUT+'10-pannello-gestisci-prenotazioni.png'});
 await b.close();console.log('ok')})();
