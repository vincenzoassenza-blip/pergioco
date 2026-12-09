#!/usr/bin/env python3
"""v41.27.3 — prova del bucket «copertine» (Storage) sul database di TEST (mai produzione).
Crea due utenti di prova (uno staff, uno socio) con password casuale, entra con la chiave pubblica (anon) e prova DAVVERO le chiamate Storage:
bucket esistente e pubblico, anon non carica, socio non carica, staff carica, tipo/peso/percorso rifiutati, lettura pubblica, sostituzione e cancellazione,
vincolo sul link eventi.immagine. Alla fine toglie file, eventi, utenti e righe di prova (anche se un controllo fallisce).
Non stampa token, chiavi né password. Uso: python3 scripts/db-test-v41.27.3.py"""
import json, os, secrets, sys, urllib.request, urllib.error, uuid
from pathlib import Path
TEST='oosqsjbtlixufqscdwou'; PROD='egmrtcezrjyoynlhknpz'
BASE=f'https://{TEST}.supabase.co'
assert PROD not in BASE
def tok():
    t=(os.environ.get('SUPABASE_ACCESS_TOKEN') or '').strip()
    if not t:
        p=Path.home()/'.config/pergioco/supabase-token'; t=p.read_text().strip() if p.is_file() else ''
    if not t: sys.exit('token mancante')
    return t
def mgmt(path,body=None):
    url=f'https://api.supabase.com/v1/projects/{TEST}/{path}'; assert PROD not in url
    req=urllib.request.Request(url,data=None if body is None else json.dumps(body).encode(),method='GET' if body is None else 'POST',
        headers={'Authorization':'Bearer '+tok(),'Content-Type':'application/json','User-Agent':'pergioco-test/1'})
    try:
        with urllib.request.urlopen(req,timeout=120) as r: return json.loads(r.read().decode())
    except urllib.error.HTTPError as e: sys.exit('errore HTTP %s su %s'%(e.code,path.split('?')[0]))
def sql(s): return mgmt('database/query',{'query':s})
def http(method,url,headers=None,data=None):
    req=urllib.request.Request(url,data=data,method=method,headers=headers or {})
    try:
        with urllib.request.urlopen(req,timeout=60) as r: return r.status,r.read()
    except urllib.error.HTTPError as e: return e.code,e.read()
ANON=next((k['api_key'] for k in mgmt('api-keys') if k.get('name')=='anon'),None)
if not ANON: sys.exit('chiave anon non trovata')
n_ok=0; n_ko=0
def chk(c,m):
    global n_ok,n_ko
    if c: n_ok+=1; print('ok  ',m)
    else: n_ko+=1; print('FAIL',m)
# immagini di prova
PNG=bytes.fromhex('89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4890000000d49444154789c6360f8cfc00000030101001818dd8d0000000049454e44ae426082')
WEBP=bytes.fromhex('524946461a000000574542505650384c0d0000002f0000001000071089888108fe0103')  # contenuto minimo: il controllo di Storage è sul tipo dichiarato
BIG=b'\0'*(614400+1024)
pw=secrets.token_urlsafe(18)
uS=str(uuid.uuid4()); uM=str(uuid.uuid4()); ev=str(uuid.uuid4()); ev2=str(uuid.uuid4())
eS=f'zz-cop-staff-{uS[:8]}@example.invalid'; eM=f'zz-cop-socio-{uM[:8]}@example.invalid'; mid='zz-cop-'+uM[:8]
cod=lambda: secrets.token_hex(5)
def path(e): return f'eventi/{e}/{cod()}.webp'
def url(p): return f'{BASE}/storage/v1/object/public/copertine/{p}'
def up(jwt,p,body,ct,upsert=False):
    h={'apikey':ANON,'Authorization':'Bearer '+(jwt or ANON),'Content-Type':ct}
    if upsert: h['x-upsert']='true'
    return http('POST',f'{BASE}/storage/v1/object/copertine/{p}',h,body)
def rm(jwt,p): return http('DELETE',f'{BASE}/storage/v1/object/copertine/{p}',{'apikey':ANON,'Authorization':'Bearer '+jwt})
def login(email):
    s,b=http('POST',f'{BASE}/auth/v1/token?grant_type=password',{'apikey':ANON,'Content-Type':'application/json'},json.dumps({'email':email,'password':pw}).encode())
    return json.loads(b).get('access_token') if s==200 else None
made=[]  # (jwt, path) da togliere
try:
    sql(f"""
    set local session_replication_role = replica;
    insert into auth.users(id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at,confirmation_token,recovery_token,email_change,email_change_token_new)
      values ('{uS}','00000000-0000-0000-0000-000000000000','authenticated','authenticated','{eS}',crypt('{pw}',gen_salt('bf')),now(),'{{"provider":"email","providers":["email"]}}','{{}}',now(),now(),'','','',''),
             ('{uM}','00000000-0000-0000-0000-000000000000','authenticated','authenticated','{eM}',crypt('{pw}',gen_salt('bf')),now(),'{{"provider":"email","providers":["email"]}}','{{}}',now(),now(),'','','','');
    insert into auth.identities(id,user_id,provider_id,provider,identity_data,created_at,updated_at,last_sign_in_at)
      values (gen_random_uuid(),'{uS}','{uS}','email',jsonb_build_object('sub','{uS}','email','{eS}'),now(),now(),now()),
             (gen_random_uuid(),'{uM}','{uM}','email',jsonb_build_object('sub','{uM}','email','{eM}'),now(),now(),now());
    insert into public.privacy_consents(user_id,version) select u,public.privacy_current_version() from unnest(array['{uS}','{uM}']::uuid[]) u where public.privacy_current_version() is not null;
    insert into public.members(id,nome,cognome,active,user_id) values ('{mid}','Zeta','Copertina',true,'{uM}');
    insert into public.admins(email,user_id,super) values ('{eS}','{uS}',false);
    insert into public.eventi(id,titolo,inizio,chiusura,posti) values ('{ev}','ZZ copertina',now()+interval '3 days',now()+interval '2 days',10);
    """)
    jS=login(eS); jM=login(eM)
    chk(bool(jS) and bool(jM),'accesso degli utenti di prova (staff e socio)')
    if not (jS and jM): raise SystemExit(1)
    b=sql("select public,file_size_limit,allowed_mime_types from storage.buckets where id='copertine'")
    chk(len(b)==1 and b[0]['public'] is True,'il bucket «copertine» esiste ed è pubblico')
    chk(len(b)==1 and 500000<=b[0]['file_size_limit']<=614400,'limite di peso del bucket ≈ 600 KB ('+str(b[0]['file_size_limit'] if b else None)+')')
    chk(len(b)==1 and sorted(b[0]['allowed_mime_types'] or [])==['image/jpeg','image/png','image/webp'],'tipi ammessi: solo webp, jpeg, png')
    pol={r['policyname']:r for r in sql("select policyname,cmd,roles::text roles,qual,with_check from pg_policies where schemaname='storage' and tablename='objects' and policyname like 'copertine_%'")}
    chk(sorted(pol)==['copertine_delete','copertine_insert','copertine_select','copertine_update'],'4 policy copertine_*')
    chk(all('{authenticated}'==r['roles'] and 'is_staff()' in ((r['qual'] or '')+(r['with_check'] or '')) for r in pol.values()),'tutte le policy: solo authenticated e is_staff()')
    chk(all('privacy_is_ok()' in ((r['qual'] or '')+(r['with_check'] or '')) for r in pol.values()),'tutte le policy richiedono la privacy accettata')
    # anon
    p=path(ev); s,_=up(None,p,WEBP,'image/webp'); chk(s in (400,401,403),f'anon non può caricare (HTTP {s})')
    # socio
    p=path(ev); s,_=up(jM,p,WEBP,'image/webp'); chk(s in (400,401,403),f'un socio non staff non può caricare (HTTP {s})')
    # staff: ok
    p1=path(ev); s,_=up(jS,p1,WEBP,'image/webp'); chk(s==200,f'lo staff può caricare un WebP (HTTP {s})')
    if s==200: made.append((jS,p1))
    p1b=f'eventi/{ev}/{cod()}.png'; s,_=up(jS,p1b,PNG,'image/png'); chk(s==200,f'lo staff può caricare un PNG (HTTP {s})')
    if s==200: made.append((jS,p1b))
    # limiti
    s,_=up(jS,path(ev),BIG,'image/webp'); chk(s in (400,413),f'file oltre 600 KB rifiutato (HTTP {s})')
    s,_=up(jS,path(ev),b'GIF89a','image/gif'); chk(s in (400,415),f'tipo image/gif rifiutato (HTTP {s})')
    s,_=up(jS,path(ev),b'<svg xmlns="http://www.w3.org/2000/svg"/>','image/svg+xml'); chk(s in (400,415),f'tipo image/svg+xml rifiutato (HTTP {s})')
    s,_=up(jS,path(ev),b'<html>','text/html'); chk(s in (400,415),f'tipo text/html rifiutato (HTTP {s})')
    # percorsi fuori convenzione (anche per lo staff)
    for pp,nome in [(f'altro/{cod()}.webp','cartella diversa da eventi/'),(f'eventi/non-un-uuid/{cod()}.webp','id non UUID'),(f'eventi/{ev}/../x{cod()}.webp','percorso con ..'),(f'eventi/{ev}/{cod()}.html','estensione .html'),(f'eventi/{ev}/A{cod()}.webp','nome con maiuscole')]:
        s,_=up(jS,pp,WEBP,'image/webp')
        if s==200: made.append((jS,pp))
        chk(s in (400,403),f'percorso rifiutato anche allo staff: {nome} (HTTP {s})')
    # lettura pubblica
    s,b2=http('GET',url(p1)); chk(s==200 and b2==WEBP,f'lettura pubblica senza accesso (HTTP {s})')
    # elenco non pubblico: anon e socio non vedono i file
    for chi,j in [('anon',ANON),('socio',jM)]:
        s,b2=http('POST',f'{BASE}/storage/v1/object/list/copertine',{'apikey':ANON,'Authorization':'Bearer '+j,'Content-Type':'application/json'},json.dumps({'prefix':f'eventi/{ev}','limit':100}).encode())
        try: lst=json.loads(b2)
        except Exception: lst=[]
        chk(s!=200 or lst==[],f'{chi} non può elencare i file (HTTP {s}, {len(lst) if isinstance(lst,list) else 0} file)')
    # socio/anon non cancellano né sostituiscono
    for chi,j in [('anon',ANON),('socio',jM)]:
        s,_=rm(j,p1); s2,_=http('GET',url(p1)); chk(s2==200,f'{chi} non può cancellare (HTTP {s}, il file c\'è ancora)')
        s,_=up(j,p1,PNG,'image/png',True); s2,b2=http('GET',url(p1)); chk(b2==WEBP,f'{chi} non può sostituire (HTTP {s}, il file è invariato)')
    # vincolo sul link dell'evento
    ok_url=url(p1)
    def setimg(e,val):
        try: sql(f"update public.eventi set immagine={'null' if val is None else repr(val)} where id='{e}'"); return True
        except SystemExit: return False
    # (sql() esce in caso di errore HTTP: uso una funzione tollerante)
    def tenta(e,val):
        u=f'https://api.supabase.com/v1/projects/{TEST}/database/query'
        req=urllib.request.Request(u,data=json.dumps({'query':f"update public.eventi set immagine={'null' if val is None else chr(39)+val+chr(39)} where id='{e}'"}).encode(),method='POST',headers={'Authorization':'Bearer '+tok(),'Content-Type':'application/json','User-Agent':'pergioco-test/1'})
        try:
            with urllib.request.urlopen(req,timeout=60) as r: r.read(); return True
            
        except urllib.error.HTTPError: return False
    chk(tenta(ev,ok_url),'link della copertina di questo evento accettato')
    chk(not tenta(ev,url(p1).replace(ev,ev2)),'link di una copertina di un ALTRO evento rifiutato')
    chk(not tenta(ev,f'{BASE}/storage/v1/object/public/profile-photos/{uS}/avatar.webp'),'link a un altro bucket dello stesso Storage rifiutato')
    chk(not tenta(ev,f'{BASE}/storage/v1/object/public/copertine/eventi/{ev}/../x.webp'),'link con .. rifiutato')
    chk(tenta(ev,'https://example.com/locandina.png'),'link https esterno ancora accettato (resta il campo link)')
    chk(not tenta(ev,'http://example.com/locandina.png'),'link http (non https) rifiutato')
    chk(tenta(ev,None),'copertina tolta (campo vuoto) accettato')
    # registro: il cambio di una copertina caricata viene tracciato
    cnt=lambda: int(sql(f"select count(*) c from public.evento_audit where evento_id='{ev}' and azione='copertina_cambiata'")[0]['c'])
    n0=cnt(); tenta(ev,ok_url); tenta(ev,'https://example.com/x.png'); tenta(ev,None); n1=cnt()
    chk(n1-n0==2,f'registro eventi: {n1-n0}/2 cambi tracciati (copertina caricata messa e poi sostituita da un link; il link esterno tolto non conta)')
    # staff: sostituisce e cancella
    # (l'URL pubblico può restare in cache della rete per un'ora: per verificare uso la lettura autenticata e il database)
    aut=lambda pp: http('GET',f'{BASE}/storage/v1/object/authenticated/copertine/{pp}',{'apikey':ANON,'Authorization':'Bearer '+jS})
    s,_=up(jS,p1,PNG,'image/png',True); s2,b2=aut(p1); chk(s==200 and s2==200 and b2==PNG,f'lo staff può sostituire (upsert) (HTTP {s})')
    s,_=rm(jS,p1); s2,_=aut(p1); chk(s==200 and s2 in (400,404),f'lo staff può cancellare (HTTP {s}, lettura dopo: {s2})')
    if s==200: made.remove((jS,p1))
finally:
    for j,pp in made:
        try: rm(j,pp)
        except Exception: pass
    try:
        sql(f"""set local session_replication_role = replica;
        delete from public.evento_audit where evento_id in ('{ev}','{ev2}');
        delete from public.eventi where id in ('{ev}','{ev2}');
        delete from public.admins where email='{eS}';
        delete from public.members where id='{mid}';
        delete from public.privacy_consents where user_id in ('{uS}','{uM}');
        delete from auth.identities where user_id in ('{uS}','{uM}');
        delete from auth.users where id in ('{uS}','{uM}');
        delete from storage.objects where bucket_id='copertine' and name like 'eventi/{ev}/%';""")
        r=sql(f"select (select count(*) from auth.users where id in ('{uS}','{uM}')) u,(select count(*) from storage.objects where bucket_id='copertine' and name like 'eventi/{ev}/%') o,(select count(*) from public.eventi where id='{ev}') e")[0]
        chk(r['u']==0 and r['o']==0 and r['e']==0,'pulizia: nessun utente, file o evento di prova rimasto')
    except SystemExit: print('FAIL pulizia non riuscita: controllare utenti/eventi zz-cop-*'); n_ko+=1
print(f'db-test v41.27.3: {n_ok} ok, {n_ko} falliti'); sys.exit(1 if n_ko else 0)
