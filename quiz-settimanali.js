// v41.33.0 — Modulo Quiz (Tappa 2): quiz settimanali asincroni, classifica del quiz, classifica stagionale, badge Quiz.
// Le regole vere (una domanda alla volta, tempo, tentativo unico, punteggio, soluzioni nascoste) stanno nel database
// (supabase/aggiornamenti/0010_modulo_quiz_t2.sql): qui solo interfaccia. Tutti i testi passano da esc().
const QZS=(()=>{
 const L=['A','B','C','D'];
 const c=()=>DB.remote&&DB.remote.client;
 const staff=()=>typeof adminMode==='function'&&adminMode();
 const attivo=()=>typeof QUIZ!=='undefined'&&QUIZ.attivo();
 async function rpc(fn,args){const {data,error}=await c().rpc(fn,args||{});if(error)throw error;return data}
 const msg=e=>{const m=(e&&e.message)||String(e||'');const noto=/Solo|non |Non |Prima|già|Quiz|quiz|domanda|Domanda|rispost|Rispost|Tempo|Titolo|Descrizione|chiusura|Chiusura|libreria|Libreria|classifica|Classifica|Tentativo|tentativo|Stato|soci|Anno|Filtro|Scegli|Qualcuno|eliminare/.test(m);return (noto?m.replace(/^.*?:\s*/,''):'Operazione non riuscita.')+(typeof errStaffDettaglio==='function'?errStaffDettaglio(e):'')};
 const err=e=>{if(typeof toast==='function')toast(PGICO.m('⚠️ ')+msg(e),true)};
 const dt=s=>{if(!s)return '';const d=new Date(s);return d.toLocaleString('it-IT',{day:'2-digit',month:'2-digit',year:'numeric',hour:'2-digit',minute:'2-digit'})};
 const loc=s=>{if(!s)return '';const d=new Date(s),p=n=>String(n).padStart(2,'0');return d.getFullYear()+'-'+p(d.getMonth()+1)+'-'+p(d.getDate())+'T'+p(d.getHours())+':'+p(d.getMinutes())};
 function resta(s){let ms=new Date(s).getTime()-Date.now();if(ms<=0)return 'chiuso';const g=Math.floor(ms/864e5);ms-=g*864e5;const h=Math.floor(ms/36e5);ms-=h*36e5;const m=Math.floor(ms/6e4);
  return g?g+' g '+h+' h':h?h+' h '+m+' min':m+' min'}
 function logo(){const b=(typeof BRAND!=='undefined'&&BRAND.v)||{};const src=b.logo_barra||b.logo||'';return src?'<img class="qz-logo" src="'+esc(src)+'" alt="">':'<span class="qz-nome">'+esc(b.nome||'')+'</span>'}

 let S=null; // vista: {el, tab, lista, timer, gioco}
 function chiudi(){if(!S)return;fermaGioco();clearInterval(S.timer);S.el.remove();document.body.classList.remove('qz-open');S=null}
 function fermaGioco(){if(!S||!S.gioco)return;const g=S.gioco;clearInterval(g.timer);document.removeEventListener('visibilitychange',g.vis);window.removeEventListener('blur',g.blur);S.gioco=null}
 async function apri(tab){if(!attivo()||!c())return;chiudi();const el=document.createElement('div');el.className='qz qz-sett';el.setAttribute('role','dialog');el.setAttribute('aria-label','Quiz settimanali e classifica');document.body.append(el);document.body.classList.add('qz-open');
  S={el,tab:tab||'lista'};el.innerHTML=testa()+'<div class="qz-body"><p class="qz-muted">Caricamento…</p></div>';lega();await mostra(S.tab);
  S&&(S.timer=setInterval(()=>{if(S&&!S.gioco)S.el.querySelectorAll('[data-resta]').forEach(x=>{x.textContent=resta(x.dataset.resta)})},30000))}
 function testa(){return '<div class="qz-top">'+logo()+'<span class="qz-sp"></span><b class="qzs-tit">Quiz settimanali &amp; Classifica</b><span class="qz-sp"></span><button class="qz-x" data-qzs-x aria-label="Chiudi">'+PGICO.i('✕')+'</button></div>'}
 function lega(){if(S)S.el.querySelectorAll('[data-qzs-x]').forEach(b=>b.onclick=chiudi)}
 function tabs(t){const v=[['lista','Quiz settimanali'],['stagione','Classifica stagionale']];if(staff())v.push(['gest','Gestione (staff)']);
  return '<div class="qzs-tabs" role="tablist">'+v.map(([k,l])=>'<button type="button" role="tab" data-qzs-tab="'+k+'" class="'+(k===t?'on':'')+'" aria-selected="'+(k===t)+'">'+l+'</button>').join('')+'</div>'}
 function corpo(h){if(!S)return;S.el.innerHTML=testa()+'<div class="qz-body">'+h+'</div>';lega();S.el.querySelectorAll('[data-qzs-tab]').forEach(b=>b.onclick=()=>mostra(b.dataset.qzsTab))}
 async function mostra(t){if(!S)return;fermaGioco();S.tab=t;try{if(t==='stagione')await stagione();else if(t==='gest'&&staff())await gestione();else await lista()}catch(e){corpo(tabs(t)+'<div class="qz-msg ko">'+esc(msg(e))+'</div>')}}

 // ---------- elenco ----------
 async function lista(){const l=await rpc('quiz_async_lista');if(!S)return;S.lista=l||[];
  const card=a=>{const mio=a.mio||null;const eff=a.stato;let az='';
   if(eff==='attivo'&&!a.aperto)az='<span class="qz-muted">Apre il '+esc(dt(a.apre_il))+'</span>';
   else if(eff==='attivo'&&(!mio||!mio.completato))az='<button type="button" class="qz-btn" data-qzs-gioca="'+esc(a.id)+'">'+(mio?'Riprendi il quiz':'Gioca')+'</button>';
   if(mio&&mio.completato||eff==='chiuso'||staff()&&mio)az+='<button type="button" class="qz-btn sec" data-qzs-cl="'+esc(a.id)+'">Classifica</button>';
   const stato=a.stato==='bozza'?'Bozza (solo staff)':eff==='attivo'?(a.aperto?'Aperto':'In programma'):'Concluso';
   return '<div class="qzs-card"><div class="qzs-r"><b>'+esc(a.titolo)+'</b><span class="qz-tag">'+stato+'</span></div>'+
    (a.descrizione?'<p class="qzs-desc">'+esc(a.descrizione)+'</p>':'')+
    '<div class="qzs-meta">'+a.n_domande+' '+(a.n_domande===1?'domanda':'domande')+(eff==='attivo'&&a.aperto?' · chiude tra <b data-resta="'+esc(a.chiude_il)+'">'+esc(resta(a.chiude_il))+'</b> · '+esc(dt(a.chiude_il)):' · chiusura '+esc(dt(a.chiude_il)))+
    (mio?(mio.completato?' · completato'+(mio.punteggio!=null?' ('+mio.punteggio+' punti)':''):' · iniziato, domanda '+(mio.indice+1)):'')+'</div>'+
    (az?'<div class="qz-row qzs-az">'+az+'</div>':'')+'</div>'};
  const vis=S.lista.filter(a=>a.stato!=='bozza');
  corpo(tabs('lista')+(vis.map(card).join('')||'<div class="qz-msg">Nessun quiz settimanale al momento. Torna a trovarci presto!</div>')) ;
  S.el.querySelectorAll('[data-qzs-gioca]').forEach(b=>b.onclick=()=>gioca(b.dataset.qzsGioca));
  S.el.querySelectorAll('[data-qzs-cl]').forEach(b=>b.onclick=()=>classifica(b.dataset.qzsCl))}


 // ---------- v41.34.0: Pin, Stima, Ordinamento, Scommessa ----------
 const fmtN=v=>{const n=+v;return Number.isFinite(n)?n.toLocaleString('it-IT',{maximumFractionDigits:3}):''};
 const SC=[['basso','Basso','0,5×'],['normale','Normale','1×'],['alto','Alto','2×']];
 function scommessaHtml(d,sc){if(!d||!d.scommessa)return '';return '<div class="qz-scomm" role="group" aria-label="Scommessa"><span class="qz-muted">Scommessa:</span>'+
  SC.map(([k,n,m])=>'<button type="button" class="qz-scb'+((sc||'normale')===k?' on':'')+'" data-sc="'+k+'" aria-pressed="'+((sc||'normale')===k)+'">'+n+' <small>'+m+'</small></button>').join('')+'</div>'+scommessaNotaHtml(sc)}
 function legaScommessa(g){S.el.querySelectorAll('[data-sc]').forEach(b=>b.onclick=()=>{if(g.invio)return;g.sc=b.dataset.sc;S.el.querySelectorAll('[data-sc]').forEach(x=>{const on=x.dataset.sc===g.sc;x.classList.toggle('on',on);x.setAttribute('aria-pressed',on)});
   const nt=S.el.querySelector('[data-sc-nota]');if(nt)nt.textContent=SC_TESTO[g.sc]||SC_TESTO.normale})}
 // ordinamento: gli elementi arrivano già mescolati e rinumerati per posizione mostrata; si inviano le posizioni mostrate nell'ordine scelto
 function ordineHtml(d,ord){return '<ol class="qz-ord qzs-nocopy">'+ord.map((k,pos)=>'<li class="qz-ordi qz-c'+(pos%4)+'"><span class="qz-ordn">'+(pos+1)+'</span><span class="qz-t">'+esc((d.opzioni[k]||{}).testo)+'</span>'+
   '<span class="qz-ordb"><button type="button" data-osu="'+pos+'" aria-label="Sposta su"'+(pos===0?' disabled':'')+'>Su</button><button type="button" data-ogiu="'+pos+'" aria-label="Sposta giù"'+(pos===ord.length-1?' disabled':'')+'>Giù</button></span></li>').join('')+'</ol>'}
 function legaSpeciali(g,d){const box=S.el;
  if(d.tipo==='pin'){const w=box.querySelector('[data-pin]');if(w)w.onclick=ev=>{if(g.invio)return;const im=w.querySelector('img');const r=im.getBoundingClientRect();if(!r.width||!r.height)return;
    const cl=v=>Math.max(0,Math.min(100,v));g.pin={x:Math.round(cl((ev.clientX-r.left)/r.width*100)*100)/100,y:Math.round(cl((ev.clientY-r.top)/r.height*100)*100)/100};disegnaDomanda()}}
  if(d.tipo==='stima'){const c=d.config||{},mn=+c.min||0,mx=c.max!=null?+c.max:100,stp=+c.step||1;
   const norm=v=>{let x=Math.max(mn,Math.min(mx,+v));x=mn+Math.round((x-mn)/stp)*stp;return +Math.max(mn,Math.min(mx,x)).toFixed(6)};
   const inp=box.querySelector('[data-stn]');
   const mostra=(v,daInput)=>{g.stima=v;g.stimaToccata=d.id;const sl=box.querySelector('[data-str]');if(sl)sl.value=v;if(inp&&!daInput)inp.value=v};
   const s=box.querySelector('[data-str]');if(s)s.oninput=()=>{if(g.invio)return;mostra(norm(s.value))};
   if(inp){inp.oninput=()=>{if(g.invio)return;const n=Number(String(inp.value).replace(',','.'));if(inp.value.trim()===''||!Number.isFinite(n))return;mostra(norm(n),true)};
    inp.onchange=inp.onblur=()=>{mostra(norm(g.stima))}}
   const mv=k=>{if(g.invio)return;mostra(norm((g.stima!=null?g.stima:mn)+stp*k))};
   const tieni=(bt,k)=>{if(!bt)return;let t=null,iv=null,n=0,tenuto=false;
    const stop=()=>{clearTimeout(t);clearInterval(iv);t=iv=null};
    bt.addEventListener('pointerdown',ev=>{if(bt.disabled||ev.button>0)return;tenuto=false;n=0;stop();
     t=setTimeout(()=>{tenuto=true;const passo=()=>{mv(k);n++;if(n===8||n===20){clearInterval(iv);iv=setInterval(passo,n>=20?40:80)}};iv=setInterval(passo,110)},380)});
    ['pointerup','pointerleave','pointercancel','blur'].forEach(e=>bt.addEventListener(e,stop));
    bt.onclick=ev=>{if(tenuto){tenuto=false;ev.preventDefault();return}mv(k)}};
   tieni(box.querySelector('[data-stm]'),-1);tieni(box.querySelector('[data-stp]'),1);
   tieni(box.querySelector('[data-stm10]'),-10);tieni(box.querySelector('[data-stp10]'),10)}
  if(d.tipo==='ordine')box.querySelectorAll('[data-osu],[data-ogiu]').forEach(b=>b.onclick=()=>{if(g.invio)return;const su=b.dataset.osu!=null;const p=+(su?b.dataset.osu:b.dataset.ogiu);const q=su?p-1:p+1;if(q<0||q>=g.ord.length)return;
   const t=g.ord[p];g.ord[p]=g.ord[q];g.ord[q]=t;disegnaDomanda()})}
 function soluzioneHtml(d){const c=d.config||{};
  if(d.tipo==='pin')return 'Bersaglio: '+fmtN(c.x)+'% da sinistra, '+fmtN(c.y)+'% dall\'alto · raggio '+fmtN(c.raggio||12)+'%';
  if(d.tipo==='stima')return 'Valore esatto: '+fmtN(c.valore_esatto)+(c.unita?' '+esc(c.unita):'')+(+c.tolleranza>0?' (tolleranza ±'+fmtN(c.tolleranza)+')':'');
  if(d.tipo==='ordine'){const corr=Array.isArray(d.corrette)?d.corrette.map(Number):(d.opzioni||[]).map((_,i)=>i);return corr.map((i,k)=>'<span class="qz-tag">'+(k+1)+'</span> '+esc(d.opzioni[i])).join(' → ')}
  return (d.corrette||[]).map(i=>'<span class="qz-tag">'+L[i]+'</span> '+esc(d.opzioni[i])).join(' + ')}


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
  basso:'Basso (0,5×): se la tua risposta vale punti, ne prendi la metà; se sbagli, 0 punti.',
  normale:'Normale (1×): se la tua risposta vale punti, li prendi tutti; se sbagli, 0 punti.',
  alto:'Alto (2×): se la tua risposta vale punti, li prendi doppi; se sbagli del tutto, perdi metà dei punti della domanda.'};
 function spiegazioneHtml(d,stato){if(!d||!SPIEGA[d.tipo])return '';const vista=stato.visti.has(d.tipo)&&stato.apertaPer!==d.id;
  const prima=!stato.visti.has(d.tipo);if(prima){stato.visti.add(d.tipo);stato.apertaPer=d.id}
  const aperta=prima||stato.apertaPer===d.id;void vista;
  return '<div class="qz-help'+(aperta?'':' chiusa')+'"><button type="button" class="qz-help-q" data-help aria-expanded="'+aperta+'" aria-label="Come funziona questo tipo di domanda" title="Come funziona?">?</button>'+
   '<span class="qz-help-t"'+(aperta?'':' hidden')+'>'+esc(SPIEGA[d.tipo])+'</span></div>'}
 function legaSpiegazione(box,d,stato){const b=box.querySelector('[data-help]');if(!b||!d)return;b.onclick=()=>{const t=b.parentElement.querySelector('.qz-help-t');const apri=t.hidden;
   t.hidden=!apri;b.setAttribute('aria-expanded',apri);b.parentElement.classList.toggle('chiusa',!apri);stato.apertaPer=apri?d.id:null}}
 function scommessaNotaHtml(sc){return '<p class="qz-sc-nota" data-sc-nota>'+esc(SC_TESTO[sc||'normale'])+'</p>'}
 // ---------- gioco ----------
 async function gioca(id){try{const r=await rpc('quiz_async_inizia',{p_asincrono_id:id});avviaGioco(r)}catch(e){err(e)}}
 function avviaGioco(r){if(!S)return;fermaGioco();const g={spieg:{visti:new Set(),apertaPer:null},timer:null,sw:r.tab_switches||0,cur:r,sel:new Set(),off:0,invio:false,avviso:false,sc:'normale',pin:null,stima:null,ord:null,dId:null};
  g.vis=()=>{if(document.visibilityState==='hidden')cambioScheda()};g.blur=()=>{if(document.visibilityState==='visible')cambioScheda()};
  document.addEventListener('visibilitychange',g.vis);window.addEventListener('blur',g.blur);S.gioco=g;g.timer=setInterval(tickGioco,250);disegnaDomanda()}
 function cambioScheda(){if(!S||!S.gioco||S.gioco.cur.completato)return;const g=S.gioco;const ora=Date.now();if(g.ultimoSw&&ora-g.ultimoSw<800)return;g.ultimoSw=ora;g.sw++;g.avviso=true;
  const a=S.el.querySelector('.qzs-avv');if(a){a.hidden=false;a.textContent='Hai cambiato scheda o finestra ('+g.sw+'). Il tempo continua a scorrere: resta su questa pagina fino alla fine del quiz.'}}
 const rimasti=()=>{const g=S.gioco,d=g.cur.domanda;if(!d)return 0;return Math.max(0,(new Date(g.cur.scadenza).getTime()-(Date.now()+g.off))/1000)};
 function tickGioco(){if(!S||!S.gioco||S.gioco.cur.completato||S.gioco.invio)return;const g=S.gioco;const r=rimasti();const b=S.el.querySelector('.qzs-tbar i'),n=S.el.querySelector('.qzs-tnum');
  if(b)b.style.width=(100*r/g.cur.domanda.secondi).toFixed(1)+'%';if(n)n.textContent=Math.ceil(r);
  if(r<=0)invia(true)}
 async function disegnaDomanda(){if(!S||!S.gioco)return;const g=S.gioco,r=g.cur;
  if(r.completato){fermaGioco();return fine(r)}
  g.off=new Date(r.adesso).getTime()-Date.now();g.sel=new Set();g.invio=false;
  const d=r.domanda;let img='';if(d.immagine&&QUIZ._IMG){const u=await QUIZ._IMG.url(d.immagine);if(u)img='<div class="qz-imgbox"><img src="'+esc(u)+'" alt=""></div>'}
  if(!S||S.gioco!==g)return;
  if(g.dId!==d.id){g.dId=d.id;g.sc='normale';g.pin=null;g.stima=null;g.ord=d.tipo==='ordine'?d.opzioni.map((_,k)=>k):null}
  const multi=d.tipo==='multipla_tutti';const spec=d.tipo==='pin'||d.tipo==='stima'||d.tipo==='ordine';
  let corpoRisp;
  if(d.tipo==='pin')corpoRisp=(img?'<div class="qz-imgbox"><div class="qzpin tocca" data-pin role="button" aria-label="Tocca l\'immagine per mettere il pin">'+img.replace(/^<div class="qz-imgbox">/,'').replace(/<\/div>$/,'')+(g.pin?'<i class="qzpin-mio" style="left:'+g.pin.x+'%;top:'+g.pin.y+'%"></i>':'')+'</div></div>':'<div class="qz-msg ko">Immagine non disponibile.</div>')+
    '<p class="qz-center qz-muted">'+(g.pin?'Pin messo: puoi toccare di nuovo per spostarlo.':'Tocca l\'immagine per mettere il pin.')+'</p>';
  else if(d.tipo==='stima'){const c=d.config||{},mn=+c.min||0,mx=c.max!=null?+c.max:100,stp=+c.step||1;if(g.stima==null)g.stima=mn;const un=c.unita?' '+esc(c.unita):'';
   const dieci=mx-mn>=50;
   corpoRisp='<div class="qz-stima"><div class="qz-stima-v"><input type="number" inputmode="decimal" data-stn min="'+mn+'" max="'+mx+'" step="'+stp+'" value="'+g.stima+'" aria-label="Scrivi il valore">'+
    (un?'<span class="qz-stima-u">'+un.trim()+'</span>':'')+'</div>'+
    '<input type="range" class="qz-stima-sl" data-str min="'+mn+'" max="'+mx+'" step="'+stp+'" value="'+g.stima+'" aria-label="Valore">'+
    '<div class="qz-stima-mm"><span>'+fmtN(mn)+un+'</span><span>'+fmtN(mx)+un+'</span></div>'+
    '<div class="qz-stima-btns">'+(dieci?'<button type="button" class="qz-btn sec qz-pm qz-pm10" data-stm10 aria-label="Diminuisci di 10">−10</button>':'')+
    '<button type="button" class="qz-btn sec qz-pm" data-stm aria-label="Diminuisci">−</button>'+
    '<button type="button" class="qz-btn sec qz-pm" data-stp aria-label="Aumenta">+</button>'+(dieci?'<button type="button" class="qz-btn sec qz-pm qz-pm10" data-stp10 aria-label="Aumenta di 10">+10</button>':'')+'</div></div>'}
  else if(d.tipo==='ordine')corpoRisp=ordineHtml(d,g.ord);
  else corpoRisp=(multi?'<p class="qz-muted">Si possono scegliere più risposte</p>':'')+
   '<div class="qz-opts qzs-nocopy'+(d.opzioni.length===2?' due':'')+'">'+d.opzioni.map((o,k)=>'<button type="button" class="qz-opt qz-c'+k+'" data-i="'+o.i+'"><span class="qz-l">'+L[k]+'</span><span class="qz-t">'+esc(o.testo)+'</span></button>').join('')+'</div>';
  const serveInvio=multi||spec;
  corpo('<div class="qzs-gioco"><div class="qzs-r"><span class="qz-tag">Domanda '+r.numero+' di '+r.totale+'</span>'+(d.punti_doppi?'<span class="qz-tag">Punti doppi ×2</span>':'')+'<span class="qz-sp"></span><b>'+esc(r.titolo)+'</b></div>'+
   '<div class="qzs-timer"><div class="qzs-tbar"><i></i></div><b class="qzs-tnum">'+d.secondi+'</b></div>'+
   '<div class="qzs-avv" role="alert"'+(g.avviso?'':' hidden')+'>Hai cambiato scheda o finestra ('+g.sw+'). Il tempo continua a scorrere: resta su questa pagina fino alla fine del quiz.</div>'+
   '<div class="qz-q qzs-nocopy">'+esc(d.testo)+'</div>'+(d.tipo==='pin'?'':img)+
   spiegazioneHtml(d,g.spieg)+scommessaHtml(d,g.sc)+corpoRisp+
   '<div class="qz-actions"><button type="button" class="qz-btn" data-qzs-ok'+(serveInvio?'':' hidden')+(d.tipo==='pin'&&!g.pin?' disabled':'')+'>'+(d.tipo==='pin'?'Invia il pin':d.tipo==='stima'?'Invia la stima':d.tipo==='ordine'?'Invia l\'ordine':'Conferma')+'</button></div></div>');
  legaSpiegazione(S.el,d,g.spieg);legaScommessa(g);
  S.el.querySelectorAll('.qzs-gioco .qz-opt').forEach(b=>b.onclick=()=>{if(g.invio)return;const i=+b.dataset.i;
   if(multi){g.sel.has(i)?g.sel.delete(i):g.sel.add(i);b.classList.toggle('sel',g.sel.has(i))}else{g.sel=new Set([i]);invia(false)}});
  const ok=S.el.querySelector('[data-qzs-ok]');if(ok)ok.onclick=()=>{if(!spec&&!g.sel.size){toast('Scegli almeno una risposta');return}if(d.tipo==='pin'&&!g.pin){toast('Tocca l\'immagine per mettere il pin');return}invia(false)};
  legaSpeciali(g,d);
  tickGioco()}
 async function invia(tempoFinito){if(!S||!S.gioco)return;const g=S.gioco;if(g.invio)return;g.invio=true;
  const d=g.cur.domanda||{};let risp;
  if(d.tipo==='pin')risp=g.pin?{x:g.pin.x,y:g.pin.y}:[];
  else if(d.tipo==='stima')risp=tempoFinito&&g.stimaToccata!==d.id?[]:{valore:g.stima!=null?g.stima:+((d.config||{}).min)||0};
  else if(d.tipo==='ordine')risp=(g.ord||[]).slice(); // posizioni mostrate: il server le riporta agli indici originali
  else risp=tempoFinito&&!g.sel.size?[]:[...g.sel];
  const args={p_tentativo_id:g.cur.tentativo_id,p_risposte:risp,p_tab_switches:g.sw};if(d.scommessa)args.p_scommessa=g.sc||'normale';
  try{const r=await rpc('quiz_async_rispondi',args);if(!S||S.gioco!==g)return;
   const e=r.esito||{};const box=document.createElement('div');box.className='qz-msg '+(e.corretta?'ok':'ko');
   box.textContent=e.scaduta?'Tempo scaduto: 0 punti':e.corretta?'Risposta giusta! +'+e.punti+' punti':e.parziale&&e.punti>0?'Risposta parziale: +'+e.punti+' punti':'Risposta sbagliata'+(e.punti<0?': '+e.punti+' punti':'');
   const body=S.el.querySelector('.qz-body');if(body)body.prepend(box);
   S.el.querySelectorAll('.qzs-gioco .qz-opt').forEach(b=>b.disabled=true);
   g.cur=r.prossima;setTimeout(()=>{if(S&&S.gioco===g)disegnaDomanda()},1400);
  }catch(x){g.invio=false;err(x);if(/già completato|non trovato/i.test(x.message||''))mostra('lista')}}
 function fine(r){corpo('<div class="qz-big">Quiz completato!</div><div class="qz-msg ok">'+esc(r.titolo)+'<br>'+r.punteggio+' punti · '+r.corrette+' risposte giuste su '+r.totale+(r.xp?'<br>+'+r.xp+' esperienza':'')+'</div>'+
  '<div class="qz-actions"><button type="button" class="qz-btn" data-qzs-cl="'+esc(r.asincrono_id)+'">Vedi la classifica</button><button type="button" class="qz-btn sec" data-qzs-tab2>Torna ai quiz settimanali</button></div>');
  S.el.querySelector('[data-qzs-cl]').onclick=e=>classifica(e.currentTarget.dataset.qzsCl);S.el.querySelector('[data-qzs-tab2]').onclick=()=>mostra('lista');
  if(typeof XP!=='undefined'&&XP.refresh)XP.refresh()}

 // ---------- classifica del singolo quiz ----------
 async function classifica(id){if(!S)return;fermaGioco();try{const r=await rpc('quiz_async_classifica',{p_asincrono_id:id});
  const cl=r.classifica||[];
  corpo('<div class="qz-big">'+esc(r.titolo)+'</div><p class="qz-muted">Classifica del quiz settimanale'+(r.stato==='chiuso'?' · concluso':'')+'</p>'+
   '<div class="qz-list qzs-cl">'+(cl.map(x=>'<div class="'+(x.io?'io':'')+'"><span>'+x.pos+'. '+esc(x.nome)+(x.io?' (tu)':'')+'</span><span>'+x.punteggio+' punti · '+x.risposte_giuste+'/'+x.totale+(r.staff&&x.tab_switches!=null?' · cambi scheda: '+x.tab_switches:'')+'</span></div>').join('')||'<div><span>Nessuno ha ancora completato questo quiz.</span></div>')+'</div>'+
   (r.soluzioni_visibili&&r.soluzioni?'<h3 class="qz-center">Soluzioni</h3><div class="qzs-sol">'+r.soluzioni.map(d=>'<div class="qzs-card"><b>'+d.numero+'. '+esc(d.testo)+'</b><div>'+soluzioneHtml(d)+'</div></div>').join('')+'</div>':'')+
   '<div class="qz-actions"><button type="button" class="qz-btn sec" data-qzs-tab2>Torna ai quiz settimanali</button></div>');
  S.el.querySelector('[data-qzs-tab2]').onclick=()=>mostra('lista');
 }catch(e){err(e)}}

 // ---------- classifica stagionale ----------
 let ST={anno:null,filtro:'totale'};
 async function stagione(){const r=await rpc('quiz_classifica_stagionale',{p_anno:ST.anno,p_filtro:ST.filtro});if(!S)return;ST.anno=r.anno;
  const F=[['totale','Totale'],['live','Live'],['asincroni','Settimanali']];
  corpo(tabs('stagione')+'<div class="qzs-filtri"><div class="qzs-tabs">'+F.map(([k,l])=>'<button type="button" data-qzs-f="'+k+'" class="'+(k===r.filtro?'on':'')+'">'+l+'</button>').join('')+'</div>'+
   '<label>Anno <select data-qzs-anno>'+(r.anni||[r.anno]).map(y=>'<option value="'+y+'"'+(y===r.anno?' selected':'')+'>'+y+'</option>').join('')+'</select></label></div>'+
   '<div class="qz-list qzs-cl qzs-stag">'+(r.righe||[]).map(x=>'<div class="'+(x.io?'io':'')+'"><span>'+x.pos+'. '+esc(x.nome)+(x.io?' (tu)':'')+'</span><span>'+x.punti+' punti · '+x.quiz_giocati+' quiz · '+x.podi+' '+(+x.podi===1?'podio':'podi')+'</span></div>').join('')+'</div>'+
   ((r.righe||[]).length?'':'<div class="qz-msg">Nessun quiz giocato in questo anno.</div>'));
  S.el.querySelectorAll('[data-qzs-f]').forEach(b=>b.onclick=()=>{ST.filtro=b.dataset.qzsF;mostra('stagione')});
  S.el.querySelector('[data-qzs-anno]').onchange=e=>{ST.anno=+e.target.value;mostra('stagione')}}

 // ---------- gestione staff ----------
 async function gestione(){const [l,lib]=await Promise.all([rpc('quiz_async_lista'),rpc('quiz_lib_lista')]);if(!S)return;S.lista=l||[];S.lib=lib||[];
  const STT={bozza:'Bozza',attivo:'Pubblicato',chiuso:'Chiuso'};
  corpo(tabs('gest')+'<div class="qz-actions"><button type="button" class="qz-btn" data-qzs-new>Nuovo quiz settimanale dalla libreria</button><button type="button" class="qz-btn sec" data-qzs-libnew>+ Nuovo quiz in libreria</button></div>'+
   (S.lista.map(a=>'<div class="qzs-card"><div class="qzs-r"><b>'+esc(a.titolo)+'</b><span class="qz-tag">'+STT[a.stato]+'</span></div>'+
    '<div class="qzs-meta">'+a.n_domande+' '+(a.n_domande===1?'domanda':'domande')+' · '+esc(dt(a.apre_il))+' → '+esc(dt(a.chiude_il))+' · '+(a.n_tentativi||0)+' tentativi</div>'+
    '<div class="qz-row qzs-az"><button type="button" class="qz-btn sec" data-qzs-mod="'+esc(a.id)+'">Modifica</button>'+
    (a.stato!=='attivo'?'<button type="button" class="qz-btn" data-qzs-pub="'+esc(a.id)+'">Pubblica</button>':'<button type="button" class="qz-btn red" data-qzs-chi="'+esc(a.id)+'">Chiudi</button>')+
    (a.stato!=='bozza'?'<button type="button" class="qz-btn sec" data-qzs-cl="'+esc(a.id)+'">Classifica</button>':'<button type="button" class="qz-btn sec" data-qzs-del="'+esc(a.id)+'">Elimina</button>')+
    '</div></div>').join('')||'<div class="qz-msg">Nessun quiz settimanale. Creane uno dalla libreria.</div>'));
  const q=s=>S.el.querySelectorAll(s);
  S.el.querySelector('[data-qzs-new]').onclick=()=>form(null);
  S.el.querySelector('[data-qzs-libnew]').onclick=()=>{if(typeof QUIZ!=='undefined'&&QUIZ.editor)QUIZ.editor(null,()=>{if(S)mostra('gest')})};
  q('[data-qzs-mod]').forEach(b=>b.onclick=()=>form(S.lista.find(a=>a.id===b.dataset.qzsMod)));
  q('[data-qzs-cl]').forEach(b=>b.onclick=()=>classifica(b.dataset.qzsCl));
  const set=async(id,st,dom)=>{if(dom&&!confirm(dom))return;try{await rpc('quiz_async_stato_set',{p_id:id,p_stato:st});toast('Fatto');mostra('gest')}catch(e){err(e)}};
  q('[data-qzs-pub]').forEach(b=>b.onclick=()=>set(b.dataset.qzsPub,'attivo'));
  q('[data-qzs-chi]').forEach(b=>b.onclick=()=>set(b.dataset.qzsChi,'chiuso','Chiudere subito questo quiz settimanale?'));
  q('[data-qzs-del]').forEach(b=>b.onclick=()=>set(b.dataset.qzsDel,'elimina','Eliminare questa bozza?'))}
 function form(a){if(!S)return;const lib=S.lib||[];const ora=new Date(),fra=new Date(Date.now()+7*864e5);
  corpo('<h3 class="qz-center">'+(a?'Modifica quiz settimanale':'Nuovo quiz settimanale')+'</h3><div class="qzs-form">'+
   '<label>Quiz della libreria<select data-f="quiz"'+(a&&a.stato!=='bozza'?' disabled':'')+'>'+lib.map(q=>'<option value="'+esc(q.id)+'"'+(a&&a.quiz_id===q.id?' selected':'')+'>'+esc(q.titolo)+' · '+q.n_domande+' '+(q.n_domande===1?'domanda':'domande')+'</option>').join('')+'</select></label>'+
   '<label>Titolo<input data-f="titolo" maxlength="120" value="'+esc(a?a.titolo:'')+'" placeholder="Come il quiz della libreria"></label>'+
   '<label>Descrizione<textarea data-f="descr" maxlength="500" rows="2">'+esc(a&&a.descrizione||'')+'</textarea></label>'+
   '<label>Apre il<input type="datetime-local" data-f="apre" value="'+esc(loc(a?a.apre_il:ora))+'"></label>'+
   '<label>Chiude il<input type="datetime-local" data-f="chiude" value="'+esc(loc(a?a.chiude_il:fra))+'"></label>'+
   '<label>Tempo per domanda (secondi)<input type="number" data-f="sec" min="5" max="120" value="'+(a?a.secondi_default:20)+'"></label>'+
   '<label class="qzs-ck"><input type="checkbox" data-f="sol"'+(!a||a.mostra_soluzioni?' checked':'')+'> Mostra le soluzioni dopo la chiusura</label></div>'+
   '<div class="qz-actions"><button type="button" class="qz-btn" data-qzs-salva>Salva bozza</button>'+(a?'':'<button type="button" class="qz-btn" data-qzs-salvapub>Salva e pubblica</button>')+'<button type="button" class="qz-btn sec" data-qzs-ann>Annulla</button></div>');
  const v=k=>S.el.querySelector('[data-f="'+k+'"]');
  const salva=async pub=>{try{const ap=v('apre').value,ch=v('chiude').value;if(!ap||!ch)throw new Error('Indica apertura e chiusura');
    const id=await rpc('quiz_async_salva',{p_id:a?a.id:null,p_quiz_id:v('quiz').value||null,p_titolo:v('titolo').value,p_descrizione:v('descr').value,
     p_apre_il:new Date(ap).toISOString(),p_chiude_il:new Date(ch).toISOString(),p_mostra_soluzioni:v('sol').checked,p_secondi_default:+v('sec').value||20});
    if(pub)await rpc('quiz_async_stato_set',{p_id:id,p_stato:'attivo'});toast(pub?'Quiz settimanale pubblicato':'Quiz settimanale salvato');mostra('gest')}catch(e){err(e)}};
  S.el.querySelector('[data-qzs-salva]').onclick=()=>salva(false);const sp=S.el.querySelector('[data-qzs-salvapub]');if(sp)sp.onclick=()=>salva(true);
  S.el.querySelector('[data-qzs-ann]').onclick=()=>mostra('gest')}

 // ---------- ingresso dalla pagina Eventi ----------
 function ingresso(){if(typeof views==='undefined'||!views.eventi||views.eventi._qzs)return;const _e=views.eventi;
  // v41.33.0: il client Supabase nasce dopo DOMContentLoaded, quindi attivo() e c() si controllano quando si apre la pagina Eventi
  const w=async function(...a){const r=await _e.apply(this,a);try{if(!attivo()||!c())return r;const V=document.getElementById('view')||document.querySelector('main');
    if(V&&!V.querySelector('[data-qzs-apri]')){const h=V.querySelector('.hrow');if(h){const d=document.createElement('div');d.className='qzs-ingresso';
      d.innerHTML='<button type="button" class="s" data-qzs-apri>'+PGICO.i('🎯')+' Quiz settimanali &amp; Classifica</button>';h.after(d);d.querySelector('button').onclick=()=>apri('lista')}}}catch(e){}
   return r};w._qzs=true;views.eventi=w}

 // ---------- badge Quiz ----------
 const QZB={c:{},TTL:120000,
  dati(mid){const x=QZB.c[mid];return x&&x.d||null},
  async carica(mid){mid=String(mid||'');if(!/^[A-Za-z0-9-]{1,80}$/.test(mid)||!c())return null;const x=QZB.c[mid];if(x&&Date.now()-x.t<QZB.TTL)return x.d;
   try{const d=await rpc('quiz_badge_socio',{p_member:mid});QZB.c[mid]={t:Date.now(),d};return d}catch(e){return x?x.d:null}},
  lista(d){if(!d)return[];const n=+d.completati||0;
   return [{id:'qz:primo',icon:PGICO.i('🎯'),name:'Primo Quiz',desc:'Hai completato il tuo primo quiz, dal vivo o settimanale.',on:n>=1,cur:Math.min(n,1),goal:1},
    {id:'qz:costante',icon:PGICO.i('📅'),name:'Costante dei Quiz',desc:'Hai completato 5 quiz, dal vivo o settimanali.',on:n>=5,cur:Math.min(n,5),goal:5},
    {id:'qz:campione',icon:PGICO.i('👑'),name:'Campione del Quiz',desc:'Primo posto in un quiz (dal vivo o settimanale) con almeno 3 partecipanti.',on:(+d.campione||0)>=1,cur:Math.min(+d.campione||0,1),goal:1},
    {id:'qz:enplein',icon:PGICO.i('⚡'),name:'En Plein',desc:'Tutte le risposte esatte in un quiz da almeno 5 domande.',on:(+d.en_plein||0)>=1,cur:Math.min(+d.en_plein||0,1),goal:1}]}};
 if(typeof Badges!=='undefined'){const _l=Badges.list.bind(Badges);Badges.list=function(key,ctx){const base=_l(key,ctx);const k=String(key||'');if(!k.startsWith('m:'))return base;
  const d=QZB.dati(k.slice(2));if(!d)return base;const ids=new Set(base.map(b=>b.id));QZB.lista(d).forEach(b=>{if(!ids.has(b.id))base.push(b)});return base}}
 if(typeof views!=='undefined'&&views.profilo){const _p=views.profilo;views.profilo=async(...a)=>{try{if(c()&&await DB.remote.user()){let mid=window._pv;if(!mid){const u=await DB.remote.user(),me=(await DB.members()).find(m=>u&&m.userId===u.id);mid=me&&me.id}
   if(mid)await Promise.race([QZB.carica(mid),new Promise(r=>setTimeout(r,3000))])}}catch(e){}return _p(...a)}}

 if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',ingresso,{once:true});else ingresso();
 return {apri,chiudi,QZB};
})();
