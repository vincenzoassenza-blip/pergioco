// node tests/v41.27.2-evento-badge.test.js — v41.27.2: avviso nuovi badge, «Chiudi/Riapri evento» (staff), «Condividi», pagina pubblica evento.html, migrazione
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');const fs=require('fs'),path=require('path');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const X='<img src=x onerror=window._xss=1>';
const BASE='http://localhost:'+P(8799)+'/';
const seed=async(p,o)=>{
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  await p.goto(BASE);await p.waitForTimeout(900);
  await p.evaluate(o=>{
    document.body.classList.remove('gate');localStorage.clear();sessionStorage.clear();localStorage.setItem('pg-hint-nav:41.23:u1','1');
    const staff=!!o.staff;admin=staff;localStorage.setItem('pergioco-mode',staff?'admin':'socio');
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'A.',active:true,userId:'u1'},{id:'m2',nome:'Marco',cognome:'R.',active:true}];
    const iso=h=>new Date(Date.now()+h*36e5).toISOString();
    window._EVS=(o.ev||[]).map(e=>Object.assign({id:'e1',titolo:'Serata giochi',descrizione:null,luogo:'Sede',immagine:null,inizio:iso(-1),chiusura:iso(-2),posti:20,solo_soci:false,torneo:false,annullato:false,quota:null,caparra:null,quota_ospiti:null,max_ospiti:0,concluso_il:null,concluso_da:null},e));
    window._rpc=[];window._bv=o.bv||{inizializzato:true,chiavi:[]};
    DB.games=async()=>[];DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];
    const res=d=>Promise.resolve({data:d,error:null});
    const q=t=>{const d=()=>t==='eventi'?window._EVS:[];const r={select:()=>r,eq:()=>r,order:()=>res(d()),then:f=>f({data:d(),error:null})};return r};
    const client={rpc:async(fn,a)=>{window._rpc.push([fn,a]);
      if(fn==='evento_info')return{data:{occupati:3,attesa:0,presenti:2,nomi:[]},error:null};
      if(fn==='evento_squadra_info')return{data:{squadra:[],grazie:0,mio:false,puo:false,iniziato:true,svolto:true},error:null};
      if(fn==='socio_contributi')return{data:o.contrib||{n:0,eventi:[],fam:{},grazie:0,svolti:0},error:null};
      if(fn==='evento_presenze')return{data:o.pz||{eventi:0,tornei:0},error:null};
      if(fn==='badge_visti_leggi')return{data:window._bv,error:null};
      if(fn==='badge_visti_segna'){window._bv={inizializzato:true,chiavi:[...new Set([...(window._bv.chiavi||[]),...a.p_chiavi])]};return{data:{nuove:a.p_chiavi.length},error:null}}
      if(fn==='evento_chiudi'){window._EVS[0].concluso_il=new Date().toISOString();window._EVS[0].concluso_da='staff@example.com';return{data:{},error:null}}
      if(fn==='evento_riapri'){window._EVS[0].concluso_il=null;return{data:null,error:null}}
      return{data:null,error:null}},from:q,storage:{from:()=>({createSignedUrls:async()=>({data:[],error:null})})}};
    const R=DB.remote||{};R.user=async()=>({id:'u1',email:'socio@example.com'});R.isAdmin=async()=>staff;R.modCached=false;R.adminCached=staff;R.client=client;
    DB.remote=R;DB.status='online';EV.mine=async()=>[];
    if(typeof PS!=='undefined')PS.d={me:'m1',badges:[]};
    {const av=document.getElementById('avbtn');if(av)av.hidden=false}
  },o);
  await p.waitForTimeout(300);
};
const rpcs=p=>p.evaluate(()=>window._rpc.map(x=>x[0]));
(async()=>{
  // --- migrazione: regole di sicurezza
  const sql=fs.readFileSync(path.join(__dirname,'../supabase/migrate-v41.27.2.sql'),'utf8');
  chk(/alter table public\.badge_visti enable row level security/.test(sql)&&/revoke all on table public\.badge_visti from public, anon, authenticated/.test(sql)&&!/create policy/i.test(sql),'sql: badge_visti con RLS e senza accesso diretto');
  const body=f=>{const m=sql.split(new RegExp('function public\\.'+f+'\\(','i'))[1]||'';return m.split(/\$\$;|\$function\$;/)[0]};
  for(const f of ['badge_visti_leggi','badge_visti_segna','evento_chiudi','evento_riapri']){const b=body(f);chk(/security definer set search_path = public/.test(b),'sql: '+f+' security definer + search_path');chk(/require_privacy_ok\(\)/.test(b),'sql: '+f+' privacy');
    chk(new RegExp('revoke all on function public\\.'+f+'\\([^)]*\\) from public, anon, authenticated').test(sql)&&new RegExp('grant execute on function public\\.'+f+'\\([^)]*\\) to authenticated, service_role').test(sql),'sql: '+f+' solo authenticated')}
  for(const f of ['evento_chiudi','evento_riapri'])chk(/is_staff\(\)/.test(body(f))&&/ev_log\(/.test(body(f)),'sql: '+f+' solo staff con audit');
  chk(/require_active_member\(\)/.test(body('badge_visti_leggi'))&&/cardinality\(p_chiavi\)>300/.test(body('badge_visti_segna')),'sql: badge solo il proprio socio, max 300 chiavi');
  const pub=body('evento_pubblico');
  chk(/not coalesce\(e\.solo_soci,false\)/.test(pub)&&/not coalesce\(e\.annullato,false\)/.test(pub)&&/e\.id=p_id/.test(pub)&&!/quota|posti|member|evento_pren|evento_squadra/.test(pub),'sql: evento_pubblico solo per id, aperti a tutti, campi minimi');
  chk(/grant execute on function public\.evento_pubblico\(uuid\) to anon/.test(sql),'sql: evento_pubblico concessa ad anon');
  chk(/concluso_il is not null or exists\(select 1 from public\.evento_pren p where p\.evento_id=e\.id and p\.presente\)/.test(body('ev_svolto')),'sql: svolto = concluso o almeno un presente');
  chk(/Evento concluso: prenotazioni chiuse/.test(body('evento_prenota'))&&/ev_non_concluso/.test(body('evento_staff'))&&/ev_non_concluso/.test(body('evento_squadra_aggiungi')),'sql: blocchi sugli eventi conclusi');
  const sch=fs.readFileSync(path.join(__dirname,'../supabase/install/schema.sql'),'utf8');chk(sch.includes(sql.trim().split('\n').slice(-3).join('\n')),'schema.sql contiene la migrazione 41.27.2');
  const html=fs.readFileSync(path.join(__dirname,'../evento.html'),'utf8');
  chk(/Content-Security-Policy" content="default-src 'self'; script-src 'self';/.test(html)&&!/unsafe-inline|unsafe-eval|jsdelivr/.test(html),'evento.html: CSP stretta, nessuno script esterno');
  chk(/property="og:title"/.test(html)&&/property="og:image"/.test(html),'evento.html: meta OG generici');
  const pubjs=fs.readFileSync(path.join(__dirname,'../evento-pub.js'),'utf8');chk(!/innerHTML|insertAdjacentHTML|document\.write/.test(pubjs),'evento-pub.js: niente HTML con dati');
  const pt=fs.readFileSync(path.join(__dirname,'../scripts/publish-test.sh'),'utf8');chk(/evento\.html/.test(pt)&&/noindex/.test(pt),'publish-test: evento.html con noindex e CSP di test');

  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async(w)=>{const c=await b.newContext({serviceWorkers:'block',viewport:{width:w||360,height:800},locale:'it-IT',timezoneId:'Europe/Rome'});const p=await c.newPage();p.on('pageerror',e=>errs.push(e.message));return p};
  let p,t;
  // --- staff: evento iniziato → «Chiudi evento», conferma, RPC
  p=await ctx();await seed(p,{staff:true,ev:[{}]});await p.evaluate(()=>openEvent('e1'));await p.waitForTimeout(1200);
  chk(await p.isVisible('#evchiudi')&&await p.isVisible('#evshare')&&!(await p.$('#evriapri')),'staff: «Chiudi evento» e «Condividi» su evento iniziato');
  await p.click('#evchiudi');await p.waitForTimeout(300);t=await p.evaluate(()=>(document.querySelector('.mdl .mtx')||{}).textContent||'');
  chk(/passerà tra gli eventi passati/.test(t)&&/Grazie/.test(t),'conferma chiusura spiega le conseguenze');
  await p.click('.mdl [data-k="1"]');await p.waitForTimeout(800);chk((await rpcs(p)).includes('evento_chiudi'),'chiusura chiama evento_chiudi');
  await p.close();
  // --- staff: evento concluso
  p=await ctx();await seed(p,{staff:true,ev:[{concluso_il:new Date().toISOString(),concluso_da:'staff@example.com',inizio:new Date(Date.now()-36e5).toISOString(),chiusura:new Date(Date.now()+36e5).toISOString()}]});
  await p.evaluate(()=>openEvent('e1'));await p.waitForTimeout(1200);
  t=await p.evaluate(()=>document.querySelector('.mbox').innerText);
  chk(/Concluso/.test(t)&&/Evento concluso: prenotazioni chiuse/.test(t)&&!(await p.$('#evbook'))&&!(await p.$('#evchiudi')),'concluso: etichetta, niente prenota né chiudi');
  chk(await p.isVisible('#evriapri')&&await p.evaluate(()=>document.querySelector('#evedit').disabled),'concluso: «Riapri evento», «Modifica» disattivato');
  await p.click('#evriapri');await p.waitForTimeout(300);await p.click('.mdl [data-k="1"]');await p.waitForTimeout(800);chk((await rpcs(p)).includes('evento_riapri'),'riapertura chiama evento_riapri');
  await p.close();
  // --- socio: evento futuro → niente Chiudi; concluso → non tra i prossimi
  p=await ctx();await seed(p,{ev:[{inizio:new Date(Date.now()+48*36e5).toISOString(),chiusura:new Date(Date.now()+24*36e5).toISOString()},{id:'e2',titolo:'ZZ chiuso',concluso_il:new Date().toISOString()}]});
  await p.evaluate(()=>go('eventi'));await p.waitForTimeout(1500);t=await p.evaluate(()=>document.querySelector('#view,main')?document.body.innerText:'');
  chk(/Serata giochi/.test(t)&&!/ZZ chiuso/.test(t),'evento concluso non compare tra i prossimi');
  await p.evaluate(()=>openEvent('e1'));await p.waitForTimeout(1000);chk(!(await p.$('#evchiudi'))&&await p.isVisible('#evshare'),'socio: niente «Chiudi evento», sì «Condividi»');
  // --- Condividi: link e menu
  const L=await p.evaluate(()=>({o:EVSH.link({id:'abc',solo_soci:false}),s:EVSH.link({id:'abc',solo_soci:true}),ts:EVSH.testo({id:'abc',titolo:'T',inizio:new Date().toISOString(),solo_soci:true})}));
  chk(/\/evento\.html\?id=abc$/.test(L.o)&&/\/#eventi\/abc$/.test(L.s)&&/riservato ai soci/.test(L.ts),'link: pagina pubblica per aperti a tutti, app per solo soci (detto nel testo)');
  await p.evaluate(X=>{document.querySelectorAll('.mdl').forEach(x=>x.remove());EVSH.menu({id:'e1',titolo:X,inizio:new Date().toISOString(),luogo:X,solo_soci:false})},X);await p.waitForTimeout(400);
  const hs=await p.evaluate(()=>[...document.querySelectorAll('.shlist a')].map(a=>a.href));
  chk(hs.length===5&&/^https:\/\/wa\.me\/\?text=/.test(hs[0])&&/^https:\/\/t\.me\/share\/url\?url=/.test(hs[1])&&/facebook\.com\/sharer/.test(hs[2])&&/^https:\/\/x\.com\/intent\/post/.test(hs[3])&&/^mailto:/.test(hs[4]),'menu: WhatsApp, Telegram, Facebook, X, Email');
  chk(await p.isVisible('#shcopy'),'menu: Copia link');
  chk(await p.evaluate(()=>!window._xss&&!document.querySelector('.shprev img')),'menu: titolo ostile non eseguito');
  await p.close();
  // --- avviso badge: prima volta registra senza avviso
  p=await ctx();await seed(p,{ev:[],contrib:{n:1,eventi:[],fam:{braccio:1},grazie:0,svolti:1},pz:{eventi:2,tornei:1},bv:{inizializzato:false,chiavi:[]}});
  await p.waitForTimeout(9000);
  let s=await p.evaluate(()=>({seg:window._rpc.filter(x=>x[0]==='badge_visti_segna').map(x=>x[1].p_chiavi),dlg:!!document.querySelector('#pgbdg')}));
  chk(s.seg.length===1&&s.seg[0].includes('sq:pv')&&s.seg[0].includes('sq:braccio:1')&&s.seg[0].includes('ev:torneo')&&!s.dlg,'prima volta: registra tutti i badge senza avviso');
  await p.close();
  // --- avviso: due nuovi (uno già visto), aspetta che non ci siano altri avvisi
  p=await ctx();await seed(p,{ev:[],contrib:{n:5,eventi:[],fam:{ideatore:5},grazie:0,svolti:1},pz:{eventi:2,tornei:1},bv:{inizializzato:true,chiavi:['ev:torneo','sq:pv']}});
  await p.evaluate(()=>{const d=document.createElement('div');d.className='mdl';d.id='altro';document.body.append(d)});
  await p.waitForTimeout(8000);chk(!(await p.$('#pgbdg')),'avviso badge: aspetta che gli altri avvisi siano chiusi');
  await p.evaluate(()=>document.getElementById('altro').remove());await p.waitForTimeout(5000);
  s=await p.evaluate(()=>{const d=document.querySelector('#pgbdg');return{t:d?d.innerText:'',seg:window._rpc.filter(x=>x[0]==='badge_visti_segna').map(x=>x[1].p_chiavi)}});
  chk(/Nuovo badge!/.test(s.t)&&/Ideatore/.test(s.t)&&/Argento/.test(s.t)&&!/Bronzo/.test(s.t),'avviso: un badge (Ideatore, solo il livello più alto: Argento)');
  chk(s.seg.length===1&&s.seg[0].sort().join()==='sq:ideatore:1,sq:ideatore:2','avviso: segna come visti solo i nuovi');
  await p.screenshot({path:'/tmp/v41272-badge.png'});
  await p.click('#pgbdg .pgbbt .p');await p.waitForTimeout(800);chk(!(await p.$('#pgbdg')),'«Vedi i badge» chiude l\'avviso');
  await p.close();
  // --- avviso: niente se nulla di nuovo; badge riottenuto non rimostrato
  p=await ctx();await seed(p,{ev:[],contrib:{n:1,eventi:[],fam:{braccio:1},grazie:0,svolti:1},pz:{eventi:0,tornei:0},bv:{inizializzato:true,chiavi:['ev:torneo','sq:pv','sq:braccio:1']}});
  await p.waitForTimeout(9000);chk(!(await p.$('#pgbdg'))&&!(await rpcs(p)).includes('badge_visti_segna'),'nessun nuovo badge: nessun avviso');
  t=await p.evaluate(()=>AVB.compatta([{f:'a',lv:1,k:'a1'},{f:'a',lv:3,k:'a3'},{f:'b',lv:0,k:'b'}]).map(x=>x.k).join());chk(t==='a3,b','compatta: livello più alto per famiglia');
  await p.close();
  // --- pagina pubblica
  const UID='11111111-2222-4333-8444-555555555555';
  const pubPage=async(data,status,id)=>{const q=await ctx();await q.route(/jsdelivr/,r=>r.abort());
    await q.route(/\/rest\/v1\/rpc\/evento_pubblico/,r=>{q._body=r.request().postData();r.fulfill({status:status||200,contentType:'application/json',body:JSON.stringify(data)})});
    await q.goto(BASE+'evento.html?id='+(id||UID));await q.waitForTimeout(1200);return q};
  p=await pubPage({titolo:'Serata '+X,inizio:'2026-12-11T20:00:00Z',luogo:'Sede '+X,descrizione:'Riga 1\n'+X,immagine:null,concluso:false});
  t=await p.evaluate(()=>document.body.innerText);
  chk(/Serata <img/.test(t)&&/Venerdì 11 dicembre 2026, ore 21:00/.test(t)&&/Vuoi partecipare\?/.test(t),'pagina pubblica: titolo, data/ora in italiano, invito');
  chk(await p.evaluate(()=>!window._xss&&!document.querySelector('main img[src="x"]')),'pagina pubblica: testo ostile non eseguito');
  chk(!/quota|posti|prenotat|partecipant/i.test(t.replace(/Le prenotazioni si fanno/,'')),'pagina pubblica: niente quote, posti o partecipanti');
  chk(JSON.parse(p._body||'{}').p_id===UID,'pagina pubblica: chiede solo per id');
  await p.screenshot({path:'/tmp/v41272-pub.png',fullPage:true});await p.close();
  p=await pubPage(null);t=await p.evaluate(()=>document.body.innerText);chk(/Evento non disponibile/.test(t)&&/E-EVPUB-404/.test(t),'pagina pubblica: evento solo soci/annullato → non disponibile');await p.close();
  p=await pubPage(null,200,'nonvalido');t=await p.evaluate(()=>document.body.innerText);chk(/E-EVPUB-ID/.test(t),'pagina pubblica: id non valido');await p.close();
  chk(!errs.length,'nessun errore JS: '+errs.join(' | '));
  await b.close();console.log(`v41.27.2: ${ok}/${n}`);process.exit(ok===n?0:1)})().catch(e=>{console.log('ERR',e);process.exit(1)});
