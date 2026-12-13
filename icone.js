// v41.26.0 — icone duotone dallo sprite in index.html (nessun CDN). Uso:
//  PGICO.el('i-dado','ico-giochi') · PGICO.html(...) · PGICO.i('📅') → icona al posto dell'emoji (le emoji non in elenco restano com'è)
//  PGICO.m(testo) → marca le emoji dell'interfaccia (solo le stringhe scritte nel codice) · PGICO.frag(testo) / PGICO.set(nodo,testo) → le trasforma in icone.
// Le emoji scritte dagli utenti (nomi, note, avatar) non passano mai da qui: restano emoji.
(function(w){
const NS='http://www.w3.org/2000/svg';
function icoEl(id,cls){
  const s=document.createElementNS(NS,'svg');
  s.setAttribute('class',('ico'+(cls?' '+cls:'')).trim());
  s.setAttribute('aria-hidden','true');s.setAttribute('focusable','false');s.setAttribute('viewBox','0 0 24 24');
  const uf=document.createElementNS(NS,'use');uf.setAttribute('href','#'+id+'-f');uf.setAttribute('class','icf');
  const us=document.createElementNS(NS,'use');us.setAttribute('href','#'+id+'-s');us.setAttribute('class','ics');
  s.append(uf,us);return s;
}
function icoHTML(id,cls){return '<svg class="ico'+(cls?' '+cls:'')+'" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><use href="#'+id+'-f" class="icf"/><use href="#'+id+'-s" class="ics"/></svg>'}
// emoji → [icona, tinta]. Le emoji senza voce qui (avatar, badge, animali, personaggi di gioco) restano emoji.
const M={
'⚠':['avviso','avviso'],'✋':['avviso','avviso'],'⛔':['vieta','esci'],'🚫':['vieta','esci'],'📴':['vieta','neutro'],'ℹ':['info','info'],
'🔍':['cerca','info'],'🔎':['cerca','info'],'🔒':['lucchetto','neutro'],'🗑':['cestino','esci'],'✏':['matita','profilo'],'✍':['matita','profilo'],'📝':['matita','profilo'],
'➕':['piu','ok'],'✕':['chiudi','neutro'],'✖':['chiudi','neutro'],'❌':['chiudi','esci'],'✅':['check','ok'],'✔':['spunta','ok'],'✓':['spunta','ok'],
'⭐':['stella','record'],'🌟':['stella','record'],'✨':['festa','evviva'],'🎉':['coriandoli','evviva'],'🏆':['coppa','record'],'🏅':['medaglia','record'],'🎖':['medaglia','record'],
'🥇':['medaglia1','oro'],'🥈':['medaglia2','argento'],'🥉':['medaglia3','bronzo'],
'👥':['persone','community'],'🙋':['utente','profilo'],'🤝':['coop','community'],'👤':['utente','profilo'],'🧑':['utente','profilo'],'🧍':['utente','profilo'],
'📅':['agenda','agenda'],'📆':['agenda','agenda'],'🕒':['orologio','agenda'],'🕑':['orologio','agenda'],'⏰':['orologio','agenda'],'⏳':['orologio','agenda'],'⏱':['cronometro','agenda'],
'📍':['luogo','agenda'],'📌':['luogo','agenda'],'🛡':['scudo','gestione'],'⚙':['ingranaggio','gestione'],'🔧':['ingranaggio','gestione'],'🛠':['ingranaggio','gestione'],'🧰':['ingranaggio','gestione'],
'📥':['scarica','profilo'],'⬇':['scarica','profilo'],'📤':['carica','profilo'],'📚':['libro','giochi'],'📖':['libro','giochi'],'📕':['libro-segnalibro','giochi'],'📜':['pergamena','giochi'],
'📊':['grafico','stasera'],'📈':['trend','stasera'],'❤':['cuore','affetto'],'👍':['pollice','profilo'],'💡':['lampadina','record'],'🎁':['regalo','evviva'],'🔑':['chiave','record'],
'📸':['fotocamera','profilo'],'📄':['documento','neutro'],'📋':['documento','neutro'],'🧾':['documento','neutro'],'📎':['graffetta','neutro'],
'⚖':['bilancia','stasera'],'⚔':['spade','profilo'],'🎲':['dado','giochi'],'🧩':['puzzle','giochi'],'🪑':['sedia','agenda'],'🌙':['luna','stasera'],'🏁':['flag','flag'],
'↩':['indietro','neutro'],'➡':['avanti','profilo'],'▶':['avanti','profilo'],'↗':['esterno','profilo'],'↔':['cambio','cambio'],'🔄':['ricarica','profilo'],'🔁':['ricarica','profilo'],'🔀':['ricarica','profilo'],
'💾':['salva','neutro'],'🏷':['etichetta','giochi'],'🏠':['casa','agenda'],'⚡':['fulmine','record'],'🔥':['fiamma','agenda'],'🗳':['sondaggio','stasera'],'🎟':['biglietto','agenda'],'💶':['euro','community'],
'👁':['occhio','neutro'],'🎂':['torta','agenda'],'📦':['pacco','agenda'],'🗄':['archivio','neutro'],'🌐':['globo','profilo'],'🏢':['edificio','neutro'],'🏛':['edificio','neutro'],'🖨':['stampante','neutro'],
'✉':['busta','profilo'],'📣':['megafono','agenda'],'✂':['forbici','neutro'],'🎯':['bersaglio','profilo'],'🧭':['bussola','giochi'],'🗺':['mappa','giochi'],'🗂':['cartella','neutro'],
'🐉':['d20','giochi'],'🎓':['laurea','record'],'🧪':['razzo','agenda'],'🚀':['razzo','agenda'],'🎴':['scatola','giochi'],'🔽':['imbuto','giochi'],'🎭':['mago','gestione'],'🧞':['lampadina','record'],'🎪':['tendone','agenda'],'👑':['corona','record'],'🥊':['pugno','record'],'🗡':['spada','profilo'],'💎':['gemma','record'],'💬':['uno','record'],'🧮':['calcolatrice','profilo']
};
const norm=e=>String(e).replace(/\uFE0F/g,'');
const KEYS=Object.keys(M).sort((a,b)=>b.length-a.length).map(k=>k.replace(/[.*+?^${}()|[\]\\]/g,'\\$&'));
const RX=new RegExp('('+KEYS.join('|')+')\\uFE0F?','gu');
const RM=/\uE000([^\uE001]*)\uE001/g;
function ic(e,cls){const m=M[norm(e)];return m?{id:'i-'+m[0],cls:'ico-'+m[1]+(cls?' '+cls:'')}:null}
// emoji → svg (stringa HTML); se non è nell'elenco resta emoji
function i(e,cls){const x=ic(e,cls);return x?icoHTML(x.id,x.cls):e}
// stringa di interfaccia → stringa con segnaposto (sicura nel testo); da trasformare con frag/set
function m(s){return String(s).replace(RX,(a,k)=>'\uE000'+norm(k)+'\uE001')}
function frag(s){const f=document.createDocumentFragment();s=String(s);let last=0,r;RM.lastIndex=0;
  while((r=RM.exec(s))){if(r.index>last)f.append(s.slice(last,r.index));const x=ic(r[1]);if(x)f.append(icoEl(x.id,x.cls));else f.append(r[1]);last=r.index+r[0].length}
  if(last<s.length)f.append(s.slice(last));return f}
function set(n,s){n.replaceChildren(frag(s));return n}
function plain(s){return String(s).replace(RM,(a,k)=>k.length===1?k+'\uFE0F':k)}
w.PGICO={sweep,el:icoEl,html:icoHTML,i,m,frag,set,plain,has:e=>!!M[norm(e)],MAP:M};

// Rete di sicurezza: dove un testo con segnaposto (PGICO.m) finisce nella pagina — textContent, innerHTML, modali, avvisi — lo trasforma in icona.
// Nei campi che non possono contenere un'icona (title, placeholder, aria-label, option) i segnaposto tornano emoji.
const MK='\uE000',ATT=['title','placeholder','aria-label','alt','value'];
const ATTSEL=ATT.map(a=>'['+a+'*="'+MK+'"]').join(',');
function conv(t){const p=t.parentNode;if(!p||t.nodeValue.indexOf(MK)<0)return;
  if(p.nodeType===1&&/^(OPTION|TEXTAREA|SCRIPT|STYLE|TITLE)$/.test(p.nodeName)){t.nodeValue=plain(t.nodeValue);return}
  t.replaceWith(frag(t.nodeValue))}
function sweep(root){
  if(!root)return;
  if(root.nodeType===3){conv(root);return}
  if(root.nodeType!==1&&root.nodeType!==11)return;
  if(root.nodeType===1&&root.matches&&root.matches(ATTSEL))ATT.forEach(a=>{const v=root.getAttribute(a);if(v&&v.indexOf(MK)>=0)root.setAttribute(a,plain(v))});
  if(root.querySelectorAll)root.querySelectorAll(ATTSEL).forEach(e=>ATT.forEach(a=>{const v=e.getAttribute(a);if(v&&v.indexOf(MK)>=0)e.setAttribute(a,plain(v))}));
  const w=document.createTreeWalker(root,4);const hit=[];let n;while((n=w.nextNode()))if(n.nodeValue.indexOf(MK)>=0)hit.push(n);
  hit.forEach(conv)}
function start(){
  if(!document.body||w.__pgicoObs)return;w.__pgicoObs=1;
  new MutationObserver(rs=>{for(const r of rs){
    if(r.type==='characterData')conv(r.target);
    else if(r.type==='attributes'){const v=r.target.getAttribute(r.attributeName);if(v&&v.indexOf(MK)>=0)r.target.setAttribute(r.attributeName,plain(v))}
    else r.addedNodes.forEach(sweep)}
  }).observe(document.documentElement,{childList:true,subtree:true,characterData:true,attributes:true,attributeFilter:ATT});
  sweep(document.body)}
if(typeof document!=='undefined'&&document.readyState!=='loading')start();else if(typeof document!=='undefined')document.addEventListener('DOMContentLoaded',start);
})(window);
