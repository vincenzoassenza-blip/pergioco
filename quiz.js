// v41.32.0 — Modulo Quiz (Tappa 1, live agli eventi). Libreria quiz dello staff, impostazioni del quiz di un evento,
// Proiettore, Telefono giocatore e Telecomando staff. Le regole vere (stati, punteggio, risposta giusta nascosta fino alla chiusura)
// stanno nel database (supabase/aggiornamenti/0007_modulo_quiz_t1.sql): qui solo interfaccia. Tutti i testi passano da esc().
const QUIZ=(()=>{
 const L=['A','B','C','D'];
 const TIPI={scelta_multipla:'Scelta multipla',vero_falso:'Vero o falso',multipla_tutti:'Seleziona tutte le giuste',immagine_svelamento:'Immagine a svelamento',sondaggio:'Sondaggio'};
 const STATI={bozza:'In preparazione',lobby:'Lobby aperta',domanda_aperta:'Domanda aperta',risposta_chiusa:'Risposta mostrata',classifica:'Classifica',conclusa:'Concluso'};
 const c=()=>DB.remote&&DB.remote.client;
 const staff=()=>typeof adminMode==='function'&&adminMode();
 const attivo=()=>{try{const m=MOD.v&&MOD.v.quiz;return !(m&&m.attivo===false)}catch(e){return true}};
 async function rpc(fn,args){const {data,error}=await c().rpc(fn,args||{});if(error)throw error;return data}
 const msg=e=>{const m=(e&&e.message)||String(e||'');const noto=/Solo|non |Non |Prima|già|Quiz|Codice|domanda|Domanda|rispost|Rispost|Tempo|Titolo|immagine|Immagine|Servono|Indica|modulo|soci/.test(m);return (noto?m.replace(/^.*?:\s*/,''):'Operazione non riuscita.')+(typeof errStaffDettaglio==='function'?errStaffDettaglio(e):'')};
 const err=(e)=>{if(typeof toast==='function')toast(PGICO.m('⚠️ ')+msg(e),true)};

 // ---------- immagini: compressione WebP nel browser (max 1200 px) e bucket privato quiz-immagini ----------
 const IMG={cache:new Map(),
  async prepara(file){
   if(!file||!/^image\//.test(file.type||'')||/svg/.test(file.type))throw new Error('Scegli un\'immagine JPG, PNG o WebP');
   if(file.size>25*1024*1024)throw new Error('Immagine troppo pesante (massimo 25 MB)');
   const bmp=await createImageBitmap(file);const s=Math.min(1,1200/Math.max(bmp.width,bmp.height));
   let scala=s,best=null;
   for(let g=0;g<4;g++){const cv=document.createElement('canvas');cv.width=Math.max(1,Math.round(bmp.width*scala));cv.height=Math.max(1,Math.round(bmp.height*scala));
    const x=cv.getContext('2d');x.fillStyle='#fff';x.fillRect(0,0,cv.width,cv.height);x.drawImage(bmp,0,0,cv.width,cv.height);
    for(const q of [.82,.72,.62,.5]){let b=await new Promise(r=>cv.toBlob(r,'image/webp',q));let ext='webp',tipo='image/webp';
     if(!b||b.type!=='image/webp'){b=await new Promise(r=>cv.toBlob(r,'image/jpeg',q));ext='jpg';tipo='image/jpeg'}
     if(b&&(!best||b.size<best.blob.size))best={blob:b,ext,tipo};
     if(best&&best.blob.size<=90*1024)break}
    if(best&&best.blob.size<=90*1024)break;scala*=.8}
   bmp.close&&bmp.close();if(!best)throw new Error('Non riesco a preparare l\'immagine');return best},
  async carica(cartella,file){const p=await this.prepara(file);const a=new Uint8Array(6);crypto.getRandomValues(a);
   const path='quiz/'+cartella+'/'+Array.from(a,x=>x.toString(36).padStart(2,'0')).join('').slice(0,12)+'.'+p.ext;
   const {error}=await c().storage.from('quiz-immagini').upload(path,p.blob,{contentType:p.tipo,upsert:false});
   if(error)throw error;return{path,kb:Math.round(p.blob.size/1024)}},
  async url(path){if(!path)return null;const k=this.cache.get(path);if(k&&k.scad>Date.now())return k.u;
   const {data,error}=await c().storage.from('quiz-immagini').createSignedUrl(path,3600);if(error||!data)return null;
   this.cache.set(path,{u:data.signedUrl,scad:Date.now()+50*60e3});return data.signedUrl},
  async togli(paths){paths=(paths||[]).filter(Boolean);if(!paths.length)return;try{await c().storage.from('quiz-immagini').remove(paths)}catch(e){}}
 };

 // ---------- QR del Proiettore: libreria standard qrcode-generator 2.0.4 (Kazuhiko Arase, MIT) in vendor/qrcode-generator.js ----------
 // Il generatore scritto a mano dava QR non leggibili e, per i link lunghi della stanza, non produceva nulla.
 const QR=(()=>{
  function svg(testo){
   if(typeof qrcode!=='function'||!testo)return '';
   try{const q=qrcode(0,'M');q.addData(String(testo),'Byte');q.make();
    const n=q.getModuleCount(),z=4,t=n+2*z;let p='';
    for(let r=0;r<n;r++)for(let c=0;c<n;c++)if(q.isDark(r,c))p+='M'+(c+z)+' '+(r+z)+'h1v1h-1z';
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 '+t+' '+t+'" shape-rendering="crispEdges" role="img" aria-label="QR per entrare nel quiz"><rect width="100%" height="100%" fill="#fff"/><path d="'+p+'" fill="#000"/></svg>'}catch(e){return ''}}
  return{svg}})();

 // ---------- vista a schermo intero ----------
 let V=null; // {el, ruolo:'proj'|'play'|'staff', sid, st, timer, poll, ch, ultimo, scadOff, sel:Set, imgUrl}
 function chiudiVista(){if(!V)return;clearInterval(V.timer);clearInterval(V.poll);try{V.ch&&c().removeChannel(V.ch)}catch(e){}
  document.removeEventListener('visibilitychange',V.vis);V.el.remove();document.body.classList.remove('qz-open');V=null}
 async function apriVista(ruolo,sid){chiudiVista();const el=document.createElement('div');el.className='qz '+(ruolo==='play'?'qz-phone':ruolo==='proj'?'qz-proj':'qz-staff');el.setAttribute('role','dialog');el.setAttribute('aria-label','Quiz');document.body.append(el);
  V={el,ruolo,sid,st:null,sel:new Set(),selD:null,vis:()=>{if(document.visibilityState==='visible')aggiorna()}};
  document.addEventListener('visibilitychange',V.vis);
  el.innerHTML='<div class="qz-body"><p class="qz-muted">Caricamento…</p></div>';
  if(ruolo==='play'){try{V.st=await rpc('quiz_entra',{p_sessione:sid})}catch(e){el.innerHTML=testa('')+'<div class="qz-body"><div class="qz-msg ko">'+esc(msg(e))+'</div><button class="qz-btn sec" data-qz-x>Chiudi</button></div>';lega();return}}
  await aggiorna();
  V.poll=setInterval(aggiorna,4000);V.timer=setInterval(tick,250);
  try{V.ch=c().channel('quiz-'+sid).on('postgres_changes',{event:'*',schema:'public',table:'quiz_segnali',filter:'sessione_id=eq.'+sid},()=>aggiorna()).subscribe()}catch(e){}}
 async function aggiorna(){if(!V)return;const v=V;try{const st=await rpc(v.ruolo==='play'?'quiz_stato':'quiz_staff_stato',{p_sessione:v.sid});if(V!==v)return;
   const k=JSON.stringify(st,['stato','idx','n_risposte','n_partecipanti','mio_punteggio','mia_risposta','partecipanti','classifica']);
   const k2=JSON.stringify([st.stato,st.idx,st.domanda&&st.domanda.n_risposte,st.n_partecipanti,st.mio_punteggio,st.domanda&&st.domanda.mia_risposta,st.partecipanti,st.classifica]);
   v.st=st;if(v.ultimo!==k2||!v.disegnato){v.ultimo=k2;await disegna()}void k}catch(e){if(V===v&&!v.disegnato){v.el.innerHTML=testa('')+'<div class="qz-body"><div class="qz-msg ko">'+esc(msg(e))+'</div><button class="qz-btn sec" data-qz-x>Chiudi</button></div>';lega()}}}
 function logo(){const b=(typeof BRAND!=='undefined'&&BRAND.v)||{};const src=b.logo_barra||b.logo||'';return src?'<img class="qz-logo" src="'+esc(src)+'" alt="">':'<span class="qz-nome">'+esc(b.nome||'')+'</span>'}
 function testa(extra){const st=V&&V.st;return '<div class="qz-top">'+logo()+'<span class="qz-sp"></span>'+(extra||'')+(st&&st.codice_stanza&&V.ruolo!=='play'?'<div class="qz-code"><small>Codice stanza</small><b>'+esc(st.codice_stanza)+'</b></div>':'')+'<button class="qz-x" data-qz-x aria-label="Chiudi">'+PGICO.i('✕')+'</button></div>'}
 function lega(){if(!V)return;V.el.querySelectorAll('[data-qz-x]').forEach(b=>b.onclick=chiudiVista)}
 const ordine=d=>(d&&Array.isArray(d.ordine)&&d.ordine.length===d.opzioni.length)?d.ordine:d.opzioni.map((_,i)=>i);
 function tessere(d,opt){opt=opt||{};const ord=V.ruolo==='play'?ordine(d):d.opzioni.map((_,i)=>i);const corr=Array.isArray(d.corrette)?d.corrette.map(Number):null;
  return '<div class="qz-opts'+(d.opzioni.length===2?' due':'')+'">'+ord.map((oi,pos)=>{oi=Number(oi);const cls=['qz-opt','qz-c'+oi];
   if(opt.sel&&opt.sel.has(oi))cls.push('sel');
   if(corr&&opt.mostra){if(corr.includes(oi))cls.push('giusta');else cls.push('spenta')}
   if(opt.mia&&opt.mia.includes(oi)&&!opt.mostra)cls.push('sel');
   return '<button type="button" class="'+cls.join(' ')+'" data-oi="'+oi+'"'+(opt.dis?' disabled':'')+'><span class="qz-l">'+L[oi]+'</span><span class="qz-t">'+esc(d.opzioni[oi])+'</span></button>'}).join('')+'</div>'}
 function barre(d){const dist=d.distribuzione||[];const tot=dist.reduce((a,b)=>a+(+b||0),0)||0;const corr=Array.isArray(d.corrette)?d.corrette.map(Number):[];
  return '<div class="qz-bars">'+d.opzioni.map((o,i)=>{const n=+dist[i]||0,pc=tot?Math.round(n*100/tot):0;const g=d.tipo!=='sondaggio'&&corr.includes(i);
   return '<div class="qz-bar qz-c'+i+(g?' giusta':'')+'"><div class="qz-l">'+L[i]+'</div><div class="qz-tr"><i data-w="'+pc+'"></i><span>'+esc(o)+'</span></div><div class="qz-n">'+n+'</div></div>'}).join('')+'</div>'}
 function animaBarre(){if(!V)return;requestAnimationFrame(()=>V&&V.el.querySelectorAll('.qz-tr i').forEach(i=>{i.style.width=i.dataset.w+'%'}))}
 function podio(cl){const top=(cl||[]).filter(x=>x.pos<=3);const by=p=>top.filter(x=>x.pos===p);const col=p=>{const xs=by(p);return '<div class="qz-pd p'+p+'"><div class="qz-pn">'+(xs.map(x=>esc(x.nome)).join('<br>')||'—')+'</div><div class="qz-pp">'+(xs[0]?xs[0].punteggio+' punti':'')+'</div><div class="qz-pb">'+p+'</div></div>'};
  return '<div class="qz-podio">'+col(2)+col(1)+col(3)+'</div>'}
 function coriandoli(){if(matchMedia('(prefers-reduced-motion: reduce)').matches)return '';const cs=['#E5484D','#2563EB','#E59500','#10B981','#f2b134','#fff'];let s='<div class="qz-conf" aria-hidden="true">';
  for(let i=0;i<70;i++)s+='<i style="left:'+(Math.random()*100).toFixed(1)+'%;background:'+cs[i%cs.length]+';animation-delay:'+(Math.random()*1.5).toFixed(2)+'s"></i>';return s+'</div>'}
 function classificaHtml(cl,max){return '<div class="qz-list">'+(cl||[]).slice(0,max||10).map(x=>'<div class="'+(x.io?'io':'')+'"><span>'+x.pos+'. '+esc(x.nome)+'</span><span>'+x.punteggio+'</span></div>').join('')+'</div>'}
 async function imgHtml(d){if(!d||!d.immagine)return '';const u=await IMG.url(d.immagine);if(!u)return '';return '<div class="qz-imgbox"><img src="'+esc(u)+'" alt="" class="'+(d.tipo==='immagine_svelamento'?'qz-svela':'')+'"></div>'}
 function secondiRimasti(st){const d=st.domanda;if(!d||!st.aperta_il)return null;const off=V.scadOff||0;const pass=(Date.now()+off-new Date(st.aperta_il).getTime())/1000;return Math.max(0,Math.ceil(d.secondi_guida-pass))}
 function tick(){if(!V||!V.st)return;const st=V.st;if(st.ora&&V.scadOff===undefined){}
  const t=V.el.querySelector('.qz-timer');if(t&&st.domanda){const r=secondiRimasti(st);const p=Math.max(0,Math.min(100,r/st.domanda.secondi_guida*100));t.style.setProperty('--p',p.toFixed(1));t.querySelector('b').textContent=r;t.classList.toggle('fine',r===0);
   const av=V.el.querySelector('.qz-avviso');if(av)av.hidden=!(r===0&&st.stato==='domanda_aperta')}
  const im=V.el.querySelector('img.qz-svela');if(im&&st.domanda){if(st.stato!=='domanda_aperta'){im.style.filter='none';im.style.transform='none'}else{const r=secondiRimasti(st),f=1-r/st.domanda.secondi_guida;im.style.filter='blur('+((1-f)*22).toFixed(1)+'px)';im.style.transform='scale('+(1.6-0.6*f).toFixed(3)+')'}}}
 const timerHtml=()=>'<div class="qz-timer"><div><b>–</b><small>tempo guida</small></div></div>';

 async function disegna(){if(!V||!V.st)return;const st=V.st;V.scadOff=st.ora?new Date(st.ora).getTime()-Date.now():0;V.disegnato=true;
  if(V.ruolo==='play')await disegnaPlay(st);else if(V.ruolo==='proj')await disegnaProj(st);else await disegnaStaff(st);lega();animaBarre();tick()}

 // ---------- Proiettore ----------
 async function disegnaProj(st){const d=st.domanda;let h=testa('<span class="qz-nome" style="font-size:18px">'+esc(st.titolo)+'</span>');let b='';
  const nD=st.idx>=0?'Domanda '+(st.idx+1)+' di '+st.n_domande:'';
  if(st.stato==='bozza'||st.stato==='lobby'){const link=linkStanza(st.codice_stanza);
   b='<div class="qz-big">'+esc(st.titolo)+'</div><div class="qz-center">'+(st.stato==='bozza'?'<p class="qz-muted">Il quiz non è ancora aperto.</p>':'<p>Entra dall\'app: <b>Eventi → '+esc(st.titolo)+'</b> oppure inquadra il QR</p>')+'</div>'+
    '<div class="qz-center" style="display:flex;gap:24px;justify-content:center;align-items:center;flex-wrap:wrap"><div class="qz-code"><small>Codice stanza</small><b style="font-size:56px">'+esc(st.codice_stanza||'')+'</b></div>'+(st.codice_stanza?'<div class="qz-qr">'+QR.svg(link)+'</div>':'')+'</div>'+
    '<p class="qz-center"><b>'+st.n_partecipanti+'</b> '+(st.n_partecipanti===1?'partecipante':'partecipanti')+'</p><div class="qz-lobby">'+(st.partecipanti||[]).map(p=>'<span>'+esc(p.nome)+'</span>').join('')+'</div>'}
  else if(st.stato==='domanda_aperta'&&d){b='<div class="qz-center"><span class="qz-tag">'+esc(nD)+' · '+esc(TIPI[d.tipo]||'')+'</span>'+(d.punti_doppi?' <span class="qz-tag">Punti doppi ×2</span>':'')+'</div><div class="qz-q">'+esc(d.testo)+'</div>'+
    '<div class="qz-mid">'+timerHtml()+(await imgHtml(d)||'<div></div>')+'<div class="qz-count"><b>'+d.n_risposte+' / '+st.n_partecipanti+'</b><small>risposte</small></div></div>'+
    (d.tipo==='multipla_tutti'?'<p class="qz-muted">Si possono scegliere più risposte</p>':'')+tessere(d,{})}
  else if(st.stato==='risposta_chiusa'&&d){b='<div class="qz-center"><span class="qz-tag">'+esc(nD)+'</span></div><div class="qz-q">'+esc(d.testo)+'</div>'+(await imgHtml(d))+barre(d)+
    (d.tipo==='sondaggio'?'<p class="qz-muted">Sondaggio: nessuna risposta giusta</p>':'<p class="qz-center">Risposta giusta: <b>'+(d.corrette||[]).map(i=>L[i]+' · '+esc(d.opzioni[i])).join(' + ')+'</b></p>')}
  else if(st.stato==='classifica'){b='<div class="qz-big">Classifica</div><div class="qz-center"><span class="qz-tag">'+esc(nD)+'</span></div>'+classificaHtml(st.classifica,8)}
  else if(st.stato==='conclusa'){b=coriandoli()+'<div class="qz-big">Podio finale</div>'+podio(st.podio||st.classifica)+'<div style="max-width:600px;margin:auto;width:100%">'+classificaHtml(st.classifica,10)+'</div>'}
  V.el.innerHTML=h+'<div class="qz-body">'+b+'</div>'}
 const linkStanza=cod=>location.origin+location.pathname+'#quiz/'+encodeURIComponent(cod||'');

 // ---------- Telefono giocatore ----------
 async function disegnaPlay(st){const d=st.domanda;let b='';const mio='<span class="qz-tag">'+st.mio_punteggio+' punti</span>';
  let h='<div class="qz-top">'+logo()+'<span class="qz-sp"></span>'+mio+'<button class="qz-x" data-qz-x aria-label="Chiudi">'+PGICO.i('✕')+'</button></div>';
  if(!st.partecipo&&st.stato!=='conclusa'){b='<div class="qz-msg">Non partecipi a questo quiz.</div>'}
  if(st.stato==='bozza')b='<div class="qz-big">'+esc(st.titolo)+'</div><div class="qz-msg">Il quiz non è ancora aperto. Resta qui: partirà quando lo staff lo apre.</div>';
  else if(st.stato==='lobby')b='<div class="qz-big">'+esc(st.titolo)+'</div><div class="qz-msg">Sei dentro! Aspetta che lo staff inizi.</div><p class="qz-center"><b>'+st.n_partecipanti+'</b> partecipanti</p><div class="qz-lobby">'+(st.partecipanti||[]).map(p=>'<span>'+esc(p.nome)+'</span>').join('')+'</div>';
  else if(st.stato==='domanda_aperta'&&d){const mia=Array.isArray(d.mia_risposta);if(V.selD!==d.id){V.selD=d.id;V.sel=new Set()}
   b='<div class="qz-mid">'+timerHtml()+'<div class="qz-center"><span class="qz-tag">Domanda '+(st.idx+1)+'/'+st.n_domande+'</span>'+(d.punti_doppi?' <span class="qz-tag">×2</span>':'')+'</div><span></span></div>'+
    '<div class="qz-q">'+esc(d.testo)+'</div>'+(await imgHtml(d));
   if(mia)b+='<div class="qz-msg ok">Risposta inviata! Aspetta che lo staff chiuda la domanda.</div>'+tessere(d,{dis:true,mia:d.mia_risposta.map(Number)});
   else{b+=tessere(d,{sel:V.sel});if(d.tipo==='multipla_tutti')b+='<button class="qz-btn" data-qz-conf'+(V.sel.size?'':' disabled')+'>Conferma</button>'}}
  else if(st.stato==='risposta_chiusa'&&d){const mia=Array.isArray(d.mia_risposta);
   if(d.tipo==='sondaggio')b='<div class="qz-msg">Grazie per il voto!</div>';
   else if(!mia)b='<div class="qz-msg ko">Non hai risposto in tempo.</div>';
   else if(d.mia_corretta)b='<div class="qz-msg ok">Risposta giusta! +'+(d.miei_punti||0)+' punti</div>';
   else b='<div class="qz-msg ko">Risposta sbagliata.</div>';
   b+='<div class="qz-q">'+esc(d.testo)+'</div>'+barre(d)}
  else if(st.stato==='classifica')b='<div class="qz-big">Classifica</div>'+(st.mia_posizione?'<div class="qz-msg">Sei al '+st.mia_posizione+'° posto · '+st.mio_punteggio+' punti</div>':'')+classificaHtml(st.classifica,5);
  else if(st.stato==='conclusa')b=coriandoli()+'<div class="qz-big">Quiz concluso!</div>'+(st.mia_posizione?'<div class="qz-msg">Sei al '+st.mia_posizione+'° posto · '+st.mio_punteggio+' punti · '+st.mie_giuste+' risposte giuste</div>':'')+podio(st.podio||st.classifica);
  V.el.innerHTML=h+'<div class="qz-body">'+b+'</div>';
  const dd=st.domanda;
  if(st.stato==='domanda_aperta'&&dd&&!Array.isArray(dd.mia_risposta)){V.el.querySelectorAll('.qz-opt').forEach(bt=>bt.onclick=async()=>{const oi=+bt.dataset.oi;
    if(dd.tipo==='multipla_tutti'){V.sel.has(oi)?V.sel.delete(oi):V.sel.add(oi);bt.classList.toggle('sel');const cf=V.el.querySelector('[data-qz-conf]');if(cf)cf.disabled=!V.sel.size;return}
    await rispondi(dd.id,[oi])});
   const cf=V.el.querySelector('[data-qz-conf]');if(cf)cf.onclick=()=>rispondi(dd.id,[...V.sel])}}
 async function rispondi(did,r){if(!V)return;V.el.querySelectorAll('.qz-opt,[data-qz-conf]').forEach(x=>x.disabled=true);
  try{await rpc('quiz_rispondi',{p_sessione:V.sid,p_domanda:did,p_risposta:r})}catch(e){err(e)}await aggiorna()}

 // ---------- Telecomando staff ----------
 async function disegnaStaff(st){const d=st.domanda;let b='<div class="qz-center"><b>'+esc(st.titolo)+'</b> · '+esc(STATI[st.stato]||st.stato)+(st.idx>=0&&st.stato!=='conclusa'?' · Domanda '+(st.idx+1)+' di '+st.n_domande:'')+'</div>';
  const proj='<button class="qz-btn sec" data-qz-proj>Apri Schermo Proiettore</button>';
  if(st.stato==='bozza')b+='<div class="qz-msg">Apri la lobby: i soci potranno entrare con il codice <b>'+esc(st.codice_stanza||'')+'</b>.</div><div class="qz-actions"><button class="qz-btn" data-qz-a="lobby">Apri la lobby</button>'+proj+'</div>';
  else if(st.stato==='lobby')b+='<p class="qz-center"><b>'+st.n_partecipanti+'</b> partecipanti</p><div class="qz-lobby">'+(st.partecipanti||[]).map(p=>'<span>'+esc(p.nome)+'</span>').join('')+'</div><div class="qz-actions"><button class="qz-btn" data-qz-a="apri">Inizia: apri la prima domanda</button>'+proj+'</div>';
  else if(st.stato==='domanda_aperta'&&d){const pc=st.n_partecipanti?Math.round(d.n_risposte*100/st.n_partecipanti):0;
   b+='<div class="qz-center">'+timerHtml()+'<p class="qz-avviso qz-muted" hidden>Tempo guida scaduto: chiudi quando vuoi.</p></div><div class="qz-q">'+esc(d.testo)+'</div>'+
    '<div><div class="qz-center"><b>'+d.n_risposte+' / '+st.n_partecipanti+'</b> risposte</div><div class="qz-prog"><i style="width:'+pc+'%"></i></div></div>'+
    (d.tipo==='sondaggio'?'<div class="qz-staff-corr">Sondaggio: nessuna risposta giusta</div>':'<div class="qz-staff-corr">Risposta giusta (solo staff): <b>'+(d.corrette||[]).map(i=>L[i]+' · '+esc(d.opzioni[i])).join(' + ')+'</b></div>')+
    '<div class="qz-actions"><button class="qz-btn red" data-qz-a="chiudi">Chiudi domanda e mostra risposta</button>'+proj+'<button class="qz-btn sec" data-qz-a="concludi">Termina il quiz</button></div>'}
  else if(st.stato==='risposta_chiusa'&&d){const ultima=st.idx+1>=st.n_domande;
   b+='<div class="qz-q">'+esc(d.testo)+'</div>'+barre(d)+'<div class="qz-actions"><button class="qz-btn" data-qz-a="classifica">Mostra classifica / Podio</button>'+
    (ultima?'<button class="qz-btn red" data-qz-a="concludi">Termina e mostra il podio finale</button>':'<button class="qz-btn sec" data-qz-a="prossima">Prossima domanda</button>')+proj+'</div>'}
  else if(st.stato==='classifica'){const ultima=st.idx+1>=st.n_domande;b+='<div class="qz-big">Classifica</div>'+classificaHtml(st.classifica,10)+'<div class="qz-actions">'+
    (ultima?'<button class="qz-btn red" data-qz-a="concludi">Termina e mostra il podio finale</button>':'<button class="qz-btn" data-qz-a="prossima">Prossima domanda</button>')+proj+'</div>'}
  else if(st.stato==='conclusa')b+=coriandoli()+'<div class="qz-big">Podio finale</div>'+podio(st.podio||st.classifica)+classificaHtml(st.classifica,10)+'<div class="qz-actions">'+proj+'<button class="qz-btn sec" data-qz-a="lobby">Riapri la lobby (rigioca)</button></div>'+(st.exp_assegnata?'<p class="qz-muted">Esperienza assegnata ai partecipanti.</p>':'');
  V.el.innerHTML=testa('<span class="qz-tag">Regia</span>')+'<div class="qz-body">'+b+'</div>';
  V.el.querySelectorAll('[data-qz-a]').forEach(bt=>bt.onclick=async()=>{const a=bt.dataset.qzA;if(a==='concludi'&&!await modal('Terminare il quiz? I partecipanti ricevono l\'esperienza.',{okL:'Termina'}))return;
   bt.disabled=true;try{V.st=await rpc('quiz_regia',{p_sessione:V.sid,p_azione:a});V.ultimo=null;await disegna()}catch(e){err(e);bt.disabled=false}});
  const pb=V.el.querySelector('[data-qz-proj]');if(pb)pb.onclick=()=>{const sid=V.sid;apriVista('proj',sid)}}

 // ---------- scheda evento ----------
 async function evento(box,e){if(!box||!e||!attivo()||!c())return;let info;try{info=await rpc('quiz_evento_info',{p_evento:e.id})}catch(x){return}
  const st=staff();if(!info&&!st)return;
  const d=document.createElement('div');d.className='qzbox';
  if(!info){d.innerHTML='<b>Quiz</b><div class="qzbtns"><button type="button" class="s" data-qzg>Aggiungi un quiz a questo evento</button></div>'}
  else{d.innerHTML='<b>Quiz: '+esc(info.titolo)+'</b> <span class="muted" style="color:#dde">· '+esc(STATI[info.stato]||info.stato)+(info.codice_stanza?' · codice '+esc(info.codice_stanza):'')+'</span><div class="qzbtns">'+
   (info.stato!=='bozza'||st?'<button type="button" class="p" data-qzp>Entra nel Quiz</button>':'')+
   (st?'<button type="button" class="s" data-qzs>Telecomando Regia</button><button type="button" class="s" data-qzj>Schermo Proiettore</button><button type="button" class="s" data-qzg>Gestisci Quiz / Libera immagini</button>':'')+'</div>'}
  box.after(d);
  const q=s=>d.querySelector(s);
  if(q('[data-qzp]'))q('[data-qzp]').onclick=()=>apriVista('play',info.id);
  if(q('[data-qzs]'))q('[data-qzs]').onclick=()=>apriVista('staff',info.id);
  if(q('[data-qzj]'))q('[data-qzj]').onclick=()=>apriVista('proj',info.id);
  if(q('[data-qzg]'))q('[data-qzg]').onclick=()=>impostazioni(e,info)}

 // ---------- impostazioni del quiz di un evento ----------
 async function impostazioni(e,info){let lista=[];try{lista=await rpc('quiz_lib_lista')}catch(x){return err(x)}
  const o=openPanel('<div class="qzset"><h3>Quiz dell\'evento</h3><p class="muted">'+esc(e.titolo||'')+'</p>'+
   (info?'<div class="card"><b>'+esc(info.titolo)+'</b><br><span class="muted">'+esc(STATI[info.stato]||info.stato)+' · '+info.n_domande+' domande'+(info.codice_stanza?' · codice '+esc(info.codice_stanza):'')+' · '+(info.n_immagini||0)+' immagini</span>'+
     '<div class="mbt" style="margin-top:8px"><button type="button" class="s" data-lib>Libera immagini</button>'+(info.stato==='bozza'?'<button type="button" class="danger" data-scol>Togli il quiz dall\'evento</button>':'')+'</div></div>':'')+
   '<h4>'+(info?'Sostituisci con un quiz della libreria':'Scegli un quiz dalla libreria')+'</h4>'+
   (info&&info.stato!=='bozza'?'<p class="muted">Il quiz è già iniziato: non si può sostituire.</p>':'<div class="qzlib">'+(lista.map(q=>'<label><input type="radio" name="qzlib" value="'+esc(q.id)+'"><span><b>'+esc(q.titolo)+'</b> <span class="muted">· '+q.n_domande+' domande · '+q.n_immagini+' immagini</span></span></label>').join('')||'<p class="muted">La libreria è vuota.</p>')+'</div>'+
     '<div class="mbt"><button type="button" class="p" data-coll>Collega all\'evento</button></div>')+
   '<hr><h4>Libreria quiz</h4><div class="mbt"><button type="button" class="s" data-nuovo>Crea un nuovo quiz</button></div>'+
   '<div class="qzlib">'+lista.map(q=>'<div class="row" style="justify-content:space-between;align-items:center"><span><b>'+esc(q.titolo)+'</b> <span class="muted">· '+q.n_domande+' domande</span></span><span><button type="button" class="s" data-mod="'+esc(q.id)+'">Modifica</button> <button type="button" class="s" data-libl="'+esc(q.id)+'">Libera immagini</button> <button type="button" class="s" data-elim="'+esc(q.id)+'">Elimina</button></span></div>').join('')+'</div>'+
   '<div class="mbt"><button type="button" class="s" data-close>Chiudi</button></div></div>',true);
  const q=s=>o.querySelector(s);const ricarica=async()=>{o.close();let i=null;try{i=await rpc('quiz_evento_info',{p_evento:e.id})}catch(x){}impostazioni(e,i)};
  if(q('[data-coll]'))q('[data-coll]').onclick=async()=>{const r=o.querySelector('input[name=qzlib]:checked');if(!r)return toast('Scegli un quiz dalla libreria');
   try{await rpc('quiz_sessione_collega',{p_evento:e.id,p_libreria:r.value});toast('Quiz collegato all\'evento');ricarica()}catch(x){err(x)}};
  if(q('[data-lib]'))q('[data-lib]').onclick=async()=>{if(!await modal('Liberare le immagini di questo quiz? Le domande restano, senza immagine (tranne quelle a svelamento).'))return;
   try{const p=await rpc('quiz_sessione_libera_immagini',{p_sessione:info.id});await IMG.togli(p);toast('Immagini liberate');ricarica()}catch(x){err(x)}};
  if(q('[data-scol]'))q('[data-scol]').onclick=async()=>{if(!await modal('Togliere il quiz da questo evento? Il quiz resta nella libreria.'))return;
   try{const p=await rpc('quiz_sessione_scollega',{p_evento:e.id});await IMG.togli(p);toast('Quiz tolto dall\'evento');ricarica()}catch(x){err(x)}};
  q('[data-nuovo]').onclick=()=>{o.close();editor(null,()=>impostazioni(e,info))};
  o.querySelectorAll('[data-mod]').forEach(b=>b.onclick=()=>{o.close();editor(b.dataset.mod,()=>impostazioni(e,info))});
  o.querySelectorAll('[data-libl]').forEach(b=>b.onclick=async()=>{if(!await modal('Liberare le immagini di questo quiz in libreria?'))return;
   try{const p=await rpc('quiz_lib_libera_immagini',{p_id:b.dataset.libl});await IMG.togli(p);toast('Immagini liberate');ricarica()}catch(x){err(x)}});
  o.querySelectorAll('[data-elim]').forEach(b=>b.onclick=async()=>{if(!await modal('Eliminare questo quiz dalla libreria? Gli eventi che lo hanno già usato conservano la loro copia.'))return;
   try{const p=await rpc('quiz_lib_elimina',{p_id:b.dataset.elim});await IMG.togli(p);toast('Quiz eliminato');ricarica()}catch(x){err(x)}})}

 // ---------- editor ----------
 const nuovaD=()=>({tipo:'scelta_multipla',testo:'',opzioni:['','','',''],corrette:[0],immagine:null,punti_doppi:false,secondi_guida:20});
 async function editor(id,dopo){let qz={titolo:'',domande:[nuovaD()]};if(id){try{qz=await rpc('quiz_lib_leggi',{p_id:id})}catch(x){return err(x)}}
  const cartella=id||crypto.randomUUID();const nuoveImg=[];
  const o=openPanel('<div class="qzed"><h3>'+(id?'Modifica quiz':'Nuovo quiz')+'</h3><label>Titolo del quiz *</label><input id="qzt" maxlength="120" value="'+esc(qz.titolo||'')+'"><div id="qzds"></div>'+
   '<button type="button" class="s" id="qzadd">+ Aggiungi domanda</button><div class="mbt"><button type="button" class="s" data-close>Annulla</button><button type="button" class="p" id="qzsave">Salva quiz</button></div></div>',true);
  const ds=qz.domande.map(d=>({...d,opzioni:(d.opzioni||[]).slice(),corrette:(d.corrette||[]).map(Number)}));
  const box=o.querySelector('#qzds');
  const leggi=()=>{box.querySelectorAll('.qzd').forEach(el=>{const i=+el.dataset.i,d=ds[i];d.tipo=el.querySelector('.qztipo').value;d.testo=el.querySelector('.qztesto').value;
    d.secondi_guida=+el.querySelector('.qzsec').value||20;d.punti_doppi=el.querySelector('.qzdoppi').checked;
    if(d.tipo==='vero_falso')d.opzioni=['Vero','Falso'];else d.opzioni=[...el.querySelectorAll('.qzopt')].map(x=>x.value);
    d.corrette=[...el.querySelectorAll('.qzcorr:checked')].map(x=>+x.value)})};
  async function render(){box.innerHTML=ds.map((d,i)=>'<div class="qzd" data-i="'+i+'"><div class="row" style="justify-content:space-between"><b>Domanda '+(i+1)+'</b><span>'+(i>0?'<button type="button" class="s" data-su>↑</button> ':'')+(i<ds.length-1?'<button type="button" class="s" data-giu>↓</button> ':'')+(ds.length>1?'<button type="button" class="s" data-del>Elimina</button>':'')+'</span></div>'+
    '<label>Tipo</label><select class="qztipo">'+Object.entries(TIPI).map(([k,v])=>'<option value="'+k+'"'+(d.tipo===k?' selected':'')+'>'+v+'</option>').join('')+'</select>'+
    '<label>Testo della domanda *</label><input class="qztesto" maxlength="300" value="'+esc(d.testo)+'">'+
    (d.tipo==='vero_falso'?['Vero','Falso']:d.opzioni).map((op,j)=>'<div class="qzop qz-c'+j+'"><span class="qz-l">'+L[j]+'</span><input class="qzopt" maxlength="120" value="'+esc(op)+'"'+(d.tipo==='vero_falso'?' readonly':'')+' aria-label="Risposta '+L[j]+'">'+
      (d.tipo==='sondaggio'?'<span></span>':'<label class="lchk" title="Risposta giusta"><input type="'+(d.tipo==='multipla_tutti'?'checkbox':'radio')+'" class="qzcorr" name="qzc'+i+'" value="'+j+'"'+(d.corrette.includes(j)?' checked':'')+'> giusta</label>')+'</div>').join('')+
    (d.tipo!=='vero_falso'?'<div class="row">'+(d.opzioni.length<4?'<button type="button" class="s" data-opadd>+ Risposta</button>':'')+(d.opzioni.length>2?'<button type="button" class="s" data-opdel>− Risposta</button>':'')+'</div>':'')+
    '<label>Immagine '+(d.tipo==='immagine_svelamento'?'(obbligatoria)':'(facoltativa)')+'</label><div data-imgprev>'+(d.immagine?'<span class="muted">Immagine caricata</span>':'<span class="muted">Nessuna immagine</span>')+'</div>'+
    '<input type="file" class="qzfile" accept="image/jpeg,image/png,image/webp" hidden><button type="button" class="s" data-img>'+(d.immagine?'Cambia immagine':'Carica immagine')+'</button>'+(d.immagine?' <button type="button" class="s" data-imgdel>Togli immagine</button>':'')+
    '<div class="row"><div><label>Tempo guida (secondi)</label><input class="qzsec" type="number" min="5" max="120" value="'+(+d.secondi_guida||20)+'"></div><div><label class="lchk" style="margin-top:26px"><input type="checkbox" class="qzdoppi"'+(d.punti_doppi?' checked':'')+'> Punti doppi ×2</label></div></div></div>').join('');
   box.querySelectorAll('.qzd').forEach(el=>{const i=+el.dataset.i,d=ds[i];
    el.querySelector('.qztipo').onchange=()=>{leggi();if(d.tipo==='vero_falso')d.opzioni=['Vero','Falso'];else if(d.opzioni.length<2||d.opzioni.every(x=>x==='Vero'||x==='Falso'))d.opzioni=['','',''];d.corrette=d.corrette.filter(k=>k<d.opzioni.length);render()};
    const mv=k=>{leggi();const t=ds[i];ds[i]=ds[i+k];ds[i+k]=t;render()};
    if(el.querySelector('[data-su]'))el.querySelector('[data-su]').onclick=()=>mv(-1);if(el.querySelector('[data-giu]'))el.querySelector('[data-giu]').onclick=()=>mv(1);
    if(el.querySelector('[data-del]'))el.querySelector('[data-del]').onclick=()=>{leggi();ds.splice(i,1);render()};
    if(el.querySelector('[data-opadd]'))el.querySelector('[data-opadd]').onclick=()=>{leggi();d.opzioni.push('');render()};
    if(el.querySelector('[data-opdel]'))el.querySelector('[data-opdel]').onclick=()=>{leggi();d.opzioni.pop();d.corrette=d.corrette.filter(k=>k<d.opzioni.length);render()};
    const fi=el.querySelector('.qzfile');el.querySelector('[data-img]').onclick=()=>fi.click();
    fi.onchange=async()=>{const f=fi.files[0];if(!f)return;leggi();try{toast('Preparo l\'immagine…');const r=await IMG.carica(cartella,f);d.immagine=r.path;nuoveImg.push(r.path);toast('Immagine caricata ('+r.kb+' KB)')}catch(x){err(x)}render()};
    if(el.querySelector('[data-imgdel]'))el.querySelector('[data-imgdel]').onclick=()=>{leggi();d.immagine=null;render()};
    if(d.immagine)IMG.url(d.immagine).then(u=>{const p=el.querySelector('[data-imgprev]');if(u&&p)p.innerHTML='<img class="qzprev" src="'+esc(u)+'" alt="">'})})}
  await render();
  o.querySelector('#qzadd').onclick=()=>{if(ds.length>=50)return toast('Massimo 50 domande');leggi();ds.push(nuovaD());render()};
  o.querySelector('#qzsave').onclick=async()=>{leggi();const t=o.querySelector('#qzt').value.trim();if(!t)return modal('Il titolo del quiz è obbligatorio.',{cancel:false});
   for(let i=0;i<ds.length;i++){const d=ds[i];if(!d.testo.trim())return modal('Scrivi il testo della domanda '+(i+1)+'.',{cancel:false});
    if(d.tipo!=='vero_falso'&&d.opzioni.some(x=>!x.trim()))return modal('Scrivi tutte le risposte della domanda '+(i+1)+'.',{cancel:false});
    if(d.tipo!=='sondaggio'&&!d.corrette.length)return modal('Segna la risposta giusta della domanda '+(i+1)+'.',{cancel:false});
    if(d.tipo==='immagine_svelamento'&&!d.immagine)return modal('La domanda '+(i+1)+' a svelamento ha bisogno di un\'immagine.',{cancel:false})}
   const payload=ds.map(d=>({tipo:d.tipo,testo:d.testo,opzioni:d.opzioni,corrette:d.tipo==='sondaggio'?[]:d.corrette,immagine:d.immagine,punti_doppi:!!d.punti_doppi,secondi_guida:+d.secondi_guida||20}));
   try{await rpc('quiz_lib_salva',{p_id:id||null,p_titolo:t,p_domande:payload});toast('Quiz salvato');o.close();dopo&&dopo()}catch(x){err(x)}};}

 // ---------- «Nuovo evento»: scelta Evento normale / Evento con quiz ----------
 function sceltaNuovoEvento(){if(!attivo()||!staff())return evForm({});
  const o=openPanel('<h3>Nuovo evento</h3><p>Che tipo di evento vuoi creare?</p><div class="qzchoice"><label><input type="radio" name="qztipoev" value="normale" checked>Evento normale</label><label><input type="radio" name="qztipoev" value="quiz">Evento con quiz</label></div>'+
   '<p class="muted">Con «Evento con quiz», dopo aver salvato l\'evento si apre la pagina delle impostazioni del quiz.</p><div class="mbt"><button type="button" class="s" data-close>Annulla</button><button type="button" class="p" id="qztipoevok">Continua</button></div>');
  o.querySelector('#qztipoevok').onclick=()=>{const v=(o.querySelector('input[name=qztipoev]:checked')||{}).value;o.close();evForm({},v==='quiz')}}
 function dopoSalvataggio(titolo){if(!attivo())return;setTimeout(async()=>{try{const es=await EV.list();const e=es.filter(x=>x.titolo===titolo).sort((a,b)=>String(b.created_at||'').localeCompare(String(a.created_at||'')))[0];if(e)impostazioni(e,null)}catch(x){}},300)}

 // ---------- link #quiz/PG-XXXX ----------
 async function daLink(){const m=/^#quiz\/(PG-[A-Z0-9]{4})$/i.exec(location.hash||'');if(!m||document.body.classList.contains('gate')||!c())return;
  try{const st=await rpc('quiz_entra',{p_codice:m[1].toUpperCase()});history.replaceState(null,'',location.pathname+location.search);apriVista('play',st.id)}catch(e){err(e)}}
 addEventListener('hashchange',()=>setTimeout(daLink,800));
 document.addEventListener('DOMContentLoaded',()=>setTimeout(daLink,6000));setTimeout(daLink,8000);

 return{evento,sceltaNuovoEvento,dopoSalvataggio,impostazioni,editor,apriVista,chiudiVista,attivo,QR,_IMG:IMG}})();
