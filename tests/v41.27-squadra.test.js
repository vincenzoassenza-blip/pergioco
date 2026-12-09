// node tests/v41.27-squadra.test.js — v41.27 «Squadra dell'evento»: riga «Grazie a», «Grazie 🙌», editor staff, profilo con badge, Albo in Record, XSS, migrazione
const P=n=>n+(+process.env.PGT_BASE||0);
const pw=require('playwright-core');const fs=require('fs'),path=require('path');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const X='<img src=x onerror=window._xss=1>';
const seed=async(p,o)=>{
  await p.route(/supabase|jsdelivr/,r=>r.abort());
  await p.goto('http://localhost:'+P(8799)+'/');
  await p.waitForTimeout(900);
  await p.evaluate(o=>{
    document.body.classList.remove('gate');localStorage.clear();sessionStorage.clear();
    const staff=!!o.staff;admin=staff;localStorage.setItem('pergioco-mode',staff?'admin':'socio');
    // il server accorcia i cognomi per chi non è staff (members_directory)
    const ms=staff?[{id:'m1',nome:'Vincenzo',cognome:'Assenza',active:true,userId:'u1'},{id:'m2',nome:'Marco',cognome:'Rizzo',active:true},{id:'m3',nome:'Giulia',cognome:'Cascone',active:true},{id:'m4',nome:'Luca',cognome:'Blandino',active:true}]
      :[{id:'m1',nome:'Vincenzo',cognome:'A.',active:true,userId:'u1'},{id:'m2',nome:'Marco',cognome:'R.',active:true},{id:'m3',nome:'Giulia',cognome:'C.',active:true},{id:'m4',nome:'Luca',cognome:'B.',active:true}];
    const iso=h=>new Date(Date.now()+h*36e5).toISOString();
    window._EVS=(o.ev||[]).map(e=>Object.assign({id:'e1',titolo:'Torneo di Carcassonne',descrizione:null,luogo:null,immagine:null,inizio:iso(-3),chiusura:iso(-30),posti:20,solo_soci:false,torneo:true,annullato:false,quota:null,caparra:null,quota_ospiti:null,max_ospiti:0},e));
    window._rpc=[];window._mio=!!o.mio;window._gr=o.grazie||0;
    DB.games=async()=>[];DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];
    const res=d=>Promise.resolve({data:d,error:null});
    const q=t=>{const d=()=>t==='eventi'?window._EVS:[];const r={select:()=>r,eq:()=>r,order:()=>res(d()),then:f=>f({data:d(),error:null})};return r};
    const sq=o.sq||[{id:'s1',m:'m2',r:'ideatore',l:null},{id:'s2',m:'m3',r:'narratore',l:null},{id:'s3',m:'m4',r:'narratore',l:null},{id:'s4',m:'m2',r:'libero',l:o.libero||'Cuoco'}];
    const albo=o.albo||[];
    const client={rpc:async(fn,a)=>{window._rpc.push([fn,a]);
      if(fn==='evento_info')return{data:{occupati:3,attesa:0,presenti:2,nomi:[]},error:null};
      if(fn==='evento_squadra_info')return{data:{squadra:sq,grazie:window._gr,mio:window._mio,puo:o.puo!==false,iniziato:o.iniziato!==false,svolto:true},error:null};
      if(fn==='evento_grazie_toggle'){window._mio=!window._mio;window._gr+=window._mio?1:-1;return{data:{mio:window._mio,grazie:window._gr},error:null}}
      if(fn==='eventi_albo'){const s=albo.slice(a.p_offset,a.p_offset+a.p_limit);return{data:{eventi:s,altri:a.p_offset+a.p_limit<albo.length},error:null}}
      if(fn==='socio_contributi')return{data:o.contrib||{n:0,eventi:[],fam:{},grazie:0,svolti:0},error:null};
      if(fn==='evento_presenze')return{data:{eventi:2,tornei:1},error:null};
      return{data:null,error:null}},from:q,storage:{from:()=>({createSignedUrls:async()=>({data:[],error:null})})}};
    const R=DB.remote||{};R.user=async()=>({id:'u1',email:'socio@example.com'});R.isAdmin=async()=>staff;R.modCached=false;R.adminCached=staff;R.client=client;
    DB.remote=R;DB.status='online';EV.mine=async()=>[];
  },o);
  await p.waitForTimeout(300);
};
const panelText=p=>p.evaluate(()=>[...document.querySelectorAll('dialog,.panel,[role=dialog]')].map(x=>x.innerText).join('\n'));
(async()=>{
  // --- migrazione: regole di sicurezza
  const sql=fs.readFileSync(path.join(__dirname,'../supabase/migrate-v41.27.sql'),'utf8');
  chk(/alter table public\.evento_squadra enable row level security/.test(sql)&&/alter table public\.evento_grazie enable row level security/.test(sql),'sql: RLS sulle due tabelle nuove');
  chk(/revoke all on table public\.evento_squadra from public, anon, authenticated/.test(sql)&&/revoke all on table public\.evento_grazie from public, anon, authenticated/.test(sql),'sql: nessun accesso diretto alle tabelle');
  const fns=[...sql.matchAll(/create or replace function (public\.[a-z_]+)\([^)]*\)[\s\S]*?(?=\$\$|\$function\$)/g)];
  chk(fns.length>=10&&fns.every(m=>/set search_path (=|to) '?public'?/.test(m[0])),'sql: ogni funzione con search_path fisso');
  for(const f of ['evento_squadra_aggiungi','evento_squadra_togli','evento_grazie_toggle']){const b=sql.split('function public.'+f+'(')[1].split('end $$')[0];chk(/require_privacy_ok\(\)/.test(b),'sql: '+f+' chiede la privacy accettata');chk(/security definer/.test(b),'sql: '+f+' security definer')}
  for(const f of ['evento_squadra_aggiungi','evento_squadra_togli']){const b=sql.split('function public.'+f+'(')[1].split('end $$')[0];chk(/is_staff\(\)/.test(b),'sql: '+f+' solo staff')}
  chk(/execute format\('revoke all on function %s from public, anon'/.test(sql)&&/grant execute on function %s to authenticated, service_role/.test(sql),'sql: execute solo ad authenticated');
  chk(/char_length\(btrim\(ruolo_libero\)\) between 1 and 40/.test(sql),'sql: ruolo libero 1–40 caratteri');
  chk(/then 20 else 15 end \+ 5\*\(k-1\), case when t then 30 else 25 end/.test(sql),'sql: XP 15/20 + 5 per ruolo, tetto 25/30');
  chk(/exists\(select 1 from public\.evento_pren p where p\.evento_id=e\.id and p\.presente\)/.test(sql),'sql: XP solo per eventi con almeno una presenza');
  const sql1=fs.readFileSync(path.join(__dirname,'../supabase/migrate-v41.27.1.sql'),'utf8');
  const pu=sql1.split('function public.ev_puo_ringraziare(')[1].split('$$;')[0];
  chk(!/p\.ospite is null/.test(pu),'sql 41.27.1: prenotazione con ospiti riconosciuta');
  chk(/s\.member_id<>p_member/.test(pu)&&/exists\(select 1 from public\.evento_squadra s where s\.evento_id=p_evento and s\.member_id=p_member\)/.test(pu),'sql 41.27.1: serve un compagno; anche chi è in squadra può ringraziare');
  chk(/where g\.member_id<>p_member/.test(sql1),'sql 41.27.1: il proprio «Grazie» non conta per se stessi');
  chk(/set search_path = public/.test(pu)&&/security definer/.test(pu)&&/revoke all on function public\.ev_puo_ringraziare\(uuid,text\) from public, anon, authenticated/.test(sql1),'sql 41.27.1: security definer, search_path fisso, niente public/anon/authenticated');
  const js=fs.readFileSync(path.join(__dirname,'../squadra.js'),'utf8');
  chk(!/'Master'|\bmaster\b/i.test(js.replace(/\/\/.*$/gm,'')),'niente ruolo «Master»');chk(!/\bclub\b|ludoteca/i.test(js.replace(/views\.|go\('ludoteca'\)/g,'')),'niente «club»/«ludoteca» nei testi');

  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const ctx=async(w)=>{const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:w||360,height:800},locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();p.on('pageerror',e=>errs.push(e.message));return p};
  let p,t;
  // --- funzioni pure
  p=await ctx();await seed(p,{ev:[]});
  const u=await p.evaluate(()=>({l:[SQ.liv(0),SQ.liv(1),SQ.liv(4),SQ.liv(5),SQ.liv(15),SQ.liv(9,SQ.SOGLIE_GRAZIE),SQ.liv(10,SQ.SOGLIE_GRAZIE),SQ.liv(150,SQ.SOGLIE_GRAZIE)],
    li:[SQ.lista(['a']),SQ.lista(['a','b']),SQ.lista(['a','b','c'])],xp:XP_SRC.some(x=>x[0]==='squadra'),ruoli:SQ.RUOLI.map(r=>r[1]).join('|')}));
  chk(u.l.join()==='0,1,1,2,3,0,1,3','livelli bronzo 1 / argento 5 / oro 15; ringraziato 10/50/150');
  chk(u.li.join('#')==='a#a e b#a, b e c','elenco nomi con «e»');chk(u.xp,'XP: voce «Squadra degli eventi» in «Da dove arrivano i punti»');
  chk(u.ruoli==='Ideatore|Organizzatore|Narratore del torneo|Arbitro o giudice|Locandina e social|Allestimento|Aiuto in sala','ruoli proposti');
  await p.close();

  // --- socio: pagina evento passato con «Grazie a» e «Grazie 🙌»
  p=await ctx();await seed(p,{ev:[{}],grazie:4});
  await p.evaluate(()=>{window._evArch=false;openEvent('e1')});await p.waitForTimeout(1500);
  t=await panelText(p);
  chk(/Grazie a: Marco R\. \(ideatore\), Giulia C\. e Luca B\. \(narratori del torneo\), Marco R\. \(cuoco\)/.test(t),'riga «Grazie a» con «Nome C.» e ruoli al plurale: '+(t.match(/Grazie a:[^\n]*/)||[''])[0]);
  chk(!/Rizzo|Cascone|Blandino/.test(t),'socio: nessun cognome intero');
  chk(!(await p.$('#sqed')),'socio: nessun pulsante «Squadra dell\'evento»');
  chk(/4 grazie/.test(t)&&!!(await p.$('#sqty')),'pulsante Grazie 🙌 con il conteggio');
  await p.click('#sqty');await p.waitForTimeout(500);
  let g=await p.evaluate(()=>({on:document.querySelector('#sqty').classList.contains('on'),pr:document.querySelector('#sqty').getAttribute('aria-pressed'),n:document.querySelector('#sqn').textContent,rpc:window._rpc.filter(x=>x[0]==='evento_grazie_toggle').length}));
  chk(g.on&&g.pr==='true'&&g.n==='5 grazie'&&g.rpc===1,'Grazie: interruttore acceso e conteggio 5');
  await p.click('#sqty');await p.waitForTimeout(500);
  g=await p.evaluate(()=>({on:document.querySelector('#sqty').classList.contains('on'),n:document.querySelector('#sqn').textContent}));
  chk(!g.on&&g.n==='4 grazie','Grazie: secondo tocco lo toglie');
  await p.close();
  // evento non ancora iniziato: niente pulsante; chi non può ringraziare vede solo il numero
  p=await ctx();await seed(p,{ev:[{inizio:new Date(Date.now()+864e5).toISOString(),chiusura:new Date(Date.now()+36e5).toISOString()}],iniziato:false,puo:false,grazie:0});
  await p.evaluate(()=>openEvent('e1'));await p.waitForTimeout(1300);
  chk(!(await p.$('#sqty'))&&/Grazie a:/.test(await panelText(p)),'evento futuro: «Grazie a» sì, pulsante Grazie no');await p.close();
  p=await ctx();await seed(p,{ev:[{}],puo:false,grazie:3});
  await p.evaluate(()=>openEvent('e1'));await p.waitForTimeout(1300);
  chk(!(await p.$('#sqty'))&&/3 grazie dai partecipanti/.test(await panelText(p)),'chi non ha partecipato vede solo il conteggio');await p.close();

  // --- XSS: titolo e ruolo libero
  p=await ctx();await seed(p,{ev:[{titolo:X}],libero:X,albo:[{id:'a1',titolo:X,inizio:new Date(Date.now()-864e5).toISOString(),torneo:false,grazie:1,squadra:[{m:'m2',r:'libero',l:X}]}],
    contrib:{n:1,eventi:[{id:'a1',titolo:X,inizio:new Date(Date.now()-864e5).toISOString(),ruoli:[{r:'libero',l:X}]}],fam:{braccio:1},grazie:0,svolti:1}});
  await p.evaluate(()=>openEvent('e1'));await p.waitForTimeout(1300);
  await p.evaluate(()=>{document.querySelectorAll('dialog').forEach(d=>d.close&&d.close());go('record')});await p.waitForTimeout(1800);
  await p.evaluate(()=>go('profilo'));await p.waitForTimeout(1800);
  chk(await p.evaluate(()=>!window._xss&&!document.querySelector('img[src="x"]')),'XSS: titolo e ruolo libero sempre come testo');
  await p.close();

  // --- staff: editor della squadra (anche per evento passato), nomi completi
  p=await ctx();await seed(p,{staff:true,ev:[{}]});
  await p.evaluate(()=>openEvent('e1'));await p.waitForTimeout(1500);
  t=await panelText(p);chk(/Marco Rizzo \(ideatore\)/.test(t),'staff: cognomi completi');
  chk(!!(await p.$('#sqed')),'staff: pulsante «Squadra dell\'evento» nella pagina evento');
  await p.click('#sqed');await p.waitForTimeout(900);
  t=await panelText(p);chk(/Squadra dell'evento/.test(t)&&(await p.$$('[data-sqdel]')).length===4,'editor: elenco con «Togli» per ogni ruolo');
  chk(await p.evaluate(()=>document.querySelector('#sqlw').hidden),'editor: campo ruolo libero nascosto all\'inizio');
  await p.selectOption('#sqm','m3');await p.selectOption('#sqr','libero');
  chk(await p.evaluate(()=>!document.querySelector('#sqlw').hidden&&document.querySelector('#sql').maxLength===40),'editor: «Altro ruolo» apre il campo (max 40)');
  await p.fill('#sql','  Cuoco   della serata ');await p.click('#sqf button.p');await p.waitForTimeout(700);
  const add=await p.evaluate(()=>window._rpc.filter(x=>x[0]==='evento_squadra_aggiungi').pop());
  chk(add&&add[1].p_evento==='e1'&&add[1].p_member==='m3'&&add[1].p_ruolo==='libero'&&add[1].p_libero==='Cuoco della serata','editor: aggiunge socio + ruolo libero ripulito');
  await p.close();
  // modulo di modifica evento: pulsante squadra
  p=await ctx();await seed(p,{staff:true,ev:[{}]});
  await p.evaluate(()=>evForm(window._EVS[0]));await p.waitForTimeout(600);
  chk(!!(await p.$('#evsqb')),'modulo «Modifica evento»: pulsante «Squadra dell\'evento»');await p.close();

  // --- profilo: contributi e badge
  p=await ctx();await seed(p,{ev:[],contrib:{n:3,eventi:[{id:'a',titolo:'Torneo di Carcassonne',inizio:'2026-11-20T20:00:00Z',ruoli:[{r:'ideatore'},{r:'narratore'}]},{id:'b',titolo:'Serata giochi',inizio:'2026-10-10T19:00:00Z',ruoli:[{r:'aiuto'}]},{id:'c',titolo:'Cena',inizio:'2026-09-01T19:00:00Z',ruoli:[{r:'organizzatore'}]}],fam:{ideatore:5,narratore:1,braccio:1,organizzatore:1},grazie:12,svolti:3}});
  await p.evaluate(()=>go('profilo'));await p.waitForTimeout(2200);
  const pr=await p.evaluate(()=>({t:(document.querySelector('#sqprof')||{}).innerText||'',bd:[...document.querySelectorAll('.sqb')].map(x=>x.innerText.replace(/\s+/g,' ').trim()),inMiei:document.querySelectorAll('#mieiev .sqb').length,det:!!document.querySelector('#sqprof details:not([open])')}));
  chk(/Ha contribuito a 3 eventi/.test(pr.t),'profilo: «Ha contribuito a 3 eventi»');
  chk(pr.det,'profilo: elenco ruoli ed eventi compatto e chiuso');
  chk(pr.bd.some(x=>/Ideatore argento \(5\/15\)/i.test(x))&&pr.bd.some(x=>/^Prima volta$/.test(x))&&pr.bd.some(x=>/Il più ringraziato bronzo \(12\/50\)/i.test(x))&&pr.bd.some(x=>/Braccio destro bronzo/i.test(x)),'profilo: badge a livelli ('+pr.bd.join(' | ')+')');
  chk(pr.inMiei>=4,'badge accanto a quelli di «I miei eventi»');
  chk(await p.evaluate(()=>[...document.querySelectorAll('.sqb')].every(b=>b.querySelector('svg.ico'))),'badge con icone Duotone');
  await p.close();

  // --- Record: Albo degli eventi con «Mostra altri»
  const albo=[...Array(13)].map((_,i)=>({id:'a'+i,titolo:'Evento '+(i+1),inizio:new Date(Date.now()-(i+1)*864e5*7).toISOString(),torneo:i===0,grazie:i,squadra:i%2?[]:[{m:'m2',r:'organizzatore'},{m:'m3',r:'aiuto'}]}));
  p=await ctx();await seed(p,{ev:[],albo});
  await p.evaluate(()=>go('record'));await p.waitForTimeout(2200);
  let a=await p.evaluate(()=>({n:document.querySelectorAll('#sqalbo .sqar').length,first:(document.querySelector('#sqalbo .sqar')||{}).innerText||'',more:!!document.querySelector('#sqmore'),h:/Albo degli eventi/.test(document.getElementById('view').innerText)}));
  chk(a.h&&a.n===10,'Albo: titolo e primi 10 eventi');
  chk(/Evento 1/.test(a.first)&&/Torneo/.test(a.first)&&/Marco R\. \(organizzatore\), Giulia C\. \(aiuto in sala\)/.test(a.first),'Albo: più recente per primo, con la squadra');
  await p.evaluate(()=>{const d=document.getElementById('sqalbo').closest('details');if(d)d.open=true});
  await p.click('#sqmore');await p.waitForTimeout(700);
  a=await p.evaluate(()=>({n:document.querySelectorAll('#sqalbo .sqar').length,more:!!document.querySelector('#sqmore')}));
  chk(a.n===13&&!a.more,'Albo: «Mostra altri» carica il resto e sparisce');
  await p.close();

  chk(errs.length===0,'nessun errore JS: '+errs.join(' | '));
  await b.close();
  console.log(`v41.27-squadra: ${ok}/${n} ok`);process.exit(ok===n?0:1);
})();
