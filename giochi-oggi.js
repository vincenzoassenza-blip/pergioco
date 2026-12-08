// v41.8 — pagina Giochi: striscia «📅 Oggi · N tavoli · posti liberi ▸» in cima e «Ordina» sulla riga del titolo.
// Solo numeri, nessun nome di socio. Testi da Configurazione › Testi avanzati › Pagina Giochi (TXT, default in G8.T), colori da variabili CSS. Solo textContent.
(()=>{const T={oggi:PGICO.m('📅 Oggi'),tav1:'tavolo',tavN:'tavoli',lib1:'posto libero',libN:'posti liberi',pieni:'nessun posto libero',zero:'nessun tavolo ancora',prox:PGICO.m('📅 Prossimo tavolo'),ordina:'Ordina'};
 const t=k=>{const K=k==='tavN'?'g8_tavn':k==='libN'?'g8_libn':'g8_'+k;return(typeof TXT!=='undefined'&&TXT.v&&typeof TXT.v[K]==='string'&&TXT.v[K]&&PGICO.m(TXT.v[K]))||T[k]};
 const stats=(ts,d)=>{const x=ts.filter(z=>z.date===d&&z.status==='open');return{n:x.length,lib:x.reduce((s,z)=>s+Math.max(0,(+z.seats||0)-(z.players||[]).length),0)}};
 const sp=(c,s)=>{const e=document.createElement('span');e.className=c;e.textContent=s;return e};
 async function strip(){const top=document.getElementById('uxtop');if(!top||V.querySelector('#g8s'))return;const tok={};V._g8=tok;
  let ts=[];try{ts=(await DB.allTables()).filter(z=>typeof isoOk!=='function'||isoOk(z.date))}catch(e){return}
  if(V._g8!==tok||!document.getElementById('uxtop')||V.querySelector('#g8s'))return;
  const oggi=romeEveningDate(),o=stats(ts,oggi);let d=oggi,parts,toSt=true;
  if(o.n){parts=[t('oggi'),o.n+' '+(o.n===1?t('tav1'):t('tavN')),o.lib?o.lib+' '+(o.lib===1?t('lib1'):t('libN')):t('pieni')]}
  else{parts=[t('oggi'),t('zero')];/* v41.23.1: anche senza tavoli si arriva a «Stasera» (stato vuoto + Apri un tavolo) */}
  const b=document.createElement('button');b.type='button';b.id='g8s';b.className='g8s'+(o.n?'':' g8soft');b.dataset.d=d;
  parts.forEach((p,i)=>{if(i)b.append(sp('g8sep',' · '));b.append(sp(i?'':'g8h',p))});b.append(sp('g8go','▸'));b.setAttribute('aria-label',parts.join(', ')+'. Apri Stasera');
  b.onclick=()=>{if(typeof views!=='undefined'&&views.stasera)return go('stasera');if(typeof openEvening==='function')openEvening(d);else{window._ser={date:d};go('serata')}};
  const fl=document.getElementById('uxfil');(top.parentNode===V?top:top.closest('.card')||top).before(b)}
 function sort(){const h=V.querySelector('.uxcolh');if(!h||h.classList.contains('g8'))return;const lb=h.querySelector('.uxsort'),h3=h.querySelector('h3');if(!lb||!h3)return;
  h.classList.add('g8');const ic0=h3.querySelector(':scope>svg.ico');const tn=[...h3.childNodes].find(n=>n.nodeType===3&&n.nodeValue.trim());if(tn){if(ic0)ic0.remove();const c=(typeof TXT!=='undefined'&&TXT.g('collezione')&&PGICO.m(TXT.g('collezione')))||PGICO.m('📚 La nostra collezione');tn.textContent=c+' '}lb.firstChild&&lb.firstChild.nodeType===3&&lb.firstChild.remove();const s=lb.querySelector('select');if(s)s.setAttribute('aria-label',t('ordina'));
  h3.append(sp('muted g8sep',' · '));h3.append(lb)}
 const run=()=>{if(!V.querySelector('.gflt'))return;try{sort();strip()}catch(e){console.warn('v41.8 giochi',e)}};
 new MutationObserver(run).observe(V,{childList:true});window.G8={T,run}})();
