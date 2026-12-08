// node tests/v41.22.1-expl-tavolo-unit.test.js
// v41.22.1: campo «chi ha spiegato» anche quando si registra dal tavolo
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const {APP_VERSION, swCache, hasAsset} = require('./appver');
const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

assert.ok(/^41\.(2[2-9]|[3-9]\d)/.test(APP_VERSION), 'APP_VERSION 41.22+');
assert.ok(swCache(), 'cache SW allineata');
['app.js','tavoli-tipi.js','partita.js','styles.css','brand.js'].forEach(a => {
  assert.ok(hasAsset(a), 'asset in cache: '+a);
});

const app = read('app.js');
assert.ok(/function explainerHTML/.test(app) && /function explainerBind/.test(app) && /function explainerRead/.test(app), 'helper condivisi');
assert.ok(/Ha spiegato il gioco <span class="muted sm">\(facoltativo\)<\/span>/.test(app) && /Cerca socio per nome/.test(app) && /Può anche non essere al tavolo/.test(app) && /moderatori/.test(app), 'stessi testi della registrazione, facoltativo tra parentesi, anche per i moderatori');
assert.ok(/typeof adminMode!=='function'\|\|!adminMode\(\)/.test(app) && /explainerHTML/.test(app), 'solo staff');
assert.ok(/esc\(m\.id\)/.test(app) && /esc\(memberName\(m\)\)/.test(app), 'XSS: id e nome escaped');
assert.ok(/explainerHTML\(\)/.test(app) && /explainerBind\(all/.test(app) && /explainerRead\(\)/.test(app), 'registrazione normale riusa i helper');

const tt = read('tavoli-tipi.js');
assert.ok((tt.match(/explainerHTML/g)||[]).length>=2, 'registra dal tavolo: GDR e altri tipi usano lo stesso campo');
assert.ok((tt.match(/explainerBind/g)||[]).length>=2 && (tt.match(/explainerRead/g)||[]).length>=2, 'bind e salvataggio nei due flussi dal tavolo');
assert.ok(/explainedMemberId/.test(tt), 'salva explainedMemberId');
const part = read('partita.js');
assert.ok(/#explbox/.test(part) && /sec\.append\(expl\)/.test(part), 'in Partita il campo resta visibile nel passo 2');

console.log('ok v41.22.1 expl-tavolo-unit');
