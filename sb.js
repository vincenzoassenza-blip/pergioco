// SupabaseAdapter: stessa interfaccia di LocalAdapter (getAll/replaceAll).
// Lavora su una copia locale (cache) e invia le differenze a Supabase; se offline
// le mette in coda e le sincronizza al ritorno della connessione.
const MAP={
 games:{t:'games',to:g=>({id:g.id,added_at:g.addedAt||null,name:g.name,min_players:g.min,max_players:g.max,min_time:g.minT,max_time:g.maxT,age:g.age,coop:!!g.coop,bgg_id:g.bggId??null,thumb:g.thumb??null,play_time:g.playTime??null,year:g.year??null,best_players:g.best??null,rec_players:g.rec??null,categories:g.categories??null,mechanics:g.mechanics??null,is_expansion:!!g.isExp,kind:g.kind==='gdr'?'gdr':'gdt',rpg_system:g.kind==='gdr'?(g.rpgSystem||[]):[],rpg_genre:g.kind==='gdr'?(g.rpgGenre||[]):[],rpg_publisher:g.kind==='gdr'?(g.rpgPublisher||[]):[],rpg_lang:g.kind==='gdr'?(g.rpgLang||[]):[],hidden:!!g.hidden}),
  from:r=>({id:r.id,addedAt:r.added_at,name:r.name,min:r.min_players,max:r.max_players,minT:r.min_time,maxT:r.max_time,age:r.age,coop:r.coop,bggId:r.bgg_id,thumb:r.thumb,playTime:r.play_time??null,year:r.year??null,best:r.best_players||[],rec:r.rec_players||[],categories:r.categories||[],mechanics:r.mechanics||[],isExp:!!r.is_expansion,kind:r.kind==='gdr'?'gdr':'gdt',rpgSystem:r.rpg_system||[],rpgGenre:r.rpg_genre||[],rpgPublisher:r.rpg_publisher||[],rpgLang:r.rpg_lang||[],hidden:!!r.hidden})},
 members:{t:'members',cols:'id,nome,cognome,soprannome,active,sospeso,created_at,user_id,avatar,color,fav_game_id,stats_pubbliche,photo_url',
  // tessera e user_id si inviano solo se noti (la tessera non e' leggibile dai non admin)
  to:m=>{const r={id:m.id,nome:m.nome,cognome:m.cognome||null,soprannome:m.soprannome||null,active:m.active!==false};if(m.tessera!==undefined)r.tessera=m.tessera||null;if(m.userId!==undefined)r.user_id=m.userId||null;if(m.avatar!==undefined)r.avatar=m.avatar||null;if(m.color!==undefined)r.color=m.color||null;if(m.favGameId!==undefined)r.fav_game_id=m.favGameId||null;return r},
  from:r=>({id:r.id,nome:r.nome,cognome:r.cognome||'',soprannome:r.soprannome||'',tessera:r.tessera===undefined?undefined:(r.tessera||''),active:r.active,sospeso:!!r.sospeso,userId:r.user_id===undefined?undefined:r.user_id,avatar:r.avatar||'',color:r.color||'',favGameId:r.fav_game_id||'',statsPub:r.stats_pubbliche===true,createdAt:r.created_at||undefined,photoUrl:r.photo_url||''})},
 tables:{t:'tables',to:t=>({id:t.id,date:t.date,evening:t.evening,game_id:t.gameId||null,host_id:t.hostId,seats:t.seats,start_time:t.time||null,note:t.note||null,players:t.players||[],status:t.status||'open',play_id:t.playId||null,created_at:t.createdAt||new Date().toISOString(),type_id:t.typeId||'board',master_member_id:t.masterMemberId||null,master_name:t.masterName||null,game_name:t.gameName||null,bgg_rpg_id:t.bggRpgId||null,versione:t.versione||null}),
  from:r=>({id:r.id,date:r.date,evening:r.evening,gameId:r.game_id,hostId:r.host_id,seats:r.seats,time:r.start_time||'',note:r.note||'',players:r.players||[],status:r.status,playId:r.play_id,createdAt:r.created_at,typeId:r.type_id||'board',masterMemberId:r.master_member_id||null,masterName:r.master_name||'',gameName:r.game_name||'',bggRpgId:r.bgg_rpg_id||null,versione:r.versione||''})},
 plays:{t:'plays',to:p=>({id:p.id,game_id:p.gameId||null,date:p.date,evening:p.evening,coop:!!p.coop,group_win:p.groupWin??null,scenario:p.scenario||null,duration:durOk(p.duration),players:p.players,note:p.note||null,created_at:p.createdAt||new Date().toISOString(),updated_at:p.updatedAt||null,...(p.sfidaId?{sfida_id:p.sfidaId}:{}),play_kind:p.playKind||null,game_name:p.gameName||null,versione:p.versione||null,bgg_rpg_id:p.bggRpgId||null,type_id:p.typeId||null,gdr:p.gdr||null,...(p.explainedMemberId!==undefined?{explained_member_id:p.explainedMemberId||null}:{}),scoring:p.scoring==='winloss'?'winloss':'points',...(Array.isArray(p.teams)?{teams:p.teams}:{})}),
  from:r=>({id:r.id,gameId:r.game_id,date:r.date,evening:r.evening,coop:r.coop,groupWin:r.group_win,scenario:r.scenario||'',duration:durOk(r.duration),players:r.players||[],note:r.note||'',createdAt:r.created_at,updatedAt:r.updated_at,...(r.sfida_id?{sfidaId:r.sfida_id}:{}),playKind:r.play_kind||null,gameName:r.game_name||'',versione:r.versione||'',bggRpgId:r.bgg_rpg_id||null,typeId:r.type_id||null,gdr:r.gdr||null,explainedMemberId:r.explained_member_id||null,scoring:r.scoring==='winloss'?'winloss':'points',teams:Array.isArray(r.teams)?r.teams:null})}};
const durOk=v=>{const n=Number(v);return v!==''&&v!=null&&Number.isInteger(n)&&n>=1&&n<=1440?n:null};
const isMissing=e=>e&&(e.code==='PGRST205'||e.code==='42P01'||/does not exist|Could not find the table/i.test(e.message||''));
const isNet=e=>e&&(!e.code||/fetch|network|Failed/i.test(e.message||''))&&!isMissing(e);
const SupabaseAdapter={
 cache:{...LocalAdapter,key:'pergioco-cache-supabase'},qkey:'pergioco-queue',client:null,
 queue(){try{return JSON.parse(localStorage.getItem(this.qkey))||[]}catch(e){return[]}},
 setQueue(q){localStorage.setItem(this.qkey,JSON.stringify(q));DB.onStatus()},
 async getAll(){const d=await this.cache.getAll();d.admin=(await LocalAdapter.getAll()).admin;return d},
 async replaceAll(d){const old=await this.cache.getAll();const ops=[];
  for(const k of Object.keys(MAP)){const o=new Map((old[k]||[]).map(x=>[x.id,x]));const n=new Map((d[k]||[]).map(x=>[x.id,x]));
   n.forEach((x,id)=>{if(!o.has(id))ops.push({k,op:'insert',row:MAP[k].to(x)});else if(JSON.stringify(o.get(id))!==JSON.stringify(x))ops.push({k,op:'update',row:MAP[k].to(x)})});
   o.forEach((x,id)=>{if(!n.has(id))ops.push({k,op:'delete',id})})}
  if(JSON.stringify(old.admin)!==JSON.stringify(d.admin)){const l=await LocalAdapter.getAll();l.admin=d.admin;await LocalAdapter.replaceAll(l)}
  await this.cache.replaceAll({...d,admin:null});this.setQueue(this.queue().concat(ops));await this.flush()},
 async run(o){const t=this.client.from(MAP[o.k].t);
  const r=o.op==='insert'?await t.insert(o.row):o.op==='update'?await t.update(o.row).eq('id',o.row.id):o.op==='upsert'?await t.upsert(o.row):await t.delete().eq('id',o.id);
  if(r.error&&o.op==='insert'&&o.k==='plays'&&r.error.code==='23505')return null;
  return r.error},
 async flush(){if(!this.client||this.flushing)return;this.flushing=true;let denied=0,last=null;
  try{while(true){let q=this.queue();if(!q.length)break;const e=await this.run(q[0]);if(e&&isNet(e)){DB.setStatus('offline');break}if(e){denied++;last=e;const raw=typeof errTesto==='function'?errTesto(e):(e&&e.message)||'';console.warn('Supabase',e.code||'',typeof errPulisci==='function'?errPulisci(raw):String(raw).slice(0,200))}q=this.queue();q.shift();this.setQueue(q)}
   if(!this.queue().length){DB.setStatus('online');await this.refresh()}}finally{this.flushing=false}
  if(denied){if(typeof toastErr==='function')toastErr(last,'EVENTO');else toast&&toast('Alcune modifiche non sono state accettate dal database')}},
 async refresh(){const d={version:2,games:[],members:[],plays:[],tables:[],admin:null};
  for(const k of Object.keys(MAP)){let data,error;
  /* v41.24 (B): elenco soci dal server con cognome già accorciato («Nome C.») per i non staff; se la funzione manca (database non ancora aggiornato) si legge la tabella come prima */
  if(k==='members'&&DB.dirMissing!==true){const r=await this.client.rpc('members_directory');if(!r.error&&Array.isArray(r.data)){data=r.data;DB.v6Missing=false}else if(r.error&&(r.error.code==='PGRST202'||r.error.code==='42883'||/Could not find the function|does not exist/i.test(r.error.message||''))){DB.dirMissing=true}else if(r.error)throw r.error}
  if(!data)({data,error}=await this.client.from(MAP[k].t).select(MAP[k].cols||'*'));
   if(error&&MAP[k].cols&&(error.code==='42703'||/column/i.test(error.message||''))){DB.v6Missing=true;({data,error}=await this.client.from(MAP[k].t).select('*'))}else if(MAP[k].cols)DB.v6Missing=false;if(error&&k==='tables'&&isMissing(error)){DB.tablesMissing=true;d.tables=[];continue}if(error)throw error;d[k]=data.map(MAP[k].from)}
  if(DB.v6Missing===false&&this.adminCached){const {data}=await this.client.rpc('admin_member_tessere');if(data){const t=new Map(data.map(x=>[x.id,x.tessera||'']));d.members.forEach(m=>{if(t.has(m.id))m.tessera=t.get(m.id)})}}
  if(this.queue().length)return;await this.cache.replaceAll(d);try{const u=await this.user();if(u)localStorage.setItem('pergioco-cache-uid',u.id)}catch(e){}},
 // v41.25.1: legge dal server la riga di UN tavolo e aggiorna la copia locale (chi apre il tavolo non vedeva i soci seduti dopo l'ultimo avvio dell'app)
 async freshTable(id){if(!this.client||this.queue().length)return null;try{const r=await Promise.race([this.client.from('tables').select('*').eq('id',id).maybeSingle(),new Promise((_,j)=>setTimeout(()=>j(new Error('timeout')),5000))]);if(r.error||!r.data)return null;const t=MAP.tables.from(r.data);const c=await this.cache.getAll();c.tables=c.tables||[];const i=c.tables.findIndex(x=>x.id===id);if(i>=0)c.tables[i]={...c.tables[i],...t};else c.tables.push(t);await this.cache.replaceAll(c);return t}catch(e){return null}},
 async statoAccesso(){if(!this.client)return null;try{const {data,error}=await this.client.rpc('accesso_stato');if(error)return null;this.accesso=data;if(typeof ACC!=='undefined')ACC.apply(data);return data}catch(e){return null}},
async init(){const c=window.PERGIOCO_CONFIG||{};if(!c.supabaseUrl||!c.supabaseAnonKey)return 'local';
  if(!window.supabase)return 'nolib';
  this.client=window.supabase.createClient(c.supabaseUrl,c.supabaseAnonKey);
  const {data:ss}=await this.client.auth.getSession();if(!ss.session)return 'auth';
  {const st=await this.statoAccesso();if(st&&st.blocca_app)return 'blocked'}
  // v40: avvio immediato dalla copia locale (solo se è dello stesso account) e aggiornamento in sottofondo
  const uid=ss.session.user&&ss.session.user.id,UK='pergioco-cache-uid';
  if(uid&&this.cache._load()&&localStorage.getItem(UK)===uid){this.bg=this.refresh().then(()=>{DB.setStatus&&DB.setStatus('online');document.dispatchEvent(new Event('pergioco-refreshed'))}).catch(e=>{if(isNet(e)&&DB.setStatus)DB.setStatus('offline')});return 'online'}
  {const o=localStorage.getItem(UK);if(o&&o!==uid&&!this.queue().length)localStorage.removeItem(this.cache.key)}
  try{await Promise.race([this.refresh(),new Promise((_,r)=>setTimeout(()=>r({message:'Failed: timeout'}),6000))]);return 'online'}
  catch(e){if(isMissing(e))return 'missing';return this.cache._load()?'offline':'nolib'}},
 // --- autenticazione admin (Supabase Auth, email + password) ---
 async signIn(email,password){const {error}=await this.client.auth.signInWithPassword({email,password});if(error)throw error;return this.isAdmin()},
 async changePassword(cur,neu){
  const u=await this.user();const email=u&&u.email;
  if(!email){const e=new Error('Non trovo l\'email del tuo account. Esci e accedi di nuovo.');e.code='E-PWD-V6';throw e}
  const {error:e1}=await this.client.auth.signInWithPassword({email,password:cur});
  if(e1){const bad=/invalid login credentials|invalid_credentials|invalid_grant/i.test((e1.message||'')+' '+(e1.code||''));
   const e=new Error(bad?'La password attuale non è corretta':(e1.message||'Non sono riuscito a verificare la password attuale'));throw e}
  const {error:e2}=await this.client.auth.updateUser({password:neu});if(e2)throw e2;
 },
 async signOut(){await this.client.auth.signOut()},
 async isAdmin(){const {data:s}=await this.client.auth.getSession();if(!s.session){this.modCached=false;this.superCached=false;return this.adminCached=false}const {data,error}=await this.client.rpc('is_admin');const a=!error&&data===true;if(a&&!this.adminCached){this.adminCached=true;try{await this.refresh()}catch(e){}}this.adminCached=a;let m=false,sup=false;if(a){const r=await this.client.rpc('is_superadmin');sup=!r.error&&r.data===true}else{const r=await this.client.rpc('is_moderator');m=!r.error&&r.data===true}this.modCached=m;this.superCached=sup;return a||m},
 async searchMembers(q){const {data,error}=await this.client.rpc('search_members',{p_q:q});if(error)throw error;return (data||[]).map(r=>r.id)},
 staffRow(x){if(x==null)return null;if(typeof x==='string')return{email:x,user_id:null,member_id:null,nome:null,cognome:null,stato:'assente'};const email=x.email||x.admin_moderators||x.admin_admins||'';if(!email)return null;return{email,user_id:x.user_id||x.userId||null,member_id:x.member_id||x.memberId||null,nome:x.nome||null,cognome:x.cognome||null,stato:x.stato||(x.nome?'collegato':'assente'),super:!!x.super}},
 async moderators(){const {data,error}=await this.client.rpc('admin_moderators');if(error)throw error;return (data||[]).map(x=>this.staffRow(x)).filter(Boolean)},
 async admins(){const {data,error}=await this.client.rpc('admin_admins');if(error)throw error;return (data||[]).map(x=>this.staffRow(x)).filter(Boolean)},
 async setModerator(email,on){const {error}=await this.client.rpc('admin_set_moderator',{p_email:email,p_on:on});if(error)throw error},
 async setModeratorMember(memberId,on){const {error}=await this.client.rpc('admin_set_moderator_member',{p_member:memberId,p_on:on});if(error)throw error},
 async setAdmin(email,on){const {error}=await this.client.rpc('admin_set_admin',{p_email:email,p_on:on});if(error)throw error},
 async setAdminMember(memberId,on){const {error}=await this.client.rpc('admin_set_admin_member',{p_member:memberId,p_on:on});if(error)throw error},
 async memberRemoveInfo(id){const {data,error}=await this.client.rpc('admin_member_remove_info',{p_id:id});if(error)throw error;return data},
 async memberRemove(id){const {data,error}=await this.client.rpc('admin_member_remove',{p_id:id});if(error)throw error;this.photoCleanup();return data},
 // --- account dei soci ---
 redirect(){return location.origin+location.pathname},
 async user(){if(!this.client)return null;const {data}=await this.client.auth.getSession();return data.session?data.session.user:null},
 // registrazione: il database rifiuta qualsiasi iscrizione senza un codice valido (nessuna email inviata)
 async signUp(code,email,password){const {data,error}=await this.client.auth.signUp({email,password,options:{data:{code}}});if(error)throw error;if(!data.session){const r=await this.client.auth.signInWithPassword({email,password});if(r.error)throw r.error}{const st=await this.statoAccesso();if(!(st&&st.blocca_app))await this.refresh()}return data},
 async resetWithCode(code,email,password){const {error}=await this.client.rpc('reset_password_with_code',{p_code:code,p_email:email,p_password:password});if(error)throw error},
 async setStatsPub(v){if(typeof ACC!=='undefined'&&!ACC.guardAzioni())throw new Error(ACC.msgSospeso);const {error}=await this.client.rpc('set_stats_pubbliche',{p:!!v});if(error)throw error;await this.refresh()},
 async updateProfile(p){if(typeof ACC!=='undefined'&&!ACC.guardAzioni())throw new Error(ACC.msgSospeso);const a={p_soprannome:p.soprannome,p_avatar:p.avatar,p_color:p.color,p_fav_game_id:p.favGameId};if('photoUrl' in p)a.p_photo_url=p.photoUrl||null;const {error}=await this.client.rpc('update_my_profile',a);if(error)throw error;await this.refresh();try{if(window.HD417&&typeof HD417.av==='function')await HD417.av()}catch(e){}},
 // v41.23 BP-13 — bucket privato: nome nuovo a ogni foto (niente cache vecchie), si salva il percorso, si legge con URL firmati
 async uploadPhoto(blob){const u=await this.user();if(!u||!u.id)throw new Error('Devi prima accedere');if(!blob||!blob.size)throw new Error('Scegli una foto.');if(blob.size>512*1024)throw new Error('La foto è troppo pesante.');const typ=blob.type==='image/png'?'image/png':blob.type==='image/jpeg'?'image/jpeg':'image/webp';const ext=typ==='image/png'?'png':typ==='image/jpeg'?'jpg':'webp';const rnd=[...crypto.getRandomValues(new Uint8Array(8))].map(x=>(x%36).toString(36)).join('');const path=u.id+'/avatar-'+rnd+'.'+ext;if(typeof photoPath!=='function'||photoPath(path)!==path)throw new Error('Foto non valida');const {error}=await this.client.storage.from('profile-photos').upload(path,blob,{upsert:false,contentType:typ,cacheControl:'3600'});if(error)throw error;return path},
 async signPhotos(paths,ttl){const ps=[...new Set((paths||[]).filter(p=>typeof photoPath==='function'&&photoPath(p)===p))];if(!ps.length)return[];const {data,error}=await this.client.storage.from('profile-photos').createSignedUrls(ps,Math.max(60,Math.min(3600,+ttl||3600)));if(error)throw error;return data||[]},
 // cancella i propri file tranne quello in uso (cambio o rimozione foto)
 async removePhotoFile(keep){const u=await this.user();if(!u||!u.id)return;try{const k=typeof photoPath==='function'?photoPath(keep):'';const {data}=await this.client.storage.from('profile-photos').list(u.id,{limit:100});const del=(data||[]).map(f=>u.id+'/'+f.name).filter(p=>p!==k&&typeof photoPath==='function'&&photoPath(p)===p);if(del.length)await this.client.storage.from('profile-photos').remove(del);if(typeof fotoForget==='function')del.forEach(fotoForget)}catch(e){}},
 // admin: cancella le foto non più in uso (soci disattivati/cancellati, vecchie foto)
 async photoCleanup(){try{const {data,error}=await this.client.rpc('admin_photo_orphans');if(error)throw error;const del=(data||[]).map(x=>typeof x==='string'?x:x&&x.admin_photo_orphans).filter(p=>typeof photoPath==='function'&&photoPath(p)===p);if(del.length){const {error:e2}=await this.client.storage.from('profile-photos').remove(del);if(e2)throw e2}return del.length}catch(e){console.warn('pulizia foto',e&&e.message);return 0}},
 async codes(){const {data,error}=await this.client.rpc('admin_codes');if(error)throw error;return data||[]},
 async importGamesBgg(games){const {data,error}=await this.client.rpc('games_import_bgg',{p_games:games});if(error)throw error;await this.refresh();return data},
 async removeGameInfo(id){const {data,error}=await this.client.rpc('admin_game_remove_info',{p_id:id});if(error)throw error;return data},
 async removeGame(id){const {data,error}=await this.client.rpc('admin_game_remove',{p_id:id});if(error)throw error;await this.refresh();return data},
 async newCode(memberId){const {data,error}=await this.client.rpc('admin_new_code',{p_member_id:memberId});if(error)throw error;return data},
 async deleteCode(memberId){const {error}=await this.client.rpc('admin_delete_code',{p_member_id:memberId});if(error)throw error},
 async setLink(memberId,userId){const {error}=await this.client.from('members').update({user_id:userId}).eq('id',memberId);if(error)throw error;await this.refresh()},
 // migrazione una tantum dei dati locali del telefono
 async uploadLocal(){const l=JSON.parse(localStorage.getItem(LocalAdapter.key)||'null');if(!l)return 0;let n=0;
  for(const k of ['games','members','plays','tables'])for(const x of l[k]||[]){const e=await this.run({k,op:'upsert',row:MAP[k].to(x)});if(e)throw e;n++}
  localStorage.setItem('pergioco-migrated',new Date().toISOString());await this.refresh();return n}};
// Avvio: sceglie l'adapter. Senza configurazione o con tabelle mancanti resta tutto locale come prima.
DB.mode='local';DB.status='local';DB.onStatus=()=>{};
DB.setStatus=s=>{DB.status=s;DB.onStatus()};
DB.logout=async()=>{try{await SupabaseAdapter.flush()}catch(e){}try{await SupabaseAdapter.client.auth.signOut()}catch(e){}if(!SupabaseAdapter.queue().length)localStorage.removeItem(SupabaseAdapter.cache.key);localStorage.removeItem('pergioco-cache-uid');localStorage.removeItem('pergioco-acc');localStorage.removeItem('pergioco-mode');location.replace(location.pathname+'#ludoteca');location.reload()};
DB.init=async()=>{const m=await SupabaseAdapter.init();DB.mode=m;
 if(m==='online'||m==='offline'||m==='auth'){DB.adapter=SupabaseAdapter;DB.remote=SupabaseAdapter;addEventListener('online',()=>SupabaseAdapter.flush())}
 DB.setStatus(m);return m};
