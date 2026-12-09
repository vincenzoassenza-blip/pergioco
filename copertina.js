// v41.27.3 — Copertine degli eventi caricate dal dispositivo (solo staff). Nessuna dipendenza da eventi.js se non per il punto d'aggancio nel modulo evento.
// Come funziona: la foto scelta viene letta nel browser, ridotta (lato lungo max 1200 px) e ricodificata in WebP (JPEG se il browser non sa fare WebP)
// passando da un canvas: così spariscono anche EXIF e posizione GPS. Il file viene caricato SOLO quando si preme «Salva» (niente file orfani se si annulla),
// nel bucket pubblico «copertine» con percorso eventi/<id evento>/<codice casuale>.<ext>. Se la copertina cambia o viene tolta, il file vecchio viene cancellato (best effort).
// Sicurezza vera: bucket, policy solo-staff e vincolo su eventi.immagine stanno nel database (supabase/migrate-v41.27.3.sql); qui solo interfaccia.
const COP=(()=>{
 const BUCKET='copertine',MAX_FILE=25*1024*1024,MAX_PX=60e6,LATO=1200,TARGET=300*1024,HARD=600*1024;
 const UUID='[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}';
 const PATH_RE=new RegExp('^https://[a-z0-9]{20}\\.supabase\\.co/storage/v1/object/public/'+BUCKET+'/(eventi/'+UUID+'/[a-z0-9]{6,20}\\.(?:webp|jpg|png))$');
 const pathDi=u=>{const m=PATH_RE.exec(String(u||'').trim().split(/[?#]/)[0]);return m?m[1]:null};
 const isCop=u=>!!pathDi(u);
 const https=u=>typeof safeUrl==='function'?safeUrl(u):(/^https:\/\//i.test(String(u||''))&&String(u).length<=500?String(u):'');
 // errore con messaggio per tutti (user) e dettaglio tecnico che vede solo lo staff (tech)
 const err=(user,tech)=>{const e=new Error(user);e.user=user;e.tech=tech;return e};
 const dettaglio=e=>typeof errStaffDettaglio==='function'&&e&&e.tech?errStaffDettaglio(e.tech):'';
 const msg=e=>(e&&e.user?e.user:'Non sono riuscito a preparare la copertina. Prova con un\'altra immagine.')+dettaglio(e);

 async function decodifica(file){
  if(typeof createImageBitmap==='function'){try{const b=await createImageBitmap(file);return{src:b,w:b.width,h:b.height,close:()=>{try{b.close()}catch(e){}}}}catch(e){}}
  return await new Promise((ok,ko)=>{const u=URL.createObjectURL(file),im=new Image();
   im.onload=()=>ok({src:im,w:im.naturalWidth,h:im.naturalHeight,close:()=>URL.revokeObjectURL(u)});
   im.onerror=()=>{URL.revokeObjectURL(u);ko(new Error('decodifica non riuscita'))};im.src=u})}
 const toBlob=(cv,t,q)=>new Promise(r=>{try{cv.toBlob(b=>r(b),t,q)}catch(e){r(null)}});

 // Legge, ridimensiona e ricodifica. Ritorna {blob,tipo,ext,w,h}. Lancia err() con messaggi in italiano.
 async function prepara(file){
  if(!file)throw err('Non hai scelto nessuna immagine.','file assente');
  const t=String(file.type||'').toLowerCase();
  if(t&&!/^image\//.test(t))throw err('Questo file non è un\'immagine. Scegli una foto o una locandina (JPG, PNG o WebP).','tipo '+t);
  if(/svg/.test(t))throw err('Le immagini SVG non sono ammesse. Scegli una foto o una locandina (JPG, PNG o WebP).','tipo '+t);
  if(file.size>MAX_FILE)throw err('Questa immagine è troppo pesante ('+Math.round(file.size/1048576)+' MB, massimo 25 MB). Scegline una più piccola.','dimensione '+file.size);
  if(!file.size)throw err('Il file è vuoto. Scegli un\'altra immagine.','dimensione 0');
  let d;try{d=await decodifica(file)}catch(e){throw err('Non riesco ad aprire questo file come immagine. Scegli una foto o una locandina (JPG, PNG o WebP).',e&&e.message)}
  try{
   if(!d.w||!d.h)throw err('Non riesco ad aprire questo file come immagine. Scegli una foto o una locandina (JPG, PNG o WebP).','dimensioni 0');
   if(d.w*d.h>MAX_PX)throw err('Questa immagine è troppo grande ('+d.w+'×'+d.h+' pixel). Scegline una più piccola.','pixel '+d.w*d.h);
   let scala=Math.min(1,LATO/Math.max(d.w,d.h)),migliore=null;
   for(let giro=0;giro<5&&!(migliore&&migliore.blob.size<=TARGET);giro++){
    const w=Math.max(1,Math.round(d.w*scala)),h=Math.max(1,Math.round(d.h*scala));
    const cv=document.createElement('canvas');cv.width=w;cv.height=h;const cx=cv.getContext('2d');
    if(!cx)throw err('Il tuo browser non riesce a preparare l\'immagine.','canvas non disponibile');
    cx.fillStyle='#fff';cx.fillRect(0,0,w,h);cx.drawImage(d.src,0,0,w,h);
    for(const q of[.8,.7,.6,.5]){
     let b=await toBlob(cv,'image/webp',q),tipo='image/webp',ext='webp';
     if(!b||b.type!=='image/webp'){b=await toBlob(cv,'image/jpeg',Math.min(.9,q+.05));tipo='image/jpeg';ext='jpg'}
     if(!b)throw err('Il tuo browser non riesce a preparare l\'immagine.','toBlob nullo');
     if(!migliore||b.size<migliore.blob.size)migliore={blob:b,tipo,ext,w,h};
     if(b.size<=TARGET)break}
    scala*=.8}
   if(!migliore||migliore.blob.size>HARD)throw err('Non riesco a ridurre abbastanza questa immagine. Provane una più semplice o più piccola.','dimensione finale '+(migliore&&migliore.blob.size));
   return migliore
  }finally{d.close()}}

 const rnd=()=>{const a=new Uint8Array(7);crypto.getRandomValues(a);return Array.from(a,x=>x.toString(36).padStart(2,'0')).join('').slice(0,12)};
 const client=()=>DB.remote&&DB.remote.client;
 async function carica(id,p){
  const c=client();if(!c)throw err('Per caricare la copertina serve essere online. Riprova tra poco.','client assente');
  const path='eventi/'+id+'/'+rnd()+'.'+p.ext;
  const {error}=await c.storage.from(BUCKET).upload(path,p.blob,{contentType:p.tipo,cacheControl:'31536000',upsert:false});
  if(error)throw err('Non sono riuscito a caricare la copertina. Riprova; se non funziona, incolla un link.',[error.statusCode,error.message,error.error].filter(Boolean).join(' '));
  const url=https(c.storage.from(BUCKET).getPublicUrl(path).data.publicUrl);
  if(!isCop(url)){togli(url||path);throw err('Non sono riuscito a caricare la copertina. Riprova; se non funziona, incolla un link.','URL pubblico non valido')}
  return{path,url}}
 // cancella il file di una copertina caricata (best effort: se non va, il salvataggio dell'evento non ne risente)
 async function togli(url){try{const s=String(url||'').trim();const p=pathDi(s)||(new RegExp('^eventi/'+UUID+'/[a-z0-9]{6,20}\\.(?:webp|jpg|png)$').test(s)?s:null);if(!p)return false;const c=client();if(!c)return false;const r=await c.storage.from(BUCKET).remove([p]);return!(r&&r.error)}catch(e){return false}}

 // Campo nel modulo evento: si aggancia sotto il campo «link». Ritorna l'handle da passare a salva().
 function campo(f,e){
  const inp=f.querySelector('input[name=immagine]');if(!inp)return null;
  const h={mode:'link',cur:(e&&e.immagine)||null,pend:null,blob:null,sent:false};
  const box=document.createElement('div');box.className='copbox';box.setAttribute('data-cop','');
  box.innerHTML='<div class="coprev" hidden><img alt="Anteprima della copertina" referrerpolicy="no-referrer"><div class="coplab"></div><button type="button" class="s copdel">Togli copertina</button></div>'+
   '<button type="button" class="s copbtn">Carica copertina</button><input type="file" class="copfile" accept="image/*" hidden>'+
   '<p class="muted copnote">Scegli una foto o una locandina dal telefono: la riduco e la salvo qui, senza bisogno di un link. In alternativa incolla un link nel campo qui sopra.</p>'+
   '<p class="coperr" role="alert" hidden></p>';
  inp.after(box);
  const prev=box.querySelector('.coprev'),img=prev.querySelector('img'),lab=box.querySelector('.coplab'),btn=box.querySelector('.copbtn'),fi=box.querySelector('.copfile'),er=box.querySelector('.coperr');
  const errore=m=>{er.textContent=m||'';er.hidden=!m};
  const mostra=src=>{if(!src){prev.hidden=true;img.removeAttribute('src');return}img.style.display='';img.onerror=()=>{img.style.display='none'};img.src=src;prev.hidden=false}; // se l'immagine non si carica resta l'etichetta e «Togli copertina»
  const blocca=on=>{inp.readOnly=on;inp.classList.toggle('coplock',on);if(on){inp.value='';inp.placeholder='Copertina caricata dal telefono'}else inp.placeholder='https://…'};
  const sistema=()=>{
   if(h.mode==='keep'){blocca(true);mostra(https(h.cur));lab.textContent='Copertina attuale';btn.textContent='Cambia copertina'}
   else if(h.mode==='new'){blocca(true);mostra(h.blob);lab.textContent='Nuova copertina (verrà caricata con «Salva») · '+Math.round(h.pend.blob.size/1024)+' KB';btn.textContent='Scegli un\'altra immagine'}
   else{blocca(false);btn.textContent='Carica copertina';lab.textContent='';const u=https(inp.value);if(u)mostra(u);else mostra('');if(u)lab.textContent='Anteprima del link'}};
  if(isCop(h.cur)){h.mode='keep';inp.value=''}
  sistema();
  inp.addEventListener('change',()=>{if(h.mode==='link')sistema()});
  btn.onclick=()=>{errore('');fi.value='';fi.click()};
  fi.onchange=async()=>{const file=fi.files&&fi.files[0];if(!file)return;errore('');btn.disabled=true;btn.textContent='Preparo l\'immagine…';
   try{const p=await prepara(file);if(h.blob)URL.revokeObjectURL(h.blob);h.pend=p;h.blob=URL.createObjectURL(p.blob);h.mode='new'}
   catch(x){errore(msg(x))}
   finally{btn.disabled=false;fi.value='';sistema()}};
  box.querySelector('.copdel').onclick=()=>{errore('');if(h.blob){URL.revokeObjectURL(h.blob);h.blob=null}h.pend=null;h.mode='none';inp.value='';sistema();mostra('')};
  h.inp=inp;h.box=box;
  return h}

 // Prima di salvare: decide il valore di d.immagine, carica il file se serve, esegue il salvataggio, poi ripulisce.
 async function salva(h,d,e,fn){
  if(!h)return fn();
  const vecchio=(e&&e.immagine)||null;let su=null;
  if(h.mode==='new'){
   if(!d.id)d.id=crypto.randomUUID();
   su=await carica(d.id,h.pend);d.immagine=su.url}
  else if(h.mode==='keep')d.immagine=h.cur||null;
  else if(h.mode==='none')d.immagine=null;
  try{await fn()}catch(x){if(su)togli(su.url);throw x}
  if(vecchio&&vecchio!==d.immagine)togli(vecchio);
  if(h.blob){URL.revokeObjectURL(h.blob);h.blob=null}}

 return{prepara,campo,salva,carica,togli,pathDi,isCop,msg,BUCKET,LATO,TARGET,HARD,MAX_FILE}})();
window.COP=COP;
