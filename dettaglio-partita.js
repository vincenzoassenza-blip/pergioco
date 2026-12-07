// v41.22.3 — Dettaglio di una partita, apribile da ogni socio dalle liste già visibili.
// Mostra solo nomi (nessuna email, telefono o altro dato della scheda). I punteggi sono
// l'esito della partita, già visibili anche in Record. XP solo se hai giocato tu.
(function(){
const T={titolo:'Dettaglio partita',indietro:'← Indietro',gioco:'Gioco',data:'Data',durata:'Durata',tipo:'Tipo',
  versione:'Versione',modo:'Modalità',tavolo:'Tavolo',esito:'Esito',squadre:'Squadre',giocatori:'Giocatori',
  spiegato:'Ha spiegato il gioco',note:'Note',scenario:'Scenario',xp:'EXP',sfida:'Sfida',
  personaggio:'Personaggio',master:'Master',avventura:'Avventura',sessione:'Sessione',
  sistema:'Sistema',esitoNota:"Nota sull'esito",tu:'tu',ospite:'Ospite',modifica:'Modifica',
  mancante:'Partita non trovata.',vuoto:'Nessun dato da mostrare.'};
const el=(tag,cls,txt)=>{const e=document.createElement(tag);if(cls)e.className=cls;if(txt!=null)e.textContent=txt;return e};
const nameOf=(id,ms)=>{if(!id)return '';const m=(ms||[]).find(x=>x.id===id);if(!m)return 'Socio';return typeof memberName==='function'?memberName(m):(m.nome||'Socio')};
const aGame=(id,name)=>{if(!id)return el('b',null,name||'');if(typeof gLink==='function'){const w=el('span');w.innerHTML=gLink(id,name);return w.firstChild||el('b',null,name)}const a=el('a','gl',name);a.href='#gioco/'+encodeURIComponent(id);a.dataset.gid=id;return a};
const aMember=(id,name)=>{if(!id)return el('span',null,name||'');if(typeof mLink==='function'){const w=el('span');w.innerHTML=mLink(id,typeof esc==='function'?esc(name):name);return w.firstChild||el('span',null,name)}const a=el('a','pv',name);a.href='#profilo/'+encodeURIComponent(id);a.dataset.pv=id;return a};
const aEve=(d,lab)=>{const day=String(d||'').slice(0,10);if(!(typeof isoOk==='function'?isoOk(day):/^\d{4}-\d{2}-\d{2}$/.test(day)))return el('b',null,lab||day||'');const a=el('a','el',lab||day);a.href='#serata/'+day;a.dataset.eve=day;return a};
const playName=(gs,p)=>{if(typeof TT!=='undefined'&&TT.label){const lab=TT.label(p,gs||[]);if(lab&&lab.name)return lab.name}if(p&&p.gameName)return p.gameName;if(typeof gname==='function')return gname(gs||[],p&&p.gameId);return 'Partita'};
const gameIdOf=(gs,p)=>{if(typeof TT!=='undefined'&&TT.label){const lab=TT.label(p,gs||[]);if(lab&&lab.id)return lab.id}return p&&p.gameId};
const line=(box,lab,nodeOrText)=>{if(nodeOrText==null||nodeOrText==='')return;const r=el('div','mpdl');r.append(el('span','muted',lab));if(nodeOrText.nodeType)r.append(nodeOrText);else r.append(el('b',null,String(nodeOrText)));box.append(r)};

function renderPlayDetail(box,p,opt){
  const gs=(opt&&opt.gs)||[],ms=(opt&&opt.ms)||[],meId=opt&&opt.meId,tables=(opt&&opt.tables)||[];
  box.replaceChildren();
  if(!p){box.append(el('p','muted',T.vuoto));return}
  const gLab=playName(gs,p),gid=gameIdOf(gs,p);
  {const r=el('div','mpdl');r.append(el('span','muted',T.gioco),gid?aGame(gid,gLab):el('b',null,gLab));box.append(r)}
  const dlab=(typeof fmt==='function'?fmt(p.date):p.date)||'';
  const dt=dlab+((typeof dayName==='function'&&p.date)?' · '+dayName(p.date):'');
  {const r=el('div','mpdl');r.append(el('span','muted',T.data),aEve(p.date,dt));box.append(r)}
  if(typeof durOk==='function'&&durOk(p.duration))line(box,T.durata,durOk(p.duration)+' min');
  const typ=(typeof TT!=='undefined'&&TT.byId)?TT.byId((p.typeId||p.type_id)||((typeof isGdrPlay==='function'&&isGdrPlay(p))?'gdr':'')):null;
  if(typ&&typ.nome)line(box,T.tipo,((typ.icona||'')+' '+typ.nome).trim());
  if(p.versione)line(box,T.versione,p.versione);
  const modo=typeof playModeLabel==='function'?playModeLabel(p):'';
  if(modo)line(box,T.modo,modo);
  const tb=(tables||[]).find(t=>(t.playId||t.play_id)===p.id);
  if(tb){
    const tt=(typeof TT!=='undefined'&&TT.byId)?TT.byId(tb.typeId||tb.type_id||'board'):null;
    line(box,T.tavolo,tt?((tt.icona||'')+' '+tt.nome).trim():'Tavolo della serata');
  }
  if(typeof isGdrPlay==='function'&&isGdrPlay(p)){
    const gdr=p.gdr||{};
    line(box,T.sistema,gdr.sistema||p.gameName||'');
    line(box,T.avventura,gdr.avventura||p.scenario||'');
    if(gdr.sessione==='campagna')line(box,T.sessione,'Campagna'+(gdr.sessione_n?(' · n° '+gdr.sessione_n):''));
    else if(gdr.sessione==='one-shot')line(box,T.sessione,'One-shot');
    if(gdr.esito==='conclusa')line(box,T.esito,'Avventura conclusa');
    else if(gdr.esito==='in_corso')line(box,T.esito,'In corso');
    if(gdr.esito_nota)line(box,T.esitoNota,gdr.esito_nota);
    const mid=gdr.masterMemberId||gdr.master_member_id;
    const mname=mid?nameOf(mid,ms):(gdr.masterName||'');
    if(mname){const r=el('div','mpdl');r.append(el('span','muted',T.master),mid?aMember(mid,mname):el('b',null,mname));box.append(r)}
  }else{
    if(p.scenario)line(box,T.scenario,p.scenario);
    const esito=el('div','pdesito');
    if(typeof playWinnersHtml==='function'){esito.innerHTML=playWinnersHtml(p,ms)||'';if(esito.textContent.trim()){const r=el('div','mpdl');r.append(el('span','muted',T.esito),esito);box.append(r)}}
    if(typeof playTeamsHtml==='function'&&typeof isTeamPlay==='function'&&isTeamPlay(p)){
      const tw=el('div','pdtms');tw.innerHTML=playTeamsHtml(p,ms);
      if(tw.textContent.trim()){const r=el('div','mpdl mppl');r.append(el('span','muted',T.squadre),tw);box.append(r)}
    }
  }
  const plist=el('div','mpdl mppl');plist.append(el('span','muted',T.giocatori));
  const names=el('div','mpnames');
  const gdrPlay=typeof isGdrPlay==='function'&&isGdrPlay(p);
  (p.players||[]).forEach(x=>{
    const chip=el('span','mpn');
    const tn=(!gdrPlay&&typeof isTeamPlay==='function'&&isTeamPlay(p)&&x.teamId&&((p.teams||[]).find(t=>t.id===x.teamId)||{}).name)||'';
    let lab=(x.memberId?nameOf(x.memberId,ms):(x.name||T.ospite));
    if(x.memberId&&x.memberId===meId)lab+=' ('+T.tu+')';
    if(tn)lab+=' · '+tn;
    chip.append(x.memberId?aMember(x.memberId,lab):el('span',null,lab));
    if(!gdrPlay){
      if(x.winner)chip.append(el('span',null,PGICO.m(' 🏆')));
      if(x.score!=null&&x.score!=='')chip.append(el('span','muted',' · '+String(x.score)));
    }else if(x.character)chip.append(el('span','muted',' · '+String(x.character)));
    names.append(chip);
  });
  if((p.players||[]).length){plist.append(names);box.append(plist)}
  if(p.explainedMemberId){
    const n=nameOf(p.explainedMemberId,ms);
    const r=el('div','mpdl');r.append(el('span','muted',T.spiegato),aMember(p.explainedMemberId,n||'Socio'));box.append(r);
  }
  if(p.note)line(box,T.note,p.note);
  if(p.sfidaId||p.sfida_id)line(box,T.sfida,T.sfida);
  if(meId&&(p.players||[]).some(x=>x.memberId===meId)&&typeof MP!=='undefined'&&MP.playXp){
    const allAsc=opt&&opt.allAsc;
    const xp=MP.playXp(p,meId,allAsc||[]);
    if(xp&&xp.total)line(box,T.xp,'+'+xp.total+(xp.parts&&xp.parts.length?(' ('+xp.parts.map(x=>x.l+' +'+x.n).join(', ')+')'):''));
  }
}

async function draw(){
  const V=document.getElementById('view');if(!V)return;
  const id=window._pid;
  const top=el('div','hrow');
  const bk=el('button','s','');bk.id='bk';bk.type='button';bk.textContent=T.indietro;
  bk.onclick=()=>{if(history.length>1)history.back();else go('record')};
  top.append(bk,el('h2',null,T.titolo));
  if(!id){V.replaceChildren(top,el('p','muted',T.mancante));return}
  const gs=await DB.games(),ms=await DB.members(),ps=await DB.plays(),ts=(DB.allTables?await DB.allTables():[]);
  const p=(ps||[]).find(x=>x.id===id);
  if(!p){V.replaceChildren(top,el('div','card',null));V.querySelector('.card').append(el('p','muted',T.mancante));return}
  const h2=top.querySelector('h2');if(h2)h2.textContent=playName(gs,p);
  let meId=null;
  try{if(DB.remote&&DB.status==='online'){const u=await DB.remote.user();const me=u&&(ms||[]).find(m=>m.userId===u.id);if(me)meId=me.id}}catch(e){}
  const card=el('div','card pdd');
  renderPlayDetail(card,p,{gs,ms,meId,tables:ts});
  V.replaceChildren(top,card);
  if(typeof adminMode==='function'&&adminMode()&&!(typeof isMod==='function'&&isMod())&&p.id){
    const ed=el('button','s',T.modifica);ed.type='button';ed.style.width='100%';ed.style.marginTop='8px';
    ed.onclick=()=>{location.hash='altro';if(typeof views.nuova==='function')views.nuova(p);scrollTo(0,0)};
    V.append(ed);
  }
}

views.partita=async function(){
  const V=document.getElementById('view');
  try{await draw()}
  catch(e){
    console.warn('dettaglio-partita',e);
    if(typeof toastErr==='function')toastErr(e,'PARTITA','Non è stato possibile aprire la partita');
    if(V){V.replaceChildren();const c=el('div','card');c.append(el('h3',null,PGICO.m('⚠️ Errore nel caricamento')),el('p','muted',(e&&e.message)||String(e)));if(typeof errStaffDettaglio==='function'){const d=errStaffDettaglio(e);if(d)c.append(el('p','muted',d))}V.append(c)}
  }
};

window.PD={T,renderPlayDetail,playName};
})();
