// Caricato dal lanciatore con NODE_OPTIONS=--require. Non cambia i test né l'app:
//  • senza SHOTS=1 gli screenshot dei test (≈80 a ogni giro, tanti a pagina intera, scritti in /workspace/pergioco-mockups)
//    sono saltati: erano solo cartoline per Vincenzo, non controlli. Con SHOTS=1 si salvano come prima.
if(!process.env.SHOTS){
  try{
    const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==','base64');
    const fs=require('fs'),path=require('path');
    const fake=async function(o){/* mai sovrascrivere immagini vere; i file segnaposto si scrivono solo sotto la cartella temporanea */if(o&&o.path&&!fs.existsSync(o.path)&&path.resolve(o.path).startsWith(require('os').tmpdir())){try{fs.mkdirSync(path.dirname(o.path),{recursive:true});fs.writeFileSync(o.path,Buffer.concat([png,Buffer.alloc(1100)]))}catch(e){}}return png};
    const {Page}=require('playwright-core/lib/client/page');const {Locator}=require('playwright-core/lib/client/locator');
    Page.prototype.screenshot=fake;Locator.prototype.screenshot=fake;
  }catch(e){/* playwright non presente (test unitari): niente da fare */}
}

// v41.26: il codice dell'app usa PGICO (icone). Nei test che eseguono singole funzioni senza browser basta una versione che lascia il testo com'è.
if(typeof globalThis.PGICO==='undefined')globalThis.PGICO={m:s=>String(s),i:e=>e,plain:s=>String(s),html:()=>'',has:()=>false};
