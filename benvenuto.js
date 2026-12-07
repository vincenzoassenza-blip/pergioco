// v41.23 — BP-14 benvenuto in 3 passi (primo accesso, riapribile dal Profilo) e tessera virtuale.
// BP-16: avviso una tantum «Il tuo profilo ora è qui» vicino all'avatar. Solo textContent: nessun dato del socio finisce in HTML.
(()=>{
const T={
 passi:[
  {ic:PGICO.m('🎲'),tit:'Benvenuto in {nome}!',tx:'Questa è l\'app di {ente}. Qui trovi i giochi dell\'associazione, l\'Agenda dei tavoli e le serate. In basso hai le schede: Giochi, Agenda, Partita, Record e Community.'},
  {ic:PGICO.m('🌙'),tit:'Stasera si gioca',tx:'Nei giorni con tavoli aperti l\'app si apre su «Stasera»: tocca «Siediti» per prendere un posto, «Apri un tavolo» per proporne uno, oppure «Ci sono» per dire che passi in sede.'},
  {ic:PGICO.m('👤'),tit:'Profilo e tessera',tx:'Tocca il tuo avatar in alto a destra: lì trovi il Profilo (foto, avatar, partite) e la tua tessera virtuale da mostrare all\'ingresso. I dati dei soci sono di {ente}, titolare del trattamento.'}],
 avanti:'Avanti',indietro:'Indietro',salta:'Salta',inizia:'Iniziamo!',rivedi:'Rivedi il benvenuto',
 tessera:'La mia tessera',tesTit:'Tessera socio',num:'N° tessera',anno:'Anno',valida:'Valida',nonRegola:'Non in regola',
 tesHint:'Mostrala all\'ingresso. Lo stato dipende dalla quota associativa registrata nel libro soci di {ente}.',tesErr:'Tessera non disponibile',chiudi:'Chiudi',ente:CFG.nomeCompleto,
 hint:'Il tuo profilo ora è qui',hintSub:'Profilo, tessera ed Esci sono nel menu dell\'avatar.',hintOk:'Tocca per chiudere'};
const R=s=>String(s).replace(/\{nome\}/g,(typeof BRAND!=='undefined'&&BRAND.v&&BRAND.v.nome)||CFG.nome).replace(/\{ente\}/g,(typeof TXT!=='undefined'&&TXT.v&&TXT.v.ente_nome)||CFG.nomeCompleto);
const el=(tag,cls,txt)=>{const e=document.createElement(tag);if(cls)e.className=cls;if(txt!=null)e.textContent=txt;return e};
const ls={get:k=>{try{return localStorage.getItem(k)}catch(e){return null}},set:(k,v)=>{try{localStorage.setItem(k,v)}catch(e){}}};
const online=()=>!!(DB.remote&&DB.status==='online'&&DB.remote.client);
async function uid(){try{const u=online()?await DB.remote.user():null;return u&&u.id?String(u.id):''}catch(e){return''}}
function dlg(id,cls){let d=document.getElementById(id);if(d)d.remove();d=document.createElement('dialog');d.id=id;d.className=cls;document.body.append(d);d.addEventListener('close',()=>d.remove());return d}
const show=d=>{if(d.showModal)d.showModal();else d.setAttribute('open','')};
// ---- Benvenuto ----
async function welcome(){const u=await uid();const d=dlg('pgwel','pgwel');d.setAttribute('aria-labelledby','pgwelt');let i=0;
 const done=()=>{if(u){ls.set('pg-welcome-done:'+u,'1');ls.set(hintKey(u),'1')}try{d.close()}catch(e){d.remove()}};
 const draw=()=>{d.textContent='';const p=T.passi[i];const dots=el('div','pgdots');dots.setAttribute('aria-hidden','true');T.passi.forEach((_,k)=>dots.append(el('span',k===i?'on':'')));
  const ic=el('div','pgwic',p.ic);ic.setAttribute('aria-hidden','true');const h=el('h2',null,R(p.tit));h.id='pgwelt';const tx=el('p',null,R(p.tx));const st=el('p','muted pgstep',(i+1)+' di '+T.passi.length);
  const bt=el('div','pgwbt');const sk=el('button','s',i?T.indietro:T.salta);sk.type='button';sk.onclick=()=>{if(i){i--;draw()}else done()};
  const nx=el('button','p',i===T.passi.length-1?T.inizia:T.avanti);nx.type='button';nx.id='pgwnext';nx.onclick=()=>{if(i<T.passi.length-1){i++;draw()}else done()};
  bt.append(sk,nx);d.append(dots,ic,h,tx,st,bt);nx.focus()};
 d.addEventListener('cancel',e=>{e.preventDefault();done()});draw();show(d);return d}
// al primo accesso: la chiave pg-welcome la scrive il login/registrazione (app.js); qui finalmente si legge
async function maybeWelcome(){let m=null;try{m=sessionStorage.getItem('pg-welcome')}catch(e){}if(!m)return false;try{sessionStorage.removeItem('pg-welcome')}catch(e){}
 if(!/^(signup|login|reset)$/.test(m))return false;const u=await uid();if(!u||ls.get('pg-welcome-done:'+u))return false;await welcome();return true}
// ---- Tessera virtuale ----
async function tessera(){const d=dlg('pgtes','pgtes');d.setAttribute('aria-labelledby','pgtest');
 const ente=(typeof TXT!=='undefined'&&TXT.v&&TXT.v.ente_nome)||(typeof TXT_DEF!=='undefined'&&TXT_DEF.ente_nome)||T.ente;
 const card=el('article','tescard');const band=el('div','tesband',ente);band.setAttribute('aria-hidden','true');
 const h=el('h2',null,T.tesTit);h.id='pgtest';card.append(band,h);d.append(card);
 const cl=el('button','p teschiudi',T.chiudi);cl.type='button';cl.onclick=()=>d.close();
 const fail=msg=>{card.append(el('p','teserr',msg));d.append(cl);return d};
 show(d);
 let t=null;try{const{data,error}=await DB.remote.client.rpc('my_tessera');if(error)throw error;t=data}catch(e){return fail(T.tesErr+(typeof adminMode==='function'&&adminMode()&&e&&e.message?': '+e.message:'.'))}
 if(!t||typeof t!=='object')return fail(T.tesErr+'.');
 const ok=t.stato==='valida';const nome=[t.nome,t.cognome].map(x=>String(x||'').trim()).filter(Boolean).join(' ').slice(0,120);
 const ph=el('div','tesph');ph.setAttribute('aria-hidden','true');const ini=nome.split(/\s+/).map(w=>(w.match(/\p{L}/u)||[''])[0]).filter(Boolean).slice(0,2).join('').toUpperCase();ph.textContent=ini||'?';
 const putImg=()=>{const src=typeof photoUrlOk==='function'?photoUrlOk(t.foto):'';if(!src)return false;ph.textContent='';const im=el('img');im.alt='';im.decoding='async';im.referrerPolicy='no-referrer';im.src=src;ph.append(im);return true};
 if(t.foto&&!putImg()){const f=()=>{if(putImg())document.removeEventListener('pg-foto',f)};document.addEventListener('pg-foto',f);d.addEventListener('close',()=>document.removeEventListener('pg-foto',f))}
 const st=el('div','tesst '+(ok?'ok':'no'),ok?T.valida:T.nonRegola);st.setAttribute('role','status');
 const meta=el('div','tesmeta');const item=(k,v)=>{const i=el('div','tesitem');i.append(el('span','k',k),el('span','v',String(v||'—').slice(0,30)));return i};
 meta.append(item(T.num,t.numero),item(T.anno,t.anno));
 card.append(ph,el('div','tesnome',nome||'Socio'),st,meta,el('p','tesh',R(T.tesHint)));d.append(cl);return d}
// ---- Avviso «Il tuo profilo ora è qui» ----
// Una sola volta per utente, al primo accesso dopo questa modifica (chiave legata a uid + versione).
const HINT_VER='41.23';
const hintKey=u=>'pg-hint-nav:'+HINT_VER+':'+u;
async function hint(){const u=await uid();if(!u||ls.get(hintKey(u))||document.getElementById('pghint')||document.getElementById('pgwel'))return;const b=document.getElementById('avbtn');if(!b||b.hidden)return;
 const h=el('div','pghint');h.id='pghint';h.setAttribute('role','status');h.append(el('b',null,T.hint),el('span',null,T.hintSub),el('span','pghx',T.hintOk));
 let tm=0;const off=()=>{ls.set(hintKey(u),'1');h.remove();clearTimeout(tm);document.removeEventListener('pointerdown',off,true);document.removeEventListener('keydown',off,true)};
 setTimeout(()=>{document.addEventListener('pointerdown',off,true);document.addEventListener('keydown',off,true)},0);tm=setTimeout(off,12000);document.body.append(h);
 const r=b.getBoundingClientRect();h.style.top=Math.round(r.bottom+10)+'px';h.style.right=Math.max(8,Math.round(window.innerWidth-r.right))+'px'}
// ---- Profilo: «La mia tessera» e «Rivedi il benvenuto» sul proprio profilo ----
function profiloBtns(){if(window._cur!=='profilo'||document.getElementById('pgprofb'))return;const me=V.querySelector('.card.prof');if(!me||!online())return;
 uid().then(async u=>{if(!u||window._cur!=='profilo'||document.getElementById('pgprofb'))return;let m=null;try{m=(await DB.members()).find(x=>x.userId===u)}catch(e){}if(!m||(window._pv&&window._pv!==m.id))return;
  const w=el('div','card pgprofb');w.id='pgprofb';const a=el('button','s');a.type='button';if(typeof PGICO!=='undefined')a.append(PGICO.el('i-tessera','ico-tessera'));a.append(document.createTextNode(T.tessera));a.onclick=()=>tessera();const b=el('button','s');b.type='button';b.id='pgrivedi';if(typeof PGICO!=='undefined')b.append(PGICO.el('i-play','ico-play'));b.append(document.createTextNode(T.rivedi));b.onclick=()=>welcome();w.append(a,b);
  const c=V.querySelector('.card.prof');if(c)c.after(w)})}
new MutationObserver(()=>{try{profiloBtns()}catch(e){}}).observe(V,{childList:true});
// dopo l'avvio: prima il benvenuto (se è il primo accesso), altrimenti l'avviso sull'avatar
async function boot(){for(let k=0;k<40&&!(document.getElementById('avbtn')&&!document.getElementById('avbtn').hidden);k++)await new Promise(r=>setTimeout(r,250));
 if(document.body.classList.contains('gate'))return;if(await maybeWelcome())return;hint()}
if(document.readyState==='loading')addEventListener('DOMContentLoaded',()=>boot(),{once:true});else boot();
window.PGW={T,HINT_VER,hintKey,welcome,maybeWelcome,tessera,hint};
})();
