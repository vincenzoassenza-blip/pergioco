// node tests/fab-giochi.test.js — v41.24 (B): niente «+» flottante nei Giochi; «Aggiungi un gioco» è la scheda in cima alla lista, solo staff
const fs=require('fs');const src=fs.readFileSync(__dirname+'/../giochi.js','utf8'),css=fs.readFileSync(__dirname+'/../styles.css','utf8'),app=fs.readFileSync(__dirname+'/../app.js','utf8');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
chk(!/function gFab\(/.test(src)&&!/id="gfab"/.test(src)&&!/gFabGo/.test(src),'nessun pulsante flottante nei Giochi');
chk(/\$\{adminMode\(\)\?gAdminForm\(\):''\}<div id="gl"><\/div>/.test(src),'scheda «Aggiungi un gioco» prima della lista e solo con adminMode()');
chk(/<details class="card" id="gadd"><summary><b>Aggiungi un gioco<\/b>/.test(src),'la scheda ha il titolo «Aggiungi un gioco»');
chk(!/\$\{tFab\(can\)\}`;\n/.test(app)&&/class="hrow agh"><h2>\$\{typeof PGICO!=='undefined'\?PGICO\.html\('i-agenda','ico-agenda'\):''\} Agenda<\/h2>\$\{tFab\(can\)\}/.test(app),'Agenda: «Apri un tavolo» in testa, non in fondo come flottante');
chk(/\.agdays \.chip,\.agtf \.chip,\.agtf-dd \.chip\{min-height:44px\}/.test(css)&&/#agcal\{min-width:44px;min-height:44px\}/.test(css),'chip e calendario Agenda ≥44 px');
chk(/button,input,select,textarea\{font-family:inherit\}/.test(css),'pulsanti e campi con lo stesso carattere del testo');
chk(!/\.gfab\{[^}]*position:fixed/.test(css)||!/class="gfab"/.test(src+app),'nessun elemento usa più .gfab');
console.log(`${ok}/${n} ok`);process.exit(ok===n?0:1)
