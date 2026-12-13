// Reminders: what the program offers, keeps and hands the phone app (phone-app/lib/reminders.dart).
//   node tests/check-reminders.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
const text = async app => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
const has = (t, s) => t.toLowerCase().includes(s.toLowerCase()); // headings are drawn in capitals
// The phone app as the program sees it: BSNative always, BSNativeReminders only in a build that can set reminders.
const inApp = (app, rem) => app.page.evaluate(rem => {
  window.__rem = []; window.BSNative = { postMessage() {} };
  if (rem) window.BSNativeReminders = { postMessage: m => window.__rem.push(m) }; else delete window.BSNativeReminders;
}, rem);
const sent = app => app.page.evaluate(() => window.__rem.splice(0));
const state = async app => JSON.parse(await app.ev('window.bsReminders.state()'));

(async () => {
  const app = await open({ equip: 'gym' }, null, { rows: true });
  await app.setDay(3);
  const today = await app.ev('TODAY()');

  // ----- a build without reminders (and a browser): nothing is offered -----
  await inApp(app, false);
  await app.ev("S.done[TODAY()]={imt:1};V={s:'today'};render()");
  assert.ok(!(await app.page.$('#remcard')));
  await app.ev("V={s:'settings'};render()");
  assert.ok(!has(await text(app), 'Core reminder') && !(await app.page.$('[name=remq]')));
  ok('without the reminders channel there is no card and no Settings section');

  // ----- what the app is handed -----
  await inApp(app, true);
  await app.ev("S.done={};V={s:'today'};render()");
  let s = await state(app);
  assert.deepStrictEqual(s, { on: false, core: '07:30', night: '21:30', day: today, started: true, coreDone: false, coreMin: await app.ev('coreMin()') });
  assert.ok(!(await app.page.$('#remcard')), 'not offered before a session is finished');
  ok('the app is handed the choice, two times, the day, whether the core is done and its minutes, and nothing else');

  // ----- offered once, after the first finished session -----
  await app.ev("S.done[TODAY()]={imt:1};render()");
  let t = await text(app);
  assert.ok(has(t, 'Want a reminder?') && has(t, 'Turn on reminders') && has(t, 'Not now'));
  assert.ok(!/snor/i.test(await app.page.innerText('#remcard')));
  await app.page.click('[data-act=remon]');
  assert.deepStrictEqual(await sent(app), ['ask']);
  assert.strictEqual((await state(app)).on, false, 'not on until the iPhone says yes');
  assert.strictEqual(await app.ev('window.bsReminders.granted(true)'), 'ok');
  s = await state(app);
  assert.strictEqual(s.on, true);
  assert.ok(!(await app.page.$('#remcard')));
  ok('the card shows after the first session; Turn on asks the iPhone, and they are on only once it allows them');

  await app.ev("S.done[TODAY()]={imt:1,routine:1}"); assert.strictEqual((await state(app)).coreDone, true);
  await app.ev("S.done[TODAY()]={routine:1}"); assert.strictEqual((await state(app)).coreDone, false);
  ok('the core counts as done when the breathing session and the airway routine are both ticked');

  // ----- Settings: times and off -----
  await app.ev("V={s:'settings'};render()");
  t = await text(app);
  assert.ok(has(t, 'Reminders'));
  await app.ev("document.querySelectorAll('details.hfold').forEach(d=>d.open=true)");
  assert.strictEqual(await app.page.$eval('[name=remq]:checked', e => e.value), 'on');
  await app.page.fill('#remcore', '06:15'); await app.page.fill('#remnight', '22:00');
  await app.page.click('#view .btn[data-act=saveplan]');
  s = await state(app);
  assert.deepStrictEqual([s.on, s.core, s.night], [true, '06:15', '22:00']);
  assert.deepStrictEqual(await sent(app), ['sync']);
  ok('Settings changes the two times and tells the app to set them again');

  await app.ev("V={s:'settings'};render();document.querySelectorAll('details.hfold').forEach(d=>d.open=true)");
  await app.page.check('[name=remq][value=off]');
  await app.page.click('#view .btn[data-act=saveplan]');
  s = await state(app);
  assert.deepStrictEqual([s.on, s.core], [false, '06:15']);
  assert.deepStrictEqual(await sent(app), ['sync']);
  await app.ev("V={s:'today'};render()");
  assert.ok(!(await app.page.$('#remcard')), 'the card is not shown again once answered');
  ok('switching them off keeps the times, tells the app, and the card does not come back');

  // ----- turning on from Settings asks first; a refusal leaves them off -----
  await app.ev("V={s:'settings'};render();document.querySelectorAll('details.hfold').forEach(d=>d.open=true)");
  await app.page.check('[name=remq][value=on]');
  await app.page.click('#view .btn[data-act=saveplan]');
  assert.deepStrictEqual(await sent(app), ['ask']);
  assert.strictEqual((await state(app)).on, false);
  await app.ev('window.bsReminders.granted(false)');
  assert.strictEqual((await state(app)).on, false);
  assert.ok(/Allow them in iPhone Settings/.test(await app.page.innerText('body')));
  ok('turning them on in Settings asks the iPhone; if it refuses they stay off and he is told where to allow them');

  // ----- "Not now" -----
  await app.ev("S.profile.rem=null;S.done[TODAY()]={imt:1};V={s:'today'};render()");
  assert.ok(await app.page.$('#remcard'));
  await app.page.click('[data-act=remno]');
  assert.ok(!(await app.page.$('#remcard')));
  assert.deepStrictEqual(await sent(app), []);
  assert.strictEqual((await state(app)).on, false);
  ok('Not now puts the card away without asking the iPhone');

  // ----- before set-up there is nothing to hand over -----
  assert.strictEqual(await app.ev("(()=>{const p=S.profile;S.profile=null;const r=window.bsReminders.state();S.profile=p;return r})()"), '');
  ok('before set-up the app is handed nothing');

  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('reminders: all checks passed');
})().catch(e => { console.error(e); process.exit(1); });
