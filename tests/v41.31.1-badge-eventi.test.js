// node tests/v41.31.1-badge-eventi.test.js — v41.31.1: badge eventi e Squadra eventi nella lista «🏅 Badge» del profilo.
const vm=require('vm');
const {APP_VERSION,swCache,hasAsset,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
chk(/^41\.(3[1-9]|[4-9]\d)/.test(APP_VERSION)&&APP_VERSION!=='41.31.0','APP_VERSION dopo 41.31.0 ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
chk(hasAsset('squadra.js')&&hasAsset('avviso-badge.js'),'squadra.js e avviso-badge.js con ?v= in index.html e sw.js');
chk(+(read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1]>=6,'nessuna migrazione propria: DB_AGG_ATTESO almeno 6');
const av=read('avviso-badge.js');
chk(/filter\(b=>b\.on&&!\/\^\(ev\|sq\):\/\.test/.test(av),'avviso nuovi badge: ignora ev:/sq: da Badges.list (niente doppioni b:ev:5)');
chk(av.includes("add('ev:5'")&&av.includes("add('ev:torneo'")&&av.includes("add('sq:pv'"),'avviso conserva le chiavi storiche');
// ---- unità: squadra.js in sandbox
const calls=[];let base=[{id:'prima',icon:'x',name:'Prima partita',desc:'',on:true,cur:1,goal:1}];
const ctx={console,setTimeout,Promise,Date,PGICO:{i:e=>'<i>'+e+'</i>',m:e=>e},Badges:{list:()=>base.map(b=>({...b}))},
 views:{profilo:async()=>{calls.push('render')},record:async()=>{}},DB:{status:'online',remote:{client:{rpc:async(nm,a)=>{calls.push(nm+':'+a.p_member);
  if(nm==='evento_presenze')return{data:{eventi:6,tornei:0}};if(nm==='socio_contributi')return{data:{svolti:2,fam:{ideatore:5,organizzatore:1},grazie:12}};return{data:null}}},user:async()=>({id:'u1'})},members:async()=>[{id:'m1',userId:'u1'}]},
 window:{},location:{hash:'#profilo'},document:{getElementById:()=>null,querySelector:()=>null},esc:s=>String(s)};
vm.createContext(ctx);vm.runInContext(read('squadra.js')+';this.EVB=EVB;this.SQ=SQ;',ctx);
const {EVB}=ctx;
(async()=>{
 chk(ctx.Badges.list('m:m1',{}).length===1,'senza dati precaricati la lista resta quella base');
 await ctx.views.profilo();
 chk(calls.indexOf('evento_presenze:m1')>=0&&calls.indexOf('socio_contributi:m1')>=0&&calls.indexOf('render')>calls.indexOf('evento_presenze:m1'),'proprio profilo: dati precaricati prima del disegno');
 const l=ctx.Badges.list('m:m1',{});const g=id=>l.find(b=>b.id===id);
 chk(g('ev:5')&&g('ev:5').on&&g('ev:5').goal===5&&g('ev:5').cur===5,'ev:5 sbloccato (6 eventi), progresso n/5');
 chk(g('ev:torneo')&&!g('ev:torneo').on,'ev:torneo da sbloccare');
 chk(g('sq:pv')&&g('sq:pv').on,'sq:pv sbloccato');
 chk(g('sq:ideatore').on&&/argento/.test(g('sq:ideatore').name)&&g('sq:ideatore').goal===15,'sq:ideatore livello argento, prossimo a 15');
 chk(g('sq:organizzatore').on&&/bronzo/.test(g('sq:organizzatore').name),'sq:organizzatore bronzo');
 chk(g('sq:narratore')&&!g('sq:narratore').on&&g('sq:narratore').goal===1,'sq:narratore da sbloccare');
 chk(g('sq:grazie').on&&/bronzo/.test(g('sq:grazie').name),'sq:grazie bronzo con 12 grazie');
 chk(g('ev:5').icon==='<i>🎟</i>'&&g('sq:ideatore').icon==='<i>💡</i>','icone uguali all\'avviso');
 chk(new Set(l.map(b=>b.id)).size===l.length,'nessun ID duplicato');
 chk(ctx.Badges.list('g:Ospite',{}).length===1,'ospiti: nessun badge eventi');
 ctx.window._pv='m2';calls.length=0;await ctx.views.profilo();
 chk(calls.includes('evento_presenze:m2')&&calls.includes('socio_contributi:m2'),'profilo di un altro socio: precarica per _pv');
 // dati vuoti / errori
 ctx.DB.remote.client.rpc=async()=>{throw new Error('x')};ctx.window._pv='m3';await ctx.views.profilo();
 chk(ctx.Badges.list('m:m3',{}).length===1,'errori RPC: nessun badge inventato, nessuna eccezione');
 const vuoto=EVB.lista({pz:{},sq:{}});chk(vuoto.length===8&&vuoto.every(b=>!b.on),'dati vuoti: 8 badge tutti da sbloccare');
 chk(!EVB.lista({pz:{eventi:'<img>'},sq:{fam:{ideatore:-3}}}).some(b=>b.on),'valori non numerici o negativi ignorati');
 ctx.window._pv='bad id<>';calls.length=0;await ctx.views.profilo();chk(!calls.some(c=>c.includes('<')),'id non valido: nessuna chiamata');
 console.log(ok+'/'+n+' ok');process.exit(ok===n?0:1)})();
