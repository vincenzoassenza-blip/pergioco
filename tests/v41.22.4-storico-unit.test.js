// node tests/v41.22.4-storico-unit.test.js
// v41.22.4: nel proprio profilo «Tutte le partite» apre #miepartite; niente riga doppione
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const {APP_VERSION, swCache, hasAsset} = require('./appver');
const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

assert.strictEqual(APP_VERSION, '41.22.4', 'APP_VERSION 41.22.4');
assert.ok(swCache(), 'cache SW allineata');
['brand.js','profilo.js','mie-partite.js'].forEach(a => {
  assert.ok(hasAsset(a), 'asset in cache: '+a);
  assert.ok(new RegExp(a.replace('.','\\.')+'\\?v=41\\.22\\.4').test(read('index.html')), 'index pin '+a);
  assert.ok(new RegExp(a.replace('.','\\.')+'\\?v=41\\.22\\.4').test(read('sw.js')), 'sw pin '+a);
});

const pf = read('profilo.js');
assert.ok(/function hist\(V,own\)/.test(pf), 'hist riceve se è il proprio profilo');
assert.ok(/function moreGo\(/.test(pf) && /pfhistall/.test(pf), 'link Tutte le partite dedicato');
assert.ok(/go\('miepartite'\)/.test(pf), 'nel proprio profilo va a #miepartite');
assert.ok(/more\(c,T\.tutteP,n,lst\.slice\(PREP\)\)/.test(pf), 'nel profilo altrui lo storico si espande ancora inline');
assert.ok(/ctx\.own=!!\(me&&m&&me\.id===m\.id\)/.test(pf), 'own confronta il socio loggato con il profilo aperto');
assert.ok(/openPlay/.test(pf) && /dataset\.pid|\?\{pid\}/.test(pf), 'le righe dello storico aprono il dettaglio');
assert.ok(!/club|ludoteca/i.test(pf), 'nessun «club» o «ludoteca»');

const mp = read('mie-partite.js');
assert.ok(/function mineLink\(V\)/.test(mp), 'mineLink resta come pulizia');
assert.ok(/#pfmyp/.test(mp) && /old\.remove\(\)/.test(mp), 'rimuove la riga doppione se presente');
assert.ok(!/pfmypgo/.test(mp), 'non crea più la riga «Le mie partite»');
assert.ok(/views\.miepartite/.test(mp), 'la pagina con i filtri resta');

console.log('ok v41.22.4 storico-unit');
