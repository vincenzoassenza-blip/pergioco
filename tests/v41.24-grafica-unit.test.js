// node tests/v41.24-grafica-unit.test.js — versione B grafica: «Nome C.», scheda tavolo, token
const fs=require('fs');const R=f=>fs.readFileSync(__dirname+'/../'+f,'utf8');
const data=R('data.js'),app=R('app.js'),css=R('styles.css'),st=R('stasera.js');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const lines=data.split('\n');const i=lines.findIndex(l=>l.startsWith('const memberName='));const j=lines.findIndex(l=>l.startsWith('const nomeVis='));
eval(lines.slice(i,j+1).filter(l=>!l.startsWith('//')).join('\n')+';global.nomeC=nomeC;global.nomeVis=nomeVis;global.memberName=memberName');
const L=[{id:1,nome:'Giuseppe',cognome:'Russo'},{id:2,nome:'Giuseppe',cognome:'Rizzo'},{id:3,nome:'Edoardo',cognome:'Drago'},{id:4,nome:'Ugo',cognome:''},{id:5,nome:'Anna',cognome:'Ri'},{id:6,nome:'Anna',cognome:'Rizzo'},{id:7,nome:'giuseppe',cognome:'Rossi'}];
chk(nomeC(L[2],L)==='Edoardo D.','Nome C. semplice');
chk(nomeC(L[0],L)==='Giuseppe Ru.'&&nomeC(L[1],L)==='Giuseppe Ri.','omonimi: due lettere');
chk(nomeC(L[6],L)==='giuseppe Ro.','omonimi senza distinzione maiuscole');
chk(nomeC(L[3],L)==='Ugo','senza cognome');
chk(nomeC(L[4],L)==='Anna Ri','cognome corto: intero quando serve a distinguere');
chk(nomeVis(L[0],L,true)==='Giuseppe Russo'&&nomeVis(L[0],L,false)==='Giuseppe Ru.','staff vede il cognome intero');
chk(nomeC(null,L)==='?','socio mancante');
chk(/nomeVis\(m,all,staff\)/.test(app),'Agenda usa nomeVis con staff=adminMode()');
chk(/nomeVis\(m,all,typeof adminMode==='function'&&adminMode\(\)\)/.test(st),'«Ci sono» usa nomeVis');
chk(/class="agit"><span class="agi">🏠<\/span> \$\{mLink\(t\.hostId,esc\(mn\(t\.hostId\)\)\)\}/.test(app),'nome di chi ospita con esc()');
chk(/\.agact \.agbtn\{order:0;flex:1 0 100%/.test(css),'«Siediti» a tutta larghezza');
chk(/\.agl2\{flex-wrap:wrap;white-space:normal;overflow:visible/.test(css),'riga info va a capo, non tagliata');
chk(/\.agtit a\.gl\{display:block;padding:12px 0;margin:-12px 0\}/.test(css)&&/\.agl2 a\.pv\{display:inline-block;padding:12px 2px;margin:-12px -2px/.test(css),'titolo e nome ≥44 px');
chk(/:root\{--ok:#1e7a43;[^}]*--r-m:12px/.test(css),'token di design');
const gio=R('giochi.js'),gdr=R('gdr-rec.js');
chk(/#view:empty::before\{/.test(css)&&/prefers-reduced-motion:reduce\)\{#view:empty::before\{animation:none\}/.test(css),'scheletro di caricamento solo CSS, fermo con reduced-motion');
chk(/data-gclr2>Azzera i filtri<\/button>/.test(gio),'Giochi: stato vuoto con azione');
chk(/const k0=window\._rtk;[\s\S]*if\(window\._rtk!==k0\)return;go\(v\)/.test(st),'Stasera non scavalca la scheda scelta nel frattempo');
chk(/if\(window\._rtk!==tk\)return r;GDRB\.mount/.test(gdr),'Record GDR non finisce su un\'altra scheda');
chk(/\.lvh \.lvx\{flex-basis:100%/.test(css),'Profilo: carta livello su due righe');
console.log(`v41.24-grafica: ${ok}/${n} ok`);process.exit(ok===n?0:1)
