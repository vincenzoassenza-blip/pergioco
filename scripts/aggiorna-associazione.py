#!/usr/bin/env python3
"""Applica gli aggiornamenti numerati (supabase/aggiornamenti/NNNN_*.sql) mancanti al database di UNA associazione.
Uso (di solito tramite scripts/aggiorna-associazione.sh):
  --db-url postgresql://…   database raggiunto con psql (anche locale)         oppure
  --ref REF                 progetto Supabase raggiunto con l'API di gestione (token in SUPABASE_ACCESS_TOKEN o nel file persistente)
  --backup-dir CARTELLA     dove salvare il backup PRIMA di modificare (obbligatorio se si applica; --senza-backup solo per prove locali)
  --dry-run                 non scrive nulla (nemmeno il backup): mostra cosa verrebbe applicato
  --consenti-produzione     necessario per toccare il progetto di PerGioco in produzione (serve il via esplicito di Vincenzo)
  --cartella DIR            cartella degli aggiornamenti (default supabase/aggiornamenti)
  --applicato-da TESTO      etichetta scritta nel registro (default «script»)
Regole: 1) legge il registro; 2) controlla il checksum dei file già applicati (se uno è cambiato: stop, non applica nulla);
3) applica in ordine i mancanti, ciascuno in UNA transazione insieme alla sua riga del registro (tutto o niente); al primo errore si ferma.
Il token e la password non vengono mai stampati. Codici di uscita: 0 ok, 2 uso/rifiuto, 3 registro incoerente o file cambiato, 4 errore nell'applicare."""
import argparse, gzip, hashlib, json, os, re, subprocess, sys, tempfile, urllib.request, urllib.error
from datetime import datetime
from pathlib import Path
PROD = 'egmrtcezrjyoynlhknpz'
ROOT = Path(__file__).resolve().parent.parent
def die(m, c=2): print('ERRORE: ' + m, file=sys.stderr); sys.exit(c)

def checksum(path):
    s = path.read_text()
    if path.name.startswith('0001_'):   # 0001 contiene il proprio checksum: si calcola con quel valore sostituito da 64 zeri
        s = re.sub(r"'[0-9a-f]{64}'", "'" + '0' * 64 + "'", s, count=1)
    return hashlib.sha256(s.encode()).hexdigest()

def elenco_file(cart):
    files = sorted(p for p in cart.glob('*.sql') if p.is_file())
    for p in files:
        if not re.fullmatch(r'\d{4}_[a-z0-9_]{1,80}\.sql', p.name): die('nome di file non valido: ' + p.name, 3)
    nums = [int(p.name[:4]) for p in files]
    if nums != list(range(1, len(nums) + 1)): die('la numerazione dei file non è continua da 0001: %s' % nums, 3)
    for p in files:
        if re.search(r'^\s*(begin|commit|rollback|start\s+transaction)\s*;', p.read_text(), re.I | re.M):
            die(p.name + ': contiene begin/commit/rollback; la transazione la apre lo script', 3)
    return files

class Db:
    def __init__(s, url, ref):
        s.url, s.ref = url, ref
        if ref:
            t = (os.environ.get('SUPABASE_ACCESS_TOKEN') or '').strip()
            if not t:
                p = Path(os.environ.get('PERGIOCO_SUPABASE_TOKEN_FILE', str(Path.home() / '.config/pergioco/supabase-token')))
                t = p.read_text().strip() if p.is_file() else ''
            if not t: die('manca il token (SUPABASE_ACCESS_TOKEN o file persistente)')
            s.tok = t
    def rows(s, sql):
        """Esegue sql e restituisce una lista di dict."""
        if s.ref:
            return s.api(sql) or []
        r = subprocess.run(['psql', s.url, '-qAt', '-v', 'ON_ERROR_STOP=1', '-c', "select coalesce(jsonb_agg(t),'[]'::jsonb) from (" + sql + ") t"], capture_output=True, text=True)
        if r.returncode: die('psql: ' + r.stderr.strip()[:400], 4)
        return json.loads(r.stdout.strip() or '[]')
    def api(s, sql):
        req = urllib.request.Request(f'https://api.supabase.com/v1/projects/{s.ref}/database/query', data=json.dumps({'query': sql}).encode(), method='POST',
            headers={'Authorization': 'Bearer ' + s.tok, 'Content-Type': 'application/json', 'User-Agent': 'pergioco-aggiorna/1'})
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                raw = r.read().decode(); return json.loads(raw) if raw else []
        except urllib.error.HTTPError as e: die('la API ha risposto %s: %s' % (e.code, e.read().decode(errors='replace')[:400]), 4)
    def transazione(s, sql):
        """Esegue sql (più istruzioni) in UNA transazione: tutto o niente."""
        if s.ref: s.api('begin;\n' + sql + '\ncommit;'); return
        with tempfile.NamedTemporaryFile('w', suffix='.sql', delete=False) as f: f.write(sql); n = f.name
        try:
            r = subprocess.run(['psql', s.url, '-q', '--single-transaction', '-v', 'ON_ERROR_STOP=1', '-f', n], capture_output=True, text=True)
        finally: os.unlink(n)
        if r.returncode: die('psql: ' + r.stderr.strip()[:600], 4)

def backup(db, cart_out):
    out = Path(cart_out); out.mkdir(parents=True, exist_ok=True); os.chmod(out, 0o700)
    tabelle = [r['tablename'] for r in db.rows("select tablename from pg_tables where schemaname='public' order by 1")]
    dati, conta = {}, {}
    for n in tabelle:
        if not re.fullmatch(r'[a-z0-9_]+', n): die('nome di tabella inatteso: ' + n, 4)
        dati[n] = [r['r'] for r in db.rows(f'select to_jsonb(x) as r from public.{n} x')]; conta[n] = len(dati[n])
    try: dati['auth_users'] = db.rows('select id,email,created_at from auth.users')
    except SystemExit: dati['auth_users'] = []
    schema = {'colonne': db.rows("select table_name,column_name,data_type,is_nullable,column_default from information_schema.columns where table_schema='public' order by 1,ordinal_position"),
              'vincoli': db.rows("select conrelid::regclass::text tbl,conname,pg_get_constraintdef(oid) def from pg_constraint where connamespace='public'::regnamespace order by 1,2"),
              'funzioni': db.rows("select p.proname,pg_get_function_identity_arguments(p.oid) args,pg_get_functiondef(p.oid) def,p.proacl::text acl from pg_proc p where p.pronamespace='public'::regnamespace and p.prokind='f' order by 1,2"),
              'policy': db.rows("select schemaname,tablename,policyname,roles::text,cmd,qual,with_check from pg_policies order by 1,2,3")}
    ora = datetime.now().astimezone()
    payload = {'preso_il': ora.isoformat(), 'tabelle': dati, 'conteggi': conta, 'schema': schema}
    f = out / ('backup-' + ora.strftime('%Y-%m-%d-%H%M%S') + '.json.gz')
    with gzip.open(f, 'wt') as g: json.dump(payload, g, ensure_ascii=False, default=str)
    os.chmod(f, 0o600)
    print('backup: %s (%d tabelle, %d KB)' % (f, len(tabelle), f.stat().st_size // 1024))

def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument('--db-url'); a.add_argument('--ref'); a.add_argument('--backup-dir'); a.add_argument('--senza-backup', action='store_true')
    a.add_argument('--dry-run', action='store_true'); a.add_argument('--consenti-produzione', action='store_true')
    a.add_argument('--cartella', default=str(ROOT / 'supabase' / 'aggiornamenti')); a.add_argument('--applicato-da', default='script')
    x = a.parse_args()
    if bool(x.db_url) == bool(x.ref): die('indica UNO tra --db-url e --ref')
    if x.ref and not re.fullmatch(r'[a-z0-9]{20}', x.ref): die('--ref: 20 caratteri minuscoli/cifre')
    if PROD in ((x.db_url or '') + (x.ref or '')) and not x.consenti_produzione:
        die('quello è il progetto di PRODUZIONE di PerGioco: serve --consenti-produzione (solo con il via esplicito di Vincenzo)')
    if not re.fullmatch(r'[A-Za-z0-9 _.@-]{1,80}', x.applicato_da): die('--applicato-da: 1-80 caratteri semplici')
    if x.db_url and not x.dry_run: pass
    files = elenco_file(Path(x.cartella))
    db = Db(x.db_url, x.ref)
    esiste = db.rows("select to_regclass('public.aggiornamenti_applicati') is not null e")[0]['e']
    reg = db.rows('select numero,nome,checksum from public.aggiornamenti_applicati order by numero') if esiste else []
    by = {p.name[:4]: p for p in files}
    # 1) coerenza del registro con i file
    for i, r in enumerate(reg, 1):
        if r['numero'] != i: die('il registro ha un buco o un numero doppio (atteso %d, trovato %d)' % (i, r['numero']), 3)
        p = by.get('%04d' % r['numero'])
        if p is None: die('il registro contiene %s ma il file non esiste: questa copia del codice è più vecchia del database' % r['nome'], 3)
        if p.name != r['nome']: die('il registro dice «%s» ma il file è «%s»' % (r['nome'], p.name), 3)
        if checksum(p) != r['checksum']: die('il file %s è cambiato dopo l\'applicazione (checksum diverso): NON si applica nulla' % p.name, 3)
    applicati = len(reg)
    mancanti = files[applicati:]
    print('registro: %s; applicati: %d; file disponibili: %d; da applicare: %d' % ('presente' if esiste else 'ASSENTE (installazione precedente al registro)', applicati, len(files), len(mancanti)))
    for p in mancanti: print('  da applicare:', p.name)
    if not mancanti: print('Database già aggiornato.'); return
    if x.dry_run: print('Prova a vuoto: non è stato scritto nulla.'); return
    if not x.backup_dir and not x.senza_backup: die('manca --backup-dir (il backup si fa prima di ogni modifica)')
    if x.backup_dir: backup(db, x.backup_dir)
    # 2) applica in ordine, una transazione per file
    for p in mancanti:
        n = int(p.name[:4]); ck = checksum(p)
        sql = p.read_text().rstrip() + '\n;\ninsert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (%d, \'%s\', \'%s\', \'%s\') on conflict (numero) do nothing;\n' % (n, p.name, ck, x.applicato_da)
        db.transazione(sql)
        print('applicato:', p.name)
        v = db.rows('select checksum from public.aggiornamenti_applicati where numero=%d' % n)
        if not v or v[0]['checksum'] != ck: die('dopo %s il registro non è coerente' % p.name, 4)
    print('Fatto: %d aggiornamenti applicati.' % len(mancanti))
if __name__ == '__main__': main()
