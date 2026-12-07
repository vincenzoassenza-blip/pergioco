// node tests/v41.23-unit.test.js — v41.23: BP-13 foto private, BP-14 benvenuto e tessera, BP-16 barra a 5 schede e «Stasera»
const assert=require('assert');
const {read,APP_VERSION,swCache,hasAsset}=require('./appver');
assert.ok(/^41\.(2[3-9]|[3-9]\d)/.test(APP_VERSION),'APP_VERSION ≥ 41.23');
assert.ok(swCache(),'cache SW allineata');
['stasera.js','benvenuto.js','sicurezza.js','sb.js','header.js','app.js'].forEach(a=>assert.ok(hasAsset(a),'asset in cache: '+a));
const idx=read('index.html');
// BP-16: 5 schede, Partita al centro, niente Profilo/Altro in basso
const nav=idx.slice(idx.indexOf('<nav id="tabs">'),idx.indexOf('</nav>'));
const vs=[...nav.matchAll(/data-v="([a-z]+)"/g)].map(m=>m[1]);
assert.deepStrictEqual(vs,['ludoteca','serata','nuova','record','giocatori'],'barra: Giochi, Agenda, Partita, Record, Community');
assert.ok(/data-v="nuova" class="navc"/.test(nav),'Partita al centro evidenziata');
assert.ok(!/navaltro|data-v="profilo"|data-v="altro"/.test(nav),'Profilo e Altro non sono più nella barra');
const css=read('styles.css');
assert.ok(/\/\* v41\.23[\s\S]*nav button span,nav button\.navc span\{font-size:12px\}/.test(css),'etichette 12px');
assert.ok(/#avbtn\{width:44px;height:44px;min-width:44px;min-height:44px/.test(css),'avatar ≥ 44px');
const hd=read('header.js');
assert.ok(/k:'tessera'/.test(hd)&&/k:'altro'/.test(hd)&&/gestione:'Gestione'/.test(hd),'menu avatar: tessera e Gestione');
const app=read('app.js');
assert.ok(/function goSer\(\)/.test(app)&&(app.match(/goSer\(\)/g)||[]).length>=9,'azioni Agenda restano su Stasera');
assert.ok(/\(!r\.v\|\|r\.v==='ludoteca'\)&&typeof STASERA!=='undefined'\)STASERA\.start\(\)/.test(app),'avvio/refresh su hash vuoto o Giochi: decide Stasera');
assert.ok(/v==='stasera'\)\?'serata'/.test(app),'Stasera evidenzia Agenda');
// BP-14: pg-welcome letto
const bw=read('benvenuto.js');
assert.ok(/sessionStorage\.getItem\('pg-welcome'\)/.test(bw)&&/sessionStorage\.removeItem\('pg-welcome'\)/.test(bw),'pg-welcome finalmente letto e consumato');
assert.ok(/HINT_VER='41\.23'/.test(bw)&&/hintKey=u=>'pg-hint-nav:'\+HINT_VER\+':'\+u/.test(bw),'avviso profilo: chiave per utente e versione');
assert.ok(!/ls\.set\('pg-hint-avatar'/.test(bw),'niente più chiave globale per l\'avviso');

assert.ok((bw.match(/tit:'/g)||[]).length===3,'benvenuto in 3 passi');
assert.ok(/\.pgwel \.pgwbt\{[^}]*align-items:stretch/.test(css)&&/\.pgwel \.pgwbt button\{[^}]*margin:0/.test(css)&&/\.pgwel \.pgwbt button\{[^}]*min-height:44px/.test(css),'benvenuto: tasti affiancati stessa altezza ≥44px');
assert.ok(/Ha spiegato il gioco <span class="muted sm">\(facoltativo\)<\/span>/.test(app),'spiegatore: facoltativo tra parentesi, stesso stile');
assert.ok(/rpc\('my_tessera'\)/.test(bw)&&!/innerHTML/.test(bw),'tessera via RPC, niente innerHTML');
assert.ok(!/scadenz|scade/i.test(bw),'tessera senza scadenza');
assert.ok(/\{ente\}, titolare del trattamento/.test(bw)&&/libro soci di \{ente\}/.test(bw),'benvenuto e tessera: titolare = ente della configurazione (v41.25: segnaposto {ente}, per PerGioco «PerGioco APS»)');
const priv=read('privacy.js');
assert.ok(/non è titolare del trattamento dei dati/.test(priv)&&/appartengono a \{\{ENTE\}\}/.test(priv)&&!/92052290886/.test(priv)&&/enteCf:"92052290886"/.test(read('config.js')),'informativa di default: titolare l\'associazione, non Vincenzo');
assert.ok(/Titolare del trattamento:/.test(priv)&&/TXT\.v\.ente_nome/.test(priv)&&/CFG\.nomeCompleto/.test(priv),'avviso privacy: indica l\'ente della configurazione (PerGioco APS) come titolare');
assert.ok(/BOZZA — in attesa/.test(priv)&&/16 anni/.test(priv)&&/foto del profilo/.test(priv)&&/Ci sono/.test(priv)&&/\{\{ENTE_SEDE\}\}/.test(priv)&&/\{\{EMAIL_PRIVACY\}\}/.test(priv)&&/Via Alessandro Volta 26, 97100 Ragusa/.test(read('config.js'))&&/privacy@pergioco.org/.test(read('config.js'))&&!/\[SEDE LEGALE DA COMPLETARE\]/.test(priv)&&!/\[EMAIL PRIVACY DA COMPLETARE\]/.test(priv),'bozza informativa: età 16, foto, Ci sono, sede e email associativa');
assert.ok(/id="priv-bozza"/.test(app)&&/Carica la bozza nell.editor/.test(app)&&/bozza\.onclick/.test(priv)&&!/admin_privacy_set/.test(priv.split('bozza.onclick')[1].slice(0,400)),'bozza caricabile in Configurazione, senza pubblicazione automatica');

const st=read('stasera.js');
assert.ok(!/innerHTML/.test(st),'Stasera: niente innerHTML');
assert.ok(/ciNum:'Ci sono'/.test(st)&&/stcin/.test(st)&&/max=5/.test(st)&&/' \+'/.test(st)&&/\(ns\.length-max\)/.test(st),'«Ci sono»: numero visibile e nomi compatti con +N');
assert.ok(/views\.serata\(\)/.test(st),'Stasera riusa l\'Agenda');
const g8=read('giochi-oggi.js');
assert.ok(/t\('zero'\)/.test(g8)&&/go\('stasera'\)/.test(g8)&&!/o\.n&&typeof views/.test(g8),'striscia Oggi apre Stasera anche senza tavoli');
assert.ok(/\.pgtes \.tescard\{[^}]*background:#f7f4ec/.test(css)&&/\.pgtes \.tescard h2,[^{]*\{[^}]*color:#14254a/.test(css),'tessera: carta chiara, titolo navy');
assert.ok(/\.pgtes \.tesband\{[^}]*background:#14254a;color:#fff/.test(css),'tessera: fascia PerGioco APS bianca su navy');
assert.ok(/\.pgtes \.tesst\.no\{background:#8f1d16;color:#fff/.test(css)&&/\.tesst\.ok\{background:#0f6b38;color:#fff/.test(css),'stato con contrasto forte');

[bw,st,hd].forEach(s=>{const txt=(s.match(/'[^'\n]{3,}'/g)||[]).filter(x=>/ /.test(x)).join(' ');assert.ok(!/\bclub\b|ludoteca/i.test(txt),'niente «club»/«ludoteca» nei testi')});
// BP-13: foto private
const sic=read('sicurezza.js');
assert.ok(/function photoPath/.test(sic)&&/function signedOk/.test(sic)&&/FOTO_TTL=3600/.test(sic),'percorso + URL firmati (1 ora)');
assert.ok(/imageOrientation:'from-image'/.test(sic)&&/c\.toBlob/.test(sic),'EXIF tolti: ricodifica su canvas');
const sb=read('sb.js');
assert.ok(/createSignedUrls/.test(sb)&&!/getPublicUrl/.test(sb),'niente URL pubblici');
assert.ok(/upsert:false/.test(sb)&&/avatar-'\+rnd/.test(sb),'nome nuovo a ogni foto, niente sovrascritture');
assert.ok(/admin_photo_orphans/.test(sb),'pulizia foto orfane');
// migrazione
const m=read('supabase/migrate-v41.23.sql');
assert.ok(/update storage\.buckets set public = false/.test(m),'bucket privato');
assert.ok(/create policy profile_photos_select[\s\S]{0,200}privacy_is_ok\(\)/.test(m),'lettura solo con privacy ok');
assert.ok(/create policy profile_photos_insert[\s\S]{0,300}auth\.uid\(\)::text \|\| '\/avatar-/.test(m),'scrittura solo nel proprio percorso');
assert.ok(!/profile_photos_update on storage\.objects for/.test(m),'niente policy di sovrascrittura');
['my_tessera','serata_ci_sono','serata_ci_sono_lista','admin_photo_orphans','update_my_profile'].forEach(f=>{
  const b=m.slice(m.indexOf('function public.'+f+'('));assert.ok(/require_privacy_ok\(\)/.test(b.slice(0,b.indexOf('$$;'))),'require_privacy_ok in '+f);
  assert.ok(new RegExp('revoke all on function public\\.'+f+'\\([^)]*\\) from public, anon').test(m),'anon revocato: '+f);
  assert.ok(new RegExp('grant execute on function public\\.'+f+'\\([^)]*\\) to authenticated').test(m),'grant authenticated: '+f)});
assert.ok(/enable row level security/.test(m)&&/revoke all on public\.serata_presenze from public, anon, authenticated/.test(m),'serata_presenze: RLS e solo RPC');
assert.ok(/serata_presenze_giorno_chk/.test(m)&&/primary key \(giorno, member_id\)/.test(m),'vincoli su serata_presenze');
assert.ok(/members_photo_path_chk/.test(m)&&/drop constraint if exists members_photo_url_chk/.test(m),'vincolo sul percorso foto');
console.log('ok v41.23 unit');
