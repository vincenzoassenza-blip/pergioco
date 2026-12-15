#!/usr/bin/env python3
"""Crea la cartella del SITO di una associazione (da pubblicare su GitHub Pages / Cloudflare Pages / altro) a partire dal codice dell'app.
Non pubblica nulla e non si collega a nessun servizio. Cosa fa nella cartella di uscita:
  • copia i file dell'app (senza test, script, documenti, migrazioni, CNAME e config.js di PerGioco);
  • scrive config.js (unica configurazione: URL e chiave pubblica Supabase, nome, indirizzo, ente, colori, titolo…);
  • aggiorna la Content-Security-Policy di index.html con il ref Supabase dell'associazione, il <title>, il nome sotto l'icona iOS,
    il colore del tema e il nome nell'intestazione; manifest.json (nome, colori); CNAME (solo con --cname);
  • crea le icone (192, 512, maskable, apple-touch) e il logo della barra dal logo indicato (serve cairosvg/Pillow per l'SVG;
    senza, si può fornire una cartella icone già pronta con --icone).
Controlla alla fine che nei file generati non resti nulla di PerGioco (nome, dominio, ref, codice fiscale).
Uso: python3 scripts/crea-sito-associazione.py --ref REF --anon-key KEY --nome "Dadi Rotanti" --nome-completo "Associazione Dadi Rotanti APS" \\
       --app-url https://app.esempio.it --logo logo.svg --out /percorso/sito [--cname] [altre opzioni, vedi --help]"""
import argparse, base64, io, json, os, re, shutil, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
PG_PROD, PG_TEST = 'egmrtcezrjyoynlhknpz', 'oosqsjbtlixufqscdwou'
SKIP = {'.git', 'CNAME', 'README.md', 'LICENSE', 'node_modules', 'playwright-report', 'test-results', 'config.js', 'graphify-out', 'tests', 'scripts', 'tools', 'docs',
        'screenshots', 'supabase', 'package.json', 'package-lock.json', 'PRESERVE-v41.9.1.txt', 'anteprima', 'design-preview'}
HEX = re.compile(r'^#[0-9A-Fa-f]{6}$')
def die(m): sys.exit('ERRORE: ' + m)
def esc(s): return s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;').replace('"', '&quot;')
def js(s): return json.dumps(s, ensure_ascii=False)

def icone_da_logo(logo, col, out):
    """Crea le icone PNG. logo: file svg/png/jpg o None (sigla colorata)."""
    try:
        from PIL import Image, ImageDraw, ImageFont
    except ImportError:
        print('AVVISO: Pillow non installato, icone non create (pip install pillow cairosvg, oppure --icone CARTELLA)'); return False
    def base(size):
        if logo:
            p = Path(logo)
            if p.suffix.lower() == '.svg':
                try: import cairosvg
                except ImportError: print('AVVISO: cairosvg non installato: icone dal logo SVG non create'); return None
                png = cairosvg.svg2png(url=str(p), output_width=size, output_height=size)
                return Image.open(io.BytesIO(png)).convert('RGBA')
            im = Image.open(p).convert('RGBA'); im.thumbnail((size, size)); return im
        return None
    def disegna(size, pad, maskable):
        bg = col[0]
        img = Image.new('RGBA', (size, size), bg if maskable else (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        if not maskable: d.rounded_rectangle([0, 0, size - 1, size - 1], radius=size // 5, fill=bg)
        inner = int(size * (1 - 2 * pad)); lg = base(inner)
        if lg is not None: img.alpha_composite(lg, ((size - lg.width) // 2, (size - lg.height) // 2))
        else:
            ini = ''.join(w[0] for w in re.findall(r'[A-Za-zÀ-ÿ0-9]+', sys.argv_nome))[:2].upper() or '?'
            try: f = ImageFont.truetype('DejaVuSans-Bold.ttf', int(size * 0.42))
            except OSError: f = ImageFont.load_default()
            d.text((size / 2, size / 2), ini, fill='#ffffff', font=f, anchor='mm')
        return img.convert('RGBA')
    (out / 'icons').mkdir(exist_ok=True)
    disegna(192, .12, False).save(out / 'icons/icon-192.png'); disegna(512, .12, False).save(out / 'icons/icon-512.png')
    disegna(512, .22, True).save(out / 'icons/icon-maskable-512.png'); disegna(180, .1, True).save(out / 'icons/apple-touch-icon.png')
    return True

CONSERVA_FILE = ['config.js', 'CNAME', 'img/logo-barra.svg']
CONSERVA_DIR = ['icons']
def carica_esistente(x):
    """--aggiorna: legge i valori dal config.js già presente nella cartella di uscita (che non viene riscritto)."""
    out = Path(x.out); cf = out / 'config.js'
    if not cf.is_file(): die('--aggiorna: in %s non c\'è config.js (usa la creazione normale)' % out)
    m = re.search(r'PERGIOCO_CONFIG\s*=\s*(\{.*\})\s*;', cf.read_text(), re.S)
    if not m: die('--aggiorna: config.js non nel formato atteso')
    c = json.loads(m.group(1))
    x.ref = re.sub(r'^https://([a-z0-9]{20})\.supabase\.co.*$', r'\1', c['supabaseUrl']); x.anon_key = c['supabaseAnonKey']; x.app_url = c['appUrl']
    x.nome = c['nome']; x.nome_completo = c.get('nomeCompleto', ''); x.motto = c.get('motto', ''); x.citta = c.get('citta', ''); x.instagram = c.get('instagram', '')
    x.email = c.get('email', ''); x.email_privacy = c.get('emailPrivacy', ''); x.ente_cf = c.get('enteCf', ''); x.ente_sede = c.get('enteSede', '')
    x.modulo_coppa = c.get('moduli', {}).get('coppa', 'Coppa'); x.modulo_sfida = c.get('moduli', {}).get('sfida', 'Sfida')
    t = c.get('themeColor', '#14254a'); bg = '#f4f6fb'
    try: bg = json.loads((out / 'manifest.json').read_text()).get('background_color', bg)
    except Exception: pass
    x.colori = ','.join([t, t, t, bg]); x.logo = ''; x.icone = ''; x.cname = False

def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument('--ref'); a.add_argument('--anon-key', help='chiave publishable/anon (pubblica); MAI la secret')
    a.add_argument('--nome'); a.add_argument('--nome-completo', default='')
    a.add_argument('--app-url'); a.add_argument('--out', required=True)
    a.add_argument('--fornitore-sw', default='', help='chi fornisce il software: compare nell\'informativa privacy predefinita («Il software è fornito da …»); se manca, testo neutro. Non cambia un testo già salvato nel database')
    a.add_argument('--aggiorna', action='store_true', help='AGGIORNA un sito già creato in --out con il codice nuovo: config.js, CNAME, icone e logo restano com\'erano; i valori si leggono dal config.js esistente')
    a.add_argument('--motto', default=''); a.add_argument('--citta', default=''); a.add_argument('--instagram', default='')
    a.add_argument('--email', default=''); a.add_argument('--email-privacy', default=''); a.add_argument('--ente-cf', default=''); a.add_argument('--ente-sede', default='')
    a.add_argument('--colori', default='#14254a,#2a4785,#f2b134,#f4f6fb'); a.add_argument('--logo', default='')
    a.add_argument('--modulo-coppa', default='Coppa'); a.add_argument('--modulo-sfida', default='Sfida')
    a.add_argument('--cname', action='store_true', help='scrive il file CNAME con il dominio di --app-url (GitHub Pages)')
    a.add_argument('--icone', default='', help='cartella con icone già pronte (icon-192.png, icon-512.png, icon-maskable-512.png, apple-touch-icon.png, logo-barra.svg)')
    x = a.parse_args()
    if x.aggiorna: carica_esistente(x)
    if x.aggiorna and x.fornitore_sw.strip(): die('--fornitore-sw non si usa con --aggiorna: config.js resta com\'era (modificalo a mano se serve)')
    if len(x.fornitore_sw.strip())>120: die('--fornitore-sw: massimo 120 caratteri')
    elif not (x.ref and x.anon_key and x.nome and x.app_url): die('servono --ref, --anon-key, --nome e --app-url (oppure --aggiorna su un sito già creato)')
    if not re.fullmatch(r'[a-z0-9]{20}', x.ref): die('--ref: 20 caratteri minuscoli/cifre')
    if x.ref in (PG_PROD, PG_TEST): die('quel progetto è di PerGioco')
    if not re.fullmatch(r'https://[^\s"<>/]+(/[^\s"<>]*)?', x.app_url): die('--app-url deve iniziare con https://')
    if x.anon_key.startswith('sb_secret') or 'service_role' in x.anon_key: die('questa sembra una chiave SECRET: nel sito va solo la publishable/anon')
    col = [c.strip() for c in x.colori.split(',')]
    if len(col) != 4 or not all(HEX.match(c) for c in col): die('--colori: primario,secondario,accento,sfondo in #RRGGBB')
    nome = x.nome.strip(); full = x.nome_completo.strip() or nome
    if not 2 <= len(nome) <= 40: die('--nome: 2-40 caratteri')
    sys.argv_nome = nome
    out = Path(x.out)
    if out.exists() and any(out.iterdir()) and not x.aggiorna: die('la cartella di uscita non è vuota: indicane una nuova (oppure --aggiorna per aggiornare un sito già creato)')
    out.mkdir(parents=True, exist_ok=True)
    conservati = {}
    if x.aggiorna:   # file propri dell'associazione: restano com'erano
        for rel in CONSERVA_FILE + [str(q.relative_to(out)) for d in CONSERVA_DIR for q in (out / d).rglob('*') if q.is_file()]:
            if (out / rel).is_file(): conservati[rel] = (out / rel).read_bytes()
    for n in os.listdir(ROOT):
        if n in SKIP or n.startswith('.'): continue
        s = ROOT / n
        shutil.copytree(s, out / n, dirs_exist_ok=True) if s.is_dir() else shutil.copy2(s, out / n)
    # config.js
    cfg = {'supabaseUrl': f'https://{x.ref}.supabase.co', 'supabaseAnonKey': x.anon_key, 'appUrl': x.app_url.rstrip('/'), 'nome': nome, 'nomeCompleto': full,
           'motto': x.motto, 'citta': x.citta, 'instagram': x.instagram, 'email': x.email, 'emailPrivacy': x.email_privacy or x.email, 'enteCf': x.ente_cf, 'enteSede': x.ente_sede,
           'title': nome + (' – ' + x.motto if x.motto else ''), 'themeColor': col[0],
           **({'fornitoreSw': x.fornitore_sw.strip()} if x.fornitore_sw.strip() else {}), 'moduli': {'coppa': x.modulo_coppa, 'sfida': x.modulo_sfida}}
    if not x.aggiorna: (out / 'config.js').write_text('// Generato da scripts/crea-sito-associazione.py — solo valori PUBBLICI (la chiave anon è fatta per stare nel browser).\nwindow.PERGIOCO_CONFIG=' + json.dumps(cfg, indent=1, ensure_ascii=False) + ';\n')
    # index.html
    h = (out / 'index.html').read_text()
    h = h.replace(PG_PROD, x.ref)
    h, n1 = re.subn(r'<title>[^<]*</title>', '<title>' + esc(cfg['title']) + '</title>', h)
    h, n2 = re.subn(r'(<meta name="apple-mobile-web-app-title" content=")[^"]*(")', lambda m: m.group(1) + esc(nome) + m.group(2), h)
    h, n3 = re.subn(r'(<meta name="theme-color" content=")[^"]*(")', lambda m: m.group(1) + col[0] + m.group(2), h)
    h, n4 = re.subn(r'(<div class="brand">)[^<]*(</div><div class="sub">)[^<]*(</div>)', lambda m: m.group(1) + esc(nome) + m.group(2) + esc(x.motto) + m.group(3), h)
    if (n1, n2, n3, n4) != (1, 1, 1, 1): die(f'index.html non nel formato atteso ({n1},{n2},{n3},{n4}): aggiorna il generatore')
    (out / 'index.html').write_text(h)
    # evento.html (v41.27.2, pagina pubblica di un evento): CSP, titolo e anteprima social con i dati dell'associazione
    ev = out / 'evento.html'
    if ev.exists():
        e = ev.read_text().replace(PG_PROD, x.ref).replace('https://app.pergioco.org', x.app_url.rstrip('/'))
        e = re.sub(r'<title>[^<]*</title>', '<title>Evento – ' + esc(nome) + '</title>', e)
        e = re.sub(r'(<meta property="og:site_name" content=")[^"]*(")', lambda m: m.group(1) + esc(nome) + m.group(2), e)
        e = re.sub(r'(<meta property="og:title" content=")[^"]*(")', lambda m: m.group(1) + 'Un evento di ' + esc(nome) + m.group(2), e)
        e = re.sub(r'(<meta property="og:description" content=")[^"]*(")', lambda m: m.group(1) + esc('Eventi dell\'associazione ' + full + ': apri il link per data, luogo e dettagli.') + m.group(2), e)
        e = re.sub(r'(<meta name="description" content=")[^"]*(")', lambda m: m.group(1) + esc('Eventi dell\'associazione ' + nome + ': apri il link per data, luogo e dettagli.') + m.group(2), e)
        e = re.sub(r'(<meta name="theme-color" content=")[^"]*(")', lambda m: m.group(1) + col[0] + m.group(2), e)
        e = re.sub(r'(<span class="epbrand" id="epbrand">)[^<]*(</span>)', lambda m: m.group(1) + esc(nome) + m.group(2), e)
        if re.search(r'pergioco', e, re.I) and 'pergioco' not in (nome + full + x.app_url).lower(): die('evento.html contiene ancora PerGioco: aggiorna il generatore')
        ev.write_text(e)
    # manifest
    m = json.loads((out / 'manifest.json').read_text())
    m.update({'name': cfg['title'], 'short_name': nome[:12], 'theme_color': col[0], 'background_color': col[3]})
    (out / 'manifest.json').write_text(json.dumps(m, ensure_ascii=False) + '\n')
    if x.cname and not x.aggiorna: (out / 'CNAME').write_text(re.sub(r'^https://([^/]+).*$', r'\1', x.app_url) + '\n')
    # icone e logo barra
    if x.aggiorna: pass
    elif x.icone:
        for f in ('icon-192.png', 'icon-512.png', 'icon-maskable-512.png', 'apple-touch-icon.png'):
            if not (Path(x.icone) / f).is_file(): die(f'in --icone manca {f}')
            shutil.copy2(Path(x.icone) / f, out / 'icons' / f)
        if (Path(x.icone) / 'logo-barra.svg').is_file(): shutil.copy2(Path(x.icone) / 'logo-barra.svg', out / 'img/logo-barra.svg')
    else:
        icone_da_logo(x.logo or None, col, out)
    if not x.icone and not x.aggiorna:
        if x.logo and Path(x.logo).suffix.lower() == '.svg': shutil.copy2(x.logo, out / 'img/logo-barra.svg')
        else:
            ini = ''.join(w[0] for w in re.findall(r'[A-Za-zÀ-ÿ0-9]+', nome))[:2].upper() or '?'
            (out / 'img/logo-barra.svg').write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120"><circle cx="60" cy="60" r="56" fill="#ffffff" fill-opacity=".15"/><text x="60" y="78" text-anchor="middle" font-family="Arial,Helvetica,sans-serif" font-size="52" font-weight="700" fill="#ffffff">{esc(ini)}</text></svg>')
    for rel, b in conservati.items(): (out / rel).write_bytes(b)
    # v41.29.4 — i file del logo di PerGioco hanno nomi propri (logo-2027, icon-2027-*, apple-touch-icon-2027) per evitare copie vecchie in cache.
    # Il sito di un'altra associazione continua a usare i nomi standard (icons/icon-192.png, img/logo-barra.svg …), che qui vengono ripristinati nei riferimenti.
    PG_NOMI = {'icons/icon-2027-maskable-512.png': 'icons/icon-maskable-512.png', 'icons/icon-2027-192.png': 'icons/icon-192.png',
               'icons/icon-2027-512.png': 'icons/icon-512.png', 'icons/apple-touch-icon-2027.png': 'icons/apple-touch-icon.png', 'img/logo-2027.svg': 'img/logo-barra.svg'}
    for q in out.rglob('*'):
        if q.is_file() and q.suffix in ('.js', '.html', '.json', '.css') and 'vendor' not in q.parts:
            t = q.read_text(errors='ignore'); t2 = t
            for a_, b_ in PG_NOMI.items(): t2 = t2.replace(a_, b_)
            if t2 != t: q.write_text(t2)
    if (out / 'sw.js').is_file():   # la scritta dell'intestazione è solo di PerGioco: via dalla cache del service worker
        sw_ = out / 'sw.js'; sw_.write_text(sw_.read_text().replace("'./img/scritta-intestazione.svg',", ''))
    for a_ in list(PG_NOMI) + ['img/scritta-intestazione.svg']:
        if (out / a_).is_file(): (out / a_).unlink()
    # controllo finale: niente PerGioco nei file di testo generati (a meno che l'associazione si chiami così)
    cattivi = []
    if 'pergioco' not in (nome + full + x.app_url + x.email).lower():
        pat = re.compile(r'egmrtcezrjyoynlhknpz|oosqsjbtlixufqscdwou|92052290886|app\.pergioco\.org|pergiocoets|@pergioco\.org|Via Alessandro Volta|Ragusa|Sant.Antero|Coppa Antero|Sfida di Antero', re.I)
        for p in out.rglob('*'):
            if p.suffix in ('.js', '.html', '.json', '.css', '.svg', '.txt') and p.is_file() and 'vendor' not in p.parts:
                t = p.read_text(errors='ignore')
                for mm in pat.finditer(t): cattivi.append(f'{p.relative_to(out)}: «{mm.group(0)}»')
    if cattivi:
        # i testi di default del codice (lore Antero) possono comparire solo come sorgente da sostituire a runtime: li elenco, non blocco
        print('NOTA: riferimenti ancora presenti nei sorgenti (testi di Antero sostituiti a runtime, o da rivedere):'); [print('  ', c) for c in sorted(set(cattivi))[:25]]
    print(f'Sito creato in {out}  ({sum(1 for _ in out.rglob("*") if _.is_file())} file). Pubblicalo come sito statico; non è stato pubblicato nulla.')
if __name__ == '__main__': main()
