#!/usr/bin/env python3
"""Costruisce il config.js dell'ambiente di TEST (v41.25): identità dell'associazione dal config.js del repository (così il test mostra PerGioco
come la produzione) + URL e chiave del progetto di TEST + flag PERGIOCO_TEST. Non contiene mai il ref di produzione.
Uso: python3 scripts/config-ambiente-test.py CONFIG_TEST_ESISTENTE CONFIG_REPO USCITA"""
import re, sys
from pathlib import Path
test, repo, out = (Path(a) for a in sys.argv[1:4])
t = test.read_text(); r = repo.read_text()
url = re.search(r"supabaseUrl:\s*['\"]([^'\"]+)['\"]", t); key = re.search(r"supabaseAnonKey:\s*['\"]([^'\"]+)['\"]", t)
if not url or not key or 'oosqsjbtlixufqscdwou' not in url.group(1) or 'egmrtcezrjyoynlhknpz' in t: sys.exit('config di test non valido: mi fermo')
r = re.sub(r"supabaseUrl:\s*['\"][^'\"]+['\"]", 'supabaseUrl:"%s"' % url.group(1), r, count=1)
r = re.sub(r"supabaseAnonKey:\s*['\"][^'\"]+['\"]", 'supabaseAnonKey:"%s"' % key.group(1), r, count=1)
if 'egmrtcezrjyoynlhknpz' in r: sys.exit('il config risultante contiene ancora il progetto di produzione: mi fermo')
out.write_text('// Ambiente di TEST (generato da scripts/config-ambiente-test.py): non usare questi valori per l\'app ufficiale.\nwindow.PERGIOCO_TEST=true;\n' + r)
