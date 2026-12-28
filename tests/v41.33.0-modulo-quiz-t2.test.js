// node tests/v41.33.0-modulo-quiz-t2.test.js — v41.33.0: Modulo Quiz Tappa 2 (aggiornamento 0010: quiz settimanali, classifiche, badge).
const fs=require('fs'),path=require('path'),crypto=require('crypto');
const {APP_VERSION,swCache,hasAsset,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const ROOT=path.join(__dirname,'..');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');

chk(/^41\.(3[3-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.33.0 o successiva ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
chk(hasAsset('quiz-settimanali.js'),'quiz-settimanali.js in index.html e sw.js con ?v=');
const idx=read('index.html');
chk(idx.indexOf('src="quiz.js')<idx.indexOf('src="quiz-settimanali.js'),'quiz-settimanali.js caricato dopo quiz.js');

const AG=path.join(ROOT,'supabase','aggiornamenti');
const files=fs.readdirSync(AG).filter(f=>/^\d{4}_.*\.sql$/.test(f)).sort();
chk(files.includes('0010_modulo_quiz_t2.sql'),'presente 0010_modulo_quiz_t2.sql');
chk(+(read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1]===+files[files.length-1].slice(0,4),'DB_AGG_ATTESO = ultimo aggiornamento numerato');
chk(+(read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1]>=10,'DB_AGG_ATTESO >= 10');
const s=fs.readFileSync(path.join(AG,'0010_modulo_quiz_t2.sql'),'utf8');
const schema=read('supabase/install/schema.sql');
chk(schema.includes(s.trim())&&schema.includes(sha(s)),'schema di installazione contiene 0010 con checksum');
chk(!/egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|pergioco\.org|assenza|vincenzo/i.test(s),'migrazione generica, senza dati dell\'associazione');
const ta=read('scripts/test-aggiornamenti.sh');
chk(/0015_prova_tabella/.test(ta)&&/0016_prova_errore/.test(ta)&&/0016_nuovo/.test(ta)&&!/009[89]_|0010_prova|0011_prova|0012_prova|0013_nuovo/.test(ta),'migrazioni finte di test-aggiornamenti spostate a 0014/0015 (numerazione continua)');

// tabelle, RLS, nessun accesso diretto
for(const tb of ['quiz_asincroni','quiz_asincroni_domande','quiz_asincroni_tentativi','quiz_asincroni_risposte'])
  chk(new RegExp('alter table public\\.'+tb+' enable row level security').test(s),'RLS attiva su '+tb);
chk(/revoke all on table public\.quiz_asincroni,[\s\S]*?from public, anon, authenticated;/.test(s),'tabelle senza accesso diretto per anon/authenticated');
chk(!/grant [^;]*\bto\b[^;]*\banon\b/i.test(s)&&!/grant\s[^;]*\bto\s+(?:public\b|[^;]*,\s*public\b)/i.test(s),'nessun grant ad anon o PUBLIC');
chk(/constraint quiz_async_tent_uq unique \(asincrono_id, socio_id\)/.test(s),'tentativo unico per socio e quiz');
chk(/primary key \(tentativo_id, domanda_id\)/.test(s),'una sola risposta per domanda e tentativo');
chk(/stato in \('bozza','attivo','chiuso'\)/.test(s),'stati bozza/attivo/chiuso');
for(const col of ['ordine_domande jsonb','ordine_opzioni jsonb','indice_corrente','domanda_aperta_il','punteggio_totale','corrette_count','totale_domande','tab_switches integer not null default 0','xp_assegnati integer not null default 0','mostra_soluzioni_dopo_chiusura','secondi_default'])
  chk(s.includes(col),'colonna '+col);

const fns=[...s.matchAll(/create or replace function public\.(\w+)\(([\s\S]*?)\)\s*returns[\s\S]*?as (\$\w*\$)/g)];
chk(fns.length>=12,'funzioni trovate ('+fns.length+')');
chk(fns.every(m=>m[3]==='$function$'),'corpi funzione con delimitatore $function$');
const defs=s.split(/create or replace function /).slice(1);
const bad=defs.filter(d=>/security definer/.test(d.split('as $function$')[0])&&!/set search_path = public, pg_temp/.test(d.split('as $function$')[0])).map(d=>d.slice(0,40));
chk(bad.length===0,'ogni SECURITY DEFINER ha search_path fisso '+bad.join(','));
const rpc=['quiz_async_lista','quiz_async_salva','quiz_async_stato_set','quiz_async_inizia','quiz_async_domanda_corrente','quiz_async_rispondi','quiz_async_classifica','quiz_classifica_stagionale','quiz_badge_socio'];
for(const f of rpc){
  const d=defs.find(x=>x.startsWith('public.'+f+'('))||'';
  chk(/perform public\.require_privacy_ok\(\)/.test(d),f+': require_privacy_ok');
  chk(new RegExp('revoke all on function public\\.'+f+'\\([^)]*\\) from public, anon;').test(s)&&new RegExp('grant execute on function public\\.'+f+'\\([^)]*\\) to authenticated;').test(s),f+': revocata a public/anon, concessa ad authenticated');
}
for(const f of ['quiz_async_salva','quiz_async_stato_set']) chk(/if not public\.is_staff\(\)/.test(defs.find(x=>x.startsWith('public.'+f+'('))||''),f+': solo staff');
for(const f of ['quiz_async_copia','quiz_async_domanda_json','quiz_async_nome','quiz_async_stato_eff'])
  chk(new RegExp('revoke all on function public\\.'+f+'\\([^)]*\\) from public, anon, authenticated;').test(s),f+': funzione interna non chiamabile');

// anti-copia lato server
const dj=defs.find(x=>x.startsWith('public.quiz_async_domanda_json('))||'';
chk(/t\.ordine_domande ->> t\.indice_corrente/.test(dj)&&!/jsonb_agg\(.*domande/.test(dj),'domanda corrente: solo la domanda all\'indice corrente');
chk(!/'corrette', d\.corrette/.test(dj),'domanda corrente: mai la chiave corrette');
const ini=defs.find(x=>x.startsWith('public.quiz_async_inizia('))||'';
chk(/order by random\(\)/.test(ini)&&/on conflict \(asincrono_id, socio_id\) do nothing/.test(ini),'inizia: ordine mescolato e tentativo unico');
chk(/if not found then[\s\S]*Il quiz è chiuso/.test(ini),'inizia: un tentativo già iniziato si riprende senza cambiare ordine');
const dc=defs.find(x=>x.startsWith('public.quiz_async_domanda_corrente('))||'';
chk(/t\.socio_id <> m\.id/.test(dc),'domanda corrente: solo il proprio tentativo');
const ri=defs.find(x=>x.startsWith('public.quiz_async_rispondi('))||'';
chk(/for update/.test(ri),'rispondi: tentativo bloccato (niente doppie risposte concorrenti)');
chk(/d\.secondi \+ 3/.test(ri)&&/scaduta/.test(ri),'rispondi: scadenza controllata dal server con 3 s di tolleranza');
chk(/punti_doppi then 2/.test(ri),'rispondi: bonus punti doppi');
chk(/tab_switches = least\(10000, greatest\(tab_switches/.test(ri),'rispondi: cambi scheda salvati');
chk(/xp_assegnati = 0/.test(ri),'rispondi: esperienza assegnata una sola volta');
chk(/esito - 'corrette'/.test(ri),'rispondi: soluzione della domanda non rivelata prima della chiusura');
const cl=defs.find(x=>x.startsWith('public.quiz_async_classifica('))||'';
chk(/st or eff = 'chiuso' or mio_finito/.test(cl),'classifica: socio solo dopo aver finito o a quiz chiuso');
chk(/eff = 'chiuso' and a\.mostra_soluzioni_dopo_chiusura/.test(cl),'soluzioni solo a quiz chiuso e se previsto');
chk(/case when st then jsonb_build_object\('tab_switches'/.test(cl),'cambi scheda visibili solo allo staff');
const cs=defs.find(x=>x.startsWith('public.quiz_classifica_stagionale('))||'';
chk(/'totale','live','asincroni'/.test(cs)&&/quiz_partecipanti/.test(cs)&&/quiz_asincroni_tentativi/.test(cs),'classifica stagionale: totale/live/settimanali');
const mx=defs.find(x=>x.startsWith('public.member_xp('))||'';
chk(/quiz_asincroni_tentativi where completato_il is not null and xp_assegnati > 0/.test(mx)&&/quiz_xp_grant/.test(mx),'member_xp include gli EXP dei quiz settimanali');

// interfaccia
const q=read('quiz-settimanali.js'),css=read('quiz.css');
chk(/const L=\['A','B','C','D'\]/.test(q),'lettere A/B/C/D definite');
const tess=(q.match(/<div class="qz-opts qzs-nocopy[\s\S]*?<\/div>'/)||[''])[0];
chk(/<span class="qz-l">'\+L\[k\]\+'<\/span>/.test(tess),'tessere con la sola lettera');
chk(!/[▲◆●■✓✔★♦○△□]/.test(tess),'nessun simbolo sulle tessere');
chk(/esc\(o\.testo\)/.test(tess)&&/esc\(d\.testo\)/.test(q)&&/esc\(a\.titolo\)/.test(q),'testi escapati');
const raw=[...q.matchAll(/\+\s*(d\.testo|a\.titolo|r\.titolo|x\.nome|o\.testo|a\.descrizione)\s*\+/g)];
chk(raw.length===0,'nessun testo inserito senza esc() '+raw.map(m=>m[1]).join(','));
chk(/user-select:none/.test(css)&&/qzs-nocopy/.test(q),'copia del testo disattivata durante il gioco');
chk(/visibilitychange/.test(q)&&/addEventListener\('blur'/.test(q)&&/p_tab_switches:g\.sw/.test(q),'cambi scheda contati e inviati al server');
chk(/data-resta/.test(q),'conto alla rovescia alla chiusura');
chk(/\['totale','Totale'\],\['live','Live'\],\['asincroni','Settimanali'\]/.test(q)&&/data-qzs-anno/.test(q),'classifica stagionale con filtri e anno');
chk(/Quiz settimanali &amp; Classifica/.test(q)&&/views\.eventi/.test(q),'ingresso dalla pagina Eventi');
chk(!/function ingresso\(\)\{if\(!attivo\(\)\|\|!c\(\)/.test(q)&&/try\{if\(!attivo\(\)\|\|!c\(\)\)return r;/.test(q),'ingresso Eventi installato anche se il client Supabase non è ancora pronto (controllo dentro la vista)');
chk(!/\b(club|ludoteca)\b/i.test(q+css),'nessuna parola vietata');
for(const b of ['Primo Quiz','Costante dei Quiz','Campione del Quiz','En Plein']) chk(q.includes("name:'"+b+"'"),'badge '+b);
chk(/Badges\.list=function/.test(q),'badge Quiz nella lista del profilo');
const ic=[...q.matchAll(/PGICO\.i\('([^']+)'\)/g)].map(m=>m[1]);
chk(ic.length>0,'icone PGICO usate');
chk(!/[\u{1F300}-\u{1FAFF}]/u.test(q.replace(/PGICO\.[mi]\('[^']*'\)/g,'')),'nessuna emoji nuda in quiz-settimanali.js');
chk(/risultati del Proiettore 1280×720 con immagine/.test(css)&&/\.qz-proj:has\(\.qz-bars\):has\(\.qz-imgbox\)/.test(css),'CSS: risultati del proiettore compatti con immagine');
chk(/\['quiz','❓ Quiz','—'\]/.test(read('xp.js')),'riga Quiz nel dettaglio esperienza');

console.log('v41.33.0-modulo-quiz-t2: '+ok+'/'+n);process.exit(ok===n?0:1);
