// node tests/v41.26.5-ospiti-evento.test.js — Eventi: «Ospiti per socio» (0–10) e «Quota non soci»: modulo, prenotazione con più ospiti, costi, elenco staff, CSV, XSS, migrazione
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');const fs=require('fs');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const W=ms=>new Promise(r=>setTimeout(r,ms));
const seed=async(p,o)=>{
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  await p.goto('http://localhost:'+P(8799)+'/');
  await p.waitForTimeout(900);
  await p.evaluate(o=>{
    document.body.classList.remove('gate');localStorage.clear();sessionStorage.clear();
    const staff=!!o.staff;admin=staff;localStorage.setItem('pergioco-mode',staff?'admin':'socio');
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'Rossi',active:true,userId:'u2'}];
    const iso=h=>new Date(Date.now()+h*36e5).toISOString();
    window._EVS=(o.ev||[]).map(e=>Object.assign({id:'e1',titolo:'Cena sociale',descrizione:null,luogo:null,immagine:null,inizio:iso(72),chiusura:iso(48),posti:20,solo_soci:false,torneo:false,annullato:false,quota:null,caparra:null,quota_ospiti:null,max_ospiti:0},e));
    window._PREN=o.pren||[];window._saved=[];window._rpc=[];window._csv=[];
    DB.games=async()=>[];DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];
    const res=d=>Promise.resolve({data:d,error:null});
    const q=t=>{const d=()=>t==='eventi'?window._EVS:t==='evento_pren'?window._PREN:[];const r={select:()=>r,eq:()=>r,order:()=>res(d()),then:f=>f({data:d(),error:null}),
      update:x=>{window._saved.push(['update',x]);return{eq:()=>Promise.resolve({error:null})}},insert:x=>{window._saved.push(['insert',x]);return Promise.resolve({error:null})}};return r};
    const client={rpc:async(fn,a)=>{window._rpc.push([fn,a]);if(fn==='evento_prenota')return{data:o.stato||'confermata',error:null};if(fn==='evento_info')return{data:{occupati:0,attesa:0,presenti:0,nomi:o.nomi||[]},error:null};return{data:null,error:null}},
      from:q,storage:{from:()=>({createSignedUrls:async()=>({data:[],error:null})})}};
    const R=DB.remote||{};R.user=async()=>({id:'u1',email:'socio@example.com'});R.isAdmin=async()=>staff;R.modCached=false;R.adminCached=staff;R.client=client;
    DB.remote=R;DB.status='online';
    URL.createObjectURL=b=>{window._csv.push(b);return'blob:x'};HTMLAnchorElement.prototype.click=function(){};
  },o);
  await p.waitForTimeout(300);
};
const text=p=>p.evaluate(()=>[...document.querySelectorAll('dialog,.panel,[role=dialog]')].map(x=>x.innerText).join('\n')||document.body.innerText);
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async()=>{const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:390,height:844},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();p.on('pageerror',e=>errs.push(e.message));p.on('dialog',d=>d.dismiss());return p};
  let p,t;

  // --- Funzioni pure: limiti, costi, compatibilità con i dati vecchi
  p=await ctx();await seed(p,{ev:[]});
  const u=await p.evaluate(()=>({
    m0:maxOsp({max_ospiti:0}),m3:maxOsp({max_ospiti:3}),m99:maxOsp({max_ospiti:99}),mneg:maxOsp({max_ospiti:-2}),vecchioSi:maxOsp({ospiti:true}),vecchioNo:maxOsp({ospiti:false}),
    c1:evCosto({quota:5,quota_ospiti:8,max_ospiti:2}),c2:evCosto({quota:5,quota_ospiti:null,max_ospiti:2}),c3:evCosto({quota:5,quota_ospiti:5,max_ospiti:2}),
    c4:evCosto({quota:5,quota_ospiti:8,max_ospiti:0}),c5:evCosto({quota:null,quota_ospiti:8,max_ospiti:1}),c6:evCosto({quota:5,quota_ospiti:0,max_ospiti:1,caparra:3}),c7:evCosto({}),
    d:dovuto({quota:5,quota_ospiti:8,max_ospiti:2},2),d2:dovuto({quota:5,max_ospiti:2},2),nv:nOsp({ospite:'Mario'}),nn:nOsp({ospiti_nomi:['a','b']}),n0:nOsp({})}));
  chk(u.m0===0&&u.m3===3&&u.m99===10&&u.mneg===0,'maxOsp: 0, 3, tetto 10, mai negativo');
  chk(u.vecchioSi===1&&u.vecchioNo===0,'evento vecchio (solo «ospiti» sì/no): 1 o 0 ospiti');
  chk(/Soci € 5,00 · Non soci € 8,00/.test(u.c1),'costo con quota non soci: «Soci € 5,00 · Non soci € 8,00» ('+u.c1+')');
  chk(/€ 5,00/.test(u.c2)&&!/Non soci/.test(u.c2),'senza quota non soci: solo la quota ('+u.c2+')');
  chk(!/Non soci/.test(u.c3)&&!/Non soci/.test(u.c4),'quota non soci uguale, o senza ospiti: nessuna distinzione');
  chk(/Soci gratis · Non soci € 8,00/.test(u.c5),'soci gratis e non soci a pagamento ('+u.c5+')');
  chk(/Soci € 5,00 · Non soci gratis · caparra € 3,00/.test(u.c6),'non soci gratis + caparra ('+u.c6+')');
  chk(u.c7==='Gratuito','senza importi: Gratuito');
  chk(u.d===21&&u.d2===15,'importo atteso: quota + n × quota non soci (21); senza quota non soci come i soci (15)');
  chk(u.nv===1&&u.nn===2&&u.n0===0,'conteggio ospiti: vecchia colonna, nuovo elenco, nessuno');

  // --- Modulo evento (staff)
  p=await ctx();await seed(p,{staff:true,ev:[]});
  await p.evaluate(()=>evForm({}));await W(300);
  const f1=await p.evaluate(()=>{const f=document.getElementById('evf');return{mo:!!f.elements.max_ospiti,vecchia:!!f.elements.ospiti,qo:!!f.elements.quota_ospiti,hid:document.getElementById('evqo').hidden,v:f.elements.max_ospiti.value,lab:f.textContent}});
  chk(f1.mo&&f1.qo&&!f1.vecchia,'modulo: «Ospiti per socio» e «Quota non soci», niente più casella «Ospiti ammessi»');
  chk(f1.hid&&f1.v==='0','quota non soci nascosta con 0 ospiti');
  chk(/Ospiti per socio/.test(f1.lab)&&/Quota non soci/.test(f1.lab)&&/Quota soci/.test(f1.lab),'etichette in italiano');
  await p.evaluate(()=>{const m=document.getElementById('evf').elements.max_ospiti;m.value='2';m.dispatchEvent(new Event('input',{bubbles:true}))});
  chk(await p.evaluate(()=>!document.getElementById('evqo').hidden),'con 2 ospiti compare la quota non soci');
  // valore fuori limite: non salva
  await p.evaluate(()=>{const f=document.getElementById('evf');f.elements.titolo.value='Prova';f.elements.max_ospiti.value='11';f.requestSubmit()});await W(500);
  chk(await p.evaluate(()=>window._saved.length===0),'11 ospiti: il modulo non salva');
  await p.evaluate(()=>{document.querySelectorAll('dialog[open] button, .modal button').forEach(x=>{if(/ok|chiudi|annulla/i.test(x.textContent)&&!x.closest('#evf'))x.click()})});
  await p.evaluate(()=>{const f=document.getElementById('evf');f.elements.max_ospiti.value='-1';f.requestSubmit()});await W(500);
  chk(await p.evaluate(()=>window._saved.length===0),'-1 ospiti: non salva');
  await p.evaluate(()=>{const f=document.getElementById('evf');f.elements.max_ospiti.value='abc';f.requestSubmit()});await W(500);
  chk(await p.evaluate(()=>window._saved.length===0),'testo al posto del numero: non salva');
  await p.evaluate(()=>{const f=document.getElementById('evf');f.elements.max_ospiti.value='3';f.elements.quota.value='5';f.elements.quota_ospiti.value='8,50';
    const d=n=>{const t=new Date(Date.now()+864e5*n);return t};
    f.requestSubmit()});await W(700);
  const sv=await p.evaluate(()=>window._saved.slice());
  // le date del modulo dipendono dal selettore: se il modulo non le ha riempite, il salvataggio si ferma prima. Le impostiamo e riproviamo.
  if(!sv.length){await p.evaluate(()=>{const z=n=>String(n).padStart(2,'0'),dt=h=>{const x=new Date(Date.now()+h*36e5);return x.getFullYear()+'-'+z(x.getMonth()+1)+'-'+z(x.getDate())+'T'+z(x.getHours())+':'+z(x.getMinutes())};
    window.dateTime24Val=id=>id==='ev-inizio'?dt(96):dt(72);document.getElementById('evf').requestSubmit()});await W(700)}
  const sv2=await p.evaluate(()=>window._saved.slice());
  const pl=sv2.length?sv2[0][1]:{};
  chk(sv2.length===1&&pl.max_ospiti===3&&pl.quota_ospiti===8.5&&pl.quota===5,'salvataggio: 3 ospiti, quota non soci 8,50, quota soci 5 ('+JSON.stringify([pl.max_ospiti,pl.quota_ospiti,pl.quota])+')');
  chk(!('ospiti' in pl),'il vecchio campo «ospiti» non viene più inviato');
  // 0 ospiti: la quota non soci non viene salvata
  await p.evaluate(()=>{window._saved.length=0;const f=document.getElementById('evf');if(!f)return;});
  p=await ctx();await seed(p,{staff:true,ev:[{id:'e9',max_ospiti:2,quota:5,quota_ospiti:8}]});
  await p.evaluate(()=>evForm(window._EVS[0]));await W(300);
  const f2=await p.evaluate(()=>{const f=document.getElementById('evf');return{mo:f.elements.max_ospiti.value,qo:f.elements.quota_ospiti.value,hid:document.getElementById('evqo').hidden}});
  chk(f2.mo==='2'&&f2.qo==='8'&&!f2.hid,'modifica: i valori esistenti sono precompilati');
  await p.evaluate(()=>{const z=x=>String(x).padStart(2,'0'),dt=h=>{const x=new Date(Date.now()+h*36e5);return x.getFullYear()+'-'+z(x.getMonth()+1)+'-'+z(x.getDate())+'T'+z(x.getHours())+':'+z(x.getMinutes())};
    window.dateTime24Val=id=>id==='ev-inizio'?dt(96):dt(72);const f=document.getElementById('evf');f.elements.max_ospiti.value='0';f.requestSubmit()});await W(700);
  const pl0=await p.evaluate(()=>window._saved[0]&&window._saved[0][1]);
  chk(pl0&&pl0.max_ospiti===0&&pl0.quota_ospiti===null&&pl0.id==='e9','con 0 ospiti la quota non soci viene azzerata nel salvataggio');
  p=await ctx();await seed(p,{staff:true,ev:[{id:'e8',ospiti:true,max_ospiti:undefined}]});
  await p.evaluate(()=>{delete window._EVS[0].max_ospiti;evForm(window._EVS[0])});await W(300);
  chk(await p.evaluate(()=>document.getElementById('evf').elements.max_ospiti.value==='1'),'evento vecchio con «ospiti» sì: il modulo propone 1');

  // --- Prenotazione (socio)
  p=await ctx();await seed(p,{ev:[{max_ospiti:0}]});
  await p.evaluate(()=>evDetail(window._EVS[0],null,{occupati:0,attesa:0,presenti:0,nomi:[]}));await W(400);
  chk(await p.evaluate(()=>!document.getElementById('evgw')&&!!document.getElementById('evbook')),'0 ospiti: nessun campo ospiti, resta «Prenota»');
  await p.evaluate(()=>document.getElementById('evbook').click());await W(500);
  chk(await p.evaluate(()=>{const c=window._rpc.find(x=>x[0]==='evento_prenota');return c&&Array.isArray(c[1].p_ospiti)&&c[1].p_ospiti.length===0}),'prenotazione senza ospiti: elenco vuoto');

  p=await ctx();await seed(p,{ev:[{max_ospiti:2,quota:5,quota_ospiti:8}]});
  await p.evaluate(()=>evDetail(window._EVS[0],null,{occupati:0,attesa:0,presenti:0,nomi:[]}));await W(400);
  const d1=await p.evaluate(()=>({gw:!!document.getElementById('evgw'),add:document.querySelector('.evgadd').textContent,box:document.querySelector('.lwarn')?document.querySelector('.lwarn').innerText:'',tag:document.body.innerText}));
  chk(d1.gw&&/Porto un ospite \(fino a 2\)/.test(d1.add),'2 ospiti ammessi: pulsante «Porto un ospite (fino a 2)»');
  chk(/Quota non soci/.test(d1.box)&&/€ 8,00/.test(d1.box)&&/Quota soci/.test(d1.box),'riquadro quota: cita la quota non soci');
  chk(/fino a 2 per socio/.test(d1.tag),'etichetta «Ospiti ammessi (fino a 2 per socio)»');
  await p.evaluate(()=>{document.querySelector('.evgadd').click()});await p.evaluate(()=>{document.querySelector('.evgadd').click()});
  const d2=await p.evaluate(()=>({n:document.querySelectorAll('.evgn').length,hid:document.querySelector('.evgadd').hidden,ml:document.querySelector('.evgn').maxLength,tot:document.querySelector('.evgtot').innerText,al:document.querySelector('.evgn').getAttribute('aria-label')}));
  chk(d2.n===2&&d2.hid,'si arriva a 2 campi e il pulsante sparisce (limite)');
  chk(d2.ml===80,'nome ospite: massimo 80 caratteri');
  chk(/€ 21,00/.test(d2.tot),'totale previsto con 2 ospiti: € 21,00 ('+d2.tot.slice(0,70)+')');
  chk(/Nome dell'ospite 1/.test(d2.al),'etichetta accessibile sul campo');
  await p.evaluate(()=>{document.querySelector('.evgx').click()});
  chk(await p.evaluate(()=>document.querySelectorAll('.evgn').length===1&&!document.querySelector('.evgadd').hidden),'«Togli» rimuove un campo e il pulsante torna');
  // nome vuoto: nessuna chiamata
  await p.evaluate(()=>document.getElementById('evbook').click());await W(400);
  chk(await p.evaluate(()=>!window._rpc.some(x=>x[0]==='evento_prenota')),'campo ospite vuoto: nessuna prenotazione inviata');
  await p.evaluate(()=>{document.querySelector('.evgadd').click()});
  await p.evaluate(()=>{const i=document.querySelectorAll('.evgn');i[0].value='  Anna   Verdi ';i[1].value='<img src=x onerror=window.__xss=1>'});
  await p.evaluate(()=>document.getElementById('evbook').click());await W(700);
  const call=await p.evaluate(()=>window._rpc.find(x=>x[0]==='evento_prenota'));
  chk(call&&call[1].p_ospiti.length===2&&call[1].p_ospiti[0]==='Anna Verdi'&&/^<img/.test(call[1].p_ospiti[1]),'RPC con i due nomi puliti (spazi), il testo con tag passa come semplice testo');
  chk(await p.evaluate(()=>!window.__xss&&!document.querySelector('img[src="x"]')),'nessun HTML eseguito dai nomi');
  chk(call&&call[1].p_evento==='e1'&&!('p_ospite' in call[1]),'si usa il nuovo parametro p_ospiti');

  // evento vecchio (solo «ospiti» sì): un campo ospite
  p=await ctx();await seed(p,{ev:[{ospiti:true}]});
  await p.evaluate(()=>{delete window._EVS[0].max_ospiti;evDetail(window._EVS[0],null,{occupati:0,attesa:0,presenti:0,nomi:[]})});await W(400);
  chk(await p.evaluate(()=>/fino a 1/.test(document.querySelector('.evgadd').textContent)),'evento vecchio: al massimo 1 ospite');

  // la tua prenotazione + elenco partecipanti
  p=await ctx();await seed(p,{ev:[{max_ospiti:3}],nomi:[{member_id:'m2',ospite:true,n_ospiti:2},{member_id:'m1',ospite:false,n_ospiti:0}]});
  await p.evaluate(()=>evDetail(window._EVS[0],{id:'p1',stato:'confermata',ospiti_nomi:['Anna','<b>Bob</b>']},{occupati:5,attesa:0,presenti:0,nomi:[{member_id:'m2',ospite:true,n_ospiti:2},{member_id:'m1',ospite:false,n_ospiti:0}]}));await W(400);
  const d3=await p.evaluate(()=>({t:document.body.innerText,b:document.querySelectorAll('b').length,html:document.body.innerHTML.includes('<b>Bob</b>')}));
  chk(/con Anna, <b>Bob<\/b>/.test(d3.t)&&!d3.html,'la tua prenotazione elenca i nomi come testo');
  await p.evaluate(()=>{document.querySelector('details summary').click()});
  chk(await p.evaluate(()=>/\+2 ospiti/.test(document.body.innerText)&&!/\+0/.test(document.body.innerText)),'elenco partecipanti: «+2 ospiti», nessun nome degli ospiti');
  chk(await p.evaluate(()=>!document.getElementById('evgw')),'già prenotato: niente nuovi campi ospiti');

  // --- Elenco staff
  const pren=[{id:'p1',evento_id:'e1',user_id:'u2',member_id:'m2',stato:'in_attesa_conferma',presente:false,created_at:new Date().toISOString(),ospiti_nomi:['Anna Verdi','=cmd|x','<img src=x onerror=window.__x2=1>'],ospite:'Anna Verdi'},
              {id:'p2',evento_id:'e1',user_id:'u1',member_id:'m1',stato:'confermata',presente:true,caparra_importo:5,caparra_da:'a@b.it',caparra_at:new Date().toISOString(),created_at:new Date().toISOString(),ospiti_nomi:[],ospite:null},
              {id:'p3',evento_id:'e1',user_id:'u3',member_id:null,stato:'confermata',presente:true,created_at:new Date().toISOString(),ospite:'Vecchio Ospite'}];
  p=await ctx();await seed(p,{staff:true,ev:[{max_ospiti:3,quota:5,quota_ospiti:8,posti:20}],pren});
  await p.evaluate(()=>evStaff(window._EVS[0]));await W(700);
  const s1=await p.evaluate(()=>({t:document.body.innerText,x:!!window.__x2,img:!!document.querySelector('img[src="x"]')}));
  chk(/\+ 3 ospiti: Anna Verdi, =cmd\|x, <img src=x/.test(s1.t),'staff: i nomi degli ospiti e il loro numero');
  chk(/\+ 1 ospite: Vecchio Ospite/.test(s1.t),'staff: prenotazione vecchia con il solo campo «ospite»');
  chk(/importo atteso € 29,00 \(quota \+ 3 × € 8,00\)/.test(s1.t),'staff: importo atteso 5 + 3×8 = 29 ('+(s1.t.match(/importo atteso[^\n]*/)||[''])[0]+')');
  chk(/importo atteso € 5,00/.test(s1.t),'staff: senza ospiti importo atteso = quota');
  chk(!s1.x&&!s1.img,'staff: nessun HTML eseguito');
  const occ=(s1.t.match(/(\d+)\/20 posti occupati · (\d+) presenti/)||[]);
  chk(+occ[1]===7&&+occ[2]===3,'staff: occupati 7 (1+3 ospiti, 1, 1+1) e presenti 3 (1, 1+1) con gli ospiti ('+occ[1]+', '+occ[2]+')');
  // CSV
  await p.evaluate(()=>document.getElementById('evcsv').click());await W(300);
  const csv=await p.evaluate(async()=>window._csv.length?await window._csv[0].text():'');
  chk(/"Nome";"Ospiti";"N\. ospiti";"Importo atteso";"Stato"/.test(csv),'CSV: colonne Ospiti, N. ospiti, Importo atteso');
  chk(/"Anna Verdi, '=cmd\|x, <img src=x onerror=window\.__x2=1>";"3";"29,00"/.test(csv)||/"Anna Verdi, =cmd\|x/.test(csv),'CSV: nomi uniti e numero ospiti ('+(csv.split('\n')[1]||'').slice(0,90)+')');
  chk(/"Vecchio Ospite";"1";"13,00"/.test(csv),'CSV: prenotazione vecchia = 1 ospite, 5+8=13');
  // senza quota non soci: niente colonna importo
  p=await ctx();await seed(p,{staff:true,ev:[{max_ospiti:2,quota:5,posti:20}],pren});
  await p.evaluate(()=>evStaff(window._EVS[0]));await W(600);
  chk(await p.evaluate(()=>!/importo atteso/.test(document.body.innerText)),'senza quota non soci: nessun «importo atteso»');
  await p.evaluate(()=>document.getElementById('evcsv').click());await W(300);
  const csv2=await p.evaluate(async()=>await window._csv[0].text());
  chk(!/Importo atteso/.test(csv2)&&/"N\. ospiti"/.test(csv2),'CSV senza quota non soci: niente colonna importo');
  // Agenda/scheda evento
  p=await ctx();await seed(p,{ev:[{max_ospiti:2,quota:5,quota_ospiti:8}]});
  await p.evaluate(()=>go('eventi'));await W(1200);
  chk(await p.evaluate(()=>/Soci € 5,00 · Non soci € 8,00/.test(document.querySelector('.evc').innerText)),'scheda in elenco: «Soci € 5,00 · Non soci € 8,00»');

  // --- Codice e migrazione: controlli sul testo
  const ev=fs.readFileSync('eventi.js','utf8'),mg=fs.readFileSync('supabase/migrate-v41.26.5.sql','utf8');
  const noc=ev.replace(/\/\/.*$/gm,'');
  chk(!/\bclub\b|ludoteca/i.test(noc.replace(/ludoteca/g,'')),'testi: mai «club»');
  chk(!/name="ospiti"/.test(ev),'modulo: la vecchia casella è stata tolta');
  const ui=noc.match(/function ospitiUI[\s\S]*?function evForm/)[0];
  chk(!/innerHTML|insertAdjacentHTML|outerHTML/.test(ui),'campi ospiti: nessun HTML, solo DOM/textContent');
  chk(/add column if not exists quota_ospiti/.test(mg)&&/max_ospiti int not null default 0/.test(mg)&&/ospiti_nomi text\[\] not null default/.test(mg),'migrazione: colonne nuove');
  chk(/max_ospiti between 0 and 10/.test(mg)&&/quota_ospiti <= 10000/.test(mg)&&/ev_nomi_ok\(ospiti_nomi\)/.test(mg),'migrazione: vincoli 0–10, 0–10000, nomi ≤ 80');
  chk(/set max_ospiti = case when ospiti then 1 else 0 end/.test(mg)&&/array\[btrim\(ospite\)\]/.test(mg),'migrazione: dati vecchi (ospiti sì→1, no→0; ospite→elenco)');
  chk(/if not exists \(select 1 from information_schema\.columns[\s\S]*max_ospiti/.test(mg)&&/drop trigger if exists eventi_ospiti_sync/.test(mg)&&/create or replace function public\.evento_prenota/.test(mg),'migrazione: idempotente');
  const fn=mg.match(/create or replace function public\.evento_prenota\(p_evento uuid, p_ospiti[\s\S]*?end \$\$;/)[0];
  chk(/security definer set search_path = public/.test(fn)&&/require_privacy_ok\(\)/.test(fn)&&/auth\.uid\(\) is null/.test(fn),'RPC: SECURITY DEFINER, search_path fisso, privacy e accesso richiesti');
  chk(/n > ev\.max_ospiti/.test(fn)&&/1 \+ n > ev\.posti/.test(fn)&&/ev_occupati\(p_evento\) \+ 1 \+ n > ev\.posti/.test(fn),'RPC: limite ospiti, capienza e lista d\'attesa con gli ospiti');
  chk(/revoke all on function public\.evento_prenota\(uuid, text\[\]\) from public, anon;/.test(mg)&&/grant execute on function public\.evento_prenota\(uuid, text\[\]\) to authenticated, service_role;/.test(mg)&&!/to anon/.test(mg),'RPC: solo authenticated, anon revocato');
  chk(/'n_ospiti', cardinality\(p\.ospiti_nomi\)/.test(mg)&&!/'ospiti_nomi'/.test(mg.match(/function public\.evento_info[\s\S]*$/)[0]),'evento_info: solo il numero di ospiti, mai i nomi');
  chk(!errs.length,'nessun errore JS: '+errs.slice(0,2));
  await b.close();
  console.log(`v41.26.5 ospiti evento: ${ok}/${n}`);process.exit(ok===n?0:1);
})();
