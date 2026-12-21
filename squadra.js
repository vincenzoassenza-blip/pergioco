// v41.27 — «Squadra dell'evento»: chi ha ideato, organizzato, narrato o dato una mano; «Grazie» dei partecipanti;
// badge bronzo/argento/oro; «Albo degli eventi» in Record. Le regole vere stanno nel database (RPC con controllo staff);
// qui solo interfaccia. Il server restituisce solo l'id del socio: il nome arriva da DB.members() («Nome C.» per chi non è staff).
const SQ={
 RUOLI:[['ideatore','Ideatore','ideatore','ideatori'],['organizzatore','Organizzatore','organizzatore','organizzatori'],['narratore','Narratore del torneo','narratore del torneo','narratori del torneo'],
  ['arbitro','Arbitro o giudice','arbitro o giudice','arbitri o giudici'],['locandina','Locandina e social','locandina e social','locandina e social'],['allestimento','Allestimento','allestimento','allestimento'],['aiuto','Aiuto in sala','aiuto in sala','aiuto in sala']],
 MAXL:40,
 // badge: famiglia → [etichetta, icona]; soglie bronzo/argento/oro
 FAM:{ideatore:['Ideatore',()=>PGICO.i('💡')],organizzatore:['Organizzatore',()=>PGICO.i('📋')],narratore:['Narratore',()=>PGICO.i('📜')],braccio:['Braccio destro',()=>PGICO.i('🤝')]},
 SOGLIE:[1,5,15],SOGLIE_GRAZIE:[10,50,150],LIV:['','bronzo','argento','oro'],
 XP:{base:15,torneo:20,extra:5,max:25,maxTorneo:30},
 c:()=>DB.remote.client,
 ok:()=>typeof DB!=='undefined'&&DB.remote&&DB.status==='online',
 async rpc(n,a){const {data,error}=await SQ.c().rpc(n,a||{});if(error)throw error;return data},
 info:id=>SQ.rpc('evento_squadra_info',{p_evento:id}),
 aggiungi:(e,m,r,l)=>SQ.rpc('evento_squadra_aggiungi',{p_evento:e,p_member:m,p_ruolo:r,p_libero:l??null}),
 togli:id=>SQ.rpc('evento_squadra_togli',{p_id:id}),
 grazie:id=>SQ.rpc('evento_grazie_toggle',{p_evento:id}),
 albo:(lim,off)=>SQ.rpc('eventi_albo',{p_limit:lim,p_offset:off}),
 contributi:mid=>SQ.rpc('socio_contributi',{p_member:mid}),
 staff:()=>typeof adminMode==='function'&&adminMode(),
 rl(x,pl){const r=SQ.RUOLI.find(y=>y[0]===x.r);if(r)return pl?r[3]:r[2];return String(x.l||'').toLocaleLowerCase('it')},
 rLab(x){const r=SQ.RUOLI.find(y=>y[0]===x.r);return r?r[1]:String(x.l||'')},
 nome(ms,id){const m=ms.find(x=>x.id===id);if(!m)return'Socio';return typeof nomeVis==='function'?nomeVis(m,ms,SQ.staff()):memberName(m)},
 lista(a){return a.length<2?(a[0]||''):a.slice(0,-1).join(', ')+' e '+a[a.length-1]},
 // «Marco R. (ideatore), Giulia C. e Luca B. (narratori del torneo)» — tutto già escapato, i nomi diventano link al profilo
 grazieA(sq,ms){const g=[];sq.forEach(x=>{const k=x.r==='libero'?'l:'+String(x.l||'').toLocaleLowerCase('it'):x.r;let o=g.find(y=>y.k===k);if(!o){o={k,x,ids:[]};g.push(o)}if(!o.ids.includes(x.m))o.ids.push(x.m)});
  return g.map(o=>SQ.lista(o.ids.map(id=>typeof mLink==='function'?mLink(id,esc(SQ.nome(ms,id))):esc(SQ.nome(ms,id))))+` (${esc(SQ.rl(o.x,o.ids.length>1))})`).join(', ')},
 liv(n,s){s=s||SQ.SOGLIE;return n>=s[2]?3:n>=s[1]?2:n>=s[0]?1:0},
 badge(lab,ico,n,s,own){const l=SQ.liv(n,s);if(!l&&!own)return'';const nx=l<3?s[l]:null;
  return`<span class="evb sqb sql${l}" title="${esc(lab)}${l?' · '+SQ.LIV[l]:''}">${ico()} ${esc(lab)}${l?` <b>${SQ.LIV[l]}</b>`:''}${own&&nx?` <small>(${n}/${nx})</small>`:''}</span>`},
 badges(d,own){const f=d.fam||{},out=[];
  {const pv=+d.svolti>0;if(pv||own)out.push(`<span class="evb sqb ${pv?'sql1 sqpv':'sql0'}" title="Prima volta nella squadra di un evento">${PGICO.i('🚀')} Prima volta ${pv?PGICO.i('✔'):'<small>(0/1)</small>'}</span>`)}
  Object.entries(SQ.FAM).forEach(([k,[lab,ico]])=>{const n=+f[k]||0;if(n)out.push(SQ.badge(lab,ico,n,SQ.SOGLIE,own))});
  if((+d.grazie||0)>0||own&&+d.svolti)out.push(SQ.badge('Il più ringraziato',()=>PGICO.i('❤'),+d.grazie||0,SQ.SOGLIE_GRAZIE,own));
  return out.filter(Boolean).join('')},
 // ——— pagina evento ———
 async evento(box,e){if(!box||!e||!e.id||!SQ.ok())return;let d,ms;try{[d,ms]=await Promise.all([SQ.info(e.id),DB.members()])}catch(x){return}
  const sq=(d&&d.squadra)||[],st=SQ.staff();if(!box.isConnected)return;let h='';
  if(sq.length)h+=`<p class="sqgr">${PGICO.i('🤝')} <b>Grazie a:</b> ${SQ.grazieA(sq,ms)}</p>`;
  if(sq.length&&d.iniziato){const n=+d.grazie||0,t=n===1?'1 grazie':n+' grazie';
   h+=d.puo?`<div class="sqty"><button type="button" class="s sqtb${d.mio?' on':''}" id="sqty" aria-pressed="${d.mio?'true':'false'}">${PGICO.m('Grazie 🙌')}</button><span class="muted" id="sqn">${t}</span></div>`:(n?`<p class="muted sqn">${PGICO.m('🙌')} ${t} dai partecipanti</p>`:'')}
  if(st)h+=`<button type="button" class="s" id="sqed">${PGICO.i('👥')} Squadra dell'evento${sq.length?` (${sq.length})`:''}</button>`;
  box.innerHTML=h;const b=box.querySelector('#sqty');
  if(b)b.onclick=async()=>{b.disabled=true;try{const r=await SQ.grazie(e.id);b.classList.toggle('on',!!r.mio);b.setAttribute('aria-pressed',r.mio?'true':'false');const n=+r.grazie||0;box.querySelector('#sqn').textContent=n===1?'1 grazie':n+' grazie';toast(r.mio?'Grazie inviato alla squadra':'Grazie tolto')}catch(x){toast(evMsg(x))}b.disabled=false};
  const ed=box.querySelector('#sqed');if(ed)ed.onclick=()=>SQ.editor(e,()=>SQ.evento(box,e))},
 // ——— editor staff ———
 async editor(e,after){if(!SQ.staff())return;let d,ms;try{[d,ms]=await Promise.all([SQ.info(e.id),DB.members()])}catch(x){return toast(evMsg(x))}
  const sq=(d&&d.squadra)||[],att=ms.filter(m=>m.active!==false).slice().sort((a,b)=>SQ.nome(ms,a.id).localeCompare(SQ.nome(ms,b.id),'it'));
  const o=openPanel(`<h3>${PGICO.i('👥')} Squadra dell'evento</h3><p class="muted">${esc(e.titolo)} · ${esc(evData(e.inizio))}</p>
  <div class="sqlist">${sq.map(x=>`<div class="evrow"><div><b>${esc(SQ.nome(ms,x.m))}</b><br><small class="muted">${esc(SQ.rLab(x))}</small></div><div class="evbtn"><button type="button" class="s" data-sqdel="${esc(x.id)}">Togli</button></div></div>`).join('')||'<p class="muted">Nessuno ancora.</p>'}</div>
  <form id="sqf" novalidate><label for="sqm">Socio</label><select id="sqm" name="m" required><option value="">— scegli —</option>${att.map(m=>`<option value="${esc(m.id)}">${esc(SQ.nome(ms,m.id))}</option>`).join('')}</select>
  <label for="sqr">Ruolo</label><select id="sqr" name="r">${SQ.RUOLI.map(r=>`<option value="${r[0]}">${esc(r[1])}</option>`).join('')}<option value="libero">Altro ruolo (scrivilo tu)…</option></select>
  <div id="sqlw" hidden><label for="sql">Ruolo (max ${SQ.MAXL} caratteri)</label><input id="sql" name="l" maxlength="${SQ.MAXL}" autocomplete="off" placeholder="es. Cuoco della serata"></div>
  <p class="muted">Un socio può avere più ruoli nello stesso evento. Lo staff può aggiungere la squadra anche agli eventi passati.</p>
  <div class="mbt"><button type="button" class="s" data-close>Chiudi</button><button class="p">${PGICO.i('➕')} Aggiungi</button></div></form>`);
  const f=o.querySelector('#sqf'),r=f.querySelector('#sqr'),lw=f.querySelector('#sqlw'),li=f.querySelector('#sql');
  r.onchange=()=>{lw.hidden=r.value!=='libero';if(!lw.hidden)li.focus()};
  const again=()=>{o.close();SQ.editor(e,after);if(after)after()};
  f.onsubmit=async ev=>{ev.preventDefault();const m=f.querySelector('#sqm').value,rv=r.value,l=rv==='libero'?li.value.trim().replace(/\s+/g,' '):null;
   if(!m)return toast('Scegli il socio');if(rv==='libero'&&(!l||l.length>SQ.MAXL||/[<>]/.test(l)))return toast('Scrivi il ruolo (da 1 a '+SQ.MAXL+' caratteri, senza < >)');
   try{await SQ.aggiungi(e.id,m,rv,l);toast('Aggiunto alla squadra');again()}catch(x){toast(evMsg(x))}};
  o.querySelectorAll('[data-sqdel]').forEach(b=>b.onclick=async()=>{if(!await ask('Togliere questo ruolo dalla squadra?'))return;try{await SQ.togli(b.dataset.sqdel);toast('Ruolo tolto');again()}catch(x){toast(evMsg(x))}})},
 // ——— profilo ———
 async profilo(){if(!SQ.ok()||!(await DB.remote.user()))return;const ms=await DB.members(),u=await DB.remote.user(),me=ms.find(m=>u&&m.userId===u.id);
  const mid=window._pv||(me&&me.id);if(!mid)return;const own=!!me&&me.id===mid;let d;try{d=await SQ.contributi(mid)}catch(x){return}
  if(!location.hash.startsWith('#profilo')||document.getElementById('sqprof'))return;const n=+d.n||0,ev=d.eventi||[];
  if(!n&&!own)return;
  const bd=SQ.badges(d,own),mie=own&&document.querySelector('#mieiev .evtags');if(mie&&bd)mie.insertAdjacentHTML('beforeend',bd);
  const rows=ev.map(x=>`<li><b>${esc(x.titolo)}</b> <small class="muted">${esc(evDay(x.inizio)?new Date(x.inizio).toLocaleDateString('it-IT',{timeZone:TZ,day:'numeric',month:'short',year:'numeric'}):'')}</small><br><small>${esc((x.ruoli||[]).map(r=>SQ.rLab(r)).join(' · '))}</small></li>`).join('');
  const mv=document.getElementById('mieiev');(mv||V).insertAdjacentHTML(mv?'afterend':'beforeend',`<div class="card" id="sqprof"><h3>${PGICO.i('🤝')} Squadra degli eventi</h3><p>${n?`Ha contribuito a <b>${n}</b> ${n===1?'evento':'eventi'}`:'Non hai ancora fatto parte della squadra di un evento.'}</p>${!mie&&bd?`<div class="evtags">${bd}</div>`:''}${n?`<details class="sqdet"><summary>Ruoli ed eventi</summary><ul class="lbl squl">${rows}</ul></details>`:''}</div>`)},
 // ——— Record: Albo degli eventi ———
 PAG:10,
 riga(x,ms){const sq=x.squadra||[],dt=new Date(x.inizio).toLocaleDateString('it-IT',{timeZone:TZ,day:'numeric',month:'short',year:'numeric'});
  return`<div class="sqar"><div class="sqah"><span class="sqad">${esc(dt)}</span><b>${esc(x.titolo)}</b>${x.torneo?` <span class="evb t">${PGICO.i('🏆')} Torneo</span>`:''}</div>${sq.length?`<small>${PGICO.i('🤝')} ${SQ.grazieA(sq,ms)}</small>`:'<small class="muted">Squadra non indicata</small>'}${+x.grazie?`<small class="muted"> · ${PGICO.m('🙌')} ${+x.grazie}</small>`:''}</div>`},
 async record(){if(!SQ.ok()||!(await DB.remote.user()))return;let d,ms;try{[d,ms]=await Promise.all([SQ.albo(SQ.PAG,0),DB.members()])}catch(x){return}
  if(window._cur!=='record'||document.getElementById('sqalbo'))return;const ev=(d&&d.eventi)||[];if(!ev.length)return;
  V.insertAdjacentHTML('beforeend',`<h3 class="rsec">${PGICO.i('📜')} Albo degli eventi</h3><div class="card sqalbo" id="sqalbo">${ev.map(x=>SQ.riga(x,ms)).join('')}${d.altri?'<button type="button" class="s" id="sqmore">Mostra altri</button>':''}</div>`);
  let off=ev.length;const bind=()=>{const b=document.getElementById('sqmore');if(b)b.onclick=async()=>{b.disabled=true;try{const r=await SQ.albo(SQ.PAG,off);off+=(r.eventi||[]).length;b.insertAdjacentHTML('beforebegin',(r.eventi||[]).map(x=>SQ.riga(x,ms)).join(''));if(!r.altri)b.remove();else b.disabled=false}catch(x){b.disabled=false;toast(evMsg(x))}}};bind()}
};
if(typeof XP_SRC!=='undefined'&&!XP_SRC.some(x=>x[0]==='squadra'))XP_SRC.splice(XP_SRC.length-1,0,['squadra',PGICO.m('🤝 Squadra degli eventi'),'15–30']);
{const _p=views.profilo;views.profilo=async(...a)=>{await _p(...a);try{await SQ.profilo()}catch(e){console.warn('squadra profilo',e)}}}
{const _r=views.record;views.record=async(...a)=>{const r=await _r(...a);try{await SQ.record()}catch(e){console.warn('squadra albo',e)}return r}}

// v41.31.1 — badge degli eventi e della Squadra eventi nella lista Badge del profilo (proprio e altrui).
// Stessi ID e icone dell'avviso nuovi badge: ev:5, ev:torneo, sq:pv, sq:<famiglia> (bronzo/argento/oro), sq:grazie.
// I dati arrivano da evento_presenze e socio_contributi, precaricati prima di disegnare il profilo (cache per socio).
const EVB={
 c:{},TTL:120000,
 key(mid){return String(mid||'')},
 dati(mid){const x=EVB.c[EVB.key(mid)];return x&&x.d||null},
 async carica(mid,forza){mid=EVB.key(mid);if(!/^[A-Za-z0-9-]{1,80}$/.test(mid)||!SQ.ok())return null;const x=EVB.c[mid];if(!forza&&x&&Date.now()-x.t<EVB.TTL)return x.d;
  const [pz,sq]=await Promise.all([SQ.rpc('evento_presenze',{p_member:mid}).catch(()=>null),SQ.contributi(mid).catch(()=>null)]);
  if(!pz&&!sq)return x?x.d:null;const d={pz:pz||{},sq:sq||{}};EVB.c[mid]={t:Date.now(),d};return d},
 n(v){v=+v;return isFinite(v)&&v>0?Math.floor(v):0},
 // voci nello stesso formato di Badges.list: {id,icon,name,desc,on,cur,goal}
 lista(d){if(!d)return[];const pz=d.pz||{},sq=d.sq||{},f=sq.fam||{},LV=['','bronzo','argento','oro'],out=[];
  const ev=EVB.n(pz.eventi),to=EVB.n(pz.tornei);
  out.push({id:'ev:5',icon:PGICO.i('🎟'),name:'Presente a 5 eventi',desc:'Hai partecipato a 5 eventi dell\'associazione.',on:ev>=5,cur:Math.min(ev,5),goal:5});
  out.push({id:'ev:torneo',icon:PGICO.i('🏆'),name:'Torneista',desc:'Hai partecipato a un torneo.',on:to>=1,cur:Math.min(to,1),goal:1});
  const sv=EVB.n(sq.svolti);out.push({id:'sq:pv',icon:PGICO.i('🚀'),name:'Prima volta',desc:'Prima volta nella squadra di un evento.',on:sv>0,cur:Math.min(sv,1),goal:1});
  const fam=(id,lab,ico,v,s,desc)=>{const l=SQ.liv(v,s),nx=l<3?s[l]:s[2];
   out.push({id,icon:typeof ico==='function'?ico():PGICO.i(ico),name:lab+(l?' ('+LV[l]+')':''),desc:desc+(l<3?' Prossimo livello: '+LV[l+1]+' a '+nx+'.':' Livello massimo.'),on:l>0,cur:Math.min(v,nx),goal:nx})};
  Object.entries(SQ.FAM).forEach(([k,[lab,ico]])=>fam('sq:'+k,lab,ico,EVB.n(f[k]),SQ.SOGLIE,'Squadra degli eventi.'));
  fam('sq:grazie','Il più ringraziato',()=>PGICO.i('❤'),EVB.n(sq.grazie),SQ.SOGLIE_GRAZIE,'«Grazie» ricevuti dai partecipanti agli eventi.');
  return out}
};
if(typeof Badges!=='undefined'){const _l=Badges.list.bind(Badges);Badges.list=function(key,ctx){const base=_l(key,ctx);const k=String(key||'');if(!k.startsWith('m:'))return base;
 const d=EVB.dati(k.slice(2));if(!d)return base;const ids=new Set(base.map(b=>b.id));EVB.lista(d).forEach(b=>{if(!ids.has(b.id))base.push(b)});return base}}
{const _p=views.profilo;views.profilo=async(...a)=>{try{if(SQ.ok()&&await DB.remote.user()){let mid=window._pv;if(!mid){const u=await DB.remote.user(),me=(await DB.members()).find(m=>u&&m.userId===u.id);mid=me&&me.id}
  if(mid)await Promise.race([EVB.carica(mid),new Promise(r=>setTimeout(r,3000))])}}catch(e){console.warn('badge eventi',e)}return _p(...a)}}
