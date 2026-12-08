// node tests/v41.22.2-squadre-unit.test.js
// v41.22.2: partite a squadre (punteggio di squadra o solo vittoria/sconfitta)
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const {APP_VERSION, swCache, hasAsset} = require('./appver');
const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

assert.ok(/^41\.(2[2-9]|[3-9]\d)/.test(APP_VERSION), 'APP_VERSION 41.22+');
assert.ok(swCache(), 'cache SW allineata');
['app.js','data.js','partita.js','sb.js','styles.css','brand.js','mie-partite.js','tavoli-tipi.js'].forEach(a => {
  assert.ok(hasAsset(a), 'asset in cache: '+a);
});

const sql = read('supabase/migrate-v41.22.2.sql');
assert.ok(/alter table public\.plays add column if not exists teams jsonb/.test(sql), 'colonna teams');
assert.ok(/create or replace function public\.plays_teams_check\(\)/.test(sql), 'trigger function');
assert.ok(/plays_teams_trg/.test(sql) && /before insert or update on public\.plays/.test(sql), 'trigger su insert/update');
assert.ok(/Servono da 2 a 8 squadre/.test(sql), 'limite 2-8 squadre');
assert.ok(/char_length\(btrim\(t->>'name'\)\) > 30/.test(sql) && /\[<>\]/.test(sql), 'nome max 30 senza < >');
assert.ok(/Ogni squadra deve avere almeno un giocatore/.test(sql), 'ogni squadra ha un giocatore');
assert.ok(/La modalita cooperativa e le sessioni GDR non usano le squadre/.test(sql), 'no squadre in coop/GDR');
assert.ok(!/security definer/i.test(sql), 'niente SECURITY DEFINER nella validazione');
assert.ok(/revoke all on function public\.plays_teams_check\(\) from public, anon/.test(sql), 'revoke funzione ad anon');
assert.ok(/revoke all on table public\.plays from public, anon/.test(sql), 'revoke tabella ad anon');
assert.ok(/grant select \(teams\), insert \(teams\), update \(teams\) on public\.plays to authenticated/.test(sql), 'grant authenticated sulla colonna');
assert.ok(/require_privacy_ok già in vigore|require_privacy_ok gia in vigore/.test(sql), 'nota privacy');

const data = read('data.js');
const start = data.indexOf('function isGdrPlay');
const end = data.indexOf('const uid=');
assert.ok(start >= 0 && end > start, 'funzioni data.js trovate');
const ctx = {};
vm.createContext(ctx);
vm.runInContext(data.slice(start, end), ctx);

assert.ok(ctx.teamNameOk('Squadra A'), 'nome valido');
assert.ok(!ctx.teamNameOk(''), 'nome vuoto rifiutato');
assert.ok(!ctx.teamNameOk('x'.repeat(31)), 'nome troppo lungo rifiutato');
assert.ok(!ctx.teamNameOk('A <B>'), 'nome con < > rifiutato');
assert.strictEqual(ctx.nextTeamId(ctx.defaultTeams()), 'c', 'prossimo id dopo A e B');
assert.ok(/const TEAM_NAME_MAX=30,TEAM_MAX=8/.test(data), 'limiti nome e numero squadre');

let p = {
  coop:false, scoring:'points',
  teams:[{id:'a',name:'Rossi',score:10,winner:false},{id:'b',name:'Blu',score:15,winner:false}],
  players:[{memberId:'m1',teamId:'a',score:99},{memberId:'m2',teamId:'b',score:1},{memberId:'m3',teamId:'a',score:2}]
};
assert.ok(ctx.isTeamPlay(p), 'isTeamPlay: due squadre competitive');
ctx.setWinners(p);
assert.ok(p.teams[1].winner && !p.teams[0].winner, 'punti: vince la squadra con il punteggio più alto');
assert.ok(p.players[1].winner && !p.players[0].winner && !p.players[2].winner, 'i membri ereditano la vittoria');
assert.ok(p.players.every(x=>x.score==null), 'i punteggi restano sulla squadra, non sul giocatore');

p = {
  coop:false, scoring:'winloss',
  teams:[{id:'a',name:'Rossi',score:3,winner:true},{id:'b',name:'Blu',score:'',winner:false}],
  players:[{memberId:'m1',teamId:'a'},{memberId:'m2',teamId:'b'}]
};
ctx.setWinners(p);
assert.ok(p.teams[0].winner && !p.teams[1].winner, 'winloss: tiene la squadra indicata');
assert.strictEqual(p.teams[0].score, null, 'winloss: azzera i punti di squadra');
assert.ok(p.players[0].winner && !p.players[1].winner, 'winloss: i membri ereditano');
assert.ok(p.players.every(x=>x.score==null), 'winloss: punti giocatore vuoti');

assert.ok(!ctx.isTeamPlay({coop:true,teams:[{id:'a'},{id:'b'}]}), 'coop non è a squadre');
assert.ok(!ctx.isTeamPlay({playKind:'gdr',teams:[{id:'a'},{id:'b'}]}), 'GDR non è a squadre');

const plays = [
  {gameId:'g1', coop:false, date:'2026-11-01', teams:null},
  {gameId:'g1', coop:false, date:'2026-11-20', teams:[{id:'a',name:'A'},{id:'b',name:'B'}]},
  {gameId:'g1', coop:true, date:'2026-11-28', teams:[{id:'a',name:'A'},{id:'b',name:'B'}]},
  {gameId:'g2', coop:false, date:'2026-11-28'}
];
assert.ok(ctx.lastTeamPlay('g1', plays), 'ricorda l\'ultima partita a squadre del gioco');
assert.ok(!ctx.lastTeamPlay('g2', plays), 'senza storico: default individuale');
assert.ok(!ctx.lastTeamPlay('g1', plays.filter(x=>x.date!=='2026-11-20')), 'ignora le cooperative');

const rec = ctx.Stats
  ? ctx.Stats.topScores('g1', [{gameId:'g1',coop:false,date:'2026-11-20',teams:p.teams,players:[{memberId:'m1',teamId:'a',score:null,winner:true}]}], 5)
  : [];
// Stats is after uid, not in ctx. Check records skip empty scores from source text.
assert.ok(/x\.score!==''&&x\.score!=null/.test(data), 'i record ignorano i punteggi vuoti (partite a squadre)');

const app = read('app.js');
assert.ok(/function teamBoxHTML/.test(app) && /A squadre/.test(app) && /id="tmmode"/.test(app), 'scelta Individuale / A squadre');
assert.ok(/E-PARTITA-V6/.test(app) && /Assegna ogni giocatore a una squadra/.test(app), 'validazione assegnazione');
assert.ok(/Indica almeno una squadra vincitrice/.test(app), 'validazione almeno una squadra vincitrice');
assert.ok(/function playWinnersHtml/.test(app) && /t\.name/.test(app), 'elenco partite: nome della squadra');
assert.ok(/esc\(t\.name/.test(app), 'XSS: nome squadra escaped');
assert.ok(/p\.teams=teams\.map/.test(app), 'salva plays.teams');
assert.ok(/o\.teamId=s\.teamId/.test(app), 'salva players.teamId');
assert.ok(!/club|ludoteca/i.test(app.slice(app.indexOf('function teamBoxHTML'), app.indexOf('const views='))), 'nessun «club» o «ludoteca» nei testi nuovi');

const sb = read('sb.js');
assert.ok(/Array\.isArray\(p\.teams\)\?\{teams:p\.teams\}/.test(sb), 'sb to teams');
assert.ok(/teams:Array\.isArray\(r\.teams\)\?r\.teams:null/.test(sb), 'sb from teams');

const part = read('partita.js');
assert.ok(/#teambox/.test(part) && /sec\.append\(tbox\)/.test(part), 'in Partita le squadre restano nel passo 2');
assert.ok(/Giocatori e squadre/.test(part), 'titolo: Giocatori e squadre');

const tt = read('tavoli-tipi.js');
assert.ok(/teamBoxHTML|id="tmmode"|id=\\"tmmode\\"/.test(tt) && /setTeamsOn/.test(tt), 'Chiudi e registra (non GDR): stesse squadre');
assert.ok(/p\.teams=teams\.map/.test(tt) && /E-PARTITA-V6/.test(tt), 'salva e valida anche dal tavolo');
assert.ok(!/registraGdr[\s\S]{0,400}teambox/.test(tt) || !/async function registraGdr[\s\S]*setTeamsOn/.test(tt), 'GDR: nessuna scelta a squadre');
// more precise: setTeamsOn only in registraAltro, not after registraGdr
const gdr = tt.slice(tt.indexOf('async function registraGdr'));
assert.ok(!/setTeamsOn|#teambox|#tmmode/.test(gdr), 'GDR: nessuna scelta a squadre');

const css = read('styles.css');
assert.ok(/\.tmrow/.test(css) && /\.tmassign/.test(css) && /#teambox/.test(css), 'stili squadre');

const mp = read('mie-partite.js');
assert.ok(/isTeamPlay/.test(mp), 'Le mie partite mostrano la squadra');

console.log('ok v41.22.2 squadre-unit');
