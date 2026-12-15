// v41.29.0 — BP-41 Suggerimenti anonimi nella scheda Community.
// Il socio invia un suggerimento e ne segue lo stato; può inviarne un altro solo quando il precedente non è più «nuovo».
// Lo staff legge la lista senza autore e cambia lo stato. Il superadmin può nascondere un messaggio offensivo e solo allora
// rivelarne l'autore (ogni rivelazione è registrata). Le regole vere sono nel database (aggiornamento 0003); qui ogni dato passa da esc().
(function(){
const NOTA='Nessuna idea è troppo piccola! Il tuo suggerimento arriva allo staff senza il tuo nome. Solo il responsabile dell\'app può risalire a chi l\'ha scritto, e solo se il messaggio contiene offese.';
const ST={nuovo:[PGICO.m('🆕 Nuovo'),'t'],valutazione:[PGICO.m('🔎 In valutazione'),'pend'],fatto:[PGICO.m('✅ Fatto'),'ok'],scartato:[PGICO.m('✖ Scartato'),'off']};
const MAX=1000;
const SG={mio:null,staff:null,aperto:false,log:null,logAperto:false,riv:{},bozza:''};
const cl=()=>window.CP_CLIENT||(typeof DB!=='undefined'&&DB.remote&&DB.remote.client)||null;
async function rpc(f,a){const c=cl();if(!c)throw new Error('Connessione assente');const {data,error}=await c.rpc(f,a||{});if(error)throw error;return data}
const msg=e=>{const m=String((e&&e.message)||e||'Errore');return PGICO.m('⚠️')+' '+m};
const dt=t=>{try{return new Date(t).toLocaleString('it-IT',{day:'numeric',month:'short',year:'numeric',hour:'2-digit',minute:'2-digit'})}catch(_){return''}};
const badge=s=>ST[s]?`<span class="evb ${ST[s][1]}">${ST[s][0]}</span>`:'';
const staffOn=()=>typeof adminMode==='function'&&adminMode();
async function load(){try{SG.mio=await rpc('suggerimenti_miei')}catch(e){SG.mio=null}
 if(staffOn()){try{SG.staff=await rpc('suggerimenti_staff')}catch(e){SG.staff=null}}else SG.staff=null}
function mioHtml(){const d=SG.mio;if(!d)return'';const u=d.ultimo;
 const mio=u?`<div class="sgmio" id="sgmio"><div class="muted sm">Il tuo ultimo suggerimento · ${esc(dt(u.creato_il))}</div><p class="sgtxt">${esc(u.testo)}</p><div>Stato: ${badge(u.stato)}${u.nascosto?' <span class="evb off">Nascosto dal responsabile</span>':''}</div></div>`:'';
 const form=d.puo_inviare?`<label for="sgtxt" class="sr">Il tuo suggerimento</label><textarea id="sgtxt" maxlength="${MAX}" rows="3" placeholder="Scrivi qui il tuo suggerimento…">${esc(SG.bozza)}</textarea>
  <div class="sgfoot"><span class="muted sm" id="sgcnt">${SG.bozza.length}/${MAX}</span><button type="button" class="p" id="sginvia">${PGICO.i('📨')} Invia suggerimento</button></div>`
  :`<p class="muted sm" id="sgblocco">Hai già un suggerimento in attesa. Potrai inviarne un altro quando lo staff lo avrà messo «in valutazione», «fatto» o «scartato».</p>`;
 return mio+form}
function staffHtml(){const s=SG.staff;if(!s)return'';const L=s.lista||[],sup=!!s.superadmin;
 const nuovi=L.filter(x=>x.stato==='nuovo'&&!x.nascosto).length;
 const row=x=>`<div class="sgrow${x.nascosto?' off':''}" data-sg="${esc(x.id)}"><div class="muted sm">${esc(dt(x.creato_il))}${x.nascosto?' · nascosto':''}</div><p class="sgtxt">${esc(x.testo)}</p>
  <div class="row sgact"><label class="sr" for="sgst-${esc(x.id)}">Stato</label><select id="sgst-${esc(x.id)}" data-sgst="${esc(x.id)}">${Object.keys(ST).map(k=>`<option value="${k}"${k===x.stato?' selected':''}>${ST[k][0]}</option>`).join('')}</select>
  ${sup?`<button type="button" class="s" data-sgh="${esc(x.id)}" data-on="${x.nascosto?'0':'1'}">${x.nascosto?PGICO.i('👁️')+' Ripristina':PGICO.i('🚫')+' Nascondi'}</button>`:''}
  ${sup&&x.nascosto?`<button type="button" class="s" data-sgr="${esc(x.id)}">${PGICO.i('🔍')} Mostra autore</button>`:''}</div>
  ${sup&&SG.riv[x.id]?`<div class="sgriv" data-sgriv="${esc(x.id)}">Autore: <b>${esc(SG.riv[x.id])}</b> <span class="muted sm">(consultazione registrata)</span></div>`:''}</div>`;
 return `<details class="sgstaff" id="sgstaff"${SG.aperto?' open':''}><summary><b>${PGICO.i('🛠️')} Suggerimenti ricevuti (staff): ${L.length}</b>${nuovi?` · <span class="evb t">${nuovi} nuovi</span>`:''}</summary>
  ${L.length?L.map(row).join(''):'<p class="muted">Ancora nessun suggerimento.</p>'}
  ${sup?`<button type="button" class="s" id="sglog">${PGICO.i('📜')} Registro consultazioni autori</button>${SG.logAperto?`<div class="sglog" id="sglogl">${(SG.log||[]).map(l=>`<div class="muted sm">${esc(dt(l.quando))} · ${esc({rivelato:'autore rivelato',nascosto:'nascosto',ripristinato:'ripristinato'}[l.azione]||l.azione)} · ${esc(l.chi||'—')}</div>`).join('')||'<p class="muted sm">Nessuna voce.</p>'}</div>`:''}`:''}</details>`}
function html(){return `<section class="card sg" id="suggerimenti"><h3>${PGICO.i('💬')} Suggerimenti</h3>${mioHtml()}<p class="muted sm sgnota" id="sgnota">${esc(NOTA)}</p>${staffHtml()}</section>`}
async function draw(){await load();const b=$('#suggerimenti');if(b){b.outerHTML=html();bind()}}
function bind(){const box=$('#suggerimenti');if(!box||box._sg)return;box._sg=1;
 box.addEventListener('input',ev=>{if(ev.target.id==='sgtxt'){SG.bozza=ev.target.value.slice(0,MAX);const c=$('#sgcnt');if(c)c.textContent=SG.bozza.length+'/'+MAX}});
 box.addEventListener('toggle',ev=>{if(ev.target.id==='sgstaff')SG.aperto=ev.target.open},true);
 box.addEventListener('change',async ev=>{const s=ev.target.closest('[data-sgst]');if(!s)return;if(!ST[s.value])return;
  try{await rpc('suggerimento_stato',{p_id:s.dataset.sgst,p_stato:s.value});toast('Stato aggiornato')}catch(e){toast(msg(e))}SG.aperto=true;draw()});
 box.addEventListener('click',async ev=>{const b=ev.target.closest('button');if(!b)return;
  if(b.id==='sginvia'){const t=($('#sgtxt')||{}).value||'';const v=t.trim();if(!v)return toast('Scrivi il tuo suggerimento');if(v.length>MAX)return toast('Massimo '+MAX+' caratteri');
   b.disabled=true;try{await rpc('suggerimento_invia',{p_testo:v});SG.bozza='';toast('Suggerimento inviato, grazie!')}catch(e){toast(msg(e));b.disabled=false}return draw()}
  if(b.dataset.sgh){const on=b.dataset.on==='1';if(on&&!await ask('Nascondere questo suggerimento? Non sarà più visibile allo staff. Solo dopo averlo nascosto potrai vederne l\'autore.'))return;
   try{await rpc('suggerimento_nascondi',{p_id:b.dataset.sgh,p_nascosto:on});toast(on?'Suggerimento nascosto':'Suggerimento ripristinato')}catch(e){toast(msg(e))}SG.aperto=true;return draw()}
  if(b.dataset.sgr){if(!await ask('Mostrare chi ha scritto questo messaggio? La consultazione viene registrata.'))return;
   try{const a=await rpc('suggerimento_rivela',{p_id:b.dataset.sgr});SG.riv[b.dataset.sgr]=[a&&a.nome,a&&a.soprannome?'«'+a.soprannome+'»':'',a&&a.email].filter(Boolean).join(' · ')||'Account non più collegato a un socio'}catch(e){toast(msg(e))}SG.aperto=true;return draw()}
  if(b.id==='sglog'){SG.logAperto=!SG.logAperto;if(SG.logAperto){try{SG.log=await rpc('suggerimenti_log_lista')}catch(e){SG.log=[];toast(msg(e))}}SG.aperto=true;return draw()}})}
const _g=views.giocatori;views.giocatori=async function(...a){const r=await _g.apply(this,a);if(a[0])return r;
 if(!cl()||typeof DB==='undefined'||DB.status!=='online')return r;
 await load();const old=$('#suggerimenti');if(old)old.remove();V.insertAdjacentHTML('beforeend',html());bind();return r};
window.SG41={SG,NOTA,draw,html};
})();
