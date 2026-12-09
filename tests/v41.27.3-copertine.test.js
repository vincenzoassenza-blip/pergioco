// node tests/v41.27.3-copertine.test.js — v41.27.3: copertine degli eventi caricate dal dispositivo (migrazione, ridimensionamento/WebP/EXIF, anteprima, caricamento, pulizia)
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');const fs=require('fs'),path=require('path');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const BASE='http://localhost:'+P(8799)+'/';
const R=f=>fs.readFileSync(path.join(__dirname,'..',f),'utf8');
const U1='11111111-2222-4333-8444-555555555555',REF='abcdefghijklmnopqrst';
(async()=>{
  // --- migrazione: bucket, policy solo staff, vincolo sul link, registro
  const sql=R('supabase/migrate-v41.27.3.sql');
  chk(/insert into storage\.buckets[^;]*'copertine', 'copertine', true, 614400, array\['image\/webp','image\/jpeg','image\/png'\]/.test(sql),'sql: bucket copertine pubblico, 600 KB, solo webp/jpeg/png');
  chk(/on conflict \(id\) do update/.test(sql),'sql: bucket idempotente');
  for(const c of ['select','insert','update','delete']){
    const m=sql.match(new RegExp('create policy copertine_'+c+' on storage\\.objects\\s+for '+c+' to authenticated([\\s\\S]*?);\\n'));
    chk(!!m&&/bucket_id = 'copertine'/.test(m[1])&&/privacy_is_ok\(\)/.test(m[1])&&/is_staff\(\)/.test(m[1]),'sql: policy '+c+' solo authenticated + privacy + staff, solo bucket copertine');
    if(c==='insert'||c==='update')chk(m&&/\^eventi\/\[0-9a-f\]\{8\}/.test(m[1])&&/\[a-z0-9\]\{6,20\}/.test(m[1]),'sql: policy '+c+' limitata al percorso eventi/<uuid>/<codice>')}
  chk(!/to anon|to public/i.test(sql.replace(/--.*$/gm,'')),'sql: nessuna policy per anon/public');
  chk(/eventi_immagine_storage_chk/.test(sql)&&/copertine\/eventi\/' \|\| id::text/.test(sql),'sql: il link a uno Storage deve essere una copertina di QUESTO evento');
  chk(/security definer set search_path = public/.test(sql)&&/revoke all on function public\.eventi_copertina_log\(\) from public, anon, authenticated/.test(sql)&&/ev_log\('copertina_cambiata'/.test(sql),'sql: trigger di registro security definer, search_path fisso, non chiamabile');
  chk(!/create (or replace )?function public\.[a-z_]+\([^)]*\)\s+returns (?!trigger)/i.test(sql),'sql: nessuna nuova RPC (solo la funzione del trigger)');
  const sch=R('supabase/install/schema.sql');chk(sch.includes('create policy copertine_insert on storage.objects')&&sch.includes('eventi_immagine_storage_chk')&&sch.includes('copertina_cambiata'),'schema.sql contiene la migrazione 41.27.3');
  chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou/.test(sql),'sql: nessun riferimento a un progetto Supabase');
  chk(/db-test-v41\.27\.3\.py/.test(R('scripts/test-db.sh')),'test-db.sh include la prova v41.27.3');
  // --- file dell'app
  const idx=R('index.html'),sw=R('sw.js'),js=R('copertina.js'),evh=R('evento.html');
  chk(/copertina\.js\?v=/.test(idx)&&/copertina\.js\?v=/.test(sw)&&/copertina\.css\?v=/.test(idx)&&/copertina\.css\?v=/.test(sw),'index.html e sw.js caricano copertina.js/.css');
  chk(/img-src[^;]*https:/.test(idx)&&/img-src[^;]*https:/.test(evh),'CSP: le immagini https (anche Storage) sono permesse in app e pagina pubblica');
  chk(!/insertAdjacentHTML|document\.write|eval\(/.test(js)&&(js.match(/innerHTML/g)||[]).length===1,'copertina.js: niente HTML con dati (un solo blocco statico)');
  chk(/accept="image\/\*"/.test(js)&&/Carica copertina/.test(js)&&/Togli copertina/.test(js),'copertina.js: pulsante, selettore file image/*, rimozione');
  const ev=R('eventi.js');chk(/COP\.campo\(/.test(ev)&&/COP\.salva\(/.test(ev),'eventi.js: il modulo evento usa COP.campo e COP.salva');

  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async(w)=>{const c=await b.newContext({serviceWorkers:'block',viewport:{width:w||360,height:800},locale:'it-IT',timezoneId:'Europe/Rome'});const p=await c.newPage();p.on('pageerror',e=>errs.push(e.message));return p};
  const open=async()=>{const p=await ctx();await p.route(/supabase|jsdelivr/,r=>r.abort());await p.goto(BASE);await p.waitForTimeout(900);
    await p.evaluate(({REF})=>{document.body.classList.remove('gate');window._st={up:[],rm:[],saved:[],failUp:false,failSave:false};
      const bucket={upload:async(pa,bl,o)=>{window._st.up.push({pa,size:bl.size,type:bl.type,o});return window._st.failUp?{data:null,error:{message:'new row violates row-level security policy',statusCode:'403'}}:{data:{path:pa},error:null}},
        remove:async(ps)=>{window._st.rm.push(...ps);return{data:[],error:null}},
        getPublicUrl:pa=>({data:{publicUrl:'https://'+REF+'.supabase.co/storage/v1/object/public/copertine/'+pa}})};
      const res=d=>Promise.resolve({data:d,error:null});
      const c={storage:{from:id=>{if(id!=='copertine')throw new Error('bucket sbagliato '+id);return bucket}},
        from:t=>({select:()=>({order:()=>res([])}),update:o=>({eq:()=>{window._st.saved.push(['update',o]);return window._st.failSave?Promise.resolve({error:{message:'violates check constraint'}}):res(null)}}),insert:o=>{window._st.saved.push(['insert',o]);return window._st.failSave?Promise.resolve({error:{message:'violates check constraint'}}):res(null)}}),
        rpc:async()=>({data:null,error:null})};
      DB.remote=DB.remote||{};DB.remote.client=c;DB.status='online'},{REF});return p};
  // immagini di prova generate nel browser
  const mk=(p,o)=>p.evaluate(async o=>{const cv=document.createElement('canvas');cv.width=o.w;cv.height=o.h;const x=cv.getContext('2d');
      const g=x.createLinearGradient(0,0,o.w,o.h);g.addColorStop(0,'#c0392b');g.addColorStop(.5,'#f2b134');g.addColorStop(1,'#14254a');x.fillStyle=g;x.fillRect(0,0,o.w,o.h);
      for(let i=0;i<60;i++){x.fillStyle='hsl('+(i*47%360)+',70%,50%)';x.beginPath();x.arc((i*131)%o.w,(i*89)%o.h,20+(i%7)*9,0,7);x.fill()}
      if(o.alpha){x.clearRect(0,0,o.w/2,o.h/2)}
      let bl=await new Promise(r=>cv.toBlob(r,o.type,.95));let buf=new Uint8Array(await bl.arrayBuffer());
      if(o.exif){const tag=new TextEncoder().encode('Exif\0\0MM GPSLatitude 36.9267 GPSLongitude 14.7255 Make:SECRETPHONE');const len=tag.length+2;
        const seg=new Uint8Array([0xFF,0xE1,len>>8,len&255,...tag]);const out=new Uint8Array(buf.length+seg.length);out.set(buf.slice(0,2));out.set(seg,2);out.set(buf.slice(2),2+seg.length);buf=out}
      window._f=new File([buf],o.name,{type:o.type});return buf.length},o);
  let p=await open();
  // --- ridimensionamento, WebP, EXIF
  const src=await mk(p,{w:3200,h:2000,type:'image/jpeg',name:'grande.jpg',exif:true});
  let r=await p.evaluate(async()=>{const o=await COP.prepara(window._f);const u=new Uint8Array(await o.blob.arrayBuffer());const s=new TextDecoder('latin1').decode(u);const im=await createImageBitmap(o.blob);
    return{w:o.w,h:o.h,iw:im.width,ih:im.height,tipo:o.tipo,bt:o.blob.type,ext:o.ext,size:o.blob.size,exif:/Exif|GPS|SECRETPHONE/.test(s)}});
  chk(r.tipo==='image/webp'&&r.bt==='image/webp'&&r.ext==='webp','prepara: WebP');
  chk(Math.max(r.w,r.h)===1200&&r.iw===r.w&&r.ih===r.h&&Math.abs(r.w/r.h-1.6)<.02,'prepara: lato lungo 1200 px, proporzioni mantenute ('+r.w+'×'+r.h+')');
  chk(r.size<=300*1024&&r.size<src,'prepara: sotto i 300 KB e più piccola dell\'originale ('+Math.round(r.size/1024)+' KB da '+Math.round(src/1024)+' KB)');
  chk(!r.exif,'prepara: EXIF/GPS non presenti nel file ricodificato');
  await mk(p,{w:400,h:300,type:'image/png',name:'piccola.png',alpha:true});
  r=await p.evaluate(async()=>{const o=await COP.prepara(window._f);return{w:o.w,h:o.h,size:o.blob.size}});chk(r.w===400&&r.h===300,'prepara: un\'immagine piccola non viene ingrandita');
  await mk(p,{w:900,h:2400,type:'image/png',name:'verticale.png'});
  r=await p.evaluate(async()=>{const o=await COP.prepara(window._f);return{w:o.w,h:o.h}});chk(r.h===1200&&r.w===450,'prepara: immagine verticale, lato lungo 1200 ('+r.w+'×'+r.h+')');
  // --- rifiuti con messaggi italiani; dettaglio tecnico non mostrato a chi non è staff
  const rif=(mkfile)=>p.evaluate(async mkfile=>{try{await COP.prepara(eval(mkfile));return 'PASSATO'}catch(e){return JSON.stringify({m:e.message,tech:!!e.tech,txt:COP.msg(e)})}},mkfile);
  let x=JSON.parse(await rif("new File(['ciao'],'a.txt',{type:'text/plain'})"));
  chk(/non è un'immagine/.test(x.m)&&x.tech&&!/Dettaglio tecnico/.test(x.txt),'rifiuto: file non immagine → messaggio italiano, nessun dettaglio tecnico per i non-staff');
  x=JSON.parse(await rif("new File(['<svg/>'],'a.svg',{type:'image/svg+xml'})"));chk(/SVG non sono ammesse/.test(x.m),'rifiuto: SVG');
  x=JSON.parse(await rif("new File([new Uint8Array(26*1048576)],'enorme.jpg',{type:'image/jpeg'})"));chk(/troppo pesante/.test(x.m)&&/25 MB/.test(x.m),'rifiuto: file sorgente troppo grande (26 MB)');
  x=JSON.parse(await rif("new File([new Uint8Array(0)],'v.png',{type:'image/png'})"));chk(/vuoto/.test(x.m),'rifiuto: file vuoto');
  x=JSON.parse(await rif("new File([new Uint8Array(5000).fill(7)],'rotta.png',{type:'image/png'})"));chk(/Non riesco ad aprire/.test(x.m),'rifiuto: immagine corrotta');
  x=await p.evaluate(()=>{admin=true;localStorage.setItem('pergioco-mode','admin');const e=new Error('x');e.user='Messaggio';e.tech='storage 403 policy';return COP.msg(e)});chk(/Messaggio/.test(x)&&/Dettaglio tecnico/.test(x)&&/storage 403/.test(x),'dettaglio tecnico (nome storage/errore) visibile allo staff');
  await p.evaluate(()=>{admin=false});
  // --- URL: solo https e solo copertine di questo formato
  x=await p.evaluate(({U1,REF})=>{const b='https://'+REF+'.supabase.co/storage/v1/object/public/copertine/eventi/'+U1+'/';return[COP.isCop(b+'abc123xy.webp'),COP.isCop(b+'abc123xy.jpg'),COP.isCop(b+'abc123xy.png'),
      COP.isCop(b.replace('https','http')+'abc123xy.webp'),COP.isCop(b+'abc123xy.svg'),COP.isCop(b+'../abc123xy.webp'),COP.isCop(b.replace('copertine','profile-photos')+'abc123xy.webp'),COP.isCop('javascript:alert(1)'),COP.isCop(b+'abc123xy.webp"onerror="x'),COP.isCop('https://example.com/a.webp'),COP.isCop(null),
      COP.pathDi(b+'abc123xy.webp?t=1')]},{U1,REF});
  chk(x[0]&&x[1]&&x[2]&&!x.slice(3,11).some(Boolean)&&x[11]==='eventi/'+U1+'/abc123xy.webp','URL copertina: solo https, solo bucket copertine, solo percorso atteso');
  // --- salva(): caricamento, nome file, pulizia
  await mk(p,{w:1600,h:900,type:'image/jpeg',name:'c.jpg'});
  const OLD='https://'+REF+'.supabase.co/storage/v1/object/public/copertine/eventi/'+U1+'/vecchia01.webp';
  x=await p.evaluate(async({U1,OLD})=>{window._st.up=[];window._st.rm=[];const pr=await COP.prepara(window._f);const d={titolo:'T',id:U1};let out='ok';
      try{await COP.salva({mode:'new',pend:pr},d,{id:U1,immagine:OLD},async()=>{})}catch(e){out='ERR '+e.message}await new Promise(r=>setTimeout(r,50));return{out,d,st:window._st}},{U1,OLD});
  chk(x.out==='ok'&&x.st.up.length===1&&/^eventi\/1{8}-2{4}-4333-8444-5{12}\/[a-z0-9]{6,20}\.webp$/.test(x.st.up[0].pa)&&x.st.up[0].type==='image/webp'&&x.st.up[0].o.contentType==='image/webp'&&x.st.up[0].o.upsert===false,'salva: carica in eventi/<id evento>/<codice>.webp con tipo corretto');
  chk(x.d.immagine&&x.d.immagine.includes('/copertine/'+x.st.up[0].pa)&&/^https:\/\//.test(x.d.immagine),'salva: d.immagine = URL pubblico https della copertina');
  chk(x.st.rm.length===1&&/vecchia01\.webp$/.test(x.st.rm[0]),'salva: dopo il salvataggio il file vecchio viene cancellato');
  x=await p.evaluate(async()=>{window._st.up=[];window._st.rm=[];const pr=await COP.prepara(window._f);const d={titolo:'T'};await COP.salva({mode:'new',pend:pr},d,{},async()=>{});return{d,st:window._st}});
  chk(/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(x.d.id||'')&&x.st.up[0].pa.startsWith('eventi/'+x.d.id+'/')&&!x.st.rm.length,'salva: evento nuovo → id creato prima, file in eventi/<quell\'id>/, niente da cancellare');
  x=await p.evaluate(async({U1,OLD})=>{window._st.up=[];window._st.rm=[];const pr=await COP.prepara(window._f);const d={id:U1};let out='ok';
      try{await COP.salva({mode:'new',pend:pr},d,{id:U1,immagine:OLD},async()=>{throw new Error('violates check constraint')})}catch(e){out='errore'}await new Promise(r=>setTimeout(r,50));return{out,up:window._st.up.map(u=>u.pa),rm:window._st.rm}},{U1,OLD});
  chk(x.out==='errore'&&x.up.length===1&&x.rm.length===1&&x.rm[0]===x.up[0],'salva: se il salvataggio fallisce, il file appena caricato viene cancellato e il vecchio resta');
  x=await p.evaluate(async({U1})=>{window._st.failUp=true;window._st.up=[];const pr=await COP.prepara(window._f);let out='';let fn=0;
      try{await COP.salva({mode:'new',pend:pr},{id:U1},{},async()=>{fn++})}catch(e){out=e.message+'|'+(e.tech||'')+'|'+COP.msg(e)}window._st.failUp=false;return{out,fn}},{U1});
  chk(/Non sono riuscito a caricare la copertina/.test(x.out)&&x.fn===0&&/row-level security/.test(x.out.split('|')[1])&&!/Dettaglio tecnico/.test(x.out.split('|')[2]),'salva: caricamento fallito → messaggio amichevole, evento non salvato, errore Storage solo come dettaglio tecnico (staff)');
  x=await p.evaluate(async({U1,OLD})=>{const o={};
      let d={id:U1,immagine:'https://x.example.com/a.png'};window._st.rm=[];await COP.salva({mode:'none'},d,{id:U1,immagine:OLD},async()=>{});o.a={im:d.immagine,rm:window._st.rm.length};
      d={id:U1,immagine:OLD};window._st.rm=[];await COP.salva({mode:'keep',cur:OLD},d,{id:U1,immagine:OLD},async()=>{});o.b={im:d.immagine===OLD,rm:window._st.rm.length};
      d={id:U1,immagine:'https://example.com/n.png'};window._st.rm=[];await COP.salva({mode:'link'},d,{id:U1,immagine:OLD},async()=>{});o.c=window._st.rm.length;
      window._st.rm=[];await COP.salva({mode:'link'},{id:U1,immagine:'https://example.com/n.png'},{id:U1,immagine:'https://example.com/v.png'},async()=>{});o.e=window._st.rm.length;return o},{U1,OLD});
  chk(x.a.im===null&&x.a.rm===1,'salva: copertina tolta → campo vuoto e file cancellato');
  chk(x.b.im&&x.b.rm===0,'salva: copertina invariata → nessuna cancellazione');
  chk(x.c===1,'salva: copertina sostituita da un link → file vecchio cancellato');
  chk(x.e===0,'salva: un link esterno vecchio non genera cancellazioni');
  x=await p.evaluate(async({U1,REF})=>{window._st.rm=[];const a=await COP.togli('https://example.com/eventi/'+U1+'/abcdef.webp');const b=await COP.togli('https://'+REF+'.supabase.co/storage/v1/object/public/profile-photos/'+U1+'/avatar.webp');const c=await COP.togli(null);
      return{a,b,c,rm:window._st.rm}},{U1,REF});chk(!x.a&&!x.b&&!x.c&&!x.rm.length,'togli: non cancella nulla fuori dal bucket copertine');
  await p.close();
  // --- campo nel modulo: anteprima, scegli, togli, errori
  p=await open();
  await p.evaluate(({U1})=>{const f=document.createElement('form');f.id='tf';f.innerHTML='<label>Link</label><input name="immagine" type="url" value="">';document.body.append(f);
      window._h=COP.campo(f,{id:U1,immagine:null})},{U1});
  chk(await p.isVisible('.copbtn')&&(await p.textContent('.copbtn')).trim()==='Carica copertina'&&await p.evaluate(()=>document.querySelector('.copfile').accept==='image/*'&&document.querySelector('.coprev').hidden),'campo: «Carica copertina», selettore image/*, nessuna anteprima all\'inizio');
  await mk(p,{w:2400,h:1500,type:'image/jpeg',name:'x.jpg'});
  const buf=await p.evaluate(async()=>Array.from(new Uint8Array(await window._f.arrayBuffer())));
  await p.setInputFiles('.copfile',{name:'locandina.jpg',mimeType:'image/jpeg',buffer:Buffer.from(buf)});await p.waitForTimeout(1500);
  chk(await p.isVisible('.coprev img')&&/^blob:/.test(await p.getAttribute('.coprev img','src'))&&/Nuova copertina/.test(await p.textContent('.coplab'))&&/KB/.test(await p.textContent('.coplab')),'campo: scelta file → anteprima (blob) e peso');
  chk(await p.evaluate(()=>document.querySelector('[name=immagine]').readOnly&&window._h.mode==='new'&&window._h.pend.blob.size<=300*1024),'campo: link bloccato, copertina pronta ≤ 300 KB');
  chk((await p.textContent('.copbtn')).includes('un\'altra immagine'),'campo: il pulsante diventa «Scegli un\'altra immagine»');
  await p.click('.copdel');await p.waitForTimeout(200);
  chk(await p.evaluate(()=>document.querySelector('.coprev').hidden&&!document.querySelector('[name=immagine]').readOnly&&window._h.mode==='none'&&!window._h.pend),'campo: «Togli copertina» → anteprima via, link di nuovo libero');
  await p.setInputFiles('.copfile',{name:'note.txt',mimeType:'text/plain',buffer:Buffer.from('ciao')});await p.waitForTimeout(500);
  chk(await p.isVisible('.coperr')&&/non è un'immagine/.test(await p.textContent('.coperr'))&&!/Dettaglio tecnico/.test(await p.textContent('.coperr')),'campo: file sbagliato → messaggio amichevole sotto il pulsante (nessun dettaglio tecnico ai non-staff)');
  await p.evaluate(()=>{admin=true;localStorage.setItem('pergioco-mode','admin')});
  await p.setInputFiles('.copfile',{name:'note.txt',mimeType:'text/plain',buffer:Buffer.from('ciao')});await p.waitForTimeout(500);
  chk(/Dettaglio tecnico/.test(await p.textContent('.coperr')),'campo: lo staff vede anche il dettaglio tecnico');
  await p.evaluate(()=>{const i=document.querySelector('[name=immagine]');i.value='javascript:alert(1)';i.dispatchEvent(new Event('change'))});await p.waitForTimeout(200);
  chk(await p.evaluate(()=>document.querySelector('.coprev').hidden&&!window._xss),'campo: un link non https non genera anteprima');
  await p.evaluate(({U1,REF})=>{document.getElementById('tf').remove();const f=document.createElement('form');f.id='tf2';f.innerHTML='<input name="immagine" type="url" value="x">';document.body.append(f);
      window._h2=COP.campo(f,{id:U1,immagine:'https://'+REF+'.supabase.co/storage/v1/object/public/copertine/eventi/'+U1+'/abcdef12.webp'})},{U1,REF});
  chk(await p.evaluate(()=>window._h2.mode==='keep'&&document.querySelector('#tf2 [name=immagine]').value===''&&document.querySelector('#tf2 .coprev img').src.includes('/copertine/eventi/')),'campo: modifica di un evento con copertina caricata → anteprima, link vuoto');
  chk((await p.textContent('#tf2 .copbtn')).trim()==='Cambia copertina','campo: «Cambia copertina»');
  await p.screenshot({path:'/tmp/v41273-copertina-campo.png'});await p.close();
  // --- integrazione nel modulo evento (evForm): carica al «Salva», id dell'evento nel percorso
  const evf=async(e)=>{const q=await open();await q.evaluate(e=>{admin=true;localStorage.setItem('pergioco-mode','admin');const iso=h=>new Date(Date.now()+h*36e5).toISOString();
      evForm(Object.assign({titolo:'Serata',descrizione:null,luogo:null,inizio:iso(72),chiusura:iso(48),posti:10,solo_soci:false,torneo:false,quota:null,caparra:null,max_ospiti:0,quota_ospiti:null,immagine:null},e))},e);await q.waitForTimeout(500);return q};
  p=await evf({id:U1});
  chk(await p.isVisible('#evf .copbtn')&&await p.$('#evf [name=immagine]')!==null,'modulo evento: «Carica copertina» accanto al campo link');
  await mk(p,{w:1800,h:1200,type:'image/jpeg',name:'m.jpg'});
  const bf=await p.evaluate(async()=>Array.from(new Uint8Array(await window._f.arrayBuffer())));
  await p.setInputFiles('#evf .copfile',{name:'m.jpg',mimeType:'image/jpeg',buffer:Buffer.from(bf)});await p.waitForTimeout(1500);
  chk((await p.evaluate(()=>window._st.up.length))===0,'modulo evento: scegliendo il file non si carica ancora nulla (solo al Salva)');
  await p.click('#evf button.p');await p.waitForTimeout(1200);
  x=await p.evaluate(()=>({up:window._st.up.map(u=>u.pa),saved:window._st.saved}));
  chk(x.up.length===1&&x.up[0].startsWith('eventi/'+U1+'/')&&x.saved.length===1&&x.saved[0][0]==='update'&&x.saved[0][1].id===U1&&x.saved[0][1].immagine.endsWith('/copertine/'+x.up[0]),'modulo evento: Salva carica il file e salva l\'URL pubblico nell\'evento esistente');
  await p.close();
  p=await evf({});
  await mk(p,{w:1000,h:700,type:'image/png',name:'n.png'});
  const bf2=await p.evaluate(async()=>Array.from(new Uint8Array(await window._f.arrayBuffer())));
  await p.setInputFiles('#evf .copfile',{name:'n.png',mimeType:'image/png',buffer:Buffer.from(bf2)});await p.waitForTimeout(1500);
  await p.fill('#evf [name=titolo]','Nuovo con copertina');await p.click('#evf button.p');await p.waitForTimeout(1200);
  x=await p.evaluate(()=>({up:window._st.up.map(u=>u.pa),saved:window._st.saved}));
  chk(x.up.length===1&&x.saved.length===1&&x.saved[0][0]==='insert'&&/^[0-9a-f-]{36}$/.test(x.saved[0][1].id)&&x.up[0].startsWith('eventi/'+x.saved[0][1].id+'/')&&/^https:\/\//.test(x.saved[0][1].immagine),'modulo evento: nuovo evento → id creato prima, file in eventi/<id>/, insert con id e URL');
  await p.close();
  p=await evf({id:U1,titolo:'Con link',immagine:'https://example.com/loc.png'});
  await p.click('#evf button.p');await p.waitForTimeout(800);
  x=await p.evaluate(()=>({up:window._st.up.length,saved:window._st.saved}));
  chk(x.up===0&&x.saved.length===1&&x.saved[0][1].immagine==='https://example.com/loc.png','modulo evento: con il solo link nulla viene caricato e il link resta com\'è');
  await p.close();
  p=await evf({id:U1,immagine:'https://'+REF+'.supabase.co/storage/v1/object/public/copertine/eventi/'+U1+'/vecchia01.webp'});
  chk(await p.isVisible('#evf .coprev')&&(await p.getAttribute('#evf .coprev img','src')).includes('/copertine/eventi/'),'modulo evento: copertina caricata mostrata in anteprima (con «Togli copertina» anche se l immagine non si carica)');
  await p.click('#evf .copdel');await p.click('#evf button.p');await p.waitForTimeout(1000);
  x=await p.evaluate(()=>({rm:window._st.rm,saved:window._st.saved}));
  chk(x.saved.length===1&&x.saved[0][1].immagine===null&&x.rm.length===1&&/vecchia01\.webp$/.test(x.rm[0]),'modulo evento: «Togli copertina» + Salva → campo vuoto e file cancellato');
  await p.close();
  chk(!errs.length,'nessun errore JS: '+errs.join(' | '));
  await b.close();console.log('v41.27.3-copertine: '+ok+'/'+n);process.exit(ok===n?0:1)})().catch(e=>{console.log('ERR',e);process.exit(1)});
