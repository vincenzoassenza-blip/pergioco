// node tests/v41.28.0-avviso-db.test.js — v41.28.0: avviso allo staff se il database è indietro (avviso-db.js + funzione aggiornamenti_stato()).
const fs=require('fs'),path=require('path'),vm=require('vm');
const {APP_VERSION,swCache,hasAsset,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const SRC=read('avviso-db.js');
chk(/^41\.(2[8-9]|[3-9]\d)/.test(APP_VERSION),'APP_VERSION 41.28+ ('+APP_VERSION+')');chk(swCache(),'cache del service worker allineata');
chk(hasAsset('avviso-db.js')&&hasAsset('styles.css')&&hasAsset('brand.js'),'avviso-db.js, styles.css e brand.js in index.html e sw.js con ?v=');
chk(!/innerHTML|eval\(|new Function/.test(SRC),'solo textContent: niente innerHTML/eval');
// l'app si aspetta l'ultimo aggiornamento numerato presente nel repository
const files=fs.readdirSync(path.join(__dirname,'..','supabase','aggiornamenti')).filter(f=>/^\d{4}_.*\.sql$/.test(f)).sort();
const atteso=+(SRC.match(/DB_AGG_ATTESO=(\d+)/)||[])[1];
chk(atteso===+files[files.length-1].slice(0,4),'DB_AGG_ATTESO ('+atteso+') = ultimo aggiornamento numerato ('+files[files.length-1].slice(0,4)+')');
chk(/rpc\('aggiornamenti_stato'\)/.test(SRC)&&/create or replace function public\.aggiornamenti_stato\(\)/.test(read('supabase/install/schema.sql')),'la funzione chiamata esiste nello schema di installazione');
// ambiente finto
const els={};const mk=t=>({tag:t,children:[],attrs:{},textContent:'',append(...a){this.children.push(...a)},setAttribute(k,v){this.attrs[k]=v},remove(){delete els[this.id]}});
const body=mk('body');body.append=function(...a){a.forEach(e=>{els[e.id]=e;this.children.push(e)})};
const store={};
const win={__AVD_TEST:true};
const ctx={window:win,document:{readyState:'complete',body,getElementById:i=>els[i]||null,createElement:mk},sessionStorage:{getItem:k=>store[k]||null,setItem:(k,v)=>{store[k]=v}},addEventListener(){},console,setTimeout,Promise};
ctx.window=win;vm.createContext(ctx);vm.runInContext(SRC,ctx);
const A=win.AVD;
chk(!!A&&A.DB_AGG_ATTESO===atteso,'AVD esportato');
const v=A.valuta;
chk(v(2,null,2).mostra===false&&v(3,null,2).mostra===false,'database aggiornato: nessun avviso');
chk(v(1,null,2).mostra===true&&v(1,null,2).ultimo===1&&v(1,null,2).atteso===2,'database indietro (1 di 2): avviso');
chk(v(0,null,2).mostra===true,'registro vuoto: avviso');
chk(v(undefined,{code:'PGRST202',message:'Could not find the function public.aggiornamenti_stato'},2).mostra===true,'funzione assente (PGRST202): avviso con dettaglio');
chk(/aggiornamenti_stato/.test(v(undefined,{code:'42883',message:'function does not exist'},2).dettaglio),'dettaglio tecnico per lo staff');
chk(v(undefined,{code:'',message:'Failed to fetch'},2).mostra===false,'errore di rete: nessun avviso');
chk(v(undefined,{code:'P0001',message:'Solo admin o moderatori'},2).mostra===false,'non staff: nessun avviso');
chk(v('abc',null,2).mostra===false&&v(null,null,2).mostra===false&&v(-1,null,2).mostra===false&&v(1.5,null,2).mostra===false,'valori strani: nessun avviso');
// controlla(): socio non staff -> nessuna chiamata e nessuna barra; staff con db indietro -> barra con testo
(async()=>{
 const calls=[];let staff=false,dato={ultimo:1},errore=null;
 ctx.DB={status:'online',remote:{client:{rpc:async n=>{calls.push(n);return {data:errore?null:dato,error:errore}}},isAdmin:async()=>staff}};
 ctx.window.DB=ctx.DB;vm.runInContext('var DB=window.DB',ctx);
 await A.controlla();chk(calls.length===0&&!els.pgdbavv,'socio non staff: nessuna chiamata, nessuna barra');
 staff=true;await A.controlla();
 chk(calls.join()==='aggiornamenti_stato'&&!!els.pgdbavv,'staff con database indietro: barra mostrata');
 const t=els.pgdbavv&&els.pgdbavv.children[0].textContent;
 chk(new RegExp('aggiornamento 1 di '+atteso).test(t)&&/Solo staff/.test(t),'testo della barra con i numeri');
 const btn=els.pgdbavv.children[1];btn.onclick();chk(!els.pgdbavv&&store.pgdbavv==='1','«Chiudi» toglie la barra e la ricorda per la sessione');
 console.log('v41.28.0-avviso-db: '+ok+'/'+n);process.exit(ok===n?0:1);
})();
