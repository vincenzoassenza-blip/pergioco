#!/usr/bin/env python3
"""Prepara l'SQL di installazione per UNA associazione (non si collega a nulla, non scrive su nessun database).
Legge supabase/install/schema.sql e seed.sql, mette i parametri in una tabella temporanea _inst con le virgolette protette
(nessun valore finisce dentro il codice SQL), e scrive il risultato. Valida i parametri prima.
Uso: python3 scripts/installa-render.py --ref REF --nome … --admin-email … [opzioni] --out file.sql
     (--solo-config stampa soltanto il blocco per config.js)"""
import argparse, base64, json, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
INST = ROOT / 'supabase' / 'install'
BLOCCATI = {'egmrtcezrjyoynlhknpz': 'produzione di PerGioco', 'oosqsjbtlixufqscdwou': 'test di PerGioco'}
def die(m): sys.exit('ERRORE: ' + m)
def lit(s): return "'" + s.replace('\x00', '').replace("'", "''") + "'"
HEX = re.compile(r'^#[0-9A-Fa-f]{6}$')

def logo_default(nome, c1, c2):
    ini = ''.join(w[0] for w in re.findall(r'[A-Za-zÀ-ÿ0-9]+', nome))[:2].upper() or '?'
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120"><circle cx="60" cy="60" r="56" fill="{c1}"/>'
           f'<circle cx="60" cy="60" r="56" fill="none" stroke="{c2}" stroke-width="4"/>'
           f'<text x="60" y="76" text-anchor="middle" font-family="Arial,Helvetica,sans-serif" font-size="46" font-weight="700" fill="#ffffff">{ini}</text></svg>')
    return 'data:image/svg+xml;base64,' + base64.b64encode(svg.encode()).decode()

def logo_da_file(path):
    p = Path(path)
    if not p.is_file(): die(f'logo non trovato: {path}')
    mime = {'.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp'}.get(p.suffix.lower())
    if not mime: die('il logo deve essere svg, png, jpg o webp')
    raw = p.read_bytes()
    if len(raw) > 100_000: die('il logo pesa più di 100 KB: comprimilo (o usa un SVG)')
    if mime == 'image/svg+xml' and re.search(rb'(<script|javascript:|\son[a-z]+\s*=|<foreignObject)', raw, re.I): die('logo SVG non ammesso (contiene script)')
    return f'data:{mime};base64,' + base64.b64encode(raw).decode()

def main():
    a = argparse.ArgumentParser()
    a.add_argument('--ref', required=True, help='ref del progetto Supabase dell\'associazione (20 caratteri)')
    a.add_argument('--nome', required=True, help='nome breve, mostrato nell\'intestazione (2-40 caratteri)')
    a.add_argument('--nome-completo', default='', help='denominazione completa (es. «Associazione X APS»), per l\'informativa')
    a.add_argument('--citta', default=''); a.add_argument('--motto', default=''); a.add_argument('--instagram', default='')
    a.add_argument('--email', default='', help='email pubblica di contatto dell\'associazione')
    a.add_argument('--admin-email', required=True)
    a.add_argument('--app-url', default='', help='indirizzo https dell\'app')
    a.add_argument('--logo', default='', help='file svg/png/jpg/webp, max 100 KB')
    a.add_argument('--colori', default='#14254a,#2a4785,#f2b134,#f4f6fb', help='primario,secondario,accento,sfondo')
    a.add_argument('--titolare', default='', help='testo del titolare per l\'informativa (denominazione, sede, C.F., rappresentante)')
    a.add_argument('--fornitore-sw', default='', help='chi fornisce il software, per l\'informativa')
    a.add_argument('--hosting-web', default='GitHub Pages')
    a.add_argument('--out'); a.add_argument('--solo-schema', action='store_true')
    a.add_argument('--config-js', help='scrive qui anche il file config.js dell\'app (serve --anon-key)')
    a.add_argument('--anon-key', default='', help='chiave pubblica anon del progetto (Project Settings > API); non è un segreto')
    x = a.parse_args()
    if not re.fullmatch(r'[a-z0-9]{20}', x.ref): die('--ref deve essere di 20 caratteri minuscoli/cifre (lo trovi nell\'indirizzo del progetto Supabase)')
    if x.ref in BLOCCATI: die(f'quel progetto è {BLOCCATI[x.ref]}: questo script non lo tocca mai')
    if not 2 <= len(x.nome.strip()) <= 40: die('--nome deve avere 2-40 caratteri')
    if not re.fullmatch(r'[^@\s<>"]+@[^@\s<>"]+\.[A-Za-z]{2,}', x.admin_email): die('--admin-email non valida')
    if x.email and not re.fullmatch(r'[^@\s<>"]+@[^@\s<>"]+\.[A-Za-z]{2,}', x.email): die('--email non valida')
    if x.app_url and not re.fullmatch(r'https://[^\s"<>]+', x.app_url): die('--app-url deve iniziare con https://')
    if x.instagram and not re.fullmatch(r'[A-Za-z0-9._]{1,30}', x.instagram): die('--instagram: solo il nome utente, senza @')
    col = [c.strip() for c in x.colori.split(',')]
    if len(col) != 4 or not all(HEX.match(c) for c in col): die('--colori: quattro valori #RRGGBB separati da virgola (primario,secondario,accento,sfondo)')
    if len(x.motto) > 80 or len(x.citta) > 40: die('motto max 80 e città max 40 caratteri')
    logo = logo_da_file(x.logo) if x.logo else logo_default(x.nome, col[0], col[1])
    P = {'nome': x.nome.strip(), 'nome_completo': x.nome_completo, 'citta': x.citta, 'motto': x.motto, 'instagram': x.instagram,
         'email': x.email, 'admin_email': x.admin_email.strip(), 'logo': logo, 'titolare': x.titolare or x.nome_completo,
         'fornitore_sw': x.fornitore_sw, 'hosting_web': x.hosting_web,
         'c_primario': col[0], 'c_secondario': col[1], 'c_accento': col[2], 'c_sfondo': col[3],
         'privacy_modello': (INST / 'privacy-modello.txt').read_text()}
    schema = (INST / 'schema.sql').read_text().replace('__PROJECT_REF__', x.ref)
    out = schema
    if not x.solo_schema:
        out += '\n-- ---- parametri e dati iniziali ----\ncreate temp table _inst(k text primary key, v text) on commit preserve rows;\n'
        out += ''.join(f'insert into _inst values ({lit(k)}, {lit(v)});\n' for k, v in P.items())
        out += (INST / 'seed.sql').read_text() + '\ndrop table if exists _inst;\n'
    if x.out: Path(x.out).write_text(out)
    else: sys.stdout.write(out)
    if x.config_js:
        if not x.anon_key: die('--config-js richiede --anon-key')
        Path(x.config_js).write_text(config_js(x, P))
def config_js(x, P):
    return '/* Generato da scripts/installa-render.py — contiene solo valori pubblici (la anon key è pensata per stare nel browser). */\n' + \
      'window.PERGIOCO_CONFIG = ' + json.dumps({'supabaseUrl': f'https://{x.ref}.supabase.co', 'supabaseAnonKey': x.anon_key, 'appUrl': x.app_url, 'nome': P['nome']}, indent=2, ensure_ascii=False) + ';\n'
if __name__ == '__main__': main()
