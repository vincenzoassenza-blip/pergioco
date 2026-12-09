// v41.27.2 — «Condividi» un evento. Eventi APERTI A TUTTI: link alla pagina pubblica evento.html?id=… (solo titolo, data, luogo,
// descrizione e locandina; nessun dato dei soci). Eventi SOLO SOCI: link all'app (chi non è socio vede solo l'accesso) e lo diciamo nel testo.
// Telefono: condivisione nativa (navigator.share); altrimenti menu con WhatsApp, Telegram, Facebook, X, Email e Copia link.
(()=>{
const pubblico=e=>!!e&&!e.solo_soci;
function link(e){const u=new URL(location.href);u.hash='';u.search='';u.pathname=u.pathname.replace(/[^/]*$/,'');
 if(pubblico(e)){u.pathname+='evento.html';u.searchParams.set('id',e.id)}else u.hash='eventi/'+encodeURIComponent(e.id);return u.toString()}
const nome=()=>(typeof BRAND!=='undefined'&&BRAND.v&&BRAND.v.nome)||(typeof CFG!=='undefined'&&CFG.nome)||'';
function testo(e){const r=[String(e.titolo||'Evento').slice(0,120),evData(e.inizio)+(e.luogo?' · '+String(e.luogo).slice(0,150):'')];
 if(!pubblico(e))r.push('Evento riservato ai soci: il link apre l\'app'+(nome()?' di '+nome():'')+' (serve l\'accesso).');return r.join('\n')}
const enc=encodeURIComponent;
function voci(e){const u=link(e),t=testo(e);return[
 ['wa','W','WhatsApp','https://wa.me/?text='+enc(t+'\n'+u)],
 ['tg','T','Telegram','https://t.me/share/url?url='+enc(u)+'&text='+enc(t)],
 ['fb','f','Facebook','https://www.facebook.com/sharer/sharer.php?u='+enc(u)],
 ['x','X','X','https://x.com/intent/post?text='+enc(t)+'&url='+enc(u)],
 ['em','@','Email','mailto:?subject='+enc(String(e.titolo||'Evento').slice(0,120))+'&body='+enc(t+'\n\n'+u)]]}
async function copia(u){try{await navigator.clipboard.writeText(u);return true}catch(x){try{const i=document.createElement('textarea');i.value=u;i.setAttribute('readonly','');i.style.position='fixed';i.style.opacity='0';document.body.append(i);i.select();const ok=document.execCommand('copy');i.remove();return ok}catch(y){return false}}}
function menu(e){const u=link(e),t=testo(e);
 const o=openPanel(`<div class="hrow"><h3>${PGICO.i('📤')} Condividi evento</h3></div>
 <div class="shprev"></div>
 <p class="muted shnota">${pubblico(e)?'Il link apre una pagina pubblica con titolo, data, luogo e descrizione dell\'evento: nessun dato dei soci.':'Evento solo soci: il link apre l\'app, chi non è socio vede solo la schermata di accesso.'}</p>
 <div class="shlist">${voci(e).map(([k,l,n,h])=>`<a class="shit" href="${esc(h)}" target="_blank" rel="noopener noreferrer" data-sh="${k}"><span class="shic sh-${k}" aria-hidden="true">${esc(l)}</span>${esc(n)}</a>`).join('')}
 <button type="button" class="shit" id="shcopy"><span class="shic sh-cp" aria-hidden="true">${PGICO.i('🔗')}</span>Copia link</button>
 ${navigator.share?`<button type="button" class="shit" id="shnat"><span class="shic sh-cp" aria-hidden="true">${PGICO.i('📤')}</span>Altre app…</button>`:''}</div>
 <div class="mbt"><button class="s" data-close>Chiudi</button></div>`);
 o.querySelector('.shprev').textContent=t+'\n'+u;
 o.querySelector('#shcopy').onclick=async()=>toast(await copia(u)?'Link copiato':'Copia non riuscita: tieni premuto sul link qui sopra');
 const n=o.querySelector('#shnat');if(n)n.onclick=()=>navigator.share({title:String(e.titolo||''),text:t,url:u}).catch(()=>{});
 return o}
async function condividi(e){if(!e||!e.id)return;const u=link(e),t=testo(e);
 const tel=window.matchMedia&&matchMedia('(pointer:coarse)').matches;
 if(navigator.share&&tel){try{await navigator.share({title:String(e.titolo||''),text:t,url:u});return}catch(x){if(x&&x.name==='AbortError')return}}
 return menu(e)}
window.EVSH={link,testo,voci,menu,condividi,pubblico};
})();
