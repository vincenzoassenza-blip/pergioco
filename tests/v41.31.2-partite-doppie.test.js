// node tests/v41.31.2-partite-doppie.test.js — v41.31.2: prevenzione partite doppie (blocco doppio tap, idempotenza id/23505, avviso partita simile, race coda sb.js).
const vm = require('vm');
const { APP_VERSION, swCache, hasAsset, read } = require('./appver');

let ok = 0, n = 0;
const chk = (c, m) => { n++; if (c) ok++; else console.log('FAIL', m); };

// 1. Versione, cache SW, nessuna migrazione DB
chk(/^41\.(3[1-9]|[4-9]\d)/.test(APP_VERSION) && APP_VERSION !== '41.31.1', 'APP_VERSION >= 41.31.2 (' + APP_VERSION + ')');
chk(swCache(), 'cache del service worker allineata');
for (const a of ['data.js', 'sb.js', 'app.js', 'tavoli-tipi.js', 'brand.js', 'styles.css']) {
  chk(hasAsset(a), a + ' con ?v= in index.html e sw.js');
}
chk(+(read('avviso-db.js').match(/DB_AGG_ATTESO=(\d+)/) || [])[1] >= 6, 'DB_AGG_ATTESO valido');

// 2. Controlli statici sui 3 moduli di salvataggio
const appSrc = read('app.js');
const tavSrc = read('tavoli-tipi.js');
chk(appSrc.includes('let saving=false;const draftPlayId=(ed&&ed.id)?ed.id:uid()'), 'app.js: flag saving e draftPlayId stabile');
chk(appSrc.includes("saveBtn.textContent='Salvataggio…'") && appSrc.includes('finally{saving=false'), 'app.js: disabilita Salva con testo Salvataggio… e ripristina in finally');
chk(appSrc.includes('findSimilarPlay(await DB.plays(),p)'), 'app.js: controlla partita simile prima di salvare');

const countSub = (s, sub) => s.split(sub).length - 1;
chk(countSub(tavSrc, 'let saving=false;const draftPlayId=(src&&src.id)?src.id:uid()') === 2, 'tavoli-tipi.js: flag saving e draftPlayId in entrambi i moduli (custom/war e gdr)');
chk(countSub(tavSrc, "save.textContent='Salvataggio…'") === 2, 'tavoli-tipi.js: testo Salvataggio… in entrambi i moduli');
chk(countSub(tavSrc, 'finally{saving=false;save.disabled=false;save.textContent=origTxt}') === 2, 'tavoli-tipi.js: ripristino pulsante in finally in entrambi i moduli');
chk(countSub(tavSrc, 'findSimilarPlay(await DB.plays(),p)') === 2, 'tavoli-tipi.js: controllo partita simile in entrambi i moduli');

// 3. Caricamento reale di data.js + sb.js in sandbox VM
function makeStorage() {
  const m = new Map();
  return {
    getItem: k => (m.has(k) ? m.get(k) : null),
    setItem: (k, v) => { m.set(k, String(v)); },
    removeItem: k => { m.delete(k); },
  };
}

const ls = makeStorage();
const ctx = {
  console, Date, Math, JSON, Set, Map, Array, Object, String, Number, Boolean, Error, Promise, Intl,
  setTimeout, clearTimeout,
  localStorage: ls,
  window: { PERGIOCO_CONFIG: {} },
  location: { origin: 'https://test.local', pathname: '/', replace() {}, reload() {} },
  document: { dispatchEvent() {} },
  addEventListener() {},
  romeEveningDate: () => '2026-12-29',
  fmt: d => d.split('-').reverse().join('/'),
  toast() {},
};
vm.createContext(ctx);
vm.runInContext(read('data.js') + ';this.DB=DB;this.uid=uid;this.findSimilarPlay=findSimilarPlay;this.similarPlayMsg=similarPlayMsg;', ctx);
vm.runInContext(read('sb.js') + ';this.SupabaseAdapter=SupabaseAdapter;', ctx);

(async () => {
  // 3a. DB.addPlay idempotenza e id stabile
  let replaceCalls = 0;
  const memDb = { version: 2, games: [], members: [], plays: [], tables: [], admin: null };
  ctx.DB.adapter = {
    async getAll() { return JSON.parse(JSON.stringify(memDb)); },
    async replaceAll(d) { replaceCalls++; memDb.plays = d.plays; },
  };
  const p1 = { id: 'fixed-id-1', gameId: 'g1', date: '2026-12-29', players: [{ memberId: 'm1', score: 10 }, { memberId: 'm2', score: 5 }] };
  const r1 = await ctx.DB.addPlay({ ...p1 });
  const r2 = await ctx.DB.addPlay({ ...p1 });
  chk(r1.id === 'fixed-id-1' && r2.id === 'fixed-id-1', 'DB.addPlay conserva id fornito dal chiamante');
  chk(memDb.plays.length === 1 && replaceCalls === 1, 'DB.addPlay con stesso id non duplica né richiama replaceAll (' + memDb.plays.length + ', ' + replaceCalls + ')');

  const r3 = await ctx.DB.addPlay({ gameId: 'g1', date: '2026-12-29', players: [{ memberId: 'm1', score: 8 }] });
  chk(!!r3.id && r3.id !== 'fixed-id-1' && memDb.plays.length === 2, 'DB.addPlay senza id genera un nuovo uid');

  // 3b. Doppio tap simulato: 2 click simultanei producono 1 sola chiamata a DB.addPlay
  let addCalls = 0;
  let releaseSave;
  const fakeAdd = async p => {
    addCalls++;
    await new Promise(res => { releaseSave = res; });
    return p;
  };
  const btn = { disabled: false, textContent: 'Salva partita' };
  let saving = false;
  const draftId = ctx.uid();
  const seenIds = [];
  const onClick = async () => {
    if (saving) return;
    const orig = btn.textContent;
    saving = true; btn.disabled = true; btn.textContent = 'Salvataggio…';
    try {
      seenIds.push(draftId);
      await fakeAdd({ id: draftId });
    } finally {
      saving = false; btn.disabled = false; btn.textContent = orig;
    }
  };
  const click1 = onClick();
  chk(btn.disabled === true && btn.textContent === 'Salvataggio…', 'doppio tap: pulsante disabilitato con testo Salvataggio…');
  const click2 = onClick();
  releaseSave();
  await Promise.all([click1, click2]);
  chk(addCalls === 1 && seenIds.length === 1 && seenIds[0] === draftId, 'doppio tap: 1 sola chiamata con id stabile');
  chk(btn.disabled === false && btn.textContent === 'Salvataggio…' === false && btn.textContent === 'Salva partita', 'doppio tap: pulsante ripristinato in finally');

  // 4. SupabaseAdapter.run idempotenza 23505 e flush() senza race
  const SB = ctx.SupabaseAdapter;
  const ranOps = [];
  let inFlightResolve = null;
  let refreshed = 0;
  SB.refresh = async () => { refreshed++; };
  SB.client = {
    from(table) {
      return {
        async insert(row) {
          ranOps.push({ table, op: 'insert', id: row.id });
          if (row.id === 'dup-play') return { error: { code: '23505', message: 'duplicate key value violates unique constraint "plays_pkey"' } };
          if (row.id === 'rls-err') return { error: { code: '42501', message: 'row-level security' } };
          if (row.id === 'slow-1') {
            await new Promise(res => { inFlightResolve = res; });
          }
          return { error: null };
        },
        update() { return { eq: async () => ({ error: null }) }; },
        upsert() { return Promise.resolve({ error: null }); },
        delete() { return { eq: async () => ({ error: null }) }; },
      };
    },
  };

  const dupErr = await SB.run({ k: 'plays', op: 'insert', row: { id: 'dup-play' } });
  chk(dupErr === null, 'sb.js run(): 23505 su insert plays trattato come successo idempotente');
  const rlsErr = await SB.run({ k: 'plays', op: 'insert', row: { id: 'rls-err' } });
  chk(rlsErr && rlsErr.code === '42501', 'sb.js run(): errori diversi da 23505 restano errori');

  // Race in flush(): aggiungi op2 mentre op1 è in corso
  ranOps.length = 0;
  SB.setQueue([{ k: 'plays', op: 'insert', row: { id: 'slow-1' } }]);
  const flushingP = SB.flush();
  await new Promise(r => setTimeout(r, 10));
  SB.setQueue(SB.queue().concat([{ k: 'plays', op: 'insert', row: { id: 'added-during-flush' } }]));
  inFlightResolve();
  await flushingP;
  const flushedIds = ranOps.map(x => x.id);
  chk(flushedIds.includes('slow-1') && flushedIds.includes('added-during-flush') && SB.queue().length === 0,
    'sb.js flush(): non perde gli elementi aggiunti in coda durante una richiesta in corso (' + JSON.stringify(flushedIds) + ')');
  chk(refreshed === 1, 'sb.js flush(): refresh chiamato solo a coda vuota');

  // 5. findSimilarPlay e similarPlayMsg
  const now = Date.parse('2026-12-29T21:00:00.000Z');
  const existing = [
    { id: 'old1', gameId: 'g-wing', date: '2026-12-29', createdAt: '2026-12-29T19:30:00.000Z', players: [{ memberId: 'm1' }, { memberId: 'm2' }] },
    { id: 'rec1', gameId: 'g-wing', date: '2026-12-29', createdAt: '2026-12-29T20:45:00.000Z', players: [{ memberId: 'm1' }, { memberId: 'm2' }, { memberId: 'm3' }] },
    { id: 'gdr1', gameId: null, playKind: 'gdr', gameName: 'D&D 5e', date: '2026-12-29', createdAt: '2026-12-29T20:50:00.000Z', players: [{ memberId: 'm1' }, { memberId: 'm2' }] },
  ];
  const mHit = ctx.findSimilarPlay(existing, { id: 'new1', gameId: 'g-wing', date: '2026-12-29', players: [{ memberId: 'm1' }, { memberId: 'm2' }] }, now);
  chk(mHit && mHit.play.id === 'rec1' && mHit.commonMemberIds.length === 2, 'findSimilarPlay rileva partita simile nell ultima ora con >=2 soci in comune');

  const mOneMem = ctx.findSimilarPlay(existing, { id: 'new2', gameId: 'g-wing', date: '2026-12-29', players: [{ memberId: 'm1' }, { memberId: 'm9' }] }, now);
  chk(mOneMem === null, 'findSimilarPlay non scatta con 1 solo socio in comune');

  const mTooOld = ctx.findSimilarPlay([existing[0]], { id: 'new3', gameId: 'g-wing', date: '2026-12-29', players: [{ memberId: 'm1' }, { memberId: 'm2' }] }, now);
  chk(mTooOld === null, 'findSimilarPlay non scatta oltre 1 ora');

  const mDiffDay = ctx.findSimilarPlay(existing, { id: 'new4', gameId: 'g-wing', date: '2026-12-28', players: [{ memberId: 'm1' }, { memberId: 'm2' }] }, now);
  chk(mDiffDay === null, 'findSimilarPlay non scatta su data diversa');

  const mSameId = ctx.findSimilarPlay(existing, { id: 'rec1', gameId: 'g-wing', date: '2026-12-29', players: [{ memberId: 'm1' }, { memberId: 'm2' }] }, now);
  chk(mSameId === null, 'findSimilarPlay ignora la partita stessa (stesso id)');

  const mGdr = ctx.findSimilarPlay(existing, { id: 'new5', gameId: null, playKind: 'gdr', gameName: 'd&d 5e', date: '2026-12-29', players: [{ memberId: 'm1' }, { memberId: 'm2' }] }, now);
  chk(mGdr && mGdr.play.id === 'gdr1', 'findSimilarPlay funziona anche per GDR/custom (nome case-insensitive + playKind)');

  const msg = ctx.similarPlayMsg(mHit, 'Wingspan', [{ id: 'm1', nome: 'Ignazio', cognome: 'B.' }, { id: 'm2', nome: 'Giulia', cognome: 'R.' }]);
  chk(msg.includes('Wingspan') && msg.includes('oggi') && msg.includes('21:45') && msg.includes('Ignazio B. e Giulia R.') && msg.includes('Vuoi salvarla comunque'),
    'similarPlayMsg formatta messaggio chiaro in ora di Roma');

  console.log('v41.31.2-partite-doppie: ' + ok + '/' + n + ' OK');
  if (ok !== n) process.exit(1);
})().catch(e => { console.error(e); process.exit(1); });
