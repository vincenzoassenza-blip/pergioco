// v41.27.2 — Pagina PUBBLICA di un evento aperto a tutti (link «Condividi»). Nessun accesso, nessuna libreria esterna:
// chiama solo la funzione evento_pubblico(p_id) (concessa ad anon) che restituisce titolo, data, luogo, descrizione e locandina.
// Tutto via textContent/attributi: nessun HTML con dati. Nessun dato di soci, squadra, partecipanti, quote o posti.
(()=>{
const C=window.PERGIOCO_CONFIG||{},$=s=>document.querySelector(s);
const el=(t,c,x)=>{const e=document.createElement(t);if(c)e.className=c;if(x!=null)e.textContent=x;return e};
const nome=String(C.nome||'').slice(0,60),ente=String(C.nomeCompleto||C.nome||'').slice(0,120);
const TZ='Europe/Rome';
const data=iso=>{const d=new Date(iso);if(isNaN(d))return'';const s=d.toLocaleString('it-IT',{timeZone:TZ,weekday:'long',day:'numeric',month:'long',year:'numeric'});
 return s.charAt(0).toUpperCase()+s.slice(1)+', ore '+d.toLocaleTimeString('it-IT',{timeZone:TZ,hour:'2-digit',minute:'2-digit',hourCycle:'h23'})};
const UUID=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const httpsOk=u=>typeof u==='string'&&u.length<=500&&/^https:\/\/[^\s<>"'\\]+$/.test(u);
function app(){const u=new URL(location.href);u.search='';u.hash='';u.pathname=u.pathname.replace(/[^/]*$/,'');return u.toString()}
function invito(box){const c=el('section','epcard epinv');c.append(el('h2',null,'Vuoi partecipare?'),
 el('p',null,'Le prenotazioni si fanno dall\'app'+(nome?' di '+nome:'')+', riservata a chi fa parte dell\'associazione. Per informazioni o per associarti contattaci:'));
 const bt=el('div','epbt');const a=el('a','epb p','Apri l\'app');a.href=app();bt.append(a);
 if(/^[^@\s<>"]+@[^@\s<>"]+\.[a-z]{2,}$/i.test(C.email||'')){const m=el('a','epb','Scrivici');m.href='mailto:'+C.email;bt.append(m)}
 if(/^[A-Za-z0-9._]{1,30}$/.test(C.instagram||'')){const i=el('a','epb','Instagram');i.href='https://www.instagram.com/'+C.instagram+'/';i.target='_blank';i.rel='noopener noreferrer';bt.append(i)}
 c.append(bt,el('p','epmuted','L\'app si installa dal browser: aprila e scegli «Aggiungi a schermata Home».'));box.append(c)}
function errore(box,msg,code){box.textContent='';const c=el('section','epcard');c.append(el('h1',null,'Evento non disponibile'),el('p',null,msg));if(code)c.append(el('p','epmuted','Codice: '+code));box.append(c);invito(box)}
async function main(){const box=$('#ep');if(nome){$('#epbrand').textContent=nome;document.title='Evento – '+nome}
 $('#epft').textContent=ente?ente:'';
 const id=new URLSearchParams(location.search).get('id')||'';
 if(!UUID.test(id))return errore(box,'Il link non è completo: chiedi di nuovo il link a chi te l\'ha mandato.','E-EVPUB-ID');
 if(!/^https:\/\/[a-z0-9]{20}\.supabase\.co$/.test(C.supabaseUrl||'')||!C.supabaseAnonKey)return errore(box,'Configurazione del sito non disponibile.','E-EVPUB-CFG');
 let e=null;try{const k=String(C.supabaseAnonKey),h={'Content-Type':'application/json',apikey:k};if(!/^sb_publishable_/.test(k))h.Authorization='Bearer '+k;
  const r=await fetch(C.supabaseUrl+'/rest/v1/rpc/evento_pubblico',{method:'POST',headers:h,body:JSON.stringify({p_id:id}),credentials:'omit',referrerPolicy:'no-referrer'});
  if(!r.ok)return errore(box,'Non riusciamo a caricare l\'evento in questo momento. Riprova più tardi.','E-EVPUB-'+r.status);e=await r.json()}
 catch(x){return errore(box,'Connessione non riuscita. Controlla la rete e riprova.','E-EVPUB-NET')}
 if(!e||typeof e!=='object'||!e.titolo)return errore(box,'L\'evento non esiste, è riservato ai soci, è stato annullato oppure non è più in programma.','E-EVPUB-404');
 box.textContent='';const c=el('article','epcard');
 if(httpsOk(e.immagine)){const im=el('img','epimg');im.alt='Locandina dell\'evento';im.referrerPolicy='no-referrer';im.decoding='async';im.src=e.immagine;im.onerror=()=>im.remove();c.append(im)}
 const t=String(e.titolo).slice(0,120);c.append(el('h1',null,t));document.title=t+(nome?' – '+nome:'');
 const dl=el('dl','epinfo');const riga=(k,v)=>{if(!v)return;dl.append(el('dt',null,k),el('dd',null,v))};riga('Quando',data(e.inizio));riga('Dove',e.luogo?String(e.luogo).slice(0,150):'');c.append(dl);
 const passato=e.concluso||new Date(e.inizio)<new Date(Date.now()-12*36e5);if(passato)c.append(el('p','epstato','Questo evento si è già svolto.'));
 if(e.descrizione)c.append(el('p','epdesc',String(e.descrizione).slice(0,3000)));
 box.append(c);invito(box)}
main();
})();
