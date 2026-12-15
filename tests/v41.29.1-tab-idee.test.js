// node tests/v41.29.1-tab-idee.test.js — v41.29.1: suggerimenti nel tab «Idee» della Community (socio: modulo; staff: scheda + finestra con filtri).
// Playwright con dati finti e RPC simulate (nessuna rete). Il filtro puro (SG41.filtra) è provato anche in pagina.
const P=n=>n+(+process.env.PGT_BASE||0);const pw=require('playwright-core');const {read,APP_VERSION,swCache,hasAsset}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
chk(/^41\.(29\.[1-9]|29\.\d{2}|[3-9]\d)/.test(APP_VERSION),'APP_VERSION 41.29.1+ ('+APP_VERSION+')');chk(swCache(),'cache SW allineata');chk(hasAsset('community.js')&&hasAsset('suggerimenti.js')&&hasAsset('eventi.js')&&hasAsset('styles.css'),'asset con ?v=');
const NOTA="Nessuna idea è troppo piccola! Il tuo suggerimento arriva allo staff senza il tuo nome. Solo il responsabile dell'app può risalire a chi l'ha scritto, e solo se il messaggio contiene offese.";
chk(/data-cmt=.suggerimenti./.test(read('community.js'))&&/idee:'Idee'/.test(read('community.js')),'community.js: tab «Idee» accanto a Sondaggi');
chk(!/views\.giocatori/.test(read('suggerimenti.js')),'suggerimenti.js non è più appeso in fondo alla pagina');
chk(/class="p evfull" id="evpr"/.test(read('eventi.js'))&&/class="s evfull" id="evedit"/.test(read('eventi.js')),'«Gestisci prenotazioni» e «Modifica» ognuno a tutta larghezza (360 px)');
const ROLES={socio:{staff:false,sup:false},mod:{staff:true,sup:false},super:{staff:true,sup:true}};
const now=Date.now(),D=d=>new Date(now-d*864e5).toISOString();
async function setup(b,role,w){const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:w||360,height:780},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();p.on('pageerror',e=>console.log('ERR',e.message));
 await p.route(/supabase|jsdelivr/,r=>r.abort());await p.goto('http://localhost:'+P(8799)+'/');await p.waitForTimeout(1200);
 await p.evaluate(([role,R,D1])=>{document.body.classList.remove('gate');localStorage.clear();admin=R.staff;localStorage.setItem('pergioco-mode',R.staff?'admin':'socio');
  const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'}];DB.games=async()=>[];DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];DB.legacyNames=async()=>[];DB.status='online';const Rm=DB.remote||{};Rm.user=async()=>({id:'u1'});Rm.isAdmin=async()=>R.staff;DB.remote=Rm;
  const L=[{id:'a1',testo:'Si potrebbe fare una serata dedicata ai giochi cooperativi?',stato:'nuovo',creato_il:D1[0]},{id:'a2',testo:'Più sedie al tavolo grande, quando siamo in sei si sta stretti.',stato:'valutazione',creato_il:D1[1]},{id:'a3',testo:'Un angolo con i giochi per principianti <img src=x onerror=alert(1)>',stato:'fatto',creato_il:D1[2]},{id:'a4',testo:'Idea già scartata sul torneo',stato:'scartato',creato_il:D1[3]},{id:'a5',testo:'Altro gioco cooperativo da comprare',stato:'nuovo',creato_il:D1[4]},{id:'a6',testo:'messaggio offensivo da nascondere',stato:'nuovo',nascosto:true,creato_il:D1[5]}];
  window._rpc=[];window._L=L;
  window.CP_CLIENT={rpc:async(n,a)=>{window._rpc.push([n,a]);
   if(n==='des_lista')return{data:{me:'m1',staff:R.staff,periodo:null,ultimo:null,desideri:[],scout:[]},error:null};
   if(n==='suggerimenti_miei')return{data:{puo_inviare:true,ultimo:null},error:null};
   if(n==='suggerimenti_staff'){if(!R.staff)return{data:null,error:{message:'Solo admin o moderatori'}};return{data:{superadmin:R.sup,lista:JSON.parse(JSON.stringify(L.filter(x=>R.sup||!x.nascosto))).map(x=>{if(!R.sup)delete x.nascosto;return x})},error:null}}
   if(n==='suggerimento_stato'){const x=L.find(y=>y.id===a.p_id);x.stato=a.p_stato;return{data:null,error:null}}
   if(n==='suggerimento_nascondi'){const x=L.find(y=>y.id===a.p_id);x.nascosto=a.p_nascosto;return{data:null,error:null}}
   if(n==='suggerimento_rivela')return{data:{member_id:'m1',nome:'Giulia Rossi',soprannome:'Giu',email:'g@esempio.test'},error:null};
   if(n==='suggerimenti_log_lista')return{data:[{suggerimento_id:'a6',azione:'rivelato',quando:new Date().toISOString(),chi:'presidente@esempio.test'}],error:null};
   return{data:null,error:null}}};},[role,ROLES[role],[D(1),D(3),D(10),D(40),D(2),D(5)]]);
 await p.evaluate(()=>go('giocatori'));await p.waitForTimeout(1500);return p}
const calls=(p,n)=>p.evaluate(n=>window._rpc.filter(c=>c[0]===n),n);
(async()=>{const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
 // ---- filtro puro
 {const p=await setup(b,'super');
  const r=await p.evaluate(([now,D1])=>{const L=[{id:'1',testo:'Più sedie al tavolo',stato:'nuovo',creato_il:D1[0]},{id:'2',testo:'Giochi cooperativi',stato:'fatto',creato_il:D1[1]},{id:'3',testo:'Torneo di Natale',stato:'nuovo',creato_il:D1[2],nascosto:true}];const F=o=>Object.assign({q:'',st:'tutti',per:'tutti',ord:'nuovi',nasc:'visibili'},o);const f=(o,s)=>SG41.filtra(L,F(o),s,now).map(x=>x.id).join();
   return{q1:f({q:'PIU sedie'}),q2:f({q:'cooperativi giochi'}),q3:f({q:'xyz'}),st:f({st:'nuovo'}),per:f({per:'7'}),ord:f({ord:'vecchi'}),nasc:f({},true),nasc2:f({nasc:'nascosti'},true),nasc3:f({nasc:'tutti'},true),socio:f({nasc:'tutti'},false)}},[now,[D(1),D(3),D(30)]]);
  chk(r.q1==='1','ricerca senza accenti né maiuscole («PIU sedie»)');chk(r.q2==='2','ricerca con più parole in qualunque ordine');chk(r.q3==='','ricerca senza risultati');
  chk(r.st==='1','filtro per stato');chk(r.per==='1,2','filtro per periodo (ultimi 7 giorni)');chk(r.ord==='2,1','ordine dal più vecchio');
  chk(r.nasc==='1,2'&&r.nasc2==='3'&&r.nasc3==='1,2,3','superadmin: filtro dei nascosti');chk(r.socio==='1,2','chi non è superadmin non vede mai i nascosti');await p.context().close()}
 // ---- socio
 {const p=await setup(b,'socio');
  const tabs=await p.$$eval('.cmseg [data-cmt]',a=>a.map(x=>x.dataset.cmt));chk(tabs[tabs.length-1]==='suggerimenti','il tab è l\'ultimo della fila ('+tabs.join(',')+')');
  chk((await p.textContent('[data-cmt="suggerimenti"]')).trim().endsWith('Idee'),'etichetta «Idee»');chk(!(await p.$('[data-cmt="suggerimenti"] .cmbadge')),'il socio non vede il pallino');
  chk(await p.isHidden('#sgw'),'#sgw nascosto finché non si apre il tab');
  await p.click('[data-cmt="suggerimenti"]');await p.waitForTimeout(500);
  chk(await p.isVisible('#sgw')&&await p.isVisible('#sgtxt'),'tab aperto: modulo visibile');chk(!(await p.$('#sgcard'))&&!(await p.$('#sgov')),'il socio non vede scheda né finestra staff');
  chk((await p.textContent('#sgnota')).trim()===NOTA,'testo approvato sotto il riquadro');chk((await p.getAttribute('#sgtxt','maxlength'))==='1000','maxlength 1000');
  await p.fill('#sgtxt','Una <b>nuova</b> idea');await p.click('#sginvia');await p.waitForTimeout(500);
  const c=await calls(p,'suggerimento_invia');chk(c.length===1&&c[0][1].p_testo==='Una <b>nuova</b> idea','invio: RPC con il testo');
  chk((await p.evaluate(()=>localStorage.getItem('pergioco-community-tab')))==='suggerimenti','il tab scelto viene ricordato');
  const ov=await p.evaluate(()=>{const s=document.querySelector('.cmseg');return s.scrollWidth<=s.clientWidth+1});chk(ov,'socio 360px: la fila dei tab non esce dallo schermo');await p.context().close()}
 // ---- moderatore
 {const p=await setup(b,'mod');
  const bd=await p.textContent('[data-cmt="suggerimenti"] .cmbadge').catch(()=>null);chk(bd==='2','badge sul tab = suggerimenti nuovi non nascosti (2): '+bd);
  const fit=await p.evaluate(()=>{const s=document.querySelector('.cmseg');return {sw:s.scrollWidth,cw:s.clientWidth,n:s.querySelectorAll('[data-cmt]').length,h:[...s.querySelectorAll('button')].map(x=>x.getBoundingClientRect().height)}});
  chk(fit.sw<=fit.cw+1,'staff 360px, '+fit.n+' tab: nessuno esce dallo schermo ('+fit.sw+'/'+fit.cw+')');
  await p.click('[data-cmt="suggerimenti"]');await p.waitForTimeout(500);
  chk(await p.isVisible('#sgcard')&&(await p.textContent('#sgcard .n')).trim()==='2'&&/da valutare/.test(await p.textContent('#sgcard')),'staff: scheda con «2 da valutare»');
  chk(!(await p.$('#sgtxt'))&&!(await p.$('#sgov')),'staff: nel tab né modulo né elenco');
  await p.click('#sgcard');await p.waitForTimeout(400);
  const box=await p.evaluate(()=>{const r=document.getElementById('sgov').getBoundingClientRect();return [r.x,r.y,r.width,r.height,innerWidth,innerHeight]});chk(box[0]===0&&box[1]===0&&box[2]===box[4]&&box[3]===box[5],'la finestra occupa tutto lo schermo');
  chk((await p.$$('#sgl .sgrow')).length===5,'5 suggerimenti visibili (il nascosto no)');chk(!/<img/.test(await p.innerHTML('#sgl'))&&/&lt;img/.test(await p.innerHTML('#sgl')),'XSS escapato');
  chk(!(await p.$('#sgnasc'))&&!(await p.$('[data-sgh]'))&&!(await p.$('#sglogd')),'moderatore: niente filtro nascosti, Nascondi, registro');
  const html=await p.innerHTML('#sgov');chk(!/autore|e-?mail|@/i.test(html.replace(/aria-label="Cerca nei suggerimenti"/,'')),'nessun autore nella finestra dello staff');
  const sels=await p.evaluate(()=>[...document.querySelectorAll('.sgsel')].map(s=>[s.scrollWidth<=s.clientWidth+1,s.getBoundingClientRect().width,s.parentElement.getBoundingClientRect().width]));chk(sels.every(s=>s[0]&&s[1]>s[2]-30),'tendina dello stato a tutta larghezza, testo non tagliato');
  await p.fill('#sgq','cooperativ');await p.waitForTimeout(200);chk((await p.$$('#sgl .sgrow')).length===2&&/2 risultati/.test(await p.textContent('#sgcnt2')),'ricerca «cooperativ»: 2 risultati');
  await p.fill('#sgq','');await p.click('[data-sgf="valutazione"]');chk((await p.$$('#sgl .sgrow')).length===1,'filtro stato «in valutazione»');await p.click('[data-sgf="tutti"]');
  await p.selectOption('#sgper','7');chk((await p.$$('#sgl .sgrow')).length===3,'periodo ultimi 7 giorni: 3 suggerimenti');await p.selectOption('#sgper','tutti');
  await p.selectOption('#sgord','vecchi');chk(await p.evaluate(()=>document.querySelector('#sgl .sgrow').dataset.sg)==='a4','ordine dal più vecchio: il primo è a4');
  const chips=await p.$$eval('#sgchips button',a=>a.map(x=>x.textContent.trim()));chk(chips.join('|')==='Tutti 5|Nuovi 2|In valutazione 1|Fatti 1|Scartati 1','contatori dei filtri: '+chips.join('|'));
  await p.selectOption('[data-sgst="a1"]','valutazione');await p.waitForTimeout(400);const st=await calls(p,'suggerimento_stato');chk(st.length===1&&st[0][1].p_id==='a1'&&st[0][1].p_stato==='valutazione','cambio stato: RPC corretta');
  await p.keyboard.press('Escape');await p.waitForTimeout(300);chk(!(await p.$('#sgov')),'Esc chiude la finestra');
  chk((await p.textContent('#sgcard .n')).trim()==='1'&&(await p.textContent('[data-cmt="suggerimenti"] .cmbadge')).trim()==='1','alla chiusura scheda e pallino si aggiornano (1)');await p.context().close()}
 // ---- superadmin
 {const p=await setup(b,'super');
  chk((await p.textContent('[data-cmt="suggerimenti"] .cmbadge')).trim()==='2','superadmin: pallino = nuovi non nascosti (2)');
  await p.click('[data-cmt="suggerimenti"]');await p.waitForTimeout(400);await p.click('#sgcard');await p.waitForTimeout(400);
  chk((await p.$$('#sgl .sgrow')).length===5&&!!(await p.$('#sgnasc')),'superadmin: filtro nascosti presente, di default solo i visibili');
  await p.selectOption('#sgnasc','nascosti');await p.waitForTimeout(200);chk((await p.$$('#sgl .sgrow')).length===1&&!!(await p.$('[data-sgr="a6"]'))&&!(await p.$('[data-sgr="a1"]')),'solo nascosti: «Mostra autore» solo sul nascosto');
  chk(!/Giulia/.test(await p.innerHTML('#sgov')),'l\'autore non è visibile prima della rivelazione');
  await p.click('[data-sgr="a6"]');await p.waitForTimeout(300);
  // ask() usa un pannello .mdl
  if(await p.$('.mdl')){const bt=await p.$$('.mdl button');await bt[bt.length-1].click().catch(()=>{});}
  await p.waitForTimeout(500);
  const rv=await calls(p,'suggerimento_rivela');chk(rv.length===1&&rv[0][1].p_id==='a6','rivelazione: RPC chiamata solo per il nascosto');
  chk(/Giulia Rossi/.test(await p.innerHTML('#sgov')),'autore mostrato nella finestra dopo la conferma');
  await p.click('#sglogd summary');await p.waitForTimeout(400);chk((await calls(p,'suggerimenti_log_lista')).length>=1&&/autore rivelato/.test(await p.textContent('#sglogl')),'registro consultazioni dentro la finestra');
  await p.keyboard.press('Escape');await p.waitForTimeout(300);await p.click('#sgcard');await p.waitForTimeout(300);chk(!/Giulia/.test(await p.innerHTML('#sgov')),'chiudendo la finestra l\'autore non resta in memoria');await p.context().close()}
 await b.close();console.log('v41.29.1-tab-idee: '+ok+'/'+n);process.exit(ok===n?0:1)})();
