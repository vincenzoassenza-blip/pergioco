// node tests/v41.29-suggerimenti-ospiti.test.js — v41.29.0: BP-41 suggerimenti anonimi (Community) e BP-42 ospiti inseriti dallo staff.
// Controlli su sorgenti e interfaccia con ambiente finto. Le regole del database sono provate da scripts/db-test-v41.29.sql (lanciato da test-installazione.sh).
const fs=require('fs'),path=require('path'),vm=require('vm'),crypto=require('crypto');
const {APP_VERSION,swCache,hasAsset,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const NOTA="Nessuna idea è troppo piccola! Il tuo suggerimento arriva allo staff senza il tuo nome. Solo il responsabile dell'app può risalire a chi l'ha scritto, e solo se il messaggio contiene offese.";
const PRIV="Suggerimenti: i suggerimenti inviati tramite l'app sono mostrati allo staff in forma anonima. L'identità dell'autore viene conservata e può essere consultata esclusivamente dal responsabile tecnico dell'app, solo in caso di contenuti offensivi o abusivi; ogni consultazione viene registrata.";
chk(/^41\.(29|[3-9]\d)/.test(APP_VERSION),'APP_VERSION 41.29+ ('+APP_VERSION+')');chk(swCache(),'cache del service worker allineata');
chk(hasAsset('suggerimenti.js')&&hasAsset('eventi.js')&&hasAsset('styles.css'),'suggerimenti.js, eventi.js e styles.css in index.html e sw.js con ?v=');
// ---- aggiornamento 0003
const f=path.join(__dirname,'..','supabase','aggiornamenti','0003_suggerimenti_ospiti_staff.sql'),SQL=fs.readFileSync(f,'utf8');
const schema=read('supabase/install/schema.sql');
chk(+(read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1]>=3,'DB_AGG_ATTESO >= 3');
chk(schema.includes(SQL.trim())&&schema.includes(crypto.createHash('sha256').update(SQL).digest('hex')),'0003 nello schema di installazione, con il checksum del file');
{const body=SQL.replace(/--.*$/gm,'');const ins=[...body.matchAll(/insert into public\.(\w+)/gi)].map(m=>m[1]);chk(!/delete from/i.test(body)&&ins.every(x=>['suggerimenti','suggerimenti_log','evento_ospiti_staff'].includes(x)),'0003 senza dati dell\'associazione (inserimenti solo nelle funzioni, nelle nuove tabelle)')}
chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|pergioco|assenza|vincenzo/i.test(SQL),'0003 generico: nessun riferimento a PerGioco o a persone');
const fn=(SQL.match(/create or replace function public\.(suggeriment[io]_?\w*|evento_ospiti_staff_\w+)/g)||[]);
chk(fn.length===11,'11 funzioni nuove ('+fn.length+')');
chk((SQL.match(/security definer set search_path = public/g)||[]).length>=fn.length-0,'tutte SECURITY DEFINER con search_path fisso');
chk(/char_length\(testo\) between 1 and 1000/.test(SQL),'vincolo DB: testo massimo 1000');
chk(/enable row level security/.test(SQL)&&/revoke all on table public\.suggerimenti from public, anon, authenticated/.test(SQL),'RLS e nessun accesso diretto');
chk(!/grant execute[^;]*\banon\b/.test(SQL),'nessun grant ad anon');
const sg=SQL.slice(SQL.indexOf('function public.suggerimenti_staff'),SQL.indexOf('function public.suggerimento_stato'));
chk(!/autore/.test(sg.replace(/s\.autore|where sup[^;]*/g,'')),'la funzione dello staff non restituisce mai l\'autore');
chk(/perform public\.require_privacy_ok\(\)/.test(SQL.slice(SQL.indexOf('function public.suggerimento_invia'))),'require_privacy_ok nelle funzioni di scrittura');
// ---- testi esatti
chk(read('suggerimenti.js').includes("Nessuna idea è troppo piccola! Il tuo suggerimento arriva allo staff senza il tuo nome. Solo il responsabile dell\\'app può risalire a chi l\\'ha scritto, e solo se il messaggio contiene offese."),'testo sotto il riquadro: esatto');
chk(read('privacy.js').includes(PRIV),'informativa (privacy.js): riga esatta');
chk(read('supabase/install/privacy-modello.txt').includes(PRIV),'modello di installazione: riga esatta');
chk(!/pergioco/i.test(PRIV),'la riga privacy non nomina PerGioco');
// ---- interfaccia Suggerimenti (ambiente finto)
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
function mondo(modo,mio,staff){const out={html:''};const calls=[];
 const client={rpc:async(f,a)=>{calls.push(f);if(f==='suggerimenti_miei')return{data:mio,error:null};if(f==='suggerimenti_staff')return staff?{data:staff,error:null}:{data:null,error:{message:'Solo admin o moderatori'}};return{data:null,error:null}}};
 const views={giocatori:async()=>'r'};const V={insertAdjacentHTML:(w,h)=>{out.html=h}};
 const win={CP_CLIENT:client};
 const ctx={window:win,views,V,$:()=>null,esc,PGICO:{i:x=>x,m:x=>x},DB:{status:'online'},adminMode:()=>modo!=='socio',toast(){},ask:async()=>true,document:{}};
 vm.createContext(ctx);vm.runInContext(read('suggerimenti.js'),ctx);
 return {run:()=>views.giocatori(),out,win,calls}}
(async()=>{
 let m=mondo('socio',{puo_inviare:true,ultimo:null},null);await m.run();
 chk(m.win.SG41.NOTA===NOTA,'NOTA esportata uguale al testo approvato');
 chk(m.out.html.includes(esc(NOTA)),'il riquadro mostra il testo esatto');
 chk(/<textarea id="sgtxt" maxlength="1000"/.test(m.out.html),'textarea con maxlength 1000');
 chk(!m.calls.includes('suggerimenti_staff'),'il socio non chiama la lista staff');
 chk(!/sgstaff/.test(m.out.html),'il socio non vede la sezione staff');
 m=mondo('socio',{puo_inviare:false,ultimo:{id:'1',testo:'<img src=x onerror=alert(1)>',stato:'nuovo',creato_il:'2026-12-15T05:00:00Z'}},null);await m.run();
 chk(!/<textarea/.test(m.out.html)&&/sgblocco/.test(m.out.html),'suggerimento «nuovo»: niente modulo, messaggio di attesa');
 chk(!/<img/.test(m.out.html)&&m.out.html.includes('&lt;img'),'XSS: il testo è escapato');
 chk(/Nuovo/.test(m.out.html),'lo stato del proprio suggerimento è visibile');
 for(const st of ['valutazione','fatto','scartato']){m=mondo('socio',{puo_inviare:true,ultimo:{id:'1',testo:'t',stato:st,creato_il:'2026-12-15T05:00:00Z'}},null);await m.run();chk(/<textarea/.test(m.out.html),'stato «'+st+'»: si può inviare un altro suggerimento')}
 const lista=[{id:'a1',testo:'<script>x()</script>',stato:'nuovo',creato_il:'2026-12-15T05:00:00Z',nascosto:false},{id:'b2',testo:'offesa',stato:'nuovo',creato_il:'2026-12-14T05:00:00Z',nascosto:true}];
 m=mondo('staff',{puo_inviare:true,ultimo:null},{superadmin:false,lista:lista.slice(0,1).map(({nascosto,...r})=>r)});await m.run();
 chk(/sgstaff/.test(m.out.html)&&/data-sgst="a1"/.test(m.out.html),'moderatore: lista e cambio stato');
 chk(!/<script/.test(m.out.html),'XSS: il testo nella lista staff è escapato');
 chk(!/data-sgh=|data-sgr=|sglog/.test(m.out.html),'moderatore: niente Nascondi, Mostra autore, registro');
 chk(!/autore/i.test(m.out.html.replace(/Registro consultazioni autori/g,'').replace(/Mostra autore/g,'')),'la lista non mostra alcun autore');
 chk(['nuovo','valutazione','fatto','scartato'].every(k=>m.out.html.includes('value="'+k+'"')),'i 4 stati sono selezionabili');
 m=mondo('staff',{puo_inviare:true,ultimo:null},{superadmin:true,lista});await m.run();
 chk(/data-sgh="a1" data-on="1"/.test(m.out.html),'superadmin: Nascondi sui messaggi visibili');
 chk(/data-sgh="b2" data-on="0"/.test(m.out.html)&&/data-sgr="b2"/.test(m.out.html),'superadmin: Ripristina e Mostra autore solo sul messaggio nascosto');
 chk(!/data-sgr="a1"/.test(m.out.html),'superadmin: niente Mostra autore su un messaggio non nascosto');
 chk(/id="sglog"/.test(m.out.html),'superadmin: registro consultazioni');
 // ---- BP-42: sezione ospiti dello staff (estratta da eventi.js)
 const ev=read('eventi.js');const a=ev.indexOf('function osStaffHtml'),b=ev.indexOf('function osStaffBind');
 chk(a>0&&b>a,'osStaffHtml presente in eventi.js');
 const c2={esc,PGICO:{i:x=>x},maxOsp:e=>e.max_ospiti||0,hasQO:e=>e.quota_ospiti!=null,euro:x=>'€ '+x,evData:()=>'data',mLink:(i,t)=>'<a>'+t+'</a>'};vm.createContext(c2);vm.runInContext(ev.slice(a,b)+';this.f=osStaffHtml',c2);
 const e1={max_ospiti:2,posti:4},os=[{id:'o1',nome:'<b>Ospite</b>',inserito_member:'m1',inserito_nome:'Marta <i>Mod</i>',creato_il:'x',presente:false}];
 let h=c2.f(e1,os,false);
 chk(h.includes('id="osadd"')&&h.includes('data-ostogli="o1"')&&h.includes('inserito da'),'evento aperto: aggiungi, togli e chi ha inserito');
 chk(!/<b>Ospite|<i>Mod/.test(h)&&h.includes('&lt;b&gt;Ospite'),'XSS: nome ospite e inseritore escapati');
 chk(!c2.f({max_ospiti:0,posti:4},[],false).includes('id="osadd"'),'evento senza ospiti: niente modulo');
 chk(!c2.f(e1,os,true).includes('id="osadd"')&&!c2.f(e1,os,true).includes('data-ostogli'),'evento concluso: niente modifiche');
 for(const r of ['evento_ospiti_staff_lista','evento_ospiti_staff_aggiungi','evento_ospiti_staff_togli','evento_ospiti_staff_presente'])chk(ev.includes("rpc('"+r+"'"),'eventi.js chiama '+r);
 chk(/staff.*ospiti_staff|ospiti_staff/.test(ev)&&/occ=ps\.filter[^;]*\+os\.length/.test(ev),'il conteggio posti dello staff include gli ospiti dello staff');
 console.log('v41.29-suggerimenti-ospiti: '+ok+'/'+n);process.exit(ok===n?0:1)})();
