// v41.27.4 — Calcolatrice per i punteggi del modulo partita.
// Un pulsante accanto a ogni campo «Punti» (giocatori e squadre) apre un tastierino dal basso: si scrive un calcolo (12 + 8 + 5 - 2),
// si vede il totale in tempo reale e «Applica» lo scrive nel campo (con l'evento input, così lo stato del modulo resta allineato).
// Il calcolo è fatto da un parser scritto a mano (discesa ricorsiva): niente eval, niente new Function. Solo frontend, nessun dato salvato.
const CALC=(()=>{
 const MIN=-99999,MAX=99999,LEN_MAX=60,NUM_MAX=9;
 const OPS='+-×÷';
 const E=s=>typeof esc==='function'?esc(s):String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));

 // ---- parser ----
 // Grammatica: expr = term (('+'|'-') term)* ; term = unario (('×'|'÷') unario)* ; unario = '-' unario | numero
 // Accetta anche * / x · − (meno vero) e sia la virgola sia il punto come separatore decimale. Niente parentesi, niente altro.
 function tokenizza(s){
  const t=[];let i=0;s=String(s==null?'':s);
  while(i<s.length){
   const c=s[i];
   if(c===' '||c==='\t'||c==='\u00a0'){i++;continue}
   if(c>='0'&&c<='9'||c===','||c==='.'){
    let j=i,punti=0,cifre=0;
    while(j<s.length&&(s[j]>='0'&&s[j]<='9'||s[j]===','||s[j]==='.')){if(s[j]===','||s[j]==='.')punti++;else cifre++;j++}
    if(punti>1||cifre===0||cifre>15)return{err:'Numero non valido'};
    const raw=s.slice(i,j).replace(',','.');
    t.push({k:'n',v:+raw});i=j;continue}
   if(c==='+'){t.push({k:'+'});i++;continue}
   if(c==='-'||c==='\u2212'){t.push({k:'-'});i++;continue}
   if(c==='×'||c==='*'){t.push({k:'*'});i++;continue}
   if(c==='÷'||c==='/'){t.push({k:'/'});i++;continue}
   return{err:'Carattere non ammesso'}}
  return{t}}
 // arrotonda a 2 decimali togliendo gli artefatti dei numeri in virgola mobile (0,1+0,2 → 0,3)
 function arrotonda(v){const r=Math.round((v+(v<0?-1:1)*Number.EPSILON*Math.max(1,Math.abs(v)))*100)/100;return r===0?0:r}
 // valuta(testo) → {ok:true,value} oppure {ok:false,err,code}. Con {parziale:true} ignora gli operatori lasciati in fondo («12+»).
 function valuta(src,opt){
  const tk=tokenizza(src);if(tk.err)return{ok:false,code:'sintassi',err:tk.err};
  let t=tk.t;
  if(opt&&opt.parziale)while(t.length&&t[t.length-1].k!=='n')t=t.slice(0,-1);
  if(!t.length)return{ok:false,code:'vuoto',err:'Scrivi un numero'};
  let p=0,div0=false,troppo=false;
  const unario=(prof)=>{
   if(prof>20){troppo=true;return 0}
   const x=t[p];
   if(!x)throw new Error('incompleto');
   if(x.k==='-'){p++;return -unario(prof+1)}
   if(x.k==='n'){p++;return x.v}
   throw new Error('inatteso')};
  const termine=()=>{let a=unario(0);while(p<t.length&&(t[p].k==='*'||t[p].k==='/')){const o=t[p++].k;const b=unario(0);if(o==='*')a*=b;else{if(b===0){div0=true;a=0}else a/=b}}return a};
  const espr=()=>{let a=termine();while(p<t.length&&(t[p].k==='+'||t[p].k==='-')){const o=t[p++].k;const b=termine();a=o==='+'?a+b:a-b}return a};
  let v;
  try{v=espr();if(p<t.length)throw new Error('inatteso')}catch(e){return{ok:false,code:'sintassi',err:'Calcolo non completo'}}
  if(troppo)return{ok:false,code:'sintassi',err:'Calcolo troppo complesso'};
  if(div0)return{ok:false,code:'div0',err:'Non si può dividere per zero'};
  if(!isFinite(v))return{ok:false,code:'range',err:'Risultato fuori intervallo ('+MIN+' … '+MAX+')'};
  v=arrotonda(v);
  if(v<MIN||v>MAX)return{ok:false,code:'range',err:'Risultato fuori intervallo ('+MIN+' … '+MAX+')'};
  return{ok:true,value:v}}
 // 12.5 → «12,5» (testo italiano, senza zeri finali)
 const fmt=v=>String(arrotonda(v)).replace('.',',');

 // ---- editing dell'espressione (testo con , come decimale e + - × ÷) ----
 const ultimoNumero=s=>{const m=/[0-9,]*$/.exec(s);return m?m[0]:''};
 function premi(expr,k){
  if(expr.length>=LEN_MAX&&k!=='back'&&k!=='C')return expr;
  if(k==='C')return'';
  if(k==='back')return expr.slice(0,-1);
  const ult=expr.slice(-1),isOp=c=>OPS.includes(c);
  if(k>='0'&&k<='9'&&k.length===1){
   const n=ultimoNumero(expr);
   if(n==='0')return expr.slice(0,-1)+k;
   if(n.replace(',','').length>=NUM_MAX)return expr;
   if(n.includes(',')&&n.split(',')[1].length>=4)return expr;
   return expr+k}
  if(k===','){const n=ultimoNumero(expr);if(n.includes(','))return expr;return expr+(n===''?'0,':',')}
  if(OPS.includes(k)){
   if(expr==='')return k==='-'?'-':'';
   let e=expr.endsWith(',')?expr.slice(0,-1):expr;
   if(e==='-')return e;
   const last=e.slice(-1);
   if(isOp(last)){
    if(k==='-'&&(last==='×'||last==='÷'))return e+'-';
    if(k==='-'&&last==='-')return e;
    while(e&&isOp(e.slice(-1)))e=e.slice(0,-1);
    if(e==='')return k==='-'?'-':'';
    return e+k}
   return e+k}
  return expr}
 // «5×-3» → «5 × -3»; il meno all'inizio o dopo un operatore resta attaccato al numero
 const mostra=e=>{let o='';for(let i=0;i<e.length;i++){const c=e[i];if(OPS.includes(c)&&i>0&&!OPS.includes(e[i-1]))o+=' '+c+' ';else o+=c}return o.trim()};

 // ---- interfaccia ----
 let ov=null,sheet=null,expr='',target=null,opener=null,undoBack=null,onKey=null;
 const visibili=()=>[...document.querySelectorAll('.ps')].filter(i=>!i.disabled&&!i.hidden&&!i.closest('[hidden]'));
 const nomeDi=inp=>{
  const riga=inp.closest('.tmrow');
  if(riga){const n=riga.querySelector('.tmnm');const v=n&&n.value.trim();return v||'squadra'}
  const b=inp.nextElementSibling;
  return b&&b.dataset&&b.dataset.nome?b.dataset.nome:'giocatore'};
 const start=inp=>{const v=String(inp.value==null?'':inp.value).trim();return /^-?\d+([.,]\d+)?$/.test(v)?v.replace('.',','):''};
 const q=s=>sheet.querySelector(s);
 // stato del calcolo: {testo, cls, val}; val è il numero applicabile (anche con un operatore lasciato in fondo, «12 +» vale 12)
 function stato(){
  if(expr==='')return{testo:'= 0',cls:'prov',val:null};
  const v=valuta(expr);
  if(v.ok)return{testo:'= '+fmt(v.value),cls:'',val:v.value};
  if(v.code==='sintassi'){
   const p=valuta(expr,{parziale:true});
   if(p.ok)return{testo:'= '+fmt(p.value),cls:'prov',val:p.value};
   if(p.code==='vuoto')return{testo:'= 0',cls:'prov',val:null};
   return{testo:p.err,cls:'err',val:null}}
  return{testo:v.err,cls:'err',val:null}}
 function disegna(){
  if(!sheet)return;
  const e=q('.calce'),r=q('.calcr'),ap=q('.calcap'),nx=q('.calcnx'),st=stato();
  e.textContent=expr===''?'\u00a0':mostra(expr);
  r.className='calcr'+(st.cls?' '+st.cls:'');r.textContent=st.testo;
  const okv=st.val!==null;
  ap.disabled=!okv;
  if(nx){nx.hidden=!prossimo();nx.disabled=!okv}}
 const prossimo=()=>{const l=visibili();const i=l.indexOf(target);return i>=0&&i<l.length-1?l[i+1]:null};
 function intesta(){const t=q('#calct');t.textContent='Punti di '+nomeDi(target)}
 const risultato=()=>{const st=stato();return st.val===null?null:{value:st.val}};
 function scrivi(){
  const r=risultato();if(!r)return false;
  target.value=fmt(r.value);
  target.dispatchEvent(new Event('input',{bubbles:true}));
  target.dispatchEvent(new Event('change',{bubbles:true}));
  target.classList.remove('bad');return true}
 function apri(inp,btn){
  chiudi(true);
  target=inp;opener=btn||null;expr=start(inp);
  ov=document.createElement('div');ov.className='calcov';
  ov.innerHTML='<div class="calcsh" role="dialog" aria-modal="true" aria-labelledby="calct" tabindex="-1">'
   +'<div class="calchd"><h3 id="calct"></h3><button type="button" class="calcx" data-k="x" aria-label="Chiudi la calcolatrice">'+PGICO.i('✕')+'</button></div>'
   +'<div class="calcdp"><div class="calce" aria-label="Calcolo"></div><div class="calcr" aria-live="polite"></div></div>'
   +'<div class="calcgr">'
   +['C|C|calcf','back|⌫|calcf','÷|÷|calco','×|×|calco','7|7|','8|8|','9|9|','-|−|calco','4|4|','5|5|','6|6|','+|+|calco','1|1|','2|2|','3|3|'].map(x=>{const[a,b,c]=x.split('|');return '<button type="button" class="calck '+c+'" data-k="'+E(a)+'"'+(a==='back'?' aria-label="Cancella l\'ultimo carattere"':a==='C'?' aria-label="Azzera"':a==='-'?' aria-label="Meno"':'')+'>'+E(b)+'</button>'}).join('')
   +'<button type="button" class="calck calcap" data-k="ok">Applica</button>'
   +'<button type="button" class="calck calc0" data-k="0">0</button><button type="button" class="calck" data-k=",">,</button>'
   +'</div>'
   +'<button type="button" class="calcnx" data-k="next">Applica e prossimo ▸</button></div>';
  sheet=ov.firstChild;document.body.appendChild(ov);
  intesta();disegna();
  ov.addEventListener('click',ev=>{
   if(ev.target===ov)return chiudi();
   const b=ev.target.closest('button[data-k]');if(!b||!sheet.contains(b))return;
   azione(b.dataset.k)});
  onKey=ev=>tasto(ev);document.addEventListener('keydown',onKey,true);
  if(typeof backClose==='function')undoBack=backClose(()=>{undoBack=null;chiudi(true)});
  sheet.focus()}
 function azione(k){
  if(k==='x')return chiudi();
  if(k==='ok'){if(scrivi())chiudi();return}
  if(k==='next'){
   const nx=prossimo();if(!scrivi()||!nx)return;
   target=nx;expr=start(nx);intesta();disegna();
   const b=nx.nextElementSibling&&nx.nextElementSibling.classList.contains('pcalc')?nx.nextElementSibling:null;if(b)opener=b;
   try{nx.scrollIntoView({block:'center',behavior:'smooth'})}catch(e){}
   return}
  expr=premi(expr,k);disegna()}
 function tasto(ev){
  if(!ov)return;
  if(ev.ctrlKey||ev.metaKey||ev.altKey)return;
  const k=ev.key;let a=null;
  if(k==='Escape'){a='x'}
  else if(k==='Enter'){a='ok'}
  else if(k==='Backspace'){a='back'}
  else if(k==='Delete'||k==='c'||k==='C'){a='C'}
  else if(k.length===1&&k>='0'&&k<='9'){a=k}
  else if(k===','||k==='.'){a=','}
  else if(k==='+'){a='+'}
  else if(k==='-'){a='-'}
  else if(k==='*'||k==='x'||k==='X'){a='×'}
  else if(k==='/'){a='÷'}
  else if(k==='Tab'){
   const f=[...sheet.querySelectorAll('button:not([disabled]):not([hidden])')];if(!f.length)return;
   const i=f.indexOf(document.activeElement);const n=ev.shiftKey?(i<=0?f.length-1:i-1):(i<0||i===f.length-1?0:i+1);
   ev.preventDefault();f[n].focus();return}
  if(a===null)return;
  ev.preventDefault();ev.stopPropagation();
  if(a==='x'){ev.stopImmediatePropagation()}
  azione(a)}
 function chiudi(silenzioso){
  if(!ov)return;
  document.removeEventListener('keydown',onKey,true);onKey=null;
  ov.remove();ov=null;sheet=null;
  const o=opener;target=null;opener=null;
  if(undoBack){const u=undoBack;undoBack=null;if(!silenzioso)u()}
  if(o&&document.contains(o)){try{o.focus({preventScroll:true})}catch(e){}}}

 // HTML del pulsante accanto al campo Punti (nome del giocatore o della squadra: sempre passato da esc)
 function btn(nome){
  const n=String(nome==null||nome===''?'giocatore':nome);
  return '<button type="button" class="s pcalc" data-nome="'+E(n)+'" aria-label="Calcolatrice per '+E(n)+'">'+PGICO.i('🧮')+'</button>'}

 document.addEventListener('click',ev=>{
  const b=ev.target.closest&&ev.target.closest('.pcalc');if(!b)return;
  const inp=b.previousElementSibling;
  if(!inp||!inp.classList.contains('ps'))return;
  ev.preventDefault();ev.stopPropagation();apri(inp,b)});

 return{valuta,fmt,premi,mostra,btn,apri,chiudi,arrotonda,MIN,MAX,aperta:()=>!!ov}})();
if(typeof window!=='undefined')window.CALC=CALC;
