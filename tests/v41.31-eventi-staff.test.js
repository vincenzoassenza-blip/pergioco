// node tests/v41.31-eventi-staff.test.js — v41.31.0: prenotazione soci da staff e sostituzione ospite -> socio (aggiornamento 0006).
const fs=require('fs'),path=require('path'),vm=require('vm'),crypto=require('crypto');
const {APP_VERSION,swCache,hasAsset,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};

chk(/^41\.(3[1-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.31+ ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
chk(hasAsset('eventi.js')&&hasAsset('styles.css')&&hasAsset('avviso-db.js'),'eventi.js, styles.css e avviso-db.js in index.html e sw.js con ?v=');
chk(+(read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1]>=6,'DB_AGG_ATTESO >= 6');

// ---- aggiornamento 0006
const f=path.join(__dirname,'..','supabase','aggiornamenti','0006_eventi_prenota_socio_sostituisci_ospite.sql');
const SQL=fs.readFileSync(f,'utf8');
const schema=read('supabase/install/schema.sql');
chk(schema.includes(SQL.trim())&&schema.includes(crypto.createHash('sha256').update(SQL).digest('hex')),'0006 nello schema di installazione con checksum');
chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|pergioco|assenza|vincenzo/i.test(SQL),'0006 generico senza dati dell\'associazione');
chk((SQL.match(/create or replace function public\.evento_(staff_prenota|ospite_sostituisci)/g)||[]).length===2,'2 funzioni nuove in 0006');
chk((SQL.match(/security definer set search_path = public as \$function\$/g)||[]).length===2,'entrambe SECURITY DEFINER con search_path fisso e delimitatori $function$');
chk((SQL.match(/perform public\.require_privacy_ok\(\)/g)||[]).length===2,'require_privacy_ok in entrambe le RPC');
chk((SQL.match(/if not public\.is_staff\(\)/g)||[]).length===2,'controllo is_staff in entrambe le RPC');
chk(!/grant execute[^;]*\banon\b/i.test(SQL),'nessun grant ad anon');
chk(/drop not null/i.test(SQL)===false,'user_id resta NOT NULL');
chk(/for update/i.test(SQL),'lock for update presente per atomicità');

// ---- interfaccia (eventi.js)
const ev=read('eventi.js');
chk(ev.includes("rpc('evento_staff_prenota'")&&ev.includes("rpc('evento_ospite_sostituisci'"),'eventi.js chiama le 2 nuove RPC');
chk(ev.includes('id="evstbook"')&&ev.includes('Prenota un socio'),'pulsante Prenota un socio presente');
chk(ev.includes('data-psost=')&&ev.includes('data-osost=')&&ev.includes('È diventato socio'),'pulsanti È diventato socio per ospiti socio e staff');
chk(!/\b(club|ludoteca)\b/i.test(ev.slice(ev.indexOf('function evPickSocioUI'),ev.indexOf('async function mieiEventiHtml'))),'nessuna parola vietata nei nuovi testi');

// ---- test XSS e filtro soci su evPickSocioUI
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const a=ev.indexOf('function evPickSocioUI'),b=ev.indexOf('function evStaffPrenotaModal');
chk(a>0&&b>a,'evPickSocioUI presente');
let lastListHtml='';
const fakeInp={value:'',oninput:null};
const fakeLst={_h:'',get innerHTML(){return this._h},set innerHTML(v){this._h=v;lastListHtml=v},querySelectorAll:()=>[]};
const fakeBox={innerHTML:'',querySelector:s=>s==='.evpick-search'?fakeInp:fakeLst};
const ctx={esc,ATTIVE:['confermata','in_attesa_conferma','attesa'],memberName:m=>(m.nome+' '+(m.cognome||'')).trim()};
vm.createContext(ctx);vm.runInContext(ev.slice(a,b)+';this.f=evPickSocioUI;',ctx);
ctx.f(fakeBox,[
  {id:'m1',nome:'<img src=x>',cognome:'Rossi',active:true,sospeso:false,userId:'u1'},
  {id:'m2',nome:'Senza',cognome:'Account',active:true,sospeso:false,userId:null},
  {id:'m3',nome:'Inattivo',cognome:'Off',active:false,sospeso:false,userId:'u3'},
  {id:'m4',nome:'Sospeso',cognome:'Sos',active:true,sospeso:true,userId:'u4'},
  {id:'m5',nome:'Gia',cognome:'Prenotato',active:true,sospeso:false,userId:'u5'}
],[{member_id:'m5',stato:'confermata'}],{disattivaPrenotati:true});
chk(lastListHtml.includes('&lt;img src=x&gt;')&&!lastListHtml.includes('<img src=x>'),'XSS: nome socio escapato nella lista');
chk(!lastListHtml.includes('Senza Account')&&!lastListHtml.includes('Inattivo Off')&&!lastListHtml.includes('Sospeso Sos'),'mostra solo soci attivi non sospesi con account');
chk(lastListHtml.includes('già prenotato')&&lastListHtml.includes('disabled'),'socio già prenotato marcato e disabilitato in Prenota un socio');

console.log('v41.31-eventi-staff: '+ok+'/'+n);process.exit(ok===n?0:1);
