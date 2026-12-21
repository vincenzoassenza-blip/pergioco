// v41.27.2 — Avviso dei NUOVI badge all'apertura dell'app (tutti i badge, compresi i passaggi di livello bronzo/argento/oro).
// L'elenco dei badge già visti sta sul server (badge_visti_leggi / badge_visti_segna, solo il proprio socio): la prima volta registra
// tutto senza avviso; un badge perso e poi riottenuto non viene rimostrato (l'elenco cresce soltanto). Non si sovrappone al benvenuto
// né ad altri avvisi: aspetta che non ci siano dialoghi o pannelli aperti. Nomi e descrizioni solo via textContent.
(()=>{
const RX=/^[A-Za-z0-9][A-Za-z0-9:._-]{0,79}$/,LIV=['','Bronzo','Argento','Oro'];
const online=()=>typeof DB!=='undefined'&&DB.remote&&DB.status==='online'&&DB.remote.client;
const rpc=async(n,a)=>{const {data,error}=await DB.remote.client.rpc(n,a||{});if(error)throw error;return data};
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const icoHtml=x=>typeof x==='function'?x():(typeof PGICO!=='undefined'&&PGICO.has(x)?PGICO.i(x):esc(String(x||'')));
async function me(){const u=await DB.remote.user();if(!u)return null;return (await DB.members()).find(m=>m.userId===u.id)||null}
// tutti i badge sbloccati ora: [{k,f,icon,name,desc,lv}]; ok=false se una fonte non era disponibile
async function raccogli(m){let ok=true;const out=[];const add=(k,f,icon,name,desc,lv)=>{if(RX.test(k)&&!out.some(x=>x.k===k))out.push({k,f:f||k,icon,name,desc:desc||'',lv:lv||0})};
 try{if(typeof MOD!=='undefined'&&!MOD.loaded&&MOD.load)await MOD.load()}catch(e){}
 try{if(typeof GDRB!=='undefined'&&GDRB.ensure)await GDRB.ensure()}catch(e){ok=false}
 try{if(typeof PS!=='undefined'&&PS.load){if(!PS.d)await PS.load();if(!PS.d)ok=false}}catch(e){ok=false}
 try{const c=await badgeCtx();Badges.list('m:'+m.id,c).filter(b=>b.on&&!/^(ev|sq):/.test(String(b.id))).forEach(b=>add('b:'+b.id,'',b.icon,b.name,b.desc,0))}catch(e){ok=false;console.warn('avviso badge',e)}
 try{const pz=await rpc('evento_presenze',{p_member:m.id})||{};if(+pz.eventi>=5)add('ev:5','',()=>PGICO.i('🎟'),'Presente a 5 eventi','Hai partecipato a 5 eventi dell\'associazione.');if(+pz.tornei>=1)add('ev:torneo','',()=>PGICO.i('🏆'),'Torneista','Hai partecipato a un torneo.')}catch(e){ok=false}
 if(typeof SQ!=='undefined')try{const d=await SQ.contributi(m.id)||{},f=d.fam||{};
  if(+d.svolti>0)add('sq:pv','',()=>PGICO.i('🚀'),'Prima volta','Prima volta nella squadra di un evento.');
  Object.entries(SQ.FAM).forEach(([k,[lab,ico]])=>{const l=SQ.liv(+f[k]||0,SQ.SOGLIE);for(let i=1;i<=l;i++)add('sq:'+k+':'+i,'sq:'+k,ico,lab,'Squadra degli eventi.',i)});
  {const l=SQ.liv(+d.grazie||0,SQ.SOGLIE_GRAZIE);for(let i=1;i<=l;i++)add('sq:grazie:'+i,'sq:grazie',()=>PGICO.i('❤'),'Il più ringraziato','«Grazie» ricevuti dai partecipanti agli eventi.',i)}
 }catch(e){ok=false}
 return{ok,list:out}}
async function segna(keys){for(let i=0;i<keys.length;i+=300)await rpc('badge_visti_segna',{p_chiavi:keys.slice(i,i+300)})}
// per famiglia (es. «Ideatore») solo il livello più alto appena raggiunto
function compatta(l){const by={};l.forEach(x=>{const o=by[x.f];if(!o||x.lv>o.lv)by[x.f]=x});return Object.values(by)}
const occupato=()=>document.body.classList.contains('gate')||!!document.querySelector('dialog[open],.mdl,#pghint,#pgwel,#pgbdg');
async function libero(){for(let k=0;k<900;k++){if(!occupato()){await sleep(1200);if(!occupato())return true}await sleep(2000)}return false}
function el(t,c,x){const e=document.createElement(t);if(c)e.className=c;if(x!=null)e.textContent=x;return e}
function mostra(nuovi){const d=document.createElement('dialog');d.id='pgbdg';d.className='pgbdg';d.setAttribute('aria-labelledby','pgbdgt');
 d.addEventListener('close',()=>d.remove());const chiudi=()=>{try{d.close()}catch(e){d.remove()}};
 const x=el('button','pgbx');x.type='button';x.setAttribute('aria-label','Chiudi');x.innerHTML=PGICO.i('✕');x.onclick=chiudi;
 const hd=el('div','pgbhd');hd.innerHTML=PGICO.i('🎉');const h=el('h2',null,nuovi.length===1?'Nuovo badge!':nuovi.length+' nuovi badge!');h.id='pgbdgt';hd.append(h);
 const sub=el('p','pgbsub',nuovi.length===1?'Complimenti, hai sbloccato un nuovo badge.':'Ecco cosa hai sbloccato dall\'ultima volta.');d.append(x,hd,sub);
 if(nuovi.length===1){const b=nuovi[0];const big=el('div','pgbbig b'+b.lv);big.innerHTML=icoHtml(b.icon);big.setAttribute('aria-hidden','true');d.append(big,el('div','pgbname',b.name));
  if(b.lv){const w=el('div');w.append(el('span','pgblv lv'+b.lv,LIV[b.lv]));d.append(w)}if(b.desc)d.append(el('p','pgbdesc',b.desc))}
 else{const ul=el('ul','pgblist');nuovi.slice(0,6).forEach(b=>{const li=el('li'),ic=el('span','pgbic b'+b.lv);ic.innerHTML=icoHtml(b.icon);ic.setAttribute('aria-hidden','true');
   const t=el('span','pgbt');t.append(el('b',null,b.name),el('small',null,b.desc));li.append(ic,t);if(b.lv)li.append(el('span','pgblv lv'+b.lv,LIV[b.lv]));ul.append(li)});
  d.append(ul);if(nuovi.length>6)d.append(el('p','pgbsub','… e altri '+(nuovi.length-6)+'. Li trovi tutti nel tuo profilo.'))}
 const bt=el('div','pgbbt'),c=el('button','s','Chiudi'),v=el('button','p');c.type=v.type='button';v.innerHTML=PGICO.i('🏅')+' Vedi i badge';
 c.onclick=chiudi;v.onclick=()=>{chiudi();window._pv=null;if(typeof go==='function')go('profilo')};bt.append(c,v);d.append(bt);
 document.body.append(d);if(d.showModal)d.showModal();else d.setAttribute('open','');v.focus();return d}
let fatto=false;
async function controlla(){if(fatto||!online())return;const m=await me();if(!m)return;fatto=true;
 try{const letti=await rpc('badge_visti_leggi');const {ok,list}=await raccogli(m);
  if(!letti||!letti.inizializzato){if(ok)await segna(list.map(x=>x.k));return}  // prima volta: registra senza avviso
  const visti=new Set(letti.chiavi||[]),nuovi=list.filter(x=>!visti.has(x.k));if(!nuovi.length)return;
  if(!await libero())return;await segna(nuovi.map(x=>x.k));mostra(compatta(nuovi))}catch(e){console.warn('avviso badge',e)}}
// dopo l'avvio: si aspetta l'accesso (fino a 30 minuti), poi come il benvenuto fino a 10 s il pulsante avatar, così il benvenuto parte per primo
async function boot(){for(let k=0;k<900;k++){if(!document.body.classList.contains('gate')&&online())break;await sleep(2000)}
 for(let k=0;k<40;k++){const a=document.getElementById('avbtn');if(a&&!a.hidden)break;await sleep(250)}
 await sleep(2500);if(!online())return;await libero();controlla()}
if(document.readyState==='loading')addEventListener('DOMContentLoaded',()=>boot(),{once:true});else boot();
window.AVB={raccogli,compatta,mostra,controlla,RX};
})();
