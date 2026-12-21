// node tests/v41.30-donatori.test.js — v41.30.0: badge donatori (gemme e mini lavatrice), aggiornamento 0005.
// Controlli su sorgenti e funzioni dell'interfaccia. Le regole del database sono provate da scripts/db-test-v41.30.sql (lanciato da test-installazione.sh).
const fs=require('fs'),path=require('path'),vm=require('vm'),crypto=require('crypto');
const {APP_VERSION,swCache,hasAsset,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
chk(/^41\.(3\d|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.30+ ('+APP_VERSION+')');chk(swCache(),'cache del service worker allineata');
chk(hasAsset('ricompense.js')&&hasAsset('styles.css')&&hasAsset('brand.js')&&hasAsset('avviso-db.js'),'ricompense.js, styles.css, brand.js e avviso-db.js in index.html e sw.js con ?v=');
// ---- aggiornamento 0005
const f=path.join(__dirname,'..','supabase','aggiornamenti','0005_badge_donatori.sql'),SQL=fs.readFileSync(f,'utf8');
const schema=read('supabase/install/schema.sql'),body=SQL.replace(/--.*$/gm,'');
chk(schema.includes(SQL.trim())&&schema.includes(crypto.createHash('sha256').update(SQL).digest('hex')),'0005 nello schema di installazione, con il checksum del file');
chk(!/\b(insert into|update|delete from)\s+(public\.)?(ricompense|socio_ricompense|socio_ricompensa_scelte|members)\b/i.test(body.replace(/\$[a-z]*\$[\s\S]*?\$[a-z]*\$/gi,'')),'0005: nessuna scrittura di dati fuori dalle funzioni');
chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|pergioco|assenza|vincenzo/i.test(SQL),'0005 generico');
chk(/create or replace function public\.staff_donatore_livello\(p_member text, p_livello integer\)[\s\S]*?security definer set search_path = public/.test(SQL),'staff_donatore_livello SECURITY DEFINER con search_path fisso');
const fn=SQL.slice(SQL.indexOf('function public.staff_donatore_livello'),SQL.indexOf('revoke all on function public.staff_donatore_livello'));
chk(/perform public\.require_privacy_ok\(\)/.test(fn)&&/not public\.is_staff\(\)/.test(fn),'require_privacy_ok e controllo staff');
chk(/p_livello not between 0 and 4/.test(fn),'livello 0-4');
chk(/revoke all on function public\.staff_donatore_livello\(text, integer\) from public, anon;/.test(SQL)&&/grant execute on function public\.staff_donatore_livello\(text, integer\) to authenticated, service_role;/.test(SQL),'grant solo ad authenticated, revoke da PUBLIC e anon');
chk(!/grant execute[^;]*\banon\b/.test(SQL),'nessun grant ad anon');
chk(/create unique index if not exists socio_ricompense_un_donatore/.test(SQL),'indice unico: un solo livello per socio');
for(const k of ['gemma-ametista','gemma-rubino','gemma-diamante','lavatrice'])chk(SQL.includes("'"+k+"'"),'icona '+k+' ammessa nel DB');
chk(SQL.includes("'lavatrice-av'"),'avatar lavatrice-av ammesso nel DB');
chk(/'donatore-4','Chi più spende meno spende'/.test(SQL)&&/'oro'/.test(SQL),'livello 4 «Chi più spende meno spende» con cornice d\'oro');
for(const p of ['gemma-ametista','gemma-rubino','gemma-diamante','lavatrice'])chk(fs.existsSync(path.join(__dirname,'..','img/ricompense/icone/'+p+'.svg')),'file icona '+p);
chk(fs.existsSync(path.join(__dirname,'..','img/ricompense/avatar/lavatrice-av.svg')),'file avatar lavatrice-av');
chk(!/miele/i.test(['gemma-ametista','gemma-rubino','gemma-diamante','lavatrice'].map(p=>read('img/ricompense/icone/'+p+'.svg')).join('')+read('img/ricompense/avatar/lavatrice-av.svg')),'nessun marchio nelle icone');
// ---- interfaccia
const rc=read('ricompense.js');
chk(/isDon\(id\)\{return \/\^donatore-\[1-4\]\$\//.test(rc),'riconoscimento dei livelli donatore');
chk(/catalogo\.filter\(r=>!this\.isDon\(r\.id\)\)/.test(rc),'livelli donatore nascosti dalla scheda Ricompense');
chk(/STAFF_VIEWS\.push\('donatori'\)/.test(rc),'vista donatori riservata allo staff');
chk(/adminMode\(\)&&!V\.querySelector\('\.dncard'\)/.test(rc),'riquadro nel profilo solo per lo staff');
chk(/rpc\('staff_donatore_livello'/.test(rc),'l\'interfaccia chiama staff_donatore_livello');
chk(!/innerHTML\s*=\s*[^;]*memberName\(m\)(?!\))/.test(rc.slice(rc.indexOf('drawDon'))),'nomi soci escapati');
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const ctx={esc,PGICO:{i:x=>x},RC:null};vm.createContext(ctx);
vm.runInContext(rc.slice(rc.indexOf('const RC={'),rc.indexOf('// Vista Gestione'))+'\nthis.RC_=RC;',ctx);
const RC=ctx.RC_;
chk(RC.icoOk('gemma-ametista')&&RC.icoOk('lavatrice')&&RC.avOk('lavatrice-av'),'icone e avatar ammessi nell\'app');
RC.data=RC.norm({catalogo:[{id:'donatore-1',nome:'Sostenitore',titolo:'Sostenitore',icona:'gemma-ametista',priorita:40},{id:'socio-fondatore',nome:'Socio fondatore',icona:'socio-fondatore-b',priorita:100,avatar:['custode-arco']}],
  assegnate:[{member_id:'m1',ricompensa_id:'donatore-1'},{member_id:'m2',ricompensa_id:'socio-fondatore'},{member_id:'m2',ricompensa_id:'donatore-1'}],scelte:[]});
chk(RC.donLivello('m1')===1&&RC.donLivello('m3')===0,'livello letto dalle assegnazioni');
chk(RC.effetti('m1').icona==='gemma-ametista'&&RC.effetti('m1').titolo==='Sostenitore','socio donatore: gemma e titolo');
chk(RC.effetti('m2').icona==='socio-fondatore-b','fondatore e donatore: icona del fondatore di default');
const h=RC.donCardHtml({id:'<img src=x>',nome:'<b>'});
chk(!h.includes('<img src=x>'),'XSS: id nel riquadro');
console.log('v41.30-donatori: '+ok+'/'+n);process.exit(ok===n?0:1);
