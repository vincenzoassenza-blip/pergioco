// node tests/v41.34.3-quiz-scommessa-mobile.test.js — v41.34.3: Scommessa a 3 livelli con rischio crescente (0014)
// e pulsanti della libreria su mobile proporzionali al testo («Libera immagini» dentro il bordo).
const {APP_VERSION,swCache,read}=require('./appver');
let ok=0,n=0;const chk=(c,m)=>{n++;if(c)ok++;else console.log('FAIL',m)};
chk(APP_VERSION==='41.34.3'||/^41\.(3[5-9]|[4-9]\d)/.test(APP_VERSION),'APP_VERSION 41.34.3 o successiva ('+APP_VERSION+')');
chk(swCache(),'cache del service worker allineata');
const js=read('quiz.js'),ws=read('quiz-settimanali.js'),css=read('quiz.css'),ix=read('index.html');
for(const f of ['styles.css','quiz.css','quiz.js','quiz-settimanali.js','brand.js'])
  chk(new RegExp(f.replace('.','\\.')+'\\?v=41\\.34\\.3').test(ix),'index.html: '+f+'?v=41.34.3');

// 1) libreria mobile
const mob=(css.match(/@media \(max-width:480px\)\{\.qzset-item \.qzset-bar\{[^}]*\}\.qzset-item \.qzset-bar button\{([^}]*)\}/)||[])[1]||'';
chk(mob&&!/flex:1 1 0/.test(mob),'libreria mobile: i pulsanti non sono più divisi in terzi uguali');
chk(/flex:1 1 auto|flex:0 1 auto/.test(mob),'libreria mobile: larghezza proporzionale al testo');
chk(/padding:8px 10px/.test(mob)&&/font-size:13px/.test(mob),'libreria mobile: padding 8px 10px e font 13px');
chk(/white-space:nowrap/.test(mob)&&/overflow:visible/.test(mob),'libreria mobile: testo su una riga, non tagliato');
chk(/\.qzset-item \.qzset-bar\{flex-wrap:nowrap/.test(css),'libreria mobile: 3 pulsanti su una sola riga');

// 2) Scommessa: etichette e note
for(const [nome,src] of [['live',js],['settimanali',ws]]){
  chk(src.includes("['basso','Prudente','0,5×']"),nome+': etichetta Prudente');
  chk(!src.includes("['basso','Basso'"),nome+': vecchia etichetta Basso rimossa');
  chk(src.includes("basso:'Prudente: metà punti se indovini, 0 se sbagli (nessun rischio).'"),nome+': nota Prudente');
  chk(src.includes("normale:'Normale: punti pieni se indovini, −25% se sbagli (mai sotto zero).'"),nome+': nota Normale');
  chk(src.includes("alto:'Alto: punti doppi se indovini, −75% se sbagli (mai sotto zero).'"),nome+': nota Alto');
  chk(!src.includes('perdi metà dei punti della domanda'),nome+': vecchia penalità −50% dell\'Alto non più scritta');
}

// 3) migrazione 0014
const m=read('supabase/aggiornamenti/0014_quiz_scommessa_rischio.sql');
chk(m.includes('create or replace function public.quiz_punti_calc'),'0014: ridefinisce quiz_punti_calc');
chk(/if p_scommessa = 'normale' then return -round\(1000 \* 0\.25 \* case when p_doppi then 2 else 1 end\); end if;/.test(m),'0014: Normale sbagliata → −25% (× punti doppi)');
chk(/if p_scommessa = 'alto' then return -round\(1000 \* 0\.75 \* case when p_doppi then 2 else 1 end\); end if;/.test(m),'0014: Alto sbagliata → −75% (× punti doppi)');
chk(!/p_scommessa = 'alto' then return -round\(base \* 0\.5/.test(m),'0014: vecchia penalità −50% dell\'Alto rimossa');
chk(/if p_scommessa = 'basso' then m := 0\.5; elsif p_scommessa = 'alto' then m := 2; end if;/.test(m),'0014: moltiplicatori 0,5 / 1 / 2 invariati se la risposta vale punti');
chk((m.match(/\$function\$/g)||[]).length===2&&!/\$\$/.test(m.replace(/\$function\$/g,'')),'0014: corpo funzione con $function$');
chk(/set search_path = public, pg_temp/.test(m),'0014: search_path fissato');
chk(/revoke all on function public\.quiz_punti_calc\(numeric, integer, integer, boolean, text\) from public, anon, authenticated/.test(m),'0014: funzione interna non eseguibile dai client');
const sch=read('supabase/install/schema.sql');
chk(sch.includes('-- ---- aggiornamento 0014 '),'schema di installazione con 0014');
chk(sch.lastIndexOf("if p_scommessa = 'alto' then return -round(1000 * 0.75")>sch.lastIndexOf('-- ---- aggiornamento 0013 '),'schema di installazione: regola 0014 dopo 0013');
chk(+((read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/)||[])[1])>=14,'DB_AGG_ATTESO >= 14');
console.log('v41.34.3-quiz-scommessa-mobile: '+ok+'/'+n);process.exit(ok===n?0:1);
