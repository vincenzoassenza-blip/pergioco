// v29 — "Sfida equilibrata": propone i giochi più equilibrati per un gruppo di soci.
// Dati: partite registrate (RLS esistente: lettura per utenti autenticati) + game_meta (fortuna; lettura già consentita agli autenticati).
// Le risposte alle domande "pochi dati" sono salvate per socio in member_profile_gioco (migrate-v29.sql), così non si richiedono due volte.
// v41.27.5 — correzioni: gioco sconosciuto = incertezza (non parità perfetta), equilibrio dimostrato premiato, numero di giocatori ideale da BGG, frasi che spiegano il motivo vero.
// Pesi (punti su ~100): NEU 60 = voto neutro di un gioco di cui non si sa nulla; NEWP 88 = lo stesso se si è scelto «Nuovo per tutti»;
// best +12 / rec +5 / fuori dai consigliati −14 (−6 se BGG indica solo il «migliore»); equilibrio dimostrato fino a +12 (cresce con le partite decisive, si annulla se uno domina).
const EQ={MIN_N:5,FULL_N:10,NEU:60,NEWP:88,W:{best:12,rec:5,no:-14,noBest:-6,prov:12},TIME:{'30':30,'60':60,'120':120,'0':0},PREF:['ind','new','known'],FREQ:['raro','spesso','vet'],GUSTO:['strat','mix','luck'],
 hash(s){let h=2166136261;for(const c of String(s)){h^=c.codePointAt(0);h=Math.imul(h,16777619)}return h>>>0},
 // esperienza/forza di ogni partecipante nel gioco g
 stats(ps,ids,games){const comp=ps.filter(p=>!p.coop&&Array.isArray(p.players)),S={};
  ids.forEach(id=>S[id]={n:0,w:0,exp:0,g:{},cat:{}});
  const gById=Object.fromEntries(games.map(g=>[g.id,g]));
  comp.forEach(p=>{const k=p.players.length||2,cat=gById[p.gameId]?(typeof gMain==='function'?gMain(gById[p.gameId]):''):'';
   p.players.forEach(x=>{const s=S[x.memberId];if(!s)return;const e=1/k;s.n++;s.exp+=e;if(x.winner)s.w++;
    const a=s.g[p.gameId]=s.g[p.gameId]||{n:0,w:0,exp:0};a.n++;a.exp+=e;if(x.winner)a.w++;
    if(cat){const c=s.cat[cat]=s.cat[cat]||{n:0,w:0,exp:0};c.n++;c.exp+=e;if(x.winner)c.w++}})});
  return{S,comp}},
 rel(o,k=3){return o&&o.n?(o.w+k*o.exp/o.n)/(o.exp+k*o.exp/o.n):1}, // win rate rispetto all'atteso, smussato verso 1
 // scontri diretti nel gioco tra i partecipanti
 h2h(comp,ids,gid){const set=new Set(ids),W={};let pairs=0,sum=0,tot=0,dec=0;
  comp.forEach(p=>{if(p.gameId!==gid)return;const pr=p.players.filter(x=>set.has(x.memberId));if(pr.length<2)return;tot++;if(pr.some(x=>x.winner)&&pr.some(x=>!x.winner))dec++;
   pr.forEach(a=>pr.forEach(b=>{if(a!==b&&a.winner&&!b.winner){const k=a.memberId+'>'+b.memberId;W[k]=(W[k]||0)+1}}))});
  for(let i=0;i<ids.length;i++)for(let j=i+1;j<ids.length;j++){const a=W[ids[i]+'>'+ids[j]]||0,b=W[ids[j]+'>'+ids[i]]||0;if(a+b){pairs++;sum+=Math.abs(a-b)/(a+b+2)}}
  return{v:pairs?sum/pairs:0,n:pairs,tot,dec,all:ids.length*(ids.length-1)/2}},
 // numero di giocatori da BGG (games.best_players/rec_players, con game_meta come ripiego); nessun dato = nessun effetto
 ints(a){return Array.isArray(a)?a.filter(x=>Number.isInteger(x)&&x>=1&&x<=100).slice(0,20):[]},
 fit(g,M,n){const best=EQ.ints(g&&g.best&&g.best.length?g.best:M&&M.best),rec=EQ.ints(g&&g.rec&&g.rec.length?g.rec:M&&M.rec),W=EQ.W;
  if(!best.length&&!rec.length)return{k:null,d:0,best,rec};
  if(best.includes(n))return{k:'best',d:W.best,best,rec};
  if(rec.includes(n))return{k:'rec',d:W.rec,best,rec};
  return{k:'no',d:rec.length?W.no:W.noBest,best,rec}},
 rng(a){const s=[...new Set(a)].sort((x,y)=>x-y),o=[];for(let i=0;i<s.length;){let j=i;while(j+1<s.length&&s[j+1]===s[j]+1)j++;o.push(j>i?`${s[i]}–${s[j]}`:`${s[i]}`);i=j+1}return o.join(', ')},
 fitTxt(f,n){if(!f||!f.k)return'';if(f.k==='best')return`Rende al meglio in ${EQ.rng(f.best)}`;if(f.k==='rec')return`Consigliato in ${EQ.rng(f.rec)} (BGG)`;
  return f.best.length?`Rende meno in ${n}: meglio in ${EQ.rng(f.best)} (BGG)`:`Consigliato in ${EQ.rng(f.rec)}, non in ${n} (BGG)`},
 // peso dei dati reali per persona (0..1): sotto MIN_N partite servono le domande
 wData(s){return Math.min(1,s.n/EQ.FULL_N)},
 needQuiz(S,ids){return ids.filter(id=>S[id].n<EQ.FULL_N)},
 score(g,ctx){const{S,comp,ids,Q,meta,pref}=ctx,M=meta[g.id]||{},luck=M.luck!=null?M.luck:1,nPl=ctx.n>0?ctx.n:ids.length;
  const per=ids.map(id=>{const s=S[id],wd=EQ.wData(s),q=Q[id]||null,a=s.g[g.id];
   const eD=a?1-Math.exp(-a.n/3):0,fq=q?EQ.FREQ.indexOf(q.freq):-1,kn=!!(a&&a.n)||!!(q&&q.known.includes(g.id));
   const eQ=q?(kn?[0.45,0.65,0.85][fq]:[0,0.08,0.2][fq]):eD;
   const E=q?wd*eD+(1-wd)*eQ:eD;
   const sk=a&&a.n>=2?EQ.rel(a):EQ.rel(s.cat[typeof gMain==='function'?gMain(g):'']||s);
   const skQ=q?[0.85,1,1.2][fq]:sk,skill=q?wd*sk+(1-wd)*skQ:sk;
   const gu=q?q.gusto:null,c=Math.max(wd,q?0.7:0,a?Math.min(1,a.n/3):0); // c = quanto ci fidiamo dei dati su questa persona (0..1)
   return{E,F:skill*(0.6+0.8*E),gu,kn:!!kn,played:a?a.n:0,c}});
  const F=per.map(x=>x.F),m=F.reduce((a,b)=>a+b,0)/F.length,sd=Math.sqrt(F.reduce((a,b)=>a+(b-m)**2,0)/F.length);
  const imb=Math.min(1,sd/(m||1)),Es=per.map(x=>x.E),gap=Math.max(...Es)-Math.min(...Es);
  const lf=1-0.15*luck*Math.min(1,(imb+gap)*2);       // la fortuna aiuta soprattutto quando i livelli differiscono
  const H=EQ.h2h(comp,ids,g.id);
  const raw=100*(1-(0.5*imb*lf+0.3*H.v+0.2*gap*lf));
  const conf=per.reduce((a,x)=>a+x.c,0)/per.length;
  const allNew=per.every(x=>!x.played&&!x.kn),allKnow=per.every(x=>x.E>=0.3);
  // pochi dati = voto neutro: il calcolo conta solo quanto ci fidiamo dei dati; un gioco che nessuno conosce è un'incognita, non una parità perfetta
  let s=allNew?(pref==='new'?EQ.NEWP:EQ.NEU):EQ.NEU+conf*(raw-EQ.NEU);
  const gs=per.map(x=>x.gu).filter(Boolean);if(gs.length){const t=gs.reduce((a,x)=>a+EQ.GUSTO.indexOf(x)-1,0)/gs.length;s-=6*Math.abs(t-(luck-1))}
  // equilibrio dimostrato: partite già fatte insieme (decisive) e finite in modo vario, su buona parte delle coppie
  let prov=0;if(H.dec>=2&&H.n&&pref!=='new')prov=EQ.W.prov*Math.min(1,H.dec/4)*Math.max(0,1-H.v/0.4)*Math.min(1,(H.n/(H.all||1))/0.67);
  s+=prov;
  const f=EQ.fit(g,M,nPl);s+=f.d;
  if(pref==='new'&&!allNew)s-=25; // «Nuovo per tutti»: i giochi già giocati non possono battere quelli davvero nuovi
  if(pref==='known')s+=allKnow?8:-6;
  return{g,s,imb,gap,h:H,luck,allNew,allKnow,per,conf,prov,fit:f,pref,n:nPl}},
 // frasi: ogni motivo ha una priorità; si scelgono i due più forti, evitando i motivi e le frasi già usati dalle schede precedenti (used)
 why(r,i,used){used=used||{t:new Set(),k:new Set()};const h=EQ.hash(r.g.id+'|'+i),R=[],H=r.h,nn=H.dec|0;
  const pk=a=>{for(let j=0;j<a.length;j++){const t=a[(h+j)%a.length];if(!used.t.has(t)){used.t.add(t);return t}}return a[h%a.length]};
  const add=(k,p,a)=>R.push({k,p,a});
  if(r.prov>=3)add('prov',100+r.prov,[`L'avete già giocato insieme ${nn} volte e i risultati sono stati vari: l'equilibrio è dimostrato.`,`Tra di voi ${nn} partite decisive a questo gioco e nessuno domina: qui si è già visto che siete pari.`,`Le ${nn} partite fatte insieme a questo gioco sono finite in modo vario.`,`Già ${nn} sfide decisive a questo gioco e il conto resta in pari: equilibrio provato sul campo.`,`Avete già misurato le forze in ${nn} partite a questo gioco: nessuno prevale.`]);
  else if(H.dec>=2&&H.v>=0.5)add('dom',90,['Nei vostri scontri diretti a questo gioco uno dei due vince quasi sempre: l\'equilibrio è più difficile.','Qui tra voi c\'è già un favorito: le partite fatte pendono da una parte.']);
  else if(H.n&&H.v<0.2)add('h2h',52,['Nei vostri scontri diretti a questo gioco siete quasi pari.','Le partite già fatte tra voi a questo gioco sono finite in modo vario.']);
  else if(H.n)add('h2hp',40,['Qualcuno qui ha vinto più spesso, ma il resto compensa.','Gli scontri diretti pendono un po\', ma i livelli sono vicini.']);
  if(r.allNew&&r.pref==='new')add('newc',95,['Lo scoprite insieme, come avete chiesto: nessuno parte avvantaggiato.','È nuovo per tutti, proprio come volevate: si parte davvero dallo stesso via.','Nessuno di voi lo ha mai giocato, ed è proprio la novità che cercavate.']);
  else if(r.allNew)add('unk',70,['Nessuno di voi lo conosce: è un\'incognita, non si può dire quanto sarà equilibrato.','Non ci sono dati su questo gioco: lo proponiamo come scommessa.','Per voi è terra incognita: l\'equilibrio si scopre giocando.','Nessuna partita registrata a questo gioco: non possiamo dire chi parte avvantaggiato.']);
  if(r.fit.k==='best')add('fitb',60,['Con questo numero di giocatori il gioco dà il meglio di sé.','Il numero di giocatori è quello ideale per questo gioco.','È pensato proprio per un tavolo come il vostro.','A questo numero di giocatori è nel suo momento migliore.']);
  else if(r.fit.k==='rec')add('fitr',45,['Con questo numero di giocatori il gioco funziona bene.','Il numero di giocatori è adatto a questo gioco.','Regge bene il vostro numero di giocatori.']);
  else if(r.fit.k==='no')add('fitn',30,['Attenzione: a questo numero di giocatori rende meno del solito.','Con questo numero di giocatori non è la sua formula migliore.']);
  if(!r.allNew){
   if(r.luck>=1.5&&r.imb+r.gap>0.12)add('luck',55,['Un po\' di fortuna rimescola le carte e livella le differenze.','Il caso dà una mano anche a chi ha meno esperienza.']);
   if(r.gap<0.2&&r.per.some(x=>x.played))add('gap',50,['Avete un\'esperienza simile con questo gioco.','Lo conoscete più o meno allo stesso modo.','Livelli di esperienza vicini: partita aperta.']);
   if(r.conf<0.35&&r.fit.k&&r.fit.k!=='no')add('poco',65,['Abbiamo ancora pochi dati sulle vostre partite: pesa soprattutto il numero di giocatori.','Poche partite registrate su di voi: qui conta soprattutto il numero di giocatori.']);
   if(r.imb<0.12&&r.conf>=0.5)add('pari',35,['Sulla carta ve la giocate alla pari.','Il pronostico è davvero incerto.','Difficile dire chi vincerà: ottimo segno.'])}
  if(R.some(x=>x.k==='poco')){for(let j=R.length-1;j>=0;j--)if(R[j].k==='fitb'||R[j].k==='fitr')R.splice(j,1)} // con pochi dati la frase sul numero di giocatori è già nel motivo «poco»
  R.sort((a,b)=>b.p-a.p);const pick=[];
  if(R.length)pick.push(R[0]); // il motivo principale c'è sempre; il secondo è il più forte tra quelli non ancora usati dalle schede precedenti
  for(const x of R){if(pick.length<2&&!pick.includes(x)&&!used.k.has(x.k))pick.push(x)}
  for(const x of R){if(pick.length<2&&!pick.includes(x))pick.push(x)}
  pick.forEach(x=>used.k.add(x.k));
  const out=pick.map(x=>pk(x.a));
  if(!out.length)out.push(pk(['Tra i giochi possibili è quello con meno squilibri.','Buon compromesso tra esperienza e talento del gruppo.','Un compromesso ragionevole per questo gruppo.']));
  return out.join(' ')}};

// profilo di gioco per socio: validato in lettura e in scrittura (stessi vincoli dei CHECK in migrate-v29.sql)
const EQP={key:'pergioco-eqprof-v29',ID:/^[A-Za-z0-9_-]{1,40}$/,
 clean(r){if(!r||typeof r!=='object')return null;const f=r.freq??r.frequenza,g=r.gusto??r.preferenza,k=r.known??r.giochi_conosciuti;
  if(!EQ.FREQ.includes(f)||!EQ.GUSTO.includes(g))return null;const known=[...new Set((Array.isArray(k)?k:[]).filter(x=>typeof x==='string'&&EQP.ID.test(x)))].slice(0,50);return{freq:f,gusto:g,known}},
 _cache(){try{const o=JSON.parse(localStorage.getItem(this.key));return o&&typeof o==='object'?o:{}}catch(e){return{}}},
 _put(m){try{localStorage.setItem(this.key,JSON.stringify(m))}catch(e){}},
 client(){return DB.remote&&DB.mode==='online'?DB.remote.client:null},
 async load(){const raw=this._cache(),out={};const c=this.client();
  if(c){try{const{data,error}=await c.from('member_profile_gioco').select('member_id,frequenza,preferenza,giochi_conosciuti');if(!error&&Array.isArray(data)){const m={};data.forEach(r=>{const v=EQP.clean(r);if(v&&typeof r.member_id==='string'&&r.member_id.length<=60)m[r.member_id]=v});this._put(m);return m}}catch(e){}}
  for(const k in raw){const v=EQP.clean(raw[k]);if(v)out[k]=v}return out},
 async save(id,d){const v=EQP.clean(d);if(!v||typeof id!=='string'||!id||id.length>60)throw new Error('dati non validi');const c=this.client();
  if(c){const{error}=await c.from('member_profile_gioco').upsert({member_id:id,frequenza:v.freq,preferenza:v.gusto,giochi_conosciuti:v.known},{onConflict:'member_id'});if(error)throw error}
  const m=this._cache();m[id]=v;this._put(m);return v}};
async function eqOpen(){const all=await DB.members(),ms=all.filter(m=>m.active),gsAll=await DB.games(),ps=await DB.plays(),meta=typeof Meta!=='undefined'?await Meta.load():{};
 const games=gsAll.filter(g=>!g.isExp&&!(typeof isCoop==='function'&&isCoop(g)));
 const st={ids:[],guests:0,time:'0',pref:'ind',Q:await EQP.load(),off:0};let _u=null;try{_u=DB.remote?(await DB.remote.user())?.id:null}catch(e){}
 const me=all.find(m=>_u&&m.userId===_u)||null;if(me&&me.active)st.ids.push(me.id);
 // v31: chi non è staff è sempre tra i partecipanti (bloccato); senza socio collegato non può creare sfide
 const staff=typeof adminMode==='function'&&adminMode(),lock=!staff&&me&&me.active?me.id:null,noMe=!staff&&!lock;
 const keep=ids=>lock&&!ids.includes(lock)?[lock,...ids.filter(x=>x!==lock)]:ids;
 const nm=id=>{const m=all.find(x=>x.id===id);if(!m)return'?';const t=[m.nome,m.cognome].filter(Boolean).join(' ')||m.name||'Socio';return String(t).slice(0,60)};
 const top=(t,back)=>`<div class="cwz-top"><button class="cwz-back" id="eqb">← ${esc(back)}</button><span class="muted">${PGICO.i('⚖️')} Sfida equilibrata</span></div><h2 id="eqh" tabindex="-1">${esc(t)}</h2>`;
 const N=()=>st.ids.length+st.guests;
 const cand=()=>{const n=N(),T=EQ.TIME[st.time]||0;return games.filter(g=>g.min<=n&&g.max>=n&&(!T||(+g.minT||gPt(g))<=T))};
 // 1) partecipanti + filtri
 const s1=()=>{V.innerHTML=`<div class="cwz eq">${top('Chi gioca?','Partita')}
  <p class="muted">Scegli almeno 2 soci: ti proponiamo i giochi in cui la sfida è più equilibrata.</p>
  <div class="card"><button class="s" id="eqp" style="width:100%">${PGICO.i('👥')} Scegli i soci (${st.ids.length})</button>
   <div class="eqchips">${st.ids.map(id=>id===lock?`<span class="chip eqme" title="Sei sempre tra i partecipanti">${esc(nm(id))} · <b>tu</b> ${PGICO.i('🔒')}</span>`:`<span class="chip">${esc(nm(id))}</span>`).join('')}</div>${lock?'<p class="muted" style="font-size:13px;margin:4px 0 0">Partecipi sempre alle sfide che crei: puoi aggiungere o togliere gli altri soci.</p>':''}
   <label>Ospiti (non contano nei calcoli)</label><div class="row eqstep"><button class="s" id="eqgm">−</button><b id="eqgn">${st.guests}</b><button class="s" id="eqgp">+</button></div></div>
  <div class="card"><label>Giocatori al tavolo</label><p><b>${N()}</b> <span class="muted">(calcolato dai partecipanti)</span></p>
   <label>Tempo disponibile</label><div class="seg" id="eqt">${[['30','30 min'],['60','1 ora'],['120','2 ore'],['0','Senza limite']].map(([v,l])=>`<button data-v="${v}" class="${st.time===v?'on':''}">${l}</button>`).join('')}</div>
   <label>Preferenza</label><div class="seg" id="eqf">${[['ind','Indifferente'],['new','Nuovo per tutti'],['known','Che conoscono tutti']].map(([v,l])=>`<button data-v="${v}" class="${st.pref===v?'on':''}">${l}</button>`).join('')}</div></div>
  ${me&&me.active?`<p class="equpd"><a href="#" id="equ">${st.Q[me.id]?'aggiorna le mie preferenze':'indica le mie preferenze'}</a></p>`:''}
  ${noMe?'<p class="warn" id="eqnome">Il tuo account non è ancora collegato a un socio, quindi non puoi creare una sfida. Chiedi a un admin di collegarlo (Altro → Pannello admin).</p>':''}<button class="p" id="eqgo" ${st.ids.length<2||noMe?'disabled':''}>Trova la sfida più equilibrata</button>${st.ids.length<2?'<p class="muted">Servono almeno 2 soci.</p>':''}</div>`;
  $('#eqh').focus();$('#eqb').onclick=()=>go('nuova');
  $('#eqp').onclick=async()=>{const r=await pickMembers(ms,st.ids,'Chi partecipa alla sfida?');if(!r)return;st.ids=keep(r.filter(id=>ms.some(m=>m.id===id))).slice(0,20);if(lock&&!r.includes(lock))toast('Non puoi toglierti dalla sfida');s1()};
  $('#eqgm').onclick=()=>{st.guests=Math.max(0,st.guests-1);s1()};$('#eqgp').onclick=()=>{st.guests=Math.min(10,st.guests+1);s1()};
  if($('#equ'))$('#equ').onclick=e=>{e.preventDefault();const{S}=EQ.stats(ps,[me.id],games);s2(S,[me.id],true)};
  V.querySelectorAll('#eqt [data-v]').forEach(b=>b.onclick=()=>{if(b.dataset.v in EQ.TIME){st.time=b.dataset.v;s1()}});
  V.querySelectorAll('#eqf [data-v]').forEach(b=>b.onclick=()=>{if(EQ.PREF.includes(b.dataset.v)){st.pref=b.dataset.v;s1()}});
  $('#eqgo').onclick=()=>{st.ids=keep(st.ids);if(st.ids.length<2||noMe)return;st.off=0;const{S}=EQ.stats(ps,st.ids,games);const need=EQ.needQuiz(S,st.ids).filter(id=>!st.Q[id]);need.length?s2(S,need):res()}};
 // 2) pochi dati: domande rapide per chi ha poche partite
 const s2=(S,need,edit)=>{const C=cand().sort((a,b)=>EQ.hash(a.id)%7-EQ.hash(b.id)%7).sort((a,b)=>ps.filter(p=>p.gameId===b.id).length-ps.filter(p=>p.gameId===a.id).length).slice(0,8);
  const draft={};need.forEach(id=>{const q=st.Q[id];draft[id]=q?{freq:q.freq,known:q.known.slice(),gusto:q.gusto}:{freq:'',known:[],gusto:'mix'}});
  const C2=edit?[...new Map([...C,...games.filter(g=>need.some(id=>draft[id].known.includes(g.id)))].map(g=>[g.id,g])).values()].slice(0,20):C;
  V.innerHTML=`<div class="cwz eq">${top(edit?'Le mie preferenze':'Qualche domanda veloce','Chi gioca')}
  ${edit?'<p class="muted">Facoltativo: aggiorna come giochi. Le risposte restano salvate per le prossime sfide.</p>':`<p class="cwz-note">${PGICO.i('ℹ️')} Abbiamo ancora poche partite registrate per ${need.length===1?esc(nm(need[0])):'alcuni di voi'}: rispondete a due domande e la stima sarà più giusta. ${need.some(id=>S[id].n>=EQ.MIN_N)?'Per chi ha già qualche partita contiamo anche quelle.':''} Le risposte vengono salvate: non ve le richiederemo.</p>`}
  ${need.map(id=>`<div class="card eqq" data-id="${esc(id)}"><b>${esc(nm(id))}</b>
   <label>Quanto gioca?</label><div class="seg" data-k="freq">${[['raro','Ogni tanto'],['spesso','Spesso'],['vet','Veterano']].map(([v,l])=>`<button data-v="${v}" class="${draft[id].freq===v?'on':''}">${l}</button>`).join('')}</div>
   ${C2.length?`<label>Conosce già qualcuno di questi?</label><div class="eqknown" data-k="known">${C2.map(g=>`<button class="chip${draft[id].known.includes(g.id)?' on':''}" data-v="${esc(g.id)}" aria-pressed="${draft[id].known.includes(g.id)}">${esc(g.name)}</button>`).join('')}</div>`:''}
   <label>Preferisce</label><div class="seg" data-k="gusto">${[['strat','Strategia'],['mix','Un mix'],['luck','Fortuna']].map(([v,l])=>`<button data-v="${v}" class="${draft[id].gusto===v?'on':''}">${l}</button>`).join('')}</div></div>`).join('')}
  <button class="p" id="eqq">${edit?'Salva':'Calcola'}</button>${edit?'':'<button id="eqskip" class="s" style="margin-top:8px;width:100%">Salta le domande</button>'}</div>`;
  $('#eqh').focus();$('#eqb').onclick=s1;
  V.querySelectorAll('.eqq').forEach(c=>{const d=draft[c.dataset.id];if(!d)return;
   c.querySelectorAll('[data-k="freq"] button,[data-k="gusto"] button').forEach(b=>b.onclick=()=>{const k=b.parentNode.dataset.k,v=b.dataset.v;if(!(k==='freq'?EQ.FREQ:EQ.GUSTO).includes(v))return;d[k]=v;b.parentNode.querySelectorAll('button').forEach(x=>x.classList.toggle('on',x===b))});
   c.querySelectorAll('[data-k="known"] button').forEach(b=>b.onclick=()=>{const v=b.dataset.v;if(!C2.some(g=>g.id===v))return;const i=d.known.indexOf(v);if(i>=0)d.known.splice(i,1);else d.known.push(v);b.setAttribute('aria-pressed',d.known.includes(v));b.classList.toggle('on',d.known.includes(v))})});
  $('#eqq').onclick=async()=>{const miss=need.filter(id=>!draft[id].freq);if(miss.length)return toast('Indica quanto gioca '+nm(miss[0]));const b=$('#eqq');b.disabled=true;let ko=0;
   for(const id of need){const prev=st.Q[id],d=draft[id];
    // i giochi conosciuti già salvati che non erano tra le scelte mostrate restano
    const kept=prev?prev.known.filter(g=>!C2.some(x=>x.id===g)):[];const v=EQP.clean({...d,known:[...kept,...d.known]});if(!v)continue;st.Q[id]=v;
    try{await EQP.save(id,v)}catch(e){ko++}}
   if(ko)toast(PGICO.m('⚠️ Risposte usate per questa sfida ma non salvate: riprova più tardi'));else toast(edit?PGICO.m('✅ Preferenze aggiornate'):PGICO.m('✅ Risposte salvate'));
   edit?s1():res()};
  if($('#eqskip'))$('#eqskip').onclick=res};
 // 3) risultato
 const res=()=>{const{S,comp}=EQ.stats(ps,st.ids,games),ctx={S,comp,ids:st.ids,Q:st.Q,meta,pref:st.pref,n:N()},used={t:new Set(),k:new Set()};
  const L=cand().map(g=>EQ.score(g,ctx)).sort((a,b)=>b.s-a.s||a.g.name.localeCompare(b.g.name));
  if(st.off>=L.length)st.off=0;const show=L.slice(st.off,st.off+3);
  V.innerHTML=`<div class="cwz eq">${top('Le sfide più equilibrate','Modifica')}
  <p class="muted">${esc(st.ids.map(nm).join(', '))}${st.guests?` + ${st.guests} ospit${st.guests===1?'e':'i'}`:''} · ${N()} al tavolo</p>
  ${show.length?show.map((r,j)=>`<div class="card cwz-r"><div class="row"><b>${[PGICO.m('🥇'),PGICO.m('🥈'),PGICO.m('🥉')][j]} ${esc(r.g.name)}</b><span class="muted" style="flex:0 0 auto">${PGICO.i('👥')} ${esc(pRange(r.g))} · ${CLK} ~${esc(gPt(r.g))} min</span></div>${r.fit.k?`<p class="cwz-fit ${esc(r.fit.k)}">${PGICO.i('👥')} ${esc(EQ.fitTxt(r.fit,N()))}</p>`:''}<p class="cwz-why">${esc(EQ.why(r,st.off+j,used))}</p>
   <div class="cwz-btns"><button data-see="${esc(r.g.id)}">${PGICO.i('📖')} Scheda</button><button class="p" data-book="${esc(r.g.id)}">${PGICO.i('📅')} Crea tavolo</button><button class="p" data-play="${esc(r.g.id)}">${PGICO.i('⚔️')} Giochiamo questa</button></div></div>`).join('')
   :'<p class="muted">Nessun gioco della collezione va bene per questo numero di giocatori e questo tempo. Prova ad allargare il tempo.</p>'}
  <div class="cwz-btns">${L.length>3?('<button id="eqn">'+PGICO.i('🔄')+' Altra proposta</button>'):''}<button id="eqm">${PGICO.i('✏️')} Cambia partecipanti</button></div></div>`;
  $('#eqh').focus();$('#eqb').onclick=s1;$('#eqm').onclick=s1;if($('#eqn'))$('#eqn').onclick=()=>{st.off+=3;res()};
  V.querySelectorAll('[data-see]').forEach(b=>b.onclick=()=>{if(b.dataset.see)openGame(b.dataset.see)});
  V.querySelectorAll('[data-book]').forEach(b=>b.onclick=()=>EQT.book(b.dataset.book,st.ids));
  V.querySelectorAll('[data-play]').forEach(b=>b.onclick=async()=>{const r=show.find(x=>x.g.id===b.dataset.play);if(!r||r.g.coop||noMe||(lock&&!st.ids.includes(lock)))return;b.disabled=true;
   const pron={};st.ids.forEach((id,i)=>{const F=r.per[i]&&r.per[i].F;pron[id]=Math.max(0,Math.min(2,isFinite(F)?F:1))});
   try{const sf=await SF.create({memberIds:st.ids,proposti:show.map(x=>x.g.id),scelto:r.g.id,pron,nuovo:r.allNew});
    const ed={sfidaId:sf.id,gameId:r.g.id,date:romeEveningDate(),players:st.ids.map(id=>({memberId:id,score:''}))};EQD.put(ed);views.nuova(ed)}
   catch(e){b.disabled=false;toastErr(e,'SFIDA','Sfida non creata')}})};
 s1()}
// pulsante discreto in cima alla scheda Partita (solo per nuova partita, non in modifica)
(()=>{const _n=views.nuova;views.nuova=async function(ed,...a){await _n.call(this,ed,...a);if(ed&&ed.sfidaId&&!ed.id){EQD.watch(ed);return}if(ed&&(ed.id||ed.fromTable))return;EQD.banner();const h=V.querySelector('h2');if(!h||V.querySelector('#eqo'))return;
 h.insertAdjacentHTML('afterend',('<div class="eqc" id="eqo" role="button" tabindex="0" aria-label="Sfida equilibrata: trova il gioco giusto per giocare alla pari"><span class="eqi" aria-hidden="true">'+PGICO.i('⚖️')+'</span><span class="eqt"><b>Sfida equilibrata</b><small>Trova il gioco giusto per giocare alla pari</small></span><span class="eqgo" aria-hidden="true">Inizia ›</span></div>'));const e=$('#eqo');e.onclick=()=>eqOpen();e.onkeydown=k=>{if(k.key==='Enter'||k.key===' '){k.preventDefault();eqOpen()}}}})();

// anteprima — Sfida equilibrata: bozza persistente e «Crea tavolo» precompilato
// Bozza: chiave locale per telefono, scade dopo 2 giorni, si cancella quando la partita della sfida viene salvata.
const EQD={k:'pergioco-sfida-bozza',TTL:2*864e5,
 get(){try{const d=JSON.parse(localStorage.getItem(this.k)||'null');if(!d||typeof d!=='object'||!SFID(d.sfidaId)||!Array.isArray(d.players)||Date.now()-(+d.ts||0)>this.TTL){this.clear();return null}return d}catch(e){return null}},
 put(ed){try{localStorage.setItem(this.k,JSON.stringify({sfidaId:ed.sfidaId,gameId:ed.gameId,date:ed.date,players:(ed.players||[]).slice(0,20).map(x=>({memberId:x.memberId,score:String(x.score??'').slice(0,12)})),ts:Date.now()}))}catch(e){}},
 clear(){try{localStorage.removeItem(this.k)}catch(e){}},
 watch(ed){const d=this.get();const pl=$('#pl');if(!pl||!d||d.sfidaId!==ed.sfidaId)return;
  const save=()=>{const ps=[...pl.querySelectorAll('.ps')].map(i=>i.value);if(ps.length===d.players.length){d.players.forEach((x,i)=>x.score=ps[i]);this.put(d)}};
  pl.addEventListener('input',save);},
 async banner(){const d=this.get();if(!d||V.querySelector('#eqdraft'))return;const h=V.querySelector('h2');if(!h)return;
  let g=null;try{g=(await DB.games()).find(x=>x.id===d.gameId)}catch(e){}if(V.querySelector('#eqdraft'))return;
  h.insertAdjacentHTML('afterend',`<div class="sfb" id="eqdraft">${PGICO.i('⚖️')} <b>Sfida equilibrata in corso</b>${g?' · '+esc(g.name):''} · ${d.players.length} giocatori<div class="row" style="margin-top:8px"><button type="button" class="s" id="eqdgo">${PGICO.i('▶️')} Riprendi</button><button type="button" class="s" id="eqdno">${PGICO.i('✕')} Scarta</button></div></div>`);
  $('#eqdgo').onclick=()=>views.nuova({sfidaId:d.sfidaId,gameId:d.gameId,date:d.date,players:d.players});
  $('#eqdno').onclick=async()=>{if(!await ask('Scartare la sfida in corso? I punti scritti finora si perdono.'))return;this.clear();$('#eqdraft').remove()}}};
{const _a=DB.addPlay.bind(DB);DB.addPlay=async function(p,...a){const r=await _a(p,...a);try{const d=EQD.get();if(d&&p&&p.sfidaId===d.sfidaId)EQD.clear()}catch(e){}return r}}
// «Crea tavolo»: apre il form del nuovo tavolo con gioco, posti e partecipanti della sfida.
// Chi crea il tavolo ci gioca sempre. Gli altri: lo staff li siede direttamente (come «Giocatori al tavolo»),
// un socio no — il tavolo resta aperto e gli altri si siedono da soli dall'Agenda (stesso permesso di oggi).
const EQT={book(gid,ids){if(typeof gid!=='string'||gid.length>40)return;window._agPrefill={gameId:gid,memberIds:(ids||[]).slice(0,20)};go('serata');let n=0;const t=setInterval(()=>{if(document.querySelector('.agov')||++n>40){clearInterval(t);return}if(typeof tFabGo==='function'&&$('#tfab')){clearInterval(t);tFabGo()}},150)}};
