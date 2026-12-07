// node tests/v41.25-installazione.test.js — esegue scripts/test-installazione.sh (Postgres LOCALE usa-e-getta, nessuna rete: ~1 s).
// Installazione su DB vuoto, seconda installazione, controllo di sicurezza, prove funzionali. Se Postgres non è installato: saltato.
const cp=require('child_process'),fs=require('fs');
if(!fs.readdirSync('/usr/lib/postgresql').length){console.log('v41.25-installazione: saltato (Postgres non installato)');process.exit(0)}
const r=cp.spawnSync('bash',[__dirname+'/../scripts/test-installazione.sh'],{encoding:'utf8',env:{...process.env,PERGIOCO_PG_PORT:String(54329+(+process.env.PGT_BASE||0)/1000),PERGIOCO_PG_DIR:'/tmp/pergioco-pg-locale-'+(process.env.PGT_BASE||0)}});
const out=(r.stdout||'')+(r.stderr||'');const m=out.match(/risultato: (\d+)\/(\d+)/);
console.log(out.split('\n').filter(l=>/FAIL/.test(l)).join('\n'));
console.log('v41.25-installazione: '+(m?m[1]+'/'+m[2]:'nessun risultato'));process.exit(r.status===0&&m&&m[1]===m[2]?0:1);
