#!/usr/bin/env python3
"""Lanciatore della suite PerGioco (usato da scripts/test-all.sh).
 • esegue unit e Playwright in parallelo su N «corsie»; ogni corsia ha il proprio server statico e il proprio blocco di porte
   (PGT_BASE=1000*corsia, TEST_PORT=8799+PGT_BASE): i test non si pestano le porte;
 • ogni test ha il suo log (niente log condiviso, niente righe del server mescolate) e un timeout con kill dell'intero gruppo di processi
   (niente Chrome o server rimasti in giro);
 • un test bloccato (rc=124) viene rilanciato UNA volta e segnalato come «riprovato»; un fallimento vero (asserzione, rc=1) non si riprova mai;
 • tempi per test e totale; ordine: prima i più lenti (tempi in scripts/.test-durations.json, aggiornati a ogni giro verde).
Uso: scripts/test-all.sh [-j N] [-t SEC] [filtro ...]        (filtro = parte del nome del file, es. «v41.23»)"""
import json, os, signal, subprocess, sys, threading, time, http.server, socketserver, functools, tempfile, shutil
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TESTS = ROOT / 'tests'
DUR_FILE = ROOT / 'scripts' / '.test-durations.json'
args = sys.argv[1:]
jobs = int(os.environ.get('TEST_JOBS', '6')); tmo = int(os.environ.get('TEST_TIMEOUT', '150')); filt = []
while args:
    a = args.pop(0)
    if a == '-j': jobs = int(args.pop(0))
    elif a == '-t': tmo = int(args.pop(0))
    else: filt.append(a)
base_port = int(os.environ.get('TEST_PORT_BASE', '8799'))
env0 = dict(os.environ)
env0.setdefault('NODE_PATH', '/usr/local/lib/pnpm/5/.pnpm/playwright-core@1.59.1/node_modules')
tmp = Path(tempfile.mkdtemp(prefix='pergioco-tests-'))
logdir = tmp / 'log'; logdir.mkdir()

files = sorted(p.name for p in TESTS.glob('*.test.js'))
if filt: files = [f for f in files if any(x in f for x in filt)]
if not files: sys.exit('nessun test trovato')
def is_pw(name): t = (TESTS / name).read_text(errors='replace'); return 'playwright' in t or 'chromium' in t
try: dur = json.loads(DUR_FILE.read_text())
except Exception: dur = {}
files.sort(key=lambda f: -dur.get(f, 30 if is_pw(f) else 1))

class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, http.server.HTTPServer): daemon_threads = True; allow_reuse_address = True
servers = {}
def server(slot):
    if slot not in servers:
        s = S(('127.0.0.1', base_port + 1000 * slot), functools.partial(Q, directory=str(ROOT)))
        threading.Thread(target=s.serve_forever, daemon=True).start(); servers[slot] = s
    return servers[slot]

slots = list(range(jobs)); slot_lock = threading.Lock()
def take():
    with slot_lock: return slots.pop(0)
def give(s):
    with slot_lock: slots.append(s)

def run(f, slot, timeout):
    env = dict(env0, PGT_BASE=str(1000 * slot), TEST_PORT=str(base_port + 1000 * slot), SHOT_DIR=str(tmp / 'shots'),
               TES_SHOT=str(tmp / 'shots'), NODE_OPTIONS=(env0.get('NODE_OPTIONS', '') + ' --require ' + str(TESTS / '_shim.js')).strip())
    log = logdir / (f + '.log'); t0 = time.time()
    with open(log, 'w') as lf:
        p = subprocess.Popen(['node', str(TESTS / f)], cwd=str(ROOT), env=env, stdout=lf, stderr=subprocess.STDOUT, start_new_session=True)
        try: rc = p.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, signal.SIGKILL); p.wait(); rc = 124
        else:
            try: os.killpg(p.pid, signal.SIGKILL)   # eventuali figli rimasti
            except ProcessLookupError: pass
    return rc, time.time() - t0

results = {}
def job(f):
    slot = take()
    try:
        server(slot); rc, t = run(f, slot, tmo); retried = False
        if rc == 124:
            first = (logdir / (f + '.log')).read_text(errors='replace')[-600:]
            (logdir / (f + '.timeout1.log')).write_text(first)
            rc, t2 = run(f, slot, tmo); t += t2; retried = True
        results[f] = (rc, t, retried)
        print(('PASS' if rc == 0 else 'FAIL'), f'{f} ({t:.0f}s{", riprovato dopo un blocco" if retried else ""})', flush=True)
    finally: give(slot)

T0 = time.time()
print(f'Suite PerGioco — {time.strftime("%F %H:%M %Z")} — {len(files)} test, {jobs} corsie, timeout {tmo}s per test')
with ThreadPoolExecutor(jobs) as ex: list(ex.map(job, files))
tot = time.time() - T0
bad = [f for f, r in results.items() if r[0] != 0]; retried = [f for f, r in results.items() if r[2]]
print(f'\nRisultato: {len(results)-len(bad)} pass, {len(bad)} fail (totale {len(results)}) in {tot:.0f}s')
slow = sorted(results.items(), key=lambda x: -x[1][1])[:5]
print('Più lenti:', ', '.join(f'{f} {r[1]:.0f}s' for f, r in slow))
if retried: print('Riprovati dopo un blocco (rc=124):', ', '.join(retried), f'— log del primo tentativo in {logdir}')
for f in bad:
    print(f'--- {f} (rc={results[f][0]}) ---'); print((logdir / (f + '.log')).read_text(errors='replace')[-1500:])
if not bad and not filt:
    DUR_FILE.write_text(json.dumps({f: round(r[1], 1) for f, r in sorted(results.items())}, indent=0))
if not bad: shutil.rmtree(tmp, ignore_errors=True)
else: print('Log completi in', logdir)
print('Suite verde.' if not bad else 'Suite ROSSA.')
sys.exit(1 if bad else 0)
