// v41.29.1 — Suggerimenti anonimi: tab «Idee» nella Community (community.js lo monta in #sgw).
// Socio: modulo + stato del proprio suggerimento (uno attivo alla volta). Staff: solo una scheda con i «da valutare»;
// toccandola si apre una finestra a tutto schermo con ricerca, filtri (stato, periodo, nascosti per il superadmin), ordine, cambio stato.
// Il superadmin può nascondere un messaggio offensivo e solo allora rivelarne l'autore; il registro delle consultazioni sta nella finestra.
// Le regole vere sono nel database (aggiornamento 0003); qui ogni dato passa da esc(). L'autore non arriva mai allo staff.
(function(){
const NOTA='Nessuna idea è troppo piccola! Il tuo suggerimento arriva allo staff senza il tuo nome. Solo il responsabile dell\'app può risalire a chi l\'ha scritto, e solo se il messaggio contiene offese.';
const ST={nuovo:[PGICO.m('🆕 Nuovo'),'t'],valutazione:[PGICO.m('🔎 In valutazione'),'pend'],fatto:[PGICO.m('✅ Fatto'),'ok'],scartato:[PGICO.m('✖ Scartato'),'off']};
const CHIP={tutti:'Tutti',nuovo:'Nuovi',valutazione:'In valutazione',fatto:'Fatti',scartato:'Scartati'};
const PER={tutti:['Periodo: sempre',0],'7':['Ultimi 7 giorni',7],'30':['Ultimi 30 giorni',30],'90':['Ultimi 90 giorni',90]};
const ORD={nuovi:'Più recenti',vecchi:'Più vecchi'};
const NASC={visibili:'Nascosti: no',nascosti:'Solo nascosti',tutti:'Nascosti: inclusi'};
const MAX=1000;
const SG={mio:null,staff:null,log:null,riv:{},bozza:'',f:{q:'',st:'tutti',per:'tutti',ord:'nuovi',nasc:'visibili'}};
const cl=()=>window.CP_CLIENT||(typeof DB!=='undefined'&&DB.remote&&DB.remote.client)||null;
async function rpc(f,a){const c=cl();if(!c)throw new Error('Connessione assente');const {data,error}=await c.rpc(f,a||{});if(error)throw error;return data}
const msg=e=>PGICO.m('⚠️')+' '+String((e&&e.message)||e||'Errore');
const dt=t=>{try{return new Date(t).toLocaleString('it-IT',{day:'numeric',month:'short',year:'numeric',hour:'2-digit',minute:'2-digit'})}catch(_){return''}};
const badge=s=>ST[s]?`<span class="evb ${ST[s][1]}">${ST[s][0]}</span>`:'';
const staffOn=()=>typeof adminMode==='function'&&adminMode();
const isStaffView=()=>!!(staffOn()&&SG.staff);
const norm=s=>String(s||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
async function load(){SG.mio=null;SG.staff=null;try{SG.mio=await rpc('suggerimenti_miei')}catch(e){SG.mio=null}
 if(staffOn()){try{SG.staff=await rpc('suggerimenti_staff')}catch(e){SG.staff=null}}}
const ok=()=>!!(SG.mio||SG.staff);
const lista=()=>(SG.staff&&SG.staff.lista)||[];
const count=()=>isStaffView()?lista().filter(x=>x.stato==='nuovo'&&!x.nascosto).length:0;
// filtro puro (testabile): q = parole tutte presenti nel testo (senza accenti e maiuscole)
function filtra(L,f,sup,now){now=now||Date.now();const ws=norm(f.q).split(/\s+/).filter(Boolean),days=(PER[f.per]||PER.tutti)[1];
 let R=L.filter(x=>{if(f.st&&f.st!=='tutti'&&x.stato!==f.st)return false;
  if(days&&!(new Date(x.creato_il).getTime()>=now-days*864e5))return false;
  if(sup){if(f.nasc==='visibili'&&x.nascosto)return false;if(f.nasc==='nascosti'&&!x.nascosto)return false}else if(x.nascosto)return false;
  if(ws.length){const t=norm(x.testo);if(!ws.every(w=>t.includes(w)))return false}
  return true});
 R.sort((a,b)=>(new Date(a.creato_il)-new Date(b.creato_il))*(f.ord==='vecchi'?1:-1));return R}
// ---- tab
function mioHtml(){const d=SG.mio;if(!d)return'';const u=d.ultimo;
 const mio=u?`<div class="sgmio" id="sgmio"><div class="muted sm">Il tuo ultimo suggerimento · ${esc(dt(u.creato_il))}</div><p class="sgtxt">${esc(u.testo)}</p><div>Stato: ${badge(u.stato)}${u.nascosto?' <span class="evb off">Nascosto dal responsabile</span>':''}</div></div>`:'';
 const form=d.puo_inviare?`<label for="sgtxt" class="sr">Il tuo suggerimento</label><textarea id="sgtxt" maxlength="${MAX}" rows="3" placeholder="Scrivi qui il tuo suggerimento…">${esc(SG.bozza)}</textarea>
  <div class="sgfoot"><span class="muted sm" id="sgcnt">${SG.bozza.length}/${MAX}</span><button type="button" class="p" id="sginvia">${PGICO.i('📨')} Invia suggerimento</button></div>`
  :`<p class="muted sm" id="sgblocco">Hai già un suggerimento in attesa. Potrai inviarne un altro quando lo staff lo avrà messo «in valutazione», «fatto» o «scartato».</p>`;
 return `<section class="card sg" id="suggerimenti"><h3>${PGICO.i('💡')} Suggerimenti</h3>${mio}${form}<p class="muted sm sgnota" id="sgnota">${esc(NOTA)}</p></section>`}
function cardHtml(){const L=lista(),n=count(),tot=L.filter(x=>!x.nascosto).length;
 return `<section class="card sgcard" id="sgcard" role="button" tabindex="0" aria-label="${n} suggerimenti da valutare. Apri"><div class="n">${n}</div><div class="sgct"><div class="t">da valutare</div><div class="s">${tot?`Tocca per aprire i suggerimenti (${tot} in totale)`:'Ancora nessun suggerimento'}</div></div><span class="sgch" aria-hidden="true">›</span></section>`}
function tabHtml(){return isStaffView()?cardHtml():mioHtml()}
function paint(){const b=document.getElementById('sgw');if(!b)return;b.innerHTML=tabHtml();bindTab(b);if(window.CM413&&CM413.sgBadge)CM413.sgBadge()}
async function draw(){await load();paint()}
function bindTab(b){if(b._sg)return;b._sg=1;
 b.addEventListener('input',ev=>{if(ev.target.id==='sgtxt'){SG.bozza=ev.target.value.slice(0,MAX);const c=document.getElementById('sgcnt');if(c)c.textContent=SG.bozza.length+'/'+MAX}});
 b.addEventListener('click',async ev=>{if(ev.target.closest('#sgcard'))return apri();const bt=ev.target.closest('#sginvia');if(!bt)return;
  const v=String((document.getElementById('sgtxt')||{}).value||'').trim();if(!v)return toast('Scrivi il tuo suggerimento');if(v.length>MAX)return toast('Massimo '+MAX+' caratteri');
  bt.disabled=true;try{await rpc('suggerimento_invia',{p_testo:v});SG.bozza='';toast('Suggerimento inviato, grazie!')}catch(e){toast(msg(e));bt.disabled=false}return draw()});
 b.addEventListener('keydown',ev=>{if((ev.key==='Enter'||ev.key===' ')&&ev.target.id==='sgcard'){ev.preventDefault();apri()}})}
// ---- finestra dello staff
let OV=null,prevFocus=null;
const sup=()=>!!(SG.staff&&SG.staff.superadmin);
function chipsHtml(){const base=Object.assign({},SG.f,{st:'tutti'}),R=filtra(lista(),base,sup()),c={tutti:R.length};Object.keys(ST).forEach(k=>c[k]=R.filter(x=>x.stato===k).length);
 return Object.keys(CHIP).map(k=>`<button type="button" data-sgf="${k}" aria-pressed="${SG.f.st===k}" class="${SG.f.st===k?'on':''}">${CHIP[k]} ${c[k]}</button>`).join('')}
function rowHtml(x){const s=sup();
 return `<div class="sgrow${x.nascosto?' off':''}" data-sg="${esc(x.id)}"><div class="muted sm">${esc(dt(x.creato_il))}${x.nascosto?' · nascosto':''}</div><p class="sgtxt">${esc(x.testo)}</p>
  <label class="sr" for="sgst-${esc(x.id)}">Stato</label><select class="sgsel" id="sgst-${esc(x.id)}" data-sgst="${esc(x.id)}">${Object.keys(ST).map(k=>`<option value="${k}"${k===x.stato?' selected':''}>${ST[k][0]}</option>`).join('')}</select>
  ${s?`<div class="sgbtns"><button type="button" class="s" data-sgh="${esc(x.id)}" data-on="${x.nascosto?'0':'1'}">${x.nascosto?PGICO.i('👁️')+' Ripristina':PGICO.i('🚫')+' Nascondi'}</button>${x.nascosto?`<button type="button" class="s" data-sgr="${esc(x.id)}">${PGICO.i('🔍')} Mostra autore</button>`:''}</div>`:''}
  ${s&&SG.riv[x.id]?`<div class="sgriv" data-sgriv="${esc(x.id)}">Autore: <b>${esc(SG.riv[x.id])}</b> <span class="muted sm">(consultazione registrata)</span></div>`:''}</div>`}
function paintList(){if(!OV)return;const R=filtra(lista(),SG.f,sup());
 OV.querySelector('#sgchips').innerHTML=chipsHtml();
 OV.querySelector('#sgcnt2').textContent=R.length+(R.length===1?' risultato':' risultati');
 OV.querySelector('#sgl').innerHTML=R.length?R.map(rowHtml).join(''):'<p class="muted">Nessun suggerimento con questi filtri.</p>'}
function logHtml(){return (SG.log||[]).map(l=>`<div class="muted sm">${esc(dt(l.quando))} · ${esc({rivelato:'autore rivelato',nascosto:'nascosto',ripristinato:'ripristinato'}[l.azione]||l.azione)} · ${esc(l.chi||'—')}</div>`).join('')||'<p class="muted sm">Nessuna voce.</p>'}
async function caricaLog(){if(!OV||!sup())return;const d=OV.querySelector('#sglogd');if(!d||!d.open)return;try{SG.log=await rpc('suggerimenti_log_lista')}catch(e){SG.log=[];toast(msg(e))}OV.querySelector('#sglogl').innerHTML=logHtml()}
function opts(o,sel){return Object.keys(o).map(k=>`<option value="${k}"${k===sel?' selected':''}>${esc(Array.isArray(o[k])?o[k][0]:o[k])}</option>`).join('')}
function apri(){if(OV||!SG.staff)return;prevFocus=document.activeElement;const o=document.createElement('div');o.className='sgov';o.id='sgov';o.setAttribute('role','dialog');o.setAttribute('aria-modal','true');o.setAttribute('aria-labelledby','sgovt');
 o.innerHTML=`<div class="sgovin"><div class="sgovh"><h3 id="sgovt">${PGICO.i('💡')} Suggerimenti</h3><button type="button" class="s" id="sgclose">${PGICO.i('✕')} Chiudi</button></div>
 <input type="search" id="sgq" maxlength="100" autocomplete="off" placeholder="Cerca nel testo…" aria-label="Cerca nei suggerimenti" value="${esc(SG.f.q)}">
 <div class="sgchips" id="sgchips" role="group" aria-label="Filtra per stato"></div>
 <div class="sgrow2"><select id="sgper" aria-label="Periodo">${opts(PER,SG.f.per)}</select><select id="sgord" aria-label="Ordine">${opts(ORD,SG.f.ord)}</select></div>
 ${sup()?`<div class="sgrow2"><select id="sgnasc" aria-label="Messaggi nascosti">${opts(NASC,SG.f.nasc)}</select></div>`:''}
 <div class="muted sm" id="sgcnt2" aria-live="polite"></div><div id="sgl"></div>
 ${sup()?`<details id="sglogd" class="sglogd"><summary><b>${PGICO.i('📜')} Registro consultazioni autori</b></summary><div id="sglogl" class="sglog"></div></details>`:''}</div>`;
 document.body.append(o);OV=o;document.body.classList.add('sgovopen');paintList();
 const chiudi=()=>chiudiOv(true);
 o.querySelector('#sgclose').onclick=chiudi;
 o._esc=ev=>{if(ev.key==='Escape'&&!document.querySelector('.mdl'))chiudi()};document.addEventListener('keydown',o._esc);
 o._hc=()=>chiudiOv(false);addEventListener('hashchange',o._hc);
 o.addEventListener('input',ev=>{if(ev.target.id==='sgq'){SG.f.q=ev.target.value.slice(0,100);paintList()}});
 o.addEventListener('toggle',ev=>{if(ev.target.id==='sglogd')caricaLog()},true);
 o.addEventListener('change',async ev=>{const t=ev.target;
  if(t.id==='sgper'&&PER[t.value]){SG.f.per=t.value;return paintList()}if(t.id==='sgord'&&ORD[t.value]){SG.f.ord=t.value;return paintList()}if(t.id==='sgnasc'&&NASC[t.value]){SG.f.nasc=t.value;return paintList()}
  const s=t.closest('[data-sgst]');if(!s||!ST[s.value])return;const x=lista().find(y=>y.id===s.dataset.sgst);
  try{await rpc('suggerimento_stato',{p_id:s.dataset.sgst,p_stato:s.value});if(x){x.stato=s.value;x.stato_il=new Date().toISOString()}toast('Stato aggiornato')}catch(e){toast(msg(e));try{SG.staff=await rpc('suggerimenti_staff')}catch(_){}}paintList()});
 o.addEventListener('click',async ev=>{const b=ev.target.closest('button');if(!b)return;
  if(b.dataset.sgf&&CHIP[b.dataset.sgf]){SG.f.st=b.dataset.sgf;return paintList()}
  if(b.dataset.sgh){const on=b.dataset.on==='1';if(on&&!await ask('Nascondere questo suggerimento? Non sarà più visibile allo staff. Solo dopo averlo nascosto potrai vederne l\'autore.'))return;
   try{await rpc('suggerimento_nascondi',{p_id:b.dataset.sgh,p_nascosto:on});const x=lista().find(y=>y.id===b.dataset.sgh);if(x)x.nascosto=on;toast(on?'Suggerimento nascosto':'Suggerimento ripristinato')}catch(e){toast(msg(e))}paintList();return caricaLog()}
  if(b.dataset.sgr){if(!await ask('Mostrare chi ha scritto questo messaggio? La consultazione viene registrata.'))return;
   try{const a=await rpc('suggerimento_rivela',{p_id:b.dataset.sgr});SG.riv[b.dataset.sgr]=[a&&a.nome,a&&a.soprannome?'«'+a.soprannome+'»':'',a&&a.email].filter(Boolean).join(' · ')||'Account non più collegato a un socio'}catch(e){toast(msg(e))}paintList();return caricaLog()}});
 const q=o.querySelector('#sgclose');if(q)q.focus()}
function chiudiOv(ripristina){if(!OV)return;const o=OV;OV=null;document.removeEventListener('keydown',o._esc);removeEventListener('hashchange',o._hc);o.remove();document.body.classList.remove('sgovopen');
 SG.riv={};if(ripristina){paint();try{if(prevFocus&&prevFocus.isConnected)prevFocus.focus()}catch(_){}}}
window.SG41={SG,NOTA,load,draw,paint,ok,count,filtra,html:tabHtml,open:apri,close:()=>chiudiOv(false)};
})();
