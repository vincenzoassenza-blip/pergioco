const romeToday=()=>new Intl.DateTimeFormat('en-CA',{timeZone:'Europe/Rome'}).format(new Date());
function romeEveningDate(at){
  const z=at instanceof Date?at:new Date();
  const p=new Intl.DateTimeFormat('en-GB',{timeZone:'Europe/Rome',year:'numeric',month:'2-digit',day:'2-digit',hour:'2-digit',hourCycle:'h23'}).formatToParts(z);
  const g=t=>p.find(x=>x.type===t).value;
  let y=+g('year'),m=+g('month'),d=+g('day'),h=+g('hour');
  const iso=(Y,M,D)=>`${Y}-${String(M).padStart(2,'0')}-${String(D).padStart(2,'0')}`;
  if(h<8){const x=new Date(Date.UTC(y,m-1,d));x.setUTCDate(x.getUTCDate()-1);return iso(x.getUTCFullYear(),x.getUTCMonth()+1,x.getUTCDate())}
  return iso(y,m,d);
}
function nameNorm(s){return String(s||'').normalize('NFKD').replace(/\p{M}/gu,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim()}
function nameTokens(n,c){return nameNorm([n,c].filter(Boolean).join(' ')).split(/\s+/).filter(Boolean).sort().join(' ')}
function namesMatch(a,b,c,d){const x=nameTokens(a,b),y=nameTokens(c,d);return!!x&&x===y}
// immagini non caricabili (cover, locandine, icone): si nascondono invece di mostrare l'icona rotta o il testo alternativo
document.addEventListener('error',e=>{const t=e.target;if(t&&t.tagName==='IMG')t.classList.add('imgko')},true);
const START=location.hash;
const $=s=>document.querySelector(s),V=$('#view');
const CLK=('<span class="ico-clk" aria-hidden="true">'+PGICO.i('🕒')+'</span>');
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const fmtTimeOpts={timeZone:'Europe/Rome',hour:'2-digit',minute:'2-digit',hourCycle:'h23'};
const toRomeInput=iso=>{if(!iso||isNaN(new Date(iso)))return'';return new Date(iso).toLocaleString('sv-SE',{timeZone:'Europe/Rome'}).slice(0,16).replace(' ','T')};
function fromRomeInput(v){if(!v||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}/.test(v))return null;const[d,tm]=v.split('T'),[y,mo,da]=d.split('-').map(Number),[h,mi]=tm.split(':').map(Number);const g=Date.UTC(y,mo-1,da,h,mi);const w=new Date(g).toLocaleString('sv-SE',{timeZone:'Europe/Rome'}).replace(' ','T')+'Z';return new Date(g-(Date.parse(w)-g)).toISOString()}
function time24Html(id,val,req){val=String(val||'');const ok=/^([01]\d|2[0-3]):[0-5]\d$/.test(val),h=ok?val.slice(0,2):'',m=ok?val.slice(3,5):'';
 const ho=[...Array(24)].map((_,i)=>String(i).padStart(2,'0')),mi=[...Array(60)].map((_,i)=>String(i).padStart(2,'0'));
 return `<span class="t24" id="${id}-wrap"><select id="${id}-h" aria-label="Ore"${req?' required':''}><option value="">--</option>${ho.map(x=>`<option value="${x}"${x===h?' selected':''}>${x}</option>`).join('')}</select><span class="t24sep" aria-hidden="true">:</span><select id="${id}-m" aria-label="Minuti"${req?' required':''}><option value="">--</option>${mi.map(x=>`<option value="${x}"${x===m?' selected':''}>${x}</option>`).join('')}</select></span>`}
function time24Val(id){const h=document.getElementById(id+'-h'),m=document.getElementById(id+'-m');if(!h||!m||!h.value||!m.value)return'';return h.value+':'+m.value}
function dateTime24Html(id,val,req){const d=val&&/^\d{4}-\d{2}-\d{2}/.test(val)?val.slice(0,10):'',tm=val&&val.length>=16?val.slice(11,16):'';
 return `<div class="dt24" id="${id}-dt"><input type="date" id="${id}-d" lang="it"${req?' required':''} value="${esc(d)}">${time24Html(id,tm,req)}</div>`}
function dateTime24Val(id){const d=document.getElementById(id+'-d')&&document.getElementById(id+'-d').value,tm=time24Val(id);return d&&tm?d+'T'+tm:''}

const GIORNI=['Domenica','Lunedì','Martedì','Mercoledì','Giovedì','Venerdì','Sabato'];
const isoOk=d=>{d=String(d??'');if(!/^\d{4}-\d{2}-\d{2}$/.test(d))return false;const x=new Date(d+'T12:00');return !isNaN(x)&&x.toLocaleDateString('sv-SE')===d};
const dayName=d=>isoOk(String(d??'').slice(0,10))?GIORNI[new Date(String(d).slice(0,10)+'T12:00').getDay()]:'';
const dayLbl=d=>{if(!isoOk(d))return '';const x=new Date(d+'T12:00');return GIORNI[x.getDay()]+' '+x.getDate()+'/'+(x.getMonth()+1)};
const fmt=d=>{const x=new Date(String(d??'').slice(0,10)+'T12:00');return isNaN(x)?'—':x.toLocaleDateString('it-IT',{day:'numeric',month:'short',year:'numeric'})};
const toast=(t,err)=>{const e=document.createElement('div');e.className='toast'+(err?' toast-err':'');e.textContent=t;e.setAttribute('role',err?'alert':'status');e.onclick=()=>e.remove();document.body.append(e);setTimeout(()=>e.remove(),Math.min(9000,Math.max(2200,String(t).length*55)))};
// Mostra/nascondi password. Su iOS, e dopo un incolla da gestore password, il
// cambio di type sul campo può essere ignorato: in quel caso si clona il campo.
function revealPw(el,show){
  if(!el)return;
  const want=show?'text':'password';
  const v=el.value,start=el.selectionStart,end=el.selectionEnd,had=document.activeElement===el;
  const ac=el.getAttribute('autocomplete');
  try{el.setAttribute('autocomplete','off')}catch(_){}
  try{el.type=want}catch(_){}
  if(el.type!==want){try{el.setAttribute('type',want)}catch(_){}}
  let cur=el;
  if(el.type!==want){
    const n=el.cloneNode(false);
    n.removeAttribute('type');
    n.type=want;n.setAttribute('type',want);n.value=v;
    el.replaceWith(n);cur=n;
  }
  if(cur.value!==v)cur.value=v;
  if(had){try{cur.focus({preventScroll:true});if(start!=null&&end!=null)cur.setSelectionRange(start,end)}catch(_){}}
  if(ac)try{cur.setAttribute('autocomplete',ac)}catch(_){}
  return cur;
}
function bindPwShow(cb,ids){
  if(!cb)return;
  const apply=()=>(ids||[]).forEach(id=>{
    const i=typeof id==='string'?document.getElementById(String(id).replace(/^#/,'')):id;
    revealPw(i,!!cb.checked);
  });
  cb.addEventListener('change',apply);
  const lab=cb.closest('label');
  if(lab){
    if(cb.id&&!lab.getAttribute('for'))lab.setAttribute('for',cb.id);
    lab.addEventListener('click',e=>{
      if(e.target===cb)return;
      const before=cb.checked;
      setTimeout(()=>{if(cb.checked===before)cb.checked=!before;apply()},0);
    });
  }
}

// v14 — filtro temporale per Record e Statistiche (ricordato sul dispositivo)
// v41.9.1 — filtri Gestione Partite: combinabili, senza cambiare il periodo delle altre pagine.
function gestionePlaysFilter(plays,f,today){
 const now=new Date(today+'T12:00:00Z'),from=new Date(now);from.setUTCMonth(from.getUTCMonth()-1);
 const lower=f.period==='month'?from.toISOString().slice(0,10):f.period==='year'?today.slice(0,4)+'-01-01':f.period==='custom'?f.from:'';
 const upper=f.period==='custom'?f.to:(f.period==='all'?'':today);
 return plays.filter(p=>(!f.game||p.gameId===f.game)&&(!f.member||(p.players||[]).some(x=>x.memberId===f.member))&&(!lower||p.date>=lower)&&(!upper||p.date<=upper))
  .slice().sort((a,b)=>String(b.date).localeCompare(String(a.date))||String(a.id).localeCompare(String(b.id)));
}
const PF_K='pergioco-periodo',PF_L={all:'Sempre','1m':'Ultimo mese','3m':'Ultimi 3 mesi',y:'Anno corrente',c:'Personalizzato'};
const pfGet=()=>{try{return JSON.parse(localStorage.getItem(PF_K))||{k:'all'}}catch(e){return{k:'all'}}};
function pfRange(){const f=pfGet(),t=new Date(),iso=d=>d.toISOString().slice(0,10),m=n=>{const d=new Date(t);d.setMonth(d.getMonth()-n);return iso(d)};
 if(f.k==='1m')return[m(1),iso(t)];if(f.k==='3m')return[m(3),iso(t)];if(f.k==='y')return[t.getFullYear()+'-01-01',t.getFullYear()+'-12-31'];if(f.k==='c')return[f.da||'0000-01-01',f.a||'9999-12-31'];return null}
const pfIn=d=>{const r=pfRange();return!r||(d&&d.slice(0,10)>=r[0]&&d.slice(0,10)<=r[1])};
const pf=l=>l.filter(x=>pfIn(x.date||x.createdAt));
function pfHtml(){const f=pfGet(),r=pfRange();return`<div class="card pfbar"><div class="pfchips">${Object.keys(PF_L).map(k=>`<button class="chip pick${f.k===k?' on':''}" data-pf="${k}">${PF_L[k]}</button>`).join('')}</div>
 ${f.k==='c'?`<div class="row" style="margin-top:8px"><div><label>Da</label><input type="date" id="pfda" value="${f.da||''}"></div><div><label>A</label><input type="date" id="pfa" value="${f.a||''}"></div></div>`:''}
 <div class="muted" style="font-size:12px;margin-top:6px">${PGICO.i('📅')} ${r?`Dati dal ${fmt(r[0].startsWith('0000')?'2000-01-01':r[0])} al ${fmt(r[1].startsWith('9999')?romeEveningDate():r[1])}`:'Tutti i dati'}</div></div>`}
function pfSet(o){localStorage.setItem(PF_K,JSON.stringify({...pfGet(),...o}));const y=scrollY;views[window._cur||'record']();setTimeout(()=>scrollTo(0,y),50)}
document.addEventListener('click',e=>{const b=e.target.closest('[data-pf]');if(b)pfSet({k:b.dataset.pf})});
document.addEventListener('change',e=>{if(e.target.id==='pfda'||e.target.id==='pfa'){const da=$('#pfda').value,aa=$('#pfa').value;if(da&&aa&&da>aa){e.target.classList.add('bad');return modal(PGICO.m('⚠️ La data «Da» deve essere precedente alla data «A».'),{cancel:false})}pfSet({da,a:aa})}});
// v14 — campi numerici: solo cifre durante digitazione/incolla + validazione al salvataggio
const NUMK={int:['numeric','un numero intero'],dig:['numeric','un numero'],dec:['decimal','un importo (es. 12,50)'],sdec:['decimal','un numero (anche negativo o con decimali)']};
const nA=(k,min,max,label,extra='')=>` type="text" inputmode="${NUMK[k][0]}" data-num="${k}"${min!=null?` data-min="${min}"`:''}${max!=null?` data-max="${max}"`:''} data-label="${label}" autocomplete="off"${extra}`;
function numClean(v,k){v=String(v??'');if(k==='int'||k==='dig')return v.replace(/\D/g,'');const neg=k==='sdec'&&/^\s*-/.test(v);v=v.replace(/[^0-9.,]/g,'');const i=v.search(/[.,]/);if(i>=0)v=v.slice(0,i+1)+v.slice(i+1).replace(/[.,]/g,'');if(k==='dec'&&i>=0)v=v.slice(0,i+3);return(neg?'-':'')+v}
document.addEventListener('input',e=>{const t=e.target;if(!t.dataset||!t.dataset.num)return;const c=numClean(t.value,t.dataset.num);t.classList.remove('bad');if(c!==t.value){const p=t.selectionStart-(t.value.length-c.length);t.value=c;try{t.setSelectionRange(p,p)}catch(_){}t.classList.add('nflash');setTimeout(()=>t.classList.remove('nflash'),400)}},true);
document.addEventListener('paste',e=>{const t=e.target;if(!t.dataset||!t.dataset.num)return;const x=(e.clipboardData||window.clipboardData).getData('text');const c=numClean(x.trim(),t.dataset.num);if(c!==x){e.preventDefault();const s=t.selectionStart,en=t.selectionEnd;t.value=numClean(t.value.slice(0,s)+c+t.value.slice(en),t.dataset.num);t.dispatchEvent(new Event('input',{bubbles:true}))}},true);
// valida un campo: {ok,v,msg}; v è null se vuoto e non obbligatorio
function numCheck(el){const k=el.dataset.num,raw=el.value.trim(),lab=el.dataset.label||'Campo',mi=el.dataset.min,ma=el.dataset.max;
 if(raw===''){return el.required?{ok:false,msg:`«${lab}» è obbligatorio.`}:{ok:true,v:null}}
 const re={int:/^\d+$/,dig:/^\d+$/,dec:/^\d+([.,]\d{1,2})?$/,sdec:/^-?\d+([.,]\d+)?$/}[k];
 const rng=mi!=null&&ma!=null?` tra ${mi} e ${ma}`:mi!=null?` da ${mi} in su`:ma!=null?` fino a ${ma}`:'';
 const len=el.dataset.len?` di ${el.dataset.len} cifre`:'';
 const bad=`«${lab}» deve essere ${NUMK[k][1]}${len}${rng}. Hai scritto: «${raw}».`;
 if(!re.test(raw)||(el.dataset.len&&raw.length!=el.dataset.len))return{ok:false,msg:bad};
 const v=k==='dig'?raw:+raw.replace(',','.');if(k!=='dig'&&((mi!=null&&v<+mi)||(ma!=null&&v>+ma)))return{ok:false,msg:bad};return{ok:true,v}}
// valida tutti i campi numerici visibili in root; al primo errore evidenzia, mette il focus e mostra il messaggio
function numForm(root){for(const el of root.querySelectorAll('[data-num]')){if(el.hidden||el.disabled||el.closest('[hidden]'))continue;const c=numCheck(el);if(!c.ok){el.classList.add('bad');el.focus();modal(PGICO.m('⚠️ ')+c.msg,{cancel:false});return false}el.classList.remove('bad')}return true}
const numOf=el=>numCheck(el).v;
const gname=(gs,id)=>(gs.find(g=>g.id===id)||{}).name||'?';
const playTitle=(gs,p)=>{if(typeof TT!=='undefined'&&TT.label){const lab=TT.label(p,gs);return lab.id?gLink(lab.id,lab.name):esc(lab.name)}return gLink(p.gameId,gname(gs,p.gameId))};
const playExtra=p=>{if(p&&p.playKind==='gdr'&&p.gdr){const b=[];if(p.gdr.avventura)b.push(p.gdr.avventura);if(p.gdr.sessione==='campagna')b.push('sessione '+(p.gdr.sessione_n||''));else if(p.gdr.sessione==='one-shot')b.push('one-shot');if(p.gdr.esito==='conclusa')b.push('conclusa');else if(p.gdr.esito==='in_corso')b.push('in corso');return b.length?' · '+esc(b.join(' · ')):''}return ''};
let admin=false,adminTab='soci';
// modalita' admin/utente (solo per chi e' admin), scelta salvata sul telefono
const uiMode=()=>localStorage.getItem('pergioco-mode')||'admin';
// v37.8 — email/nome utente incollati: NFKC, via spazi/a capo/tab/NBSP/caratteri invisibili, apostrofi tipografici, minuscolo
const normEmail=v=>String(v??'').normalize('NFKC').replace(/[\u2018\u2019\u02BC]/g,"'").replace(/[\s\u0000-\u001F\u007F-\u009F\u00AD\u180E\u200B-\u200F\u2028-\u202F\u205F-\u206F\u3000\uFEFF]/g,'').toLowerCase().slice(0,254);
const okEmail=e=>e.length<=254&&/^[^\s@<>"]{1,64}@[^\s@<>"]+\.[^\s@<>"]{2,}$/.test(e);
const EMA=' autocapitalize="off" autocorrect="off" spellcheck="false" inputmode="email" maxlength="254"';
const adminMode=()=>admin&&uiMode()!=='user';
function setMode(m){localStorage.setItem('pergioco-mode',m);drawModeBtn();toast(m==='user'?'Modalità utente':'Modalità admin');const r=routeParse(location.hash);go(views[r.v]?r.v:'ludoteca')}
function modal(msg,{input=false,def='',cancel=true,num='',title=PGICO.m('🎲 ')+BRAND.v.nome,okL='OK',noL='Annulla',focusNo=false}={}){const mid='m'+Math.random().toString(36).slice(2,7);return new Promise(res=>{const o=document.createElement('div');o.className='mdl';
 o.innerHTML=`<div class="mbox" role="${cancel&&!input?'alertdialog':'dialog'}" aria-modal="true" aria-labelledby="${mid}t" aria-describedby="${mid}x"><div class="mtt" id="${mid}t"></div><div class="mtx" id="${mid}x"></div>${input?`<input class="min"${num?nA(num,0,10000,'Importo'):''}>`:''}<div class="mbt">${cancel?`<button class="s" data-k="0">${esc(noL)}</button>`:''}<button class="p" data-k="1">${esc(okL)}</button></div></div>`;
 o.querySelector('.mtt').textContent=title;o.querySelector('.mtx').textContent=msg;const i=o.querySelector('.min');if(i)i.value=def;document.body.appendChild(o);(i||(focusNo&&o.querySelector('[data-k="0"]'))||o.querySelector('[data-k="1"]')).focus();if(i)i.select();
 const end=v=>{o.remove();document.removeEventListener('keydown',kd);res(v)};const kd=e=>{if(e.key==='Escape'){e.stopImmediatePropagation();end(input?null:false)}if(e.key==='Enter'&&e.target.tagName!=='BUTTON'){e.preventDefault();end(input?i.value:true)}};document.addEventListener('keydown',kd);
 o.onclick=e=>{if(e.target===o)end(input?null:false);const k=e.target.dataset.k;if(k)end(k==='1'?(input?i.value:true):(input?null:false))}})}
// tasto Indietro di Android/browser: chiude la finestra aperta sopra la pagina
const _bk=[];let _bkSkip=0,_bkPend=0;const _bkPush=()=>history.pushState({ov:1},'');function backClose(fn){if(_bkSkip)_bkPend++;else _bkPush();_bk.push(fn);return()=>{const i=_bk.indexOf(fn);if(i<0)return;_bk.splice(i,1);_bkSkip++;history.back()}}
addEventListener('popstate',()=>{if(_bkSkip){_bkSkip--;if(!_bkSkip)for(;_bkPend;_bkPend--)_bkPush();return}const f=_bk.pop();if(f)f()});
async function confirmLogout(){if(await modal('Vuoi uscire dal tuo account? Dovrai inserire di nuovo email e password.'))DB.logout()}
const ask=m=>modal(m),askText=(m,d='',num='')=>modal(m,{input:true,def:d,num});
function isMod(){return !!(admin&&DB.remote&&DB.remote.modCached)}
function isSuperadmin(){return !!(admin&&DB.remote&&DB.remote.superCached)}
function staffStato(x){return x&&x.stato==='account'?'Account registrato, nessun socio collegato':x&&x.stato==='assente'?'Non ancora registrato':''}
function staffNome(x){return [x&&x.nome,x&&x.cognome].map(s=>String(s||'').trim()).filter(Boolean).join(' ')}
function staffNorm(x){return !x?{email:'',stato:'assente'}:typeof x==='string'?{email:x,stato:'assente'}:x}
function staffCard(x,rm,kind){const email=String((x&&x.email)||''),nome=staffNome(x),st=staffStato(x),titolo=nome||email,attr=kind==='admin'?'data-ar':'data-mr';return `<div class="rec almod"><span class="alstaffp">${PGICO.i('🛡')} <b>${esc(titolo)}</b>${x&&x.super?' <span class="chip">superadmin</span>':''}${nome&&email?`<span class="muted sm">${esc(email)}</span>`:''}${st?`<span class="muted sm">${esc(st)}</span>`:''}</span>${rm&&email?`<button class="s" ${attr}="${esc(email)}" style="flex:0 0 auto">Rimuovi</button>`:''}</div>`}
function drawOutBtn(){const b=document.getElementById('outbtn');if(!b)return;b.onclick=confirmLogout;if(!DB.remote){b.hidden=true;return}DB.remote.user().then(u=>{b.hidden=!u;if(u)b.title='Esci ('+u.email+')'}).catch(()=>{b.hidden=true})}
function drawModeBtn(){drawOutBtn();{const n=document.getElementById('navaltro');if(n)n.textContent=admin?'Gestione':'Altro'}const b=document.getElementById('modebtn');if(b){b.hidden=true;b.setAttribute('aria-hidden','true')}document.body.classList.toggle('adm',adminMode())}
const SFID=v=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const playRow=(p,gs,ms)=>`<div class="rec prow pclick"${p&&p.id?` data-pid="${esc(p.id)}" role="button" tabindex="0"`:''}><div class="prh"><span class="prg kw kwg">${playTitle(gs,p)}</span><span class="muted prd"><span class="kw kwd">${linkEvening(p.date,fmt(p.date))}</span> · ${dayName(p.date)}${p.scenario?' · '+esc(p.scenario):''}${durOk(p.duration)?' · '+CLK+' '+durOk(p.duration)+' min':''}${p.sfidaId?(' · <span class="sfb-tag">'+PGICO.i('⚖️')+' Sfida</span>'):''}${playExtra(p)}</span></div><div class="win prw">${typeof playWinnersHtml==='function'?playWinnersHtml(p,ms):(typeof isGdrPlay==='function'&&isGdrPlay(p))?'':p.coop?(p.groupWin?'Vittoria':'Sconfitta'):p.players.filter(x=>x.winner).map(x=>`<span class="pwn kw kww">${PGICO.i('🏆')} ${mLink(x.memberId,lbH(x,ms))}</span>`).join('<span class="pws">, </span>')}</div>${typeof IG!=='undefined'&&typeof XP!=='undefined'&&XP.me&&(p.players||[]).some(x=>x.memberId===XP.me)?IG.btn(gname(gs,p.gameId),'sm'):''}</div>`;
const norm=s=>String(s||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
// Selettore soci: lista alfabetica con checkbox e ricerca (nome/cognome/soprannome, senza accenti)
function pickMembers(ms,selected,title,max){return new Promise(res=>{const sel=new Set(selected||[]);
 const list=ms.slice().sort((a,b)=>memberName(a).localeCompare(memberName(b),'it'));
 const w=document.createElement('div');w.className='modal';w.innerHTML=`<div class="sheet"><div class="row"><b>${esc(title||'Aggiungi giocatori')}</b><span class="muted" id="pkn" style="text-align:right"></span></div>
 <input id="pkq" placeholder="Cerca per nome, cognome o soprannome…"><div id="pkl" class="pkl"></div><div class="row"><button class="s" id="pkx">Annulla</button><button class="p" id="pko">Conferma</button></div></div>`;
 document.body.append(w);let q='';
 const draw=()=>{w.querySelector('#pkn').textContent=sel.size+(max?'/'+max:'')+' selezionati';
  const l=q?list.filter(m=>norm([m.nome,m.cognome,m.soprannome,m.nome].join(' ')).includes(q)||norm(memberName(m)).includes(q)).slice(0,20):list.filter(m=>sel.has(m.id)).concat(list.filter(m=>!sel.has(m.id)).slice(0,Math.max(0,20-sel.size)));
  w.querySelector('#pkl').innerHTML=(!q&&list.length>l.length?'<p class="muted">Scrivi per cercare tra tutti i '+list.length+' soci.</p>':'')+l.map(m=>`<div class="pki" data-id="${m.id}"><input type="checkbox" tabindex="-1"${sel.has(m.id)?' checked':''}> <span>${nmH(m)}</span></div>`).join('')||'<p class="muted">Nessun socio trovato</p>'};
 w.querySelector('#pkq').oninput=e=>{q=norm(e.target.value.trim());draw()};
 w.querySelector('#pkl').onclick=e=>{const r=e.target.closest('.pki');if(!r)return;e.preventDefault();const id=r.dataset.id;if(sel.has(id))sel.delete(id);else{if(max&&sel.size>=max)return toast('Tavolo pieno');sel.add(id)}draw()};
 const close=v=>{w.remove();res(v)};w.querySelector('#pkx').onclick=()=>close(null);w.querySelector('#pko').onclick=()=>close([...sel]);w.onclick=e=>e.target===w&&close(null);draw()})}
const badgeCtx=async()=>(typeof SF!=='undefined'&&await SF.load(),{plays:await DB.plays(),games:await DB.games(),tables:await DB.allTables(),ratings:(await XP.ensure(),XP.rt)});
const badgeSnap=async()=>{const c=await badgeCtx(),ms=await DB.members(),o={};ms.forEach(m=>o['m:'+m.id]=Badges.unlocked('m:'+m.id,c));return o};
const badgeNew=async(before,keys)=>{const c=await badgeCtx(),ms=await DB.members(),out=[];keys.forEach(k=>{const b=Badges.list(k,c).filter(b=>b.on&&!(before[k]||[]).includes(b.id));const m=ms.find(m=>'m:'+m.id===k);b.forEach(x=>out.push(`${x.icon} ${m?memberName(m):''}: ${x.name}`))});
 out.forEach((t,i)=>setTimeout(()=>{const e=document.createElement('div');e.className='toast badge-toast';e.textContent='Nuovo badge! '+t;const g=document.createElement('div');g.className='igb';g.textContent=BRAND.ig()?PGICO.m('📸 Condividi e taggaci ')+BRAND.ig().tag:PGICO.m('📸 Condividi le foto della serata');e.append(g);document.body.append(e);setTimeout(()=>e.remove(),3200)},2300+i*3300))};
const nextEvening=()=>{const d=new Date(),wd=d.getDay();const add=wd===4||wd===0?0:(wd<4?4-wd:7-wd);d.setDate(d.getDate()+add);return{date:d.toLocaleDateString('sv-SE')}};
const PW_MIN=8;
function pwChangeVal(cur,neu,neu2){
  cur=String(cur||'');neu=String(neu||'');neu2=String(neu2??'');
  if(!cur)return{ok:false,msg:'Inserisci la password attuale',code:'E-PWD-V1'};
  if(!neu)return{ok:false,msg:'Inserisci la nuova password',code:'E-PWD-V2'};
  if(neu.length<PW_MIN)return{ok:false,msg:'La password deve avere almeno 8 caratteri',code:'E-PWD-V3'};
  if(neu!==neu2)return{ok:false,msg:'Le due password non coincidono: riscrivile uguali',code:'E-PWD-V4'};
  if(neu===cur)return{ok:false,msg:'La nuova password deve essere diversa da quella attuale',code:'E-PWD-V5'};
  return{ok:true};
}
function pwProfilo(V){
  if(!V||window._pv||V.querySelector('#pwbox'))return;
  if(!V.querySelector('#ed')||!V.querySelector('.card.prof'))return;
  const el=(t,c,x)=>{const e=document.createElement(t);if(c)e.className=c;if(x!=null)e.textContent=x;return e};
  const box=el('div','card pfl');box.id='pwbox';
  const row=el('div','lr');row.id='pwopen';row.tabIndex=0;row.setAttribute('role','button');row.setAttribute('aria-expanded','false');row.setAttribute('aria-controls','pwform');
  const ic=el('span','ic');if(typeof PGICO!=='undefined')ic.append(PGICO.el('i-chiave','ico-chiave'));else ic.textContent='';row.append(ic,el('span','t',null),el('span','ar','▸'));
  row.querySelector('.t').append(el('b',null,'Cambia password'));
  const form=el('div','pwform');form.id='pwform';form.hidden=true;
  const field=(id,lab,auto)=>{const l=el('label',null,lab);l.setAttribute('for',id);const i=document.createElement('input');i.id=id;i.type='password';i.autocomplete=auto;i.maxLength=128;form.append(l,i)};
  field('pwcur','Password attuale','current-password');
  field('pwnew','Nuova password (almeno 8 caratteri)','new-password');
  field('pwnew2','Ripeti nuova password','new-password');
  const show=el('label','gck');const cb=document.createElement('input');cb.type='checkbox';cb.id='pwshow';cb.style.width='auto';
  show.append(cb,document.createTextNode(' Mostra password'));form.append(show);
  const err=el('p','warn');err.id='pwerr';err.hidden=true;err.setAttribute('role','alert');form.append(err);
  const goB=el('button','p','Aggiorna password');goB.type='button';goB.id='pwgo';
  const cancel=el('button','s','Annulla');cancel.type='button';cancel.id='pwx';
  form.append(goB,cancel);
  box.append(row,form);
  V.querySelector('.card.prof').after(box);
  const setOpen=on=>{form.hidden=!on;row.setAttribute('aria-expanded',String(on));row.querySelector('.ar').textContent=on?'▾':'▸';if(on)setTimeout(()=>{const i=document.getElementById('pwcur');if(i)i.focus({preventScroll:true})},150)};
  const clear=()=>{['pwcur','pwnew','pwnew2'].forEach(id=>{const i=document.getElementById(id);if(i){i.value='';i.type='password'}});cb.checked=false;err.hidden=true;err.textContent=''};
  const showErr=(msg,code)=>{err.hidden=false;err.textContent=msg+(code?' ['+code+']':'');if(typeof toastVal==='function')toastVal(msg,code)};
  row.onclick=()=>setOpen(form.hidden);
  row.onkeydown=e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();setOpen(form.hidden)}};
  cancel.onclick=()=>{clear();setOpen(false)};
  bindPwShow(cb,['pwcur','pwnew','pwnew2']);
  goB.onclick=async()=>{
    const cur=(document.getElementById('pwcur')||{}).value||'',neu=(document.getElementById('pwnew')||{}).value||'',neu2=(document.getElementById('pwnew2')||{}).value||'';
    const v=pwChangeVal(cur,neu,neu2);if(!v.ok)return showErr(v.msg,v.code);
    if(!DB.remote||DB.status!=='online')return showErr('Sei offline: il cambio password richiede la connessione','E-PWD-V7');
    goB.disabled=true;
    try{await DB.remote.changePassword(cur,neu);clear();setOpen(false);toast('Password aggiornata')}
    catch(e){
      const raw=typeof errTesto==='function'?errTesto(e):String((e&&e.message)||e||'');
      if(/invalid login credentials|invalid_credentials|invalid_grant|password attuale non è corretta/i.test(raw))showErr('La password attuale non è corretta','E-PWD-V8');
      else if(typeof errSpiega==='function'){const r=errSpiega(e,'PWD');err.hidden=false;err.textContent=r.msg+(r.code?' ['+r.code+']':'');if(typeof toastErr==='function')toastErr(e,'PWD')}
      else showErr('Non sono riuscito ad aggiornare la password.','E-PWD-99');
    }finally{goB.disabled=false}
  };
  const ed=V.querySelector('#ed');
  if(ed&&!ed.querySelector('#pwfromed')){
    const b=el('button','s');b.type='button';b.id='pwfromed';if(typeof PGICO!=='undefined')b.append(PGICO.el('i-chiave','ico-chiave'));b.append(document.createTextNode('Cambia password'));
    b.onclick=()=>{setOpen(true);box.scrollIntoView({block:'nearest',behavior:'smooth'})};
    const sav=ed.querySelector('#esv');if(sav)sav.after(b);else ed.append(b);
  }
}
const APP_LINK=CFG.appUrl;
function tavoloShareText(t,gs){
  const lab=(typeof TT!=='undefined'&&TT.label)?TT.label(t,gs):{name:(gs.find(g=>g.id===t.gameId)||{}).name||'Tavolo'};
  const name=(lab&&lab.name)||'Tavolo';
  const giorno=typeof agLbl==='function'?agLbl(t.date):(dayName(t.date)+' '+fmt(t.date));
  const ora=t.time||'ora libera';
  const lib=Math.max(0,(+t.seats||0)-(t.players||[]).length);
  const posti=lib===0?'Nessun posto libero':(lib===1?'1 posto libero':lib+' posti liberi');
  const url=APP_LINK;
  return{title:name,url,text:`${name}\n${giorno} · ${ora}\n${posti}\n${url}`};
}
async function condividiTavolo(t,gs){
  const {title,url,text}=tavoloShareText(t,gs);
  try{if(navigator.share){await navigator.share({title,text,url});return}}
  catch(e){if(e&&e.name==='AbortError')return}
  window.open('https://wa.me/?text='+encodeURIComponent(text),'_blank','noopener,noreferrer');
}
function explainerHTML(){if(typeof adminMode!=='function'||!adminMode())return '';return `<div id="explbox" class="explbox"><label for="explq">Ha spiegato il gioco <span class="muted sm">(facoltativo)</span></label><input type="search" id="explq" maxlength="80" autocomplete="off" placeholder="Cerca socio per nome"><input type="hidden" id="expl"><div id="expllist" class="explist" hidden></div><p class="muted sm" id="explsel"></p><p class="muted sm">Può anche non essere al tavolo. Lo possono indicare gli admin e i moderatori.</p></div>`}
function explainerBind(all,selectedId){const people=()=>(all||[]).filter(m=>(typeof socioAttivo==='function'?socioAttivo(m):m.active)||(selectedId&&m.id===selectedId));
 const setExpl=id=>{const hid=$('#expl'),q=$('#explq'),list=$('#expllist'),lab=$('#explsel');if(!hid)return;hid.value=id||'';const m=(all||[]).find(x=>x.id===id);if(q)q.value=m?memberName(m):'';if(lab)lab.textContent=m?'Selezionato: '+memberName(m):'';if(list)list.hidden=true};
 const q=$('#explq'),hid=$('#expl'),list=$('#expllist');if(!q||!hid||!list)return;
 if(selectedId&&!hid.value)setExpl(selectedId);
 q.oninput=()=>{const v=q.value.trim().toLowerCase();if(!v){hid.value='';if($('#explsel'))$('#explsel').textContent='';list.hidden=true;return}
  const hits=people().filter(m=>memberName(m).toLowerCase().includes(v)||String(m.nome||'').toLowerCase().includes(v)||String(m.cognome||'').toLowerCase().includes(v)).slice(0,8);
  list.innerHTML=hits.length?hits.map(m=>`<button type="button" class="s explopt" data-id="${esc(m.id)}">${esc(memberName(m))}</button>`).join(''):'<p class="muted sm">Nessun socio trovato.</p>';
  list.hidden=false;list.querySelectorAll('[data-id]').forEach(b=>b.onclick=()=>setExpl(b.dataset.id))};
 q.onblur=()=>setTimeout(()=>{list.hidden=true},200)}
function explainerRead(){if(typeof adminMode!=='function'||!adminMode())return undefined;const hid=$('#expl');return hid?(hid.value||null):null}

function teamBoxHTML(){return `<div id="teambox"><label class="sr">Individuale o a squadre</label><div class="seg" id="tmmode"><button type="button" data-tm="0" class="on">Individuale</button><button type="button" data-tm="1">A squadre</button></div><p class="muted hint" id="tmhint">ⓘ A squadre: ogni giocatore sta in una squadra e vince la squadra (tutti i suoi membri). Puoi anche dare un punteggio alla squadra, oppure indicare solo quale ha vinto.</p><div id="tmlist" hidden></div><button type="button" class="s" id="tmadd" hidden>+ Squadra</button></div>`}
function playWinnersHtml(p,ms){if(typeof isGdrPlay==='function'&&isGdrPlay(p))return '';if(p.coop)return p.groupWin?'Vittoria':'Sconfitta';
 if(typeof isTeamPlay==='function'&&isTeamPlay(p))return (p.teams||[]).filter(t=>t.winner).map(t=>{const mem=(p.players||[]).filter(x=>x.teamId===t.id).map(x=>x.memberId?mLink(x.memberId,lbH(x,ms)):esc(x.name||'Ospite')).join(', ');const sc=t.score!=null&&t.score!==''?' '+esc(String(t.score)):'';return `<span class="pwn kw kww">${PGICO.i('🏆')} ${esc(t.name||'Squadra')}${sc}${mem?` <span class="muted">(${mem})</span>`:''}</span>`}).join('<span class="pws">, </span>');
 return (p.players||[]).filter(x=>x.winner).map(x=>`<span class="pwn kw kww">${PGICO.i('🏆')} ${mLink(x.memberId,lbH(x,ms))}</span>`).join('<span class="pws">, </span>')}

function playModeLabel(p){if(!p)return '';if(typeof isGdrPlay==='function'&&isGdrPlay(p))return 'Sessione GDR';
 if(p.coop)return 'Cooperativa';
 const bits=[p.scoring==='winloss'?'Solo vittoria o sconfitta':'Con punteggio'];
 if(typeof isTeamPlay==='function'&&isTeamPlay(p))bits.push('A squadre');else bits.push('Individuale');
 return bits.join(' · ')}
function playTeamsHtml(p,ms){if(typeof isTeamPlay!=='function'||!isTeamPlay(p))return '';
 return (p.teams||[]).map(t=>{const mem=(p.players||[]).filter(x=>x.teamId===t.id).map(x=>x.memberId?mLink(x.memberId,lbH(x,ms)):esc(x.name||'Ospite')).join(', ');
  const sc=t.score!=null&&t.score!==''?' '+esc(String(t.score)):'';
  return `<div class="tmout">${t.winner?(PGICO.i('🏆')+' '):''}<strong>${esc(t.name||'Squadra')}</strong>${sc}${mem?` <span class="muted">(${mem})</span>`:''}</div>`}).join('')}
function openPlay(id){if(!id)return;window._pid=String(id).slice(0,64);go('partita')}


const views={
async ludoteca(){const gs=await DB.games(),ps=await DB.plays();const f={n:'',t:'',q:'',s:''};
 V.innerHTML=`<h2>I nostri giochi</h2><div class="card"><input id="q" placeholder="Cerca un gioco…"><div class="row" style="margin-top:8px">
 <select id="n"><option value="">Giocatori: Tutto</option>${[1,2,3,4,5,6,7,8].map(i=>`<option>${i}</option>`)}</select>
 <select id="t"><option value="">Durata: Tutto</option><option value="30">30 min</option><option value="60">1 ora</option><option value="90">1h 30</option><option value="120">2 ore</option><option value="999">Tutta la sera</option></select><select id="so"><option value="">Ordina: nome</option><option value="v">Ordina: voto ⭐</option><option value="p">Ordina: partite</option></select></div></div><div id="gl"></div>
${adminMode()?` <details class="card"><summary><b>Aggiungi un gioco</b></summary><label>Nome</label><input id="gn"><div class="row"><div><label>Giocatori min</label><input id="g1"${nA('int',1,100,'Giocatori min')} value="1"></div><div><label>max</label><input id="g2"${nA('int',1,100,'Giocatori max')} value="4"></div></div>
 <div class="row"><div><label>Minuti min</label><input id="g3"${nA('int',1,1440,'Minuti min')} value="30"></div><div><label>max</label><input id="g4"${nA('int',1,1440,'Minuti max')} value="60"></div><div><label>Età</label><input id="g5"${nA('int',0,99,'Età')} value="10"></div></div>
 <label><input type="checkbox" id="gc" style="width:auto"> Cooperativo</label><button class="p" id="ga">Aggiungi</button></details>`:''}`;
 const draw=()=>{const l=gs.filter(g=>(!f.q||g.name.toLowerCase().includes(f.q))&&(!f.n||(g.min<=f.n&&g.max>=f.n))&&(!f.t||g.minT<=f.t));const pc=id=>ps.filter(p=>p.gameId===id).length;if(f.s==='v')l.sort((x,y)=>(Rate.avg(y.id).a||0)-(Rate.avg(x.id).a||0)||Rate.avg(y.id).n-Rate.avg(x.id).n);else if(f.s==='p')l.sort((x,y)=>pc(y.id)-pc(x.id));
  $('#gl').innerHTML=l.length?l.map(g=>{const n=ps.filter(p=>p.gameId===g.id).length;return`<div class="card"><div class="row"><b class="gpl" data-gp="${g.id}">${esc(g.name)} ▸</b><span class="muted" style="text-align:right">${Rate.star(g.id)}${n} partit${n==1?'a':'e'}</span></div>
  <div class="chips"><span class="chip">${PGICO.i('👥')} ${g.min}–${g.max}</span><span class="chip">${CLK} ${g.minT}–${g.maxT} min</span><span class="chip">${PGICO.i('🎂')} ${g.age}+</span>${g.coop?'<span class="chip coop">Cooperativo</span>':''}</div></div>`}).join(''):'<p class="muted">Nessun gioco adatto. Provate a cambiare i filtri.</p>';$('#gl').querySelectorAll('[data-gp]').forEach(b=>b.onclick=()=>gamePage(gs.find(g=>g.id===b.dataset.gp),ps))};
 $('#q').oninput=e=>{f.q=e.target.value.toLowerCase();draw()};$('#n').onchange=e=>{f.n=+e.target.value;draw()};$('#t').onchange=e=>{f.t=+e.target.value;draw()};$('#so').onchange=e=>{f.s=e.target.value;draw()};
 if($('#ga'))$('#ga').onclick=async()=>{const n=$('#gn').value.trim();if(!n)return toast('Inserisci il nome');const gf=$('#ga').closest('details');['#g1','#g2','#g3','#g4','#g5'].forEach(s=>$(s).required=true);if(!numForm(gf))return;if(+$('#g2').value<+$('#g1').value){$('#g2').classList.add('bad');return modal(PGICO.m('⚠️ «Giocatori max» non può essere minore di «Giocatori min».'),{cancel:false})}if(+$('#g4').value<+$('#g3').value){$('#g4').classList.add('bad');return modal(PGICO.m('⚠️ «Minuti max» non può essere minore di «Minuti min».'),{cancel:false})}await DB.addGame({name:n,min:+$('#g1').value,max:+$('#g2').value,minT:+$('#g3').value,maxT:+$('#g4').value,age:+$('#g5').value,coop:$('#gc').checked});toast('Gioco aggiunto');go('ludoteca')};draw()},
async nuova(ed){if(typeof ACC!=='undefined'&&ACC.bloccaAzioni()){V.innerHTML=`<h2>Nuova partita</h2>${ACC.bannerHtml()}`;return}const gs=(await DB.games()).filter(g=>!g.hidden||(ed&&ed.gameId&&g.id===ed.gameId)),all=await DB.members(),ms=all.filter(m=>(typeof socioAttivo==='function'?socioAttivo(m):m.active)||(ed&&ed.players.some(x=>x.memberId===m.id)));const today=romeEveningDate();const _u=DB.remote?(await DB.remote.user())?.id:null,meM=all.find(m=>_u&&m.userId===_u),lockId=!adminMode()&&meM&&!(ed&&ed.id)?meM.id:null;
 V.innerHTML=`<h2>${ed&&ed.id?'Modifica partita':'Registra una partita'}</h2>${ed&&SFID(ed.sfidaId)?('<p class="sfb">'+PGICO.i('⚖️')+' <b>Sfida equilibrata</b> · questa partita conta come sfida (EXP e badge sfide)</p>'):''}<div class="card"><label>Gioco</label><select id="g"><option value="">—</option>${gs.map(g=>`<option value="${g.id}">${esc(g.name)}</option>`)}</select>
 <label>Data</label><input id="d" type="date" value="${today}" required><div class="dday" id="dday"></div>
 <label>Modalità</label><div class="seg" id="mode"><button data-m="0" class="on">Competitiva</button><button data-m="1">Cooperativa</button></div><p class="muted hint">ⓘ Competitiva: ognuno per sé, vince chi arriva primo. Cooperativa: si vince o si perde tutti insieme.</p>
 <div id="scbox"><label class="sr">Tipo di esito</label><div class="seg" id="scmode"><button type="button" data-sc="points" class="on">Con punteggio</button><button type="button" data-sc="winloss">Solo vittoria o sconfitta</button></div><p class="muted hint" id="schint">ⓘ Con punteggio: vince chi ha più punti. Senza punteggio: indichi tu chi ha vinto e chi ha perso (anche più di uno, in caso di pari).</p></div>
 ${typeof teamBoxHTML==='function'?teamBoxHTML():''}
 <div id="coop" hidden><label>Scenario</label><input id="sc" placeholder="es. Scenario 3"><label>Esito del gruppo</label><div class="seg" id="res"><button data-r="1" class="on">Vittoria</button><button data-r="0">Sconfitta</button></div></div>
 <label>Soci al tavolo</label>${ms.length?`<button class="s" id="pk" style="width:100%">${PGICO.i('👥')} Aggiungi giocatori</button>`:'<p class="warn">Nessun socio in elenco: un admin deve aggiungerli da Altro → Pannello admin.</p>'}
 <label>Ospite (non socio)</label><div class="row"><input id="gn" placeholder="Nome ospite" maxlength="40" aria-describedby="gncnt"><button class="s" id="ga" style="flex:0 0 auto">+ Ospite</button></div><div class="muted cnt" id="gncnt" aria-live="polite">0/40</div>
 <label>Giocatori <span id="sl">e punteggi</span></label><div id="pl"></div>
 ${typeof explainerHTML==='function'?explainerHTML():''}
 <label>Durata (minuti, facoltativa)</label><input id="du"${nA('int',1,1440,'Durata')} maxlength="4" placeholder="es. 45"><label>Nota (facoltativa)</label><textarea id="nt" rows="2"></textarea><button class="p" id="save">${ed&&ed.id?'Salva modifiche':'Salva partita'}</button>${ed?'<button class="s" id="cx" style="width:100%;margin-top:6px">Annulla</button>':''}</div>`;
 let coop=false,win=true,scoring='points',teamsOn=false,teams=[],q='';const sel=[];const playsAll=await DB.plays();
 const refreshExpl=()=>{if(typeof explainerBind==='function')explainerBind(all,ed&&ed.explainedMemberId)};
 const drawChips=()=>{};
 const drawSel=()=>{$('#pl').innerHTML=sel.length?'':'<p class="muted">Nessuno selezionato.</p>';const wl=!coop&&!teamsOn&&scoring==='winloss';const tm=teamsOn&&!coop;sel.forEach((s,i)=>{const nm=s.memberId?memberName(all.find(m=>m.id===s.memberId)):s.name+(s.guest?' (ospite)':'');const d=document.createElement('div');d.className='prow'+(wl?' ptwl':'')+(tm?' ptm':'');
  const winBtns=wl?`<div class="seg ptres" role="group" aria-label="Esito di ${esc(nm)}"><button type="button" data-w="1"${s.winner?' class="on"':''}>Vittoria</button><button type="button" data-w="0"${s.winner?'':' class="on"'}>Sconfitta</button></div>`:'';
  const teamSel=tm?`<div class="seg tmassign" role="group" aria-label="Squadra di ${esc(nm)}">${teams.map(t=>`<button type="button" data-tid="${esc(t.id)}"${s.teamId===t.id?' class="on"':''}>${esc((t.id||'').toUpperCase())}</button>`).join('')}</div>`:'';
  d.innerHTML=`<input disabled value="${esc(nm)}${s.memberId&&s.memberId===lockId?' · Tu 🔒':''}"><input placeholder="Punti" class="ps"${nA('sdec',-99999,99999,'Punti di '+esc(nm))} value="${s.score??''}"${coop||wl||tm?' hidden':''}>${typeof CALC!=='undefined'?CALC.btn(nm):''}${winBtns}${teamSel}${s.memberId&&s.memberId===lockId?'<button class="s" disabled title="Sei sempre tra i giocatori">Tu</button>':('<button class="s">'+PGICO.i('✕')+'</button>')}`;
  const psi=d.querySelector('.ps');if(psi)psi.oninput=e=>s.score=e.target.value;
  d.querySelectorAll('.ptres [data-w]').forEach(b=>b.onclick=ev=>{ev.preventDefault();ev.stopPropagation();s.winner=b.dataset.w==='1';drawSel()});
  d.querySelectorAll('.tmassign [data-tid]').forEach(b=>b.onclick=ev=>{ev.preventDefault();ev.stopPropagation();s.teamId=b.dataset.tid;drawSel()});
  const xb=[...d.querySelectorAll('button.s')].pop();if(xb&&!xb.disabled)xb.onclick=()=>{sel.splice(i,1);drawSel();drawChips()};$('#pl').append(d)});refreshExpl()};
 if($('#pk'))$('#pk').onclick=async()=>{const ids=await pickMembers(ms,sel.filter(x=>x.memberId).map(x=>x.memberId),'Aggiungi giocatori');if(!ids)return;if(lockId&&!ids.includes(lockId))ids.unshift(lockId);for(let i=sel.length-1;i>=0;i--)if(sel[i].memberId&&!ids.includes(sel[i].memberId))sel.splice(i,1);ids.forEach(id=>sel.some(x=>x.memberId===id)||sel.push({memberId:id,score:'',teamId:teamsOn&&teams[0]?teams[0].id:undefined}));drawSel()};
 $('#gn').oninput=()=>{$('#gncnt').textContent=$('#gn').value.length+'/40'};$('#ga').onclick=()=>{const n=$('#gn').value.trim();if(n.length>40)return toastVal('Nome ospite troppo lungo (max 40 caratteri)','E-PARTITA-V4');if(!n)return toast('Scrivi il nome dell\'ospite');sel.push({guest:true,name:n,score:'',teamId:teamsOn&&teams[0]?teams[0].id:undefined});$('#gn').value='';$('#gncnt').textContent='0/40';drawSel()};
 const drawTeams=()=>{const list=$('#tmlist'),add=$('#tmadd');if(!list)return;if(!teamsOn||coop){list.innerHTML='';list.hidden=true;if(add)add.hidden=true;return}
 list.hidden=false;if(add)add.hidden=teams.length>=(typeof TEAM_MAX==='number'?TEAM_MAX:8);
 const wl=scoring==='winloss';
 list.innerHTML=teams.map(t=>{const n=esc(t.name||'');const canRm=teams.length>2;
  const score=`<input class="ps tmsc"${nA('sdec',-99999,99999,'Punti di '+(t.name||'squadra'))} data-ti="${esc(t.id)}" placeholder="Punti" value="${t.score??''}"${wl?' hidden':''}>${typeof CALC!=='undefined'?CALC.btn(t.name||'squadra'):''}`;
  const wbtn=wl?`<div class="seg tmres" role="group" aria-label="Esito di ${n}"><button type="button" data-ti="${esc(t.id)}" data-w="1"${t.winner?' class="on"':''}>Vittoria</button><button type="button" data-ti="${esc(t.id)}" data-w="0"${t.winner?'':' class="on"'}>Sconfitta</button></div>`:'';
  return `<div class="tmrow" data-ti="${esc(t.id)}"><span class="tmid" aria-hidden="true">${esc((t.id||'').toUpperCase())}</span><input class="tmnm" maxlength="30" data-ti="${esc(t.id)}" aria-label="Nome squadra" value="${n}">${score}${wbtn}${canRm?`<button type="button" class="s tmrm" data-ti="${esc(t.id)}" aria-label="Togli squadra">${PGICO.i('✕')}</button>`:''}</div>`}).join('');
 list.querySelectorAll('.tmnm').forEach(inp=>inp.oninput=()=>{const x=teams.find(y=>y.id===inp.dataset.ti);if(x)x.name=inp.value.slice(0,typeof TEAM_NAME_MAX==='number'?TEAM_NAME_MAX:30)});
 list.querySelectorAll('.tmsc').forEach(inp=>inp.oninput=()=>{const x=teams.find(y=>y.id===inp.dataset.ti);if(x)x.score=inp.value});
 list.querySelectorAll('.tmres [data-w]').forEach(b=>b.onclick=ev=>{ev.preventDefault();ev.stopPropagation();const x=teams.find(y=>y.id===b.dataset.ti);if(!x)return;x.winner=b.dataset.w==='1';drawTeams();if($('#pl'))drawSel()});
 list.querySelectorAll('.tmrm').forEach(b=>b.onclick=()=>{if(teams.length<=2)return;const id=b.dataset.ti;teams=teams.filter(x=>x.id!==id);sel.forEach(s=>{if(s.teamId===id)s.teamId='';});drawTeams();if($('#pl'))drawSel()});};
 const setTeamsOn=on=>{if(coop){teamsOn=false}else{const next=!!on;if(next&&!teamsOn){if(!teams.length)teams=typeof defaultTeams==='function'?defaultTeams():[{id:'a',name:'Squadra A',score:'',winner:false},{id:'b',name:'Squadra B',score:'',winner:false}];if(sel.every(s=>!s.teamId))sel.forEach((s,i)=>s.teamId=teams[i%teams.length].id)}if(!next&&teamsOn)sel.forEach(s=>{s.teamId=undefined});teamsOn=next}
 const box=$('#teambox');if(box)box.hidden=!!coop;document.querySelectorAll('#tmmode [data-tm]').forEach(b=>b.classList.toggle('on',(+b.dataset.tm===1)===teamsOn));drawTeams();if($('#pl'))drawSel()};
 const setScoring=s=>{const next=s==='winloss'?'winloss':'points';if(next==='winloss'&&scoring!=='winloss'){const nums=sel.filter(x=>x.score!==null&&x.score!=='');if(nums.length){const top=Math.max(...nums.map(x=>+String(x.score).replace(',','.')));sel.forEach(x=>x.winner=x.score!==null&&x.score!==''&&+String(x.score).replace(',','.')===top)}else sel.forEach(x=>x.winner=!!x.winner)}
 if(next==='points'&&scoring==='winloss')sel.forEach(x=>x.winner=false);
 scoring=next;const box=$('#scbox');if(box)box.hidden=!!coop;document.querySelectorAll('#scmode [data-sc]').forEach(b=>b.classList.toggle('on',b.dataset.sc===scoring));const sl=$('#sl');if(sl)sl.hidden=!!coop||scoring==='winloss';if(teamsOn)drawTeams();if($('#pl'))drawSel()};
 const setMode=c=>{coop=c;$('#coop').hidden=!c;const box=$('#scbox');if(box)box.hidden=!!c;document.querySelectorAll('.ps').forEach(i=>i.hidden=c||scoring==='winloss'||teamsOn);document.querySelectorAll('#mode button').forEach(b=>b.classList.toggle('on',+b.dataset.m==c));setScoring(c?'points':scoring);setTeamsOn(c?false:teamsOn)};
 const setRes=w=>{win=w;document.querySelectorAll('#res button').forEach(b=>b.classList.toggle('on',(b.dataset.r==='1')===w))};
 $('#mode').onclick=e=>e.target.dataset.m&&setMode(e.target.dataset.m==='1');
 $('#scmode').onclick=e=>e.target.dataset.sc&&setScoring(e.target.dataset.sc);
 $('#tmmode').onclick=e=>e.target.dataset.tm!=null&&setTeamsOn(e.target.dataset.tm==='1');
 $('#tmadd').onclick=()=>{if(teams.length>=(typeof TEAM_MAX==='number'?TEAM_MAX:8))return;const id=typeof nextTeamId==='function'?nextTeamId(teams):'';if(!id)return;teams.push({id,name:'Squadra '+id.toUpperCase(),score:'',winner:false});drawTeams();if($('#pl'))drawSel()};
 $('#g').onchange=()=>{const g=gs.find(x=>x.id===$('#g').value);setMode(!!(g||{}).coop);if(!coop){setScoring(typeof lastScoring==='function'?lastScoring($('#g').value,playsAll):'points');setTeamsOn(typeof lastTeamPlay==='function'&&lastTeamPlay($('#g').value,playsAll))}};

 $('#res').onclick=e=>e.target.dataset.r&&setRes(e.target.dataset.r==='1');
 if(ed){$('#g').value=ed.gameId;$('#d').value=ed.date;if(ed.fromTable)setMode(!!(gs.find(g=>g.id===ed.gameId)||{}).coop);$('#nt').value=ed.note||'';$('#du').value=ed.duration??'';$('#sc').value=ed.scenario||'';ed.players.forEach(x=>sel.push({...x,score:x.score??'',winner:!!x.winner}));setMode(!!ed.coop);if(ed.coop)setRes(!!ed.groupWin);else if(ed.id){setScoring(ed.scoring==='winloss'?'winloss':'points');if(Array.isArray(ed.teams)&&ed.teams.length>=2){teams=ed.teams.map(t=>({id:t.id,name:t.name||'',score:t.score==null?'':t.score,winner:!!t.winner}));setTeamsOn(true)}else setTeamsOn(false)}else{setScoring(typeof lastScoring==='function'?lastScoring(ed.gameId,playsAll):'points');setTeamsOn(typeof lastTeamPlay==='function'&&lastTeamPlay(ed.gameId,playsAll))}if($('#cx'))$('#cx').onclick=()=>go(ed.id?'altro':'serata')}else setMode(false);
 const _gp=gpMount($('#g'),gs,playsAll,meM&&meM.id);
 if(lockId&&!sel.some(x=>x.memberId===lockId)){if(!ms.some(m=>m.id===lockId))ms.unshift(meM);sel.unshift({memberId:lockId,score:''})}
 drawChips();drawSel();refreshExpl();
 const dd=()=>{$('#dday').textContent=dayLbl($('#d').value)?PGICO.m('📅 ')+dayLbl($('#d').value):'Data non valida'};$('#d').oninput=dd;$('#d').onchange=dd;dd();
 let saving=false;const draftPlayId=(ed&&ed.id)?ed.id:uid();
 $('#save').onclick=async()=>{if(saving)return;const saveBtn=$('#save'),origTxt=saveBtn?saveBtn.textContent:'';saving=true;if(saveBtn){saveBtn.disabled=true;saveBtn.textContent='Salvataggio…'}
  try{if(!gs.some(g=>g.id===$('#g').value)){const q=document.querySelector('.gpq');if(q){q.closest('.gpsel').hidden=false;q.focus()}return toastVal('Scegli il gioco: tocca una scorciatoia o cercalo','E-PARTITA-V3')}if(!isoOk($('#d').value))return toastVal('Data non valida: scegli il giorno dal calendario','E-PARTITA-V1');if(!sel.length)return toastVal(PGICO.m('Aggiungi almeno un giocatore con «👥 Aggiungi giocatori»'),'E-PARTITA-V2');if(!coop&&!teamsOn&&scoring!=='winloss'&&!numForm($('#pl')))return;if(!coop&&!teamsOn&&scoring==='winloss'&&!sel.some(s=>s.winner))return toastVal('Indica almeno un vincitore, oppure passa a «Con punteggio».','E-PARTITA-V5');if(!coop&&teamsOn){if(teams.length<2)return toastVal('Servono almeno due squadre.','E-PARTITA-V6');if(sel.some(s=>!s.teamId||!teams.some(t=>t.id===s.teamId)))return toastVal('Assegna ogni giocatore a una squadra.','E-PARTITA-V6');if(teams.some(t=>!sel.some(s=>s.teamId===t.id)))return toastVal('Ogni squadra deve avere almeno un giocatore.','E-PARTITA-V6');if(teams.some(t=>typeof teamNameOk==='function'?!teamNameOk(t.name):!String(t.name||'').trim()))return toastVal('Ogni squadra deve avere un nome (massimo 30 caratteri, senza < o >).','E-PARTITA-V6');if(scoring==='winloss'&&!teams.some(t=>t.winner))return toastVal('Indica almeno una squadra vincitrice, oppure passa a «Con punteggio».','E-PARTITA-V5');if(scoring!=='winloss'&&$('#tmlist')&&!numForm($('#tmlist')))return;}if(!numForm($('#du').parentNode))return;sel.forEach(s=>{if(s.score!==''&&s.score!=null)s.score=String(s.score).replace(',','.')});if(lockId&&!sel.some(x=>x.memberId===lockId))return toastVal('Puoi registrare solo partite a cui hai giocato: aggiungiti tra i giocatori','E-PARTITA-V3');
   const players=sel.map(s=>{const o=s.memberId?{memberId:s.memberId}:{guest:!!s.guest,name:s.name};if(teamsOn&&s.teamId)o.teamId=s.teamId;if(coop){o.score=null;return o}if(teamsOn||scoring==='winloss'){o.score=null;if(!teamsOn)o.winner=!!s.winner;return o}o.score=s.score;return o});
   {const w=playWarn(gs.find(g=>g.id===$('#g').value),players.length,$('#d').value);if(w.length&&!await modal(w.join('\n\n')+'\n\nVuoi salvare lo stesso?',{title:PGICO.m('⚠️ Controlla la partita'),okL:'Salva lo stesso',noL:'Correggi',focusNo:true}))return}
   const p={gameId:$('#g').value,date:$('#d').value,evening:dayName($('#d').value),coop,groupWin:coop?win:null,scenario:coop?$('#sc').value:'',scoring:coop?'points':scoring,players,note:$('#nt').value,duration:durOk($('#du').value.trim())};if(teamsOn&&!coop)p.teams=teams.map(x=>({id:x.id,name:String(x.name||'').trim().slice(0,typeof TEAM_NAME_MAX==='number'?TEAM_NAME_MAX:30),score:scoring==='winloss'?null:(x.score===''||x.score==null?null:String(x.score).replace(',','.')),winner:!!x.winner}));if(adminMode())p.explainedMemberId=typeof explainerRead==='function'?explainerRead():(($('#expl')&&$('#expl').value)||null);
   if(ed&&SFID(ed.sfidaId))p.sfidaId=ed.sfidaId;
   if(!(ed&&ed.id)){p.id=draftPlayId;if(typeof findSimilarPlay==='function'){const sim=findSimilarPlay(await DB.plays(),p);if(sim&&!await modal(similarPlayMsg(sim,gname(gs,p.gameId),all),{title:PGICO.m('⚠️ Partita simile già registrata'),okL:'Salva comunque',noL:'Annulla',focusNo:true}))return}}
   const keys=players.filter(x=>x.memberId).map(x=>'m:'+x.memberId),before=await badgeSnap();
   if(ed&&ed.id){p.id=ed.id;await DB.updatePlay(p);badgeNew(before,keys);toast('Partita aggiornata');adminTab='partite';return go('altro')}
   const r=await DB.addPlay(p);if(ed&&ed.fromTable)await DB.saveTable({id:ed.fromTable,status:'closed',playId:r.id});badgeNew(before,keys);XP.refresh();ratePrompt(r);const w=r.players.filter(x=>x.winner).map(x=>Stats.label(x,all));toast(coop?(win?PGICO.m('Vittoria del gruppo! 🎉'):'Sconfitta… alla prossima!'):(typeof isTeamPlay==='function'&&isTeamPlay(r)?`Vince ${(r.teams||[]).filter(x=>x.winner).map(x=>x.name).join(' e ')||'—'} ${PGICO.m('🏆')}`:`Vince ${w.join(' e ')||'—'} ${PGICO.m('🏆')}`));await go('record');if(typeof IG!=='undefined')IG.dopoPartita(gname(await DB.games(),r.gameId))
  }catch(e){if(typeof toastErr==='function')toastErr(e,'PARTITA','Non è stato possibile salvare');else toast(PGICO.m('⚠️ ')+(e&&e.message||'Non è stato possibile salvare'))}
  finally{saving=false;if(saveBtn){saveBtn.disabled=false;saveBtn.textContent=origTxt}}}},
async record(){const gs=await DB.games(),ps=pf(await DB.plays()),ms=await DB.members(),all=Stats.players(ps,ms),pl=all.filter(p=>p.member);const rec=Stats.records(gs,ps),gc=Stats.gameCounts(gs,ps).filter(x=>x.n),_skip=new Set(ms.filter(m=>typeof socioAttivo==='function'?!socioAttivo(m):m.active===false).map(m=>m.id)),O=Stats.overall(ps.map(p=>({...p,players:(p.players||[]).filter(x=>!x.memberId||!_skip.has(x.memberId))})),ms),ng=all.length-pl.length;
 const pv=r=>r?mLink(r.who.id,esc(r.who.name)+lv(r.who.id)):'<span class="muted">—</span>';
 const OV=[[PGICO.m('⭐'),'Più presente',O.presences,v=>v+(v==1?' serata':' serate')],[PGICO.m('🏆'),'Più vittorie',O.wins,v=>v+(v==1?' vittoria':' vittorie')],[PGICO.m('🎲'),'Più partite',O.plays,v=>v+(v==1?' partita':' partite')],[PGICO.m('🔥'),'Serie di vittorie',O.streak,v=>v+' di fila'],[PGICO.m('🧭'),'Più giochi diversi',O.distinct,v=>v+(v==1?' gioco':' giochi')],[PGICO.m('🌙'),'Più partite in una serata',O.daily,v=>v+(v==1?' partita':' partite')],[PGICO.m('🏁'),'Serate consecutive',O.evStreak,v=>v+(v==1?' serata':' serate')],[PGICO.m('🤝'),'Re dei cooperativi',O.coop,v=>v+(v==1?' vittoria coop':' vittorie coop')]];
  V.innerHTML=`<h2>Record</h2>${pfHtml()}${adminMode()?('<button class="s" data-act="go:stats" style="width:100%;margin-bottom:10px">'+PGICO.i('📊')+' Statistiche associazione (admin)</button>'):''}<div class="row"><div class="card"><div class="muted">Partite</div><div class="big">${ps.length}</div></div><div class="card"><div class="muted">Soci</div><div class="big">${pl.length}</div></div><div class="card"><div class="muted">Ospiti</div><div class="big">${ng}</div></div></div>
 <h3 class="rsec">${PGICO.i('🏅')} Record assoluti</h3><div class="rov">${OV.map(([ic,t,r,f])=>`<div class="roc${r?' rclick':''}"${r?` data-pv="${esc(r.who.id)}" role="button" tabindex="0" aria-label="${esc(t+': '+r.who.name)}"`:''}><span class="roi">${ic}</span><span class="rot">${t}</span><span class="roh">${pv(r)}</span><span class="rov2">${r?f(r.value):''}</span></div>`).join('')}</div>
`},
async giocatori(){const gs=await DB.games(),ms=await DB.members(),bc=await badgeCtx(),all=Stats.players(await DB.plays(),ms).sort((a,b)=>b.plays-a.plays||b.presences-a.presences||a.tP-b.tP);
 const card=p=>`<div class="card"><div class="row">${p.member?`<a class="pv" data-pv="${p.key.slice(2)}">${avatarHtml(ms.find(m=>'m:'+m.id===p.key),28)} ${esc(p.name)}${lv(p.key.slice(2))}</a>`:`<b>${esc(p.name)}</b>`}<span class="muted" style="text-align:right">${p.presences} serat${p.presences==1?'a':'e'}</span></div>
 <div class="chips"><span class="chip">${PGICO.i('🎲')} ${p.plays} partite</span><span class="chip">${PGICO.i('🏆')} ${p.wins} vittorie</span><span class="chip">${Math.round(p.wins/p.plays*100)}%</span></div>
 <div class="muted" style="margin-top:8px">Preferiti: ${p.fav.slice(0,3).map(([id,n])=>gLink(id,gname(gs,id))+' ('+n+')').join(', ')}</div>${p.member?(()=>{const bl=Badges.list(p.key,bc);return`<details class="bd"><summary>${PGICO.i('🏅')} Badge ${bl.filter(b=>b.on).length}/${bl.length} ${bl.filter(b=>b.on).map(b=>b.icon).join('')}</summary><div class="badges">${bl.map(b=>`<div class="badge${b.on?'':' off'}"><div class="bi">${b.on?b.icon:(PGICO.i('🔒'))}</div><button type="button" class="bdn" data-bdg="${esc(b.icon)}|${esc(b.name)}|${esc(b.desc)}">${esc(b.name)}</button><small>${esc(b.desc)}</small></div>`).join('')}</div></details>`})():''}</div>`;
 const myId=DB.remote?(await DB.remote.user())?.id:null,me=ms.find(m=>myId&&m.userId===myId),mine=me&&all.find(p=>p.key==='m:'+me.id);
 const mini=m=>`<div class="rec"><a class="pv" data-pv="${m.id}">${avatarHtml(m,28)} ${typeof RC!=='undefined'&&RC.nameHtml?RC.nameHtml(m,esc(`${m.nome} ${m.cognome||''}`.trim())):esc(`${m.nome} ${m.cognome||''}`.trim())}${lv(m.id)}${typeof RC!=='undefined'&&RC.titleHtml?RC.titleHtml(m):''}${m.soprannome?` <span class="muted">(${esc(m.soprannome)})</span>`:''}</a></div>`;
 const attiviHtml=()=>{const l=all.filter(p=>p.member).slice(0,10);return`<p class="muted">Soci più attivi</p>`+(l.map(p=>{const m=ms.find(x=>'m:'+x.id===p.key);return m?mini(m):''}).join('')||'<p class="muted">Nessun socio da mostrare.</p>')+`<p class="muted sm">Scrivi almeno 2 lettere per cercare per nome.</p>`};
 V.innerHTML=`<h2>Cerca un socio</h2><input id="gq" placeholder="Nome, cognome o soprannome (almeno 2 lettere)" autocomplete="off"><div id="gr" class="card" style="margin-top:8px">${attiviHtml()}</div>`;
 let tk=0;$('#gq').oninput=e=>{const q=e.target.value.trim(),k=++tk,R=$('#gr');if(q.length<2){R.innerHTML=attiviHtml();return}
  setTimeout(async()=>{if(k!==tk)return;let ids;try{if(DB.remote&&DB.status==='online')ids=await DB.remote.searchMembers(q)}catch(err){}
   if(!ids){const n=norm(q);ids=ms.filter(m=>norm([m.nome,m.cognome,m.soprannome,m.nome].join(' ')).includes(n)).slice(0,20).map(m=>m.id)}
   if(k!==tk)return;const l=ids.map(id=>ms.find(m=>m.id===id)).filter(Boolean);R.innerHTML=l.map(mini).join('')+(l.length===20?'<p class="muted">Mostrati i primi 20: affina la ricerca.</p>':'')||'<p class="muted">Nessun socio trovato.</p>'},250)}},
// v40.6 anteprima — Agenda «elenco per giorno»: giorni in alto, tavoli raggruppati, «+» con foglio dal basso, «Siediti/Lascia il posto»
async serata(){const gs=gamesVis(await DB.games()),all=await DB.members(),ms=all.filter(m=>typeof socioAttivo==='function'?socioAttivo(m):m.active),ts=await DB.allTables();const _uid=DB.remote?(await DB.remote.user())?.id:null,meM=all.find(m=>_uid&&m.userId===_uid),staff=adminMode(),oggi=romeEveningDate(),blocked=typeof ACC!=='undefined'&&ACC.bloccaAzioni();
 window._ser=window._ser||{date:oggi};const S=window._ser;if(isoOk(S.date)&&window._eve&&isoOk(window._eve)&&S.date!==window._eve)window._eve=S.date;if(window._eve&&isoOk(window._eve))S.date=window._eve;else if(!isoOk(S.date)||S.date<oggi)S.date=oggi;window._eve=S.date;
 const mn=id=>{const m=all.find(m=>m.id===id);return m?(typeof nomeVis==='function'?nomeVis(m,all,staff):memberName(m)):'Socio'}; // v41.24 B: «Nome C.» ai soci, intero allo staff
 const vis=ts.filter(t=>isoOk(t.date)&&(t.date>=oggi||t.date===S.date)).sort((a,b)=>a.date.localeCompare(b.date)||String(a.time||'99').localeCompare(String(b.time||'99')));
 const tipiAtt=(typeof TT!=='undefined'&&TT.attivo)?TT.attivo():[];
 const typFilt=()=>{if(tipiAtt.length<=1)return '';try{const v=localStorage.getItem('pergioco-ag-tipo')||'';return tipiAtt.some(x=>x.id===v)?v:''}catch(e){return ''}};
 const tipoF=typFilt();
 const days=[...new Set([oggi,...vis.map(t=>t.date),S.date])].sort();const by=d=>vis.filter(t=>t.date===d&&(!tipoF||(t.typeId||'board')===tipoF));
 const nOpen=d=>by(d).filter(t=>t.status==='open').length;
 // v41.26.6 — «Prossimi giorni»: giorni dopo oggi, entro 7 giorni, con tavoli aperti (rispetta il filtro tipo)
 const proxDays=()=>{const lim=new Date(oggi+'T12:00');lim.setDate(lim.getDate()+7);const L=`${lim.getFullYear()}-${String(lim.getMonth()+1).padStart(2,'0')}-${String(lim.getDate()).padStart(2,'0')}`;return days.filter(d=>d>oggi&&d<=L&&nOpen(d)>0)};
 const card=t=>{const pl=t.players||[],n=pl.length,full=n>=t.seats,lab=(typeof TT!=='undefined'&&TT.label)?TT.label(t,gs):{id:t.gameId,name:(gs.find(g=>g.id===t.gameId)||{}).name||'Gioco'},g=lab.id?gs.find(x=>x.id===lab.id)||{id:lab.id,name:lab.name}:{name:lab.name},op=t.status==='open',seduto=!!meM&&pl.some(p=>p.memberId===meM.id),host=!!meM&&meM.id===t.hostId;
  const altri=pl.filter(p=>p.memberId!==t.hostId).map(p=>p.memberId?mLink(p.memberId,esc(mn(p.memberId))):esc(p.name)+' <span class="muted">(ospite)</span>');
  const st=op?(full?'<span class="agst">Pieno</span>':`<span class="agst free">${t.seats-n} ${t.seats-n===1?'posto libero':'posti liberi'}</span>`):('<span class="agst">'+PGICO.i('✅')+' Chiuso</span>');
  // v41.13.3 — scheda compatta: titolo max 2 righe, posti in alto a destra, azioni in ⋯
  let act='';if(op&&!blocked){if(seduto&&!(host&&!staff))act+=`<button type="button" class="s agbtn" data-lv="${esc(t.id)}">Lascia il posto</button>`;else if(meM&&!full&&!seduto)act+=`<button type="button" class="p agbtn" data-sd="${esc(t.id)}">Siediti</button>`;
   act+=`<button type="button" class="s agbtn agshare" data-sh="${esc(t.id)}">Condividi</button>`;
   if(host||staff){act=`${host||staff?`<button type="button" class="s agchiudi" data-c="${esc(t.id)}">${PGICO.i('🏁')} Chiudi e registra</button>`:''}`+act+`<button type="button" class="agmore" data-agmore="${esc(t.id)}" aria-label="Altre azioni" aria-haspopup="menu" aria-expanded="false">⋯</button><div class="agx" hidden><button type="button" data-o="${esc(t.id)}"${full?' disabled':''}>+ Ospite</button>${staff?`<button type="button" data-j="${esc(t.id)}">${PGICO.i('👥')} Giocatori</button>`:''}${host&&!staff?`<button type="button" data-cancel="${esc(t.id)}">Annulla tavolo</button>`:''}${staff&&!isMod()?`<button type="button" data-x="${esc(t.id)}">${PGICO.i('🗑')} Elimina</button>`:''}</div>`}}
  const typ=(typeof TT!=='undefined'&&TT.byId)?TT.byId(t.typeId||'board'):null;
  const cov=(typeof TT!=='undefined'&&TT.cov)?TT.cov(t,gs):(typeof gCov==='function'?gCov(g):('<div class="gcov">'+PGICO.i('🎲')+'</div>'));
  const typLab=typ&&typ.id?'<span class="ttbadge agtipo">'+esc((typ.icona||'')+' '+typ.nome)+'</span>':'';
  return`<div class="card tavolo agt${op?'':' closed'}" data-t="${esc(t.id)}" data-tipo="${esc(t.typeId||'board')}"><div class="agrow">${cov}<div class="agtx">
  <div class="agtop"><b class="agtit">${g.id?gLink(g.id,g.name):esc(g.name)}</b>${st}</div>
  <div class="agl2"><span class="agit"><span class="agi">${PGICO.i('🕒')}</span> ${t.time?esc(t.time):'<span class="muted">ora libera</span>'}</span><span class="agsep">·</span><span class="agit"><span class="agi">${PGICO.i('🏠')}</span> ${mLink(t.hostId,esc(mn(t.hostId)))}</span>${typLab?`<span class="agsep">·</span>${typLab}`:''}</div>
  ${altri.length?`<div class="agl3">Con ${altri.join(', ')}</div>`:''}${t.note?`<div class="agl3 muted">${esc(t.note)}</div>`:''}</div></div>${act?`<div class="agact">${act}</div>`:''}</div>`};
 const head=d=>{const x=by(d),pers=new Set();let hasG=false;x.filter(t=>t.status==='open').forEach(t=>(t.players||[]).forEach(p=>{if(p.memberId)pers.add('m:'+p.memberId);else{hasG=true;pers.add('g:'+t.id+p.name)}}));const k=nOpen(d);
  const pl=pers.size?(pers.size===1?'1 persona':pers.size+' persone')+(hasG?', ospiti compresi':''):'';
  return`<h3 class="agday" id="agd-${d}">${d===oggi?'Oggi, ':''}${esc(agLbl(d))}<span class="muted"> · ${k} ${k===1?'tavolo':'tavoli'}${pl?' · '+pl:''}</span></h3>`};
 const can=staff?ms.length:(meM&&!blocked);
 V.innerHTML=`<div class="hrow agh"><h2>${typeof PGICO!=='undefined'?PGICO.html('i-agenda','ico-agenda'):''} Agenda</h2>${tFab(can)}</div>${DB.tablesMissing?'<p class="warn">Tabella «tables» non ancora creata su Supabase.</p>':''}
 <div class="agdays agdays2" role="tablist" aria-label="Giorni"><div class="agscroll">${days.map(d=>{const k=nOpen(d);return `<button type="button" class="chip pick agchip${d===S.date?' on':''}" data-d="${d}" role="tab" aria-selected="${d===S.date?'true':'false'}"${k?` aria-label="${d===oggi?'Oggi':esc(UX_d(d))}, ${k} ${k===1?'tavolo aperto':'tavoli aperti'}"`:''}>${d===oggi?'Oggi':esc(UX_dShort(d))}${k?`<span class="agcnt" aria-hidden="true">${k}</span>`:''}</button>`}).join('')}</div><button type="button" class="chip pick agcal" id="agcal" aria-label="Scegli un'altra data"><svg viewBox="0 0 24 24" width="16" height="16" aria-hidden="true"><rect x="3" y="5" width="18" height="16" rx="3" fill="none" stroke="currentColor" stroke-width="1.8"/><path d="M3 9h18" stroke="currentColor" stroke-width="1.8"/><rect x="7" y="2.5" width="1.8" height="5" rx=".8" fill="currentColor"/><rect x="15.2" y="2.5" width="1.8" height="5" rx=".8" fill="currentColor"/></svg></button><input type="date" id="sd" lang="it" min="${oggi}" value="${S.date}" class="agdi" tabindex="-1" aria-hidden="true"></div>
 ${(()=>{const nx=proxDays();if(!nx.length)return'';const n=nx.reduce((a,d)=>a+nOpen(d),0);return `<button type="button" class="agpross" id="agpross" data-d="${nx[0]}"><svg class="ico ico-agenda" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><use href="#i-agenda-f" class="icf"/><use href="#i-agenda-s" class="ics"/></svg><span class="agpross-t">Prossimi giorni: <b>${n} ${n===1?'tavolo':'tavoli'}</b> · ${nx.map(d=>esc(UX_dShort(d))).join(', ')}</span><span class="agpross-c" aria-hidden="true">›</span></button>`})()}
 ${(()=>{const fLab=(typeof TT!=='undefined'&&TT.t)?TT.t('filtro'):'Tipo di tavolo',tutto=(typeof TT!=='undefined'&&TT.t)?TT.t('tutto'):'Tutto',cur=tipoF&&tipiAtt.find(x=>x.id===tipoF),curLab=cur?((cur.icona||'')+' '+cur.nome).trim():tutto;
  if(tipiAtt.length>3)return `<div class="agtf agtf-dd" id="agtf"><button type="button" class="chip pick on" id="agtipobtn" aria-haspopup="listbox" aria-expanded="false" aria-label="${esc(fLab)}">Tipo: ${esc(curLab)} ▾</button></div>`;
  if(tipiAtt.length>1)return `<div class="agtf" id="agtf" role="tablist" aria-label="${esc(fLab)}"><button type="button" class="chip pick${tipoF?'':' on'}" data-tf="" aria-selected="${tipoF?'false':'true'}">${esc(tutto)}</button>${tipiAtt.map(x=>`<button type="button" class="chip pick${tipoF===x.id?' on':''}" data-tf="${esc(x.id)}" aria-selected="${tipoF===x.id?'true':'false'}">${esc((x.icona||'')+' '+x.nome)}</button>`).join('')}</div>`;
  return ''})()}
 <div id="tl">${days.map(d=>`<section class="agsec" data-day="${d}"${d===S.date?'':' hidden'}>`+head(d)+(by(d).map(card).join('')||(can?`<div class="agnone"><p>Nessun tavolo stasera: apri tu il primo.</p><button type="button" class="p agnew">Apri un tavolo</button></div>`:`<p class="muted agnone">Nessun tavolo stasera.</p>`))+'</section>').join('')}</div>`;
 // v41.8.1 — si vede solo il giorno scelto (prima: elenco unico + scroll, che con pochi tavoli lasciava in vista quelli di oggi)
 const go2=d=>{S.date=d;window._eve=d;const hk='serata/'+d;window._curKey=hk;if(location.hash.slice(1)!==hk)location.hash=hk;V.querySelectorAll('.agdays [data-d]').forEach(b=>{const on=b.dataset.d===d;b.classList.toggle('on',on);b.setAttribute('aria-selected',on?'true':'false')});V.querySelectorAll('#tl .agsec').forEach(x=>x.hidden=x.dataset.day!==d)};
 V.querySelectorAll('.agdays [data-d]').forEach(b=>b.onclick=()=>go2(b.dataset.d));
 if($('#agpross'))$('#agpross').onclick=()=>{const d=$('#agpross').dataset.d;go2(d);const h=document.getElementById('agd-'+d);if(h)h.scrollIntoView({block:'nearest'})};
 {const sc=V.querySelector('.agdays .agscroll');if(sc){const upd=()=>{const end=sc.scrollLeft+sc.clientWidth>=sc.scrollWidth-2;sc.classList.toggle('end',end);sc.classList.toggle('start',sc.scrollLeft>2)};sc.addEventListener('scroll',upd,{passive:true});upd();
  const on=sc.querySelector('[data-d].on');if(on&&sc.scrollWidth>sc.clientWidth){const l=on.offsetLeft-sc.offsetLeft;if(l+on.offsetWidth>sc.clientWidth-24)sc.scrollLeft=l-24}upd()}}
 V.querySelectorAll('.agnew').forEach(b=>b.onclick=()=>tFabGo());
 const setTipo=v=>{try{if(v)localStorage.setItem('pergioco-ag-tipo',v);else localStorage.removeItem('pergioco-ag-tipo')}catch(e){}goSer()};
 V.querySelectorAll('#agtf [data-tf]').forEach(b=>b.onclick=()=>setTipo(b.dataset.tf));
 if(window._agPopClose)window._agPopClose();
 let agPopEl=null,agPopPd=null,agPopKd=null;
 const closeAgPop=()=>{if(agPopEl){agPopEl.remove();agPopEl=null}if(agPopPd){document.removeEventListener('pointerdown',agPopPd,true);agPopPd=null}if(agPopKd){document.removeEventListener('keydown',agPopKd,true);agPopKd=null}
  V.querySelectorAll('.agmore,[id="agtipobtn"]').forEach(b=>b.setAttribute('aria-expanded','false'))};
 window._agPopClose=closeAgPop;
 const placeAg= (m,b)=>{const r=b.getBoundingClientRect(),pad=8,mw=Math.min(240,window.innerWidth-pad*2);m.style.width=mw+'px';
  const left=Math.min(Math.max(pad,r.right-mw),window.innerWidth-mw-pad);let top=Math.round(r.bottom+6);document.body.append(m);const mh=m.getBoundingClientRect().height;if(top+mh>window.innerHeight-pad)top=Math.max(pad,Math.round(r.top-mh-6));m.style.top=top+'px';m.style.left=left+'px'};
 const openAgPop=(btn,items,role)=>{const was=btn.getAttribute('aria-expanded')==='true';closeAgPop();if(was||!items.length)return;
  const m=document.createElement('div');m.id='agmenu';m.setAttribute('role',role||'menu');
  items.forEach(it=>{const x=document.createElement('button');x.type='button';x.setAttribute('role',role==='listbox'?'option':'menuitem');x.textContent=it.lab;if(it.danger)x.classList.add('danger');if(it.disabled)x.disabled=true;if(it.selected)x.setAttribute('aria-selected','true');x.onclick=()=>{closeAgPop();it.act()};m.append(x)});
  placeAg(m,btn);btn.setAttribute('aria-expanded','true');btn.setAttribute('aria-controls','agmenu');agPopEl=m;
  agPopPd=e=>{if(m.contains(e.target)||btn.contains(e.target))return;closeAgPop()};
  agPopKd=e=>{if(e.key==='Escape'){e.preventDefault();closeAgPop();btn.focus();return}if(e.key==='Tab')closeAgPop()};
  document.addEventListener('pointerdown',agPopPd,true);document.addEventListener('keydown',agPopKd,true)};
 V.querySelectorAll('.agmore').forEach(btn=>btn.onclick=ev=>{ev.preventDefault();ev.stopPropagation();const card=btn.closest('.card');if(!card)return;
  const extras=[...card.querySelectorAll('.agx [data-o],.agx [data-j],.agx [data-cancel],.agx [data-x]')].map(el=>({lab:el.textContent.trim(),danger:el.hasAttribute('data-x')||el.hasAttribute('data-cancel'),disabled:el.disabled,act:()=>el.click()}));
  openAgPop(btn,extras,'menu')});
 const tipobtn=$('#agtipobtn');
 if(tipobtn)tipobtn.onclick=ev=>{ev.preventDefault();ev.stopPropagation();const tutto=(typeof TT!=='undefined'&&TT.t)?TT.t('tutto'):'Tutto';
  const items=[{lab:tutto,selected:!tipoF,act:()=>setTipo('')}].concat(tipiAtt.map(x=>({lab:((x.icona||'')+' '+x.nome).trim(),selected:tipoF===x.id,act:()=>setTipo(x.id)})));
  openAgPop(tipobtn,items,'listbox')};
 $('#agcal').onclick=()=>{const i=$('#sd');try{i.showPicker()}catch(e){i.click()}};
 $('#sd').onchange=e=>{const v=e.target.value;if(!isoOk(v)||v<oggi){toast('Data non valida');return}S.date=v;window._eve=v;go('serata')};
 window._agNew=()=>(typeof window.agSheet==='function'?window.agSheet:agSheet)({gs,ms,meM,staff,S,oggi});if($('#tfab'))$('#tfab').onclick=tFabGo;
 const T=async id=>(await DB.allTables()).find(t=>t.id===id);
 V.querySelectorAll('[data-sd]').forEach(b=>b.onclick=async()=>{const t=await T(b.dataset.sd);if(!t||!meM||t.status!=='open')return;const pl=t.players||[];if(pl.some(p=>p.memberId===meM.id))return goSer();if(pl.length>=t.seats)return toast('Tavolo pieno');
  try{await DB.seat(t.id,'join',meM.id);toast('Ti sei seduto al tavolo')}catch(e){toast(PGICO.m('⚠️ ')+(e.message||'Non è stato possibile sederti'))}goSer()});
 V.querySelectorAll('[data-lv]').forEach(b=>b.onclick=async()=>{const t=await T(b.dataset.lv);if(!t||!meM)return;if(t.hostId===meM.id&&!adminMode()){toast('Non puoi lasciare il tavolo che hai aperto: annullalo');return}
  try{await DB.seat(t.id,'leave',meM.id);toast('Hai lasciato il posto')}catch(e){toast(PGICO.m('⚠️ ')+(e.message||'Non è stato possibile lasciare il posto'))}goSer()});
 V.querySelectorAll('[data-j]').forEach(b=>b.onclick=async()=>{if(!adminMode())return;const t=await DB.tableFresh(b.dataset.j);if(!t)return;const guests=(t.players||[]).filter(p=>!p.memberId);const ids=await pickMembers(ms,t.players.filter(p=>p.memberId).map(p=>p.memberId),'Giocatori al tavolo',t.seats-guests.length);if(!ids)return;
  if(!ids.includes(t.hostId)&&!await ask('Il padrone di casa lascia il tavolo?'))return;await DB.saveTable({id:t.id,players:[...ids.map(memberId=>({memberId})),...guests]});goSer()});
 V.querySelectorAll('[data-o]').forEach(b=>b.onclick=async()=>{const t=await DB.tableFresh(b.dataset.o);if(!t)return;if(!(adminMode()||meM&&meM.id===t.hostId))return;if(t.players.length>=t.seats)return toast('Tavolo pieno');const n=(await askText('Nome dell\'ospite')||'').trim().slice(0,40);if(!n)return;await DB.saveTable({id:t.id,players:[...t.players,{guest:true,name:n}]});goSer()});
 V.querySelectorAll('[data-c]').forEach(b=>b.onclick=async()=>{const t=await DB.tableFresh(b.dataset.c);if(!t)return;if(!(adminMode()||meM&&meM.id===t.hostId))return;
  views.nuova({fromTable:t.id,gameId:t.gameId,date:t.date,players:t.players.map(p=>p.memberId?{memberId:p.memberId}:{guest:true,name:p.name})})});
 V.querySelectorAll('[data-cancel]').forEach(b=>b.onclick=async()=>{const t=await T(b.dataset.cancel);if(!t||!meM||meM.id!==t.hostId||adminMode())return;if(t.status!=='open')return toast('Il tavolo è già chiuso');if(!await ask('Vuoi annullare questo tavolo? I posti prenotati verranno liberati e il tavolo sparirà dall\'Agenda.'))return;
  try{await DB.cancelTable(t.id);toast('Tavolo annullato')}catch(e){toast(PGICO.m('⚠️ ')+(e.message||'Non è stato possibile annullare il tavolo'))}goSer()});
 V.querySelectorAll('[data-x]').forEach(b=>b.onclick=async()=>{if(!adminMode()||isMod())return;if(!await ask('Eliminare il tavolo?'))return;await DB.deleteTable(b.dataset.x);toast('Tavolo eliminato');goSer()});
 V.querySelectorAll('[data-sh]').forEach(b=>b.onclick=async()=>{const t=await T(b.dataset.sh);if(!t)return;await condividiTavolo(t,gs)})},
async config(){if(!adminMode()||isMod()){V.innerHTML=('<div class="card"><p class="muted">'+PGICO.i('🔒')+' Solo gli admin possono modificare la configurazione.</p></div>');return}
 await Promise.all([BRAND.load(true),MOD.load(true),TXT.load(true),typeof GDRB!=='undefined'?GDRB.load(true):Promise.resolve()]);const v=JSON.parse(JSON.stringify(BRAND.v)),mv=JSON.parse(JSON.stringify(MOD.v)),tv=JSON.parse(JSON.stringify(TXT.v)),C=[['primario','Colore principale','pulsanti e titoli'],['secondario','Colore secondario','dettagli e collegamenti'],['accento','Colore di risalto','evidenziazioni'],['sfondo','Sfondo pagina',''],['barra1','Barra in alto: inizio','gradiente a sinistra'],['barra2','Barra in alto: fine','gradiente a destra'],['filo','Filo sotto la barra','']];
 const fld=(k,l,ph,max,h)=>`<label for="cf-${k}"><span class="kw">${l}</span>${h?` <span class="muted sm">${h}</span>`:''}</label><input id="cf-${k}" maxlength="${max}" placeholder="${esc(ph)}" value="${esc(v[k])}">`;
 const logo=(k,l,h)=>`<label><span class="kw">${l}</span> <span class="muted sm">${h}</span></label><div class="cflogo"><span class="cfimg${k==='logo_barra'?' dk':''}" id="cfi-${k}">${v[k]?'<img alt="" src="'+esc(v[k])+'">':'—'}</span><input type="file" id="cff-${k}" accept="image/svg+xml,image/png,image/jpeg,image/webp"><button class="s" data-cfx="${k}" type="button">Rimuovi</button></div>`;
 V.innerHTML=`<div class="hrow"><h2>${PGICO.i('⚙️')} Configurazione</h2></div><p class="muted sm">ⓘ Nome, motto e colori valgono per tutti i soci. Solo gli admin possono cambiarli.</p>
 <div class="card"><h3>Associazione</h3>${fld('nome','Nome',CFG.nome,40,'obbligatorio')}${fld('motto','Motto','Gioca, prenota, condividi',80)}${fld('citta','Città',CFG.citta,40)}${fld('instagram','Instagram',CFG.instagram,30,'senza @')}${fld('email','Email contatto','info@…',120)}</div>
 <div class="card"><h3>Logo</h3>${logo('logo_barra','Logo per la barra','chiaro, su sfondo scuro')}${logo('logo','Logo completo','a colori, su sfondo chiaro')}<p class="muted sm">ⓘ SVG, PNG, JPG o WebP, massimo ~110 KB.</p></div>
 <div class="card"><h3>Colori</h3>${C.map(([k,l,h])=>`<div class="cfcol"><input type="color" id="cfc-${k}" value="${esc(v.colori[k])}"><label for="cfc-${k}"><span class="kw">${l}</span>${h?`<br><span class="muted sm">${h}</span>`:''}</label><code id="cfh-${k}">${esc(v.colori[k])}</code></div>`).join('')}
 <div class="cfprev" id="cfprev"><div class="cfbar"><b id="cfpn"></b><small id="cfpm"></small></div><div class="cfbody"><button class="p" type="button">Pulsante</button> <span class="kw">parola chiave</span> <a href="#" onclick="return false">collegamento ▸</a></div></div>
 <button class="s" type="button" id="cfdef">↺ Colori originali</button></div>
 <div class="card"><h3>Moduli</h3><p class="muted sm">ⓘ Spento = nascosto a tutti. I dati restano salvati e tornano visibili quando lo riaccendi.</p>
 ${[['coppa',PGICO.m('🏆'),'Torneo a coppa','negli Eventi e nei Record, con badge'],['sfida',PGICO.m('⚖️'),'Sfida tra meccaniche','strumento dello staff'],['libri',PGICO.m('📚'),'Libri sociali','registro soci e volontari (staff)']].map(([k,ic,l,h])=>`<div class="cfmod"><label class="cfsw"><input type="checkbox" id="cm-${k}"${mv[k].attivo?' checked':''}><span class="kw">${ic} ${l}</span> <span class="muted sm">${h}</span></label>
 ${'nome' in mv[k]?`<div class="cfmf" id="cmf-${k}"${mv[k].attivo?'':' hidden'}><label for="cm-${k}-nome">Nome</label><input id="cm-${k}-nome" maxlength="40" placeholder="${esc(MOD_DEF[k].nome)}" value="${esc(mv[k].nome)}"><label for="cm-${k}-desc">Descrizione <span class="muted sm">facoltativa</span></label><input id="cm-${k}-desc" maxlength="120" value="${esc(mv[k].desc||'')}"></div>`:''}</div>`).join('')}</div>
 ${typeof GDRB!=='undefined'?GDRB.formHtml():''}
 <details class="card cftx" id="cftx"><summary><h3>Testi avanzati</h3> <span class="muted sm">nomi propri, regolamenti, dati dell'ente</span></summary><p class="muted sm">ⓘ Lasciali così per i testi originali. Niente &lt; &gt; nei testi.</p>
 ${[['Sfida tra meccaniche',['santo','festa','antero','anteri']],['Torneo a coppa',['coppa_breve','coppa_plur','coppa_intro','coppa_regole_tavoli','coppa_regole_1v1']],['Libri sociali',['ente_nome','ente_cf']],['Pagina Giochi',['gm_tutto','gm_gdt','gm_gdr','collezione','g8_oggi','g8_prox','g8_tav1','g8_tavn','g8_lib1','g8_libn','g8_pieni']],['Profilo · livello',['lv_invito','lv_come','lv_max']],['Gestione Partite',['gp_period','gp_all','gp_range','gp_member','gp_from','gp_to']],['Import BGG e RPGGeek',['ibgg_titolo','ibgg_sub','ibgg_src','ibgg_viaFile','ibgg_viaUser','ibgg_viaUserSoon','ibgg_viaUserHelp','ibgg_viaUserGo','ibgg_viaUserWait','ibgg_viaUserErr','ibgg_viaUserCheck','ibgg_viaUserOk','ibgg_viaUserMissing','ibgg_viaUserRecent','ibgg_viaUserRemove','ibgg_attrib','ibgg_anteprima','ibgg_mostra','ibgg_tutto','ibgg_importa','ibgg_esito','irpg_src','irpg_titolo','irpg_sub','irpg_viaUser','irpg_viaUserHelp','irpg_viaUserWait','irpg_viaUserErr','irpg_viaUserMissing','irpg_attrib','irpg_fileHelp','irpg_viaFileSub','irpg_viaUserSub']],['Tavoli',['tt_pieno','tt_wa','tt_ora','tt_ora_lab','tt_gest','tt_tipi','tt_cap','tt_master','tt_gioco','tt_nota','tt_posti','tt_versione','tt_versione_ph','tt_filtro','tt_tutto','tt_reg_gdr','tt_reg_altro','tt_sistema','tt_avventura','tt_sessione','tt_oneshot','tt_campagna','tt_sess_n','tt_esito','tt_conclusa','tt_incorso','tt_esito_nota','tt_pg','tt_nome_partita']]].map(([g,ks])=>`<p class="kw cftg">${g}</p>${ks.map(k=>{const L=TXT.LIM[k][1],lg=TXT.LUNGHI.includes(k);return`<label for="ct-${k}">${esc(TXT.L[k])}</label>${lg?`<textarea id="ct-${k}" maxlength="${L}" rows="3">${esc(tv[k])}</textarea>`:`<input id="ct-${k}" maxlength="${L}" placeholder="${esc(TXT_DEF[k])}" value="${esc(tv[k])}">`}`}).join('')}`).join('')}
 <button class="s" type="button" id="ctdef">↺ Testi originali</button></details>
 <p class="muted sm" id="cferr" role="alert"></p><div class="card" id="cfpriv"><h3>Privacy</h3>
 <p class="muted sm">ⓘ Il testo lo vedono i soci alla registrazione e al primo accesso. Solo gli admin lo modificano. Pubblicando una nuova versione, tutti dovranno accettarla di nuovo.</p>
 <p class="muted sm" id="priv-bozza-note">C'è una bozza già preparata, non in vigore. I soci non devono riaccettarla finché un admin non pubblica una nuova versione, e solo dopo il via del Direttivo.</p>
 <button class="s" type="button" id="priv-bozza">Carica la bozza nell'editor</button>
 <label for="priv-tit">Titolare del trattamento</label><input id="priv-tit" maxlength="200" placeholder="${esc(CFG.nomeCompleto)}">
 <label for="priv-tx">Testo dell'informativa</label><textarea id="priv-tx" maxlength="20000" rows="14"></textarea>
 <p class="muted sm" id="priv-now">Versione in vigore: —</p>
 <button class="p" type="button" id="priv-pub">Pubblica una nuova versione</button>
 <p class="muted sm">I soci già registrati la vedranno al prossimo accesso.</p>
 <div id="priv-cons"></div></div>
 <button class="p" id="cfsave" style="width:100%">${PGICO.i('💾')} Salva configurazione</button>`;
 const rdt=()=>{for(const k in TXT_DEF)tv[k]=$('#ct-'+k).value.trim();return tv};
 const rd=()=>{for(const k of ['nome','motto','citta','instagram','email'])v[k]=$('#cf-'+k).value.trim();v.instagram=v.instagram.replace(/^@/,'');for(const[k]of C)v.colori[k]=$('#cfc-'+k).value;return v};
 const rdm=()=>{for(const k of Object.keys(mv)){mv[k].attivo=$('#cm-'+k).checked;if('nome' in mv[k]){mv[k].nome=$('#cm-'+k+'-nome').value.trim();mv[k].desc=$('#cm-'+k+'-desc').value.trim();$('#cmf-'+k).hidden=!mv[k].attivo}}return mv};
 const prev=()=>{rd();rdm();const P=$('#cfprev');BRAND.vars(v.colori,P);$('#cfpn').textContent=v.nome||'—';$('#cfpm').textContent=v.motto;for(const[k]of C)$('#cfh-'+k).textContent=v.colori[k];rdt();const gv=typeof GDRB!=='undefined'?GDRB.read():null,ge=gv&&GDRB.errors(gv)||[];const e=[...BRAND.errors(v),...MOD.errors(mv),...TXT.errors(tv),...ge];$('#cferr').textContent=e.length?PGICO.m('⚠️ ')+e.join(' · '):''};
 V.querySelectorAll('input:not([type=file]),textarea').forEach(i=>i.oninput=i.onchange=prev);if(typeof GDRB!=='undefined')GDRB.bindConfig(prev);prev();
 $('#ctdef').onclick=()=>{for(const k in TXT_DEF)$('#ct-'+k).value=TXT_DEF[k];prev()};
 for(const k of ['logo','logo_barra']){$('#cff-'+k).onchange=e=>{const f=e.target.files[0];if(!f)return;if(f.size>110*1024)return toast(PGICO.m('⚠️ Logo troppo grande (max ~110 KB)'));const r=new FileReader();r.onload=()=>{const u=String(r.result);if(!BRAND.LOGO.test(u)||(/^data:image\/svg/.test(u)&&BRAND.svgBad(u)))return toast(PGICO.m('⚠️ Logo non valido o non sicuro'));v[k]=u;$('#cfi-'+k).innerHTML='<img alt="">';$('#cfi-'+k).firstChild.src=u;prev()};r.readAsDataURL(f)}}
 V.querySelectorAll('[data-cfx]').forEach(b=>b.onclick=()=>{v[b.dataset.cfx]='';$('#cfi-'+b.dataset.cfx).textContent='—'});
 $('#cfdef').onclick=()=>{for(const[k]of C)$('#cfc-'+k).value=BRAND_DEF.colori[k];prev()};
 $('#cfsave').onclick=async()=>{prev();const gv=typeof GDRB!=='undefined'?GDRB.read():null,ge=gv?GDRB.errors(gv):[];const e=[...BRAND.errors(v),...MOD.errors(mv),...TXT.errors(tv),...ge];if(e.length){if(TXT.errors(tv).length)$('#cftx').open=true;if(ge.length){const c=document.getElementById('cfgdr');if(c)c.scrollIntoView({block:'nearest'})}return toastVal(e[0],'E-CFG-V')}try{await BRAND.save(v);await MOD.save(mv);await TXT.save(tv);if(gv)await GDRB.save(gv);toast(PGICO.m('✅ Configurazione salvata'))}catch(err){err.val?toastVal(err.message,'E-CFG-V'):toastErr(err,'CONFIG','Salvataggio non riuscito')}};
 if(typeof PRIV!=='undefined'&&PRIV.mountConfig)await PRIV.mountConfig(V)},
async altro(){const hp=await DB.hasPin();
 V.innerHTML=`<div id="bkp" hidden><h2>Backup dei dati</h2><div class="card"><p class="muted">I dati sono salvati sul server dell'associazione. Qui puoi scaricarne una copia manuale in JSON (non include i Libri sociali).</p>
 <button class="p" id="ex">${PGICO.i('⬇️')} Esporta JSON</button><label>Importa un backup (sostituisce i dati attuali)</label><input type="file" id="im" accept="application/json"></div></div>
 <div class="hrow" id="pth" hidden><h2 id="pt">${PGICO.i('🔒')} Pannello admin</h2></div><div class="card" id="adm"></div><div class="card muted">Associazione ${esc(BRAND.v.nome)}${BRAND.v.citta?' · '+esc(BRAND.v.citta):''} · v${APP_VERSION}</div>`;
 
 $('#ex').onclick=async()=>{const b=new Blob([await DB.export()],{type:'application/json'});const a=document.createElement('a');a.href=URL.createObjectURL(b);a.download=CFG.slug+'-backup-'+romeToday()+'.json';a.click()};
 $('#im').onchange=async e=>{const f=e.target.files[0];if(f&&f.size>IMP_MAX_MB*1048576)return modal(`${PGICO.m('⚠️')} Il file è troppo grande (massimo ${IMP_MAX_MB} MB).`,{cancel:false});if(!f||!await ask('Sostituire tutti i dati con il backup?'))return;try{await DB.import(await f.text());admin=false;toast('Backup importato');go('altro')}catch(err){toastErr(err,'BACKUP')}};
 const A=$('#adm');const R=!!DB.remote&&DB.status==='online';
 if(R&&!admin){admin=await DB.remote.isAdmin();drawModeBtn()}
 $('#bkp').hidden=!(admin&&adminMode()&&!isMod());
 if(isMod())$('#pt').textContent=PGICO.m('🛡 Pannello moderatore');
 if(admin&&uiMode()==='user'){A.innerHTML=`<p class="muted">Sei in <b>modalità utente</b>: vedi l'app come un socio qualsiasi.</p><button class="p" id="tm">${isMod()?(PGICO.i('🛡')+' Passa a modalità moderatore'):(PGICO.i('🔧')+' Passa a modalità admin')}</button>`;$('#tm').onclick=()=>setMode('admin');return}
 if(R&&!admin){A.innerHTML=`<p class="muted">Accesso admin con l'account Supabase.</p><label>Email</label><input id="le" type="email" autocomplete="username"${EMA}><label>Password</label><input id="lp" type="password" autocomplete="current-password"><button class="p" id="lg">Entra</button>`;
  $('#lg').onclick=async()=>{let ok;try{ok=await DB.remote.signIn(normEmail($('#le').value),$('#lp').value)}catch(err){return toastErr(err,'LOGIN','Accesso non riuscito')}
   if(!ok){await DB.remote.signOut();return toastVal('Questo account non ha il ruolo di admin o moderatore: chiedi a un admin di abilitarlo','E-LOGIN-V2')}admin=true;drawModeBtn();go('altro')};return}
 if(!R&&!admin){A.innerHTML='<p class="muted">Il pannello è disponibile solo con la connessione a internet.</p>';return}
 if(!R&&!hp){A.innerHTML=`<p class="muted">Primo accesso: scegliete un PIN admin (almeno 4 cifre).</p><label>Nuovo PIN</label><input id="p1" type="password" inputmode="numeric"><label>Ripeti PIN</label><input id="p2" type="password" inputmode="numeric"><button class="p" id="ps">Imposta PIN</button>`;
  $('#ps').onclick=async()=>{const a=$('#p1').value;if(!/^\d{4,}$/.test(a))return toast('Il PIN deve avere almeno 4 cifre');if(a!==$('#p2').value)return toast('I PIN non coincidono');await DB.setPin(a);admin=true;toast('PIN impostato');go('altro')};return}
 if(!admin){A.innerHTML=`<label>PIN admin</label><input id="pi" type="password" inputmode="numeric"><button class="p" id="pe">Entra</button>`;
  $('#pe').onclick=async()=>{if(await DB.checkPin($('#pi').value)){admin=true;drawModeBtn();go('altro')}else toast('PIN errato')};return}
 const ms=await DB.members(),leg=await DB.legacyNames(),gs=await DB.games(),ps=await DB.plays();if(typeof RC!=='undefined'&&RC.loadSospesi)await RC.loadSospesi();let edit=null,gf='';const af={period:'all',member:'',from:'',to:''};
 const TB=()=>`${MOD.on('sfida')?`<button class="s" id="aant" title="Solo staff">${PGICO.i('⚖️')} ${esc(MOD.nome('sfida'))}</button>`:''}${!isMod()?('<button class="s" id="acfg" style="width:100%;margin-bottom:8px">'+PGICO.i('⚙️')+' Configurazione</button>'):''}<button class="s" id="ast" style="width:100%;margin-bottom:8px">${PGICO.i('📊')} Statistiche associazione</button>${!R||!MOD.on('libri')?'':('<button class="s" id="alib" style="width:100%;margin-bottom:8px">'+PGICO.i('📚')+' Libri sociali (soci e volontari)')+(isMod()?' · sola lettura':'')+'</button>'}<button class="s" id="aric" style="width:100%;margin-bottom:8px">${PGICO.i('🏅')} Ricompense</button><div><div class="seg" id="atab"><button data-a="soci" class="${adminTab==='soci'?'on':''}">Soci</button>${isMod()?'':`<button data-a="partite" class="${adminTab==='partite'?'on':''}">Partite</button>`}${R?`<button data-a="account" class="${adminTab==='account'?'on':''}">Codici</button>`:''}${R&&!isMod()?`<button data-a="mods" class="${adminTab==='mods'?'on':''}">Moderatori</button>`:''}</div></div>`;
 const bind=()=>{$('#ast').onclick=()=>go('stats');if($('#acfg'))$('#acfg').onclick=()=>go('config');if($('#aant'))$('#aant').onclick=()=>openAntero();if($('#alib'))$('#alib').onclick=()=>go('libri');if($('#aric'))$('#aric').onclick=()=>go('ricompense');$('#atab').onclick=e=>{if(e.target.dataset.a){adminTab=e.target.dataset.a;draw()}}};
 const drawPlays=()=>{if(!adminMode()||isMod())return;const l=gestionePlaysFilter(ps,{...af,game:gf},romeEveningDate());A.innerHTML=TB()+`<label>Filtra per gioco</label><select id="gf"><option value="">Tutto (${ps.length})</option>${gs.map(g=>`<option value="${g.id}"${g.id===gf?' selected':''}>${esc(g.name)}</option>`)}</select>
 <div class="agfilters"><div><label for="afperiod">${esc(TXT.g('gp_period'))}</label><select id="afperiod">${[['all',TXT.g('gp_all')],['month',PF_L['1m']],['year',PF_L.y],['custom',TXT.g('gp_range')]].map(([v,n])=>`<option value="${v}"${af.period===v?' selected':''}>${esc(n)}</option>`).join('')}</select></div>
 <div><label for="afmember">${esc(TXT.g('gp_member'))}</label><select id="afmember"><option value="">${esc(TXT.g('gp_all'))}</option>${ms.filter(m=>ps.some(p=>p.players.some(x=>x.memberId===m.id))).map(m=>`<option value="${esc(m.id)}"${af.member===m.id?' selected':''}>${esc(memberName(m))}</option>`).join('')}</select></div></div>
 ${af.period==='custom'?`<div class="agfilters"><div><label for="affrom">${esc(TXT.g('gp_from'))}</label><input id="affrom" type="date" value="${esc(af.from)}"></div><div><label for="afto">${esc(TXT.g('gp_to'))}</label><input id="afto" type="date" value="${esc(af.to)}"></div></div>`:''}
 <p class="muted" role="status">${l.length} / ${ps.length}</p>
 <div style="margin-top:8px" id="aplays">${l.map(p=>`<div class="rec gestionepartita pclick"${p.id?` data-pid="${esc(p.id)}"`:''}><span><span class="kw kwg">${playTitle(gs,p)}</span><br><span class="gpdate"><span class="kw kwd">${linkEvening(p.date,fmt(p.date))}</span> · ${dayName(p.date)}${durOk(p.duration)?' · '+CLK+' '+durOk(p.duration)+' min':''} · </span><br><span class="gpnames">${p.players.map(x=>x.memberId?mLink(x.memberId,esc(memberName(ms.find(m=>m.id===x.memberId)||{nome:'Socio'}))):esc(x.name||'Ospite')).join(' · ')}</span></span><span style="flex:0 0 auto"><button class="s" data-pe="${p.id}">${PGICO.i('✏️')}</button> <button class="s" data-pd="${p.id}">${PGICO.i('🗑')}</button></span></div>`).join('')||'<p class="muted">Nessuna partita.</p>'}</div>`;bind();
  $('#afperiod').onchange=e=>{af.period=e.target.value;drawPlays()};$('#afmember').onchange=e=>{af.member=e.target.value;drawPlays()};['from','to'].forEach(k=>{const e=$('#af'+k);if(e)e.onchange=()=>{af[k]=e.value;drawPlays()}});
  $('#gf').onchange=e=>{gf=e.target.value;drawPlays()};if(typeof gpMount==='function')gpMount($('#gf'),gs.filter(g=>ps.some(p=>p.gameId===g.id)),ps,typeof XP!=='undefined'?XP.me:null,{clear:'Mostra tutte le partite',none:'Tutte le partite ('+ps.length+'): tocca una scorciatoia o cerca un gioco per filtrare.'});
  A.querySelectorAll('[data-pe]').forEach(b=>b.onclick=()=>{location.hash='altro';views.nuova(ps.find(p=>p.id===b.dataset.pe));scrollTo(0,0)});
  A.querySelectorAll('[data-pd]').forEach(b=>b.onclick=async()=>{const p=ps.find(x=>x.id===b.dataset.pd);if(!await ask(`Eliminare la partita a ${gname(gs,p.gameId)} del ${fmt(p.date)}?`))return;await DB.deletePlay(p.id);toast('Partita eliminata');go('altro')})};
 const drawSoci=async()=>{const e=edit||{};
  let nLibro=null,nOsp=0;
  try{if(typeof LB!=='undefined'){const rows=await LB.list('libro_soci');const ids=new Set((rows||[]).filter(r=>r.member_id&&r.numero_tessera).map(r=>r.member_id));nLibro=ms.filter(m=>(typeof socioAttivo==='function'?socioAttivo(m):m.active)&&m.tessera&&ids.has(m.id)).length}}catch(_){}
  if(nLibro==null)nLibro=ms.filter(m=>(typeof socioAttivo==='function'?socioAttivo(m):m.active)&&m.tessera).length;
  try{(await DB.plays()).forEach(p=>(p.players||[]).forEach(x=>{if(!x.memberId&&x.name)nOsp++}))}catch(_){}
  const nApp=ms.filter(m=>typeof socioAttivo==='function'?socioAttivo(m):m.active).length;
  let nextT=e.tessera||'';if(!String(nextT).trim()&&DB.remote&&DB.remote.client){try{const {data,error}=await DB.remote.client.rpc('next_tessera');if(!error&&data)nextT=data}catch(_){}}
  const cntTxt=`${nApp} soci attivi · ${nLibro} soci nel libro (con tessera)${nApp>nLibro?` · ${nApp-nLibro} in app da completare`:''}${nOsp?` · ${nOsp} ospiti nelle partite`:''}`;
 A.innerHTML=TB()+`<p class="muted">${cntTxt}</p>
 <label>${e.id?'Modifica socio':'Registrazione d\'emergenza'}</label>${e.id?'':`<p class="muted sm">Registra la persona nell'app prima che entri nel libro soci. Non si creano doppioni su tessera o su nome e cognome. Quando la riga arriva nel libro soci, si unisce in automatico se il riconoscimento è univoco.</p>`}<div class="row"><input id="mn" placeholder="Nome" maxlength="80" value="${esc(e.nome||'')}"><input id="mc2" placeholder="Cognome" maxlength="80" value="${esc(e.cognome||'')}"></div>
 <div class="row" style="margin-top:6px"><input id="mso" placeholder="Soprannome (facoltativo)" maxlength="40" value="${esc(e.soprannome||'')}"><input id="mt" maxlength="30" placeholder="${e.id?'N. tessera':'Tessera (vuoto = primo numero libero)'}" value="${esc(e.tessera||nextT||'')}"></div>
 <button class="p" id="msv">${e.id?'Salva modifiche':'Registra'}</button>${e.id?'<button class="s" id="mx" style="width:100%;margin-top:6px">Annulla</button>':''}
 <div style="margin-top:12px">${ms.map(m=>`<div class="rec" data-mid="${esc(m.id)}" data-sospeso="${m.sospeso?1:0}"><span>${nmH(m)}${m.tessera?` <span class="chip">#${esc(m.tessera)}</span>`:''}${m.sospeso?' <span class="chip off">sospeso</span>':m.active?'':' <span class="chip off">disattivato</span>'}</span>
  <span style="flex:0 0 auto"><button class="s" data-e="${m.id}">${PGICO.i('✏️')}</button> ${m.sospeso?`<button class="s" data-s="${m.id}" data-son="0">${PGICO.i('↩️')} Riattiva</button>`:`<button class="s" data-t="${m.id}">${m.active?'Disattiva':'Riattiva'}</button> <button class="s" data-s="${m.id}" data-son="1">Sospendi</button>`} <button class="s" data-del="${m.id}">Elimina</button></span></div>`).join('')||'<p class="muted">Nessun socio.</p>'}</div>
 ${leg.length?`<label style="margin-top:14px"><b>Collega a socio</b>: nomi delle partite registrate prima dell'elenco soci</label>${leg.map(([n,c],i)=>`<div class="prow"><input disabled value="${esc(n)} (${c})"><select id="lk${i}"><option value="">Scegli…</option>${ms.map(m=>`<option value="${m.id}">${esc(memberName(m))}</option>`)}<option value="guest">È un ospite</option></select><button class="s" data-l="${i}">${PGICO.i('✓')}</button></div>`).join('')}`:''}
 ${R?`<label style="margin-top:14px"><b>Dati di questo telefono</b></label>${localStorage.getItem('pergioco-migrated')?'<p class="muted">Già caricati su Supabase.</p>':'<button class="p" id="mig">Carica i dati di questo telefono su Supabase</button>'}`:`<label style="margin-top:14px"><b>Cambia PIN</b></label><div class="row"><input id="np" type="password" inputmode="numeric" placeholder="Nuovo PIN"><button class="s" id="cp" style="flex:0 0 auto">Cambia</button></div>`}`;bind();
 if($('#mx'))$('#mx').onclick=()=>{edit=null;drawSoci()};
 $('#msv').onclick=async()=>{const nome=$('#mn').value.trim(),cognome=$('#mc2').value.trim(),tess=$('#mt').value.trim();if(!nome)return toast('Il nome è obbligatorio');
  if(tess&&ms.some(m=>m.id!==(edit&&edit.id)&&String(m.tessera||'').trim().toLowerCase()===tess.toLowerCase()))return toast('Questo numero di tessera è già usato');
  const k=typeof nameTokens==='function'?nameTokens(nome,cognome):'';
  if(k&&ms.some(m=>m.id!==(edit&&edit.id)&&nameTokens(m.nome,m.cognome)===k))return toast('Esiste già un socio con lo stesso nome e cognome');
  try{const row={...(edit||{}),nome,cognome,soprannome:$('#mso').value.trim()};if(tess)row.tessera=tess;else if(!edit)row.tessera=undefined;else if(edit&&!tess){/* admin può lasciare la tessera invariata se il campo è vuoto solo in creazione */}await DB.saveMember(row);toast(edit?'Socio aggiornato':'Registrazione d\'emergenza salvata');go('altro')}catch(err){toastErr(err,'SOCI')}};
 A.querySelectorAll('[data-e]').forEach(b=>b.onclick=()=>{edit=ms.find(m=>m.id===b.dataset.e);drawSoci()});
 A.querySelectorAll('[data-t]').forEach(b=>b.onclick=async()=>{const m=ms.find(x=>x.id===b.dataset.t);await DB.saveMember({id:m.id,active:!m.active});go('altro')});
 A.querySelectorAll('[data-del]').forEach(b=>b.onclick=async()=>{const m=ms.find(x=>x.id===b.dataset.del);if(!m||!DB.remote)return;
  try{const info=await DB.remote.memberRemoveInfo(m.id);
   if((info&&info.action)==='deactivate'){if(!await ask(memberName(m)+' ha uno storico (partite, tavoli o libro soci). Non si elimina: vuoi disattivarlo?'))return}
   else if(!await ask('Eliminare definitivamente '+memberName(m)+'? Non ha partite, tavoli né riga nel libro soci.'))return;
   const r=await DB.remote.memberRemove(m.id);toast((r&&r.action)==='deactivate'?'Socio disattivato':'Socio eliminato');go('altro')}catch(err){toastErr(err,'SOCI')}});
 A.querySelectorAll('[data-s]').forEach(b=>b.onclick=async()=>{const m=ms.find(x=>x.id===b.dataset.s);if(!m||typeof RC==='undefined')return;try{if(b.dataset.son==='1'){const d=await RC.askSospeso(m);if(!d)return;await RC.setSospeso(m.id,true,d.nota,d.rientro);toast('Socio sospeso')}else{await RC.setSospeso(m.id,false);toast('Socio di nuovo attivo')}go('altro')}catch(err){toastErr(err,'SOCI')}});
 A.querySelectorAll('[data-l]').forEach(b=>b.onclick=async()=>{const v=$('#lk'+b.dataset.l).value;if(!v)return toast('Scegli un socio');await DB.linkName(leg[b.dataset.l][0],v);toast('Collegato');go('altro')});
 if($('#mig'))$('#mig').onclick=async()=>{if(!await ask('Caricare su Supabase giochi, soci e partite salvati su questo telefono?'))return;try{const n=await DB.remote.uploadLocal();toast(n+' elementi caricati');go('altro')}catch(err){toastErr(err,'BACKUP')}};
 if($('#cp'))$('#cp').onclick=async()=>{const a=$('#np').value;if(!/^\d{4,}$/.test(a))return toast('Il PIN deve avere almeno 4 cifre');await DB.setPin(a);toast('PIN cambiato');$('#np').value=''}};
 const drawAcc=async()=>{const myUid=(await DB.remote.user())?.id;let cs=[];try{cs=await DB.remote.codes()}catch(e){A.innerHTML=TB()+'<p class="warn">'+esc((r=>`Non riesco a caricare i codici di registrazione: ${r.msg} [${r.code}]`)(errSpiega(e,'SOCI')))+'</p>';bind();return}
  const C=new Map(cs.map(c=>[c.member_id,c])),mn=id=>memberName(ms.find(m=>m.id===id));
  A.innerHTML=TB()+`<p class="muted">Ogni socio si registra con il suo <b>codice</b> personale (monouso). Generalo, copialo e mandaglielo tu (WhatsApp, a voce…). Per una password dimenticata rigenera il codice: il socio lo usa in Profilo → «Password dimenticata». In elenco, a campo vuoto, restano solo i soci da collegare.</p>
  <input id="ccq" type="search" maxlength="100" autocomplete="off" placeholder="🔍 Cerca socio per nome${isMod()?'':' o tessera'}" aria-label="Cerca socio"><p class="muted sm" id="ccn" role="status"></p>
  ${ms.filter(m=>m.active||m.userId).sort((a,b)=>(!!a.userId)-(!!b.userId)||(C.get(b.id)&&!C.get(b.id).used_at?1:0)-(C.get(a.id)&&!C.get(a.id).used_at?1:0)).map(m=>{const c=C.get(m.id);const st=m.userId?('collegato a '+(c&&c.used_for?c.used_for:memberName(m))):'da collegare';
   return`<div class="rec ccr" hidden data-new="${m.userId?0:1}" data-q="${esc([memberName(m),m.nome,m.cognome,m.soprannome,isMod()?'':m.tessera].filter(Boolean).join(' ').toLowerCase())}"><span>${avatarHtml(m,24)} ${nmH(m)}<br><span class="muted">${esc(st)}${c?` · codice ${c.used_at?'usato':'<b class="code">'+esc(c.code)+'</b> da usare'}`:''}</span></span>
   <span style="flex:0 0 auto;text-align:right">${c&&!c.used_at?`<button class="s" data-cc="${m.id}">${PGICO.i('📋')}</button> `:''}<button class="s" data-cg="${m.id}">${c?(PGICO.i('🔄')):(PGICO.i('🔑')+' Codice')}</button>${isMod()?'':m.userId?` <button class="s" data-ul="${m.id}">Scollega</button>`:(myUid&&!ms.some(x=>x.userId===myUid)?` <button class="s" data-me="${m.id}">${PGICO.i('🙋')} Sono io</button>`:'')}</span></div>`}).join('')||'<p class="muted">Nessun socio.</p>'}`;bind();
  // v41.8.1 — niente lista infinita: ricerca per nome/tessera, pochi risultati; a campo vuoto prima chi non ha ancora collegato l'account
  {const MAXR=6,rs=[...A.querySelectorAll('.ccr')],q=$('#ccq'),nn=$('#ccn');const f=()=>{const v=q.value.trim().toLowerCase();let k=0,tot=0;
   rs.forEach(r=>{const hit=v?r.dataset.q.includes(v):r.dataset.new==='1';if(hit)tot++;r.hidden=!(hit&&k<MAXR);if(!r.hidden)k++});
   nn.textContent=v?(tot?(tot>MAXR?`${tot} soci trovati: ne mostro ${MAXR}, scrivi ancora per restringere.`:''):'Nessun socio trovato.'):(tot?`ⓘ Da collegare (${tot}): ${tot>MAXR?`i primi ${MAXR}. `:''}Scrivi nome o tessera per vedere anche i già collegati.`:'ⓘ Tutti i soci sono collegati. Scrivi nome o tessera per cercarne uno.')};
   q.oninput=f;f()}
  const copy=async(t,m)=>{const msg=`Ciao ${m.nome}! Il tuo codice per registrarti all'app ${BRAND.v.nome} è ${t}\nApri ${APP_LINK}/#profilo → Registrati`;try{await navigator.clipboard.writeText(msg);toast('Messaggio con il codice copiato')}catch(e){await askText('Copia il messaggio:',msg)}};
  A.querySelectorAll('[data-cc]').forEach(b=>b.onclick=()=>copy(C.get(b.dataset.cc).code,ms.find(m=>m.id===b.dataset.cc)));
  A.querySelectorAll('[data-cg]').forEach(b=>b.onclick=async()=>{const id=b.dataset.cg;if(C.get(id)&&!await ask('Generare un nuovo codice? Quello vecchio smette di funzionare.'))return;try{const c=await DB.remote.newCode(id);await copy(c,ms.find(m=>m.id===id));drawAcc()}catch(e){toastErr(e,'SOCI')}});
  A.querySelectorAll('[data-me]').forEach(b=>b.onclick=async()=>{if(!await ask('Collegare il tuo account a '+mn(b.dataset.me)+'?'))return;try{await DB.remote.setLink(b.dataset.me,myUid);toast('Account collegato');go('altro')}catch(e){toastErr(e,'SOCI')}});
  A.querySelectorAll('[data-ul]').forEach(b=>b.onclick=async()=>{if(!await ask('Scollegare l\'account da '+mn(b.dataset.ul)+'? Per rientrare servirà un nuovo codice.'))return;try{await DB.remote.setLink(b.dataset.ul,null);toast('Account scollegato');go('altro')}catch(e){toastErr(e,'SOCI')}})};
 const drawSociMod=()=>{A.innerHTML=TB()+`<p class="muted">Come moderatore puoi fare una <b>registrazione d'emergenza</b> (non modificare né eliminare). La tessera si assegna da sola; solo un admin può cambiarla.</p>
 <label>Registrazione d'emergenza</label><p class="muted sm">Registra la persona nell'app prima che entri nel libro soci. Non si creano doppioni su nome e cognome.</p><div class="row"><input id="mn" placeholder="Nome" maxlength="80"><input id="mc2" placeholder="Cognome" maxlength="80"></div><input id="mso" placeholder="Soprannome (facoltativo)" maxlength="40" style="margin-top:6px"><button class="p" id="msv">Registra</button>
 <div style="margin-top:12px">${ms.filter(m=>typeof socioAttivo==='function'?socioAttivo(m):m.active).map(m=>`<div class="rec"><span>${avatarHtml(m,24)} ${nmH(m)}</span></div>`).join('')}</div>`;bind();
  $('#msv').onclick=async()=>{const nome=$('#mn').value.trim(),cognome=$('#mc2').value.trim();if(!nome)return toast('Inserisci il nome');
   const k=typeof nameTokens==='function'?nameTokens(nome,cognome):'';
   if(k&&ms.some(m=>nameTokens(m.nome,m.cognome)===k))return toast('Esiste già un socio con lo stesso nome e cognome');
   try{await DB.saveMember({nome,cognome,soprannome:$('#mso').value.trim()});toast('Registrazione d\'emergenza salvata: ora generagli il codice');adminTab='account';go('altro')}catch(e){toastErr(e,'SOCI')}}};
 const drawMods=async()=>{let l=[],ad=[];try{l=await DB.remote.moderators();if(typeof DB.remote.admins==='function')ad=await DB.remote.admins()}catch(e){A.innerHTML=TB()+'<p class="warn">'+esc((r=>`Non riesco a caricare l\'elenco dei moderatori: ${r.msg} [${r.code}]`)(errSpiega(e,'MOD')))+'</p>';bind();return}
  l=(l||[]).map(staffNorm);ad=(ad||[]).map(staffNorm);
  const taken=new Set([...l,...ad].flatMap(x=>[x.member_id,x.memberId].filter(Boolean)));
  const cand=ms.filter(m=>m.userId&&!taken.has(m.id)&&(typeof socioAttivo==='function'?socioAttivo(m):m.active!==false)).slice().sort((a,b)=>memberName(a).localeCompare(memberName(b),'it'));
  const opts=cand.map(m=>`<option value="${esc(m.id)}">${esc(memberName(m))}</option>`).join('');
  const superOn=isSuperadmin();
  A.innerHTML=TB()+`<p class="muted">I moderatori possono: aggiungere nuovi soci, generare/rigenerare i codici, gestire i tavoli dell'Agenda e registrare partite per gli altri. <b>Non</b> possono modificare o eliminare nulla né vedere tessere e stato account. Solo il superadmin può nominare o togliere gli admin.</p>
  <h3 class="alsub">Admin</h3>
  <div class="aladmlist">${ad.map(x=>staffCard(x,superOn&&!x.super,'admin')).join('')||'<p class="muted">Nessun admin.</p>'}</div>
  ${superOn?`<label>Nomina admin</label>
  <select id="amem" style="width:100%"${opts?'':' disabled'}><option value="">${opts?'— scegli —':'Nessun socio registrato disponibile'}</option>${opts}</select>
  <button class="p" id="aad" style="width:100%"${opts?'':' disabled'}>Nomina admin</button>
  <label>Oppure email</label>
  <input id="ae2" type="email" inputmode="email" placeholder="nome@email.it" style="width:100%" autocomplete="off">
  <button class="p" id="aae" style="width:100%">Nomina admin per email</button>`:''}
  <h3 class="alsub">Moderatori</h3>
  <div>${l.map(x=>staffCard(x,true,'mod')).join('')||'<p class="muted">Nessun moderatore.</p>'}</div>
  <label>Scegli un socio registrato</label>
  <select id="mmem" style="width:100%"${opts?'':' disabled'}><option value="">${opts?'— scegli —':'Nessun socio registrato disponibile'}</option>${opts}</select>
  <button class="p" id="mam" style="width:100%"${opts?'':' disabled'}>Nomina dal socio</button>
  <label>Oppure email (per chi non è ancora iscritto)</label>
  <input id="me2" type="email" inputmode="email" placeholder="nome@email.it" style="width:100%" autocomplete="off">
  <button class="p" id="ma" style="width:100%">Nomina per email</button>`;bind();
  const mam=document.getElementById('mam');if(mam)mam.onclick=async()=>{const id=document.getElementById('mmem').value;if(!id)return toast('Scegli un socio');try{await DB.remote.setModeratorMember(id,true);toast('Moderatore nominato');drawMods()}catch(x){toastErr(x,'MOD')}};
  document.getElementById('ma').onclick=async()=>{const e=normEmail(document.getElementById('me2').value);if(!/^\S+@\S+\.\S+$/.test(e))return toastVal('Email non valida: scrivila nel formato nome@dominio.it, senza spazi','E-LOGIN-V1');try{await DB.remote.setModerator(e,true);toast('Moderatore nominato');drawMods()}catch(x){toastErr(x,'MOD')}};
  const aad=document.getElementById('aad');if(aad)aad.onclick=async()=>{const id=document.getElementById('amem').value;if(!id)return toast('Scegli un socio');try{await DB.remote.setAdminMember(id,true);toast('Admin nominato');drawMods()}catch(x){toastErr(x,'ADMIN')}};
  const aae=document.getElementById('aae');if(aae)aae.onclick=async()=>{const e=normEmail(document.getElementById('ae2').value);if(!/^\S+@\S+\.\S+$/.test(e))return toastVal('Email non valida: scrivila nel formato nome@dominio.it, senza spazi','E-LOGIN-V1');try{await DB.remote.setAdmin(e,true);toast('Admin nominato');drawMods()}catch(x){toastErr(x,'ADMIN')}};
  A.querySelectorAll('[data-ar]').forEach(b=>b.onclick=async()=>{const row=ad.find(x=>x.email===b.dataset.ar);const chi=staffNome(row)||b.dataset.ar;if(!await ask('Rimuovere l\'admin '+chi+'?'))return;try{await DB.remote.setAdmin(b.dataset.ar,false);toast('Admin rimosso');drawMods()}catch(x){toastErr(x,'ADMIN')}});
  A.querySelectorAll('[data-mr]').forEach(b=>b.onclick=async()=>{const row=l.find(x=>x.email===b.dataset.mr);const chi=staffNome(row)||b.dataset.mr;if(!await ask('Rimuovere il moderatore '+chi+'?'))return;try{await DB.remote.setModerator(b.dataset.mr,false);toast('Moderatore rimosso');drawMods()}catch(x){toastErr(x,'MOD')}})};

  if(isMod()&&(adminTab==='partite'||adminTab==='mods'))adminTab='soci';
 const draw=()=>adminTab==='mods'&&R?drawMods():isMod()?(adminTab==='account'&&R?drawAcc():drawSociMod()):adminTab==='partite'?drawPlays():adminTab==='account'&&R?drawAcc():drawSoci();draw()},
async stats(){if(!adminMode()){V.innerHTML='<h2>Statistiche associazione</h2><p class="muted">Disponibili solo in modalità admin.</p>';return}
 const gs=await DB.games(),ps=pf(await DB.plays()),ms=await DB.members(),ts=pf(await DB.allTables()),ctx={plays:ps,games:gs,tables:ts};
 const ev=new Set(ps.map(p=>p.date)),guests=new Set();ps.forEach(p=>p.players.forEach(x=>{if(!x.memberId&&x.name)guests.add(norm(x.name))}));
 const act=new Set();ps.forEach(p=>p.players.forEach(x=>x.memberId&&act.add(x.memberId)));
 const mo={};ps.forEach(p=>{const k=p.date.slice(0,7);mo[k]=mo[k]||{n:0,e:new Set()};mo[k].n++;mo[k].e.add(p.date)});
 const nm={};ms.forEach(m=>{if(m.createdAt&&pfIn(m.createdAt)){const k=m.createdAt.slice(0,7);nm[k]=(nm[k]||0)+1}});
 const pl=Stats.players(ps,ms).filter(p=>p.member).sort((a,b)=>b.plays-a.plays||b.presences-a.presences||a.tP-b.tP),gc=Stats.gameCounts(gs,ps).filter(x=>x.n);
 const coop=ps.filter(p=>p.coop).length,avgP=ps.length?Math.round(ps.reduce((a,p)=>a+p.players.length,0)/ps.length*10)/10:0;
 const bdg=ms.reduce((a,m)=>a+Badges.unlocked('m:'+m.id,ctx).length,0),dur=ps.map(p=>durOk(p.duration)).filter(Boolean),durG=Object.values(ps.reduce((a,p)=>{const d=durOk(p.duration);if(d){const k=p.gameId;a[k]=a[k]||{id:k,s:0,n:0};a[k].s+=d;a[k].n++}return a},{})).map(x=>({...x,m:Math.round(x.s/x.n)})).sort((a,b)=>b.n-a.n||a.m-b.m);
 const box=(l,v)=>`<div class="card"><div class="muted">${l}</div><div class="big">${v}</div></div>`;
 V.innerHTML=`<button class="s" id="bk">← Indietro</button><h2 style="margin-top:10px">${PGICO.i('📊')} Statistiche associazione</h2>${pfHtml()}
 <div class="row">${box('Partite',ps.length)}${box('Serate',ev.size)}${box('Giochi',gs.length)}</div>
 <div class="row">${box('Soci',ms.length)}${box('Soci attivi',ms.filter(m=>typeof socioAttivo==='function'?socioAttivo(m):m.active).length)}${box('Ospiti',guests.size)}</div>
 <div class="row">${box('Hanno giocato',act.size)}${box('Media giocatori',avgP)}${box('Badge sbloccati',bdg)}</div>
 <div class="card"><b>${PGICO.i('📅')} Partite e serate per mese</b>${bars(Object.keys(mo).sort().map(k=>[mlab(k),mo[k].n,mo[k].e.size]),' serate')}</div>
 <div class="card"><b>${PGICO.i('🤝')} Cooperative vs competitive</b><div class="split"><i style="width:${ps.length?Math.round(coop/ps.length*100):0}%"></i></div><div class="rec"><span>${PGICO.i('🤝')} Cooperative ${coop}</span><span>${PGICO.i('⚔️')} Competitive ${ps.length-coop}</span></div></div>
 <div class="card"><b>${PGICO.i('🎲')} Giochi più giocati</b>${bars(gc.slice(0,10).map(x=>[x.game.name,x.n]))}</div>
 <div class="card"><b>${PGICO.i('⭐')} Soci più attivi</b>${bars(pl.slice(0,10).map(p=>[p.name,p.plays,p.wins]),' vitt.')}</div>
 <div class="card"><b>🆕 Nuovi soci per mese</b>${bars(Object.keys(nm).sort().map(k=>[mlab(k),nm[k]]))}</div>
 <div class="card"><b>${PGICO.i('🪑')} Agenda · tavoli</b><div class="rec"><span>Tavoli aperti in totale</span><b>${ts.length}</b></div><div class="rec"><span>Ancora aperti</span><b>${ts.filter(t=>t.status==='open').length}</b></div><div class="rec"><span>Chiusi e registrati</span><b>${ts.filter(t=>t.status==='closed').length}</b></div></div>
 <div class="card"><b>${PGICO.i('🕒')} Durata media partita</b><p class="muted">${dur.length?Math.round(dur.reduce((a,b)=>a+b,0)/dur.length)+' minuti':'Nessuna durata registrata nel periodo selezionato.'}</p>${durG.map(x=>`<div class="rec"><span>${esc(gname(gs,x.id))}<br><span class="muted">${x.n} partit${x.n>1?'e':'a'} con durata</span></span><b>${x.m} min</b></div>`).join('')}</div>`;
 $('#bk').onclick=()=>history.length>1?history.back():go('altro')},
async profilo(){const id=window._pv;const gs=await DB.games(),ms=await DB.members(),ctx=await badgeCtx();
 if(id){const m=ms.find(x=>x.id===id),myId=DB.remote?(await DB.remote.user())?.id:null,pub=!!m&&!adminMode()&&!(myId&&m.userId===myId);V.innerHTML=`<button class="s" id="bk">← Indietro</button>`+(m?profileHtml(m,ctx,ms,gs,pub)+(pub?'':await residenzaHtml(m.id))+(adminMode()?(await adminStatsHtml(m,ctx,ms,gs)).replace(isMod()?/<!--P-->[\s\S]*?<!--\/P-->/:/$^/,''):''):'<p class="muted">Socio non trovato.</p>');$('#bk').onclick=()=>history.length>1?history.back():go('giocatori');return}
 const R=!!DB.remote&&DB.status==='online';
 if(!R){V.innerHTML=`<h2>Profilo</h2><div class="card"><p class="muted">Per registrarti e avere la tua pagina personale serve la connessione al database. Riprova quando sei online.</p></div>`;return}
 const u=await DB.remote.user();
 if(!u)return authForm();
 const me=ms.find(m=>m.userId===u.id);
 const out='';
 if(u&&!admin&&DB.remote){admin=await DB.remote.isAdmin();drawModeBtn()}
 const bindOut=()=>{};
 if(DB.v6Missing){V.innerHTML=`<h2>Profilo</h2><p class="warn">Il database non è ancora aggiornato: un admin deve eseguire supabase/migrate-v6.sql su Supabase.</p>${out}`;return bindOut()}
 if(!me){if(admin){const free=ms.filter(m=>!m.userId);V.innerHTML=`<h2>Profilo</h2><div class="card"><p class="muted">Il tuo account admin non è ancora collegato a una scheda socio.</p><label>Collega il mio account a questo socio</label><select id="sm"><option value="">Scegli…</option>${free.map(m=>`<option value="${m.id}">${esc(memberName(m))}</option>`).join('')}</select><button class="p" id="smg">Collega</button></div>${out}`;bindOut();
   $('#smg').onclick=async()=>{const id=$('#sm').value;if(!id)return toast('Scegli la tua scheda');try{await DB.remote.setLink(id,u.id);toast(PGICO.m('Account collegato 🎉'));go('profilo')}catch(e){toastErr(e,'PROF')}};return}
  V.innerHTML=`<h2>Profilo</h2><div class="card"><p class="muted">Questo account non è collegato a nessuna scheda socio. Chiedi a un admin un codice e registrati con quello.</p></div>${out}`;return bindOut()}
 const AV=['🎲','🐉','🧙','🦊','🐺','🦁','🐙','🤖','👑','🧩','⚔️','🛡️','🚀','🌟','🍀','🎩'],CO=[BRAND.v.colori.primario,BRAND.v.colori.secondario,'#1e7a43','#b3261e','#c46a00','#6a1b9a','#00796b','#455a64'];let av=me.avatar||'',co=me.color||'',fotoFile=null,fotoOff=false;
 V.innerHTML=`<h2>Il mio profilo</h2>`+profileHtml(me,ctx,ms,gs)+`<details class="card" id="ed"><summary><b>Modifica profilo</b></summary>
 <label>Soprannome</label><input id="es" maxlength="40" value="${esc(me.soprannome||'')}"><label>Foto profilo</label><div class="pfoto" id="efotoBox"><input type="file" id="efoto" accept="image/jpeg,image/png,image/webp" hidden><button type="button" class="s" id="efotogo">Scegli foto</button><button type="button" class="s" id="efotodel"${me.photoUrl?'':' hidden'}>Rimuovi foto</button><p class="muted sm">JPEG, PNG o WebP, massimo 5 MB. Verrà ritagliata in un quadrato.</p></div>
 <label>Avatar</label><div class="avs" id="eav"><button data-a="" class="${av?'':'on'}">Aa</button>${AV.map(a=>`<button data-a="${a}" class="${a===av?'on':''}">${a}</button>`).join('')}</div>
 <label>Colore</label><div class="avs" id="eco">${CO.map(c=>`<button data-c="${c}" class="${c===co?'on':''}" style="background:${c}"></button>`).join('')}</div>
 <label>Gioco preferito</label><select id="ef"><option value="">—</option>${gs.map(g=>`<option value="${g.id}"${g.id===me.favGameId?' selected':''}>${esc(g.name)}</option>`).join('')}</select>
 <p class="muted">Nome, cognome e tessera li modifica solo un admin.</p><button class="p" id="esv">Salva</button></details>${out}`;bindOut();
 {const hero=V.querySelector('.card.prof'),ed=$('#ed');if(hero&&ed){hero.after(ed);ed.querySelector('summary').hidden=true;
  const row=hero.querySelector('.row'),avEl=row&&row.firstElementChild,nm=hero.querySelector('.pname');
  const paintEdit=on=>{pb.replaceChildren();if(on)pb.append(document.createTextNode(PGICO.m('✕ Chiudi')));else{if(typeof PGICO!=='undefined')pb.append(PGICO.el('i-matita','ico-matita'));pb.append(document.createTextNode('Modifica'))}};
  const tog=()=>{ed.open=!ed.open;pb.setAttribute('aria-expanded',ed.open);ab.setAttribute('aria-expanded',ed.open);paintEdit(ed.open);if(ed.open){ed.scrollIntoView({block:'nearest',behavior:'smooth'});setTimeout(()=>$('#es').focus({preventScroll:true}),150)}};
  const ab=document.createElement('button');ab.type='button';ab.className='avedit';ab.setAttribute('aria-label','Modifica profilo (avatar)');ab.setAttribute('aria-controls','ed');ab.title='Modifica profilo';
  if(avEl){avEl.replaceWith(ab);ab.append(avEl);const pen=document.createElement('span');pen.className='avpen';pen.setAttribute('aria-hidden','true');if(typeof PGICO!=='undefined')pen.append(PGICO.el('i-matita','ico-matita'));ab.append(pen)}
  const pb=document.createElement('button');pb.type='button';pb.className='s pedit';pb.id='pedit';pb.setAttribute('aria-controls','ed');if(typeof PGICO!=='undefined')pb.append(PGICO.el('i-matita','ico-matita'));pb.append(document.createTextNode('Modifica'));
  (nm?nm.parentNode:row||hero).after(pb);ab.onclick=tog;pb.onclick=tog;ed.open=false;pb.setAttribute('aria-expanded','false');ab.setAttribute('aria-expanded','false')}}
 $('#eav').onclick=e=>{const b=e.target.closest('button');if(!b)return;av=b.dataset.a;$('#eav').querySelectorAll('button').forEach(x=>x.classList.toggle('on',x===b))};
 $('#eco').onclick=e=>{const b=e.target.closest('button');if(!b)return;co=b.dataset.c;$('#eco').querySelectorAll('button').forEach(x=>x.classList.toggle('on',x===b))};
 $('#efotogo').onclick=()=>$('#efoto').click();
 $('#efoto').onchange=async e=>{const f=e.target.files&&e.target.files[0];e.target.value='';if(!f)return;try{fotoFile=await processAvatar(f);fotoOff=false;$('#efotodel').hidden=false;const ab=document.querySelector('.avedit');if(ab){const wrap=ab.querySelector('.av')||ab;let img=wrap.querySelector('img.avimg');if(!img){wrap.classList.add('avph');wrap.setAttribute('data-ini',((me.nome||'?')[0]+((me.cognome||'')[0]||'')).toUpperCase());wrap.textContent='';img=document.createElement('img');img.className='avimg';img.alt='';wrap.append(img)}img.src=URL.createObjectURL(fotoFile)}}catch(err){fotoFile=null;toastVal(err.message,'E-PROF-FOTO')}};
 $('#efotodel').onclick=()=>{fotoFile=null;fotoOff=true;$('#efotodel').hidden=true;const ab=document.querySelector('.avedit');if(ab){const wrap=ab.querySelector('.av');if(wrap){wrap.classList.remove('avph');wrap.querySelectorAll('img').forEach(i=>i.remove());wrap.textContent=av||((me.nome||'?')[0]+((me.cognome||'')[0]||'')).toUpperCase()}}};
 $('#esv').onclick=async()=>{let nuova='';try{let url=fotoOff?'':(me.photoUrl||'');if(fotoFile){if(!DB.remote.uploadPhoto)throw new Error('Caricamento foto non disponibile');url=nuova=await DB.remote.uploadPhoto(fotoFile)}await DB.remote.updateProfile({soprannome:$('#es').value,avatar:av,color:co,favGameId:$('#ef').value,photoUrl:url||null});nuova='';/* v41.23 BP-13: via i file vecchi, resta solo quello in uso */if(DB.remote.removePhotoFile)await DB.remote.removePhotoFile(url||'');toast('Profilo aggiornato');go('profilo')}catch(e){if(nuova&&DB.remote.removePhotoFile)DB.remote.removePhotoFile(me.photoUrl||'');toastErr(e,'PROF')}}}
};
const avatarHtml=(m,sz=56)=>{if(!m)return'';const ini=((m.nome||'?')[0]+((m.cognome||'')[0]||'')).toUpperCase();const bg=m.color&&/^#[0-9a-f]{6}$/i.test(m.color)?m.color:'#2a4785';const fr=typeof RC!=='undefined'&&RC.frameClass?RC.frameClass(m):'';const slug=typeof RC!=='undefined'&&RC.avSlug?RC.avSlug(m):'';const avs=slug&&RC.avSrc(slug);
 if(avs)return`<span class="av avph avsvg${fr}" data-ini="${esc(ini)}" data-av="${esc(slug)}" style="width:${sz}px;height:${sz}px;background:${bg}"><img class="avimg" src="${avs}" alt="" width="${sz}" height="${sz}" decoding="async"></span>`;
 const src=typeof photoUrlOk==='function'?photoUrlOk(m.photoUrl):'',fp=!src&&typeof photoPath==='function'?photoPath(m.photoUrl):'';if(src){const u=src+(m.photoRev&&!src.includes('?')?('?v='+encodeURIComponent(m.photoRev)):'');return`<span class="av avph${fr}" data-ini="${esc(ini)}" data-av="${esc(m.avatar||'')}" style="width:${sz}px;height:${sz}px;background:${bg}"><img class="avimg" src="${esc(u)}" alt="" width="${sz}" height="${sz}" decoding="async" referrerpolicy="no-referrer"></span>`}return`<span class="av${fr}"${fp?` data-fp="${esc(fp)}"`:''} style="width:${sz}px;height:${sz}px;font-size:${Math.round(sz*(m.avatar?.55:.4))}px;background:${bg}">${esc(m.avatar||ini)}</span>`};
function profileHtml(m,ctx,ms,gs,pub){const h=_profileHtml(m,ctx,ms,gs,pub),i=h.indexOf('\n');return i<0?h+xpCard(m.id):h.slice(0,i)+xpCard(m.id)+h.slice(i)}
function _profileHtml(m,ctx,ms,gs,pub){const s=Profile.stats(m.id,ctx),bl=Badges.list('m:'+m.id,ctx),on=bl.filter(b=>b.on).length,fav=gs.find(g=>g.id===m.favGameId);
 if(pub){const ul=bl.filter(b=>b.on),box=(l,v)=>`<div class="card"><div class="muted">${l}</div><div class="big">${v}</div></div>`;
  return`<div class="card prof${typeof RC!=='undefined'&&RC.bgClass?RC.bgClass(m):''}"><div class="row" style="justify-content:flex-start">${avatarHtml(m,64)}<div style="flex:1"><div class="pname">${typeof RC!=='undefined'&&RC.nameHtml?RC.nameHtml(m,esc(`${m.nome} ${m.cognome||''}`.trim())):esc(`${m.nome} ${m.cognome||''}`.trim())}${lv(m.id)}</div>${typeof RC!=='undefined'&&RC.titleHtml?RC.titleHtml(m):''}${m.soprannome?`<div class="muted">(${esc(m.soprannome)})</div>`:''}</div></div></div>
  <div class="row">${box('Partite',s.n)}${box('Serate',s.evenings)}</div><div class="row">${box('Tavoli',s.tables)}${box('Tavoli organizzati',s.hosted)}</div><div class="row">${box('Spiegazioni',s.explained||0)}${box('Giochi spiegati',s.explainedDistinct||0)}</div>
  <div class="card"><b>${PGICO.i('🏅')} Badge sbloccati: ${ul.length}</b>${ul.length?`<div class="badges">${ul.map(b=>`<div class="badge"><div class="bi">${b.icon}</div><button type="button" class="bdn" data-bdg="${esc(b.icon)}|${esc(b.name)}|${esc(b.desc)}">${esc(b.name)}</button><small>${esc(b.desc)}</small></div>`).join('')}</div>`:'<p class="muted">Ancora nessun badge.</p>'}</div>`}
 const pn=x=>x.memberId?mLink(x.memberId,lbH(x,ms)):lbH(x,ms);
 return`<div class="card prof${typeof RC!=='undefined'&&RC.bgClass?RC.bgClass(m):''}"><div class="row" style="justify-content:flex-start">${avatarHtml(m,64)}<div style="flex:1"><div class="pname">${typeof RC!=='undefined'&&RC.nameHtml?RC.nameHtml(m,esc(`${m.nome} ${m.cognome||''}`.trim())):esc(`${m.nome} ${m.cognome||''}`.trim())}${lv(m.id)}</div>${typeof RC!=='undefined'&&RC.titleHtml?RC.titleHtml(m):''}${m.soprannome?`<div class="muted">(${esc(m.soprannome)})</div>`:''}<div class="muted">${fav?(PGICO.i('❤️')+' ')+(fav.id?gLink(fav.id,fav.name):esc(fav.name)):''}${m.userId?(' · '+PGICO.i('✅')+' account collegato'):''}</div></div></div></div>
 <div class="row"><div class="card"><div class="muted">Partite</div><div class="big">${s.n}</div></div><div class="card"><div class="muted">Vittorie</div><div class="big">${s.wins}</div></div><div class="card"><div class="muted">% vittorie</div><div class="big">${s.pct}%</div></div></div>
 <div class="row"><div class="card"><div class="muted">Serate</div><div class="big">${s.evenings}</div></div><div class="card"><div class="muted">Tavoli</div><div class="big">${s.tables}</div></div><div class="card"><div class="muted">Tavoli organizzati</div><div class="big">${s.hosted}</div></div></div>
 <div class="row"><div class="card"><div class="muted">Spiegazioni</div><div class="big">${s.explained||0}</div></div><div class="card"><div class="muted">Giochi spiegati</div><div class="big">${s.explainedDistinct||0}</div></div></div>
 <div class="card"><b>${PGICO.i('🏅')} Badge ${on}/${bl.length}</b><div class="badges">${bl.map(b=>`<div class="badge${b.on?'':' off'}"><div class="bi">${b.on?b.icon:(PGICO.i('🔒'))}</div><button type="button" class="bdn" data-bdg="${esc(b.icon)}|${esc(b.name)}|${esc(b.desc)}">${esc(b.name)}</button><small>${esc(b.desc)}</small>${!b.on&&b.goal>1?`<div class="pg"><i style="width:${Math.round(b.cur/b.goal*100)}%"></i></div><small>${b.cur}/${b.goal}</small>`:''}</div>`).join('')}</div></div>
 <div class="card"><b>${PGICO.i('🎲')} Giochi più giocati</b>${s.topGames.map(([g,n])=>`<div class="rec"><span>${gLink(g,gname(gs,g))}</span><b>${n}</b></div>`).join('')||'<p class="muted">Ancora nessuna partita.</p>'}</div>
 <div class="card"><b>${PGICO.i('👥')} Compagni di gioco più frequenti</b>${s.partners.map(p=>`<div class="rec"><span>${pn(p.x)}</span><b>${p.n}</b></div>`).join('')||'<p class="muted">—</p>'}</div>
 <div class="card"><b>${PGICO.i('🕑')} Storico partite</b>${s.plays.map(p=>{const me=p.players.find(x=>x.memberId===m.id)||{};return`<div class="rec pclick"${p.id?` data-pid="${esc(p.id)}" role="button" tabindex="0"`:''}><span>${playTitle(gs,p)}<br><span class="muted prd">${linkEvening(p.date,fmt(p.date))} · ${dayName(p.date)}${me.score!=null&&me.score!==''?' · '+esc(me.score)+' punti':''}${(typeof isTeamPlay==='function'&&isTeamPlay(p)&&me.teamId)?(' · '+esc(((p.teams||[]).find(t=>t.id===me.teamId)||{}).name||'Squadra')):''}</span></span><span class="win">${(typeof isGdrPlay==='function'&&isGdrPlay(p))?'':me.winner?(PGICO.i('🏆')+' Vittoria'):((p.coop||p.scoring==='winloss')?'Sconfitta':'')}</span></div>`}).join('')||'<p class="muted">Ancora nessuna partita.</p>'}</div>`}
function authForm(){let mode=window._am||'login';const T={login:'Entra',signup:'Crea account',reset:'Imposta nuova password'};
 const G=document.body.classList.contains('gate');V.innerHTML=`${G?'<div class="login-hero"><img src="icons/icon-2027-192.png" alt=""><h1>'+esc(BRAND.v.nome)+'</h1><p>'+(BRAND.v.motto?esc(BRAND.v.motto)+'<br>':'')+'Accesso riservato ai soci</p></div>':'<h2>Profilo</h2>'}<div class="card"><p class="muted">${mode==='signup'?'Per registrarti ti serve il <b>codice</b> che ti fornisce lo staff dell\'associazione.':mode==='reset'?'Chiedi a un admin un nuovo codice e usalo qui con la tua email per scegliere una nuova password.':'Accedi con la tua email e password. Nuovo socio? Tocca «Registrati con codice».'}</p>
 <div class="seg" id="am"><button data-m="login" class="${mode==='login'?'on':''}">Accedi</button><button data-m="signup" class="${mode==='signup'?'on':''}">Registrati con codice</button></div>
 ${mode!=='login'?`<label>Codice</label><input id="ac" class="code" placeholder="XXXX-XXXX-XXXX" maxlength="14" autocomplete="off" autocapitalize="characters" spellcheck="false">`:''}
 <label>Email ${mode==='signup'?'(sarà il tuo nome utente)':''}</label><input id="ae" type="email" autocomplete="username"${EMA}>
 <label>${mode==='login'?'Password':'Nuova password (almeno 8 caratteri)'}</label><input id="ap" type="password" autocomplete="${mode==='login'?'current-password':'new-password'}">
 ${mode!=='login'?`<label>Ripeti password</label><input id="ap2" type="password" autocomplete="new-password">`:''}
 <label class="gck" for="apshow"><input type="checkbox" id="apshow"> Mostra password</label>
 ${mode==='signup'?`<div class="priv-reg" id="priv-reg"><label class="gck" for="priv-ok"><input type="checkbox" id="priv-ok"> Ho letto e accetto l'informativa privacy</label> <button type="button" class="s" id="priv-leggi">Leggi l'informativa</button></div>`:''}
 <button class="p" id="ago">${T[mode]}</button>
 ${mode==='login'?'<button class="s" id="afp" style="width:100%;margin-top:6px">Password dimenticata? (con codice)</button>':mode==='reset'?'<button class="s" id="abk" style="width:100%;margin-top:6px">← Torna all\'accesso</button>':''}</div>`;
 const sw=m=>{window._am=m;authForm()};$('#am').onclick=e=>e.target.dataset.m&&sw(e.target.dataset.m);if($('#afp'))$('#afp').onclick=()=>sw('reset');if($('#abk'))$('#abk').onclick=()=>sw('login');
 bindPwShow($('#apshow'),['ap','ap2']);
 if($('#ac'))$('#ac').oninput=e=>{const v=e.target.value.toUpperCase().replace(/[^A-Z0-9]/g,'').slice(0,12);e.target.value=v.match(/.{1,4}/g)?.join('-')||''};
 if($('#priv-leggi'))$('#priv-leggi').onclick=async()=>{if(typeof PRIV!=='undefined'){await PRIV.loadTesto();PRIV.apriTesto()}};
 if(mode==='signup'&&typeof PRIV!=='undefined')PRIV.loadTesto();
 $('#ago').onclick=async()=>{const em=normEmail($('#ae').value),pw=$('#ap').value;$('#ae').value=em;if(!okEmail(em))return toastVal('Email non valida: scrivila nel formato nome@dominio.it, senza spazi','E-LOGIN-V1');
  let code='';if(mode!=='login'){code=$('#ac').value.replace(/-/g,'');if(code.length!==12)return toastVal('Il codice ha 12 caratteri (XXXX-XXXX-XXXX): ricopialo dal messaggio dello staff','E-REG-V1');if(pw.length<8)return toastVal('La password deve avere almeno 8 caratteri','E-REG-V2');if(pw!==$('#ap2').value)return toastVal('Le due password non coincidono: riscrivile uguali','E-REG-V3')}
  if(mode==='signup'&&typeof PRIV!=='undefined'){const ck=PRIV.checkReg();if(!ck.ok)return toastVal(ck.msg,'E-REG-PRIV')}
  $('#ago').disabled=true;
  try{if(mode==='signup'){await DB.remote.signUp(code,em,pw);if(typeof PRIV!=='undefined')await PRIV.accettaDopoSignup()}else if(mode==='reset'){await DB.remote.resetWithCode(code,em,pw);await DB.remote.signIn(em,pw)}else await DB.remote.signIn(em,pw);
   window._am='login';toast(mode==='signup'?'Benvenuto in '+BRAND.v.nome+PGICO.m('! 🎉'):mode==='reset'?'Password aggiornata':'Bentornato!');sessionStorage.setItem('pg-welcome',mode);setTimeout(()=>{location.replace(location.pathname+(mode==='signup'?'#profilo':''));location.reload()},700)}
  catch(e){$('#ago').disabled=false;const m=errTesto(e),A=mode==='signup'?'REG':mode==='reset'?'PWD':'LOGIN';if(/already registered/i.test(m))return toastErr({message:'Questa email è già registrata: usa «Accedi», oppure «Password dimenticata?» se non ricordi la password'},A);if(/Database error|Codice non valido/i.test(m))return toastErr({message:'Codice non valido o già usato: controlla le 12 lettere e cifre, oppure chiedi allo staff un codice nuovo'},A);toastErr(e,A)}}}
const bars=(rows,unit='')=>{const mx=Math.max(1,...rows.map(r=>r[1]));return`<div class="bars">${rows.map(([l,v,v2])=>`<div class="bar"><span>${esc(l)}</span><i style="width:${Math.round(v/mx*100)}%"></i><b>${v}${v2!=null?` <small class="muted">· ${v2}${unit}</small>`:''}</b></div>`).join('')||'<p class="muted">—</p>'}</div>`};
const MESI=['gen','feb','mar','apr','mag','giu','lug','ago','set','ott','nov','dic'];const mlab=k=>{const [y,m]=k.split('-');return MESI[+m-1]+' '+y.slice(2)};
// date di sblocco dei badge: si rigiocano le partite in ordine cronologico
function badgeDates(memberId,ctx){const key='m:'+memberId,out={};const ds=[...new Set([...ctx.plays.filter(p=>p.players.some(x=>x.memberId===memberId)).map(p=>p.date),...(ctx.tables||[]).filter(t=>t.hostId===memberId).map(t=>t.date)])].sort();
 ds.forEach(d=>{const c={plays:ctx.plays.filter(p=>p.date<=d),games:ctx.games,tables:(ctx.tables||[]).filter(t=>t.date<=d)};Badges.list(key,c).forEach(b=>{if(b.on&&!out[b.id])out[b.id]=d})});return out}
async function residenzaHtml(id){try{if(!id||!DB.remote||!DB.remote.client)return '';const {data,error}=await DB.remote.client.rpc('staff_member_residenza',{p_member:id});if(error||!data)return '';const parts=[data.indirizzo,[data.cap,data.comune,data.provincia&&'('+data.provincia+')'].filter(Boolean).join(' ')].filter(Boolean);return parts.length?`<div class="card"><b>${PGICO.i('📍')} Residenza</b><p>${esc(parts.join(', '))}</p></div>`:''}catch(_){return ''}}
async function adminStatsHtml(m,ctx,ms,gs){const s=Profile.stats(m.id,ctx),me=p=>p.players.find(x=>x.memberId===m.id)||{};
 const pg={};s.plays.forEach(p=>{const o=pg[p.gameId]=pg[p.gameId]||{n:0,w:0,sc:[]};o.n++;if(me(p).winner)o.w++;const v=me(p).score;if(v!=null&&v!==''&&!isNaN(+v))o.sc.push(+v)});
 const mo={};s.plays.forEach(p=>{const k=p.date.slice(0,7);mo[k]=mo[k]||[0,0];mo[k][0]++;if(me(p).winner)mo[k][1]++});
 const tb=(ctx.tables||[]).filter(t=>t.hostId===m.id||(t.players||[]).some(x=>x.memberId===m.id)),bd=badgeDates(m.id,ctx),bl=Badges.list('m:'+m.id,ctx);
 let cs=null;if(DB.remote&&DB.status==='online'){try{cs=(await DB.remote.codes()).find(c=>c.member_id===m.id)||false}catch(e){}}
 const last=s.plays[0];
 return`<h2 style="margin-top:16px">${PGICO.i('🔧')} Statistiche complete (solo admin)</h2>
 <!--P--><div class="card adm-only"><b>${PGICO.i('🔒')} Dati riservati</b><div class="rec"><span>N. tessera</span><b>${esc(m.tessera||'—')}</b></div><div class="rec"><span>Stato socio</span><b>${m.sospeso?'sospeso':m.active?'attivo':'disattivato'}</b></div>
 <div class="rec"><span>Account app</span><b>${m.userId?(PGICO.i('✅')+' registrato'):(PGICO.i('⏳')+' non registrato')}</b></div><div class="rec"><span>Codice</span><b>${cs===null?'—':cs===false?'non generato':cs.used_at?'usato ('+esc(cs.used_for||'')+', '+fmt(cs.used_at.slice(0,10))+')':'da usare (generato il '+fmt(cs.created_at.slice(0,10))+')'}</b></div>
 <div class="rec"><span>Ultima partita</span><b>${last?playTitle(gs,last)+' · '+linkEvening(last.date,fmt(last.date)):'—'}</b></div></div>
 <!--/P--><div class="card"><b>${PGICO.i('🎲')} Per gioco</b><div class="tbl"><div class="th"><span>Gioco</span><span>Part.</span><span>Vitt.</span><span>Media</span><span>Max</span><span>Min</span></div>${Object.entries(pg).sort((a,b)=>b[1].n-a[1].n).map(([g,o])=>{const a=o.sc.length?o.sc.reduce((x,y)=>x+y,0)/o.sc.length:null;return`<div><span>${gLink(g,gname(gs,g))}</span><span>${o.n}</span><span>${o.w}</span><span>${a==null?'—':Math.round(a*10)/10}</span><span>${o.sc.length?Math.max(...o.sc):'—'}</span><span>${o.sc.length?Math.min(...o.sc):'—'}</span></div>`}).join('')||'<p class="muted">—</p>'}</div></div>
 <div class="card"><b>${PGICO.i('📈')} Andamento mensile</b> <span class="muted">(partite · vittorie)</span>${bars(Object.keys(mo).sort().map(k=>[mlab(k),mo[k][0],mo[k][1]]),' vitt.')}</div>
 <div class="card"><b>${PGICO.i('🪑')} Serate e tavoli</b><div class="rec"><span>Serate frequentate</span><b>${s.evenings}</b></div>${(()=>{if(!adminMode())return`<div class="rec"><span>Tavoli organizzati</span><b>${s.hosted}</b></div><div class="rec"><span>Tavoli a cui si è unito</span><b>${tb.filter(t=>t.hostId!==m.id).length}</b></div>`;
 const tl=a=>a.length?a.map(t=>{const lab=(typeof TT!=='undefined'&&TT.label)?TT.label(t,gs):{id:t.gameId,name:gname(gs,t.gameId)||t.title||'Tavolo'};return`<div class="rec"><span>${lab.id?gLink(lab.id,lab.name):esc(lab.name)}</span><span class="muted">${fmt(t.date)}</span></div>`}).join(''):'<p class="muted">—</p>',ho=tb.filter(t=>t.hostId===m.id),jo=tb.filter(t=>t.hostId!==m.id);
 return`<details class="adl"><summary><span>Partite fatte</span><b>${s.plays.length}</b></summary>${s.plays.map(p=>`<div class="rec"><span>${playTitle(gs,p)}</span><span class="muted">${linkEvening(p.date,fmt(p.date))}</span></div>`).join('')||'<p class="muted">—</p>'}</details><details class="adl"><summary><span>Tavoli organizzati</span><b>${ho.length}</b></summary>${tl(ho)}</details><details class="adl"><summary><span>Tavoli a cui si è unito</span><b>${jo.length}</b></summary>${tl(jo)}</details>`})()}</div>
 <div class="card"><b>${PGICO.i('🏅')} Badge e date di sblocco</b>${bl.map(b=>`<div class="rec"><span>${b.on?b.icon:(PGICO.i('🔒'))} <button type="button" class="bdn" data-bdg="${esc(b.icon)}|${esc(b.name)}|${esc(b.desc)}">${esc(b.name)}</button></span><span class="muted">${b.on?(bd[b.id]?fmt(bd[b.id]):(PGICO.i('✓'))):(b.goal?b.cur+'/'+b.goal:'—')}</span></div>`).join('')}</div>`}
function openProfile(id){document.querySelectorAll('.gpg').forEach(o=>o.remove());for(let i=_bk.length-1;i>=0;i--)if(_bk[i]._gpg)_bk.splice(i,1);window._pv=id;go('profilo')}
// v39: avvisi morbidi (non bloccanti) su numero giocatori e data
function playWarn(g,n,d,today){const w=[];if(g){const mn=+g.min||0,mx=+g.max||0;if(mn&&n<mn)w.push(`${PGICO.m('⚠️')} ${g.name} si gioca da ${mn}${mx&&mx!==mn?' a '+mx:''} giocatori: ne hai indicati ${n}.`);else if(mx&&n>mx)w.push(`${PGICO.m('⚠️')} ${g.name} si gioca fino a ${mx} giocatori: ne hai indicati ${n}.`)}
 const t=today||romeEveningDate();if(/^\d{4}-\d{2}-\d{2}$/.test(d||'')){const dd=(Date.parse(t)-Date.parse(d))/864e5;if(dd<0)w.push(PGICO.m('⚠️ La data è nel futuro.'));else if(dd>92)w.push(PGICO.m('⚠️ La data è di più di 3 mesi fa.'))}return w}
// v39: popup descrizione badge (stesso testo della scheda profilo)
function bdgPop(v){const[i,n,d]=String(v).split('|');let dl=document.getElementById('bdgdlg');if(!dl){dl=document.createElement('dialog');dl.id='bdgdlg';dl.className='bdgdlg';document.body.append(dl)}
 dl.innerHTML=`<div class="bi" aria-hidden="true">${esc(i||'')}</div><b>${esc(n||'')}</b><p>${esc(d||'')}</p><p class="muted hint">ⓘ I badge si sbloccano giocando: li vedi tutti nel tuo profilo.</p><button type="button" class="s" data-close>Chiudi</button>`;dl.querySelector('[data-close]').onclick=()=>dl.close();dl.onclick=e=>{if(e.target===dl)dl.close()};dl.showModal?dl.showModal():dl.setAttribute('open','')}
document.addEventListener('click',e=>{const b=e.target.closest('[data-bdg]');if(b){e.preventDefault();e.stopPropagation();bdgPop(b.dataset.bdg)}},true);
// v39: link unici a scheda gioco / profilo socio (privacy: openProfile mostra solo i dati consentiti)
const gLink=(id,name)=>id?`<a class="gl" href="#gioco/${encodeURIComponent(id)}" data-gid="${esc(id)}">${esc(name)}</a>`:esc(name);
const mLink=(id,html)=>id?`<a class="pv" href="#profilo/${encodeURIComponent(id)}" data-pv="${esc(id)}">${html}</a>`:html;
const linkGame=gLink;
const linkMember=(id,name,asHtml)=>mLink(id,asHtml?name:esc(name??''));
const linkEvening=(date,label)=>{const d=String(date||'').slice(0,10);if(typeof isoOk==='function'? !isoOk(d):!/^\d{4}-\d{2}-\d{2}$/.test(d))return esc(label!=null?label:date||'');const txt=label!=null?esc(label):esc(typeof fmt==='function'?fmt(d):d);return `<a class="el" href="#serata/${d}" data-eve="${esc(d)}">${txt}</a>`};
const linkEvent=(id,name)=>id?`<a class="evl" href="#eventi/${encodeURIComponent(id)}" data-evid="${esc(id)}">${esc(name)}</a>`:esc(name);
function applyRoute(h){const r=routeParse(h);window._pv=r.v==='profilo'?r.id:null;window._gid=r.v==='gioco'?r.id:null;if(r.v==='serata'&&isoOk(r.id)){window._eve=r.id;window._ser={date:r.id}}else if(r.v!=='serata'){window._eve=null}window._evid=r.v==='eventi'?r.id:null;window._pid=r.v==='partita'?r.id:null;return r}
function openGame(id){if(!id)return;window._gid=id;go('gioco')}
// v41.23 BP-16: le azioni dell'Agenda fatte da «Stasera» restano su «Stasera»
function goSer(){go(window._cur==='stasera'?'stasera':'serata')}
function openEvening(d){if(!isoOk(d))return;window._eve=d;window._ser={date:d};go('serata')}
function openEvent(id){if(!id)return;window._evid=id;go('eventi')}
document.addEventListener('click',e=>{const a=e.target.closest('[data-pv]');if(a){e.preventDefault();openProfile(a.dataset.pv);return}
 const g=e.target.closest('[data-gid]');if(g){e.preventDefault();openGame(g.dataset.gid);return}
 const ev=e.target.closest('[data-eve]');if(ev){e.preventDefault();openEvening(ev.dataset.eve);return}
 const ei=e.target.closest('[data-evid]');if(ei){e.preventDefault();openEvent(ei.dataset.evid);return}
 const pl=e.target.closest('[data-pid]');if(pl){if(e.target.closest('a,button,input,select,textarea,[data-pe],[data-pd]'))return;e.preventDefault();openPlay(pl.dataset.pid);return}});
document.addEventListener('keydown',e=>{if(e.key!=='Enter'&&e.key!==' ')return;const r=e.target.closest('[role="button"][data-pv],[role="button"][data-gid],[role="button"][data-eve],[role="button"][data-evid],[role="button"][data-ev],[role="button"][data-pid]');if(r&&r===e.target){e.preventDefault();r.click()}});
function gate(){document.body.classList.add('gate');$('#modebtn').hidden=true;const m=DB.mode;
 if(m==='auth')return authForm();
 V.innerHTML=`<div class="card" style="margin-top:30px;text-align:center"><h2>${PGICO.i('🎲')} ${esc(BRAND.v.nome)}</h2><p class="muted">${m==='missing'?'Il database non è configurato correttamente.':'Serve una connessione a internet per accedere la prima volta.'}</p><button class="p" data-act="reload">Riprova</button></div>`}
const STAFF_VIEWS=['libri','stats','config','importbgg','tavolitipi','ricompense'];
// v39.1: rotte con sottoscheda (#profilo/<id>) così «indietro» torna alla scheda precedente
window._rtk=0;const routeKey=v=>v==='profilo'&&window._pv?'profilo/'+encodeURIComponent(window._pv):v==='gioco'&&window._gid?'gioco/'+encodeURIComponent(window._gid):v==='serata'&&window._eve?'serata/'+window._eve:v==='eventi'&&window._evid?'eventi/'+encodeURIComponent(window._evid):v==='partita'&&window._pid?'partita/'+encodeURIComponent(window._pid):v;
const routeParse=h=>{const [v,id]=String(h||'').replace(/^#/,'').split('/');let d=null;try{d=id?decodeURIComponent(id).slice(0,64):null}catch(e){}return{v,id:d}};
function go(v){if(typeof ACC!=='undefined'&&ACC.bloccaApp())return ACC.showBlocco();drawOutBtn();if(!BRAND.loaded&&!BRAND._p)BRAND._p=BRAND.load().finally(()=>BRAND._p=null);if(!MOD.loaded&&!MOD._p)MOD._p=MOD.load().finally(()=>MOD._p=null);if(!TXT.loaded&&!TXT._p)TXT._p=TXT.load().finally(()=>TXT._p=null);if(v==='libri'&&!MOD.on('libri'))v='altro';if(document.body.classList.contains('gate'))return gate();if(!views[v])v='ludoteca';if(STAFF_VIEWS.includes(v)&&!adminMode()){toast(PGICO.m('🔒 Pagina riservata allo staff'));v='ludoteca'}if(v==='importbgg'&&typeof isMod==='function'&&isMod()){toast(PGICO.m('🔒 Solo gli admin possono importare i giochi'));v='altro'}document.querySelectorAll('.gpg').forEach(o=>o.remove());for(let i=_bk.length-1;i>=0;i--)if(_bk[i]._gpg)_bk.splice(i,1);document.querySelectorAll('nav button').forEach(b=>{const nav=v==='gioco'?'ludoteca':(v==='eventi'||v==='stasera')?'serata':v==='partita'?'record':(v==='profilo'&&window._pv)?'giocatori':v;const on=b.dataset.v===nav;b.classList.toggle('on',on);if(on)b.setAttribute('aria-current','page');else b.removeAttribute('aria-current')});{const ab=document.getElementById('avbtn');if(ab)ab.classList.toggle('on',v==='altro'||v==='miepartite'||(v==='profilo'&&!window._pv)||STAFF_VIEWS.includes(v))}window._cur=v;if(v==='serata'&&window._ser&&isoOk(window._ser.date))window._eve=window._ser.date;const hk=routeKey(v);window._curKey=hk;if(location.hash.slice(1)!==hk)location.hash=hk;const tk=++window._rtk;window._rtAt=Date.now();
 let to;const lim=new Promise((_,rj)=>{to=setTimeout(()=>rj(new Error('timeout')),12000)});
 Promise.race([XP.ensure().then(()=>views[v]()),lim]).then(()=>{clearTimeout(to);if(tk===window._rtk){window._rtDone=tk;window._rtAt=0;if(typeof ACC!=='undefined')ACC.mountBanner()}else if(window._rtDone===window._rtk&&window._cur){/* v41.24 (B): una scheda lenta finita DOPO quella scelta può averla sovrascritta: si ridisegna quella scelta */go(window._cur)}}).catch(e=>{clearTimeout(to);if(tk!==window._rtk)return;window._rtAt=0;if(e&&e.message==='timeout'){XP.p=null;if(!window._rtRetry){window._rtRetry=1;return go(v)}}window._rtRetry=0;console.error(e);V.innerHTML=`<div class="card"><h3>${PGICO.i('⚠️')} Errore nel caricamento</h3><p class="muted">${esc(e&&e.message||e)}</p><button class="p" data-act="reload">Ricarica</button></div>`});scrollTo(0,0)}
$('#tabs').onclick=async e=>{const b=e.target.closest('button');if(b){window._pv=window._gid=window._eve=window._evid=null;if(b.dataset.v==='serata')window._ser=null;let v=b.dataset.v;
 // v41.26.6 — Agenda dalla barra in basso: se c'è un evento nuovo si apre la scheda «Eventi»
 if(v==='serata'&&typeof STASERA!=='undefined'&&STASERA.apriEventi){try{if(await Promise.race([STASERA.apriEventi(),new Promise(r=>setTimeout(()=>r(false),1500))]))v='eventi'}catch(x){}}
 go(v)}};
addEventListener('hashchange',()=>{if(document.body.classList.contains('gate'))return;const{v}=applyRoute(location.hash);if(window._curKey!==location.hash.slice(1))go(views[v]?v:'ludoteca')});
// v39.1: ritorno all'app (bfcache Android, cronologia, altre app): se la vista è vuota o bloccata la ridisegno
const viewEmpty=()=>!V||!V.children.length||!V.textContent.trim();
function revive(force){if(document.body.classList.contains('gate')||!window._cur)return;const stuck=window._rtAt&&Date.now()-window._rtAt>6000;if(force||viewEmpty()||stuck){if(stuck)XP.p=null;window._rtRetry=0;go(window._cur)}}
addEventListener('pageshow',e=>{if(e.persisted)revive(false)});
let _hidAt=0;document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='hidden')_hidAt=Date.now();else{revive(false);if(_hidAt&&Date.now()-_hidAt>30e3&&DB.remote&&DB.remote.client&&DB.status==='online'){_hidAt=0;DB.remote.refresh().then(()=>{document.dispatchEvent(new Event('pergioco-refreshed'));if(typeof STASERA!=='undefined')STASERA.dot(true)}).catch(()=>{})}}});
addEventListener('focus',()=>revive(false));
const cfg=!!((window.PERGIOCO_CONFIG||{}).supabaseUrl&&(window.PERGIOCO_CONFIG||{}).supabaseAnonKey);
DB.onStatus=()=>{const el=$('#status');if(!el)return;const q=DB.remote?DB.remote.queue().length:0;let t='';
 if(DB.status==='missing')t=PGICO.m('⚠️ Database non ancora configurato: i dati restano su questo telefono.');
 else if(DB.status==='offline')t=PGICO.m('📴 Offline')+(q?`: ${q} modifiche in attesa di sincronizzazione`:': dati salvati sul telefono');
 else if(DB.status==='local'&&cfg)t=PGICO.m('⚠️ Database non raggiungibile: i dati restano su questo telefono.');
 else if(q)t=`${PGICO.m('🔄')} ${q} modifiche in sincronizzazione…`;el.textContent=t;el.hidden=!t};
$('#modebtn').onclick=()=>setMode(uiMode()==='user'?'admin':'user');
(async()=>{if(document.readyState==='loading')await new Promise(r=>addEventListener('DOMContentLoaded',r,{once:true}));try{await DB.init();if(DB.mode==='blocked'){if(typeof ACC!=='undefined')return ACC.showBlocco();return}if(DB.remote&&DB.status==='online'){admin=await DB.remote.isAdmin();drawModeBtn()}}catch(e){console.warn(e)}if(DB.mode!=='online'&&DB.mode!=='offline')return gate();if(typeof ACC!=='undefined'){const st=await ACC.dopoAvvio();if(st==='blocked')return}if(typeof PRIV!=='undefined'){const st=await PRIV.dopoAvvio();if(st==='blocked')return}{const r=applyRoute(START);if(START.includes('access_token')||START.includes('type='))go('profilo');else if((!r.v||r.v==='ludoteca')&&typeof STASERA!=='undefined')STASERA.start();else go(views[r.v]?r.v:'ludoteca');if(typeof STASERA!=='undefined')STASERA.dot()}})();
if('serviceWorker'in navigator){let rl=false;const had=!!navigator.serviceWorker.controller;navigator.serviceWorker.addEventListener('controllerchange',()=>{if(had&&!rl){rl=true;toast('Nuova versione disponibile: aggiorno…');setTimeout(()=>location.reload(),800)}});navigator.serviceWorker.register('sw.js',{updateViaCache:'none'}).then(r=>{if(!r)return;r.update();setInterval(()=>r.update(),30*60e3);document.addEventListener('visibilitychange',()=>document.visibilityState==='visible'&&r.update())})}

async function gamePage(g,ps){const ms=await DB.members(),mine=ps.filter(p=>p.gameId===g.id),t=Stats.topScores(g.id,ps),r=Stats.records([g],ps)[0],last=Stats.chrono(mine).reverse().slice(0,5),wins=(typeof Stats.mostWins==='function'&&g&&g.kind!=='gdr')?Stats.mostWins(g.id,ps,ms,2):[];
 const col=s=>{let h=0;for(const ch of s)h=(h*31+ch.charCodeAt(0))%360;return`hsl(${h} 55% 45%)`};
 const coop=mine.filter(p=>p.coop),cw=coop.filter(p=>p.groupWin??p.players.some(x=>x.winner)).length;
 const o=document.createElement('div');o.className='gpg';
 o.innerHTML=`<div class="gph"><button class="s gpb">‹ Indietro</button></div><div class="gpc">
 <div class="gpt">${safeUrl(g.thumb,true)?`<img src="${esc(safeUrl(g.thumb,true))}" alt="" loading="lazy" decoding="async" width="96" height="96" referrerpolicy="no-referrer">`:`<span class="rgi" style="background:${col(g.name)}">${esc(g.name[0]||'?')}</span>`}<div><h2 style="margin:0">${esc(g.name)}</h2><div class="chips"><span class="chip">${PGICO.i('👥')} ${g.min}–${g.max}</span><span class="chip">${CLK} ${g.minT}–${g.maxT} min</span><span class="chip">${PGICO.i('🎂')} ${g.age}+</span>${g.coop?'<span class="chip coop">Cooperativo</span>':''}</div></div></div>
 <div class="row"><div class="card"><div class="muted">Partite giocate</div><div class="big">${mine.length}</div></div>${(()=>{const d=mine.map(p=>durOk(p.duration)).filter(Boolean);return d.length?`<div class="card"><div class="muted">Durata media</div><div class="big">${Math.round(d.reduce((a,b)=>a+b,0)/d.length)} min</div><div class="muted">su ${d.length} partit${d.length>1?'e':'a'}</div></div>`:''})()}${coop.length?`<div class="card"><div class="muted">Vittorie del gruppo</div><div class="big">${Math.round(cw/coop.length*100)}%</div><div class="muted">${cw}/${coop.length} coop</div></div>`:''}</div>
 <div class="card"><b>${PGICO.i('🏆')} Record</b>${r?`<div class="rec"><span>${r.best.p&&r.best.p.memberId?mLink(r.best.p.memberId,lbH(r.best.p,ms)):lbH(r.best.p,ms)}<br><span class="muted">${linkEvening(r.best.date,fmt(r.best.date))}</span></span><b class="big">${r.best.score}</b></div>`:(wins.length?'':'<p class="muted">Ancora nessun punteggio.</p>')}${wins.length?`<div class="rec"><span>${PGICO.i('🏆')} Più vittorie<br><span class="muted">${wins.map(w=>w.memberId?mLink(w.memberId,lbH({memberId:w.memberId,name:w.name},ms)):esc(w.name)).join(', ')}</span></span><b>${wins[0].wins}</b></div>`:''}</div>
 ${t.length?`<div class="card"><b>${PGICO.i('📊')} Top 5 punteggi</b>${t.map((x,k)=>`<div class="rec"><span>${[PGICO.m('🥇'),PGICO.m('🥈'),PGICO.m('🥉'),'4.','5.'][k]} ${x.p&&x.p.memberId?mLink(x.p.memberId,lbH(x.p,ms)):lbH(x.p,ms)} <span class="muted">· ${linkEvening(x.date,fmt(x.date))}</span></span><b>${x.score}</b></div>`).join('')}</div>`:''}
 <div class="card"><b>${PGICO.i('🕑')} Ultime partite</b>${last.map(p=>playRow(p,[g],ms)).join('')||'<p class="muted">Mai giocato finora.</p>'}</div></div>`;
 rateSection(g,o);o.querySelector('.gpb').onclick=()=>{if(String(location.hash.slice(1)).startsWith('gioco/'))history.back();else o.remove()};document.body.appendChild(o)}
views.gioco=async function(){const id=window._gid;const gs=await DB.games(),ps=await DB.plays(),g=gs.find(x=>x.id===id);if(!g){V.innerHTML=`<button type="button" class="s" id="bk">← Indietro</button><p class="muted">Gioco non trovato.</p>`;const bk=document.getElementById('bk');if(bk)bk.onclick=()=>history.length>1?history.back():go('ludoteca');return}await gamePage(g,ps)};
// v12.1: blocco scroll pagina, footer fisso dei pulsanti e tastiera per tutte le finestre
(()=>{let y=0;const sel='.mdl,.modal';
 const tag=b=>{if(!b)return;const c=[...b.querySelectorAll('.mbt,[data-close]')].pop();const f=c&&(c.classList.contains('mbt')?c:c.parentElement);if(f&&f!==b&&!f.classList.contains('mfoot'))f.classList.add('mfoot')};
 const sync=()=>{const open=document.querySelector(sel);document.querySelectorAll('.mdl .mbox').forEach(tag);
  if(open&&!document.body.classList.contains('mlock')){y=scrollY;document.body.style.top=-y+'px';document.body.classList.add('mlock')}
  else if(!open&&document.body.classList.contains('mlock')){document.body.classList.remove('mlock');document.body.style.top='';scrollTo(0,y)}};
 new MutationObserver(sync).observe(document.body,{childList:true,subtree:true});
 const vv=window.visualViewport;if(vv){const f=()=>document.documentElement.style.setProperty('--vvh',vv.height+'px');vv.addEventListener('resize',f);f()}
 document.addEventListener('focusin',e=>{if(e.target.closest&&e.target.closest('.mbox,.sheet')&&/INPUT|SELECT|TEXTAREA/.test(e.target.tagName))setTimeout(()=>e.target.scrollIntoView({block:'center'}),300)});
})();
// v33: statistiche personali (stats.js caricato solo quando serve)
function loadStats33(){return window.StatsV33?Promise.resolve():new Promise((r,j)=>{const s=document.createElement('script');s.src='stats.js?v=41.24.8';s.onload=r;s.onerror=()=>j(new Error('stats.js non caricato'));document.head.append(s)})}
{const _pf=views.profilo;views.profilo=async(...a)=>{await _pf(...a);try{const ms=await DB.members(),u=DB.remote&&DB.status==='online'?await DB.remote.user():null,myId=u&&u.id;let m,own=false;
 if(window._pv){m=ms.find(x=>x.id===window._pv);own=!!(m&&myId&&m.userId===myId)}else{m=myId?ms.find(x=>x.userId===myId):null;own=!!m}
 const staff=adminMode();if(!m||!(own||staff||m.statsPub)||!V.querySelector('.card.prof'))return;
 await loadStats33();const host=V.querySelector('.card.prof');const box=document.createElement('div');box.id='st33h';(host?host.parentNode:V).insertBefore(box,host?(V.querySelector('#ed')||host).nextSibling:null);await window.StatsV33.mount(box,m,{own,staff})}catch(e){console.warn('stats',e)}}}

// v34: statistiche per gioco nella scheda gioco (personali + PerGioco aggregate) e giochi cliccabili in Record
{const _gp=gamePage;gamePage=async function(g,ps){const ctx=window._gsCtx;await _gp(g,ps);try{if(!g)return;const o=[...document.querySelectorAll('.gpg')].pop();await loadStats33();let opt=ctx;
 if(!opt){const u=DB.remote&&DB.status==='online'?await DB.remote.user():null,ms=await DB.members(),me=u&&ms.find(x=>x.userId===u.id);if(me)opt={m:me,own:true,staff:adminMode(),open:false}}
 else if(!(opt.own||opt.staff||opt.m.statsPub))opt=null;
 await window.StatsV33.gameMount(o,g,opt)}catch(e){console.warn('stats gioco',e)}}}
{const _rc=views.record;views.record=async(...a)=>{await _rc(...a);try{const gs=await DB.games(),ps=pf(await DB.plays()),gc=Stats.gameCounts(gs,ps).filter(x=>x.n);if(!gc.length)return;
 const d=document.createElement('details');d.className='card';d.id='rgames';d.innerHTML=`<summary><b>${PGICO.i('🎲')} Statistiche per gioco</b> <span class="muted">(${gc.length})</span></summary>${gc.map(x=>`<button type="button" class="stlink rgl" data-rg="${esc(x.game.id)}"><span>${esc(x.game.name)}</span><span class="muted">${x.n} ▸</span></button>`).join('')}`;V.append(d);
 d.querySelectorAll('[data-rg]').forEach(b=>b.onclick=()=>{const id=b.dataset.rg;if(id)openGame(id)})}catch(e){console.warn('record giochi',e)}}}
// v39.2 — pulsante «Apri un tavolo» (dal v41.24 B in testa all'Agenda, non più «+» flottante), visibile a tutti i soci che possono aprire un tavolo
function tFab(can){return can?'<button type="button" id="tfab" class="s agopen" aria-label="Apri un tavolo" title="Apri un tavolo">'+(typeof PGICO!=='undefined'?PGICO.html('i-piu','ico-piu'):'')+' Apri un tavolo</button>':''}
function tFabGo(){if(typeof ACC!=='undefined'&&!ACC.guardAzioni())return;if(typeof window._agNew==='function')window._agNew()}
const MESIL=['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre'];
function agLbl(d){if(!isoOk(d))return'';const x=new Date(d+'T12:00');return GIORNI[x.getDay()]+' '+x.getDate()+' '+MESIL[x.getMonth()]+(x.getFullYear()!==new Date().getFullYear()?' '+x.getFullYear():'')}
function UX_dShort(d){if(!isoOk(d))return'';const x=new Date(d+'T12:00');return GIORNI[x.getDay()].slice(0,3).toLowerCase()+' '+x.getDate()} // v41.26.6: senza mese nei bottoni dei giorni
function UX_d(d){if(!isoOk(d))return'';const x=new Date(d+'T12:00');return GIORNI[x.getDay()].slice(0,3).toLowerCase()+' '+x.getDate()+' '+MESIL[x.getMonth()].slice(0,3)}
// Foglio dal basso «Apri un tavolo»: chi lo apre è già seduto (lo staff può scegliere chi ospita)
function agSheet({gs,ms,meM,staff,S,oggi}){if(document.querySelector('.agov'))return;let D=isoOk(S.date)&&S.date>=oggi?S.date:oggi;
 const o=document.createElement('div');o.className='agov';o.innerHTML=`<div class="agsheet" role="dialog" aria-modal="true" aria-labelledby="agst"><div class="aghd"><h3 id="agst">Apri un tavolo</h3><button type="button" class="agclose" aria-label="Chiudi">${PGICO.i('✕')}</button></div>
 ${staff?`<label for="th">Chi ospita</label><select id="th">${ms.slice().sort((a,b)=>memberName(a).localeCompare(memberName(b),'it')).map(m=>`<option value="${esc(m.id)}"${meM&&m.id===meM.id?' selected':''}>${esc(memberName(m))}</option>`).join('')}</select>`:`<div class="agme">${PGICO.i('🏠')} Ospiti tu, ${esc(memberName(meM))}: il tuo posto è già incluso.</div><input type="hidden" id="th" value="${esc(meM.id)}">`}
 <label>Giorno</label><button type="button" class="s agdb" id="agdb"></button><input type="date" id="agdt" lang="it" min="${oggi}" value="${D}" class="agdi" tabindex="-1" aria-hidden="true">
 <label>Gioco</label><select id="tg">${gs.map(g=>`<option value="${esc(g.id)}">${esc(g.name)}</option>`).join('')}</select>
 <div class="row"><div><label for="tp">Posti (te compreso)</label><input id="tp"${nA('int',1,100,'Posti',' required')} value="${gs[0]?.max||4}"></div><div><label for="tt">Ora (facoltativa, 24 ore)</label>${time24Html('tt','',false)}</div></div>
 <label for="tn">Nota (facoltativa)</label><input id="tn" maxlength="120" placeholder="es. spiego io le regole"><button type="button" class="p" id="tsv">Apri il tavolo</button></div>`;
 document.body.append(o);requestAnimationFrame(()=>o.classList.add('on'));const rel=backClose(()=>o.remove());const close=()=>{rel();o.remove()};
 o.onclick=e=>{if(e.target===o||e.target.closest('.agclose'))close()};
 const sd=()=>{$('#agdb').textContent=PGICO.m('📅 ')+(D===oggi?'Oggi, ':'')+agLbl(D)};sd();
 $('#agdb').onclick=()=>{const i=$('#agdt');try{i.showPicker()}catch(e){i.click()}};$('#agdt').onchange=e=>{const v=e.target.value;if(isoOk(v)&&v>=oggi){D=v;sd()}else{toast('Data non valida');e.target.value=D}};
 gpMount($('#tg'),gs,[],null);$('#tg').onchange=()=>$('#tp').value=(gs.find(g=>g.id===$('#tg').value)||{}).max||4;
 $('#tsv').onclick=async()=>{if(!numForm(o))return;if(!isoOk(D)||D<romeEveningDate())return toast('Data non valida');const h=$('#th').value;if(!h||!ms.some(m=>m.id===h))return toast('Scegli chi ospita');if(!staff&&(!meM||h!==meM.id))return;
  await DB.saveTable({date:D,evening:dayName(D),gameId:$('#tg').value,hostId:h,seats:Math.max(1,Math.min(100,+$('#tp').value||1)),time:time24Val('tt'),note:$('#tn').value.trim().slice(0,120),players:[{memberId:h}]});close();S.date=D;toast('Tavolo aperto');goSer()};
 setTimeout(()=>{const f=o.querySelector('.agclose');if(f)f.focus({preventScroll:true})},50);return o}
