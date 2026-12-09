// v41.26.4 — «Prossimo evento»: da 7 giorni prima l'app si apre anche su Stasera finché il socio non ha aperto la pagina dell'evento (stato «visto» solo in locale,
// per id evento, lista limitata); pallino sull'icona Agenda per ogni evento futuro non ancora visto. Solo codice: nessuna modifica al database.
// v41.23 — BP-16 «Stasera»: nei giorni con tavoli aperti o un evento, l'app si apre qui.
// Non è una pagina parallela: sotto c'è l'Agenda di oggi (views.serata, stessi dati della striscia «Oggi»); sopra un riquadro con
// «Siediti» (grande), «Apri un tavolo», l'evento del giorno e «Ci sono» a un tocco. Solo textContent: niente HTML con dati.
(()=>{
const T={tit:'Stasera',tav1:'tavolo aperto',tavN:'tavoli aperti',lib1:'posto libero',libN:'posti liberi',pieni:'tutti i tavoli sono pieni',nessuno:'Nessun tavolo ancora: aprilo tu!',
 sit:'Siediti',sitGia:'Sei già seduto',open:'Apri un tavolo',ci:'Ci sono',ciOn:'Ci sei stasera',ciH:'Fai sapere che passi in sede: non ti siedi a nessun tavolo.',
 ci0:'Nessuno ha ancora detto «Ci sono».',ciNum:'Ci sono',ev:PGICO.m('📣 Evento di stasera'),pro:PGICO.m('📣 Prossimo evento'),agN:'Agenda, nuovo evento',agO:'Agenda',scegli:'Scegli il tavolo',chiudi:'Chiudi',
 ok:'Ti sei seduto al tavolo',err:'Non è stato possibile sederti'};
const el=(tag,cls,txt)=>{const e=document.createElement(tag);if(cls)e.className=cls;if(txt!=null)e.textContent=txt;return e};
const oggiD=()=>romeEveningDate();
const evDate=e=>{try{return romeEveningDate(new Date(e.inizio))}catch(x){return''}};
const ora=e=>{try{return new Intl.DateTimeFormat('it-IT',{timeZone:'Europe/Rome',hour:'2-digit',minute:'2-digit'}).format(new Date(e.inizio))}catch(x){return''}};
const online=()=>!!(DB.remote&&DB.status==='online'&&DB.remote.client);
const GIORNI=7,SK='pg-ev-seen',MAXV=60;
const gg=d=>{const m=/^(\d{4})-(\d{2})-(\d{2})$/.exec(d||'');return m?Date.UTC(+m[1],+m[2]-1,+m[3])/864e5:NaN};
const quando=e=>{try{const p=new Intl.DateTimeFormat('it-IT',{timeZone:'Europe/Rome',weekday:'short',day:'numeric',month:'short',hour:'2-digit',minute:'2-digit',hourCycle:'h23'}).formatToParts(new Date(e.inizio));const g=t=>(p.find(x=>x.type===t)||{}).value||'';return g('weekday').replace('.','')+' '+g('day')+' '+g('month').replace('.','')+', '+g('hour')+':'+g('minute')}catch(x){return''}};
// «visto» = il socio ha aperto la pagina dell'evento. Solo localStorage: [[id, inizio in ms], …], senza eventi passati e al massimo MAXV voci.
const seenGet=()=>{try{const a=JSON.parse(localStorage.getItem(SK)||'[]');return Array.isArray(a)?a.filter(x=>Array.isArray(x)&&typeof x[0]==='string'&&x[0]&&x[0].length<=80):[]}catch(x){return[]}};
function seen(e){if(!e||e.id==null)return;const id=String(e.id).slice(0,80),t=Date.parse(e.inizio)||0;
 const a=seenGet().filter(x=>x[0]!==id&&(+x[1]||0)>Date.now()-3*864e5);if(t>Date.now()-3*864e5)a.push([id,t]);
 try{localStorage.setItem(SK,JSON.stringify(a.slice(-MAXV)))}catch(x){}
 paint(false);segBadge()}
let _evc=null;
async function evs(fresh){if(!online()||typeof EV==='undefined')return[];if(!fresh&&_evc&&Date.now()-_evc.t<15e3)return _evc.l;
 try{const l=await EV.list();_evc={t:Date.now(),l:Array.isArray(l)?l:[]};return _evc.l}catch(e){return[]}}
// eventi non annullati né conclusi (v41.27.2) da oggi in poi (data serale di Roma), dal più vicino; d = giorni da oggi, v = già visto
function futuri(l,oggi){const base=gg(oggi),sv=new Set(seenGet().map(x=>x[0]));
 return(l||[]).filter(e=>e&&!e.annullato&&!e.concluso_il&&e.inizio).map(e=>({e,d:gg(evDate(e))-base,v:sv.has(String(e.id))})).filter(x=>x.d>=0)
  .sort((a,b)=>String(a.e.inizio).localeCompare(String(b.e.inizio)))}
// pallino sull'icona Agenda: c'è almeno un evento futuro non ancora visto (qualsiasi data)
function dot(on){const b=document.querySelector('#tabs button[data-v="serata"]');if(!b)return;let d=b.querySelector('.navdot');
 if(on){if(!d){d=document.createElement('i');d.className='navdot';d.setAttribute('aria-hidden','true');b.append(d)}b.setAttribute('aria-label',T.agN)}
 else{if(d)d.remove();b.setAttribute('aria-label',T.agO)}}
async function paint(fresh){try{const l=await evs(fresh);dot(futuri(l,oggiD()).some(x=>!x.v))}catch(e){}}
async function info(){const oggi=oggiD();let ts=[],ev=null,prox=null,nuovo=false,apriEv=false;
 try{ts=(await DB.allTables()).filter(t=>t&&t.date===oggi&&t.status==='open')}catch(e){}
 try{const f=futuri(await evs(true),oggi);ev=(f.find(x=>x.d===0)||{}).e||null;const p=f.filter(x=>x.d>=1&&x.d<=GIORNI);prox=p.length?p[0].e:null;nuovo=p.some(x=>!x.v);dot(f.some(x=>!x.v));apriEv=nuoviEntro(f).length>0}catch(e){}
 return{oggi,ts,ev,prox,nuovo,apriEv,has:ts.length>0||!!ev||nuovo}}
async function lista(){if(!online())return null;try{const{data,error}=await DB.remote.client.rpc('serata_ci_sono_lista');if(error)throw error;return data&&Array.isArray(data.ids)?data.ids.filter(x=>typeof x==='string'):[]}catch(e){return null}}
async function setCi(on){const{data,error}=await DB.remote.client.rpc('serata_ci_sono',{p_on:!!on});if(error)throw error;return data}
// all'avvio senza indirizzo: «Stasera» se oggi c'è qualcosa, altrimenti Giochi come sempre
// Avvio/refresh su hash vuoto o #ludoteca (la «home»): Stasera se oggi c'è un tavolo aperto o un evento, altrimenti Giochi.
// Un indirizzo specifico (#record, #profilo, #serata/data, …) resta dov'è. #stasera apre sempre questa schermata, anche vuota.
// v41.24 (B): se nel frattempo il socio ha già cambiato scheda, non lo si riporta su Stasera (glitch di navigazione)
// v41.26.6 — numero arancione sulla linguetta «Eventi» (Tavoli | Eventi) finché c'è un evento nuovo (oggi o entro 7 giorni)
async function segBadge(){let n=0;try{n=nuoviEntro(futuri(await evs(false),oggiD())).length}catch(e){n=0}
 document.querySelectorAll('.evseg [data-sv="eventi"]').forEach(b=>{let s=b.querySelector('.evcnt');
  if(n>0){if(!s){s=document.createElement('span');s.className='evcnt';s.setAttribute('aria-hidden','true');b.append(s)}s.textContent=String(n);b.setAttribute('aria-label','Eventi, '+n+(n===1?' nuovo evento':' nuovi eventi'))}
  else{if(s)s.remove();b.removeAttribute('aria-label')}})}
// v41.26.6 — evento nuovo (oggi o entro 7 giorni, non annullato, non ancora visto): la pagina Agenda si apre sulla scheda «Eventi»
function nuoviEntro(f){return f.filter(x=>!x.v&&x.d<=GIORNI)}
async function apriEventi(){try{const f=futuri(await evs(false),oggiD());return nuoviEntro(f).length>0}catch(e){return false}}
async function start(){const k0=window._rtk;let v='ludoteca';try{const i=await Promise.race([info(),new Promise(r=>setTimeout(()=>r(null),4000))]);if(i&&i.apriEv)v='eventi';else if(i&&i.has)v='stasera'}catch(e){}if(window._rtk!==k0)return;go(v)}
function sheet(list,gs,onPick){const o=el('div','agov stov');const s=el('div','agsheet');s.setAttribute('role','dialog');s.setAttribute('aria-modal','true');s.setAttribute('aria-label',T.scegli);
 const hd=el('div','aghd');hd.append(el('h3',null,T.scegli));const x=el('button','s',T.chiudi);x.type='button';x.onclick=()=>o.remove();hd.append(x);s.append(hd);
 list.forEach(t=>{const r=el('div','rec stsrow');const lab=(typeof TT!=='undefined'&&TT.label)?TT.label(t,gs):{name:(gs.find(g=>g.id===t.gameId)||{}).name||'Gioco'};const lib=Math.max(0,(+t.seats||0)-(t.players||[]).length);
  const tx=el('span');tx.append(el('b',null,lab.name||'Tavolo'));tx.append(el('span','muted',' · '+lib+' '+(lib===1?T.lib1:T.libN)));const b=el('button','p',T.sit);b.type='button';b.onclick=()=>{o.remove();onPick(t)};r.append(tx,b);s.append(r)});
 o.append(s);o.onclick=e=>{if(e.target===o)o.remove()};document.body.append(o);const f=s.querySelector('button.p');if(f)f.focus()}
async function hero(i){if(document.getElementById('stx'))return;const gs=await DB.games(),all=await DB.members(),u=online()?await DB.remote.user():null,meM=u?all.find(m=>m.userId===u.id):null;
 if(window._cur!=='stasera'||document.getElementById('stx'))return;
 const blocked=typeof ACC!=='undefined'&&ACC.bloccaAzioni();
 const lib=i.ts.reduce((s,t)=>s+Math.max(0,(+t.seats||0)-(t.players||[]).length),0);
 const seduto=!!meM&&i.ts.some(t=>(t.players||[]).some(p=>p.memberId===meM.id));
 const liberi=i.ts.filter(t=>(+t.seats||0)>(t.players||[]).length&&!(meM&&(t.players||[]).some(p=>p.memberId===meM.id)));
 const box=el('section','card stx');box.id='stx';box.setAttribute('aria-labelledby','stxt');
 const h=el('h2','stxt');h.id='stxt';if(typeof PGICO!=='undefined')h.append(PGICO.el('i-luna','ico-stasera'));h.append(document.createTextNode(T.tit));box.append(h);
 box.append(el('p','muted stsub',i.ts.length?(i.ts.length+' '+(i.ts.length===1?T.tav1:T.tavN)+' · '+(lib?lib+' '+(lib===1?T.lib1:T.libN):T.pieni)):T.nessuno));
 const acts=el('div','stacts');
 const sit=el('button','p stbig');sit.type='button';sit.id='stsit';if(seduto&&typeof PGICO!=='undefined')sit.append(PGICO.el('i-check','ico-ok'));sit.append(document.createTextNode(seduto?T.sitGia:T.sit));sit.disabled=blocked||!meM||seduto||!liberi.length;
 const join=async t=>{try{await DB.seat(t.id,'join',meM.id);toast(T.ok)}catch(e){toast(PGICO.m('⚠️ ')+(e&&e.message||T.err))}go('stasera')};
 sit.onclick=()=>{if(liberi.length===1)return join(liberi[0]);sheet(liberi,gs,join)};acts.append(sit);
 if(!blocked&&typeof tFabGo==='function'){const op=el('button','s stopen');op.type='button';op.id='stopen';if(typeof PGICO!=='undefined')op.append(PGICO.el('i-piu','ico-piu'));op.append(document.createTextNode(T.open));op.onclick=()=>tFabGo();acts.append(op)}
 box.append(acts);
 if(online()&&meM){const cw=el('div','stci');const cb=el('button','s stcib');cb.type='button';cb.id='stci';cb.setAttribute('aria-pressed','false');if(typeof PGICO!=='undefined')cb.append(PGICO.el('i-flag','ico-agenda'));cb.append(document.createTextNode(T.ci));cb.disabled=blocked;const cn=el('p','stcin');cn.id='stcin';cn.hidden=true;const ct=el('p','muted stcit',T.ciH);cw.append(cb,cn,ct);box.append(cw);
  const paintCi=on=>{cb.setAttribute('aria-pressed',String(on));cb.replaceChildren();if(typeof PGICO!=='undefined')cb.append(PGICO.el(on?'i-check':'i-flag',on?'ico-ok':'ico-agenda'));cb.append(document.createTextNode(on?T.ciOn:T.ci));cb.classList.toggle('on',on)};
  const paint=ids=>{if(!ids)return;const on=ids.includes(meM.id);paintCi(on);
   const ns=ids.map(id=>all.find(m=>m.id===id)).filter(Boolean).map(m=>typeof nomeVis==='function'?nomeVis(m,all,typeof adminMode==='function'&&adminMode()):(typeof memberName==='function'?memberName(m):(m.nome||'')));
   const n=ids.length,max=5,nomi=ns.slice(0,max).join(', ')+(ns.length>max?' +'+(ns.length-max):'');
   cn.textContent=n?(T.ciNum+' '+n):'';cn.hidden=!n;ct.textContent=n?nomi:T.ci0;cw.setAttribute('aria-label',n?T.ciNum+' '+n+(nomi?': '+nomi:''):T.ci0)};
  lista().then(paint);
  cb.onclick=async()=>{cb.disabled=true;try{await setCi(cb.getAttribute('aria-pressed')!=='true');paint(await lista())}catch(e){toast(PGICO.m('⚠️ ')+(e&&e.message||'Riprova'))}cb.disabled=false}}
 V.insertBefore(box,V.firstChild)}
views.stasera=async function(){const i=await info();window._ser={date:i.oggi};window._eve=i.oggi;await views.serata();if(window._cur!=='stasera')return;await hero(i)};
window.STASERA={T,info,start,hero,lista,seen,dot:paint,futuri,quando,GIORNI,apriEventi,segBadge};
})();
