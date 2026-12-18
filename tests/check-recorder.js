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
  assert.strictEqual(await app.page.evaluate(() => window.bsRecorder.v), 2);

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

  assert.strictEqual(await app.ev('S.profile.scoreSrc'), 'app'); ok('with no other scores logged, the recorder becomes the score source');

  // in a browser the recorder option is disabled; inside the phone app it is live
  const text = async () => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
  await app.ev("go('log')"); let t = await text(); assert.ok(t.includes('phone app only'));
  assert.strictEqual(await app.page.isVisible('#navs'), false);                         // no Sleep tab in a browser
  assert.strictEqual(await app.page.isDisabled('input[name=nsrc][value=app]'), true);
  await app.ev("go('settings')"); assert.ok((await text()).includes('Only in the Breathe Strong phone app'));
  await app.page.evaluate(() => { window.__msgs = []; window.BSNative = { postMessage: m => /^(widget|live):/.test(m) || window.__msgs.push(m) }; });
  await app.ev("go('settings')"); t = await text(); assert.ok(t.includes('Built into this app') && !/coming/i.test(t.split('Breathe Strong recorder')[1].slice(0, 120)));
  await app.ev("go('log')"); t = await text(); assert.ok(!t.includes('phone app only'));
  assert.strictEqual(await app.page.isDisabled('input[name=nsrc][value=app]'), false);
  // the Sleep tab: only inside the phone app, and it opens the app's sleep screen
  assert.strictEqual(await app.page.isVisible('#navs'), true);
  await app.page.click('#navs'); assert.deepStrictEqual(await app.page.evaluate(() => window.__msgs), ['nights']);
  const tabs = () => app.page.evaluate(() => [...document.querySelectorAll('#nav button')].filter(b => b.offsetParent).map(b => getComputedStyle(b.querySelector('span[data-s]') || b, '::after').content.replace(/"/g, '').replace('none', '') || b.textContent.trim()));
  const fits = () => app.page.evaluate(() => [...document.querySelectorAll('#nav button')].filter(b => b.offsetParent).every(b => b.scrollWidth <= b.clientWidth + 1));
  assert.deepStrictEqual(await app.page.evaluate(() => document.querySelector('#nav').className.includes('seven')), await app.ev('RWON()'));
  if (await app.ev('RWON()')) assert.deepStrictEqual(await tabs(), ['Home', 'Plan', 'Log', 'Sleep', 'Stats', 'Goals', 'Health']);
  for (const w of [320, 390]) { await app.page.setViewportSize({ width: w, height: 780 }); assert.ok(await fits(), 'tab labels fit at ' + w + ' px'); }
  await app.page.setViewportSize({ width: 390, height: 780 });
  ok('inside the phone app the bar gains a Sleep tab, with shorter names so seven tabs fit down to a 320 px screen');
  await app.ev(`V={s:'log',date:'${last}'};render()`); await app.page.click('[data-act=nativenight]');
  assert.deepStrictEqual(await app.page.evaluate(() => window.__msgs), ['nights', 'night:' + last]);
  await app.ev("go('progress')"); assert.ok((await text()).includes('Your recorded nights')); await app.page.click('[data-act=nativenights].item');
  await app.page.evaluate(() => { delete window.BSNative; }); await app.ev("go('progress')"); assert.ok(!(await text()).includes('Your recorded nights'));
  await app.page.evaluate(() => { window.BSNative = { postMessage: m => /^(widget|live):/.test(m) || window.__msgs.push(m) }; });
  ok('inside the phone app, the log and progress screens open the recorded nights and a single night');

  // sent automatically by the app after a night
  const auto = (d, n) => app.page.evaluate(([d, n]) => window.bsRecorder.score(d, n, { auto: true }), [d, n]);
  const d3 = await app.ev('addD(TODAY(),-3)'), d4 = await app.ev('addD(TODAY(),-4)');
  assert.strictEqual(await auto(d3, 17), 'ok'); assert.deepStrictEqual(await app.ev(`[S.nights['${d3}'].src,S.nights['${d3}'].snore]`), ['app', 17]);
  await app.ev(`S.nights['${d4}']={src:'snorelab',snore:55,tags:[]}`);
  assert.strictEqual(await auto(d4, 20), 'kept'); assert.deepStrictEqual(await app.ev(`[S.nights['${d4}'].src,S.nights['${d4}'].snore]`), ['snorelab', 55]);
  assert.strictEqual(await call(app, d4, 20), 'ok'); assert.deepStrictEqual(await app.ev(`[S.nights['${d4}'].src,S.nights['${d4}'].snore]`), ['app', 20]);
  ok('an automatic score fills the night but never replaces one entered from another source; the button still can');

  ok('the recorder option is off in a browser and on inside the phone app, where a button opens it');

  await app.ev("go('log')"); await app.ev("go('progress')"); await app.ev("go('today')");
  assert.deepStrictEqual(app.errors, []); ok('the log, progress and home screens open with a recorder night in the record');
  await app.close();

  const fresh = await open(null, null, { rawState: '' });                    // before set-up there is no profile
  assert.strictEqual(await fresh.page.evaluate(() => window.bsRecorder.score('2026-01-04', 20)), 'no');
  await fresh.close(); ok('before set-up nothing is written');
  console.log('PASS: recorder hand-over');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
