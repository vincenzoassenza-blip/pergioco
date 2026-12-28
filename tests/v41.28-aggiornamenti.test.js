// node tests/v41.28-aggiornamenti.test.js — primo passo del sistema di aggiornamenti (registro + 0001).
// Parte 1 (file): nomi NNNN_descrizione.sql, numerazione continua da 0001, nessun riferimento a una singola associazione
// (pergioco, domini, riferimenti di progetto, email), nessun dato; schema di installazione con registro e 0001 segnato.
// Parte 2 (Postgres LOCALE usa-e-getta): scripts/test-aggiornamenti.sh. Il controllo sul database di TEST è
// scripts/db-test-aggiornamenti.py (via API, fuori da test-all come le altre prove sul database di test).
const cp=require('child_process'),fs=require('fs'),path=require('path'),crypto=require('crypto');
const ROOT=path.join(__dirname,'..'),AGG=path.join(ROOT,'supabase','aggiornamenti');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const R=p=>fs.readFileSync(path.join(ROOT,p),'utf8');

const tutti=fs.readdirSync(AGG).filter(f=>f!=='README.md').sort();
const files=tutti.filter(f=>/^\d{4}_[a-z0-9_]+\.sql$/.test(f));
chk(files.length>=1,'almeno 0001 presente');
chk(tutti.length===files.length,'solo file NNNN_descrizione.sql (e README) nella cartella: '+tutti.join(', '));
const nums=files.map(f=>+f.slice(0,4));
chk(nums.every((x,i)=>x===i+1),'numerazione continua da 0001 senza buchi né doppioni: '+nums.join(','));
chk(files[0]==='0001_registro_aggiornamenti.sql','0001 è il registro');
chk(fs.existsSync(path.join(AGG,'README.md')),'README presente');

const VIETATI=[/pergioco/i,/app\.pergioco\.org/i,/egmrtcezrjyoynlhknpz/,/oosqsjbtlixufqscdwou/,/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/,/assenza|vincenzo|ragusa|modica/i,/supabase\.co/i,/https?:\/\//i,/via zama/i];
for(const f of files){const s=fs.readFileSync(path.join(AGG,f),'utf8');
  for(const v of VIETATI) chk(!v.test(s),f+': nessun riferimento vietato '+v);
  // mai dati dell'associazione: gli unici insert ammessi sono nel registro
  const ins=[...s.replace(/\$function\$[\s\S]*?\$function\$/g,'').matchAll(/\binsert\s+into\s+([a-z_."]+)/gi)].map(m=>m[1].toLowerCase());
  chk(ins.every(t=>(t==='public.aggiornamenti_applicati'||t==='storage.buckets')),f+': nessun insert fuori dal registro ('+ins.join(',')+')');
  chk(!/\b(copy|truncate)\b/i.test(s.replace(/--.*$/gm,'')),f+': niente copy/truncate');
}
// checksum di 0001 coerente con quello scritto nel file
const a1=fs.readFileSync(path.join(AGG,'0001_registro_aggiornamenti.sql'),'utf8');
const m=a1.match(/'([0-9a-f]{64})'/);
chk(!!m&&crypto.createHash('sha256').update(a1.replace("'"+m[1]+"'","'"+'0'.repeat(64)+"'")).digest('hex')===m[1],'checksum di 0001 corretto');

const S=R('supabase/install/schema.sql');
chk(/create table if not exists public\.aggiornamenti_applicati/.test(S),'schema di installazione: tabella registro');
chk(/alter table public\.aggiornamenti_applicati enable row level security/.test(S),'schema di installazione: RLS');
chk(/revoke all on table public\.aggiornamenti_applicati from public, anon, authenticated/.test(S),'schema di installazione: anon e authenticated revocati');
chk(S.includes(a1.trim()),'schema di installazione: contiene lo stesso testo di 0001 (quindi 0001 già segnato)');
chk(/PROD not in url/.test(R('scripts/db-test-aggiornamenti.py'))&&/TEST='oosqsjbtlixufqscdwou'/.test(R('scripts/db-test-aggiornamenti.py')),'db-test-aggiornamenti parla solo con il test');
// ogni aggiornamento è riportato in fondo allo schema (stesso testo) e la rigenerazione non li perde
const marker=[...S.matchAll(/^-- ---- aggiornamento (\d{4}) /gm)].map(m=>m[1]);
chk(marker.join()===files.map(f=>f.slice(0,4)).join(),'schema di installazione: un blocco per ogni aggiornamento, in ordine ('+marker.join()+')');
for(const f of files){const t=fs.readFileSync(path.join(AGG,f),'utf8'),ck=crypto.createHash('sha256').update(t).digest('hex');
  chk(S.includes('-- ---- aggiornamento '+f.slice(0,4)+' (stesso testo di supabase/aggiornamenti/'+f+') ----\n'+t.trimEnd()+'\n'),'schema di installazione: blocco di '+f+' identico al file');
  if(!f.startsWith('0001_'))chk(S.includes("values ("+(+f.slice(0,4))+", '"+f+"', '"+ck+"', 'installazione') on conflict"),'schema di installazione: '+f+' già segnato nel registro');}
const G=R('scripts/genera-schema-install.py');
chk(/def blocchi_aggiornamenti/.test(G)&&/senza_aggiornamenti\(D\)/.test(G)&&/--solo-aggiornamenti/.test(G),'genera-schema-install.py riporta i blocchi degli aggiornamenti');
const AA=R('scripts/aggiorna-associazione.py');
chk(/consenti-produzione/.test(AA)&&/egmrtcezrjyoynlhknpz/.test(AA)&&/single-transaction/.test(AA),'aggiorna-associazione: rifiuta la produzione senza flag, una transazione per file');
const fileN=n, fileOk=ok;

let p2='saltato';
if(fs.existsSync('/usr/lib/postgresql')&&fs.readdirSync('/usr/lib/postgresql').length){
  const r=cp.spawnSync('bash',[path.join(ROOT,'scripts/test-aggiornamenti.sh')],{encoding:'utf8',env:{...process.env,PERGIOCO_PG_PORT:String(54329+(+process.env.PGT_BASE||0)/1000),PERGIOCO_PG_DIR:'/tmp/pergioco-pg-locale-'+(process.env.PGT_BASE||0)}});
  const out=(r.stdout||'')+(r.stderr||'');const mm=out.match(/risultato: (\d+)\/(\d+)/);
  console.log(out.split('\n').filter(l=>/FAIL|ERROR/.test(l)).join('\n'));
  p2=mm?mm[1]+'/'+mm[2]:'nessun risultato';
  chk(r.status===0&&mm&&mm[1]===mm[2],'prova locale Postgres: '+p2);
} else console.log('Postgres non installato: prova locale saltata');
console.log('v41.28-aggiornamenti: file '+fileOk+'/'+fileN+' locale '+p2+' — totale '+ok+'/'+n);
process.exit(ok===n?0:1);
