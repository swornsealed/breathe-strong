// The installed phone app's sleep recorder hands a night's score to the log through window.bsRecorder.
//   node tests/check-recorder.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
const call = (app, d, n) => app.page.evaluate(([d, n]) => window.bsRecorder.score(d, n), [d, n]);

(async () => {
  const app = await open({ equip: 'gym' });
  await app.setDay(9 * 7); await app.ev("V={s:'today'};render()");
  const today = await app.ev('TODAY()'), last = await app.ev('addD(TODAY(),-1)');
  assert.strictEqual(await app.page.evaluate(() => window.bsRecorder.v), 1);

  assert.strictEqual(await call(app, last, 23.4), 'ok');
  assert.deepStrictEqual(await app.ev(`(n=>[n.src,n.snore,n.tags])(S.nights['${last}'])`), ['app', 23, []]);
  assert.ok((await app.ev('localStorage.getItem(LKEY)')).includes('"src":"app"'));
  ok('a score from the recorder is saved for that night, with the recorder as its source');

  await app.ev(`S.nights['${last}']=Object.assign(S.nights['${last}'],{tired:3,tags:['Drinks'],hr:58})`);
  assert.strictEqual(await call(app, last, 31), 'ok');
  assert.deepStrictEqual(await app.ev(`(n=>[n.src,n.snore,n.tired,n.tags,n.hr])(S.nights['${last}'])`), ['app', 31, 3, ['Drinks'], 58]);
  ok('anything already logged for the night is kept');

  const before = await app.ev('JSON.stringify(S.nights)');
  for (const [d, n] of [['not-a-date', 20], [last, -1], [last, 101], [last, '20'], [last, NaN], [await app.ev('addD(TODAY(),1)'), 20]])
    assert.strictEqual(await call(app, d, n), 'no');
  assert.strictEqual(await app.ev('JSON.stringify(S.nights)'), before);
  assert.strictEqual(await call(app, today, 0), 'ok');
  ok('bad dates, future nights and out-of-range scores are refused and change nothing');

  await app.ev("go('log')"); await app.ev("go('progress')"); await app.ev("go('today')");
  assert.deepStrictEqual(app.errors, []); ok('the log, progress and home screens open with a recorder night in the record');
  await app.close();

  const fresh = await open(null, null, { rawState: '' });                    // before set-up there is no profile
  assert.strictEqual(await fresh.page.evaluate(() => window.bsRecorder.score('2026-01-04', 20)), 'no');
  await fresh.close(); ok('before set-up nothing is written');
  console.log('PASS: recorder hand-over');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
