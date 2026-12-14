#!/usr/bin/env python3
"""Genera supabase/install/schema.sql dallo schema REALE del database di TEST (solo lettura, nessun dato).
Perché: le migrazioni storiche in supabase/ NON rispecchiano più il database vero; l'installazione di una nuova
associazione parte invece da questo file consolidato.
Sicurezza: legge il token solo dal file/ambiente, non lo stampa; interroga SOLO il progetto di test (mai la produzione);
non esegue nessuna scrittura. Non estrae righe di nessuna tabella.
Uso:  python3 scripts/genera-schema-install.py [--da-json file.json] [--salva-json file.json] [--out file.sql]
      python3 scripts/genera-schema-install.py --solo-aggiornamenti   (senza database: riscrive solo i blocchi degli aggiornamenti in fondo a schema.sql)
Gli aggiornamenti numerati (supabase/aggiornamenti) sono riportati in fondo allo schema; le tabelle/funzioni che creano non vengono estratte dal database.
Dopo la rigenerazione rilancia scripts/test-installazione.sh (verifica locale)."""
import hashlib, json, os, re, sys, urllib.request, urllib.error
from pathlib import Path
TEST = 'oosqsjbtlixufqscdwou'; PROD = 'egmrtcezrjyoynlhknpz'
OUT = Path(__file__).resolve().parent.parent / 'supabase' / 'install' / 'schema.sql'
REF_PLACEHOLDER = '__PROJECT_REF__'

def tok():
    t = (os.environ.get('SUPABASE_ACCESS_TOKEN') or '').strip()
    if not t:
        p = Path.home() / '.config/pergioco/supabase-token'
        t = p.read_text().strip() if p.is_file() else ''
    if not t: sys.exit('token mancante')
    return t

def q(sql):
    url = f'https://api.supabase.com/v1/projects/{TEST}/database/query'
    assert PROD not in url
    req = urllib.request.Request(url, data=json.dumps({'query': sql}).encode(), method='POST',
        headers={'Authorization': 'Bearer ' + tok(), 'Content-Type': 'application/json', 'User-Agent': 'pergioco-installer/1'})
    try:
        with urllib.request.urlopen(req, timeout=180) as r: return json.loads(r.read().decode())
    except urllib.error.HTTPError as e: sys.exit('errore HTTP %s' % e.code)


AGG = Path(__file__).resolve().parent.parent / 'supabase' / 'aggiornamenti'
MARKER = re.compile(r'^-- ---- aggiornamento \d{4} ', re.M)
def file_aggiornamenti():
    return sorted(p for p in AGG.glob('[0-9][0-9][0-9][0-9]_*.sql'))
def blocchi_aggiornamenti():
    """Gli aggiornamenti numerati (supabase/aggiornamenti) vengono riportati in fondo allo schema, con lo stesso testo dei file:
    così una nuova installazione parte già aggiornata e la rigenerazione dal database non li perde."""
    o = []
    for p in file_aggiornamenti():
        t = p.read_text().rstrip() + '\n'
        if not p.name.startswith('0001_'):   # 0001 si registra da solo; per gli altri lo fa lo script di aggiornamento, qui lo si scrive nello schema
            t += "insert into public.aggiornamenti_applicati (numero, nome, checksum, applicato_da) values (%d, '%s', '%s', 'installazione') on conflict (numero) do nothing;\n" % (int(p.name[:4]), p.name, hashlib.sha256(p.read_text().encode()).hexdigest())
        o.append(f"\n-- ---- aggiornamento {p.name[:4]} (stesso testo di supabase/aggiornamenti/{p.name}) ----\n" + t)
    return ''.join(o)
def creati_da_aggiornamenti():
    """Tabelle e funzioni create dagli aggiornamenti: la parte generata dal database le salta (le porta il blocco in fondo)."""
    tab, fn = set(), set()
    for p in file_aggiornamenti():
        t = re.sub(r'--[^\n]*', '', p.read_text())
        tab |= set(re.findall(r'create\s+table\s+(?:if\s+not\s+exists\s+)?public\.([a-z0-9_]+)', t, re.I))
        fn |= set(re.findall(r'create\s+(?:or\s+replace\s+)?function\s+public\.([a-z0-9_]+)', t, re.I))
    return tab, fn
def senza_aggiornamenti(D):
    tab, fn = creati_da_aggiornamenti()
    D = dict(D)
    D['tab'] = [x for x in D['tab'] if x['relname'] not in tab]
    D['seq'] = [x for x in D['seq'] if not (x.get('owned') and x['owned'].split('.')[-2].replace('public.', '') in tab)]
    D['col'] = [x for x in D['col'] if x['relname'] not in tab]
    D['con'] = [x for x in D['con'] if x['relname'] not in tab]
    D['idx'] = [x for x in D['idx'] if x['tbl'] not in tab]
    D['trg'] = [x for x in D['trg'] if x['relname'] not in tab]
    D['pol'] = [x for x in D['pol'] if not (x['schemaname'] == 'public' and x['tablename'] in tab)]
    D['tacl'] = [x for x in D['tacl'] if x['relname'] not in tab]
    D['colacl'] = [x for x in D['colacl'] if x['relname'] not in tab]
    D['fn'] = [x for x in D['fn'] if x['proname'] not in fn]
    return D

S = "'public'::regnamespace"
def estrai():
    D = {}
    D['seq'] = q(f"""select c.relname, format_type(s.seqtypid,null) typ, s.seqstart st, s.seqincrement inc, s.seqmin mn, s.seqmax mx, s.seqcache ca, s.seqcycle cy,
      (select d.refobjid::regclass::text||'.'||a.attname from pg_depend d join pg_attribute a on a.attrelid=d.refobjid and a.attnum=d.refobjsubid where d.objid=c.oid and d.deptype='a' and d.classid='pg_class'::regclass limit 1) owned,
      exists(select 1 from pg_depend d where d.objid=c.oid and d.deptype='i' and d.classid='pg_class'::regclass) is_identity
      from pg_class c join pg_sequence s on s.seqrelid=c.oid where c.relnamespace={S} order by 1""")
    D['tab'] = q(f"select c.relname, c.relrowsecurity rls, c.relforcerowsecurity frc, obj_description(c.oid) cm from pg_class c where c.relnamespace={S} and c.relkind='r' order by 1")
    D['col'] = q(f"""select c.relname, a.attname, format_type(a.atttypid,a.atttypmod) typ, a.attnotnull nn, pg_get_expr(d.adbin,d.adrelid) def, a.attidentity ident, a.attgenerated gen
      from pg_attribute a join pg_class c on c.oid=a.attrelid left join pg_attrdef d on d.adrelid=a.attrelid and d.adnum=a.attnum
      where c.relnamespace={S} and c.relkind='r' and a.attnum>0 and not a.attisdropped order by c.relname,a.attnum""")
    D['con'] = q(f"select c.relname, k.conname, k.contype, pg_get_constraintdef(k.oid) def from pg_constraint k join pg_class c on c.oid=k.conrelid where c.relnamespace={S} and k.contype in ('p','u','c','f','x') order by (k.contype='f'), c.relname, k.conname")
    D['idx'] = q(f"select c.relname tbl, i.relname, pg_get_indexdef(i.oid) def from pg_index x join pg_class i on i.oid=x.indexrelid join pg_class c on c.oid=x.indrelid where c.relnamespace={S} and not exists (select 1 from pg_constraint k where k.conindid=i.oid) order by 1,2")
    D['fn'] = q(f"select p.proname, pg_get_function_identity_arguments(p.oid) args, pg_get_functiondef(p.oid) def, coalesce((select jsonb_agg(jsonb_build_object('g',case when a.grantee=0 then 'public' else a.grantee::regrole::text end,'p',a.privilege_type)) from aclexplode(p.proacl) a),'null'::jsonb) acl from pg_proc p where p.pronamespace={S} and p.prokind='f' order by 1,2")
    D['trg'] = q(f"select c.relnamespace::regnamespace::text sch, c.relname, t.tgname, pg_get_triggerdef(t.oid) def, t.tgenabled en from pg_trigger t join pg_class c on c.oid=t.tgrelid where not t.tgisinternal and (c.relnamespace={S} or t.tgrelid='auth.users'::regclass) order by 1,2,3")
    D['pol'] = q("select schemaname, tablename, policyname, permissive, roles::text, cmd, qual, with_check from pg_policies where schemaname='public' or (schemaname='storage' and tablename='objects') order by 1,2,3")
    D['buckets'] = q("select id,name,public,file_size_limit,allowed_mime_types from storage.buckets")
    D['tacl'] = q(f"select c.relname, c.relkind, coalesce((select jsonb_agg(jsonb_build_object('g',case when a.grantee=0 then 'public' else a.grantee::regrole::text end,'p',a.privilege_type)) from aclexplode(c.relacl) a),'[]'::jsonb) acl from pg_class c where c.relnamespace={S} and c.relkind in ('r','S') order by 1")
    D['colacl'] = q(f"select c.relname, a.attname, a.attacl::text attacl from pg_attribute a join pg_class c on c.oid=a.attrelid where c.relnamespace={S} and a.attacl is not null order by 1,2")
    return D

def lit(s): return "'" + s.replace("'", "''") + "'"
def ident(s): return '"' + s.replace('"', '""') + '"' if not re.match(r'^[a-z_][a-z0-9_]*$', s) else s
ROLES = ('anon', 'authenticated', 'service_role')

def genera(D):
    o = []; w = o.append
    w("""-- =====================================================================================
-- PerGioco — schema consolidato per l'installazione di una nuova associazione
-- GENERATO da scripts/genera-schema-install.py dallo schema reale del database di TEST.
-- NON modificare a mano: rigenerare. Contiene solo struttura (nessuna riga, nessun dato personale).
-- Idempotente: si può eseguire più volte sullo stesso progetto senza errori e senza toccare i dati.
-- Il segnaposto __PROJECT_REF__ viene sostituito dallo script di installazione.
-- Applicare con scripts/installa-associazione.sh (che poi esegue anche supabase/install/seed.sql).
-- =====================================================================================
set client_min_messages = warning;
set check_function_bodies = off;
set search_path = public, extensions;

-- ---- estensioni (su Supabase sono già disponibili) ----
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists "uuid-ossp" with schema extensions;
create extension if not exists unaccent with schema extensions;

-- ---- privilegi di default: ai nuovi oggetti del schema public anon non dà nulla ----
alter default privileges in schema public revoke all on tables from anon;
alter default privileges in schema public revoke all on sequences from anon;
alter default privileges in schema public revoke all on functions from anon;
""")
    # tabelle
    cols = {}
    for c in D['col']: cols.setdefault(c['relname'], []).append(c)
    w('\n-- ---- sequenze (colonne serial; quelle identity nascono con la tabella) ----')
    for sq in D['seq']:
        if sq['is_identity']: continue
        w(f"create sequence if not exists public.{ident(sq['relname'])} as {sq['typ']} increment by {sq['inc']} minvalue {sq['mn']} maxvalue {sq['mx']} start with {sq['st']} cache {sq['ca']} {'' if sq['cy'] else 'no '}cycle;")
    w('\n-- ---- tabelle ----')
    for t in D['tab']:
        lines = []
        for c in cols[t['relname']]:
            s = f"  {ident(c['attname'])} {c['typ']}"
            if c['ident'] == 'a': s += ' generated always as identity'
            elif c['ident'] == 'd': s += ' generated by default as identity'
            elif c['gen'] == 's': s += f" generated always as ({c['def']}) stored"
            elif c['def'] is not None: s += f" default {c['def']}"
            if c['nn']: s += ' not null'
            lines.append(s)
        w(f"create table if not exists public.{ident(t['relname'])} (\n" + ',\n'.join(lines) + '\n);')
        if t['cm']: w(f"comment on table public.{ident(t['relname'])} is {lit(t['cm'])};")
    for sq in D['seq']:
        if sq['owned'] and not sq['is_identity']:
            tb, cl = sq['owned'].rsplit('.', 1)
            w(f"alter sequence public.{ident(sq['relname'])} owned by {tb if "." in tb else "public." + ident(tb)}.{ident(cl)};")
    # funzioni
    w('\n-- ---- funzioni (SECURITY DEFINER con search_path fisso dove serve) ----')
    for f in D['fn']:
        w(f['def'].rstrip().rstrip(';') + ';')
    # vincoli
    w('\n-- ---- vincoli (chiavi, unicità, controlli, chiavi esterne) ----')
    for k in D['con']:
        t = f"public.{ident(k['relname'])}"
        w(f"do $i$ begin if not exists (select 1 from pg_constraint where conname={lit(k['conname'])} and conrelid={lit(t)}::regclass) then\n  alter table {t} add constraint {ident(k['conname'])} {k['def']};\nend if; end $i$;")
    w('\n-- ---- indici ----')
    for i in D['idx']:
        d = re.sub(r'^CREATE (UNIQUE )?INDEX ', lambda m: 'create ' + (m.group(1) or '').lower() + 'index if not exists ', i['def'])
        w(d + ';')
    # RLS
    w('\n-- ---- Row Level Security ----')
    for t in D['tab']:
        n = f"public.{ident(t['relname'])}"
        if t['rls']: w(f'alter table {n} enable row level security;')
        if t['frc']: w(f'alter table {n} force row level security;')
    # trigger
    w('\n-- ---- trigger ----')
    for g in D['trg']:
        d = re.sub(r'EXECUTE FUNCTION (?!public\.)([a-z_0-9]+)\(', r'EXECUTE FUNCTION public.\1(', g['def'])
        tbl = f"{g['sch']}.{ident(g['relname'])}"
        w(f"drop trigger if exists {ident(g['tgname'])} on {tbl};\n{d};")
        if g['en'] == 'D': w(f"alter table {tbl} disable trigger {ident(g['tgname'])};")
    # policy
    w('\n-- ---- policy RLS ----')
    for p in D['pol']:
        tbl = f"{p['schemaname']}.{ident(p['tablename'])}"
        roles = ', '.join(r.strip('"') for r in p['roles'].strip('{}').split(','))
        s = f"drop policy if exists {ident(p['policyname'])} on {tbl};\ncreate policy {ident(p['policyname'])} on {tbl} as {p['permissive'].lower()} for {p['cmd'].lower()} to {roles}"
        if p['qual'] is not None: s += f"\n  using ({p['qual']})"
        if p['with_check'] is not None: s += f"\n  with check ({p['with_check']})"
        w(s + ';')
    # grant
    w('\n-- ---- privilegi: solo authenticated (e service_role); anon revocato tranne le funzioni volute prima dell\'accesso ----')
    PRIV = {'SELECT': 'select', 'INSERT': 'insert', 'UPDATE': 'update', 'DELETE': 'delete', 'REFERENCES': 'references', 'TRIGGER': 'trigger', 'TRUNCATE': 'truncate', 'USAGE': 'usage'}
    for t in D['tacl']:
        if t['relkind'] != 'r': continue
        n = f"public.{ident(t['relname'])}"
        w(f'revoke all on table {n} from public, anon, authenticated, service_role;')
        w(f'grant all on table {n} to service_role;')
        ps = sorted({PRIV[a['p']] for a in t['acl'] if a['g'] == 'authenticated' and a['p'] in ('SELECT', 'INSERT', 'UPDATE', 'DELETE')})
        if ps: w(f"grant {', '.join(ps)} on table {n} to authenticated;")
    L = {'r': 'select', 'w': 'update', 'a': 'insert', 'x': 'references'}
    for c in D['colacl']:
        for ent in c['attacl'].strip('{}').split(','):
            m = re.match(r'^"?([a-z_]+)=([rwax]+)/', ent)
            if m and m.group(1) in ('authenticated',):
                for ch in sorted(set(m.group(2))):
                    w(f"grant {L[ch]} ({ident(c['attname'])}) on public.{ident(c['relname'])} to authenticated;")
    # sequenze (solo quelle delle colonne identity: usage a authenticated dove serviva)
    for t in D['tacl']:
        if t['relkind'] != 'S': continue
        n = f"public.{ident(t['relname'])}"
        w(f'revoke all on sequence {n} from public, anon, authenticated, service_role;')
        w(f'grant all on sequence {n} to service_role;')
        if any(a['g'] == 'authenticated' for a in t['acl']): w(f'grant usage, select on sequence {n} to authenticated;')
    for f in D['fn']:
        sig = f"public.{ident(f['proname'])}({f['args']})"
        w(f'revoke all on function {sig} from public, anon, authenticated, service_role;')
        acl = f['acl']
        gs = ['service_role'] if acl in (None, 'null') else sorted({a['g'] for a in acl if a['g'] in ROLES + ('public',)})
        if acl in (None, 'null'): gs = ['public', 'service_role']
        if gs: w(f"grant execute on function {sig} to {', '.join(gs)};")
    # storage
    w('\n-- ---- storage: bucket privati ----')
    for b in D['buckets']:
        mt = '{' + ','.join(b['allowed_mime_types']) + '}' if b['allowed_mime_types'] else None
        w(f"insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ({lit(b['id'])}, {lit(b['name'])}, {str(b['public']).lower()}, {b['file_size_limit'] if b['file_size_limit'] else 'null'}, {lit(mt) + '::text[]' if mt else 'null'})\n  on conflict (id) do update set public = excluded.public, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;")
    w(blocchi_aggiornamenti())
    w('\n-- fine schema\n')
    return '\n'.join(o)

def solo_aggiornamenti():
    t = OUT.read_text(); m = MARKER.search(t); fine = t.rindex('\n-- fine schema')
    base = t[:m.start()].rstrip('\n') + '\n' if m else t[:fine].rstrip('\n') + '\n'
    OUT.write_text(base + blocchi_aggiornamenti() + t[fine:]); print('blocchi degli aggiornamenti riscritti in', OUT)

def main():
    a = sys.argv[1:]
    if '--solo-aggiornamenti' in a: return solo_aggiornamenti()
    if '--da-json' in a: D = json.load(open(a[a.index('--da-json') + 1]))
    else: D = estrai()
    if '--salva-json' in a: json.dump(D, open(a[a.index('--salva-json') + 1], 'w'), ensure_ascii=False)
    sql = genera(senza_aggiornamenti(D))
    # il progetto di test (o di produzione) non deve restare scritto dentro lo schema
    sql = sql.replace(PROD, REF_PLACEHOLDER).replace(TEST, REF_PLACEHOLDER)
    out = Path(a[a.index('--out') + 1]) if '--out' in a else OUT
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(sql)
    print(f'scritto {out} ({len(sql)//1024} KB, {len(D["fn"])} funzioni, {len(D["tab"])} tabelle, {len(D["pol"])} policy)')
if __name__ == '__main__': main()
