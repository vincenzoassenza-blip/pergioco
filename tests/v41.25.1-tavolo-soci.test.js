// node tests/v41.25.1-tavolo-soci.test.js — BUG: chi apre il tavolo, registrando la partita, non vedeva i soci che si erano seduti dopo
// l'ultimo avvio dell'app (la copia locale dei tavoli era vecchia). Ora «Chiudi e registra», «Ospite» e «Giocatori al tavolo» rileggono il tavolo dal server;
// al ritorno nell'app (dopo >30 s) i dati si aggiornano. Qui il database è simulato a livello di SupabaseAdapter (client e copia locale finti).
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core'),fs=require('fs'),path=require('path'),http=require('http');
const ROOT=path.join(__dirname,'..');
const PORT=P(8947);const BASE=`http://127.0.0.1:${PORT}/`;
let ok=0,n=0;const chk=(c,m)=>{n++;if(c){ok++;console.log('OK',m)}else{console.error('FAIL',m);process.exitCode=1}};
const W=ms=>new Promise(r=>setTimeout(r,ms));
const MIME={'.js':'text/javascript','.css':'text/css','.html':'text/html','.json':'application/json','.png':'image/png','.svg':'image/svg+xml','.woff2':'font/woff2'};
const srv=http.createServer((q,r)=>{let pth=decodeURIComponent((q.url||'/').split('?')[0]);if(pth==='/')pth='/index.html';
  fs.readFile(path.join(ROOT,pth),(e,b)=>{if(e){r.writeHead(404);r.end();return}r.writeHead(200,{'content-type':MIME[path.extname(pth)]||'application/octet-stream'});r.end(b)})});
const TYPES=[{id:'board',nome:'Gioco da tavolo',icona:'🎲',sort:10,attivo:true,capacity_default:5,kind:'board'}];

// Il server ha già 2 giocatori (host + Giulia); la copia locale dell'host ne ha 1. opt.fail = la lettura dal server fallisce (offline).
const seed=async(p,opt={})=>{
  await p.evaluate(({opt,TYPES})=>{
    document.body.classList.remove('gate');localStorage.clear();
    admin=false;localStorage.setItem('pergioco-mode','user');
    const ms=[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Giulia',cognome:'R.',active:true,userId:'u2'}];
    const gs=[{id:'g1',name:'Catan',min:2,max:4}];
    const td=romeEveningDate();
    const serverRow={id:'t1',date:td,evening:'Lunedì',game_id:'g1',host_id:'m1',seats:4,start_time:'21:00',note:null,players:[{memberId:'m1'},{memberId:'m2'}],status:'open',type_id:'board'};
    let cache={version:2,games:gs,members:ms,plays:[],tables:[{id:'t1',date:td,evening:'Lunedì',gameId:'g1',hostId:'m1',seats:4,time:'21:00',note:'',players:[{memberId:'m1'}],status:'open',typeId:'board'}],admin:null};
    window._READS=0;window._SAVED=[];
    const A=SupabaseAdapter;
    A.cache={getAll:async()=>JSON.parse(JSON.stringify(cache)),replaceAll:async d=>{cache=JSON.parse(JSON.stringify(d))}};
    A.queue=()=>[];A.setQueue=()=>{};A.user=async()=>({id:'u1'});A.isAdmin=async()=>false;A.modCached=false;A.adminCached=false;
    A.client={from(t){
      if(t==='table_types')return{select:()=>({order:async()=>({data:TYPES,error:null})})};
      if(t==='tables')return{select:()=>({eq:()=>({maybeSingle:async()=>{window._READS++;return opt.fail?{data:null,error:{message:'Failed to fetch'}}:{data:JSON.parse(JSON.stringify(serverRow)),error:null}}})})};
      return{select:()=>({eq:()=>({maybeSingle:async()=>({data:null,error:null})})})}},rpc:async()=>({data:null,error:null})};
    A.refresh=async()=>{window._REFRESH=(window._REFRESH||0)+1};
    DB.adapter=A;DB.remote=A;DB.status='online';
    DB.games=async()=>gs;DB.members=async()=>ms;DB.plays=async()=>[];DB.hasPin=async()=>true;DB.legacyNames=async()=>[];
    const sv=DB.saveTable.bind(DB);DB.saveTable=async t=>{window._SAVED.push(JSON.parse(JSON.stringify(t)));return t};
    DB.addPlay=async p=>({...p,id:'p1'});
    if(window.TT){TT.loaded=false;TT.types=TYPES.slice();TT.cfg={ora_default:'21:00'}}
    if(typeof isMod==='function')window.isMod=()=>false;
  },{opt,TYPES});
};

(async()=>{
  await new Promise((res,rej)=>srv.listen(PORT,'127.0.0.1',e=>e?rej(e):res()));
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome',args:['--no-sandbox','--disable-dev-shm-usage','--lang=it-IT']});
  const ctx=async()=>{
    const c=await b.newContext({serviceWorkers:'block',viewport:{width:412,height:915},locale:'it-IT',timezoneId:'Europe/Rome'});
    const p=await c.newPage();
    await p.route(/supabase\.co|jsdelivr/,r=>r.abort());
    await p.goto(BASE,{waitUntil:'load'});await W(700);
    return {c,p};
  };
  const openAg=async(p,opt)=>{await seed(p,opt);await p.evaluate(async()=>{if(window.TT&&TT.load)try{await TT.load()}catch(e){}go('serata')});await W(800);await p.evaluate(()=>document.querySelectorAll('.toast').forEach(t=>t.remove()))};
  const pl=p=>p.evaluate(()=>[...document.querySelectorAll('#pl .prow')].map(d=>(d.textContent||'')+'|'+((d.querySelector('input[disabled]')||{}).value||'')));

  // 1) il socio seduto dopo l'ultimo aggiornamento compare nella registrazione
  {
    const{c,p}=await ctx();await openAg(p,{});
    const pre=await p.evaluate(async()=>(await DB.allTables())[0].players.length);
    chk(pre===1,'prima: la copia locale dell\'host ha solo 1 giocatore (situazione del bug)');
    chk(await p.locator('[data-c="t1"]').count()===1,'bottone «Chiudi e registra» presente per l\'host');
    await p.locator('[data-c="t1"]').click();await W(1200);
    const rows=await pl(p);
    chk(rows.length===2,'registrazione: 2 giocatori (era 1)');
    chk(rows.some(r=>/Giulia/.test(r)),'registrazione: compare Giulia, seduta dopo');
    chk(rows.some(r=>/Vincenzo/.test(r)),'registrazione: compare anche l\'host');
    chk(await p.evaluate(()=>window._READS)===1,'una sola lettura del singolo tavolo dal server');
    chk(await p.evaluate(async()=>(await DB.allTables())[0].players.length)===2,'copia locale aggiornata a 2 giocatori');
    await c.close();
  }
  // 2) senza rete: si apre comunque, con la copia locale (nessun errore)
  {
    const{c,p}=await ctx();await openAg(p,{fail:true});
    await p.locator('[data-c="t1"]').click();await W(1200);
    const rows=await pl(p);
    chk(rows.length===1&&/Vincenzo/.test(rows[0]),'offline: registrazione aperta con i dati locali (1 giocatore)');
    await c.close();
  }
  // 3) aggiungere un ospite non cancella chi si è seduto: i giocatori salvati partono dal server
  {
    const{c,p}=await ctx();await openAg(p,{});
    await p.locator('.card.agt[data-t="t1"] .agmore').click();await p.waitForSelector('#agmenu');
    await p.locator('#agmenu button',{hasText:'Ospite'}).click();await p.waitForSelector('.mdl input');await p.fill('.mdl input','Ospite Uno');await p.click('.mdl .mbt [data-k="1"]');await W(1000);
    const s=await p.evaluate(()=>window._SAVED);
    chk(s.length===1&&s[0].players.length===3,'ospite: salvati 3 giocatori (host + Giulia + ospite), Giulia non viene tolta');
    chk(s.length===1&&s[0].players.some(x=>x.memberId==='m2'),'ospite: Giulia ancora al tavolo');
    await c.close();
  }
  // 4) tornando nell'app dopo >30 s i dati si rileggono e la pagina si aggiorna
  {
    const{c,p}=await ctx();await openAg(p,{});
    const got=await p.evaluate(async()=>{window._EV=0;document.addEventListener('pergioco-refreshed',()=>window._EV++);
      _hidAt=Date.now()-60000;Object.defineProperty(document,'visibilityState',{value:'visible',configurable:true});document.dispatchEvent(new Event('visibilitychange'));
      await new Promise(r=>setTimeout(r,500));return{ref:window._REFRESH||0,ev:window._EV}});
    chk(got.ref===1&&got.ev===1,'ritorno dopo 60 s: aggiornamento dati + evento di ridisegno');
    const brev=await p.evaluate(async()=>{window._REFRESH=0;_hidAt=Date.now()-2000;document.dispatchEvent(new Event('visibilitychange'));await new Promise(r=>setTimeout(r,300));return window._REFRESH});
    chk(brev===0,'ritorno dopo 2 s: nessun aggiornamento inutile');
    await c.close();
  }
  srv.close();await b.close();
  console.log(`v41.25.1-tavolo-soci: ${ok}/${n}`);
  process.exit(ok===n?0:1);
})().catch(e=>{console.error(e);process.exit(1)});
