// node tests/v41.23-tessera-ui.test.js — grafica tessera a 360px, contrasto WCAG AA, screenshot
const P=n=>n+(+process.env.PGT_BASE||0); // porta spostata dal lanciatore per girare in parallelo (PGT_BASE=0 = porte originali)
const pw=require('playwright-core'),fs=require('fs'),path=require('path');
const OUT=process.env.TES_SHOT||'/workspace/pergioco-v41.23-work/screenshots';
fs.mkdirSync(OUT,{recursive:true});
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
const lum=c=>{const s=c.map(v=>{v=v/255;return v<=0.04045?v/12.92:Math.pow((v+0.055)/1.055,2.4)});return 0.2126*s[0]+0.7152*s[1]+0.0722*s[2]};
const ratio=(a,b)=>{const L1=lum(a),L2=lum(b);const[hi,lo]=L1>L2?[L1,L2]:[L2,L1];return (hi+0.05)/(lo+0.05)};
const parse=s=>{const m=String(s||'').match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);return m?[+m[1],+m[2],+m[3]]:null};
(async()=>{
  const b=await pw.chromium.launch({executablePath:'/usr/bin/google-chrome'});
  const errs=[];
  const open=async tessera=>{
    const p=await (await b.newContext({serviceWorkers:'block',viewport:{width:360,height:800},deviceScaleFactor:2,locale:'it-IT',timezoneId:'Europe/Rome'})).newPage();
    p.on('pageerror',e=>errs.push(e.message));
    await p.route(/supabase|jsdelivr/,r=>r.abort());
    await p.goto('http://localhost:'+P(8799)+'/');await p.waitForTimeout(900);
    await p.evaluate(t=>{
      document.body.classList.remove('gate');localStorage.clear();
      const k=(typeof PGW!=='undefined'&&PGW.hintKey)?PGW.hintKey('u1'):'pg-hint-nav:41.23:u1';localStorage.setItem(k,'1');
      admin=false;localStorage.setItem('pergioco-mode','socio');
      const ms=[{id:'m1',nome:t.nome,cognome:t.cognome,active:true,userId:'u1'}];
      DB.games=async()=>[];DB.members=async()=>ms;DB.plays=async()=>[];DB.allTables=async()=>[];
      const client={rpc:async(fn)=>{if(fn==='my_tessera')return{data:t,error:null};return{data:null,error:null}},
        from:()=>({select:()=>({eq:()=>({order:async()=>({data:[],error:null})})})}),
        storage:{from:()=>({createSignedUrls:async()=>({data:[],error:null})})}};
      const R=DB.remote||{};R.user=async()=>({id:'u1',email:'socio@example.com'});R.isAdmin=async()=>false;R.client=client;
      DB.remote=R;DB.status='online';
      if(typeof drawModeBtn==='function')drawModeBtn();
    },tessera);
    await p.evaluate(()=>PGW.tessera());await p.waitForTimeout(400);
    return p;
  };
  const colors=async p=>p.evaluate(()=>{
    const cs=e=>e&&getComputedStyle(e);
    const pick=e=>{if(!e)return null;const c=cs(e);const bg=el=>{let x=el;while(x){const b=getComputedStyle(x).backgroundColor;if(b&&b!=='rgba(0, 0, 0, 0)'&&b!=='transparent')return b;x=x.parentElement}return getComputedStyle(document.body).backgroundColor};
    return{color:c.color,bg:bg(e),ff:c.fontSize,fw:c.fontWeight,w:e.getBoundingClientRect().width}};
    const d=document.getElementById('pgtes');
    return{
      open:!!d,w:d&&d.getBoundingClientRect().width,
      band:pick(d.querySelector('.tesband')),
      tit:pick(d.querySelector('h2')),
      nome:pick(d.querySelector('.tesnome')),
      st:pick(d.querySelector('.tesst')),
      k:pick(d.querySelector('.tesitem .k')),
      v:pick(d.querySelector('.tesitem .v')),
      h:pick(d.querySelector('.tesh')),
      btn:pick(d.querySelector('button')),
      txt:d&&d.textContent
    };
  });
  const check=async(p,label)=>{
    const r=await colors(p);
    chk(!!r.open&&r.w<=360+1,'larghezza ≤ 360px ('+label+'): '+r.w);
    const aa=(pair,name,min)=>{
      const a=parse(pair&&pair.color),b=parse(pair&&pair.bg);if(!a||!b){chk(false,name+' colori');return}
      const rat=ratio(a,b);chk(rat>=min,name+' contrasto '+rat.toFixed(2)+' (min '+min+')');
    };
    aa(r.band,'fascia PerGioco APS (bianco su navy)',4.5);
    aa(r.tit,'titolo Tessera socio',4.5);
    aa(r.nome,'nome',4.5);
    aa(r.st,'stato',4.5);
    aa(r.k,'etichetta N°/Anno',4.5);
    aa(r.v,'valore N°/Anno',4.5);
    aa(r.h,'nota in basso',4.5);
    aa(r.btn,'pulsante Chiudi',4.5);
    return r;
  };

  let p=await open({nome:'<b>Vincenzo</b>',cognome:'Assenza',numero:'',anno:2026,stato:'non_in_regola',foto:null});
  chk(await p.evaluate(()=>!document.querySelector('#pgtes b')&&/<b>Vincenzo<\/b>/.test(document.getElementById('pgtes').textContent)),'nome come testo (XSS)');
  await p.context().close();
  p=await open({nome:'Vincenzo',cognome:'Assenza',numero:'',anno:2026,stato:'non_in_regola',foto:null});
  const a=await check(p,'non in regola');
  chk(a.txt&&/PerGioco APS/.test(a.txt)&&/Tessera socio/.test(a.txt)&&/Vincenzo/.test(a.txt)&&/Assenza/.test(a.txt)&&/Non in regola/.test(a.txt)&&/2026/.test(a.txt),'gerarchia testi: ente, titolo, nome, stato, anno');
  const shot1=path.join(OUT,'tessera-360-non-in-regola.png');
  await p.locator('#pgtes').screenshot({path:shot1});
  chk(fs.existsSync(shot1)&&fs.statSync(shot1).size>1000,'screenshot non in regola: '+shot1);
  await p.context().close();

  p=await open({nome:'Giulia',cognome:'Rossi',numero:'A-12',anno:2026,stato:'valida',foto:null});
  const b2=await check(p,'valida');
  chk(b2.txt&&/Valida/.test(b2.txt)&&/A-12/.test(b2.txt),'tessera Valida con numero');
  const shot2=path.join(OUT,'tessera-360-valida.png');
  await p.locator('#pgtes').screenshot({path:shot2});
  chk(fs.existsSync(shot2)&&fs.statSync(shot2).size>1000,'screenshot valida: '+shot2);
  await p.context().close();

  chk(!errs.length,'nessun errore JS: '+errs.join(' | '));
  await b.close();
  console.log(`v41.23 tessera-ui: ${ok}/${n}`);
  console.log('screenshot',shot1);
  console.log('screenshot',shot2);
  process.exit(ok===n?0:1);
})().catch(e=>{console.error(e);process.exit(1)});
