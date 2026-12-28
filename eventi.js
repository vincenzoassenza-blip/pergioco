// v12: Eventi (separati dalla Serata, raggiungibili dalla linguetta in cima a Serata).
// Le regole vere (posti, lista d'attesa, caparra, solo soci, archivio) stanno nel database: qui solo interfaccia.
const EV={
 c:()=>DB.remote.client,
 async list(){const {data,error}=await EV.c().from('eventi').select('*').order('inizio');if(error)throw error;return data||[]},
 async mine(){const u=await DB.remote.user();if(!u)return[];const {data,error}=await EV.c().from('evento_pren').select('*').eq('user_id',u.id).order('created_at');if(error)throw error;return data||[]},
 async info(id){const {data,error}=await EV.c().rpc('evento_info',{p_evento:id});if(error)throw error;return data||{occupati:0,attesa:0,presenti:0,nomi:[]}},
 async prenota(id,ospiti){const {data,error}=await EV.c().rpc('evento_prenota',{p_evento:id,p_ospiti:Array.isArray(ospiti)?ospiti:(ospiti?[ospiti]:[])});if(error)throw error;return data},
 async annulla(id){const {error}=await EV.c().rpc('evento_annulla',{p_evento:id});if(error)throw error},
 async staff(pren,azione,importo,presente){const {error}=await EV.c().rpc('evento_staff',{p_pren:pren,p_azione:azione,p_importo:importo??null,p_presente:presente??null});if(error)throw error},
 async prenotati(id){const {data,error}=await EV.c().from('evento_pren').select('*').eq('evento_id',id).order('created_at');if(error)throw error;return data||[]},
 async save(e,ins){const q=e.id&&!ins?EV.c().from('eventi').update(e).eq('id',e.id):EV.c().from('eventi').insert(e);const {error}=await q;if(error)throw error},
 async chiudi(id){const {data,error}=await EV.c().rpc('evento_chiudi',{p_evento:id});if(error)throw error;return data}, // v41.27.2
 async riapri(id){const {error}=await EV.c().rpc('evento_riapri',{p_evento:id});if(error)throw error},
 async ospitiStaff(id){const {data,error}=await EV.c().rpc('evento_ospiti_staff_lista',{p_evento:id});if(error)throw error;return data||[]},
 async ospitiStaffAdd(id,nomi){const {data,error}=await EV.c().rpc('evento_ospiti_staff_aggiungi',{p_evento:id,p_nomi:nomi});if(error)throw error;return data},
 async ospitiStaffTogli(id){const {error}=await EV.c().rpc('evento_ospiti_staff_togli',{p_id:id});if(error)throw error},
 async ospitiStaffPres(id,v){const {error}=await EV.c().rpc('evento_ospiti_staff_presente',{p_id:id,p_presente:v});if(error)throw error},
 async staffPrenota(id,mid,ospiti){const {data,error}=await EV.c().rpc('evento_staff_prenota',{p_evento:id,p_member:mid,p_ospiti:Array.isArray(ospiti)?ospiti:[]});if(error)throw error;return data},
 async sostituisciOspite(id,tipo,rif,mid,indice){const {data,error}=await EV.c().rpc('evento_ospite_sostituisci',{p_evento:id,p_tipo:tipo,p_rif:rif,p_member:mid,p_indice:indice??null});if(error)throw error;return data},
 async presenze(mid){const {data}=await EV.c().rpc('evento_presenze',{p_member:mid});return data||{eventi:0,tornei:0}}};
const TZ='Europe/Rome';
const evData=iso=>isNaN(new Date(iso))?'—':new Date(iso).toLocaleString('it-IT',{timeZone:TZ,weekday:'short',day:'numeric',month:'short',year:'numeric',hour:'2-digit',minute:'2-digit',hourCycle:'h23'});
const evDay=iso=>{try{if(isNaN(new Date(iso)))return'';return new Intl.DateTimeFormat('en-CA',{timeZone:TZ}).format(new Date(iso))}catch(e){return''}};
const toInput=iso=>iso&&!isNaN(new Date(iso))?new Date(iso).toLocaleString('sv-SE',{timeZone:TZ}).slice(0,16).replace(' ','T'):'';
// "2026-11-05T21:00" letto come ora di Roma -> ISO UTC (indipendente dal fuso del telefono)
function fromInput(v){if(!v||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}/.test(v))return null;const [d,t]=v.split('T'),[y,mo,da]=d.split('-').map(Number),[h,mi]=t.split(':').map(Number);const g=Date.UTC(y,mo-1,da,h,mi);
 const w=new Date(g).toLocaleString('sv-SE',{timeZone:TZ}).replace(' ','T')+'Z';return new Date(g-(Date.parse(w)-g)).toISOString()}
const euro=n=>n==null||n===''?'':'€ '+Number(n).toLocaleString('it-IT',{minimumFractionDigits:2,maximumFractionDigits:2});
// v41.26.5 — ospiti per socio (0–10, scelti dallo staff per ogni evento) e quota per i non soci (facoltativa: vuota = come i soci)
const MAXOSP=10;
const maxOsp=e=>{const n=e&&e.max_ospiti!=null?+e.max_ospiti:(e&&e.ospiti?1:0);return n>0?Math.min(MAXOSP,Math.floor(n)):0};
const hasQO=e=>maxOsp(e)>0&&e.quota_ospiti!=null&&e.quota_ospiti!==''&&!isNaN(+e.quota_ospiti);
const splitQ=e=>hasQO(e)&&+e.quota_ospiti!==(+e.quota||0);
const nOsp=p=>p?(Array.isArray(p.ospiti_nomi)?p.ospiti_nomi.length:(p.ospite?1:0)):0;
const nomiOsp=p=>p?(Array.isArray(p.ospiti_nomi)&&p.ospiti_nomi.length?p.ospiti_nomi:(p.ospite?[p.ospite]:[])):[];
const dovuto=(e,n)=>(+e.quota||0)+n*(hasQO(e)?+e.quota_ospiti:(+e.quota||0));
const hasQuota=e=>(+e.quota||0)>0||(+e.caparra||0)>0||(hasQO(e)&&+e.quota_ospiti>0);
const ST={confermata:['ok',PGICO.m('✅ Confermata')],in_attesa_conferma:['pend',PGICO.m('⏳ In attesa di conferma caparra')],attesa:['wait',PGICO.m('🕒 Lista d\'attesa')],annullata:['off','Annullata'],rifiutata:['off','Annullata dallo staff']};
const stBadge=s=>ST[s]?`<span class="evb ${ST[s][0]}">${ST[s][1]}</span>`:'';
const ATTIVE=['confermata','in_attesa_conferma','attesa'];
const concluso=e=>!!(e&&e.concluso_il); // v41.27.2: chiuso dallo staff → tra i passati, niente prenotazioni né modifiche
const evMsg=e=>{const a=errCtx().area;const r=errSpiega(e,a==='PREN'||a==='EVENTO'?a:'EVENTO');return `${PGICO.m('⚠️')} ${r.msg} [${r.code}]`};
const evErr=e=>{if(typeof toastErr==='function')return toastErr(e,'EVENTO');toast(evMsg(e))};
const ico=(id,cls)=>typeof PGICO!=='undefined'?PGICO.html(id,cls):'';
const segHtml=a=>`<div class="seg evseg"><button data-sv="serata" class="${a==='serata'?'on':''}">${ico('i-sedia','ico-sedia')} Tavoli</button><button data-sv="eventi" class="${a==='eventi'?'on':''}">${ico('i-festa','ico-festa')} Eventi</button></div>`;
const bindSeg=()=>V.querySelectorAll('[data-sv]').forEach(b=>b.onclick=()=>{if(!b.classList.contains('on'))go(b.dataset.sv)});
const segNuovi=()=>{if(typeof STASERA!=='undefined'&&STASERA.segBadge)STASERA.segBadge()}; // v41.26.6
const navSerata=()=>document.querySelectorAll('nav button').forEach(b=>b.classList.toggle('on',b.dataset.v==='serata'));
function ics(e){const z=d=>new Date(d).toISOString().replace(/[-:]/g,'').replace(/\.\d+/,'');const x=s=>String(s||'').replace(/([,;\\])/g,'\\$1').replace(/\n/g,'\\n');
 const t=['BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//'+CFG.nome.replace(/[^\w .-]/g,'')+'//IT','BEGIN:VEVENT','UID:'+e.id+'@'+CFG.slug,'DTSTAMP:'+z(Date.now()),'DTSTART:'+z(e.inizio),'DTEND:'+z(new Date(e.inizio).getTime()+3*36e5),'SUMMARY:'+x(e.titolo),e.luogo?'LOCATION:'+x(e.luogo):'',e.descrizione?'DESCRIPTION:'+x(e.descrizione):'','END:VEVENT','END:VCALENDAR'].filter(Boolean).join('\r\n');
 const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([t],{type:'text/calendar'}));a.download=(e.titolo||'evento').replace(/[^\w-]+/g,'_')+'.ics';document.body.append(a);a.click();a.remove()}
const evCosto=e=>hasQuota(e)?PGICO.m('💶 ')+(splitQ(e)?['Soci '+((+e.quota||0)>0?euro(e.quota):'gratis'),'Non soci '+(+e.quota_ospiti>0?euro(e.quota_ospiti):'gratis')]:[e.quota?euro(e.quota):'']).concat([e.caparra?'caparra '+euro(e.caparra):'']).filter(Boolean).join(' · '):'Gratuito';
const card=(e,p,i,nuovoId)=>{const fut=new Date(e.inizio)>new Date()&&!concluso(e),chiuso=new Date(e.chiusura)<new Date(),lib=i?Math.max(0,e.posti-i.occupati):null;const u=safeUrl(e.immagine);
 const st=e.annullato?'<span class="agst">Annullato</span>':concluso(e)?`<span class="agst">${PGICO.i('🏁')} Concluso · ${i?i.presenti:0} presenti</span>`:!fut?`<span class="agst">${PGICO.i('✔')} ${i?i.presenti:0} presenti</span>`:chiuso?'<span class="agst">Prenotazioni chiuse</span>':lib===null?'':lib>0?`<span class="agst free">${lib} ${lib===1?'posto libero':'posti liberi'}</span>`:`<span class="agst">Pieno${i&&i.attesa?' · '+i.attesa+' in attesa':''}</span>`;
 const nuovo=!!nuovoId&&String(e.id)===nuovoId; // v41.26.6
 return`<div class="card evc agt${e.annullato?' evx':''}${nuovo?' evnuovo':''}" data-ev="${esc(e.id)}" role="button" tabindex="0"><div class="agrow"><div class="gcov">${u?`<img src="${esc(u)}" alt="" loading="lazy" width="48" height="48" referrerpolicy="no-referrer">`:(e.torneo?(PGICO.i('🏆')):(PGICO.i('🎉')))}</div><div class="agtx">
 <div class="agl1"><b>${esc(e.titolo)}</b><span class="agl1r">${nuovo?'<span class="evnuovolab">Nuovo</span>':''}${st}</span></div>
 <div class="agl2"><span class="agi">${PGICO.i('📅')}</span> ${esc(evData(e.inizio))}</div>
 ${e.luogo?`<div class="agl2"><span class="agi">${PGICO.i('📍')}</span> ${esc(e.luogo)}</div>`:''}
 <div class="agl3">${esc(evCosto(e))}${e.torneo?(' · '+PGICO.i('🏆')+' Torneo'):''}</div>
 ${p?stBadge(p.stato):''}</div></div></div>`};
async function eventi(){navSerata();
 if(!DB.remote||DB.status!=='online'){V.innerHTML=segHtml('eventi')+('<h2>'+PGICO.i('🎉')+' Eventi</h2><div class="card"><p class="muted">Gli eventi richiedono la connessione al database. Riprova quando sei online.</p></div>');bindSeg();segNuovi();return}
 const staff=adminMode(),arch=staff&&window._evArch;
 V.innerHTML=segHtml('eventi')+('<h2>'+PGICO.i('🎉')+' Eventi</h2><p class="muted">Caricamento…</p>');bindSeg();segNuovi();
 let es,mine;try{[es,mine]=await Promise.all([EV.list(),EV.mine()])}catch(e){V.innerHTML=segHtml('eventi')+`<h2>${PGICO.i('🎉')} Eventi</h2><p class="warn">${esc(evMsg(e))}</p>`;bindSeg();segNuovi();return}
 const now=Date.now(),past=e=>concluso(e)||new Date(e.inizio).getTime()<now-12*36e5;
 let show=es.filter(e=>arch?past(e):!past(e));if(arch)show.reverse();
 const info={};await Promise.all(show.map(async e=>{try{info[e.id]=await EV.info(e.id)}catch(x){}}));
 const myP=id=>mine.find(p=>p.evento_id===id&&ATTIVE.includes(p.stato))||mine.filter(p=>p.evento_id===id).pop();
 // v41.26.6 — il prossimo evento nuovo (oggi o entro 7 giorni, non visto) va per primo ed è evidenziato
 let nuovoId=null;if(!arch&&typeof STASERA!=='undefined'&&STASERA.futuri){const u=STASERA.futuri(es,romeEveningDate()).filter(x=>!x.v&&x.d<=(STASERA.GIORNI||7));if(u.length)nuovoId=String(u[0].e.id)}
 if(nuovoId){const k=show.findIndex(e=>String(e.id)===nuovoId);if(k>0)show.unshift(show.splice(k,1)[0])}
 V.innerHTML=segHtml('eventi')+`<div class="hrow"><h2>${PGICO.i('🎉')} Eventi</h2>${staff?('<button class="p" id="evnew">'+PGICO.i('➕')+' Nuovo</button>'):''}</div>
 ${staff?`<div class="seg" style="margin-bottom:10px"><button data-ar="0" class="${arch?'':'on'}">Prossimi</button><button data-ar="1" class="${arch?'on':''}">${PGICO.i('🗄')} Archivio (staff)</button></div>`:''}
 ${show.map(e=>card(e,myP(e.id),info[e.id],nuovoId)).join('')||`<div class="card"><p class="muted">${arch?'Nessun evento passato.':'Nessun evento in programma. Torna a trovarci presto!'}</p></div>`}`;
 bindSeg();segNuovi();V.querySelectorAll('[data-ar]').forEach(b=>b.onclick=()=>{window._evArch=b.dataset.ar==='1';eventi()});
 {const nv=V.querySelector('.evc.evnuovo'),ar=V.querySelector('[data-ar]');if(nv&&ar)ar.closest('.seg').before(nv)} // v41.26.6: evento nuovo anche sopra l'interruttore Prossimi/Archivio (staff)
 if($('#evnew'))$('#evnew').onclick=()=>typeof QUIZ!=='undefined'&&QUIZ.attivo()?QUIZ.sceltaNuovoEvento():evForm({});
 V.querySelectorAll('[data-ev]').forEach(c=>c.onclick=()=>openEvent(c.dataset.ev));
 // v41.27.3 — il dettaglio si apre da solo al massimo una volta per navigazione (tocco su un evento o link #eventi/<id>):
 // i ridisegni (cambio modalità, aggiornamento dati) non riaprono un pannello chiuso; se il pannello è ancora aperto lo aggiornano sul posto
 if(evRichiesta&&evHashEv())evAuto=true;
 const aperto=evPanelAperto();
 if(window._evid&&(evAuto||aperto)){evAuto=false;evRichiesta=false;const ex=es.find(e=>e.id===window._evid);if(ex)evDetail(ex,myP(ex.id),info[ex.id])}}
async function evDetail(e,p,i){if(e&&e.id){if(typeof STASERA!=='undefined'&&STASERA.seen)STASERA.seen(e);window._evid=e.id;const hk='eventi/'+encodeURIComponent(e.id);window._cur=window._cur||'eventi';window._curKey=hk;if(location.hash.slice(1)!==hk)location.hash=hk}const staff=adminMode(),ms=await DB.members(),mn=id=>{const m=ms.find(m=>m.id===id);return m?memberName(m):'Socio'};
 i=i||await EV.info(e.id).catch(()=>null);const conc=concluso(e),aperto=!e.annullato&&!conc&&new Date(e.chiusura)>new Date(),attiva=p&&ATTIVE.includes(p.stato);
 const nomi=(i&&i.nomi||[]).map(n=>{const k=n.n_ospiti!=null?+n.n_ospiti:(n.ospite?1:0);return(n.member_id?mLink(n.member_id,esc(mn(n.member_id))+lv(n.member_id)):esc(mn(n.member_id)))+(k>0?` <span class="muted">+${k} ${k===1?'ospite':'ospiti'}</span>`:'')});
 let o=evPanelAperto();const riusa=!!o;if(!riusa)o=openPanel('');o.dataset.evdetail=String(e.id);
 if(!riusa){const _oc=o.close;o.close=function(v){evSegnaChiuso();return _oc.call(this,v)}}
 const contenuto=`${safeUrl(e.immagine)?`<img class="evimg big" src="${esc(safeUrl(e.immagine))}" alt="" referrerpolicy="no-referrer">`:''}<h3>${esc(e.titolo)}</h3>
 <p>${PGICO.i('📅')} <b>${evDay(e.inizio)?linkEvening(evDay(e.inizio),evData(e.inizio)):esc(evData(e.inizio))}</b>${e.luogo?`<br>${PGICO.i('📍')} ${esc(e.luogo)}`:''}<br>${PGICO.i('⏰')} Prenotazioni fino a ${esc(evData(e.chiusura))}</p>
 ${e.descrizione?`<p class="evdesc">${esc(e.descrizione)}</p>`:''}
 <div class="evtags">${e.annullato?'<span class="evb off">Evento annullato</span>':''}${conc?`<span class="evb evconc">${PGICO.i('🏁')} Concluso</span>`:''}${e.torneo?('<span class="evb t">'+PGICO.i('🏆')+' Torneo</span>'):''}${e.solo_soci?'<span class="evb t">Solo soci in regola con la quota</span>':'<span class="evb t">Aperto a tutti</span>'}${maxOsp(e)?`<span class="evb t">Ospiti ammessi (fino a ${maxOsp(e)} per socio)</span>`:''}${i?`<span class="evb st">${i.occupati}/${e.posti} posti${i.attesa?` · ${i.attesa} in lista d'attesa`:''}</span>`:''}</div>
 <div id="evsq" class="evsq"></div>
 ${typeof IG!=='undefined'?IG.link(PGICO.m('📸 Foto e aggiornamenti su Instagram'),'igev'):''}
 ${hasQuota(e)?`<div class="lwarn">${PGICO.i('💶')} ${splitQ(e)?`Quota soci: <b>${+e.quota>0?euro(e.quota):'gratis'}</b>. Quota non soci (ospiti): <b>${+e.quota_ospiti>0?euro(e.quota_ospiti):'gratis'}</b> per ogni ospite. `:(e.quota?`Quota di partecipazione: <b>${euro(e.quota)}</b>. `:'')}${e.caparra?`Caparra: <b>${euro(e.caparra)}</b>. `:''}La prenotazione diventa <b>confermata</b> solo dopo che hai versato la caparra di persona a un admin o moderatore. Nessun pagamento nell'app.</div>`:''}
 ${p?`<p>La tua prenotazione: ${stBadge(p.stato)}${nOsp(p)?` <span class="muted">· con ${nomiOsp(p).map(esc).join(', ')}</span>`:''}</p>`:''}
 <div class="mbt evact">${aperto&&!attiva?`${maxOsp(e)?'<div id="evgw" class="evgw"></div>':''}<button class="p" id="evbook">${PGICO.i('🎟')} Prenota</button>`:''}
 ${aperto&&attiva?'<button class="danger" id="evcanc">Annulla prenotazione</button>':''}${!aperto&&!e.annullato&&(!attiva||conc)?`<p class="muted">${conc?'Evento concluso: prenotazioni chiuse.':'Prenotazioni chiuse.'}</p>`:''}
 ${!e.annullato&&!conc&&new Date(e.inizio)>new Date()?('<button class="s" id="evics">'+PGICO.i('📆')+' Aggiungi al calendario</button>'):''}</div>
 ${!e.annullato?`<button type="button" class="s evfull" id="evshare">${PGICO.i('📤')} Condividi</button>`:''}
 ${nomi.length||(i&&+i.ospiti_staff>0)?`<details><summary>Chi partecipa (${nomi.length+(i&&+i.ospiti_staff>0?+i.ospiti_staff:0)})</summary><ul class="lbl">${nomi.map(n=>`<li>${n}</li>`).join('')}${i&&+i.ospiti_staff>0?`<li class="muted">${+i.ospiti_staff} ${+i.ospiti_staff===1?'ospite inserito':'ospiti inseriti'} dallo staff</li>`:''}</ul></details>`:''}
 ${staff?('<hr><div class="evstaff"><button type="button" class="p evfull" id="evpr">'+PGICO.i('👥')+' Gestisci prenotazioni</button><button type="button" class="s evfull" id="evedit"'+(conc?' disabled title="Evento concluso: riaprilo per modificarlo"':'')+'>'+PGICO.i('✏️')+' Modifica</button></div>'+(conc?`<p class="muted evconcda">Chiuso${e.concluso_da?' da '+esc(e.concluso_da):''} il ${esc(evData(e.concluso_il))}.</p><button type="button" class="s evfull" id="evriapri">${PGICO.i('↩️')} Riapri evento</button>`:(!e.annullato&&new Date(e.inizio)<=new Date()?`<button type="button" class="s evfull" id="evchiudi">${PGICO.i('🏁')} Chiudi evento</button>`:''))):''}
 <div class="mbt"><button class="s" data-close>Chiudi</button></div>`;
 evRiempi(o,contenuto);
 const q=s=>o.querySelector(s),re=()=>{o.close();eventi()};
 if(q('#evgw'))ospitiUI(q('#evgw'),e);
 if(typeof SQ!=='undefined')SQ.evento(q('#evsq'),e); // v41.27 squadra dell'evento + «Grazie 🙌»
 if(typeof QUIZ!=='undefined')QUIZ.evento(q('#evsq'),e); // v41.32.0 modulo Quiz
if(q('#evbook'))q('#evbook').onclick=async()=>{const g=q('#evgw')?[...q('#evgw').querySelectorAll('input.evgn')].map(x=>x.value.trim().replace(/\s+/g,' ')):[];if(g.some(x=>!x))return toast('Scrivi il nome di ogni ospite');
  try{const s=await EV.prenota(e.id,g);o.close();await modal(s==='confermata'?'Prenotazione confermata! Ti aspettiamo.':s==='in_attesa_conferma'?'Posto riservato. La prenotazione sarà confermata quando verserai la caparra di persona a un admin o moderatore.':'L\'evento è al completo: sei in lista d\'attesa. Se si libera un posto vieni promosso automaticamente.',{cancel:false});eventi()}catch(x){toast(evMsg(x))}};
if(q('#evcanc'))q('#evcanc').onclick=async()=>{if(!await ask('Annullare la tua prenotazione?'))return;try{await EV.annulla(e.id);toast('Prenotazione annullata');re()}catch(x){toast(evMsg(x))}};
 if(q('#evics'))q('#evics').onclick=()=>ics(e);
 if(q('#evedit'))q('#evedit').onclick=()=>{o.close();evForm(e)};
 if(q('#evpr'))q('#evpr').onclick=()=>{o.close();evStaff(e)};
 if(q('#evshare'))q('#evshare').onclick=()=>{if(typeof EVSH!=='undefined')EVSH.condividi(e)};
 // v41.27.2 — «Chiudi evento» / «Riapri evento» (solo staff; le regole vere sono nel database)
 if(q('#evchiudi'))q('#evchiudi').onclick=async()=>{if(!await modal('Chiudere l\'evento «'+e.titolo+'»? Risulterà concluso e passerà tra gli eventi passati. Prenotazioni e modifiche saranno bloccate; i «Grazie» restano possibili. Badge ed esperienza della squadra vengono conteggiati. Potrai riaprirlo.',{okL:'Chiudi evento'}))return;
  try{await EV.chiudi(e.id);toast('Evento chiuso');o.close();eventi()}catch(x){toast(evMsg(x))}};
 if(q('#evriapri'))q('#evriapri').onclick=async()=>{if(!await modal('Riaprire l\'evento «'+e.titolo+'»? Tornerà modificabile; se nessuno è segnato presente, badge ed esperienza della squadra non conteranno finché non lo richiudi.',{okL:'Riapri evento'}))return;
  try{await EV.riapri(e.id);toast('Evento riaperto');o.close();eventi()}catch(x){toast(evMsg(x))}}}
// Ospiti alla prenotazione: fino a maxOsp(e), un campo nome per ciascuno (aggiungi/togli). Solo textContent e attributi: nessun HTML con dati.
function ospitiUI(box,e){const N=maxOsp(e),mk=(t,c,x)=>{const n=document.createElement(t);if(c)n.className=c;if(x!=null)n.textContent=x;return n};
 const list=mk('div','evgl'),add=mk('button','s evgadd'),tot=mk('p','muted evgtot');add.type='button';
 const rows=()=>list.querySelectorAll('.evgr');
 const paint=()=>{const k=rows().length;add.textContent='';if(typeof PGICO!=='undefined')add.append(PGICO.el('i-piu','ico-piu'));add.append(document.createTextNode(k?' Aggiungi un altro ospite ('+k+'/'+N+')':' Porto un ospite (fino a '+N+')'));add.hidden=k>=N;
  list.querySelectorAll('.evgr').forEach((r,i)=>{r.querySelector('input').setAttribute('aria-label','Nome dell\'ospite '+(i+1))});
  tot.hidden=!(hasQuota(e)&&(+e.quota||0)+(hasQO(e)?+e.quota_ospiti:0)>0&&(hasQO(e)||k>0));
  if(!tot.hidden)tot.textContent='Totale previsto da versare di persona: '+euro(dovuto(e,k))+(k?' (tu + '+k+(k===1?' ospite':' ospiti')+')':'')+'.'};
 add.onclick=()=>{if(rows().length>=N)return;const r=mk('div','evgr'),i=document.createElement('input');i.className='evgn';i.maxLength=80;i.placeholder='Nome e cognome dell\'ospite';i.autocomplete='off';
  const x=mk('button','s evgx','Togli');x.type='button';x.onclick=()=>{r.remove();paint();add.focus()};r.append(i,x);list.append(r);paint();i.focus()};
 box.append(list,add,tot);paint()}
function evForm(e,conQuiz){const nuovo=!e.id; /* v41.32.0: conQuiz = creato come «Evento con quiz» */
 const o=openPanel(`<h3>${nuovo?'Nuovo evento':'Modifica evento'}</h3><form id="evf" novalidate>
 <label>Titolo *</label><input name="titolo" required maxlength="120" value="${esc(e.titolo||'')}">
 <label>Descrizione</label><textarea name="descrizione" rows="3" maxlength="3000">${esc(e.descrizione||'')}</textarea>
 <div class="row dtrow"><div><label>Inizio (ora italiana, 24 ore) *</label>${dateTime24Html('ev-inizio',toInput(e.inizio),true)}</div><div><label>Chiusura prenotazioni (24 ore) *</label>${dateTime24Html('ev-chiusura',toInput(e.chiusura),true)}</div></div>
 <label>Luogo</label><input name="luogo" maxlength="150" value="${esc(e.luogo||'')}">
 <label>Locandina (link https, facoltativo)</label><input name="immagine" type="url" maxlength="500" placeholder="https://…" value="${esc(e.immagine||'')}">
 <div class="row"><div><label>Posti massimi *</label><input name="posti"${nA('int',1,1000,'Posti massimi',' required')} value="${e.posti||20}"></div><div><label>Quota soci € (facolt.)</label><input name="quota"${nA('dec',0,10000,'Quota soci')} value="${String(e.quota??'').replace('.',',')}"></div><div><label>Caparra € (facolt.)</label><input name="caparra"${nA('dec',0,10000,'Caparra')} value="${String(e.caparra??'').replace('.',',')}"></div></div>
 <div class="row"><div><label>Ospiti per socio (0–10) *</label><input name="max_ospiti"${nA('int',0,MAXOSP,'Ospiti per socio',' required')} value="${maxOsp(e)}"></div><div id="evqo"${maxOsp(e)?'':' hidden'}><label>Quota non soci € (facolt.)</label><input name="quota_ospiti"${nA('dec',0,10000,'Quota non soci')} value="${String(e.quota_ospiti??'').replace('.',',')}"></div></div>
 <p class="muted">Ospiti per socio: quanti ospiti al massimo può portare ogni socio a questo evento (0 = nessuno). La quota non soci è quella di ogni ospite; se la lasci vuota gli ospiti pagano come i soci.</p>
 <label class="lchk"><input type="checkbox" name="solo_soci"${e.solo_soci?' checked':''}> Solo soci in regola con la quota (dal Libro soci)</label>
  <label class="lchk"><input type="checkbox" name="torneo"${e.torneo?' checked':''}> È un torneo</label>
 <p class="muted">Con quota o caparra le prenotazioni restano «in attesa di conferma» (tengono il posto) finché lo staff non conferma la caparra ricevuta di persona.</p>
 ${!nuovo&&typeof SQ!=='undefined'?`<button type="button" class="s" id="evsqb">${PGICO.i('👥')} Squadra dell'evento</button>`:''}
 <div class="mbt">${!nuovo&&!e.annullato?'<button type="button" class="danger" id="evdel">Annulla evento</button>':''}<button type="button" class="s" data-close>Chiudi</button><button class="p">Salva</button></div></form>`);
 const f=o.querySelector('#evf'),cop=window.COP?COP.campo(f,e):null; /* v41.27.3: «Carica copertina» */{const mo=f.elements.max_ospiti,qb=o.querySelector('#evqo');if(mo&&qb)mo.addEventListener('input',()=>{qb.hidden=!(+String(mo.value).replace(',','.')>0)})}
 f.onsubmit=async ev=>{ev.preventDefault();if(!numForm(f))return;const F=new FormData(f),n=k=>F.get(k).trim()===''?null:+F.get(k).replace(',','.');
  const d={titolo:F.get('titolo').trim(),descrizione:F.get('descrizione').trim()||null,luogo:F.get('luogo').trim()||null,immagine:F.get('immagine').trim()||null,inizio:fromInput(dateTime24Val('ev-inizio')),chiusura:fromInput(dateTime24Val('ev-chiusura')),posti:+F.get('posti'),quota:n('quota'),caparra:n('caparra'),solo_soci:!!F.get('solo_soci'),max_ospiti:Math.max(0,Math.min(MAXOSP,Math.floor(+F.get('max_ospiti')||0))),torneo:!!F.get('torneo')};d.quota_ospiti=d.max_ospiti>0?n('quota_ospiti'):null;
  if(e.id)d.id=e.id;if(!d.titolo)return modal('Il titolo è obbligatorio.',{cancel:false});if(!d.inizio||!d.chiusura)return modal('Inserisci data e ora di inizio e di chiusura prenotazioni valide.',{cancel:false});
  if((nuovo||d.inizio!==e.inizio)&&new Date(d.inizio)<new Date())return modal('La data dell\'evento non può essere nel passato.',{cancel:false});
  if(new Date(d.chiusura)>new Date(d.inizio))return modal('La chiusura delle prenotazioni deve essere prima dell\'inizio.',{cancel:false});
  if(d.immagine&&!safeUrl(d.immagine))return modal('Il link della locandina deve iniziare con https://',{cancel:false});
  try{await(cop?COP.salva(cop,d,e,()=>EV.save(d,nuovo)):EV.save(d));toast('Evento salvato');o.close();eventi();if(nuovo&&conQuiz&&typeof QUIZ!=='undefined')QUIZ.dopoSalvataggio(d.titolo)}catch(x){modal(x&&x.user&&window.COP?COP.msg(x):evMsg(x),{cancel:false})}};
 if(o.querySelector('#evsqb'))o.querySelector('#evsqb').onclick=()=>SQ.editor(e);
 if(o.querySelector('#evdel'))o.querySelector('#evdel').onclick=async()=>{if(!await ask('Annullare l\'evento? Resterà visibile come «annullato» e non si potrà più prenotare.'))return;try{await EV.save({id:e.id,annullato:true});toast('Evento annullato');o.close();eventi()}catch(x){toast(evMsg(x))}}}
// v41.29.0 — BP-42: ospiti inseriti da moderatori/admin senza iscriversi. Ogni ospite occupa un posto; si vede chi l'ha inserito; lo staff può toglierlo.
function osStaffHtml(e,os,conc){const puo=maxOsp(e)>0&&!conc;
 const r=x=>`<div class="evrow osrow" data-os="${esc(x.id)}"><div><b>${PGICO.i('🧑')} ${esc(x.nome)}</b> <span class="muted">· ospite inserito da ${x.inserito_member?mLink(x.inserito_member,esc(x.inserito_nome||'staff')):esc(x.inserito_nome||'staff')}</span><br><small class="muted">${esc(evData(x.creato_il))}${hasQO(e)?` · quota ospite ${+e.quota_ospiti>0?euro(e.quota_ospiti):'gratis'}`:''}</small></div><div class="evbtn">${conc?'':`<label class="lchk"><input type="checkbox" data-ospres="${esc(x.id)}"${x.presente?' checked':''}> Presente</label><button type="button" class="s" data-osost="${esc(x.id)}">${PGICO.i('🎟')} È diventato socio</button><button class="s" data-ostogli="${esc(x.id)}">Togli</button>`}</div></div>`;
 return `<div class="osstaff" id="osstaff"><hr><h4>${PGICO.i('🧑')} Ospiti inseriti dallo staff (${os.length})</h4>${os.map(r).join('')||'<p class="muted">Nessun ospite inserito dallo staff.</p>'}${puo?`<div class="osevadd"><label for="osnomi">Aggiungi ospiti (un nome per riga, senza iscriverti)</label><textarea id="osnomi" rows="2" maxlength="810" placeholder="Nome e cognome dell'ospite"></textarea><button type="button" class="p" id="osadd">${PGICO.i('➕')} Aggiungi ospiti</button></div>`:(!conc&&maxOsp(e)===0?'<p class="muted sm">Questo evento non ammette ospiti.</p>':'')}</div>`}
function osStaffBind(o,e,os,again){const add=o.querySelector('#osadd');
 if(add)add.onclick=async()=>{const nomi=String((o.querySelector('#osnomi')||{}).value||'').split(/\n|,/).map(s=>s.trim().replace(/\s+/g,' ')).filter(Boolean);
  if(!nomi.length)return toast('Scrivi il nome di almeno un ospite');if(nomi.length>10)return toast('Al massimo 10 ospiti per volta');if(nomi.some(n=>n.length>80))return toast('Nome ospite troppo lungo (massimo 80 caratteri)');
  add.disabled=true;try{const n=await EV.ospitiStaffAdd(e.id,nomi);toast(n===1?'Ospite aggiunto':n+' ospiti aggiunti');again()}catch(x){add.disabled=false;toast(evMsg(x))}};
 o.querySelectorAll('[data-ostogli]').forEach(b=>b.onclick=async()=>{const x=os.find(y=>y.id===b.dataset.ostogli);if(!await ask('Togliere l\'ospite «'+(x?x.nome:'')+'»? Il posto si libera.'))return;try{await EV.ospitiStaffTogli(b.dataset.ostogli);toast('Ospite tolto');again()}catch(e2){toast(evMsg(e2))}});
 o.querySelectorAll('[data-ospres]').forEach(c=>c.onchange=async()=>{try{await EV.ospitiStaffPres(c.dataset.ospres,c.checked);toast(c.checked?'Segnato presente':'Presenza tolta')}catch(x){c.checked=!c.checked;toast(evMsg(x))}})}
// v41.31.0 — scelta socio attivo con account (per «Prenota un socio» e «Sostituisci ospite con socio»)
function evPickSocioUI(box,ms,ps,opt){opt=opt||{};
 const attMap=new Map();for(const p of ps||[])if(ATTIVE.includes(p.stato)&&p.member_id)attMap.set(p.member_id,p.stato);
 const eli=(ms||[]).filter(m=>m&&m.active!==false&&!m.sospeso&&!!m.userId).slice().sort((a,b)=>memberName(a).localeCompare(memberName(b),'it'));
 box.innerHTML='<input type="search" class="evpick-search" placeholder="Cerca un socio per nome" autocomplete="off"><div class="evpick-list" role="radiogroup" aria-label="Scegli un socio"></div><p class="muted sm">Compaiono solo i soci attivi con account nell\'app.</p>';
 const inp=box.querySelector('.evpick-search'),lst=box.querySelector('.evpick-list');let sel='';
 const paint=()=>{const q=inp.value.trim().toLowerCase();const f=eli.filter(m=>!q||memberName(m).toLowerCase().includes(q));
  if(!f.length){lst.innerHTML='<p class="muted" style="padding:10px;margin:0">Nessun socio trovato.</p>';return}
  lst.innerHTML=f.map(m=>{const st=attMap.get(m.id),dis=!!(opt.disattivaPrenotati&&st),chk=sel===m.id&&!dis;
   const tag=st?('<span class="evb '+(st==='attesa'?'wait':'pend')+'">'+(st==='attesa'?'in attesa':'già prenotato')+'</span>'):'';
   return `<label class="evpick-row${chk?' sel':''}${dis?' dis':''}"><input type="radio" name="evpickm" value="${esc(m.id)}"${chk?' checked':''}${dis?' disabled':''}><span>${esc(memberName(m))}</span>${tag}</label>`}).join('');
  lst.querySelectorAll('input[type=radio]').forEach(r=>r.onchange=()=>{sel=r.value;lst.querySelectorAll('.evpick-row').forEach(l=>l.classList.toggle('sel',l.querySelector('input').value===sel))})};
 inp.oninput=paint;paint();return{val:()=>sel}}
function evStaffPrenotaModal(e,ms,ps,occ,after){const pieno=occ>=e.posti||ps.some(p=>p.stato==='attesa');
 const o=openPanel(`<h3>${PGICO.i('➕')} Prenota un socio</h3><p class="muted">${esc(e.titolo)} · ${esc(evData(e.inizio))}</p>
 ${pieno?`<div class="evpick-warn">${PGICO.i('🕒')} <b>Evento al completo (${occ}/${e.posti}).</b> Il socio va in lista d'attesa, come tutti: se si libera un posto viene promosso da solo.</div>`:''}
 <label>Socio</label><div id="evstpick"></div>
 ${maxOsp(e)?`<label>Ospiti del socio (facoltativi, fino a ${maxOsp(e)})</label><div id="evstgw" class="evgw"></div>`:''}
 <div class="mbt"><button type="button" class="s" data-close>Annulla</button><button type="button" class="p" id="evstgo">${PGICO.i('🎟')} Prenota</button></div>`);
 const pick=evPickSocioUI(o.querySelector('#evstpick'),ms,ps,{disattivaPrenotati:true});
 const gw=o.querySelector('#evstgw');if(gw)ospitiUI(gw,e);
 const btn=o.querySelector('#evstgo');btn.onclick=async()=>{const mid=pick.val();if(!mid)return toast('Scegli un socio');
  const g=gw?[...gw.querySelectorAll('input.evgn')].map(x=>x.value.trim().replace(/\s+/g,' ')):[];if(g.some(x=>!x))return toast('Scrivi il nome di ogni ospite');
  btn.disabled=true;try{const st=await EV.staffPrenota(e.id,mid,g);o.close();
   toast(st==='confermata'?'Socio prenotato (confermata)':st==='in_attesa_conferma'?'Socio prenotato (in attesa di conferma caparra)':'Evento pieno: socio inserito in lista d\'attesa');
   after()}catch(x){btn.disabled=false;evErr(x)}}}
function evSostituisciModal(e,info,ms,ps,after){
 const orig=info.tipo==='socio'?`portato da ${esc(info.da)} · prenotazione ${stBadge(info.stato)}`:`ospite inserito dallo staff${info.da?' ('+esc(info.da)+')':''}`;
 const o=openPanel(`<h3>${PGICO.i('🎟')} Sostituisci ospite con socio</h3><p class="muted">${esc(e.titolo)} · ${esc(evData(e.inizio))}</p>
 <p>Ospite: <b>${PGICO.i('🧑')} ${esc(info.nome)}</b><br><small class="muted">${orig}</small></p>
 <label>Socio che prende il posto</label><div id="evsospick"></div>
 <div class="evpick-info"><b>Cosa succede</b><ul>
  <li>«${esc(info.nome)}» viene tolto dagli ospiti${info.tipo==='socio'?' di '+esc(info.da):' dello staff'}.</li>
  <li>Il socio prende il suo posto con lo stesso stato (${stBadge(info.stato)}), <b>senza passare dalla lista d'attesa</b>.</li>
  <li>Se il socio era in lista d'attesa, viene promosso su questo posto.</li>
  <li>Se era già prenotato, si toglie solo l'ospite e il posto va al primo in lista d'attesa.</li>
 </ul></div>
 <div class="mbt"><button type="button" class="s" data-close>Annulla</button><button type="button" class="p" id="evsosgo">${PGICO.i('✔')} Sostituisci</button></div>`);
 const pick=evPickSocioUI(o.querySelector('#evsospick'),ms,ps,{disattivaPrenotati:false});
 const btn=o.querySelector('#evsosgo');btn.onclick=async()=>{const mid=pick.val();if(!mid)return toast('Scegli un socio');
  btn.disabled=true;try{const es=await EV.sostituisciOspite(e.id,info.tipo,info.rif,mid,info.indice);o.close();
   toast(es==='promossa'?'Ospite sostituito: socio promosso dalla lista d\'attesa':es==='gia_prenotato'?'Socio già prenotato: ospite tolto e posto liberato':'Ospite sostituito con il socio');
   after()}catch(x){btn.disabled=false;evErr(x)}}}
async function evStaff(e){const ms=await DB.members(),mn=id=>{const m=ms.find(m=>m.id===id);return m?memberName(m):'(socio non collegato)'};
 let ps;try{ps=await EV.prenotati(e.id)}catch(x){return toast(evMsg(x))}
 // v41.29.0 BP-42: ospiti inseriti dallo staff (senza che lo staff sia iscritto)
 let os=[];try{os=await EV.ospitiStaff(e.id)}catch(x){os=[]}
 const concS=concluso(e)||e.annullato;
 const ord={confermata:0,in_attesa_conferma:1,attesa:2,annullata:3,rifiutata:4};ps.sort((a,b)=>ord[a.stato]-ord[b.stato]||a.created_at.localeCompare(b.created_at));
 const occ=ps.filter(p=>p.stato==='confermata'||p.stato==='in_attesa_conferma').reduce((s,p)=>s+1+nOsp(p),0)+os.length,pres=ps.filter(p=>p.presente).reduce((s,p)=>s+1+nOsp(p),0)+os.filter(x=>x.presente).length;
 const att=p=>hasQO(e)?` <small class="muted">· importo atteso ${euro(dovuto(e,nOsp(p)))}${nOsp(p)?` (quota + ${nOsp(p)} × ${euro(e.quota_ospiti)})`:''}</small>`:'';
 const ospHtml=p=>nOsp(p)&&ATTIVE.includes(p.stato)&&!concS?`<div class="evosp-list">${nomiOsp(p).map((gn,idx)=>`<div class="evosp-item"><span>${PGICO.i('🧑')} ${esc(gn)} <span class="muted">· ospite</span></span><button type="button" class="s" data-psost="${esc(p.id)}" data-oidx="${idx+1}">${PGICO.i('🎟')} È diventato socio</button></div>`).join('')}</div>`:'';
 const row=p=>`<div class="evrow"><div><b>${p.member_id?mLink(p.member_id,esc(mn(p.member_id))+lv(p.member_id)):esc(mn(p.member_id))}</b>${nOsp(p)?` <span class="muted">+ ${nOsp(p)} ${nOsp(p)===1?'ospite':'ospiti'}: ${nomiOsp(p).map(esc).join(', ')}</span>`:''}<br>${stBadge(p.stato)}${att(p)}${p.da_ospite?`<br><small class="muted">${PGICO.i('🎟')} Subentrato a ${esc(p.da_ospite)}</small>`:(p.creata_da_staff?`<br><small class="muted">${PGICO.i('👤')} Prenotato dallo staff</small>`:'')}${p.caparra_at?`<br><small class="muted">Caparra ${euro(p.caparra_importo)} ricevuta da ${esc(p.caparra_da)} il ${esc(evData(p.caparra_at))}</small>`:''}${p.caparra_mod_at?`<br><small class="muted">${PGICO.i('✏️')} Ultima modifica caparra: ${esc(p.caparra_mod_da)} il ${esc(evData(p.caparra_mod_at))}</small>`:''}${ospHtml(p)}</div><div class="evbtn">
 ${p.stato==='in_attesa_conferma'?`<button class="p" data-cap="${p.id}">${PGICO.i('💶')} Conferma caparra ricevuta</button>`:''}${p.stato==='confermata'&&p.caparra_at?`<button class="s" data-capfix="${p.id}">${PGICO.i('✏️')} Correggi importo</button><button class="s" data-capundo="${p.id}">${PGICO.i('↩️')} Annulla conferma caparra</button>`:''}
 ${p.stato==='confermata'?`<label class="lchk"><input type="checkbox" data-pres="${p.id}"${p.presente?' checked':''}> Presente</label>`:''}
 ${ATTIVE.includes(p.stato)?`<button class="s" data-rif="${p.id}">Annulla</button>`:''}</div></div>`;
 const o=openPanel(`<div class="hrow"><h3>${PGICO.i('👥')} Gestisci prenotazioni</h3></div><p><b>${esc(e.titolo)}</b></p><p class="muted">${esc(evData(e.inizio))} · ${occ}/${e.posti} posti occupati · ${pres} presenti</p>
 ${concS?'':`<button type="button" class="p evfull" id="evstbook">${PGICO.i('➕')} Prenota un socio</button><p class="muted sm evstnote">Solo soci con account nell'app. Se i posti sono finiti va in lista d'attesa.</p>`}
 ${ps.map(row).join('')||'<p class="muted">Nessuna prenotazione.</p>'}
 ${osStaffHtml(e,os,concS)}
 <div class="mbt"><button class="s" id="evcsv">${PGICO.i('⬇️')} CSV</button><button class="s" data-close>Chiudi</button></div>`,true);
 const again=()=>{o.close();evStaff(e)};
 osStaffBind(o,e,os,again);
 if(o.querySelector('#evstbook'))o.querySelector('#evstbook').onclick=()=>{o.close();evStaffPrenotaModal(e,ms,ps,occ,()=>evStaff(e))};
 o.querySelectorAll('[data-psost]').forEach(b=>b.onclick=()=>{const p=ps.find(x=>x.id===b.dataset.psost),idx=+b.dataset.oidx,gn=p?nomiOsp(p)[idx-1]:'';if(!p||!gn)return;o.close();evSostituisciModal(e,{tipo:'socio',rif:p.id,indice:idx,nome:gn,stato:p.stato,da:mn(p.member_id)},ms,ps,()=>evStaff(e))});
 o.querySelectorAll('[data-osost]').forEach(b=>b.onclick=()=>{const x=os.find(y=>y.id===b.dataset.osost);if(!x)return;o.close();evSostituisciModal(e,{tipo:'staff',rif:x.id,indice:null,nome:x.nome,stato:'confermata',da:x.inserito_nome||'staff'},ms,ps,()=>evStaff(e))});
 o.querySelectorAll('[data-cap]').forEach(b=>b.onclick=async()=>{const v=await askText('Importo della caparra ricevuta di persona (€):',String(e.caparra??e.quota??'').replace('.',','),'dec');if(v==null)return;const n=+String(v).replace(',','.');if(!/^\d+([.,]\d{1,2})?$/.test(String(v).trim())||n>10000)return modal(PGICO.m('⚠️ «Importo caparra» deve essere un importo in euro (es. 12,50) tra 0 e 10000. Hai scritto: «')+String(v).slice(0,40)+'».',{cancel:false});
  try{await EV.staff(b.dataset.cap,'conferma_caparra',n);toast('Prenotazione confermata');again()}catch(x){toast(evMsg(x))}});
 const impOk=v=>{const t=String(v??'').trim();const n=+t.replace(',','.');return /^\d{1,5}([.,]\d{1,2})?$/.test(t)&&n<=10000?n:null};
 o.querySelectorAll('[data-capfix]').forEach(b=>b.onclick=async()=>{const p=ps.find(x=>x.id===b.dataset.capfix);if(!p)return;const v=await askText('Importo corretto della caparra ricevuta (€):',String(p.caparra_importo??'').replace('.',','),'dec');if(v==null)return;const n=impOk(v);if(n==null)return modal(PGICO.m('⚠️ L\'importo deve essere in euro (es. 12,50) tra 0 e 10000.'),{cancel:false});
  if(!await ask('Correggere la caparra da '+euro(p.caparra_importo)+' a '+euro(n)+'?'))return;
  try{await EV.staff(p.id,'correggi_importo',n);toast('Importo corretto');again()}catch(x){toast(evMsg(x))}});
 o.querySelectorAll('[data-capundo]').forEach(b=>b.onclick=async()=>{const p=ps.find(x=>x.id===b.dataset.capundo);if(!p)return;
  if(!await ask('Annullare la conferma della caparra ('+euro(p.caparra_importo)+')? La prenotazione torna «in attesa di conferma» e mantiene il posto.'))return;
  try{await EV.staff(p.id,'annulla_caparra');toast('Conferma caparra annullata');again()}catch(x){toast(evMsg(x))}});
 o.querySelectorAll('[data-rif]').forEach(b=>b.onclick=async()=>{if(!await ask('Annullare questa prenotazione? Il posto passa al primo in lista d\'attesa.'))return;try{await EV.staff(b.dataset.rif,'rifiuta');toast('Prenotazione annullata');again()}catch(x){toast(evMsg(x))}});
 o.querySelectorAll('[data-pres]').forEach(c=>c.onchange=async()=>{try{await EV.staff(c.dataset.pres,'presente',null,c.checked);toast(c.checked?'Segnato presente':'Presenza tolta')}catch(x){c.checked=!c.checked;toast(evMsg(x))}});
 o.querySelector('#evcsv').onclick=()=>{const c=csvCell;const L=[['Nome','Ospiti','N. ospiti'].concat(hasQO(e)?['Importo atteso']:[],['Stato','Prenotato il','Caparra','Caparra ricevuta da','Caparra il','Presente']).map(c).join(';')].concat(ps.map(p=>[mn(p.member_id),nomiOsp(p).join(', '),nOsp(p)].concat(hasQO(e)?[dovuto(e,nOsp(p)).toFixed(2).replace('.',',')]:[],[(ST[p.stato]||[,p.stato])[1].replace(/^\W+\s/,''),evData(p.created_at),p.caparra_importo,p.caparra_da,p.caparra_at?evData(p.caparra_at):'',p.presente?'Sì':'No']).map(c).join(';'))).concat(os.map(x=>['Ospite: '+x.nome,'','1'].concat(hasQO(e)?[(+e.quota_ospiti||0).toFixed(2).replace('.',',')]:[],['Inserito dallo staff'+(x.inserito_nome?' (da '+x.inserito_nome+')':'') ,evData(x.creato_il),'','','',x.presente?'Sì':'No']).map(c).join(';')));
  const a=document.createElement('a');a.href=URL.createObjectURL(new Blob(['\ufeff'+L.join('\r\n')],{type:'text/csv'}));a.download='prenotati-'+e.titolo.replace(/[^\w-]+/g,'_')+'.csv';document.body.append(a);a.click();a.remove()}}
// "I miei eventi" in fondo al proprio Profilo
async function mieiEventiHtml(){try{const [mine,es]=await Promise.all([EV.mine(),EV.list()]);const u=await DB.remote.user(),me=(await DB.members()).find(m=>u&&m.userId===u.id);const pz=me?await EV.presenze(me.id):{eventi:0,tornei:0};
 const rows=mine.filter(p=>ATTIVE.includes(p.stato)).map(p=>({p,e:es.find(e=>e.id===p.evento_id)})).filter(x=>x.e);
 return`<div class="card" id="mieiev"><h3>${PGICO.i('🎉')} I miei eventi</h3>${rows.map(({p,e})=>`<div class="evrow" data-mev="${e.id}"><div><b>${linkEvent(e.id,e.titolo)}</b><br><small class="muted">${evDay(e.inizio)?linkEvening(evDay(e.inizio),evData(e.inizio)):esc(evData(e.inizio))}</small></div>${stBadge(p.stato)}</div>`).join('')||'<p class="muted">Nessuna prenotazione attiva.</p>'}
 <div class="evtags"><span class="evb ${pz.eventi>=5?'ok':'off'}">${PGICO.i('🎟')} Presente a 5 eventi ${pz.eventi>=5?(PGICO.i('✔')):`(${pz.eventi}/5)`}</span><span class="evb ${pz.tornei>=1?'ok':'off'}">${PGICO.i('🏆')} Torneista ${pz.tornei>=1?(PGICO.i('✔')):'(0/1)'}</span></div>
 <button class="s" id="goev">Vedi tutti gli eventi</button></div>`}catch(e){return''}}
const _serata=views.serata;views.serata=async(...a)=>{await _serata(...a);{V.insertAdjacentHTML('afterbegin',segHtml('serata'));bindSeg();segNuovi()}};
const _profilo=views.profilo;views.profilo=async(...a)=>{await _profilo(...a);if(window._pv||!DB.remote||DB.status!=='online'||!(await DB.remote.user()))return;const h=await mieiEventiHtml();if(!h||location.hash!=='#profilo')return;V.insertAdjacentHTML('beforeend',h);
 $('#goev').onclick=()=>{window._evid=null;go('eventi')};V.querySelectorAll('[data-mev]').forEach(r=>r.onclick=e=>{if(e.target.closest('a'))return;openEvent(r.dataset.mev)})};
views.eventi=eventi;
// v41.27.3 — la schermata dell'evento non si riapre più da sola. Prima, dopo aver chiuso il pannello, l'indirizzo restava #eventi/<id>
// e window._evid restava impostato: ogni ridisegno della lista Eventi (cambio modalità admin/utente, aggiornamento dati, azioni nell'evento) riapriva il pannello.
const evHashEv=()=>/^eventi\/.+/.test(location.hash.slice(1));
let evAuto=evHashEv(),evRichiesta=false; // link #eventi/<id> all'avvio: apre il dettaglio una volta
const evPanelAperto=()=>document.querySelector('.mdl[data-evdetail]');
function evRiempi(o,html){const box=o.querySelector('.mbox'),t=box.querySelector('.mtt');box.innerHTML=(t?t.outerHTML:'')+html}
// il pannello è stato chiuso (Chiudi, tocco fuori, tasto Indietro): via l'id dell'evento dall'indirizzo, senza nuove voci di cronologia
// chiusura sincrona: «Chiudi», tocco fuori e le azioni che chiudono il pannello (o.close) — l'observer arriva solo dopo, a microtask
function evSegnaChiuso(){window._evid=null;evAuto=false;evRichiesta=false}
function evPannelloChiuso(){if(evPanelAperto())return;window._evid=null;evAuto=false;evRichiesta=false;
 if(/^eventi\//.test(location.hash.slice(1))){
  if(String(window._curKey||'').startsWith('eventi/'))window._curKey='eventi';
  // v41.27.3 — se la voce precedente della cronologia è già la lista #eventi (pannello aperto da lì), si torna a quella voce invece di
  // riscrivere questa: altrimenti restano due #eventi di fila e un Indietro sembra non fare nulla. Altrimenti (link condiviso, avvio) si riscrive.
  if(evPrecLista()){history.back();return}
  history.replaceState(history.state,'',location.pathname+location.search+'#eventi')}}
// la voce precedente della cronologia è #eventi? (Navigation API, solo voci dello stesso documento; se non disponibile: no)
function evPrecLista(){try{const nv=window.navigation;if(!nv||!nv.currentEntry)return false;const i=nv.currentEntry.index;if(!(i>0))return false;
  const e=nv.entries()[i-1];if(!e||!e.sameDocument)return false;const u=new URL(e.url);return u.pathname===location.pathname&&u.search===location.search&&u.hash==='#eventi'}catch(x){return false}}
let evAttesaPop=false;
new MutationObserver(ms=>{for(const m of ms)for(const n of m.removedNodes)if(n.nodeType===1&&n.matches&&n.matches('.mdl[data-evdetail]')){
  // «Chiudi»/tocco fuori: il pannello sparisce prima che history.back() tolga la voce del pannello; si aspetta quel popstate per non riscrivere la voce sbagliata
  if(history.state&&history.state.ov)evAttesaPop=true;else evPannelloChiuso()}}).observe(document.body,{childList:true});
addEventListener('popstate',()=>{if(evAttesaPop){evAttesaPop=false;evPannelloChiuso()}});
// nuova navigazione verso un evento (tocco su un evento, link interno, Avanti del browser): il dettaglio si apre una volta
addEventListener('hashchange',()=>{if(evHashEv()){evAuto=true;evRichiesta=true;
  // se la lista Eventi è già stata ridisegnata per questo indirizzo (senza pannello), apre ora il dettaglio, una volta sola
  setTimeout(()=>{if(evRichiesta&&window._cur==='eventi'&&!evPanelAperto()&&!document.body.classList.contains('gate'))eventi()},0)}});
{const _oe=openEvent;openEvent=function(id){evAuto=true;return _oe(id)}}
