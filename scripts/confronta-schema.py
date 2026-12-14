#!/usr/bin/env python3
"""Confronta lo schema di DUE database (solo lettura, via psql): tabelle (RLS), colonne, vincoli, indici, funzioni (corpo, SECURITY DEFINER, search_path, privilegi),
policy, trigger, privilegi su tabelle e colonne, sequenze, bucket e policy dello storage. L'ordine delle colonne e i nomi dei database non contano.
Uso: python3 scripts/confronta-schema.py URL_A URL_B        (esce 0 se uguali, 1 se diversi, e mostra le differenze)
Solo per database LOCALI/di prova: rifiuta gli indirizzi dei progetti PerGioco di test e produzione."""
import hashlib, json, subprocess, sys
PROIBITI = ('egmrtcezrjyoynlhknpz', 'oosqsjbtlixufqscdwou')
S = "'public'::regnamespace"
Q = {
 'tabella': f"select c.relname||' rls='||c.relrowsecurity||' force='||c.relforcerowsecurity x from pg_class c where c.relnamespace={S} and c.relkind='r'",
 'colonna': f"select c.relname||'.'||a.attname||' '||format_type(a.atttypid,a.atttypmod)||' nn='||a.attnotnull||' def='||coalesce(pg_get_expr(d.adbin,d.adrelid),'')||' id='||a.attidentity::text||' gen='||a.attgenerated::text x from pg_attribute a join pg_class c on c.oid=a.attrelid left join pg_attrdef d on d.adrelid=a.attrelid and d.adnum=a.attnum where c.relnamespace={S} and c.relkind='r' and a.attnum>0 and not a.attisdropped",
 'vincolo': f"select c.relname||' '||k.conname||' '||pg_get_constraintdef(k.oid) x from pg_constraint k join pg_class c on c.oid=k.conrelid where c.relnamespace={S}",
 'indice': "select schemaname||'.'||tablename||' '||indexname||' '||indexdef x from pg_indexes where schemaname='public'",
 'funzione': f"select p.proname||'('||pg_get_function_identity_arguments(p.oid)||') secdef='||p.prosecdef||' cfg='||coalesce(p.proconfig::text,'')||' md5='||md5(pg_get_functiondef(p.oid))||' acl='||coalesce((select string_agg(z.g||':'||z.p,',' order by z.g,z.p) from (select case when a.grantee=0 then 'public' else a.grantee::regrole::text end g, a.privilege_type p from aclexplode(p.proacl) a) z),'(default)') x from pg_proc p where p.pronamespace={S} and p.prokind='f'",
 'policy': "select schemaname||'.'||tablename||' '||policyname||' '||permissive||' '||roles::text||' '||cmd||' q='||coalesce(qual,'')||' wc='||coalesce(with_check,'') x from pg_policies where schemaname='public' or (schemaname='storage' and tablename='objects')",
 'trigger': f"select c.relnamespace::regnamespace::text||'.'||c.relname||' '||t.tgname||' '||pg_get_triggerdef(t.oid)||' en='||t.tgenabled::text x from pg_trigger t join pg_class c on c.oid=t.tgrelid where not t.tgisinternal and (c.relnamespace={S} or t.tgrelid='auth.users'::regclass)",
 'privilegi': f"select c.relname||' '||c.relkind::text||' '||coalesce((select string_agg(z.g||':'||z.p,',' order by z.g,z.p) from (select case when a.grantee=0 then 'public' else a.grantee::regrole::text end g, a.privilege_type p from aclexplode(c.relacl) a) z),'(default)') x from pg_class c where c.relnamespace={S} and c.relkind in ('r','S')",
 'privilegi colonna': f"select c.relname||'.'||a.attname||' '||a.attacl::text x from pg_attribute a join pg_class c on c.oid=a.attrelid where c.relnamespace={S} and a.attacl is not null",
 'sequenza': f"select c.relname||' '||format_type(s.seqtypid,null)||' '||s.seqstart||' '||s.seqincrement||' '||s.seqmax||' '||s.seqcycle x from pg_class c join pg_sequence s on s.seqrelid=c.oid where c.relnamespace={S}",
 'bucket': "select id||' public='||public||' limit='||coalesce(file_size_limit::text,'')||' mime='||coalesce(allowed_mime_types::text,'') x from storage.buckets",
}
def dump(url):
    for p in PROIBITI:
        if p in url: sys.exit('rifiuto: questo confronto è solo per database locali/di prova')
    out = set()
    for k, q in Q.items():
        r = subprocess.run(['psql', url, '-qAt', '-v', 'ON_ERROR_STOP=1', '-c', "select coalesce(jsonb_agg(x),'[]'::jsonb) from (" + q + ") t"], capture_output=True, text=True)
        if r.returncode: sys.exit('errore psql (%s): %s' % (k, r.stderr.strip()[:300]))
        for x in json.loads(r.stdout.strip() or '[]'): out.add(k + ': ' + x)
    return out
a, b = dump(sys.argv[1]), dump(sys.argv[2])
solo_a, solo_b = sorted(a - b), sorted(b - a)
print('elementi confrontati: %d / %d' % (len(a), len(b)))
for x in solo_a[:40]: print('solo in A:', x[:300])
for x in solo_b[:40]: print('solo in B:', x[:300])
if solo_a or solo_b: print('DIVERSI: %d differenze' % (len(solo_a) + len(solo_b))); sys.exit(1)
print('schemi uguali')
