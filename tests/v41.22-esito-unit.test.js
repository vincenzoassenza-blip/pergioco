// node tests/v41.22-esito-unit.test.js
// v41.22: partite competitive senza punteggio (solo vittoria/sconfitta)
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const {APP_VERSION, swCache, hasAsset} = require('./appver');
const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

assert.ok(/^41\.(2[2-9]|[3-9]\d)/.test(APP_VERSION), 'APP_VERSION 41.22+');
assert.ok(swCache(), 'cache SW allineata');
['app.js','data.js','partita.js','sb.js','errori.js','styles.css','brand.js','mie-partite.js'].forEach(a => {
  assert.ok(hasAsset(a), 'asset in cache: '+a);
});

const sql = read('supabase/migrate-v41.22.sql');
assert.ok(/alter table public\.plays add column if not exists scoring text/.test(sql), 'colonna scoring');
assert.ok(/plays_scoring_chk/.test(sql) && /scoring in \('points', 'winloss'\)/.test(sql), 'check points|winloss');
assert.ok(/create or replace function public\.plays_scoring_check\(\)/.test(sql), 'trigger function');
assert.ok(/before insert or update on public\.plays/.test(sql), 'trigger su insert/update');
assert.ok(/Nelle partite senza punteggio i punti devono restare vuoti/.test(sql), 'vincolo punteggi vuoti in winloss');
assert.ok(/La modalita cooperativa non usa la sola vittoria o sconfitta/.test(sql), 'winloss incompatibile col cooperativo');
assert.ok(!/security definer/i.test(sql), 'niente SECURITY DEFINER nella validazione');
assert.ok(/revoke all on function public\.plays_scoring_check\(\) from public, anon/.test(sql), 'revoke funzione ad anon');
assert.ok(/revoke all on table public\.plays from public, anon/.test(sql), 'revoke tabella ad anon');
assert.ok(/grant select \(scoring\), insert \(scoring\), update \(scoring\) on public\.plays to authenticated/.test(sql), 'grant authenticated sulla colonna');
assert.ok(/require_privacy_ok già in vigore|require_privacy_ok gia in vigore/.test(sql), 'nota privacy');

const data = read('data.js');
const vm = require('vm');
const start = data.indexOf('function isGdrPlay');
const end = data.indexOf('const uid=');
assert.ok(start >= 0 && end > start, 'funzioni data.js trovate');
const ctx = {};
vm.createContext(ctx);
vm.runInContext(data.slice(start, end), ctx);

let p = {coop:false, scoring:'winloss', players:[{memberId:'a',winner:true,score:null},{memberId:'b',winner:false,score:null}]};
ctx.setWinners(p);
assert.strictEqual(p.players[0].winner, true, 'winloss: tiene il vincitore indicato');
assert.strictEqual(p.players[1].winner, false, 'winloss: tiene lo sconfitto');
assert.strictEqual(p.players[0].score, null, 'winloss: azzera i punti');

p = {coop:false, scoring:'points', players:[{memberId:'a',score:10},{memberId:'b',score:12},{memberId:'c',score:''}]};
ctx.setWinners(p);
assert.deepStrictEqual(p.players.map(x=>!!x.winner), [false,true,false], 'points: vince il punteggio più alto');

p = {coop:true, groupWin:true, players:[{memberId:'a',score:null},{memberId:'b',score:null}]};
ctx.setWinners(p);
assert.ok(p.players.every(x=>x.winner), 'coop: tutti vincono insieme');

p = {playKind:'gdr', players:[{memberId:'a',winner:true}]};
ctx.setWinners(p);
assert.ok(p.players.every(x=>x.winner===false), 'GDR: nessun vincitore');

const plays = [
  {gameId:'g1', coop:false, date:'2026-11-01', scoring:'points'},
  {gameId:'g1', coop:false, date:'2026-11-20', scoring:'winloss'},
  {gameId:'g1', coop:true, date:'2026-11-28', scoring:'points'},
  {gameId:'g2', coop:false, date:'2026-11-28', scoring:'winloss'}
];
assert.strictEqual(ctx.lastScoring('g1', plays), 'winloss', 'ricorda l\'ultima partita competitiva del gioco');
assert.strictEqual(ctx.lastScoring('g3', plays), 'points', 'senza storico: default con punteggio');
assert.strictEqual(ctx.lastScoring('g1', plays.filter(x=>x.scoring==='points'||x.coop)), 'points', 'ignora le cooperative');

const app = read('app.js');
assert.ok(/data-sc="winloss"/.test(app) && /Solo vittoria o sconfitta/.test(app), 'scelta in registrazione partita');
assert.ok(/E-PARTITA-V5/.test(app) && /Indica almeno un vincitore/.test(app), 'validazione almeno un vincitore');
assert.ok(/scoring:coop\?'points':scoring/.test(app), 'salva plays.scoring');
assert.ok(/o\.winner=!!s\.winner/.test(app), 'salva i vincitori indicati');
assert.ok(/p\.scoring==='winloss'/.test(app) && /Sconfitta/.test(app), 'profilo: sconfitta senza punteggio');

const sb = read('sb.js');
assert.ok(/scoring:p\.scoring==='winloss'\?'winloss':'points'/.test(sb), 'sb to scoring');
assert.ok(/scoring:r\.scoring==='winloss'\?'winloss':'points'/.test(sb), 'sb from scoring');

const err = read('errori.js');
assert.ok(/function errStaffDettaglio/.test(err), 'dettaglio tecnico staff');
assert.ok(/Dettaglio tecnico \(solo staff\)/.test(err), 'etichetta staff');
assert.ok(/typeof adminMode!=='function'\|\|!adminMode\(\)/.test(err), 'visibile solo allo staff');
assert.ok(/msg\+=errStaffDettaglio\(e\)/.test(err), 'toastErr include il dettaglio');

const part = read('partita.js');
assert.ok(/Giocatori e esito/.test(part), 'titolo passo 2 in modalità senza punteggio');
assert.ok(/#scbox/.test(part), 'scelta esito nel passo 2');
assert.ok(/ptres \[data-w="1"\]\.on/.test(part), 'coppa dalla vittoria indicata');

const mie = read('mie-partite.js');
assert.ok(/p\.scoring==='winloss'\)return T\.sconfitta/.test(mie), 'Le mie partite: etichetta Sconfitta');

console.log('ok v41.22 esito-unit');
