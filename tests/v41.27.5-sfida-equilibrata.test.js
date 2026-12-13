// node tests/v41.27.5-sfida-equilibrata.test.js — v41.27.5: Sfida equilibrata
// Parte 1 (Node, senza browser): sconosciuti = incertezza (non 100), pochi dati ammorbiditi, numero di giocatori BGG (best/rec/no/nessun dato),
// equilibrio dimostrato, preferenze new/known, frasi diverse e veritiere. Parte 2 (Playwright): scheda risultato, riga sul numero di giocatori,
// escape XSS, «Altra proposta», «Giochiamo questa» (pronostico) senza regressioni.
const P=n=>n+(+process.env.PGT_BASE||0);
const fs=require('fs'),path=require('path');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const SRC=fs.readFileSync(path.join(__dirname,'..','equilibrio.js'),'utf8');
const EQ=new Function('gMain','esc','return (()=>{'+SRC.slice(SRC.indexOf('const EQ='),SRC.indexOf('// profilo di gioco per socio'))+';return EQ})()')(undefined,x=>x);
const ids=['a','b'];
const G=(id,o)=>({id,name:id,min:2,max:6,best:[],rec:[],...o});
let pid=0;const play=(gid,a,b)=>({id:'p'+(pid++),gameId:gid,coop:false,players:[{memberId:'a',winner:!!a},{memberId:'b',winner:!!b}]});
const many=(gid,res)=>res.split('').map(r=>play(gid,r==='a',r==='b'));
const sc=(g,plays,o={})=>{const {S,comp}=EQ.stats(plays||[],o.ids||ids,[g]);return EQ.score(g,{S,comp,ids:o.ids||ids,Q:o.Q||{},meta:o.meta||{},pref:o.pref||'ind',n:o.n||(o.ids||ids).length})};
const eq=(x,y)=>Math.abs(x-y)<1e-9;

// --- 1) sconosciuti a tutti: incertezza, non parità perfetta
const u=sc(G('nuovo'));
chk(u.allNew&&eq(u.s,EQ.NEU)&&u.s<75,'gioco che nessuno conosce: voto neutro '+u.s+' (prima 100)');
chk(!u.fit.k&&eq(u.fit.d,0),'senza dati BGG nessun effetto sul voto');
chk(eq(sc(G('nuovo'),[],{pref:'new'}).s,EQ.NEWP)&&EQ.NEWP>EQ.NEU+15,'preferenza «Nuovo per tutti»: i giochi nuovi salgono');
chk(eq(sc(G('nuovo'),[],{pref:'known'}).s,EQ.NEU-6),'preferenza «Che conoscono tutti»: un gioco nuovo scende');
// con «Nuovo per tutti» un gioco già giocato (anche bilanciato) non batte uno davvero nuovo
const pl4=many('vecchio','abab');
chk(sc(G('vecchio'),pl4,{pref:'new'}).s<sc(G('nuovo'),pl4,{pref:'new'}).s,'pref new: nuovo > già giocato');
chk(sc(G('vecchio'),pl4,{pref:'new'}).prov===0,'pref new: nessun bonus «equilibrio dimostrato»');
// il quiz: «lo conosco» toglie il gioco dagli sconosciuti
const Q={a:{freq:'spesso',gusto:'mix',known:['k']},b:{freq:'spesso',gusto:'mix',known:['k']}};
chk(!sc(G('k'),[],{Q}).allNew&&sc(G('k'),[],{Q,pref:'known'}).allKnow,'segnato come conosciuto nel quiz: non è più uno sconosciuto');
chk(sc(G('k'),[],{Q,pref:'known'}).s>sc(G('k'),[],{Q,pref:'ind'}).s,'pref known: bonus ai giochi conosciuti da tutti');

// --- 2) pochi dati ammorbiditi
const pocoPl=[play('x',1,0),play('x',0,1)];            // pochissime partite a testa
const poco=sc(G('x2'),[play('x2',1,0)].concat(pocoPl),{});
const conf=poco.conf;
chk(conf<0.5&&poco.s<85,'pochissimi dati: voto lontano da 100 ('+poco.s.toFixed(1)+', fiducia '+conf.toFixed(2)+')');
const tanti=[];for(let i=0;i<12;i++)tanti.push(play('y'+(i%3),i%2===0,i%2===1));
const sol=sc(G('y0'),tanti,{});
chk(sol.conf>poco.conf,'più dati = più fiducia');

// --- 3) equilibrio dimostrato
const p22=sc(G('z'),many('z','abab')),p11=sc(G('z'),many('z','ab')),p1=sc(G('z'),many('z','a')),p40=sc(G('z'),many('z','aaaa')),p0=sc(G('z'),[]);
chk(p22.prov>p11.prov&&p11.prov>0&&p1.prov===0,'il bonus cresce con le partite decisive ('+p1.prov.toFixed(1)+' < '+p11.prov.toFixed(1)+' < '+p22.prov.toFixed(1)+')');
chk(p22.prov<=EQ.W.prov+1e-9,'bonus mai oltre il peso massimo');
chk(p40.prov===0&&p22.s>p40.s+20,'se uno domina niente bonus e voto molto più basso ('+p40.s.toFixed(1)+' contro '+p22.s.toFixed(1)+')');
chk(p22.s>p0.s+30,'già giocato in modo vario > sconosciuto ('+p22.s.toFixed(1)+' contro '+p0.s.toFixed(1)+')');
chk(p22.h.dec===4&&p22.h.tot===4,'h2h: partite insieme e decisive contate');
// tre giocatori: conta la maggior parte delle coppie
const ids3=['a','b','c'],t3=(w)=>({id:'t'+(pid++),gameId:'t',coop:false,players:ids3.map(i=>({memberId:i,winner:i===w}))});
const bal3=sc(G('t'),[t3('a'),t3('b'),t3('c'),t3('a'),t3('b'),t3('c')],{ids:ids3});
chk(bal3.prov>5&&bal3.h.n===3,'tre giocatori con vittorie ruotate: bonus pieno ('+bal3.prov.toFixed(1)+')');
const sol2=sc(G('t'),[t3('a'),t3('b'),t3('a'),t3('b')],{ids:ids3});
chk(sol2.prov<bal3.prov+1e-9,'se una coppia non si è mai sfidata il bonus non cresce');

// --- 4) numero di giocatori da BGG
const base=sc(G('f')).s,eqs=(o,opt)=>sc(G('f',o),[],opt);
chk(eq(eqs({best:[2],rec:[2,3]}).s-base,EQ.W.best)&&eqs({best:[2],rec:[2,3]}).fit.k==='best','n in best: bonus +'+EQ.W.best);
chk(eq(eqs({best:[4],rec:[2,3,4]}).s-base,EQ.W.rec)&&eqs({best:[4],rec:[2,3,4]}).fit.k==='rec','n solo in rec: bonus minore +'+EQ.W.rec);
chk(EQ.W.best>EQ.W.rec&&EQ.W.rec>0,'best > rec > 0');
chk(eq(eqs({best:[5,6],rec:[3,4,5,6]}).s-base,EQ.W.no)&&eqs({best:[5,6],rec:[3,4,5,6]}).fit.k==='no','dato presente ma n non consigliato: penalità '+EQ.W.no);
chk(eq(eqs({best:[4],rec:[]}).s-base,EQ.W.noBest),'solo «migliore» e n diverso: penalità lieve '+EQ.W.noBest);
chk(eq(eqs({best:[],rec:[]}).s,base)&&eqs({}).fit.k===null,'senza dato: nessun effetto');
chk(eqs({best:[2]},{ids:ids,n:4}).fit.k==='no'&&eqs({best:[4]},{ids:ids,n:4}).fit.k==='best','n = soci + ospiti');
chk(sc(G('f',{best:[],rec:[]}),[],{meta:{f:{best:[2],rec:[2,3]}}}).fit.k==='best','ripiego su game_meta se games non ha il dato');
chk(sc(G('f',{best:[3],rec:[3]}),[],{meta:{f:{best:[2],rec:[2]}}}).fit.k==='no','games ha la precedenza su game_meta');
chk(eqs({best:['2','x',0,101,2.5,-1,null],rec:[]}).fit.k===null,'valori non validi ignorati');
chk(EQ.rng([3,4,5])==='3–5'&&EQ.rng([2,4])==='2, 4'&&EQ.rng([6,5,3,3])==='3, 5–6','intervalli leggibili');
chk(EQ.fitTxt(eqs({best:[2],rec:[2,3]}).fit,2)==='Rende al meglio in 2','testo: Rende al meglio in 2');
chk(EQ.fitTxt(eqs({best:[3],rec:[2,3,4]}).fit,2)==='Consigliato in 2–4 (BGG)','testo: Consigliato in 2–4 (BGG)');
chk(/^Rende meno in 2: meglio in 4/.test(EQ.fitTxt(eqs({best:[4],rec:[3,4,5]}).fit,2)),'testo per n non consigliato');
chk(EQ.fitTxt({k:null},2)==='','nessun testo senza dato');

// --- 5) il caso reale: Vincenzo + Gaetano in 2
const tre=[G('13clues',{name:'13 Clues',min:2,max:6,best:[3,4],rec:[3,4,5]}),G('celestia',{name:'Celestia',best:[5,6],rec:[3,4,5,6]}),G('cantstop',{name:"Can't Stop",max:4,best:[3],rec:[3,4]})];
const hive=G('hive',{name:'Hive',max:2,best:[2],rec:[2]}),azul=G('azul',{name:'Azul Mini',max:4,best:[2],rec:[2,3,4]}),nuovo2=G('duello',{name:'Duello',max:2,best:[2],rec:[2]});
const gs=[...tre,hive,azul,nuovo2],hist=[...many('hive','abaab'),...many('azul','abba')];
const {S:S5,comp:c5}=EQ.stats(hist,ids,gs),ctx5={S:S5,comp:c5,ids,Q:{},meta:{},pref:'ind',n:2};
const L=gs.map(g=>EQ.score(g,ctx5)).sort((x,y)=>y.s-x.s||x.g.name.localeCompare(y.g.name));
const pos=id=>L.findIndex(r=>r.g.id===id);
chk(['hive','azul'].every(id=>pos(id)<2),'i giochi già giocati insieme con esito vario salgono in cima ('+L.map(r=>r.g.id).join(',')+')');
chk(pos('duello')<pos('13clues')&&pos('duello')<pos('celestia')&&pos('duello')<pos('cantstop'),'uno sconosciuto che rende in 2 batte quelli che in 2 non rendono');
chk(L.slice(0,3).every(r=>!['13clues','celestia','cantstop'].includes(r.g.id)),'13 Clues, Celestia e Can\'t Stop non sono più nei primi tre');
chk(L.every(r=>r.s<100||r.prov>0||r.fit.d>0),'nessun sconosciuto arriva a 100 per «parità perfetta»');
chk(L.every(r=>r.per.every(x=>isFinite(x.F)&&x.F>=0)),'pronostico (F per giocatore) sempre finito: «Giochiamo questa» invariato');
chk(EQ.hash('x')===EQ.hash('x')&&typeof EQ.needQuiz==='function'&&EQ.TIME['30']===30&&EQ.PREF.join()==='ind,new,known','API esistente intatta (hash, quiz, tempi, preferenze)');

// --- 6) frasi: diverse e veritiere
const used={t:new Set(),k:new Set()};
const ph=L.map((r,i)=>EQ.why(r,i,used));
chk(new Set(ph).size===ph.length,'nessuna frase uguale tra le schede ('+ph.length+' frasi)');
const sconosciuti=['s1','s2','s3','s4'].map(id=>sc(G(id,{best:[2],rec:[2]})));
const u2={t:new Set(),k:new Set()},ph2=sconosciuti.map((r,i)=>EQ.why(r,i,u2));
chk(new Set(ph2).size>=3,'quattro giochi sconosciuti di fila: frasi diverse ('+new Set(ph2).size+'/4)');
chk(ph2.every(t=>/incognita|dati su questo gioco|scommessa|Nessuno di voi|Nessuna partita registrata/.test(t)),'lo sconosciuto è presentato come incognita, non come «alla pari»');
chk(!ph2.some(t=>/alla pari|partite tutti dallo stesso via/.test(t)),'niente più «alla pari» per i giochi sconosciuti');
const pn=EQ.why(sc(G('s1',{best:[2]}),[],{pref:'new'}),0);chk(/scoprite insieme|nuovo per tutti/i.test(pn),'pref new: frase sul gioco nuovo scelto');
const pv=EQ.why(p22,0);chk(/\b4\b/.test(pv)&&/vari|pari|prevale|dimostrato|provato|misurato|decisiv/.test(pv),'equilibrio dimostrato: frase con il numero di partite');
const pd=EQ.why(p40,0);chk(/favorito|vince quasi sempre|pendono/.test(pd),'se uno domina lo dice');
const pf=EQ.why(eqs({best:[5,6],rec:[5,6]}),0);chk(/rende meno|non è la sua|Attenzione/i.test(pf),'numero di giocatori sbagliato: lo dice');
chk(EQ.why(sc(G('q')),0)!=='','why non è mai vuota');
chk(ph.concat(ph2).every(t=>!/[<>&"]/.test(t)),'le frasi non contengono HTML');
// i dati pochi ma con numero giusto: motivo onesto
const pocoFit=sc(G('pf',{best:[2],rec:[2]}),[play('pf',1,0)],{});chk(/pochi dati|Poche partite/.test(EQ.why(pocoFit,0)),'pochi dati: lo dice e cita il numero di giocatori');

// --- 7) sorgente: escape e icone
const clean=SRC.split('\n').filter(l=>!/^\s*\/\//.test(l)).join('\n');
chk(/esc\(EQ\.fitTxt\(r\.fit,N\(\)\)\)/.test(SRC)&&/class="cwz-fit \$\{esc\(r\.fit\.k\)\}"/.test(SRC),'riga numero giocatori: testo e classe con esc()');
chk(/esc\(EQ\.why\(r,st\.off\+j,used\)\)/.test(SRC),'frase con esc()');
chk(/PGICO\.i\('👥'\)\} \$\{esc\(EQ\.fitTxt/.test(SRC),'icona PGICO nella riga');
chk(!/\beval\s*\(|new\s+Function/.test(clean),'niente eval');
chk(!/club|ludoteca/i.test(SRC.slice(SRC.indexOf('// v41.27.5'),SRC.indexOf('// profilo di gioco'))),'niente club/ludoteca');

// --- parte 2: interfaccia
(async()=>{const pw=require('playwright-core');const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});const errs=[];
 const c=await b.newContext({serviceWorkers:'block',viewport:{width:390,height:844}});const p=await c.newPage();p.on('pageerror',e=>errs.push(e.message));
 await p.route(/supabase|jsdelivr/,r=>r.abort());await p.goto('http://localhost:'+P(8799)+'/',{waitUntil:'load'});await p.waitForTimeout(2500);
 await p.evaluate(()=>{document.body.classList.remove('gate');localStorage.removeItem('pergioco-acc');localStorage.setItem('pergioco-mode','admin');admin=true;
  const mk=(id,name,o)=>({id,name,min:2,max:4,minT:30,maxT:60,age:10,best:[],rec:[],...o});
  const gs=[mk('hv','Hive',{max:2,best:[2],rec:[2]}),mk('az','Azul Mini',{best:[2],rec:[2,3,4]}),mk('xs','<img src=x onerror="window.__xss=1">',{best:[2],rec:[2]}),mk('ab','Abyss',{best:[4],rec:[2,3,4]}),mk('ce','Celestia',{max:6,best:[5,6],rec:[3,4,5,6]}),mk('nd','Senza dati BGG',{}),mk('k1','Kingdomino',{best:[2,4],rec:[2,3,4]})];
  const ms=['Vincenzo','Gaetano'].map((x,i)=>({id:'m'+i,nome:x,cognome:'',active:true}));
  const pl=(g,a)=>({id:'q'+Math.random(),gameId:g,date:'2026-12-01',coop:false,players:[{memberId:'m0',winner:a,score:''},{memberId:'m1',winner:!a,score:''}]});
  DB.games=async()=>gs;DB.members=async()=>ms;DB.plays=async()=>[pl('hv',1),pl('hv',0),pl('hv',1),pl('az',0),pl('az',1)];DB.allTables=async()=>[];
  Meta.map={};window.pickMembers=async()=>['m0','m1'];window.__sf=null;
  SF.create=async a=>{window.__sf=a;return{id:'11111111-1111-4111-8111-111111111111'}};views.nuova=async()=>{window.__nuova=1}});
 await p.evaluate(()=>{eqOpen()});await p.waitForTimeout(800);
 await p.click('#eqp');await p.waitForTimeout(300);await p.click('#eqgo');await p.waitForTimeout(500);
 if(await p.$('#eqskip'))await p.click('#eqskip');await p.waitForTimeout(500);
 const R=()=>p.evaluate(()=>[...document.querySelectorAll('.cwz-r')].map(c=>({t:c.querySelector('b').textContent.trim(),fit:(c.querySelector('.cwz-fit')||{}).textContent||'',cls:(c.querySelector('.cwz-fit')||{}).className||'',why:c.querySelector('.cwz-why').textContent})));
 const r1=await R();
 chk(r1.length===3,'tre schede risultato ('+r1.length+')');
 chk(r1.slice(0,2).map(x=>x.t).sort().join()==='Azul Mini,Hive','in cima i giochi già giocati insieme con esito vario ('+r1.map(x=>x.t).join(' | ')+')');
 chk(r1.every(x=>/^\s*(Rende al meglio in|Consigliato in|Rende meno in)/.test(x.fit.trim())),'ogni scheda con dato BGG mostra la riga giocatori: '+r1.map(x=>x.fit.trim()).join(' | '));
 chk(new Set(r1.map(x=>x.why)).size===3,'frasi diverse nella schermata');
 chk(await p.evaluate(()=>!!document.querySelector('.cwz-fit svg.ico')),'icona PGICO nella riga numero giocatori: '+await p.evaluate(()=>(document.querySelector('.cwz-fit')||{}).innerHTML));
 chk(r1.some(x=>x.fit.trim()==='Rende al meglio in 2'),'riga «Rende al meglio in 2»');
 const css=await p.evaluate(()=>{const e=document.querySelector('.cwz-fit');return e?getComputedStyle(e).fontSize:''});chk(css==='13px','stile della riga ('+css+')');
 await p.screenshot({path:process.env.SHOT||'/tmp/v41275-ris.png'});
 // «Altra proposta»
 await p.click('#eqn');await p.waitForTimeout(400);const r2=await R();
 chk(r2.length===3&&r2.every(x=>!r1.some(y=>y.t===x.t)),'«Altra proposta»: altri giochi ('+r2.map(x=>x.t).join(' | ')+')');
 chk(await p.evaluate(()=>!document.querySelector('img[src="x"]')&&window.__xss===undefined),'nome gioco con HTML: escapato, nessuno script');
 chk(r2.some(x=>x.t.startsWith('<img'))||r1.some(x=>x.t.startsWith('<img')),'il nome appare come testo');
 // «Giochiamo questa»
 await p.click('#eqn');await p.waitForTimeout(300);await p.click('#eqn');await p.waitForTimeout(300);
 const first=await p.evaluate(()=>document.querySelector('[data-play]').dataset.play);
 await p.click('[data-play]');await p.waitForTimeout(600);
 const sf=await p.evaluate(()=>window.__sf);
 chk(sf&&sf.scelto===first&&sf.memberIds.join()==='m0,m1'&&Array.isArray(sf.proposti)&&sf.proposti.length===3,'«Giochiamo questa»: sfida creata con scelto e proposti');
 chk(sf&&Object.keys(sf.pron).join()==='m0,m1'&&Object.values(sf.pron).every(v=>typeof v==='number'&&v>=0&&v<=2),'pronostico per ogni socio tra 0 e 2');
 chk(await p.evaluate(()=>window.__nuova===1),'apre la partita precompilata');
 chk(!errs.length,'nessun errore JS '+errs.join('|'));await b.close();console.log(ok+'/'+n+' ok');process.exit(ok===n?0:1)})();
