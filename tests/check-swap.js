// Cheek press is done one cheek at a time: halfway through the reps the timer stops and says to swap sides.
const assert = require('assert');
const { open } = require('./harness');
(async () => {
  const app = await open({}, null, { rows: true });
  await app.ev("go('routine');R={i:rMoves().findIndex(m=>m.k==='cheek'),rep:1,ph:'ready'};render()");
  const reps = await app.ev('rMoves()[R.i].reps'), half = Math.floor(reps / 2);
  await app.ev(`R.rep=${half - 1};R.ph='hold';rStepEnd('hold')`);
  // a one-second rest after each pull (owner, Dec 2026); the halfway pause stands in for the rest there
  assert.strictEqual(await app.ev('R.ph'), 'rest'); assert.strictEqual(await app.ev('T.tot'), 1);
  await app.ev("rStepEnd('rest')");
  assert.strictEqual(await app.ev('R.ph'), 'hold'); assert.strictEqual(await app.ev('R.rep'), half);
  await app.ev("rStepEnd('hold')");
  assert.strictEqual(await app.ev('R.ph'), 'swap'); assert.strictEqual(await app.ev('T.tot'), 6);
  const t = await app.page.innerText('#view');
  assert.ok(/Swap sides/.test(t) && /other cheek/.test(t), t);
  await app.ev("rStepEnd('swap')");
  assert.strictEqual(await app.ev('R.ph'), 'hold'); assert.strictEqual(await app.ev('R.rep'), half + 1);
  await app.ev(`R.rep=${reps};rStepEnd('hold')`);
  assert.notStrictEqual(await app.ev('R.ph'), 'swap');
  // a two-sided move never stops to swap
  await app.ev("R={i:0,rep:Math.floor(rMoves()[0].reps/2),ph:'hold'};rStepEnd('hold')");
  assert.notStrictEqual(await app.ev('R.ph'), 'swap');
  console.log('swap sides: all checks passed'); await app.close();
})().catch(e => { console.error(e); process.exit(1); });
