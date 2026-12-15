// Sessions finished on the Garmin watch app are ticked off in the program.
//   node tests/check-watchlink.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);

(async () => {
  const app = await open({}, null, { rows: true });
  await app.setDay(20);
  const t = await app.ev('TODAY()');

  assert.deepStrictEqual(await app.ev("wlApply([{s:'imt',d:TODAY()}])"), []);
  assert.ok(!(await app.ev('(S.done[TODAY()]||{}).imt')));
  ok('with no watch linked, a note is ignored');

  await app.ev("S.wl={k:'x'.repeat(24),on:false}");
  assert.deepStrictEqual(await app.ev("wlApply([{s:'hello'}])"), []);
  assert.strictEqual(await app.ev('S.wl.on'), true);
  ok('the watch saying hello marks it linked and ticks nothing');

  assert.deepStrictEqual(await app.ev("wlApply([{s:'imt',d:TODAY()},{s:'routine',d:addD(TODAY(),-1)}])"), ['Breathing trainer', 'Airway routine']);
  assert.strictEqual(await app.ev('S.done[TODAY()].imt'), true);
  assert.strictEqual(await app.ev('S.done[addD(TODAY(),-1)].routine'), true);
  assert.deepStrictEqual(await app.ev("wlApply([{s:'imt',d:TODAY()}])"), []);
  ok('breathing and airway are ticked on the day the watch gives, once');

  assert.deepStrictEqual(await app.ev("wlApply([{s:'sing',d:addD(TODAY(),-2)}])"), ['Humming']);
  assert.deepStrictEqual(await app.ev("[S.done[addD(TODAY(),-2)].sing,S.done[addD(TODAY(),-2)].routine]"), [true, true]);
  ok('humming counts as that day’s routine, as it does on the phone');

  const before = await app.ev('JSON.stringify(S.done)');
  await app.ev("wlApply([{s:'main',d:TODAY()},{s:'imt',d:addD(TODAY(),1)},{s:'imt',d:addD(TODAY(),-8)},{s:'imt',d:'yesterday'},{s:'imt'},null,{s:5,d:TODAY()},{s:'__proto__',d:TODAY()}])");
  assert.strictEqual(await app.ev('JSON.stringify(S.done)'), before);
  ok('anything else is ignored: other sessions, future days, days over a week old, bad dates');

  await app.ev("go('watch')");
  const txt = (await app.page.innerText('#view')).replace(/\s+/g, ' ');
  assert.ok(/GARMIN WATCH APP/i.test(txt) && /Linked\./.test(txt) && /Unlink this watch/i.test(txt));
  ok('linked, the Watch screen says so and offers Unlink');
  await app.ev('S.wl=null;render()');
  const t2 = (await app.page.innerText('#view')).replace(/\s+/g, ' ');
  assert.ok(/Sign in to link a watch/.test(t2) && !/Link my Garmin/i.test(t2));
  ok('signed out, the card asks him to sign in and offers no code');
  await app.ev("go('settings')");
  await app.page.click('summary:has-text("Watch and data")').catch(() => {});
  await app.page.click('[data-act="wlgo"]');
  assert.strictEqual(await app.ev('V.s'), 'watch');
  await app.page.waitForTimeout(150);
  assert.ok(await app.page.evaluate(() => { const r = document.querySelector('#wlc').getBoundingClientRect(); return r.top >= 0 && r.top < innerHeight - 100; }));
  ok('Settings has its own Garmin watch app row, which opens the Watch screen at the link card');
  await app.close();
  console.log('watchlink: all passed (' + t + ')');
})().catch(e => { console.error(e); process.exit(1); });
