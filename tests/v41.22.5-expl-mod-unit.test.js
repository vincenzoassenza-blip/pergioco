// node tests/v41.22.5-expl-mod-unit.test.js
// v41.22.5: anche i moderatori possono indicare chi ha spiegato il gioco (in registrazione, non in modifica)
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const {APP_VERSION, swCache, hasAsset} = require('./appver');
const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

assert.ok(/^41\.(2[2-9]|[3-9]\d)/.test(APP_VERSION), 'APP_VERSION 41.22.5+');
assert.ok(swCache(), 'cache SW allineata');
['brand.js','app.js','tavoli-tipi.js','dettaglio-partita.js'].forEach(a => {
  assert.ok(hasAsset(a), 'asset in cache: '+a);
  assert.ok(new RegExp(a.replace('.','\\.')+'\\?v=41\\.(22\\.5|2[3-9]|[3-9]\\d)').test(read('index.html')), 'index pin '+a);
});

const app = read('app.js');
assert.ok(/function explainerHTML/.test(app) && /adminMode\(\)/.test(app), 'il campo resta legato ad adminMode (admin e mod in modalità staff)');
assert.ok(/Lo possono indicare gli admin e i moderatori/.test(app), 'testo: admin e moderatori');
assert.ok(!/Solo lo staff può indicarlo o modificarlo/.test(app), 'niente più «solo lo staff» sul campo');
assert.ok(/esc\(m\.id\)/.test(app) && /esc\(memberName\(m\)\)/.test(app), 'XSS: id e nome escaped');
assert.ok(!/club|ludoteca/i.test(app.match(/function explainerHTML[\s\S]{0,800}/)[0]), 'nessun «club» o «ludoteca» nel campo');

const tt = read('tavoli-tipi.js');
assert.ok(/staff=typeof adminMode==='function'&&adminMode\(\)/.test(tt), 'Chiudi e registra dal tavolo usa adminMode (include i mod)');
assert.ok((tt.match(/explainerHTML/g)||[]).length>=2, 'campo presente in GDR e altri tipi dal tavolo');

const pd = read('dettaglio-partita.js');
assert.ok(/adminMode\(\)&&!\(typeof isMod==='function'&&isMod\(\)\)&&p\.id/.test(pd), 'Modifica partita resta solo agli admin, non ai mod');

console.log('ok v41.22.5 expl-mod-unit');
