// v41.28.0 — Avviso SOLO allo staff quando il database è indietro rispetto all'app.
// Il database ha un registro degli aggiornamenti numerati (supabase/aggiornamenti); la funzione aggiornamenti_stato() (solo staff) dice
// l'ultimo applicato. Questa versione dell'app si aspetta almeno DB_AGG_ATTESO: se il database è più indietro, lo staff vede una barra
// con il numero e il dettaglio tecnico. Soci e visitatori non vedono né chiamano nulla. Errori di rete: nessun avviso.
// QUANDO si aggiunge un aggiornamento numerato che l'app richiede, alzare DB_AGG_ATTESO.
(()=>{
const DB_AGG_ATTESO=10;
const online=()=>typeof DB!=='undefined'&&DB.remote&&DB.status==='online'&&DB.remote.client;
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
// funzione pura: decide se avvisare. ultimo = numero letto (o null se la lettura è fallita), err = errore della chiamata
function valuta(ultimo,err,atteso){atteso=atteso||DB_AGG_ATTESO;
 if(err){const c=String(err.code||''),m=String(err.message||err||'');
  // funzione assente = database più vecchio di 0002; altri errori (rete, permessi) non sono un database indietro
  if(c==='PGRST202'||c==='42883'||/Could not find the function|does not exist/i.test(m))return{mostra:true,ultimo:0,atteso,dettaglio:'aggiornamenti_stato non trovata ('+(c||'?')+')'};
  return{mostra:false}}
 if(ultimo==null)return{mostra:false};const n=Number(ultimo);if(!Number.isInteger(n)||n<0)return{mostra:false};
 return n<atteso?{mostra:true,ultimo:n,atteso,dettaglio:''}:{mostra:false}}
function barra(v){if(document.getElementById('pgdbavv'))return;
 const b=document.createElement('div');b.id='pgdbavv';b.className='pgdbavv';b.setAttribute('role','status');
 const t=document.createElement('span');
 t.textContent='Solo staff: il database non è aggiornato all\'ultima versione dell\'app (aggiornamento '+v.ultimo+' di '+v.atteso+'). Alcune funzioni potrebbero non andare: chi gestisce l\'app deve applicare gli aggiornamenti.'+(v.dettaglio?' Dettaglio tecnico (solo staff): '+v.dettaglio+'.':'');
 const x=document.createElement('button');x.type='button';x.textContent='Chiudi';x.setAttribute('aria-label','Chiudi avviso');
 x.onclick=()=>{try{sessionStorage.setItem('pgdbavv','1')}catch(e){}b.remove()};
 b.append(t,x);document.body.append(b)}
let fatto=false;
async function controlla(){if(fatto||!online())return;
 try{if(sessionStorage.getItem('pgdbavv')==='1')return}catch(e){}
 let staff=false;try{staff=await DB.remote.isAdmin()}catch(e){return}
 if(!staff)return;fatto=true;
 let ultimo=null,err=null;
 try{const {data,error}=await DB.remote.client.rpc('aggiornamenti_stato');if(error)throw error;ultimo=data&&data.ultimo}catch(e){err=e}
 const v=valuta(ultimo,err);if(err&&!v.mostra)console.warn('stato aggiornamenti',err);
 if(v.mostra)barra(v)}
async function boot(){for(let k=0;k<900;k++){if(!document.body.classList.contains('gate')&&online())break;await sleep(2000)}
 await sleep(4000);controlla()}
if(typeof document!=='undefined'&&!window.__AVD_TEST){if(document.readyState==='loading')addEventListener('DOMContentLoaded',()=>boot(),{once:true});else boot()}
window.AVD={valuta,controlla,DB_AGG_ATTESO};
})();
