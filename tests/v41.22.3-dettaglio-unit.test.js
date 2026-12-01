// node tests/v41.22.3-dettaglio-unit.test.js
// v41.22.3: dettaglio partita visibile ai soci
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const {APP_VERSION, swCache, hasAsset} = require('./appver');
const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

assert.ok(/^41\.(2[2-9]|[3-9]\d)/.test(APP_VERSION), 'APP_VERSION 41.22+');
assert.ok(swCache(), 'cache SW allineata');
['app.js','profilo.js','mie-partite.js','dettaglio-partita.js','styles.css','brand.js','errori.js'].forEach(a => {
  assert.ok(hasAsset(a), 'asset in cache: '+a);
});

const app = read('app.js');
assert.ok(/function playModeLabel/.test(app), 'playModeLabel');
assert.ok(/function playTeamsHtml/.test(app) && /function playWinnersHtml/.test(app), 'playTeamsHtml e playWinnersHtml');
assert.ok(/function openPlay/.test(app) && /go\('partita'\)/.test(app), 'openPlay va a views.partita');
assert.ok(/v==='partita'&&window\._pid/.test(app), 'routeKey #partita/id');
assert.ok(/window\._pid=r\.v==='partita'\?r\.id:null/.test(app), 'applyRoute legge l\'id');
assert.ok(/data-pid/.test(app) && /openPlay\(pl\.dataset\.pid\)/.test(app), 'righe playRow cliccabili');
assert.ok(/esc\(t\.name/.test(app), 'XSS: nome squadra escaped in playTeamsHtml');

const pd = read('dettaglio-partita.js');
assert.ok(/views\.partita/.test(pd) && /function renderPlayDetail/.test(pd), 'vista e renderer condivisi');
assert.ok(/Ha spiegato il gioco/.test(pd) && /Modalità/.test(pd), 'campi richiesti');
assert.ok(/playWinnersHtml/.test(pd) && /playTeamsHtml/.test(pd), 'riusa gli helper delle squadre');
assert.ok(!/\.(email|telefono|phone|cellulare|codice_fiscale|indirizzo)\b/.test(pd), 'nessun accesso a dati anagrafici oltre al nome');
assert.ok(/nessuna email/.test(pd), 'nota privacy nel modulo');

assert.ok(/textContent/.test(pd), 'testi da dati via textContent');
assert.ok(/errStaffDettaglio|toastErr/.test(pd), 'errori con dettaglio staff');
assert.ok(!/club|ludoteca/i.test(pd), 'nessun «club» o «ludoteca»');

const pf = read('profilo.js');
assert.ok(/dataset\.pid/.test(pf) && /openPlay/.test(pf), 'Storico partite apre il dettaglio');

const mp = read('mie-partite.js');
assert.ok(/openPlay/.test(mp) && /dataset\.pid/.test(mp), 'Le mie partite apre il dettaglio');

const css = read('styles.css');
assert.ok(/\.pdd/.test(css) && /\.pclick/.test(css), 'stili dettaglio e righe cliccabili');

console.log('ok v41.22.3 dettaglio-unit');
