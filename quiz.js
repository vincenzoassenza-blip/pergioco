// v41.32.0 — Modulo Quiz (Tappa 1, live agli eventi). Libreria quiz dello staff, impostazioni del quiz di un evento,
// Proiettore, Telefono giocatore e Telecomando staff. Le regole vere (stati, punteggio, risposta giusta nascosta fino alla chiusura)
// stanno nel database (supabase/aggiornamenti/0007_modulo_quiz_t1.sql): qui solo interfaccia. Tutti i testi passano da esc().
const QUIZ=(()=>{
 const L=['A','B','C','D'];
 const TIPI={scelta_multipla:'Scelta multipla',vero_falso:'Vero o falso',multipla_tutti:'Seleziona tutte le giuste',immagine_svelamento:'Immagine a svelamento',sondaggio:'Sondaggio',pin:'Pin sull\'immagine',stima:'Stima numerica',ordine:'Ordinamento'};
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

 // ---------- v41.35.0: Avatar app/meeple (mai foto profilo private) & Audio opzionale solo Proiettore ----------
 const AV_BASE=['base-meeple-navy','base-meeple-oro','base-meeple-teal'];
 const AV_OK=new Set(['custode-arco','esploratore-e','re-dei-meeple','inventore','golem-dadi','cartografa','cavaliere','maga','ladra','drago','pirata','alchimista','lavatrice-av',...AV_BASE]);
 function avCodice(p){const a=p&&typeof p.avatar==='string'?p.avatar:'';if(AV_OK.has(a))return a;
  const s=String((p&&(p.member_id||p.nome))||'');let h=0;for(let i=0;i<s.length;i++)h=(h*31+s.charCodeAt(i))>>>0;return AV_BASE[h%AV_BASE.length]}
 function avHtml(p,cls){return '<img class="qz-av'+(cls?' '+cls:'')+'" src="img/ricompense/avatar/'+avCodice(p)+'.svg" alt="" aria-hidden="true">'}
 function lobbyChip(p){const k=String((p&&(p.member_id||p.nome))||'');const nuovo=V&&V.vistiPart&&!V.vistiPart.has(k);
  if(V&&V.vistiPart)V.vistiPart.add(k);return '<span class="qz-chip'+(nuovo?' qz-pop':'')+'">'+avHtml(p)+'<span>'+esc(p.nome)+'</span></span>'}
 function badgeModHtml(st){if(!st)return '';return (st.modalita_gioco==='forzieri'?' <span class="qz-tag qz-tag-forz">Forzieri &amp; Imprevisti</span>':st.modalita_gioco==='torre'?' <span class="qz-tag qz-tag-torre">Torre di Scatole</span>':st.modalita_gioco==='copertina'?' <span class="qz-tag qz-tag-cop">Copertina Misteriosa</span>':st.modalita_gioco==='territori'?' <span class="qz-tag qz-tag-terr">Conquista Territori</span>':'')+
  (st.modalita_precisione?' <span class="qz-tag qz-tag-prec">Precisione</span>':'')+
  (st.modalita_squadre?' <span class="qz-tag">Squadre · '+(st.squadre_calcolo==='somma'?'Somma':'Media')+'</span>':'')}
 const SFX=(()=>{let ctx=null;
  function ac(){if(typeof AudioContext==='undefined'&&typeof webkitAudioContext==='undefined')return null;
   if(!ctx){const C=window.AudioContext||window.webkitAudioContext;ctx=new C()}
   if(ctx.state==='suspended')ctx.resume().catch(()=>{});return ctx}
  function stop(){if(V&&V.sfxTimers){V.sfxTimers.forEach(t=>clearTimeout(t));V.sfxTimers=[]}}
  function nota(freq,dur,tipo,vol,rit){const a=ac();if(!a)return;const t=a.currentTime+(rit||0);
   const o=a.createOscillator(),g=a.createGain();o.type=tipo||'triangle';o.frequency.setValueAtTime(freq,t);
   g.gain.setValueAtTime(0.0001,t);g.gain.exponentialRampToValueAtTime(vol||0.11,t+0.02);g.gain.exponentialRampToValueAtTime(0.0001,t+(dur||0.18));
   o.connect(g);g.connect(a.destination);o.start(t);o.stop(t+(dur||0.18)+0.03)}
  function sched(ms,fn){if(!V)return;const id=setTimeout(()=>{if(V&&V.ruolo==='proj'&&V.audioOn)fn()},ms);V.sfxTimers.push(id)}
  return{
   stop,
   conferma(){try{nota(587.33,0.12,'sine',0.08,0);nota(880,0.16,'sine',0.08,0.09)}catch(e){}},
   apri(){stop();try{nota(523.25,0.14,'triangle',0.1,0);nota(659.25,0.18,'triangle',0.1,0.11)}catch(e){}},
   reveal(){stop();try{nota(659.25,0.14,'triangle',0.1,0);nota(783.99,0.14,'triangle',0.1,0.1);nota(1046.5,0.24,'triangle',0.11,0.2)}catch(e){}},
   podio(){stop();sched(180,()=>{try{nota(392,0.22,'triangle',0.1,0)}catch(e){}});
    sched(980,()=>{try{nota(493.88,0.24,'triangle',0.11,0)}catch(e){}});
    sched(2120,()=>{try{nota(523.25,0.18,'triangle',0.11,0);nota(659.25,0.18,'triangle',0.11,0.1);nota(783.99,0.2,'triangle',0.11,0.2);nota(1046.5,0.42,'triangle',0.13,0.3)}catch(e){}})}
  }})();

 // ---------- vista a schermo intero ----------
 let V=null; // {el, ruolo:'proj'|'play'|'staff', sid, st, timer, poll, ch, ultimo, scadOff, sel:Set, imgUrl, audioOn, animKey, vistiPart, sfxTimers}
 function chiudiVista(){if(!V)return;SFX.stop();clearInterval(V.timer);clearInterval(V.poll);clearInterval(V.fzTimer);clearInterval(V.trTimer);try{V.ch&&c().removeChannel(V.ch)}catch(e){}
  document.removeEventListener('visibilitychange',V.vis);V.el.remove();document.body.classList.remove('qz-open');V=null}
 async function apriVista(ruolo,sid){chiudiVista();const el=document.createElement('div');el.className='qz '+(ruolo==='play'?'qz-phone':ruolo==='proj'?'qz-proj':'qz-staff');el.setAttribute('role','dialog');el.setAttribute('aria-label','Quiz');document.body.append(el);document.body.classList.add('qz-open');
  V={el,ruolo,sid,st:null,sel:new Set(),selD:null,audioOn:false,animKey:null,nuovoStato:false,vistiPart:new Set(),sfxTimers:[],fzTimer:null,fzKey:null,fzScad:0,fzBusy:false,fzJustOpened:null,trTimer:null,trKey:null,trScad:0,trBusy:false,spieg:{visti:new Set(),apertaPer:null},vis:()=>{if(document.visibilityState==='visible')aggiorna()}};
  document.addEventListener('visibilitychange',V.vis);
  el.innerHTML='<div class="qz-body"><p class="qz-muted">Caricamento…</p></div>';
  if(ruolo==='play'){try{V.st=await rpc('quiz_entra',{p_sessione:sid})}catch(e){el.innerHTML=testa('')+'<div class="qz-body"><div class="qz-msg ko">'+esc(msg(e))+'</div><button class="qz-btn sec" data-qz-x>Chiudi</button></div>';lega();return}}
  await aggiorna();
  V.poll=setInterval(aggiorna,4000);V.timer=setInterval(tick,250);
  try{V.ch=c().channel('quiz-'+sid).on('postgres_changes',{event:'*',schema:'public',table:'quiz_segnali',filter:'sessione_id=eq.'+sid},()=>aggiorna()).subscribe()}catch(e){}}
 async function aggiorna(){if(!V)return;const v=V;try{const st=await rpc(v.ruolo==='play'?'quiz_stato':'quiz_staff_stato',{p_sessione:v.sid});if(V!==v)return;
   const k=JSON.stringify(st,['stato','idx','n_risposte','n_partecipanti','mio_punteggio','mia_risposta','partecipanti','classifica']);
   const k2=JSON.stringify([st.stato,st.idx,st.domanda&&st.domanda.n_risposte,st.n_partecipanti,st.mio_punteggio,st.domanda&&st.domanda.mia_risposta,st.partecipanti,st.classifica,st.modalita_gioco,st.modalita_squadre,st.squadre_calcolo,st.modalita_precisione,st.mia_squadra,st.squadre,st.classifica_squadre,st.mia_posizione,st.distanza_sopra,st.moltiplicatore_prossima,st.scudo_attivo,st.mio_forziere,st.puo_aprire_forziere,st.forzieri_aperti,st.mie_scatole,st.mia_serie_torre,st.mio_x2_torre,st.mio_torre_delta,st.mia_carta_torre,st.puo_scegliere_carta_torre,st.torre_carte_round,st.copertina,st.territori]);
   // lo staff sta scrivendo i nomi delle squadre: non ridisegnare sotto le dita
   if(v.ruolo==='staff'&&v.disegnato&&v.el.contains(document.activeElement)&&document.activeElement.closest('[data-sqbox]')&&document.activeElement.matches('input[type=text],input:not([type]),[data-sqn],[data-cop-inp]')){v.st=st;return}
   v.st=st;if(v.ultimo!==k2||!v.disegnato){v.ultimo=k2;await disegna()}void k}catch(e){if(V===v&&!v.disegnato){v.el.innerHTML=testa('')+'<div class="qz-body"><div class="qz-msg ko">'+esc(msg(e))+'</div><button class="qz-btn sec" data-qz-x>Chiudi</button></div>';lega()}}}
 function logo(){const b=(typeof BRAND!=='undefined'&&BRAND.v)||{};const src=b.logo_barra||b.logo||'';return src?'<img class="qz-logo" src="'+esc(src)+'" alt="">':'<span class="qz-nome">'+esc(b.nome||'')+'</span>'}
 function testaProj(){if(!V||V.ruolo!=='proj'||!staff())return '';
  const aud='<button type="button" class="qz-pbtn qz-aud'+(V.audioOn?' on':'')+'" data-qz-audio aria-pressed="'+(V.audioOn?'true':'false')+'" title="Attiva o disattiva gli effetti sonori sul Proiettore">'+(V.audioOn?'Audio ON':'Audio OFF')+'</button>';
  return aud+'<button type="button" class="qz-pbtn" data-qz-telecomando title="Apre il Telecomando Regia in una nuova finestra">Telecomando</button><button type="button" class="qz-pbtn" data-qz-cmd aria-expanded="'+(V.projCmd?'true':'false')+'">'+(V.projCmd?'Nascondi comandi':'Comandi')+'</button>'}
 function testa(extra){const st=V&&V.st;return '<div class="qz-top">'+logo()+'<span class="qz-sp"></span>'+(extra||'')+testaProj()+(st&&st.codice_stanza&&V.ruolo!=='play'?'<div class="qz-code"><small>Codice stanza</small><b>'+esc(st.codice_stanza)+'</b></div>':'')+'<button class="qz-x" data-qz-x aria-label="Chiudi">'+PGICO.i('✕')+'</button></div>'}
 function lega(){if(!V)return;V.el.querySelectorAll('[data-qz-x]').forEach(b=>b.onclick=chiudiVista)}
 const ordine=d=>(d&&Array.isArray(d.ordine)&&d.ordine.length===d.opzioni.length)?d.ordine:d.opzioni.map((_,i)=>i);
 function tessere(d,opt){opt=opt||{};const ord=V.ruolo==='play'?ordine(d):d.opzioni.map((_,i)=>i);const corr=Array.isArray(d.corrette)?d.corrette.map(Number):null;
  return '<div class="qz-opts'+(d.opzioni.length===2?' due':'')+'">'+ord.map((oi,pos)=>{oi=Number(oi);const cls=['qz-opt','qz-c'+oi];
   if(opt.sel&&opt.sel.has(oi))cls.push('sel');
   if(corr&&opt.mostra){if(corr.includes(oi))cls.push('giusta');else cls.push('spenta')}
   if(opt.mia&&opt.mia.includes(oi)&&!opt.mostra)cls.push('sel');
   return '<button type="button" class="'+cls.join(' ')+'" data-oi="'+oi+'"'+(opt.dis?' disabled':'')+'><span class="qz-l">'+L[oi]+'</span><span class="qz-t">'+esc(d.opzioni[oi])+'</span></button>'}).join('')+'</div>'}
 function barre(d,anim){const dist=d.distribuzione||[];const tot=dist.reduce((a,b)=>a+(+b||0),0)||0;const corr=Array.isArray(d.corrette)?d.corrette.map(Number):[];
  const conSol=d.tipo!=='sondaggio'&&corr.length>0;
  return '<div class="qz-bars'+(conSol?' con-sol':'')+(anim?' qz-anim':'')+'">'+d.opzioni.map((o,i)=>{const n=+dist[i]||0,pc=tot?Math.round(n*100/tot):0;const g=conSol&&corr.includes(i);
   return '<div class="qz-bar qz-c'+i+(g?' giusta':'')+'"><div class="qz-l">'+L[i]+'</div><div class="qz-tr"><i style="--w:'+pc+'%" data-w="'+pc+'"></i><span>'+esc(o)+(g?'<b class="qz-bar-ok">Giusta</b>':'')+'</span></div><div class="qz-n">'+n+'</div></div>'}).join('')+'</div>'}
 function podio(cl,anim){const top=(cl||[]).filter(x=>x.pos<=3);const by=p=>top.filter(x=>x.pos===p);
  const col=p=>{const xs=by(p);const avs=xs.length?'<div class="qz-pd-avs">'+xs.map(x=>avHtml(x,'qz-av-pd')).join('')+'</div>':'';
   const coppa=p===1&&xs.length?'<img class="qz-coppa" src="img/ricompense/icone/coppa.svg" alt="" aria-hidden="true">':'';
   return '<div class="qz-pd p'+p+'"><div class="qz-pinfo">'+coppa+avs+'<div class="qz-pn">'+(xs.map(x=>esc(x.nome)).join('<br>')||'—')+'</div><div class="qz-pp">'+(xs[0]?xs[0].punteggio+' punti':'')+'</div></div><div class="qz-pb">'+p+'</div></div>'};
  return '<div class="qz-podio'+(anim?' qz-anim':'')+'">'+col(2)+col(1)+col(3)+'</div>'}
 function coriandoli(anim){if(!anim||matchMedia('(prefers-reduced-motion: reduce)').matches)return '';const cs=['#E5484D','#2563EB','#E59500','#10B981','#f2b134','#fff'];let s='<div class="qz-conf" aria-hidden="true">';
  for(let i=0;i<60;i++)s+='<i style="left:'+(Math.random()*100).toFixed(1)+'%;background:'+cs[i%cs.length]+';animation-delay:'+(2.3+Math.random()*1.4).toFixed(2)+'s"></i>';return s+'</div>'}
 function classificaHtml(cl,max){return '<div class="qz-list">'+(cl||[]).slice(0,max||10).map(x=>'<div class="'+(x.io?'io':'')+'"><span class="qz-lr">'+avHtml(x,'qz-av-sm')+'<span>'+x.pos+'. '+esc(x.nome)+'</span></span><span>'+x.punteggio+'</span></div>').join('')+'</div>'}
 async function imgHtml(d){if(!d||!d.immagine)return '';const u=await IMG.url(d.immagine);if(!u)return '';return '<div class="qz-imgbox"><img src="'+esc(u)+'" alt="" class="'+(d.tipo==='immagine_svelamento'?'qz-svela':'')+'"></div>'}
 function secondiRimasti(st){const d=st.domanda;if(!d||!st.aperta_il)return null;const off=V.scadOff||0;const pass=(Date.now()+off-new Date(st.aperta_il).getTime())/1000;return Math.max(0,Math.ceil(d.secondi_guida-pass))}
 function tick(){if(!V||!V.st)return;const st=V.st;if(st.ora&&V.scadOff===undefined){}
  const t=V.el.querySelector('.qz-timer');if(t&&st.domanda){const r=secondiRimasti(st);const p=Math.max(0,Math.min(100,r/st.domanda.secondi_guida*100));t.style.setProperty('--p',p.toFixed(1));t.querySelector('b').textContent=r;t.classList.toggle('fine',r===0);
   const av=V.el.querySelector('.qz-avviso');if(av)av.hidden=!(r===0&&st.stato==='domanda_aperta')}
  const im=V.el.querySelector('img.qz-svela');if(im&&st.domanda){if(st.stato!=='domanda_aperta'){im.style.filter='none';im.style.transform='none'}else{const r=secondiRimasti(st),f=1-r/st.domanda.secondi_guida;im.style.filter='blur('+((1-f)*22).toFixed(1)+'px)';im.style.transform='scale('+(1.6-0.6*f).toFixed(3)+')'}}}
 const timerHtml=()=>'<div class="qz-timer"><div><b>–</b><small>tempo guida</small></div></div>';

 async function disegna(){if(!V||!V.st)return;const st=V.st;V.scadOff=st.ora?new Date(st.ora).getTime()-Date.now():0;V.disegnato=true;
  const ak=st.stato+':'+st.idx+':'+(st.domanda?st.domanda.id:'');const nuovo=V.animKey!==ak;V.animKey=ak;V.nuovoStato=nuovo;
  if(st.stato!=='lobby'&&st.stato!=='bozza'&&V.vistiPart)V.vistiPart.clear();
  if(nuovo&&V.ruolo==='proj'&&V.audioOn){
   if(st.stato==='domanda_aperta')SFX.apri();
   else if(st.stato==='risposta_chiusa')SFX.reveal();
   else if(st.stato==='conclusa')SFX.podio();
   else SFX.stop();
  }
  if(V.ruolo==='play')await disegnaPlay(st);else if(V.ruolo==='proj')await disegnaProj(st);else await disegnaStaff(st);lega();tick()}

 // ---------- v41.34.0: Pin, Stima, Ordinamento, Scommessa, Squadre ----------
 const speciale=d=>!!d&&(d.tipo==='pin'||d.tipo==='stima'||d.tipo==='ordine');
 const haRisposto=d=>!!d&&d.mia_risposta!=null&&!(Array.isArray(d.mia_risposta)&&!d.mia_risposta.length);
 const pct=v=>Math.max(0,Math.min(100,+v||0));
 const fmtN=v=>{const n=+v;return Number.isFinite(n)?n.toLocaleString('it-IT',{maximumFractionDigits:3}):''};
 const unita=d=>d&&d.config&&d.config.unita?' '+esc(d.config.unita):'';
 // segnaposto sull'immagine: coordinate in percentuale (0..100), il raggio è in percentuale di larghezza e altezza
 function pinSegni(d,opt){opt=opt||{};let s='';const c=d.config||{};
  if(opt.soluzione&&c.x!=null&&c.y!=null){const r=+c.raggio||12;s+='<i class="qzpin-r" style="left:'+pct(c.x)+'%;top:'+pct(c.y)+'%;width:'+(2*r)+'%;height:'+(2*r)+'%"></i><i class="qzpin-b" style="left:'+pct(c.x)+'%;top:'+pct(c.y)+'%"></i>'}
  if(opt.giocatori)(d.risposte_giocatori||[]).forEach(p=>{if(p&&p.x!=null&&p.y!=null)s+='<i class="qzpin-g" style="left:'+pct(p.x)+'%;top:'+pct(p.y)+'%"></i>'});
  if(opt.mio&&opt.mio.x!=null)s+='<i class="qzpin-mio" style="left:'+pct(opt.mio.x)+'%;top:'+pct(opt.mio.y)+'%"></i>';
  return s}
 async function pinHtml(d,opt){opt=opt||{};if(!d||!d.immagine)return '<div class="qz-msg">Immagine non disponibile.</div>';const u=await IMG.url(d.immagine);if(!u)return '<div class="qz-msg">Immagine non disponibile.</div>';
  return '<div class="qz-imgbox"><div class="qzpin'+(opt.tocca?' tocca':'')+'"'+(opt.tocca?' data-pin role="button" aria-label="Tocca l\'immagine per mettere il pin"':'')+'><img src="'+esc(u)+'" alt="">'+pinSegni(d,opt)+'</div></div>'}
 function legaPin(box,d,dopo){const w=box.querySelector('[data-pin]');if(!w)return;w.onclick=ev=>{const im=w.querySelector('img');const r=im.getBoundingClientRect();if(!r.width||!r.height)return;
   const x=Math.round(pct((ev.clientX-r.left)/r.width*100)*100)/100,y=Math.round(pct((ev.clientY-r.top)/r.height*100)*100)/100;dopo(x,y,w)}}
 function segnaPin(w,x,y){w.querySelectorAll('.qzpin-mio').forEach(e=>e.remove());const i=document.createElement('i');i.className='qzpin-mio';i.style.left=x+'%';i.style.top=y+'%';w.append(i)}
 function stimaVal(d,v){const c=d.config||{};const mn=+c.min||0,mx=c.max!=null?+c.max:100,st=+c.step||1;let x=v==null?mn:Math.max(mn,Math.min(mx,+v));
  x=mn+Math.round((x-mn)/st)*st;x=Math.max(mn,Math.min(mx,x));return +x.toFixed(6)}
 function stimaHtml(d,v,dis){const c=d.config||{};const mn=+c.min||0,mx=c.max!=null?+c.max:100,st=+c.step||1;v=stimaVal(d,v);const dieci=mx-mn>=50;const D=dis?' disabled':'';
  // v41.34.2: numero editabile, slider a tutta larghezza su una riga sua, pulsanti −/+ compatti (con −10/+10 se l'intervallo è ampio)
  return '<div class="qz-stima"><div class="qz-stima-v"><input type="number" inputmode="decimal" data-stn min="'+mn+'" max="'+mx+'" step="'+st+'" value="'+v+'" aria-label="Scrivi il valore"'+D+'>'+
   (unita(d)?'<span class="qz-stima-u">'+unita(d).trim()+'</span>':'')+'</div>'+
   '<input type="range" class="qz-stima-sl" data-str min="'+mn+'" max="'+mx+'" step="'+st+'" value="'+v+'" aria-label="Valore"'+D+'>'+
   '<div class="qz-stima-mm"><span>'+fmtN(mn)+unita(d)+'</span><span>'+fmtN(mx)+unita(d)+'</span></div>'+
   (dis?'':'<div class="qz-stima-btns">'+(dieci?'<button type="button" class="qz-btn sec qz-pm qz-pm10" data-stm10 aria-label="Diminuisci di 10">−10</button>':'')+
    '<button type="button" class="qz-btn sec qz-pm" data-stm aria-label="Diminuisci">−</button>'+
    '<button type="button" class="qz-btn sec qz-pm" data-stp aria-label="Aumenta">+</button>'+(dieci?'<button type="button" class="qz-btn sec qz-pm qz-pm10" data-stp10 aria-label="Aumenta di 10">+10</button>':'')+'</div>')+'</div>'}
 function legaStima(box,d,get,set){const sl=box.querySelector('[data-str]');if(!sl)return;const inp=box.querySelector('[data-stn]');const c=d.config||{};const st=+c.step||1;
  const mostra=(v,daInput)=>{const b=box.querySelector('[data-stv]');if(b)b.textContent=fmtN(v);sl.value=v;if(inp&&!daInput)inp.value=v};
  sl.oninput=()=>{const v=stimaVal(d,sl.value);set(v);mostra(v)};
  if(inp){inp.oninput=()=>{const n=Number(String(inp.value).replace(',','.'));if(inp.value.trim()===''||!Number.isFinite(n))return;const v=stimaVal(d,n);set(v);mostra(v,true)};
   inp.onchange=inp.onblur=()=>{const v=stimaVal(d,get());set(v);mostra(v)}}
  const mv=k=>{const v=stimaVal(d,get()+st*k);set(v);mostra(v)};
  // pressione prolungata: dopo un attimo il valore scorre da solo, sempre più veloce
  const tieni=(b,k)=>{if(!b)return;let t=null,iv=null,n=0,tenuto=false;
   const stop=()=>{clearTimeout(t);clearInterval(iv);t=iv=null};
   b.addEventListener('pointerdown',ev=>{if(b.disabled||ev.button>0)return;tenuto=false;n=0;stop();
    t=setTimeout(()=>{tenuto=true;const passo=()=>{mv(k);n++;if(n===8||n===20){clearInterval(iv);iv=setInterval(passo,n>=20?40:80)}};iv=setInterval(passo,110)},380)});
   ['pointerup','pointerleave','pointercancel','blur'].forEach(e=>b.addEventListener(e,stop));
   b.onclick=ev=>{if(tenuto){tenuto=false;ev.preventDefault();return}mv(k)};
   b.addEventListener('contextmenu',ev=>{if(tenuto)ev.preventDefault()})};
  tieni(box.querySelector('[data-stm]'),-1);tieni(box.querySelector('[data-stp]'),1);
  tieni(box.querySelector('[data-stm10]'),-10);tieni(box.querySelector('[data-stp10]'),10)}
 // lista da ordinare: voci = [{k, testo}], ord = posizioni mostrate nell'ordine scelto dal giocatore
 function ordineHtml(voci,ord,dis){return '<ol class="qz-ord">'+ord.map((k,pos)=>{const v=voci[k]||{};return '<li class="qz-ordi qz-c'+(pos%4)+'"><span class="qz-ordn">'+(pos+1)+'</span><span class="qz-t">'+esc(v.testo)+'</span>'+
   (dis?'':'<span class="qz-ordb"><button type="button" data-osu="'+pos+'" aria-label="Sposta su"'+(pos===0?' disabled':'')+'>Su</button><button type="button" data-ogiu="'+pos+'" aria-label="Sposta giù"'+(pos===ord.length-1?' disabled':'')+'>Giù</button></span>')+'</li>'}).join('')+'</ol>'}
 function legaOrdine(box,ord,ridisegna){box.querySelectorAll('[data-osu],[data-ogiu]').forEach(b=>b.onclick=()=>{const su=b.dataset.osu!=null;const p=+(su?b.dataset.osu:b.dataset.ogiu);const q=su?p-1:p+1;if(q<0||q>=ord.length)return;
   const t=ord[p];ord[p]=ord[q];ord[q]=t;ridisegna()})}
 function ordineGiustoHtml(d){const corr=Array.isArray(d.corrette)?d.corrette.map(Number):(d.opzioni||[]).map((_,i)=>i);
  return '<div class="qz-center"><b>Ordine giusto</b></div><ol class="qz-ord ris">'+corr.map((k,pos)=>'<li class="qz-ordi qz-c'+(pos%4)+'"><span class="qz-ordn">'+(pos+1)+'</span><span class="qz-t">'+esc((d.opzioni||[])[k])+'</span></li>').join('')+'</ol>'+
   (d.n_esatte!=null?'<p class="qz-center">'+d.n_esatte+' '+(d.n_esatte===1?'risposta':'risposte')+' con l\'ordine esatto</p>':'')}
 function stimaRisHtml(d){const c=d.config||{};const vals=(d.risposte_giocatori||[]).map(p=>p&&p.valore).filter(v=>v!=null).map(Number).sort((a,b)=>a-b);
  const mn=+c.min,mx=+c.max;const pos=v=>mx>mn?pct((v-mn)/(mx-mn)*100):50;
  return '<div class="qz-center">Valore esatto: <b class="qz-esatto">'+fmtN(c.valore_esatto)+unita(d)+'</b>'+(+c.tolleranza>0?' <span class="qz-muted">(tolleranza ±'+fmtN(c.tolleranza)+')</span>':'')+'</div>'+
   '<div class="qz-stima-ris"><span class="qz-stima-asse"></span>'+(c.valore_esatto!=null&&+c.tolleranza>0?'<i class="qz-stima-tol" style="left:'+pos(+c.valore_esatto-+c.tolleranza)+'%;width:'+(pos(+c.valore_esatto+ +c.tolleranza)-pos(+c.valore_esatto-+c.tolleranza))+'%"></i>':'')+
   (c.valore_esatto!=null?'<i class="qz-stima-ok" style="left:'+pos(c.valore_esatto)+'%"></i>':'')+vals.map(v=>'<i class="qz-stima-p" style="left:'+pos(v)+'%"></i>').join('')+'</div>'+
   '<div class="qz-stima-mm"><span>'+fmtN(mn)+unita(d)+'</span><span>'+vals.length+' '+(vals.length===1?'stima':'stime')+'</span><span>'+fmtN(mx)+unita(d)+'</span></div>'}
 const SC=[['basso','Prudente','0,5×'],['normale','Normale','1×'],['alto','Alto','2×']];
 function scommessaHtml(d,sc){if(!d||!d.scommessa||d.tipo==='sondaggio')return '';return '<div class="qz-scomm" role="group" aria-label="Scommessa"><span class="qz-muted">Scommessa:</span>'+
  SC.map(([k,n,m])=>'<button type="button" class="qz-scb'+((sc||'normale')===k?' on':'')+'" data-sc="'+k+'" aria-pressed="'+((sc||'normale')===k)+'">'+n+' <small>'+m+'</small></button>').join('')+'</div>'+scommessaNotaHtml(sc)}
 function legaScommessa(box,get,set){box.querySelectorAll('[data-sc]').forEach(b=>b.onclick=()=>{set(b.dataset.sc);box.querySelectorAll('[data-sc]').forEach(x=>{const on=x.dataset.sc===b.dataset.sc;x.classList.toggle('on',on);x.setAttribute('aria-pressed',on)});
   const nt=box.querySelector('[data-sc-nota]');if(nt)nt.textContent=SC_TESTO[b.dataset.sc]||SC_TESTO.normale})}
 function mescolaVista(d){const a=d.opzioni.map((_,k)=>k);let h=0;for(const ch of String(d.id))h=(h*31+ch.charCodeAt(0))>>>0;for(let i=a.length-1;i>0;i--){h=(h*1103515245+12345)>>>0;const j=h%(i+1);const x=a[i];a[i]=a[j];a[j]=x}
  if(a.length>1&&a.every((k,i)=>k===i))a.reverse();return a}
 // contenuto della domanda aperta per Pin, Stima e Ordinamento (telefono)
 async function specialePlay(st,d){const risp=haRisposto(d);let b='';
  if(d.tipo==='pin'){const mio=risp&&d.mia_risposta&&!Array.isArray(d.mia_risposta)?d.mia_risposta:(V.pinD===d.id?V.pin:null);
   b+=await pinHtml(d,{tocca:!risp,mio});if(!risp)b+='<p class="qz-center qz-muted">'+(mio?'Pin messo: puoi toccare di nuovo per spostarlo.':'Tocca l\'immagine per mettere il pin.')+'</p><button class="qz-btn" data-qz-inv'+(mio?'':' disabled')+'>Invia il pin</button>'}
  else if(d.tipo==='stima'){const v=risp&&d.mia_risposta&&d.mia_risposta.valore!=null?d.mia_risposta.valore:(V.stimaD===d.id?V.stima:null);
   b+=stimaHtml(d,v,risp);if(!risp)b+='<button class="qz-btn" data-qz-inv>Invia la stima</button>'}
  else if(d.tipo==='ordine'){if(V.ordD!==d.id){V.ordD=d.id;V.ord=d.opzioni.map((_,k)=>k)}
   // a domanda aperta gli elementi arrivano già mescolati e rinumerati: si mandano le posizioni mostrate
   b+=ordineHtml(d.opzioni.map((t,k)=>({k,testo:t})),risp?d.opzioni.map((_,k)=>k):V.ord,true&&risp);if(!risp)b+='<button class="qz-btn" data-qz-inv>Invia l\'ordine</button>'}
  return b}
 function legaSpecialePlay(d){const box=V.el;
  if(d.tipo==='pin')legaPin(box,d,(x,y,w)=>{V.pinD=d.id;V.pin={x,y};segnaPin(w,x,y);const b=box.querySelector('[data-qz-inv]');if(b)b.disabled=false});
  if(d.tipo==='stima'){if(V.stimaD!==d.id){V.stimaD=d.id;V.stima=stimaVal(d,null)}legaStima(box,d,()=>V.stima,v=>{V.stima=v})}
  if(d.tipo==='ordine')legaOrdine(box,V.ord,()=>disegna());
  const inv=box.querySelector('[data-qz-inv]');if(inv)inv.onclick=()=>{
   if(d.tipo==='pin'){if(V.pinD!==d.id||!V.pin)return;rispondi(d.id,{x:V.pin.x,y:V.pin.y})}
   else if(d.tipo==='stima')rispondi(d.id,{valore:stimaVal(d,V.stimaD===d.id?V.stima:null)});
   else rispondi(d.id,V.ord.slice())}}
 async function specialeProjAperta(d){if(d.tipo==='pin')return (await pinHtml(d,{}))+'<p class="qz-center qz-muted">Tocca l\'immagine sul telefono per mettere il pin</p>';
  if(d.tipo==='stima'){const c=d.config||{};return '<p class="qz-center">Scegli un valore tra <b>'+fmtN(c.min)+unita(d)+'</b> e <b>'+fmtN(c.max)+unita(d)+'</b> sul telefono</p>'}
  return '<ul class="qz-ord ris mescolati">'+mescolaVista(d).map(k=>'<li class="qz-ordi"><span class="qz-t">'+esc(d.opzioni[k])+'</span></li>').join('')+'</ul><p class="qz-center qz-muted">Metti gli elementi nell\'ordine giusto sul telefono</p>'}
 async function specialeRisultati(d,mio){if(d.tipo==='pin')return (await pinHtml(d,{soluzione:true,giocatori:true,mio:mio&&!Array.isArray(mio)?mio:null}))+'<p class="qz-center qz-muted"><i class="qzpin-lg b"></i> bersaglio e raggio · <i class="qzpin-lg g"></i> pin dei giocatori'+(mio&&!Array.isArray(mio)?' · <i class="qzpin-lg m"></i> il tuo pin':'')+'</p>';
  if(d.tipo==='stima')return stimaRisHtml(d);
  return ordineGiustoHtml(d)}
 function posPillHtml(st){if(!st||!st.mia_posizione)return '';
  if(st.mia_posizione===1)return '<div class="qz-pos-pill">Sei <b>1°</b> in testa!</div>';
  if(st.posto_sopra!=null&&st.distanza_sopra>0)return '<div class="qz-pos-pill">Sei <b>'+st.mia_posizione+'°</b> · −'+st.distanza_sopra+' pt dal '+st.posto_sopra+'°</div>';
  if(st.posto_sopra!=null)return '<div class="qz-pos-pill">Sei <b>'+st.mia_posizione+'°</b> · stessi punti del '+st.posto_sopra+'°</div>';
  return '<div class="qz-pos-pill">Sei <b>'+st.mia_posizione+'°</b></div>'}
 function esitoHtml(d,st,anim){const mia=haRisposto(d);const pts=+d.miei_punti||0;const pos=posPillHtml(st);
  if(d.tipo==='sondaggio')return '<div class="qz-fb"><div class="qz-msg">Grazie per il voto!</div>'+pos+'</div>';
  const popCls='qz-pts-pop '+(pts>0?'ok':'ko')+(anim?' qz-anim':'');
  const popTxt=(pts>0?'+'+pts:pts<0?'−'+Math.abs(pts):'0')+' pt';
  if(!mia)return '<div class="qz-fb"><div class="'+popCls+'">0 pt</div><div class="qz-msg ko">Non hai risposto in tempo.</div>'+pos+'</div>';
  if(d.mia_corretta)return '<div class="qz-fb"><div class="'+popCls+'">'+popTxt+'</div><div class="qz-msg ok">Risposta giusta!</div>'+pos+'</div>';
  if(pts>0)return '<div class="qz-fb"><div class="'+popCls+'">'+popTxt+'</div><div class="qz-msg ok">Risposta parziale: +'+pts+' punti</div>'+pos+'</div>';
  return '<div class="qz-fb"><div class="'+popCls+'">'+popTxt+'</div><div class="qz-msg ko">Risposta sbagliata'+(pts<0?' ('+popTxt+')':'')+'.</div>'+pos+'</div>'}

 // ---------- v41.36.0: Modalità Forzieri & Carte Imprevisto ----------
 const FZ_NOTA='<p class="qz-fz-nota"><b>Solo per la serata:</b> i bonus dei forzieri valgono solo per la classifica della serata · l\x27EXP resta sulle risposte giuste.</p>';
 function fzSvgChiuso(){return '<svg class="qz-fz-svg" viewBox="0 0 120 100" aria-hidden="true"><path d="M14 40c0-20 20-30 46-30s46 10 46 30v6H14z" fill="#1b2f5e" stroke="#f2b134" stroke-width="3"/><rect x="12" y="44" width="96" height="48" rx="6" fill="#14254a" stroke="#f2b134" stroke-width="3"/><rect x="22" y="44" width="8" height="48" fill="#f2b134" opacity=".8"/><rect x="90" y="44" width="8" height="48" fill="#f2b134" opacity=".8"/><rect x="52" y="36" width="16" height="22" rx="3" fill="#f2b134"/><circle cx="60" cy="45" r="3.5" fill="#14254a"/><path d="M60 48v5" stroke="#14254a" stroke-width="3"/></svg>'}
 function fzBadgeEff(f){if(!f)return{cls:'gold',lbl:'',short:''};
  if(f.effetto==='bonus_250')return{cls:'gold',lbl:'+'+(f.punti_delta||250)+' pt',short:'+'+(f.punti_delta||250)};
  if(f.effetto==='moltiplicatore')return f.punti_delta>0?{cls:'gold',lbl:'+'+f.punti_delta+' pt',short:'+'+f.punti_delta}:{cls:'blue',lbl:'×1,5 prossima',short:'×1,5'};
  if(f.effetto==='scudo')return f.punti_delta>0?{cls:'gold',lbl:'+'+f.punti_delta+' pt',short:'+'+f.punti_delta}:{cls:'shield',lbl:'Scudo',short:'Scudo'};
  if(f.effetto==='regalo')return{cls:'imp',lbl:f.bersaglio_nome?'Imprevisto: regala +100 a '+f.bersaglio_nome:'Imprevisto: +100 pt',short:'+100'};
  if(f.effetto==='scambio')return f.bloccato_da_scudo?{cls:'imp',lbl:'Scambio bloccato da Scudo',short:'Blocc.'}:{cls:'imp',lbl:f.punti_delta>0?'Scambio: +'+f.punti_delta+' pt':'Scambio del round',short:f.punti_delta>0?'+'+f.punti_delta:'Scamb.'};
  return{cls:'gold',lbl:esc(f.effetto||''),short:'+'}}
 function fzSvgAperto(shortTxt){return '<svg class="qz-fz-svg" viewBox="0 0 120 100" aria-hidden="true"><ellipse cx="60" cy="50" rx="52" ry="40" fill="#ffd76a" opacity=".26"/><path d="M14 44c0-22 20-34 46-34s46 12 46 34z" fill="#8a5a22" stroke="#f2b134" stroke-width="3"/><rect x="12" y="46" width="96" height="46" rx="6" fill="#6b4318" stroke="#f2b134" stroke-width="3"/><rect x="12" y="46" width="96" height="10" fill="#f2b134" opacity=".55"/><circle cx="60" cy="66" r="19" fill="#f2b134"/><text x="60" y="72" text-anchor="middle" font-size="14" font-weight="900" fill="#14254a">'+esc(shortTxt)+'</text></svg>'}
 function statoForzieriBadgeHtml(st){if(!st||st.modalita_gioco!=='forzieri')return '';let s='';
  if(+st.moltiplicatore_prossima>1)s+='<span class="qz-tag qz-fx-blue">×1,5 attivo</span>';
  if(st.scudo_attivo)s+='<span class="qz-tag qz-fx-shield">Scudo attivo</span>';
  return s?'<div class="qz-fz-stato">'+s+'</div>':''}
 function forzieriPlayHtml(st){if(!st||st.modalita_gioco!=='forzieri'||!st.domanda||st.domanda.tipo==='sondaggio')return '';
  const mf=st.mio_forziere;const fk=st.id+':'+st.idx;
  if(mf){const ef=fzBadgeEff(mf);const animOpen=V&&V.fzJustOpened===fk;
   return '<div class="qz-fz-box"><div class="qz-fz-head"><b>Forziere aperto!</b></div><div class="qz-fz-cards">'+
    [1,2,3].map(n=>{const scelto=+mf.scelta===n;
     if(scelto)return '<div class="qz-fz-card open '+ef.cls+(animOpen?' qz-anim':'')+'">'+fzSvgAperto(ef.short)+'<div><div class="qz-fz-big">'+esc(ef.lbl)+'</div><div class="qz-fz-sub">'+esc(mf.dettaglio||'')+'</div></div></div>';
     return '<div class="qz-fz-card dim">'+fzSvgChiuso()+'<div><div class="qz-fz-lbl">Forziere '+n+'</div><small>Non scelto</small></div></div>'}).join('')+
    '</div>'+statoForzieriBadgeHtml(st)+statoTorreBadgeHtml(st)+FZ_NOTA+'</div>'}
  if(!st.puo_aprire_forziere)return '<div class="qz-fz-box">'+statoForzieriBadgeHtml(st)+FZ_NOTA+'</div>';
  const rem=V&&V.fzKey===fk?Math.max(0,Math.ceil((V.fzScad-Date.now())/1000)):7;
  const pc=V&&V.fzKey===fk?Math.max(0,Math.min(100,((V.fzScad-Date.now())/7000)*100)):100;
  return '<div class="qz-fz-box" data-fz-box><div class="qz-fz-head"><b>Scegli un forziere</b><span>Uno solo: dentro c\x27è un premio o un imprevisto</span></div>'+
   '<div class="qz-fz-trow"><span>Tempo</span><div class="qz-fz-bar"><i data-fz-bar style="width:'+pc.toFixed(1)+'%"></i></div><b data-fz-sec>'+rem+' s</b></div>'+
   '<div class="qz-fz-cards">'+[1,2,3].map(n=>'<button type="button" class="qz-fz-card" data-fz-n="'+n+'">'+fzSvgChiuso()+'<div><div class="qz-fz-lbl">Forziere '+n+'</div><small>Tocca per aprirlo</small></div></button>').join('')+'</div>'+FZ_NOTA+'</div>'}
 function forzieriProjHtml(st){if(!st||st.modalita_gioco!=='forzieri'||!st.domanda||st.domanda.tipo==='sondaggio')return '';
  const lista=st.forzieri_aperti||[];const tot=+st.n_aventi_diritto_forziere||0;
  return '<div class="qz-fz-proj"><div class="qz-fz-phead"><b>Forzieri aperti in sala</b><span class="qz-tag qz-tag-forz">'+lista.length+' / '+tot+' aperti</span></div>'+
   (lista.length?'<div class="qz-fz-feed">'+lista.slice(0,12).map(f=>{const ef=fzBadgeEff(f);
     return '<div class="qz-fz-row'+(f.io?' io':'')+'">'+avatarImg(f.avatar,f.nome,'qz-av-sm')+'<span class="qz-fz-nm">'+esc(f.nome)+'</span><span class="qz-fz-fx '+ef.cls+'">'+esc(ef.lbl)+'</span></div>'}).join('')+'</div>'
    :'<p class="qz-muted qz-center" style="margin:6px 0">In attesa che chi ha risposto bene apra il proprio forziere sul telefono…</p>')+
   FZ_NOTA+'</div>'}
 async function apriForziere(n){if(!V||V.fzBusy)return;const v=V;v.fzBusy=true;clearInterval(v.fzTimer);v.fzTimer=null;
  v.el.querySelectorAll('[data-fz-n]').forEach(b=>b.disabled=true);
  try{const res=await rpc('quiz_forziere_apri',{p_sessione:v.sid,p_scelta:n});
   if(V!==v)return;v.fzJustOpened=v.st?(v.st.id+':'+v.st.idx):null;v.ultimo=null;await aggiorna();void res}
  catch(e){if(V===v){err(e);v.el.querySelectorAll('[data-fz-n]').forEach(b=>b.disabled=false)}}
  finally{if(V===v)v.fzBusy=false}}
 function legaForzieriPlay(st){if(!V)return;
  if(!st||st.modalita_gioco!=='forzieri'||st.stato!=='risposta_chiusa'||!st.puo_aprire_forziere){
   clearInterval(V.fzTimer);V.fzTimer=null;if(!st||st.stato!=='risposta_chiusa'){V.fzKey=null;V.fzJustOpened=null}return}
  const fk=st.id+':'+st.idx;
  if(V.fzKey!==fk){V.fzKey=fk;V.fzScad=Date.now()+7000;V.fzBusy=false}
  V.el.querySelectorAll('[data-fz-n]').forEach(b=>b.onclick=()=>apriForziere(+b.dataset.fzN));
  clearInterval(V.fzTimer);
  const v=V;
  const aggTimer=()=>{if(V!==v||!v.st||v.st.stato!=='risposta_chiusa'||!v.st.puo_aprire_forziere){clearInterval(v.fzTimer);v.fzTimer=null;return}
   const ms=Math.max(0,v.fzScad-Date.now());
   const bar=v.el.querySelector('[data-fz-bar]');if(bar)bar.style.width=(ms/70).toFixed(1)+'%';
   const sec=v.el.querySelector('[data-fz-sec]');if(sec)sec.textContent=Math.ceil(ms/1000)+' s';
   if(ms<=0&&!v.fzBusy){clearInterval(v.fzTimer);v.fzTimer=null;apriForziere(1+Math.floor(Math.random()*3))}};
  aggTimer();v.fzTimer=setInterval(aggTimer,200)}


 // ---------- v41.37.0: Modalità Torre di Scatole ----------
 const TR_NOTA='<p class="qz-fz-nota"><b>Solo per la serata:</b> scatole e Carte Bonus valgono solo per la classifica della serata · l\x27EXP resta sulle risposte giuste.</p>';
 const TR_COLS=['#E5484D','#f2b134','#2563EB','#10B981','#E59500','#7c4dbe','#2a9d8f','#e76f51'];
 const TR_CARTE=[
  {id:'x2',tit:'Scatola Gigante ×2',desc:'La prossima risposta giusta vale 2 scatole'},
  {id:'scudo',tit:'Scudo anti-crollo',desc:'Blocca il prossimo crollo o un furto (non cumulabile)'},
  {id:'ruba',tit:'Ruba 1 scatola',desc:'Sottrae 1 scatola al 1° in classifica (o al 2° se sei già 1°)'}
 ];
 function trScudoSvg(){return '<svg class="qz-tr-sh" viewBox="0 0 24 28" aria-hidden="true"><path d="M12 1.5l9.5 3.4v8.2c0 6-4 10.8-9.5 13.4C6.5 23.9 2.5 19.1 2.5 13.1V4.9z" fill="#ffd76a" stroke="#8a5a10" stroke-width="1.6"/><path d="M7.5 13.5l3.2 3.2 6-6.4" fill="none" stroke="#14254a" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></svg>'}
 function statoTorreBadgeHtml(st){if(!st||st.modalita_gioco!=='torre')return '';
  let s='<span class="qz-tag qz-tag-torre">'+(+st.mie_scatole||0)+' '+(+st.mie_scatole===1?'scatola':'scatole')+'</span>';
  if(+st.mia_serie_torre>0)s+='<span class="qz-tag qz-fx-blue">Serie '+st.mia_serie_torre+'/2</span>';
  if(st.mio_x2_torre)s+='<span class="qz-tag qz-fx-gold">×2 pronto</span>';
  if(st.scudo_attivo)s+='<span class="qz-tag qz-fx-shield">Scudo attivo</span>';
  return '<div class="qz-fz-stato">'+s+'</div>'}
 function torrePlayHtml(st){if(!st||st.modalita_gioco!=='torre'||!st.domanda||st.domanda.tipo==='sondaggio')return '';
  const mc=st.mia_carta_torre;const tk=st.id+':'+st.idx;
  const ev=st.mio_torre_evento||'';const d=+st.mio_torre_delta||0;
  const evHtml=ev==='scudo'?'<div class="qz-msg ok">Lo Scudo anti-crollo ha salvato la tua torre!</div>'
   :d>0?'<div class="qz-msg ok">+'+d+' '+(d===1?'scatola':'scatole')+' sulla tua torre (totale: '+(+st.mie_scatole||0)+')</div>'
   :d<0?'<div class="qz-msg ko">−'+Math.abs(d)+' scatola dalla tua torre (totale: '+(+st.mie_scatole||0)+')</div>':'';
  if(mc&&mc.carta){
   const lbl=mc.carta==='x2'?'Scatola Gigante ×2':mc.carta==='scudo'?'Scudo anti-crollo':'Ruba 1 scatola';
   return '<div class="qz-fz-box">'+evHtml+'<div class="qz-fz-head"><b>Carta Bonus giocata'+(mc.auto_scelta?' (automatica)':'')+'</b></div>'+
    '<div class="qz-fz-res gold"><b>'+esc(lbl)+'</b><span>'+esc(mc.dettaglio||'')+'</span></div>'+statoTorreBadgeHtml(st)+TR_NOTA+'</div>'}
  if(!st.puo_scegliere_carta_torre)return '<div class="qz-fz-box">'+evHtml+statoTorreBadgeHtml(st)+TR_NOTA+'</div>';
  const rem=V&&V.trKey===tk?Math.max(0,Math.ceil((V.trScad-Date.now())/1000)):8;
  const pc=V&&V.trKey===tk?Math.max(0,Math.min(100,((V.trScad-Date.now())/8000)*100)):100;
  return '<div class="qz-fz-box" data-tr-box>'+evHtml+'<div class="qz-fz-head"><b>Carta Bonus sbloccata!</b><span>'+(mc&&mc.soggetto_tipo==='squadra'?'Scegli tu per la squadra (1 di 3 carte scoperte)':'2 giuste di fila: scegli 1 di 3 carte scoperte')+'</span></div>'+
   '<div class="qz-fz-trow"><span>Tempo</span><div class="qz-fz-bar"><i data-tr-bar style="width:'+pc.toFixed(1)+'%"></i></div><b data-tr-sec>'+rem+' s</b></div>'+
   '<div class="qz-tr-cards">'+TR_CARTE.map(cc=>'<button type="button" class="qz-tr-card" data-tr-c="'+cc.id+'"><b>'+esc(cc.tit)+'</b><small>'+esc(cc.desc)+(cc.id==='scudo'&&st.scudo_attivo?' (già attivo)':'')+'</small></button>').join('')+'</div>'+TR_NOTA+'</div>'}
 async function scegliCartaTorre(carta){if(!V||V.trBusy)return;const v=V;v.trBusy=true;clearInterval(v.trTimer);v.trTimer=null;
  v.el.querySelectorAll('[data-tr-c]').forEach(b=>b.disabled=true);
  try{await rpc('quiz_torre_carta_scegli',{p_sessione:v.sid,p_carta:carta||null});
   if(V!==v)return;v.ultimo=null;await aggiorna()}
  catch(e){if(V===v){err(e);v.el.querySelectorAll('[data-tr-c]').forEach(b=>b.disabled=false)}}
  finally{if(V===v)v.trBusy=false}}
 function legaTorrePlay(st){if(!V)return;
  if(!st||st.modalita_gioco!=='torre'||st.stato!=='risposta_chiusa'||!st.puo_scegliere_carta_torre){
   clearInterval(V.trTimer);V.trTimer=null;if(!st||st.stato!=='risposta_chiusa')V.trKey=null;return}
  const tk=st.id+':'+st.idx;
  if(V.trKey!==tk){V.trKey=tk;V.trScad=Date.now()+8000;V.trBusy=false}
  V.el.querySelectorAll('[data-tr-c]').forEach(b=>b.onclick=()=>scegliCartaTorre(b.dataset.trC));
  clearInterval(V.trTimer);const v=V;
  const agg=()=>{if(V!==v||!v.st||v.st.stato!=='risposta_chiusa'||!v.st.puo_scegliere_carta_torre){clearInterval(v.trTimer);v.trTimer=null;return}
   const ms=Math.max(0,v.trScad-Date.now());
   const bar=v.el.querySelector('[data-tr-bar]');if(bar)bar.style.width=(ms/80).toFixed(1)+'%';
   const sec=v.el.querySelector('[data-tr-sec]');if(sec)sec.textContent=Math.ceil(ms/1000)+' s';
   if(ms<=0&&!v.trBusy){clearInterval(v.trTimer);v.trTimer=null;scegliCartaTorre(null)}};
  agg();v.trTimer=setInterval(agg,200)}
 function torreProjHtml(st,anim){if(!st||st.modalita_gioco!=='torre')return '';
  const sq=!!st.modalita_squadre;
  const lista=sq?(st.classifica_squadre||[]):(st.classifica||[]).slice(0,8);
  const maxSc=Math.max(1,...lista.map(x=>+x.scatole||0));
  const visMax=Math.min(10,Math.max(5,maxSc));
  const carte=st.torre_carte_round||[];
  const cols=lista.map((x,idx)=>{
   const sc=+x.scatole||0;const vis=Math.min(sc,visMax);
   const d=sq?(+x.ultimo_delta||0):(+x.torre_ultimo_delta||0);
   const ev=sq?(x.ultimo_evento||''):(x.torre_ultimo_evento||'');
   const x2=sq?!!x.x2_attivo:!!x.torre_x2;
   const sh=!!x.scudo_attivo;
   const bdg=ev==='scudo'?'<div class="qz-tr-bdg gold'+(anim?' qz-anim':'')+'">Scudo!</div>'
    :d>=2?'<div class="qz-tr-bdg gold'+(anim?' qz-anim':'')+'">+'+d+' ×2!</div>'
    :d===1?'<div class="qz-tr-bdg ok'+(anim?' qz-anim':'')+'">+1</div>'
    :d<0?'<div class="qz-tr-bdg red'+(anim?' qz-anim':'')+'">−'+Math.abs(d)+' scatola</div>'
    :x2?'<div class="qz-tr-bdg gold">×2 pronto</div>':'<div class="qz-tr-bdg ghost">·</div>';
   const boxes=[];
   for(let i=0;i<vis;i++){const bc=sq?coloreSq(x.colore):TR_COLS[(idx+i)%TR_COLS.length];boxes.push('<div class="qz-tr-box" style="--bc:'+bc+'"><span></span></div>')}
   const extra=sc>vis?'<div class="qz-tr-extra">+'+(sc-vis)+'</div>':'';
   const topVis=sq?'<div class="qz-tr-sqdot" style="background:'+coloreSq(x.colore)+'">'+esc((x.nome||'S').slice(0,2).toUpperCase())+'</div>':avHtml(x,'qz-tr-av');
   return '<div class="qz-tr-col">'+bdg+'<div class="qz-tr-topper"><div class="qz-tr-avw">'+topVis+(sh?trScudoSvg():'')+'</div><div class="qz-tr-nm">'+esc(x.nome)+'</div><div class="qz-tr-sc">'+sc+' '+(sc===1?'scatola':'scatole')+'</div></div><div class="qz-tr-stack">'+boxes.join('')+extra+'</div><div class="qz-tr-base">'+x.pos+'°</div></div>'});
  const feed=carte.length?'<div class="qz-fz-feed" style="margin-top:8px">'+carte.slice(0,8).map(c=>'<div class="qz-fz-row">'+avHtml(c,'qz-av-sm')+'<span class="qz-fz-nm">'+esc(c.nome)+'</span><span class="qz-fz-fx gold">'+esc(c.dettaglio||c.carta)+'</span></div>').join('')+'</div>':'';
  return '<div class="qz-tr-proj"><div class="qz-fz-phead"><b>Torre di Scatole'+(sq?' · Squadre':' · Top '+lista.length)+'</b><span class="qz-tag qz-tag-torre">Vince chi ha più scatole</span></div>'+
   '<div class="qz-tr-arena">'+(cols.join('')||'<p class="qz-muted">Nessun partecipante.</p>')+'</div><div class="qz-tr-floor"></div>'+feed+TR_NOTA+'</div>'}


 // ---------- v41.38.0: Modalità Copertina Misteriosa (100% competitiva) ----------
 const COP_NOTA='<p class="qz-fz-nota"><b>Solo per la serata:</b> i punti della Copertina Misteriosa valgono solo per la classifica della serata · l\x27EXP resta sulle risposte giuste.</p>';
 function copStaffHtml(st){if(!st||st.modalita_gioco!=='copertina'||(st.stato!=='bozza'&&st.stato!=='lobby'))return '';
  const cp=st.copertina||{};
  const ed=V.copEdit||{img:cp.immagine||'',dom:cp.domanda||'Qual è il gioco misterioso?',ops:(cp.opzioni&&cp.opzioni.length===4?cp.opzioni:['','','','']),corr:cp.corretta!=null?+cp.corretta:0};
  return '<div class="qz-cop-cfg" data-copbox><b>Configura la Copertina Misteriosa</b>'+
   '<p class="qz-muted" style="margin:4px 0 8px;font-size:13px">Immagine segreta (bucket privato, mai esposta ai telefoni) + 4 opzioni A/B/C/D. Si scoprono 2 tessere dopo ogni domanda.</p>'+
   '<div class="qz-cop-row"><input type="file" accept="image/jpeg,image/png,image/webp" data-cop-file aria-label="Carica immagine copertina"><span class="qz-tag'+(ed.img?'':' qz-tag-warn')+'" data-cop-st>'+(ed.img?'Immagine pronta':'Manca immagine')+'</span></div>'+
   '<input type="text" maxlength="140" value="'+esc(ed.dom)+'" data-cop-inp="dom" placeholder="Qual è il gioco misterioso?" aria-label="Domanda finale">'+
   '<div class="qz-cop-ops">'+[0,1,2,3].map(i=>'<label class="qz-cop-op"><input type="radio" name="qzcopcorr" value="'+i+'"'+(ed.corr===i?' checked':'')+'><b>'+L[i]+'</b><input type="text" maxlength="80" value="'+esc(ed.ops[i]||'')+'" data-cop-inp="o'+i+'" placeholder="Opzione '+L[i]+'"></label>').join('')+'</div>'+
   '<div class="qz-actions"><button type="button" class="qz-btn" data-cop-save>Salva copertina</button></div></div>'}
 function legaCopStaff(st){if(!V||!st||st.modalita_gioco!=='copertina')return;
  const box=V.el.querySelector('[data-copbox]');if(!box)return;
  const leggi=()=>{const cp=st.copertina||{};
   const img=(V.copEdit&&V.copEdit.img)||cp.immagine||'';
   const dom=(box.querySelector('[data-cop-inp="dom"]')||{}).value||'Qual è il gioco misterioso?';
   const ops=[0,1,2,3].map(i=>((box.querySelector('[data-cop-inp="o'+i+'"]')||{}).value||'').trim());
   const r=box.querySelector('input[name="qzcopcorr"]:checked');const corr=r?+r.value:0;
   V.copEdit={img,dom,ops,corr};return V.copEdit};
  const fi=box.querySelector('[data-cop-file]');
  if(fi)fi.onchange=async()=>{const f=fi.files&&fi.files[0];if(!f)return;
   const lbl=box.querySelector('[data-cop-st]');if(lbl)lbl.textContent='Caricamento…';
   try{const path=await IMG.carica(f);const ed=leggi();ed.img=path;V.copEdit=ed;if(lbl){lbl.textContent='Immagine pronta';lbl.classList.remove('qz-tag-warn')}}
   catch(e){err(e);if(lbl)lbl.textContent='Errore caricamento'}};
  const sv=box.querySelector('[data-cop-save]');
  if(sv)sv.onclick=async()=>{const ed=leggi();if(!ed.img)return err(new Error('Carica prima un\x27immagine per la copertina'));
   sv.disabled=true;try{V.st=await rpc('quiz_copertina_imposta',{p_sessione:V.sid,p_immagine:ed.img,p_opzioni:ed.ops,p_corretta:ed.corr,p_domanda:ed.dom});V.copEdit=null;V.ultimo=null;toast('Copertina salvata');await disegna()}
   catch(e){err(e);sv.disabled=false}}}
 async function copProjHtml(st,anim){if(!st||st.modalita_gioco!=='copertina'||!st.copertina||!st.copertina.configurata)return '';
  const cp=st.copertina;const scSet=new Set((cp.tessere_scoperte||[]).map(Number));const fin=st.stato==='conclusa';
  const url=cp.immagine?await IMG.url(cp.immagine):null;
  const tiles=[];for(let i=0;i<16;i++){const open=fin||scSet.has(i);tiles.push('<div class="qz-cop-tile'+(open?' open':'')+(open&&anim?' qz-anim':'')+'">'+(open?'':'<span>?</span>')+'</div>')}
  const corrTxt=fin&&cp.corretta!=null&&cp.opzioni&&cp.opzioni[cp.corretta]?'<div class="qz-cop-sol">Gioco misterioso: <b>'+L[cp.corretta]+' · '+esc(cp.opzioni[cp.corretta])+'</b></div>':'';
  const ris=fin&&(cp.risultati_finali||[]).length?'<div class="qz-fz-feed" style="margin-top:10px">'+cp.risultati_finali.slice(0,12).map(x=>'<div class="qz-fz-row">'+avHtml(x,'qz-av-sm')+'<span class="qz-fz-nm">'+esc(x.nome)+'</span><span class="qz-fz-fx '+(x.corretta?'gold':'imp')+'">'+(x.corretta?'Indovinato alla D'+(x.domanda_idx+1)+' · +'+x.punti_assegnati+' pt':'Tentato alla D'+(x.domanda_idx+1)+' (sbagliato)')+'</span></div>').join('')+'</div>':'';
  return '<div class="qz-cop-proj"><div class="qz-fz-phead"><b>Copertina Misteriosa</b><span class="qz-tag qz-tag-cop">'+(fin?'Svelata!':cp.n_scoperte+'/16 tessere · Premio ora: +'+cp.punti_potenziali+' pt')+'</span></div>'+
   '<div class="qz-cop-wrap"><div class="qz-cop-board">'+(url?'<img src="'+esc(url)+'" alt="Copertina misteriosa">':'<div class="qz-cop-ph"></div>')+'<div class="qz-cop-grid">'+tiles.join('')+'</div></div>'+
   '<div class="qz-cop-side"><div class="qz-cop-q">'+esc(cp.domanda||'Qual è il gioco misterioso?')+'</div>'+
   '<p class="qz-muted" style="margin:6px 0">'+(fin?'Tutti i tentativi della serata:':'Un solo tentativo per tutta la partita: prima indovini, più punti prendi! · '+cp.n_tentativi+' tentativi finora')+'</p>'+corrTxt+ris+'</div></div>'+COP_NOTA+'</div>'}
 function copPlayHtml(st){if(!st||st.modalita_gioco!=='copertina'||!st.copertina||!st.copertina.configurata)return '';
  const cp=st.copertina;const mt=cp.mio_tentativo;const ultima=st.idx+1>=st.n_domande;
  if(mt){return '<div class="qz-fz-box"><div class="qz-fz-head"><b>Copertina Misteriosa · Tentativo usato</b></div>'+
   '<div class="qz-fz-res '+(mt.corretta?'gold':'imp')+'"><b>'+(mt.corretta?'Indovinato! +'+mt.punti_assegnati+' pt':'Non era quella giusta (0 pt)')+'</b><span>Hai scelto '+L[mt.scelta]+' · '+esc((cp.opzioni||[])[mt.scelta]||'')+' alla domanda '+(mt.domanda_idx+1)+'</span></div>'+COP_NOTA+'</div>'}
  if(!cp.puo_tentare)return '';
  return '<div class="qz-fz-box" data-cop-play><div class="qz-fz-head"><b>'+(ultima?'Round finale: indovina la Copertina!':'Vuoi tentare la Copertina Misteriosa?')+'</b><span>Un solo tentativo per tutta la partita · Premio adesso: <b>+'+cp.punti_potenziali+' pt</b> ('+cp.n_coperte+' tessere coperte)</span></div>'+
   '<p class="qz-center" style="margin:4px 0 8px"><b>'+esc(cp.domanda||'Qual è il gioco misterioso?')+'</b></p>'+
   '<div class="qz-cop-btns">'+(cp.opzioni||[]).map((o,i)=>'<button type="button" class="qz-cop-btn" data-cop-g="'+i+'"><b>'+L[i]+'</b><span>'+esc(o)+'</span></button>').join('')+'</div>'+COP_NOTA+'</div>'}
 function legaCopPlay(st){if(!V||!st||st.modalita_gioco!=='copertina')return;
  V.el.querySelectorAll('[data-cop-g]').forEach(bt=>bt.onclick=async()=>{
   const i=+bt.dataset.copG;
   if(!await modal('Confermi '+L[i]+'? Hai un solo tentativo per tutta la partita.',{okL:'Conferma tentativo'}))return;
   V.el.querySelectorAll('[data-cop-g]').forEach(x=>x.disabled=true);
   try{await rpc('quiz_copertina_tenta',{p_sessione:V.sid,p_scelta:i});V.ultimo=null;await aggiorna()}
   catch(e){err(e);V.el.querySelectorAll('[data-cop-g]').forEach(x=>x.disabled=false)}})}

 // squadre e precisione
 const nomeSq=(st,id)=>{const s=(st.squadre||[]).find(x=>x.id===id);return s?s.nome:''};
 const coloreSq=c=>/^#[0-9A-Fa-f]{6}$/.test(c||'')?c:'#888';
 function squadreLobbyHtml(st,conNomi){if(!st.modalita_squadre)return '';const ps=st.partecipanti||[];
  return '<div class="qz-sqs">'+(st.squadre||[]).map(s=>{const m=ps.filter(p=>p.squadra_id===s.id);return '<div class="qz-sq" style="--sq:'+coloreSq(s.colore)+'"><b>'+esc(s.nome)+'</b><span>'+m.length+'</span>'+
   (conNomi?'<div class="qz-lobby">'+m.map(p=>lobbyChip(p)).join('')+'</div>':'')+'</div>'}).join('')+'</div>'+
   (ps.some(p=>!p.squadra_id)?'<p class="qz-center qz-muted">'+ps.filter(p=>!p.squadra_id).length+' senza squadra</p>':'')}
 function sceltaSquadraHtml(st){if(!st.modalita_squadre)return '';return '<div class="qz-center"><b>Scegli la tua squadra</b></div><div class="qz-sqs scelta">'+(st.squadre||[]).map(s=>'<button type="button" class="qz-sqb'+(st.mia_squadra===s.id?' on':'')+'" style="--sq:'+coloreSq(s.colore)+'" data-sq="'+esc(s.id)+'" aria-pressed="'+(st.mia_squadra===s.id)+'">'+esc(s.nome)+'</button>').join('')+'</div>'+
  (st.mia_squadra?'':'<p class="qz-center qz-muted">Non hai ancora scelto una squadra.</p>')}

 // ---------- v41.39.0: Modalità Conquista Territori (solo a squadre) ----------
 const TRR_NOTA='<p class="qz-fz-nota"><b>Solo per la serata:</b> i territori valgono solo per la classifica della serata (l\x27EXP resta legata alle sole risposte giuste).</p>';
 function trrMossaTesto(m,sqMap){if(!m)return '';const sq=sqMap[m.squadra_id]||{nome:m.squadra_id};
  if(m.azione==='conquista_libero')return esc(sq.nome)+' conquista un territorio libero ('+Math.round(+m.perc_giuste||0)+'%)';
  if(m.azione==='conquista_nemico'){const da=sqMap[m.da_squadra_id]||{nome:m.da_squadra_id};return esc(sq.nome)+' conquista un territorio di '+esc(da.nome)+' ('+Math.round(+m.perc_giuste||0)+'%)';}
  if(m.azione==='fortifica')return esc(sq.nome)+' costruisce una Fortezza ('+Math.round(+m.perc_giuste||0)+'%)';
  if(m.azione==='breccia'){const da=sqMap[m.da_squadra_id]||{nome:m.da_squadra_id};return esc(sq.nome)+' abbatte una Fortezza di '+esc(da.nome)+' ('+Math.round(+m.perc_giuste||0)+'%)';}
  return '';}
 function trrMossaBadge(m){if(!m)return '';
  if(m.azione==='conquista_libero'||m.azione==='conquista_nemico')return '+1 territorio';
  if(m.azione==='fortifica')return 'Fortezza';
  if(m.azione==='breccia')return 'Breccia';
  return '';}
 function territoriPlayHtml(st){if(!st||st.modalita_gioco!=='territori'||!st.territori)return '';
  const cl=st.classifica_squadre||[];const sqMap={};(st.squadre||[]).forEach(s=>{sqMap[s.id]=s});
  const mia=cl.find(s=>s.id===st.mia_squadra)||null;
  const mos=(st.territori.mosse_round||[]).filter(m=>m.azione&&m.azione!=='nessuna');
  const miaMossa=mia?mos.find(m=>m.squadra_id===mia.id):null;
  let b='<div class="qz-fz-box qz-terr-play">';
  if(mia){b+='<div class="qz-terr-my" style="--sq:'+coloreSq(mia.colore)+'"><i></i><b>'+esc(mia.nome)+'</b><span class="qz-tag qz-tag-terr">'+(+mia.territori||0)+' '+(+mia.territori===1?'territorio':'territori')+'</span>'+(+mia.fortezze>0?'<span class="qz-tag qz-fx-gold">'+mia.fortezze+' '+(+mia.fortezze===1?'fortezza':'fortezze')+'</span>':'')+'</div>'}
  if(miaMossa){b+='<div class="qz-msg ok">'+trrMossaTesto(miaMossa,sqMap)+'</div>'}
  else if(mos.length){b+='<div class="qz-msg">'+mos.map(m=>trrMossaTesto(m,sqMap)).filter(Boolean).join('<br>')+'</div>'}
  else if(st.stato==='risposta_chiusa'&&st.domanda&&st.domanda.tipo!=='sondaggio'){b+='<div class="qz-msg">Nessuna squadra ha conquistato territori in questo round.</div>'}
  b+=TRR_NOTA+'</div>';return b}
 function territoriProjHtml(st,anim){if(!st||st.modalita_gioco!=='territori'||!st.territori)return '';
  const es=st.territori.esagoni||[];if(!es.length)return '';
  const sqMap={};(st.squadre||[]).forEach(s=>{sqMap[s.id]=s});
  const cl=st.classifica_squadre||[];const mos=st.territori.mosse_round||[];
  const mossaBySq={};mos.forEach(m=>{mossaBySq[m.squadra_id]=m});
  const R=58,rDraw=54,cx0=440,cy0=330,s3=Math.sqrt(3);
  const pts=(cx,cy,rad)=>{const p=[];for(let i=0;i<6;i++){const a=(Math.PI/180)*(60*i-90);p.push((cx+rad*Math.cos(a)).toFixed(1)+','+(cy+rad*Math.sin(a)).toFixed(1))}return p.join(' ')};
  const meeple='M16 2c-4 0-7 3-7 7 0 2 1 4 2 5-5 2-8 6-8 11v3h6l1 12h12l1-12h6v-3c0-5-3-9-8-11 1-1 2-3 2-5 0-4-3-7-7-7z';
  const torrePath='M4 14V6h6v5h6V6h6v5h6V6h6v5h6V6h6v8l-4 4v22H8V18z';
  let svgPolys='',svgBadges='';
  es.forEach(h=>{
   const cx=cx0+R*s3*(h.q+h.r/2),cy=cy0+R*1.5*h.r;
   const sq=h.squadra_id?sqMap[h.squadra_id]:null;
   const nuovo=h.ultimo_idx===st.idx&&!!h.ultimo_evento&&(st.stato==='risposta_chiusa'||st.stato==='classifica');
   const fill=sq?coloreSq(sq.colore):'#31456f';
   const stroke=nuovo?'#ffd76a':'#0b1530';
   const sw=nuovo?'5.5':'3';
   let g='<g class="qz-hex'+(nuovo&&anim?' qz-hex-anim':'')+'" style="transform-origin:'+cx.toFixed(1)+'px '+cy.toFixed(1)+'px">';
   g+='<polygon points="'+pts(cx,cy,rDraw)+'" fill="'+fill+'" stroke="'+stroke+'" stroke-width="'+sw+'" stroke-linejoin="round"/>';
   if(!sq){
    g+='<polygon points="'+pts(cx,cy,rDraw-9)+'" fill="none" stroke="#ffffff" stroke-opacity=".28" stroke-width="2" stroke-dasharray="6 6"/>';
    g+='<text x="'+cx.toFixed(1)+'" y="'+(cy+7).toFixed(1)+'" text-anchor="middle" font-size="20" font-weight="800" fill="#ffffff" opacity=".88">libero</text>';
   }else if(h.e_base){
    g+='<g transform="translate('+(cx-19).toFixed(1)+','+(cy-30).toFixed(1)+') scale(1.18)"><path d="'+meeple+'" fill="#ffffff"/></g>';
    g+='<text x="'+cx.toFixed(1)+'" y="'+(cy+38).toFixed(1)+'" text-anchor="middle" font-size="18" font-weight="900" fill="#ffffff" style="paint-order:stroke" stroke="#000" stroke-opacity=".4" stroke-width="3">BASE</text>';
   }else if(h.fortificato){
    g+='<g transform="translate('+(cx-24).toFixed(1)+','+(cy-22).toFixed(1)+')"><path d="'+torrePath+'" fill="#ffd76a" stroke="#5a3a08" stroke-width="2" stroke-linejoin="round"/><rect x="20" y="26" width="8" height="14" rx="3" fill="#5a3a08"/></g>';
   }else{
    g+='<g transform="translate('+(cx-14).toFixed(1)+','+(cy-20).toFixed(1)+') scale(0.9)"><path d="'+meeple+'" fill="#ffffff" opacity=".94"/></g>';
   }
   g+='</g>';
   svgPolys+=g;
   if(nuovo){
    const lbl=h.ultimo_evento==='fortifica'?'FORTEZZA!':h.ultimo_evento==='breccia'?'BRECCIA!':'NUOVO!';
    svgBadges+='<g transform="translate('+cx.toFixed(1)+','+(cy+44).toFixed(1)+')"><rect x="-60" y="-15" width="120" height="30" rx="15" fill="#ffd76a" stroke="#8a5a10" stroke-width="2"/><text x="0" y="6" text-anchor="middle" font-size="16" font-weight="900" fill="#14254a">'+lbl+'</text></g>';
   }
  });
  const side=cl.map(s=>{const mb=trrMossaBadge(mossaBySq[s.id]);
   return '<div class="qz-terr-tm" style="--sq:'+coloreSq(s.colore)+'"><span class="pos">'+s.pos+'°</span><div class="info"><b>'+esc(s.nome)+'</b>'+(mb?'<small>'+esc(mb)+'</small>':'')+(+s.fortezze>0?'<span class="qz-terr-ft">'+s.fortezze+' '+(+s.fortezze===1?'fortezza':'fortezze')+'</span>':'')+'</div><div class="cnt"><b>'+(+s.territori||0)+'</b><small>'+(+s.territori===1?'territorio':'territori')+'</small></div></div>'}).join('');
  return '<div class="qz-terr-proj"><div class="qz-terr-grid"><div class="qz-terr-board"><svg viewBox="0 0 880 660" role="img" aria-label="Plancia Conquista Territori da 19 esagoni">'+svgPolys+svgBadges+'</svg></div>'+
   '<div class="qz-terr-side"><h3>Territori per squadra</h3>'+side+
   '<div class="qz-terr-lib"><span>Esagoni liberi</span><b>'+(+st.territori.liberi||0)+'</b></div>'+
   '<div class="qz-terr-rule"><b>Dopo ogni domanda</b>La squadra con la % più alta di risposte giuste conquista 1 esagono vicino o fortifica un suo territorio. Vince chi ha più territori alla fine.</div>'+
   TRR_NOTA+'</div></div></div>'}
 function legaSceltaSquadra(){if(!V)return;V.el.querySelectorAll('[data-sq]').forEach(b=>b.onclick=async()=>{b.disabled=true;try{V.st=await rpc('quiz_squadra_scegli',{p_sessione:V.sid,p_squadra:b.dataset.sq});V.ultimo=null;await disegna()}catch(e){err(e);b.disabled=false}})}
 function classificaSquadreHtml(cl,calcolo,mod){cl=cl||[];const somma=(calcolo||(cl[0]&&cl[0].calcolo))==='somma';const terr=mod==='territori';
  return '<div class="qz-sqcl"><div class="qz-sqcl-h"><span>Squadra</span><span>'+(terr?'Territori':(somma?'Somma':'Media'))+'</span><span>'+(terr?(somma?'Somma':'Media'):(somma?'Media':'Totale'))+'</span><span>Giocatori</span></div>'+
  (cl.map(s=>'<div class="'+(s.mia?'io':'')+'" style="--sq:'+coloreSq(s.colore)+'"><span><i></i>'+s.pos+'. '+esc(s.nome)+(s.mia?' (la tua)':'')+'</span><span class="qz-pri">'+(terr?(+s.territori||0):(somma?s.totale:s.media))+'</span><span>'+(terr?(somma?s.totale:s.media):(somma?s.media:s.totale))+'</span><span>'+s.n_giocatori+'</span></div>').join('')||'<div><span>Nessuna squadra.</span></div>')+'</div>'}
 function podioSquadre(cl,anim,calcolo,mod){const top=(cl||[]).filter(x=>x.pos<=3);const by=p=>top.filter(x=>x.pos===p);const somma=(calcolo||(top[0]&&top[0].calcolo))==='somma';const terr=mod==='territori';
  const col=p=>{const xs=by(p);const coppa=p===1&&xs.length?'<img class="qz-coppa" src="img/ricompense/icone/coppa.svg" alt="" aria-hidden="true">':'';
   const val=xs[0]?(terr?((+xs[0].territori||0)+' '+(+xs[0].territori===1?'territorio':'territori')):(somma?xs[0].totale+' punti':'media '+xs[0].media)):'';
   return '<div class="qz-pd p'+p+'" style="--sq:'+coloreSq(xs[0]&&xs[0].colore)+'"><div class="qz-pinfo">'+coppa+'<div class="qz-pn">'+(xs.map(x=>esc(x.nome)).join('<br>')||'—')+'</div><div class="qz-pp">'+val+'</div></div><div class="qz-pb">'+p+'</div></div>'};
  return '<div class="qz-podio qz-podio-sq'+(anim?' qz-anim':'')+'">'+col(2)+col(1)+col(3)+'</div>'}
 function squadreStaffHtml(st){if(st.stato!=='bozza'&&st.stato!=='lobby')return '';const att=!!st.modalita_squadre;const prec=!!st.modalita_precisione;const calc=st.squadre_calcolo==='somma'?'somma':'media';const mod=st.modalita_gioco||'classica';
  const sq=(V.sqEdit&&V.sqEdit.length?V.sqEdit:(st.squadre&&st.squadre.length?st.squadre:[{id:'rosso',nome:'Rosso',colore:'#E5484D'},{id:'blu',nome:'Blu',colore:'#2563EB'},{id:'oro',nome:'Oro',colore:'#f2b134'},{id:'verde',nome:'Verde',colore:'#10B981'}]));
  const MODS=[
   {id:'classica',t:'Classica',d:'Punti per risposta giusta (con o senza bonus velocità).'},
   {id:'forzieri',t:'Forzieri & Imprevisti',d:'Chi indovina apre 1 di 3 forzieri coperti con premi o imprevisti per la serata.'},
   {id:'torre',t:'Torre di Scatole',d:'+1 scatola se indovini, −1 se sbagli, Carta Bonus ogni 2 giuste di fila.'},
   {id:'copertina',t:'Copertina Misteriosa',d:'16 tessere da scoprire (2 a domanda): 1 solo tentativo per indovinare prima degli altri.'},
   {id:'territori',t:'Conquista Territori (solo squadre)',d:'Plancia da 19 esagoni: dopo ogni domanda la squadra con la % più alta di risposte giuste conquista o fortifica un territorio.'}
  ];
  return '<div class="qz-sqcfg" data-sqbox><div class="qz-mod-lbl">Modalità di gioco</div><div class="qz-mod-list" role="radiogroup" aria-label="Modalità di gioco">'+
   MODS.map(m=>{const blocc=m.id==='territori'&&!att;return '<label class="qz-mod-opt'+(mod===m.id?' on':'')+(blocc?' dis':'')+'"><input type="radio" name="qzmodgioco" value="'+m.id+'"'+(mod===m.id?' checked':'')+(blocc?' data-need-sq="1"':'')+'><span><b>'+esc(m.t)+'</b><small>'+esc(m.d)+(blocc?' — Attiva prima Modalità Squadre (2–6 squadre).':'')+'</small></span></label>'}).join('')+'</div>'+
   copStaffHtml(st)+
   '<label class="qz-ckt"><input type="checkbox" data-precatt'+(prec?' checked':'')+'> Modalità Precisione <small style="opacity:.8;font-weight:500">(senza bonus velocità)</small></label>'+
   '<label class="qz-ckt"><input type="checkbox" data-sqatt'+(att?' checked':'')+'> Modalità Squadre</label>'+
   (att?'<div class="qz-sqcalc" role="radiogroup" aria-label="Calcolo punteggio squadre">'+
    '<label class="'+(calc==='media'?'on':'')+'"><input type="radio" name="qzsqcalc" value="media"'+(calc==='media'?' checked':'')+'> Squadre · Media</label>'+
    '<label class="'+(calc==='somma'?'on':'')+'"><input type="radio" name="qzsqcalc" value="somma"'+(calc==='somma'?' checked':'')+'> Squadre · Somma</label></div>'+
    '<div class="qz-sqrighe">'+sq.map((s,i)=>'<div class="qz-sqr"><input type="color" data-sqc="'+i+'" value="'+coloreSq(s.colore)+'" aria-label="Colore squadra"><input data-sqn="'+i+'" maxlength="24" value="'+esc(s.nome)+'" aria-label="Nome squadra">'+(sq.length>2?'<button type="button" class="qz-btn sec" data-sqdel="'+i+'">Togli</button>':'')+'</div>').join('')+'</div>'+
    '<div class="qz-actions">'+(sq.length<6?'<button type="button" class="qz-btn sec" data-sqadd>Aggiungi squadra</button>':'')+'<button type="button" class="qz-btn" data-sqsave>Salva squadre</button></div>':'')+'</div>'}
 function leggiSqEdit(){if(!V)return;const righe=[...V.el.querySelectorAll('[data-sqn]')];if(!righe.length)return;const base=V.sqEdit||V.st.squadre||[];
  V.sqEdit=righe.map((inp,i)=>({id:(base[i]&&base[i].id)||('sq'+(i+1)+'_'+Math.random().toString(36).slice(2,6)),nome:inp.value,colore:(V.el.querySelector('[data-sqc="'+i+'"]')||{}).value||'#888888'}))}
 function legaSquadreStaff(st){if(!V)return;
  V.el.querySelectorAll('input[name="qzmodgioco"]').forEach(r=>r.onchange=async()=>{if(r.value==='territori'&&!st.modalita_squadre){err(new Error('Conquista Territori funziona solo a squadre: attiva prima la Modalità Squadre (2–6 squadre).'));await disegna();return}try{V.st=await rpc('quiz_modalita_imposta',{p_sessione:V.sid,p_modalita:r.value});V.ultimo=null;await disegna()}catch(e){err(e);await disegna()}});
  legaCopStaff(st);
  const pr=V.el.querySelector('[data-precatt]');
  if(pr)pr.onchange=async()=>{try{V.st=await rpc('quiz_precisione_imposta',{p_sessione:V.sid,p_attiva:pr.checked});V.ultimo=null;await disegna()}catch(e){err(e)}};
  const t=V.el.querySelector('[data-sqatt]');if(!t)return;
  const calcSel=()=>{const r=V.el.querySelector('input[name="qzsqcalc"]:checked');return r?r.value:(st.squadre_calcolo||'media')};
  const salva=async(att,sq,calc)=>{try{V.st=await rpc('quiz_squadre_imposta',{p_sessione:V.sid,p_attiva:att,p_squadre:sq||null,p_calcolo:calc||calcSel()});V.sqEdit=null;V.ultimo=null;await disegna()}catch(e){err(e)}};
  t.onchange=()=>salva(t.checked,null,calcSel());
  V.el.querySelectorAll('input[name="qzsqcalc"]').forEach(r=>r.onchange=()=>salva(true,null,r.value));
  const add=V.el.querySelector('[data-sqadd]');if(add)add.onclick=()=>{leggiSqEdit();const pal=[['viola','Viola','#8B5CF6'],['rosa','Rosa','#EC4899'],['ciano','Ciano','#06B6D4'],['arancio','Arancio','#F97316'],['lime','Lime','#84CC16'],['grigio','Grigio','#6B7280']];
   const ids=new Set((V.sqEdit||[]).map(s=>s.id));const p=pal.find(x=>!ids.has(x[0]))||['sq'+Date.now().toString(36),'Squadra','#6B7280'];V.sqEdit=(V.sqEdit||[]).concat([{id:p[0],nome:p[1],colore:p[2]}]);disegna()};
  V.el.querySelectorAll('[data-sqdel]').forEach(b=>b.onclick=()=>{leggiSqEdit();V.sqEdit.splice(+b.dataset.sqdel,1);disegna()});
  const sv=V.el.querySelector('[data-sqsave]');if(sv)sv.onclick=()=>{leggiSqEdit();salva(true,(V.sqEdit||[]).map(s=>({id:s.id,nome:String(s.nome||'').trim(),colore:s.colore})),calcSel())}}


 // ---------- v41.34.2: spiegazione breve alla prima comparsa di ogni formato + Scommessa spiegata ----------
 const SPIEGA={
  scelta_multipla:'Scegli una sola risposta toccando la tessera.',
  vero_falso:'Scegli Vero o Falso.',
  immagine_svelamento:'L\'immagine si svela poco a poco: scegli una sola risposta.',
  multipla_tutti:'Puoi scegliere più risposte: tocca tutte quelle giuste e poi Conferma. Anche una risposta in parte giusta dà qualche punto.',
  sondaggio:'Scegli quello che preferisci: non c\'è una risposta giusta.',
  pin:'Tocca l\'immagine nel punto giusto e poi premi Invia il pin.',
  stima:'Trascina il cursore, scrivi il numero o usa − e + (tienili premuti per andare veloce), poi premi Invia la stima.',
  ordine:'Metti gli elementi nell\'ordine giusto con Su e Giù, poi premi Invia l\'ordine.'};
 const SC_TESTO={
  basso:'Prudente: metà punti se indovini, 0 se sbagli (nessun rischio).',
  normale:'Normale: punti pieni se indovini, −25% se sbagli (mai sotto zero).',
  alto:'Alto: punti doppi se indovini, −75% se sbagli (mai sotto zero).'};
 function spiegazioneHtml(d,stato){if(!d||!SPIEGA[d.tipo])return '';const vista=stato.visti.has(d.tipo)&&stato.apertaPer!==d.id;
  const prima=!stato.visti.has(d.tipo);if(prima){stato.visti.add(d.tipo);stato.apertaPer=d.id}
  const aperta=prima||stato.apertaPer===d.id;void vista;
  return '<div class="qz-help'+(aperta?'':' chiusa')+'"><button type="button" class="qz-help-q" data-help aria-expanded="'+aperta+'" aria-label="Come funziona questo tipo di domanda" title="Come funziona?">?</button>'+
   '<span class="qz-help-t"'+(aperta?'':' hidden')+'>'+esc(SPIEGA[d.tipo])+'</span></div>'}
 function legaSpiegazione(box,d,stato){const b=box.querySelector('[data-help]');if(!b||!d)return;b.onclick=()=>{const t=b.parentElement.querySelector('.qz-help-t');const apri=t.hidden;
   t.hidden=!apri;b.setAttribute('aria-expanded',apri);b.parentElement.classList.toggle('chiusa',!apri);stato.apertaPer=apri?d.id:null}}
 function scommessaNotaHtml(sc){return '<p class="qz-sc-nota" data-sc-nota>'+esc(SC_TESTO[sc||'normale'])+'</p>'}
 // ---------- Proiettore ----------
 async function disegnaProj(st){const d=st.domanda;const anim=!!V.nuovoStato;let h=testa('<span class="qz-nome" style="font-size:18px">'+esc(st.titolo)+'</span>');let b='';
  const nD=st.idx>=0?'Domanda '+(st.idx+1)+' di '+st.n_domande:'';
  if(st.stato==='bozza'||st.stato==='lobby'){const link=linkStanza(st.codice_stanza);
   b='<div class="qz-big">'+esc(st.titolo)+'</div><div class="qz-center">'+(st.stato==='bozza'?'<p class="qz-muted">Il quiz non è ancora aperto.</p>':'<p>Entra dall\'app: <b>Eventi → '+esc(st.titolo)+'</b> oppure inquadra il QR</p>')+'</div>'+
    '<div class="qz-center" style="display:flex;gap:24px;justify-content:center;align-items:center;flex-wrap:wrap"><div class="qz-code"><small>Codice stanza</small><b style="font-size:56px">'+esc(st.codice_stanza||'')+'</b></div>'+(st.codice_stanza?'<div class="qz-qr">'+QR.svg(link)+'</div>':'')+'</div>'+
    '<p class="qz-center"><b>'+st.n_partecipanti+'</b> '+(st.n_partecipanti===1?'partecipante':'partecipanti')+badgeModHtml(st)+'</p>'+
    (st.modalita_squadre&&st.stato==='lobby'?squadreLobbyHtml(st,true):'<div class="qz-lobby">'+(st.partecipanti||[]).map(p=>lobbyChip(p)).join('')+'</div>')}
  else if(st.stato==='domanda_aperta'&&d){b='<div class="qz-center"><div class="qz-tipo-banner'+(anim?' qz-anim':'')+'"><span class="qz-tag">'+esc(nD)+' · '+esc(TIPI[d.tipo]||'')+'</span>'+(st.modalita_gioco==='forzieri'?'<span class="qz-tag qz-tag-forz">Forzieri &amp; Imprevisti</span>':st.modalita_gioco==='torre'?'<span class="qz-tag qz-tag-torre">Torre di Scatole</span>':st.modalita_gioco==='copertina'?'<span class="qz-tag qz-tag-cop">Copertina Misteriosa</span>':st.modalita_gioco==='territori'?'<span class="qz-tag qz-tag-terr">Conquista Territori</span>':'')+(st.modalita_precisione?'<span class="qz-tag qz-tag-prec">Precisione</span>':'')+(d.punti_doppi?'<span class="qz-tag">Punti doppi ×2</span>':'')+(d.scommessa?'<span class="qz-tag">Scommessa</span>':'')+'</div></div><div class="qz-q">'+esc(d.testo)+'</div>'+
    '<div class="qz-mid">'+timerHtml()+(d.tipo==='pin'?(await pinHtml(d,{})):((await imgHtml(d))||'<div></div>'))+'<div class="qz-count"><b>'+d.n_risposte+' / '+st.n_partecipanti+'</b><small>risposte</small></div></div>'+
    (d.tipo==='multipla_tutti'?'<p class="qz-muted">Si possono scegliere più risposte</p>':'')+
    (speciale(d)?(d.tipo==='pin'?'<p class="qz-center qz-muted">Tocca l\'immagine sul telefono per mettere il pin</p>':d.tipo==='stima'?'<p class="qz-center">Scegli un valore tra <b>'+fmtN((d.config||{}).min)+unita(d)+'</b> e <b>'+fmtN((d.config||{}).max)+unita(d)+'</b> sul telefono</p>'
      :'<ul class="qz-ord ris mescolati">'+mescolaVista(d).map(k=>'<li class="qz-ordi"><span class="qz-t">'+esc(d.opzioni[k])+'</span></li>').join('')+'</ul><p class="qz-center qz-muted">Metti gli elementi nell\'ordine giusto sul telefono</p>'):tessere(d,{}))}
  else if(st.stato==='risposta_chiusa'&&d){b='<div class="qz-center"><span class="qz-tag">'+esc(nD)+' · '+esc(TIPI[d.tipo]||'')+'</span>'+(st.modalita_gioco==='forzieri'?' <span class="qz-tag qz-tag-forz">Forzieri &amp; Imprevisti</span>':st.modalita_gioco==='torre'?' <span class="qz-tag qz-tag-torre">Torre di Scatole</span>':st.modalita_gioco==='copertina'?' <span class="qz-tag qz-tag-cop">Copertina Misteriosa</span>':st.modalita_gioco==='territori'?' <span class="qz-tag qz-tag-terr">Conquista Territori</span>':'')+'</div><div class="qz-q">'+esc(d.testo)+'</div>'+
    (speciale(d)?await specialeRisultati(d,null):(await imgHtml(d))+barre(d,anim)+
    (d.tipo==='sondaggio'?'<p class="qz-muted">Sondaggio: nessuna risposta giusta</p>':'<p class="qz-center">Risposta giusta: <b>'+(d.corrette||[]).map(i=>L[i]+' · '+esc(d.opzioni[i])).join(' + ')+'</b></p>'))+forzieriProjHtml(st)+torreProjHtml(st,anim)+(await copProjHtml(st,anim))+territoriProjHtml(st,anim)}
  else if(st.stato==='classifica'){b='<div class="qz-big">'+(st.modalita_squadre&&st.classifica_squadre?'Classifica a squadre':'Classifica')+'</div><div class="qz-center"><span class="qz-tag">'+esc(nD)+'</span>'+badgeModHtml(st)+'</div>'+
    (st.modalita_gioco==='torre'?torreProjHtml(st,anim):'')+(await copProjHtml(st,false))+territoriProjHtml(st,anim)+
    (st.modalita_squadre&&st.classifica_squadre?classificaSquadreHtml(st.classifica_squadre,st.squadre_calcolo,st.modalita_gioco)+'<div class="qz-center"><span class="qz-tag">Classifica individuale</span></div>':'')+classificaHtml(st.classifica,st.modalita_squadre?5:8)}
  else if(st.stato==='conclusa'){b=coriandoli(anim)+(await copProjHtml(st,anim))+territoriProjHtml(st,false)+(st.modalita_squadre&&st.podio_squadre?'<div class="qz-big">Podio delle squadre</div>'+podioSquadre(st.podio_squadre,anim,st.squadre_calcolo,st.modalita_gioco)+classificaSquadreHtml(st.classifica_squadre||st.podio_squadre,st.squadre_calcolo,st.modalita_gioco)+'<div class="qz-big">Podio individuale</div>':'<div class="qz-big">Podio finale</div>')+podio(st.podio||st.classifica,anim)+'<div style="max-width:600px;margin:auto;width:100%">'+classificaHtml(st.classifica,10)+'</div>'}
  V.el.innerHTML=h+'<div class="qz-body">'+b+'</div>'+barraProj(st);legaProj()}
 // v41.34.1 — comandi rapidi a scomparsa sul Proiettore (solo staff): solo avanzamento, mai la risposta giusta
 function azioniProj(st){const ultima=st.idx+1>=st.n_domande;
  if(st.stato==='bozza')return [['lobby','Apri la lobby']];
  if(st.stato==='lobby')return [['apri','Inizia: apri la prima domanda']];
  if(st.stato==='domanda_aperta')return [['chiudi','Chiudi domanda e mostra risposta']];
  if(st.stato==='risposta_chiusa')return [['classifica','Mostra classifica / Podio']].concat(ultima?[['concludi','Termina e mostra il podio finale']]:[['prossima','Prossima domanda']]);
  if(st.stato==='classifica')return ultima?[['concludi','Termina e mostra il podio finale']]:[['prossima','Prossima domanda']];
  if(st.stato==='conclusa')return [['lobby','Riapri la lobby (rigioca)']];
  return []}
 function barraProj(st){if(!V||V.ruolo!=='proj'||!staff()||!V.projCmd)return '';
  return '<div class="qz-pcmd" role="toolbar" aria-label="Comandi rapidi del quiz"><span class="qz-pcmd-l">Solo staff</span>'+azioniProj(st).map(a=>'<button type="button" class="qz-btn'+(a[0]==='concludi'?' red':'')+'" data-qz-pa="'+a[0]+'">'+a[1]+'</button>').join('')+'</div>'}
 function legaProj(){if(!V||V.ruolo!=='proj')return;const v=V;
  const au=v.el.querySelector('[data-qz-audio]');
  if(au)au.onclick=()=>{v.audioOn=!v.audioOn;au.textContent=v.audioOn?'Audio ON':'Audio OFF';au.classList.toggle('on',v.audioOn);au.setAttribute('aria-pressed',v.audioOn?'true':'false');if(v.audioOn)SFX.conferma();else SFX.stop()};
  if(!staff())return;
  const tc=v.el.querySelector('[data-qz-telecomando]');if(tc)tc.onclick=()=>{const u=location.origin+location.pathname+'?quiz_regia='+encodeURIComponent(v.sid);window.open(u,'_blank','noopener')};
  const cm=v.el.querySelector('[data-qz-cmd]');if(cm)cm.onclick=()=>{v.projCmd=!v.projCmd;v.ultimo=null;disegna()};
  v.el.querySelectorAll('[data-qz-pa]').forEach(bt=>bt.onclick=async()=>{const a=bt.dataset.qzPa;
   if(a==='concludi'&&!await modal('Terminare il quiz? I partecipanti ricevono l\'esperienza.',{okL:'Termina'}))return;
   bt.disabled=true;try{const st=await rpc('quiz_regia',{p_sessione:v.sid,p_azione:a});if(V===v){v.st=st;v.ultimo=null;await disegna()}}catch(e){err(e);bt.disabled=false}})}
 // v41.34.1 — link ?quiz_regia=<sid>: apre il Telecomando Regia dopo il login (solo staff)
 let regiaLinkFatto=false,regiaLinkAttesa=false;
 async function daLinkRegia(){if(regiaLinkFatto)return;const sid=new URLSearchParams(location.search).get('quiz_regia');if(!sid)return;
  if(document.body.classList.contains('gate')||!c())return;
  try{if(!(await c().auth.getSession()).data.session)return}catch(e){return}
  if(!staff()&&!regiaLinkAttesa){regiaLinkAttesa=1;setTimeout(()=>{regiaLinkAttesa=2;daLinkRegia()},4000);return} // il ruolo staff può arrivare poco dopo il login
  regiaLinkFatto=true;
  const u=new URL(location.href);u.searchParams.delete('quiz_regia');history.replaceState(null,'',u.pathname+u.search+u.hash);
  if(!staff()){toast('Il Telecomando Regia è riservato allo staff');return}
  if(!attivo())return;
  apriVista('staff',sid)}
 const linkStanza=cod=>location.origin+location.pathname+'#quiz/'+encodeURIComponent(cod||'');

 // ---------- Telefono giocatore ----------
 async function disegnaPlay(st){const d=st.domanda;const anim=!!V.nuovoStato;let b='';const mio='<span class="qz-tag">'+st.mio_punteggio+' punti</span>';
  let h='<div class="qz-top">'+logo()+'<span class="qz-sp"></span>'+mio+'<button class="qz-x" data-qz-x aria-label="Chiudi">'+PGICO.i('✕')+'</button></div>';
  if(!st.partecipo&&st.stato!=='conclusa'){b='<div class="qz-msg">Non partecipi a questo quiz.</div>'}
  if(st.stato==='bozza')b='<div class="qz-big">'+esc(st.titolo)+'</div><div class="qz-msg">Il quiz non è ancora aperto. Resta qui: partirà quando lo staff lo apre.</div>'+(st.partecipo?sceltaSquadraHtml(st):'');
  else if(st.stato==='lobby')b='<div class="qz-big">'+esc(st.titolo)+'</div><div class="qz-msg">Sei dentro! Aspetta che lo staff inizi.</div>'+(st.partecipo?sceltaSquadraHtml(st):'')+'<p class="qz-center"><b>'+st.n_partecipanti+'</b> '+(st.n_partecipanti===1?'partecipante':'partecipanti')+badgeModHtml(st)+'</p>'+
    (st.modalita_squadre?squadreLobbyHtml(st,false):'<div class="qz-lobby">'+(st.partecipanti||[]).map(p=>lobbyChip(p)).join('')+'</div>');
  else if(st.stato==='domanda_aperta'&&d){const mia=haRisposto(d);if(V.selD!==d.id){V.selD=d.id;V.sel=new Set();V.sc='normale'}
   b='<div class="qz-dhead">'+timerHtml()+'<div class="qz-dhead-t qz-tipo-banner'+(anim?' qz-anim':'')+'"><span class="qz-tag">Domanda '+(st.idx+1)+'/'+st.n_domande+' · '+esc(TIPI[d.tipo]||'')+'</span>'+(st.modalita_gioco==='forzieri'?'<span class="qz-tag qz-tag-forz">Forzieri</span>':st.modalita_gioco==='torre'?'<span class="qz-tag qz-tag-torre">Torre</span>':st.modalita_gioco==='copertina'?'<span class="qz-tag qz-tag-cop">Copertina</span>':'')+(st.modalita_precisione?'<span class="qz-tag qz-tag-prec">Precisione</span>':'')+(d.punti_doppi?'<span class="qz-tag">×2</span>':'')+(d.scommessa&&d.tipo!=='sondaggio'?'<span class="qz-tag">Scommessa</span>':'')+'</div></div>'+statoForzieriBadgeHtml(st)+
    '<div class="qz-q">'+esc(d.testo)+'</div>'+(d.tipo==='pin'?'':(await imgHtml(d)));
   if(!mia)b+=spiegazioneHtml(d,V.spieg)+scommessaHtml(d,V.sc);
   if(mia)b+='<div class="qz-msg ok">Risposta inviata! Aspetta che lo staff chiuda la domanda.</div>'+(speciale(d)?await specialePlay(st,d):tessere(d,{dis:true,mia:Array.isArray(d.mia_risposta)?d.mia_risposta.map(Number):[]}));
   else if(speciale(d))b+=await specialePlay(st,d);
   else{b+=tessere(d,{sel:V.sel});if(d.tipo==='multipla_tutti')b+='<button class="qz-btn" data-qz-conf'+(V.sel.size?'':' disabled')+'>Conferma</button>'}}
  else if(st.stato==='risposta_chiusa'&&d){b=esitoHtml(d,st,anim)+forzieriPlayHtml(st)+torrePlayHtml(st)+copPlayHtml(st)+territoriPlayHtml(st)+'<div class="qz-q">'+esc(d.testo)+'</div>'+(speciale(d)?await specialeRisultati(d,d.mia_risposta):barre(d,anim))}
  else if(st.stato==='classifica')b='<div class="qz-big">Classifica</div>'+(st.mia_posizione?'<div class="qz-fb">'+posPillHtml(st)+'</div>':'')+copPlayHtml(st)+territoriPlayHtml(st)+
    (st.modalita_squadre&&st.classifica_squadre?'<div class="qz-center"><b>Classifica a squadre</b></div>'+classificaSquadreHtml(st.classifica_squadre,st.squadre_calcolo,st.modalita_gioco):'')+classificaHtml(st.classifica,5);
  else if(st.stato==='conclusa')b=coriandoli(anim)+(await copProjHtml(st,anim))+territoriPlayHtml(st)+'<div class="qz-big">Quiz concluso!</div>'+(st.mia_posizione?'<div class="qz-msg">Sei al '+st.mia_posizione+'° posto · '+st.mio_punteggio+' punti · '+st.mie_giuste+' '+(st.mie_giuste===1?'risposta giusta':'risposte giuste')+'</div>':'')+
    (st.modalita_squadre&&st.podio_squadre?'<div class="qz-center"><b>Podio delle squadre</b></div>'+podioSquadre(st.podio_squadre,anim,st.squadre_calcolo,st.modalita_gioco)+classificaSquadreHtml(st.classifica_squadre||st.podio_squadre,st.squadre_calcolo,st.modalita_gioco):'')+podio(st.podio||st.classifica,anim);
  V.el.innerHTML=h+'<div class="qz-body">'+b+'</div>';
  legaSceltaSquadra();legaForzieriPlay(st);legaTorrePlay(st);legaCopPlay(st);
  const dd=st.domanda;
  if(st.stato==='domanda_aperta'&&dd&&!haRisposto(dd)){legaSpiegazione(V.el,dd,V.spieg);legaScommessa(V.el,()=>V.sc,v=>{V.sc=v});
   if(speciale(dd))legaSpecialePlay(dd);
   else{V.el.querySelectorAll('.qz-opt').forEach(bt=>bt.onclick=async()=>{const oi=+bt.dataset.oi;
    if(dd.tipo==='multipla_tutti'){V.sel.has(oi)?V.sel.delete(oi):V.sel.add(oi);bt.classList.toggle('sel');const cf=V.el.querySelector('[data-qz-conf]');if(cf)cf.disabled=!V.sel.size;return}
    await rispondi(dd.id,[oi])});
   const cf=V.el.querySelector('[data-qz-conf]');if(cf)cf.onclick=()=>rispondi(dd.id,[...V.sel])}}}
 async function rispondi(did,r){if(!V)return;V.el.querySelectorAll('.qz-opt,[data-qz-conf],[data-qz-inv],[data-sc]').forEach(x=>x.disabled=true);
  const d=V.st&&V.st.domanda;const args={p_sessione:V.sid,p_domanda:did,p_risposta:r};if(d&&d.scommessa&&d.tipo!=='sondaggio')args.p_scommessa=V.sc||'normale';
  try{await rpc('quiz_rispondi',args)}catch(e){err(e)}await aggiorna()}

 // ---------- Telecomando staff ----------
 async function disegnaStaff(st){const d=st.domanda;const anim=!!V.nuovoStato;let b='<div class="qz-center"><b>'+esc(st.titolo)+'</b> · '+esc(STATI[st.stato]||st.stato)+(st.idx>=0&&st.stato!=='conclusa'?' · Domanda '+(st.idx+1)+' di '+st.n_domande:'')+badgeModHtml(st)+'</div>';
  const proj='<button class="qz-btn sec" data-qz-proj>Apri Schermo Proiettore</button>';
  const sq=st.modalita_squadre&&st.classifica_squadre?'<div class="qz-center"><b>Classifica a squadre</b></div>'+classificaSquadreHtml(st.classifica_squadre,st.squadre_calcolo,st.modalita_gioco):'';
  if(st.stato==='bozza')b+=squadreStaffHtml(st)+'<div class="qz-msg">Apri la lobby: i soci potranno entrare con il codice <b>'+esc(st.codice_stanza||'')+'</b>.</div><div class="qz-actions"><button class="qz-btn" data-qz-a="lobby">Apri la lobby</button>'+proj+'</div>';
  else if(st.stato==='lobby')b+=squadreStaffHtml(st)+'<p class="qz-center"><b>'+st.n_partecipanti+'</b> '+(st.n_partecipanti===1?'partecipante':'partecipanti')+'</p>'+(st.modalita_squadre?squadreLobbyHtml(st,true):'<div class="qz-lobby">'+(st.partecipanti||[]).map(p=>lobbyChip(p)).join('')+'</div>')+'<div class="qz-actions"><button class="qz-btn" data-qz-a="apri">Inizia: apri la prima domanda</button>'+proj+'</div>';
  else if(st.stato==='domanda_aperta'&&d){const pc=st.n_partecipanti?Math.round(d.n_risposte*100/st.n_partecipanti):0;
   b+='<div class="qz-center">'+timerHtml()+'<p class="qz-avviso qz-muted" hidden>Tempo guida scaduto: chiudi quando vuoi.</p></div><div class="qz-q">'+esc(d.testo)+'</div>'+
    '<div><div class="qz-center"><b>'+d.n_risposte+' / '+st.n_partecipanti+'</b> risposte</div><div class="qz-prog"><i style="width:'+pc+'%"></i></div></div>'+
    (d.tipo==='sondaggio'?'<div class="qz-staff-corr">Sondaggio: nessuna risposta giusta</div>'
     :d.tipo==='pin'?'<div class="qz-staff-corr">Bersaglio (solo staff)</div>'+await pinHtml(d,{soluzione:true})
     :d.tipo==='stima'?'<div class="qz-staff-corr">Valore esatto (solo staff): <b>'+fmtN((d.config||{}).valore_esatto)+unita(d)+'</b></div>'
     :d.tipo==='ordine'?'<div class="qz-staff-corr">Ordine giusto (solo staff): <b>'+(d.corrette||[]).map(i=>esc(d.opzioni[i])).join(' → ')+'</b></div>'
     :'<div class="qz-staff-corr">Risposta giusta (solo staff): <b>'+(d.corrette||[]).map(i=>L[i]+' · '+esc(d.opzioni[i])).join(' + ')+'</b></div>')+
    '<div class="qz-actions"><button class="qz-btn red" data-qz-a="chiudi">Chiudi domanda e mostra risposta</button>'+proj+'<button class="qz-btn sec" data-qz-a="concludi">Termina il quiz</button></div>'}
  else if(st.stato==='risposta_chiusa'&&d){const ultima=st.idx+1>=st.n_domande;
   b+='<div class="qz-q">'+esc(d.testo)+'</div>'+(speciale(d)?await specialeRisultati(d,null):barre(d,anim))+forzieriProjHtml(st)+torreProjHtml(st,anim)+(await copProjHtml(st,false))+sq+'<div class="qz-actions"><button class="qz-btn" data-qz-a="classifica">Mostra classifica / Podio</button>'+
    (ultima?'<button class="qz-btn red" data-qz-a="concludi">Termina e mostra il podio finale</button>':'<button class="qz-btn sec" data-qz-a="prossima">Prossima domanda</button>')+proj+'</div>'}
  else if(st.stato==='classifica'){const ultima=st.idx+1>=st.n_domande;b+=sq+'<div class="qz-big">Classifica</div>'+classificaHtml(st.classifica,10)+'<div class="qz-actions">'+
    (ultima?'<button class="qz-btn red" data-qz-a="concludi">Termina e mostra il podio finale</button>':'<button class="qz-btn" data-qz-a="prossima">Prossima domanda</button>')+proj+'</div>'}
  else if(st.stato==='conclusa')b+=coriandoli(anim)+(st.modalita_squadre&&st.podio_squadre?'<div class="qz-big">Podio delle squadre</div>'+podioSquadre(st.podio_squadre,anim,st.squadre_calcolo)+classificaSquadreHtml(st.classifica_squadre||st.podio_squadre,st.squadre_calcolo):'')+'<div class="qz-big">Podio finale</div>'+podio(st.podio||st.classifica,anim)+classificaHtml(st.classifica,10)+'<div class="qz-actions">'+proj+'<button class="qz-btn sec" data-qz-a="lobby">Riapri la lobby (rigioca)</button></div>'+(st.exp_assegnata?'<p class="qz-muted">Esperienza assegnata ai partecipanti.</p>':'');
  V.el.innerHTML=testa('<span class="qz-tag">Regia</span>')+'<div class="qz-body">'+b+'</div>';
  legaSquadreStaff(st);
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
  const o=openPanel('<div class="qzset"><h3>Quiz dell\'evento</h3><p class="muted qzset-ev">'+esc(e.titolo||'')+'</p>'+
   (info?'<div class="qzset-cur"><div class="qzset-k">Quiz collegato</div><div class="qzset-t">'+esc(info.titolo)+'</div><div class="qzset-m">'+esc(STATI[info.stato]||info.stato)+' · '+info.n_domande+' '+(info.n_domande===1?'domanda':'domande')+(info.codice_stanza?' · codice '+esc(info.codice_stanza):'')+' · '+(info.n_immagini||0)+' '+((info.n_immagini||0)===1?'immagine':'immagini')+'</div>'+
     '<div class="qzset-bar"><button type="button" class="s" data-lib>Libera immagini</button>'+(info.stato==='bozza'?'<button type="button" class="danger" data-scol>Togli il quiz dall\'evento</button>':'')+'</div></div>':'')+
   '<section class="qzset-sec"><h4>'+(info?'Sostituisci con un quiz della libreria':'Scegli un quiz dalla libreria')+'</h4>'+
   (info&&info.stato!=='bozza'?'<p class="muted">Il quiz è già iniziato: non si può sostituire.</p>':'<div class="qzlib qzset-scelte">'+(lista.map(q=>'<label class="qzset-opt"><input type="radio" name="qzlib" value="'+esc(q.id)+'"><span class="qzset-txt"><span class="qzset-t">'+esc(q.titolo)+'</span><span class="qzset-m">'+q.n_domande+' '+(q.n_domande===1?'domanda':'domande')+' · '+q.n_immagini+' '+(q.n_immagini===1?'immagine':'immagini')+'</span></span></label>').join('')||'<p class="muted">La libreria è vuota.</p>')+'</div>'+
     '<button type="button" class="p qzset-full" data-coll>Collega all\'evento</button>')+'</section>'+
   '<section class="qzset-sec"><div class="qzset-hd"><h4>Libreria quiz</h4><button type="button" class="s" data-nuovo>+ Crea un nuovo quiz</button></div>'+
   '<div class="qzlib qzset-libl">'+(lista.map(q=>'<div class="qzset-item"><div class="qzset-txt"><span class="qzset-t">'+esc(q.titolo)+'</span><span class="qzset-m">'+q.n_domande+' '+(q.n_domande===1?'domanda':'domande')+'</span></div><div class="qzset-bar"><button type="button" class="s" data-mod="'+esc(q.id)+'">Modifica</button><button type="button" class="s" data-libl="'+esc(q.id)+'">Libera immagini</button><button type="button" class="s qzset-del" data-elim="'+esc(q.id)+'">Elimina</button></div></div>').join('')||'<p class="muted">Nessun quiz in libreria.</p>')+'</div></section>'+
   '<div class="qzset-foot"><button type="button" class="s" data-close>Chiudi</button></div></div>',true);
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
 const nuovaD=()=>({tipo:'scelta_multipla',testo:'',opzioni:['','','',''],corrette:[0],immagine:null,punti_doppi:false,secondi_guida:20,config:{},scommessa:false});
 const TIPI_OK=Object.keys(TIPI);
 const senzaOpz=t=>t==='pin'||t==='stima';
 const cfgStima=()=>({min:0,max:100,step:1,valore_esatto:50,tolleranza:0,unita:''});
 const num=v=>{if(v===''||v==null)return null;const n=Number(String(v).replace(',','.'));return Number.isFinite(n)?n:null};
 function normalizzaD(d){d={...d};d.opzioni=(d.opzioni||[]).slice();d.corrette=(d.corrette||[]).map(Number);d.config=(d.config&&typeof d.config==='object'&&!Array.isArray(d.config))?{...d.config}:{};
  d.scommessa=!!d.scommessa&&d.tipo!=='sondaggio';if(d.tipo==='stima')d.config={...cfgStima(),...d.config};if(d.tipo==='pin')d.config={raggio:12,...d.config};return d}
 // ---------- Import / Export JSON della libreria ----------
 const IMG_RE=/^quiz\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\/[a-z0-9]{6,20}\.(webp|jpg|png)$/;
 function esportaQuiz(titolo,ds){
  const domande=ds.map(d=>{const o={tipo:d.tipo,testo:d.testo,punti_doppi:!!d.punti_doppi,secondi_guida:+d.secondi_guida||20,scommessa:!!d.scommessa&&d.tipo!=='sondaggio'};
   if(d.tipo==='pin'){const c=d.config||{};o.opzioni=[];o.corrette=[];o.config={x:num(c.x),y:num(c.y),raggio:num(c.raggio)||12}}
   else if(d.tipo==='stima'){const c={...cfgStima(),...(d.config||{})};o.opzioni=[];o.corrette=[];o.config={min:num(c.min),max:num(c.max),step:num(c.step),valore_esatto:num(c.valore_esatto),tolleranza:num(c.tolleranza)||0};if(String(c.unita||'').trim())o.config.unita=String(c.unita).trim()}
   else{o.opzioni=(d.tipo==='vero_falso'?['Vero','Falso']:d.opzioni).slice();o.corrette=d.tipo==='sondaggio'?[]:d.tipo==='ordine'?d.opzioni.map((_,i)=>i):d.corrette.slice()}
   // solo il percorso interno dell'immagine: mai URL firmati, token o altri dati
   if(d.immagine&&IMG_RE.test(d.immagine))o.immagine=d.immagine;
   return o});
  return {formato:'pergioco-quiz',versione:1,titolo:String(titolo||'').trim(),domande}}
 function importaQuiz(txt){
  let j;try{j=JSON.parse(txt)}catch(e){throw new Error('Il file non è un JSON valido')}
  if(!j||typeof j!=='object'||Array.isArray(j))throw new Error('Struttura non valida: serve un oggetto con titolo e domande');
  if(j.formato!=null&&j.formato!=='pergioco-quiz')throw new Error('Questo file non è un quiz della libreria');
  const titolo=typeof j.titolo==='string'?j.titolo.trim():'';
  if(!titolo||titolo.length>120||/[<>]/.test(titolo))throw new Error('Titolo del quiz mancante o non valido (massimo 120 caratteri)');
  if(!Array.isArray(j.domande)||j.domande.length<1||j.domande.length>50)throw new Error('Il quiz deve avere da 1 a 50 domande');
  const KQ=['tipo','testo','opzioni','corrette','immagine','punti_doppi','secondi_guida','config','scommessa','id'];
  const domande=j.domande.map((d,i)=>{const n=i+1,bad=m=>{throw new Error('Domanda '+n+': '+m)};
   if(!d||typeof d!=='object'||Array.isArray(d))bad('struttura non valida');
   const extra=Object.keys(d).filter(k=>!KQ.includes(k));if(extra.length)bad('campo non ammesso «'+extra[0]+'»');
   if(typeof d.tipo!=='string'||!TIPI_OK.includes(d.tipo))bad('tipo di domanda non ammesso'+(typeof d.tipo==='string'?' («'+d.tipo.slice(0,30)+'»)':'')+': niente risposte a testo libero');
   if(typeof d.testo!=='string'||!d.testo.trim()||d.testo.length>300||/[<>]/.test(d.testo))bad('testo mancante o non valido');
   const o=normalizzaD({tipo:d.tipo,testo:d.testo.trim(),opzioni:[],corrette:[],immagine:null,punti_doppi:d.punti_doppi===true,secondi_guida:d.secondi_guida==null?20:d.secondi_guida,scommessa:d.scommessa===true,config:{}});
   if(!Number.isInteger(+o.secondi_guida)||+o.secondi_guida<5||+o.secondi_guida>120)bad('tempo guida da 5 a 120 secondi');
   o.secondi_guida=+o.secondi_guida;
   if(d.immagine!=null&&d.immagine!==''){if(typeof d.immagine!=='string'||!IMG_RE.test(d.immagine))bad('immagine non valida (niente URL o link firmati)');o.immagine=d.immagine}
   const cf=d.config==null?{}:d.config;if(typeof cf!=='object'||Array.isArray(cf))bad('configurazione non valida');
   if(d.tipo==='vero_falso')o.opzioni=['Vero','Falso'];
   else if(!senzaOpz(d.tipo)){if(!Array.isArray(d.opzioni)||d.opzioni.some(x=>typeof x!=='string'||!x.trim()||x.length>120||/[<>]/.test(x)))bad('risposte mancanti o non valide');
    o.opzioni=d.opzioni.map(x=>x.trim());const k=o.opzioni.length;
    if(d.tipo==='ordine'){if(k<3||k>4)bad('l\'ordinamento ha bisogno di 3 o 4 elementi')}else if(k<2||k>4)bad('servono da 2 a 4 risposte')}
   const corr=d.corrette==null?[]:d.corrette;
   if(!Array.isArray(corr)||corr.some(x=>!Number.isInteger(x)||x<0||x>=o.opzioni.length))bad('risposta giusta non valida');
   if(d.tipo==='ordine')o.corrette=o.opzioni.map((_,k)=>k);
   else if(d.tipo==='sondaggio'||senzaOpz(d.tipo)){if(corr.length)bad('questa domanda non ha risposte giuste elencate');o.corrette=[]}
   else{if(!corr.length)bad('manca la risposta giusta');if(d.tipo!=='multipla_tutti'&&new Set(corr).size!==1)bad('serve una sola risposta giusta');o.corrette=[...new Set(corr)].sort((a,b)=>a-b)}
   if(d.tipo==='pin'){const x=num(cf.x),y=num(cf.y),r=cf.raggio==null?12:num(cf.raggio);
    if(x==null||y==null||x<0||x>100||y<0||y>100)bad('Pin: manca il bersaglio (x, y da 0 a 100)');
    if(r==null||r<5||r>25)bad('Pin: raggio da 5 a 25');
    if(!o.immagine)bad('la domanda Pin ha bisogno di un\'immagine');
    o.config={x,y,raggio:r}}
   else if(d.tipo==='stima'){const mn=num(cf.min),mx=num(cf.max),st=cf.step==null?1:num(cf.step),ve=num(cf.valore_esatto),tl=cf.tolleranza==null?0:num(cf.tolleranza);
    if(mn==null||mx==null||mn>=mx||Math.abs(mn)>1e9||Math.abs(mx)>1e9)bad('Stima: minimo e massimo non validi');
    if(st==null||st<=0||st>mx-mn)bad('Stima: passo non valido');
    if(ve==null||ve<mn||ve>mx)bad('Stima: il valore esatto deve stare tra minimo e massimo');
    if(tl==null||tl<0||tl>mx-mn)bad('Stima: tolleranza non valida');
    const un=cf.unita==null?'':cf.unita;if(typeof un!=='string'||un.length>20||/[<>]/.test(un))bad('Stima: unità non valida (massimo 20 caratteri)');
    o.config={min:mn,max:mx,step:st,valore_esatto:ve,tolleranza:tl,unita:un.trim()}}
   else if(Object.keys(cf).length)bad('configurazione non prevista per questo tipo');
   if(d.tipo==='immagine_svelamento'&&!o.immagine)bad('la domanda a svelamento ha bisogno di un\'immagine');
   return o});
  return {titolo,domande}}
 function scarica(nome,testo){const b=new Blob([testo],{type:'application/json'});const u=URL.createObjectURL(b);const a=document.createElement('a');
  a.href=u;a.download=nome;document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(u),2000)}

 async function editor(id,dopo,pre){let qz={titolo:'',domande:[nuovaD()]};if(id){try{qz=await rpc('quiz_lib_leggi',{p_id:id})}catch(x){return err(x)}}
  if(pre)qz={titolo:pre.titolo,domande:pre.domande};
  const cartella=id||crypto.randomUUID();const nuoveImg=[];
  const o=openPanel('<div class="qzed"><h3>'+(id?'Modifica quiz':'Nuovo quiz')+'</h3><div class="row qz-io"><button type="button" class="s" id="qzexp">Esporta JSON</button><button type="button" class="s" id="qzimp">Importa JSON</button><input type="file" id="qzimpf" accept="application/json,.json" hidden></div>'+
   '<label>Titolo del quiz *</label><input id="qzt" maxlength="120" value="'+esc(qz.titolo||'')+'"><div id="qzds"></div>'+
   '<button type="button" class="s" id="qzadd">+ Aggiungi domanda</button><div class="mbt"><button type="button" class="s" data-close>Annulla</button><button type="button" class="p" id="qzsave">Salva quiz</button></div></div>',true);
  o.classList.add('qz-mdl');
  let ds=qz.domande.map(normalizzaD);
  const box=o.querySelector('#qzds');
  const leggi=()=>{box.querySelectorAll('.qzd').forEach(el=>{const i=+el.dataset.i,d=ds[i];const prima=el.dataset.tipo;d.tipo=el.querySelector('.qztipo').value;d.testo=el.querySelector('.qztesto').value;
    d.secondi_guida=+el.querySelector('.qzsec').value||20;d.punti_doppi=el.querySelector('.qzdoppi').checked;
    const sc=el.querySelector('.qzsc');if(sc)d.scommessa=sc.checked;
    // i campi si leggono in base al tipo con cui la domanda è stata disegnata (il menu può essere già cambiato)
    if(prima==='vero_falso')d.opzioni=['Vero','Falso'];else if(!senzaOpz(prima))d.opzioni=[...el.querySelectorAll('.qzopt')].map(x=>x.value);
    if(prima==='pin'){const r=el.querySelector('.qzrag');if(r)d.config={...(d.config||{}),raggio:+r.value}}
    else if(prima==='stima'){const g=k=>{const x=el.querySelector('[data-st="'+k+'"]');return x?x.value:''};d.config={min:num(g('min')),max:num(g('max')),step:num(g('step')),valore_esatto:num(g('valore_esatto')),tolleranza:num(g('tolleranza')),unita:g('unita')}}
    else if(prima==='ordine')d.corrette=d.opzioni.map((_,k)=>k);
    else d.corrette=[...el.querySelectorAll('.qzcorr:checked')].map(x=>+x.value)})};
  const corpoTipo=d=>{
   if(d.tipo==='pin'){const c=d.config||{};return '<p class="muted">Tocca l\'immagine per mettere il bersaglio'+(c.x!=null&&c.y!=null?' (bersaglio: '+c.x+'%, '+c.y+'%)':'.')+'</p>'+
     '<label>Raggio di tolleranza: <b data-rgv>'+(+c.raggio||12)+'%</b></label><input type="range" class="qzrag" min="5" max="25" step="1" value="'+(+c.raggio||12)+'" aria-label="Raggio di tolleranza">'}
   if(d.tipo==='stima'){const c={...cfgStima(),...(d.config||{})};const f=(k,l,v)=>'<div><label>'+l+'</label><input type="number" step="any" data-st="'+k+'" value="'+(v==null?'':esc(v))+'"></div>';
    return '<div class="qzstima-ed">'+f('min','Minimo',c.min)+f('max','Massimo',c.max)+f('step','Passo',c.step)+f('valore_esatto','Valore esatto',c.valore_esatto)+f('tolleranza','Tolleranza (±)',c.tolleranza)+
     '<div><label>Unità</label><input data-st="unita" maxlength="20" value="'+esc(c.unita||'')+'" placeholder="es. km, anni"></div></div>'}
   if(d.tipo==='ordine')return '<p class="muted">Scrivi gli elementi nell\'ordine giusto (dal primo all\'ultimo). Durante il gioco arrivano mescolati.</p>'+
    d.opzioni.map((op,j)=>'<div class="qzop qz-c'+j+'"><span class="qz-l">'+(j+1)+'</span><input class="qzopt" maxlength="120" value="'+esc(op)+'" aria-label="Elemento '+(j+1)+'"><span></span></div>').join('')+
    '<div class="row">'+(d.opzioni.length<4?'<button type="button" class="s" data-opadd>+ Elemento</button>':'')+(d.opzioni.length>3?'<button type="button" class="s" data-opdel>− Elemento</button>':'')+'</div>';
   return (d.tipo==='vero_falso'?['Vero','Falso']:d.opzioni).map((op,j)=>'<div class="qzop qz-c'+j+'"><span class="qz-l">'+L[j]+'</span><input class="qzopt" maxlength="120" value="'+esc(op)+'"'+(d.tipo==='vero_falso'?' readonly':'')+' aria-label="Risposta '+L[j]+'">'+
      (d.tipo==='sondaggio'?'<span></span>':'<label class="lchk" title="Risposta giusta"><input type="'+(d.tipo==='multipla_tutti'?'checkbox':'radio')+'" class="qzcorr" name="qzc'+ds.indexOf(d)+'" value="'+j+'"'+(d.corrette.includes(j)?' checked':'')+'> giusta</label>')+'</div>').join('')+
    (d.tipo!=='vero_falso'?'<div class="row">'+(d.opzioni.length<4?'<button type="button" class="s" data-opadd>+ Risposta</button>':'')+(d.opzioni.length>2?'<button type="button" class="s" data-opdel>− Risposta</button>':'')+'</div>':'')};
  async function render(){box.innerHTML=ds.map((d,i)=>'<div class="qzd" data-i="'+i+'" data-tipo="'+esc(d.tipo)+'"><div class="row" style="justify-content:space-between"><b>Domanda '+(i+1)+'</b><span>'+(i>0?'<button type="button" class="s" data-su>↑</button> ':'')+(i<ds.length-1?'<button type="button" class="s" data-giu>↓</button> ':'')+(ds.length>1?'<button type="button" class="s" data-del>Elimina</button>':'')+'</span></div>'+
    '<label>Tipo</label><select class="qztipo">'+Object.entries(TIPI).map(([k,v])=>'<option value="'+k+'"'+(d.tipo===k?' selected':'')+'>'+v+'</option>').join('')+'</select>'+
    '<label>Testo della domanda *</label><input class="qztesto" maxlength="300" value="'+esc(d.testo)+'">'+
    corpoTipo(d)+
    '<label>Immagine '+(d.tipo==='immagine_svelamento'||d.tipo==='pin'?'(obbligatoria)':'(facoltativa)')+'</label><div data-imgprev>'+(d.immagine?'<span class="muted">Immagine caricata</span>':'<span class="muted">Nessuna immagine</span>')+'</div>'+
    '<input type="file" class="qzfile" accept="image/jpeg,image/png,image/webp" hidden><button type="button" class="s" data-img>'+(d.immagine?'Cambia immagine':'Carica immagine')+'</button>'+(d.immagine?' <button type="button" class="s" data-imgdel>Togli immagine</button>':'')+
    '<div class="row"><div><label>Tempo guida (secondi)</label><input class="qzsec" type="number" min="5" max="120" value="'+(+d.secondi_guida||20)+'"></div><div><label class="lchk" style="margin-top:26px"><input type="checkbox" class="qzdoppi"'+(d.punti_doppi?' checked':'')+'> Punti doppi ×2</label></div>'+
    (d.tipo!=='sondaggio'?'<div><label class="lchk" style="margin-top:26px"><input type="checkbox" class="qzsc"'+(d.scommessa?' checked':'')+'> Scommessa</label></div>':'')+'</div></div>').join('');
   box.querySelectorAll('.qzd').forEach(el=>{const i=+el.dataset.i,d=ds[i];
    el.querySelector('.qztipo').onchange=()=>{leggi();const t=d.tipo;
     if(t==='vero_falso')d.opzioni=['Vero','Falso'];
     else if(senzaOpz(t))d.opzioni=[];
     else if(t==='ordine'){d.opzioni=d.opzioni.filter(x=>x!=='Vero'&&x!=='Falso');while(d.opzioni.length<3)d.opzioni.push('');d.opzioni=d.opzioni.slice(0,4);d.corrette=d.opzioni.map((_,k)=>k)}
     else if(d.opzioni.length<2||d.opzioni.every(x=>x==='Vero'||x==='Falso'))d.opzioni=['','',''];
     if(t==='pin')d.config={raggio:12,...(d.config&&d.config.raggio?{raggio:d.config.raggio}:{}),...(d.config&&d.config.x!=null?{x:d.config.x,y:d.config.y}:{})};
     if(t==='stima'&&(d.config.min==null||d.config.valore_esatto==null))d.config=cfgStima();
     if(t==='sondaggio')d.scommessa=false;
     d.corrette=t==='ordine'?d.opzioni.map((_,k)=>k):d.corrette.filter(k=>k<d.opzioni.length);render()};
    const mv=k=>{leggi();const t=ds[i];ds[i]=ds[i+k];ds[i+k]=t;render()};
    if(el.querySelector('[data-su]'))el.querySelector('[data-su]').onclick=()=>mv(-1);if(el.querySelector('[data-giu]'))el.querySelector('[data-giu]').onclick=()=>mv(1);
    if(el.querySelector('[data-del]'))el.querySelector('[data-del]').onclick=()=>{leggi();ds.splice(i,1);render()};
    if(el.querySelector('[data-opadd]'))el.querySelector('[data-opadd]').onclick=()=>{leggi();d.opzioni.push('');render()};
    if(el.querySelector('[data-opdel]'))el.querySelector('[data-opdel]').onclick=()=>{leggi();d.opzioni.pop();d.corrette=d.corrette.filter(k=>k<d.opzioni.length);render()};
    const rg=el.querySelector('.qzrag');if(rg)rg.oninput=()=>{d.config={...(d.config||{}),raggio:+rg.value};const b=el.querySelector('[data-rgv]');if(b)b.textContent=rg.value+'%'};
    const fi=el.querySelector('.qzfile');el.querySelector('[data-img]').onclick=()=>fi.click();
    fi.onchange=async()=>{const f=fi.files[0];if(!f)return;leggi();try{toast('Preparo l\'immagine…');const r=await IMG.carica(cartella,f);d.immagine=r.path;nuoveImg.push(r.path);toast('Immagine caricata ('+r.kb+' KB)')}catch(x){err(x)}render()};
    if(el.querySelector('[data-imgdel]'))el.querySelector('[data-imgdel]').onclick=()=>{leggi();d.immagine=null;render()};
    if(d.immagine)IMG.url(d.immagine).then(u=>{const p=el.querySelector('[data-imgprev]');if(!u||!p)return;
     if(d.tipo!=='pin'){p.innerHTML='<img class="qzprev" src="'+esc(u)+'" alt="">';return}
     const c=d.config||{};p.innerHTML='<div class="qzpin-ed" data-pined><img class="qzprev qzprev-pin" src="'+esc(u)+'" alt="">'+
      (c.x!=null&&c.y!=null?'<i class="qzpin-b" style="left:'+(+c.x)+'%;top:'+(+c.y)+'%"></i><i class="qzpin-r" style="left:'+(+c.x)+'%;top:'+(+c.y)+'%;width:'+(2*(+c.raggio||12))+'%;height:'+(2*(+c.raggio||12))+'%"></i>':'')+'</div>';
     const w=p.querySelector('[data-pined]');w.onclick=ev=>{const im=w.querySelector('img');const r=im.getBoundingClientRect();if(!r.width||!r.height)return;
      const x=Math.round(Math.max(0,Math.min(100,(ev.clientX-r.left)/r.width*100))*100)/100,y=Math.round(Math.max(0,Math.min(100,(ev.clientY-r.top)/r.height*100))*100)/100;
      leggi();d.config={...(d.config||{}),x,y};render()}})})}
  await render();
  o.querySelector('#qzadd').onclick=()=>{if(ds.length>=50)return toast('Massimo 50 domande');leggi();ds.push(nuovaD());render()};
  o.querySelector('#qzexp').onclick=()=>{leggi();const t=o.querySelector('#qzt').value.trim();const j=esportaQuiz(t,ds);
   const nome='quiz-'+(t||'libreria').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/[^a-z0-9]+/g,'-').replace(/^-|-$/g,'').slice(0,60)+'.json';
   scarica(nome,JSON.stringify(j,null,2));toast('Quiz esportato')};
  const fi=o.querySelector('#qzimpf');o.querySelector('#qzimp').onclick=()=>fi.click();
  fi.onchange=async()=>{const f=fi.files[0];fi.value='';if(!f)return;if(f.size>1024*1024)return modal('File troppo grande (massimo 1 MB).',{cancel:false});
   let q;try{q=importaQuiz(await f.text())}catch(x){return modal('Importazione rifiutata. '+x.message,{cancel:false})}
   if(!await modal('Importare «'+esc(q.titolo)+'» ('+q.domande.length+' domande) nella libreria? Il quiz viene salvato come nuovo quiz.',{okL:'Importa'}))return;
   try{await rpc('quiz_lib_salva',{p_id:null,p_titolo:q.titolo,p_domande:q.domande.map(payloadD)});toast('Quiz importato nella libreria');o.close();dopo&&dopo()}catch(x){err(x)}};
  o.querySelector('#qzsave').onclick=async()=>{leggi();const t=o.querySelector('#qzt').value.trim();if(!t)return modal('Il titolo del quiz è obbligatorio.',{cancel:false});
   for(let i=0;i<ds.length;i++){const d=ds[i],n=i+1;if(!d.testo.trim())return modal('Scrivi il testo della domanda '+n+'.',{cancel:false});
    if(d.tipo==='pin'){if(!d.immagine)return modal('La domanda '+n+' (Pin) ha bisogno di un\'immagine.',{cancel:false});if(!d.config||d.config.x==null||d.config.y==null)return modal('Domanda '+n+': tocca l\'immagine per mettere il bersaglio.',{cancel:false});continue}
    if(d.tipo==='stima'){const c=d.config||{};if(num(c.min)==null||num(c.max)==null||num(c.min)>=num(c.max))return modal('Domanda '+n+': indica un minimo minore del massimo.',{cancel:false});
     if(num(c.valore_esatto)==null||num(c.valore_esatto)<num(c.min)||num(c.valore_esatto)>num(c.max))return modal('Domanda '+n+': il valore esatto deve stare tra minimo e massimo.',{cancel:false});continue}
    if(d.tipo!=='vero_falso'&&d.opzioni.some(x=>!x.trim()))return modal('Scrivi tutte le risposte della domanda '+n+'.',{cancel:false});
    if(d.tipo==='ordine'){if(d.opzioni.length<3||d.opzioni.length>4)return modal('La domanda '+n+' (ordinamento) ha bisogno di 3 o 4 elementi.',{cancel:false});continue}
    if(d.tipo!=='sondaggio'&&!d.corrette.length)return modal('Segna la risposta giusta della domanda '+n+'.',{cancel:false});
    if(d.tipo==='immagine_svelamento'&&!d.immagine)return modal('La domanda '+n+' a svelamento ha bisogno di un\'immagine.',{cancel:false})}
   try{await rpc('quiz_lib_salva',{p_id:id||null,p_titolo:t,p_domande:ds.map(payloadD)});toast('Quiz salvato');o.close();dopo&&dopo()}catch(x){err(x)}};}
 function payloadD(d){const o={tipo:d.tipo,testo:d.testo,opzioni:senzaOpz(d.tipo)?[]:d.tipo==='vero_falso'?['Vero','Falso']:d.opzioni,corrette:d.tipo==='sondaggio'||senzaOpz(d.tipo)?[]:d.tipo==='ordine'?d.opzioni.map((_,k)=>k):d.corrette,
   immagine:d.immagine,punti_doppi:!!d.punti_doppi,secondi_guida:+d.secondi_guida||20,scommessa:!!d.scommessa&&d.tipo!=='sondaggio'};
  if(d.tipo==='pin'){const c=d.config||{};o.config={x:num(c.x),y:num(c.y),raggio:num(c.raggio)||12}}
  else if(d.tipo==='stima'){const c=d.config||{};o.config={min:num(c.min),max:num(c.max),step:num(c.step)||1,valore_esatto:num(c.valore_esatto),tolleranza:num(c.tolleranza)||0};if(String(c.unita||'').trim())o.config.unita=String(c.unita).trim()}
  return o}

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
 [2000,5000,8000,12000,20000,30000,45000,60000].forEach(t=>setTimeout(daLinkRegia,t));addEventListener('hashchange',()=>setTimeout(daLinkRegia,800));

 return{evento,sceltaNuovoEvento,dopoSalvataggio,impostazioni,editor,apriVista,chiudiVista,attivo,QR,_IMG:IMG}})();
