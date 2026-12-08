#!/usr/bin/env bash
# Pubblica la VERSIONE B (grafica) dell'app nella sottocartella /grafica/ dell'ambiente di TEST:
#   https://vincenzoassenza-blip.github.io/pergioco-test/grafica/
# La versione A (radice di pergioco-test) NON viene toccata: si scrive solo in grafica/.
# Stesso database di TEST (oosqsjbtlixufqscdwou). Non tocca produzione.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST_REPO="${PERGIOCO_TEST_DIR:-/workspace/pergioco-test}"
SUB="$DEST_REPO/grafica"
[ -d "$DEST_REPO/.git" ] || { echo "Manca il checkout di pergioco-test in $DEST_REPO"; exit 1; }
case "$(git -C "$DEST_REPO" remote get-url origin)" in *"/pergioco-test.git") ;; *) echo "Il remoto non è pergioco-test: mi fermo"; exit 1;; esac
[ -f "$DEST_REPO/config.js" ] && grep -q "oosqsjbtlixufqscdwou" "$DEST_REPO/config.js" && ! grep -q "egmrtcezrjyoynlhknpz" "$DEST_REPO/config.js" || { echo "config.js di test mancante o sbagliato: mi fermo"; exit 1; }

if [ "${SKIP_TESTS:-0}" != "1" ]; then (cd "$ROOT" && bash scripts/test-all.sh); fi

git -C "$DEST_REPO" fetch -q origin
git -C "$DEST_REPO" checkout -q main
git -C "$DEST_REPO" pull -q --ff-only origin main

# copia pulita dell'app nella sottocartella (solo grafica/)
rm -rf "$SUB"; mkdir -p "$SUB"
python3 - "$ROOT" "$SUB" <<'PYC'
import os, shutil, sys
src, dst = sys.argv[1], sys.argv[2]
skip = {'.git','CNAME','README.md','node_modules','playwright-report','test-results','config.js','graphify-out','tests','scripts','tools','docs','screenshots','supabase','package.json','PRESERVE-v41.9.1.txt'}
for name in os.listdir(src):
    if name in skip or name.startswith('.'): continue
    s=os.path.join(src,name); d=os.path.join(dst,name)
    shutil.copytree(s,d) if os.path.isdir(s) else shutil.copy2(s,d)
PYC
python3 "$ROOT/scripts/config-ambiente-test.py" "$DEST_REPO/config.js" "$ROOT/config.js" "$SUB/config.js"   # configurazione di TEST (identità dal repo + URL/chiave di test)

python3 - "$SUB" <<'PY'
import json, re, sys
from pathlib import Path
d=Path(sys.argv[1])
html=(d/'index.html').read_text()
html=html.replace('egmrtcezrjyoynlhknpz.supabase.co','oosqsjbtlixufqscdwou.supabase.co')
if 'egmrtcezrjyoynlhknpz' in html: sys.exit("index.html contiene l'host di produzione: mi fermo")
if 'oosqsjbtlixufqscdwou.supabase.co' not in html: sys.exit("CSP senza progetto di test: mi fermo")
html=html.replace('<title>PerGioco – Gioca, prenota, condividi</title>','<title>PerGioco TEST B – grafica</title>')
html=html.replace('content="PerGioco">','content="PerGioco TEST B">')
html=html.replace('<div class="brand">PerGioco</div>','<div class="brand">PerGioco TEST</div>')
if 'pg-test-banner' not in html:
    html=html.replace('<body>',"<body>\n<div id=\"pg-test-banner\" role=\"status\">AMBIENTE DI TEST <span id=\"pg-b-marker\">Versione B grafica</span></div>\n",1)
(d/'index.html').write_text(html)
m=json.loads((d/'manifest.json').read_text()); m['name']='PerGioco TEST B'; m['short_name']='PerGioco B'
(d/'manifest.json').write_text(json.dumps(m,ensure_ascii=False,indent=2)+'\n')
sw=(d/'sw.js').read_text()
sw=re.sub(r"const C='pergioco-v([^']+)'",r"const C='pergioco-test-b-v\1'",sw)
# la pulizia delle cache cancella SOLO quelle della versione B (mai quelle della A)
old="k.filter(x=>x!==C)"
if old not in sw: sys.exit("sw.js: pulizia cache non riconosciuta, mi fermo")
sw=sw.replace(old,"k.filter(x=>x.startsWith('pergioco-test-b-')&&x!==C)")
(d/'sw.js').write_text(sw)
css=(d/'styles.css').read_text()
css+=("\n/* Banner dell'ambiente di test + marcatore versione B */\n"
"#pg-test-banner{position:sticky;top:0;z-index:30;background:#b45309;color:#fff;text-align:center;font-weight:800;font-size:13px;letter-spacing:.04em;padding:8px 12px;padding-top:calc(8px + env(safe-area-inset-top));box-shadow:0 1px 0 rgba(0,0,0,.15)}\n"
"#pg-b-marker{display:inline-block;margin-left:8px;padding:1px 8px;border-radius:999px;background:#fff;color:#14254a;font-size:12px;letter-spacing:0;white-space:nowrap}\n")
(d/'styles.css').write_text(css)
cfg=(d/'config.js').read_text()
if 'egmrtcezrjyoynlhknpz' in cfg or 'oosqsjbtlixufqscdwou' not in cfg: sys.exit("config.js non di test: mi fermo")
print('overlay B ok')
PY

git -C "$DEST_REPO" add -A grafica
if git -C "$DEST_REPO" diff --cached --quiet; then echo "Nessuna modifica da pubblicare."; exit 0; fi
# controllo: si è toccato SOLO grafica/
if git -C "$DEST_REPO" diff --cached --name-only | grep -v '^grafica/' | grep -q .; then echo "Modifiche fuori da grafica/: mi fermo"; git -C "$DEST_REPO" reset -q; exit 1; fi
git -C "$DEST_REPO" -c user.name='PerGioco' -c user.email='vincenzo.assenza@pergioco.org' commit -q -m "${1:-Versione B grafica}"
git -C "$DEST_REPO" push origin HEAD:main
echo "Pubblicato su https://vincenzoassenza-blip.github.io/pergioco-test/grafica/"
