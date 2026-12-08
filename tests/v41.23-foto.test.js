// node tests/v41.23-foto.test.js — BP-13 foto profilo private: URL firmati in cache, niente EXIF, nomi nuovi, pulizia file vecchi
const P=n=>n+(+process.env.PGT_BASE||0); // porta spostata dal lanciatore per girare in parallelo (PGT_BASE=0 = porte originali)
const pw=require('playwright-core');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:430,height:900},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();
  p.on('pageerror',e=>errs.push(e.message));
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  // le foto firmate rispondono con una PNG vera (1x1), il resto di Supabase resta bloccato
  const PNG=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==','base64');
  await p.route(/\/storage\/v1\/object\/sign\/profile-photos\//,r=>r.fulfill({status:200,contentType:'image/png',body:PNG}));
  await p.goto('http://localhost:'+P(8799)+'/');await p.waitForTimeout(900);
  const U='0a1b2c3d-1111-4222-8333-444455556666';
  const r=await p.evaluate(async U=>{
    const out={};
    window.PERGIOCO_CONFIG=Object.assign({},window.PERGIOCO_CONFIG||{},{supabaseUrl:'https://abcdefghijklmnopqrst.supabase.co'});
    const O='https://abcdefghijklmnopqrst.supabase.co';
    out.pathOk=photoPath(U+'/avatar-abc123.webp');
    out.legacy=photoPath(O+'/storage/v1/object/public/profile-photos/'+U+'/avatar.webp');
    out.foreign=photoPath('https://evil.example/storage/v1/object/public/profile-photos/'+U+'/avatar.webp');
    out.trav=photoPath(U+'/../x/avatar.webp');
    out.js=photoPath('javascript:alert(1)');
    out.sigOk=signedOk(O+'/storage/v1/object/sign/profile-photos/'+U+'/avatar-abc123.webp?token=abcdefghijklmnopqrstuvwxyz.123',U+'/avatar-abc123.webp');
    out.sigEvil=signedOk('https://evil.example/storage/v1/object/sign/profile-photos/'+U+'/avatar-abc123.webp?token=abcdefghijklmnopqrstuvwxyz.123',U+'/avatar-abc123.webp');
    out.sigExtra=signedOk(O+'/storage/v1/object/sign/profile-photos/'+U+'/avatar-abc123.webp?token=abcdefghijklmnopqrstuvwxyz.123&x=1',U+'/avatar-abc123.webp');
    // firma in background, poi il segnaposto diventa foto
    window._sig=[];
    DB.remote=DB.remote||{};
    DB.remote.signPhotos=async(ps,ttl)=>{window._sig.push({ps,ttl});return ps.map(x=>({path:x,signedUrl:O+'/storage/v1/object/sign/profile-photos/'+x+'?token=abcdefghijklmnopqrstuvwxyz.'+x.length,error:null}))};
    fotoForget();
    const m={id:'m1',nome:'Anna',cognome:'Bi',photoUrl:U+'/avatar-abc123.webp',photoRev:'7'};
    const m2={id:'m2',nome:'Carlo',cognome:'De',photoUrl:O+'/storage/v1/object/public/profile-photos/'+U+'/avatar.webp'};
    const box=document.createElement('div');box.id='tbox';box.innerHTML=avatarHtml(m,40)+avatarHtml(m2,28);document.body.append(box);
    out.firstImg=box.querySelectorAll('img').length;out.placeholders=box.querySelectorAll('[data-fp]').length;
    await new Promise(r=>setTimeout(r,300));
    out.calls=window._sig.length;out.batch=window._sig[0]&&window._sig[0].ps.length;out.ttl=window._sig[0]&&window._sig[0].ttl;
    out.imgs=[...box.querySelectorAll('img.avimg')].map(i=>i.getAttribute('src'));
    out.cached=photoUrlOk(m.photoUrl);
    out.again=avatarHtml(m,40);
    out.session=!!sessionStorage.getItem('pg-foto');
    // EXIF: JPEG con segmento APP1 «Exif» + GPS -> dopo processAvatar non c'è più
    const c=document.createElement('canvas');c.width=600;c.height=400;const g=c.getContext('2d');g.fillStyle='#c33';g.fillRect(0,0,600,400);
    const jb=await new Promise(r=>c.toBlob(r,'image/jpeg',.9));const ju=new Uint8Array(await jb.arrayBuffer());
    const exif=new TextEncoder().encode('Exif\0\0MM\0*GPSLatitude 37.0 Ragusa SEGRETO');const seg=new Uint8Array(4+exif.length);seg[0]=0xff;seg[1]=0xe1;const L=exif.length+2;seg[2]=L>>8;seg[3]=L&255;seg.set(exif,4);
    const withExif=new Uint8Array(ju.length+seg.length);withExif.set(ju.slice(0,2),0);withExif.set(seg,2);withExif.set(ju.slice(2),2+seg.length);
    const txt=u=>new TextDecoder('latin1').decode(u);
    out.inHasExif=/Exif/.test(txt(withExif))&&/SEGRETO/.test(txt(withExif));
    const outBlob=await processAvatar(new File([withExif],'foto.jpg',{type:'image/jpeg'}));
    const ob=new Uint8Array(await outBlob.arrayBuffer());
    out.outExif=/Exif|SEGRETO|GPSLatitude/.test(txt(ob));out.outSize=ob.length;out.outType=outBlob.type;
    // upload: nome nuovo, niente upsert; pulizia: tiene solo quello in uso
    const calls={up:[],rm:[]};
    const store={upload:async(path,blob,o)=>{calls.up.push({path,o});return{error:null}},list:async()=>({data:[{name:'avatar.webp'},{name:'avatar-old111.jpg'},{name:'avatar-keep22.webp'}]}),remove:async ps=>{calls.rm.push(ps);return{error:null}},createSignedUrls:async()=>({data:[],error:null})};
    const R=Object.create(Object.getPrototypeOf(DB.remote)||{});
    const src=window.SB||null;
    const fake={user:async()=>({id:U}),client:{storage:{from:()=>store},rpc:async()=>({data:[U+'/avatar-orfano1.webp','../x'],error:null})}};
    const sbObj=(typeof SupabaseAdapter!=='undefined'?SupabaseAdapter:null);
    out.hasSB=!!sbObj;
    if(sbObj){
      out.path=await sbObj.uploadPhoto.call(Object.assign({},sbObj,fake),outBlob);
      await sbObj.removePhotoFile.call(Object.assign({},sbObj,fake),U+'/avatar-keep22.webp');
      out.n=await sbObj.photoCleanup.call(Object.assign({},sbObj,fake));
    }
    out.up=calls.up;out.rm=calls.rm;
    return out},U);
  chk(r.pathOk===U+'/avatar-abc123.webp','percorso valido accettato');
  chk(r.legacy===U+'/avatar.webp','vecchio URL pubblico -> percorso (compatibilità)');
  chk(r.foreign===''&&r.trav===''&&r.js==='','host estranei, traversal e javascript: rifiutati');
  chk(!!r.sigOk&&r.sigEvil===''&&r.sigExtra==='','URL firmato solo dello storage dell\'app e col solo token');
  chk(r.firstImg===0&&r.placeholders===2,'prima della firma: iniziali come segnaposto');
  chk(r.calls===1&&r.batch===2&&r.ttl===3600,'una sola richiesta per tutte le foto, scadenza 1 ora');
  chk(r.imgs.length===2&&r.imgs.every(s=>/\/object\/sign\/profile-photos\//.test(s)&&/\?token=/.test(s)&&!/[?&]v=/.test(s)),'segnaposto -> foto firmata');
  chk(/\/object\/sign\//.test(r.cached)&&/<img class="avimg"/.test(r.again),'cache: la seconda volta la foto è subito pronta');
  chk(r.session,'cache in sessionStorage (solo per la sessione)');
  chk(r.inHasExif&&!r.outExif&&r.outSize>0&&/image\/(webp|jpeg)/.test(r.outType),'EXIF/GPS tolti dalla ricodifica');
  if(r.hasSB){
    chk(new RegExp('^'+U+'/avatar-[a-z0-9]{8}\\.(webp|jpg)$').test(r.path)&&r.up[0]&&r.up[0].o.upsert===false,'upload: nome nuovo, niente sovrascrittura');
    chk(r.rm[0]&&r.rm[0].length===2&&!r.rm[0].includes(U+'/avatar-keep22.webp'),'cambio foto: via i file vecchi, resta quello in uso');
    chk(r.n===1&&r.rm[1]&&r.rm[1].length===1,'pulizia admin: solo percorsi validi');
  }else chk(false,'SB non esposto');
  chk(!errs.length,'nessun errore JS: '+errs.join(' | '));
  await b.close();
  console.log(`v41.23 foto: ${ok}/${n}`);process.exit(ok===n?0:1);
})().catch(e=>{console.error(e);process.exit(1)});
