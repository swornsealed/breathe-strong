// The iPhone extras: what the program tells the phone app for the Lock Screen and Dynamic Island (Live Activity) and
// the Home Screen widgets. Run from the repository root:  node tests/check-live.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
(async () => {
  const app = await open({ equip: 'gym', level: { s: 'S', c: 'S' } }, null, { rows: true });
  await app.page.evaluate(() => { window.__sent = []; window.BSNative = { postMessage: m => window.__sent.push(m) }; });
  await app.setDay(9 * 7 + 1);
  const sent = () => app.page.evaluate(() => window.__sent.splice(0));
  const wait = () => app.page.waitForTimeout(60);

  await app.ev("S.nights[addD(TODAY(),-1)]={snore:18,src:'app'};S.done[TODAY()]={imt:1};save();V={s:'today'};render()"); await wait();
  let m = await sent(); const w = m.filter(x => x.startsWith('widget:'));
  assert.strictEqual(w.length, 1, m.join('\n'));
  const d = JSON.parse(w[0].slice(7));
  assert.strictEqual(d.done, 1); assert.strictEqual(d.total, 4); assert.strictEqual(d.last, 18); assert.strictEqual(d.band, 'Moderate snoring');
  assert.strictEqual(d.nights.length, 7); assert.strictEqual(d.nights[6], 18); assert.ok(/^Iron \d/.test(d.rank)); assert.ok(d.left > 0 && d.next);
  assert.deepStrictEqual(d.items.map(x => x.k), ['imt', 'routine', 'main', 'evening']); assert.strictEqual(d.week.length, 7); assert.strictEqual(d.weekNo, 10);
  ok('Home sends the widgets today’s sessions, last night, seven nights, the week and the rank');

  await app.ev("render()"); await wait(); assert.deepStrictEqual(await sent(), []);
  ok('nothing is sent again while nothing has changed');

  await app.ev("R=null;go('routine')"); await wait();
  m = await sent(); let live = m.filter(x => x.startsWith('live:routine:')).map(x => JSON.parse(x.slice(13)));
  assert.strictEqual(live.length, 1); assert.strictEqual(live[0].move, 'Tongue press'); assert.strictEqual(live[0].index, 1); assert.strictEqual(live[0].phase, 'Ready');
  const now = await app.page.evaluate(() => Date.now()); assert.ok(live[0].endsAt > now + 5 * 60e3 && live[0].endsAt < now + 40 * 60e3, 'the routine has minutes left');
  await app.page.click('[data-act=rgo]'); await wait();
  live = (await sent()).filter(x => x.startsWith('live:routine:')).map(x => JSON.parse(x.slice(13)));
  assert.ok(live.length >= 1 && live[live.length - 1].phase !== 'Ready');
  await app.page.click('[data-act=rnext]'); await wait();
  live = (await sent()).filter(x => x.startsWith('live:routine:')).map(x => JSON.parse(x.slice(13)));
  assert.strictEqual(live[live.length - 1].index, 2);
  ok('the routine starts a Live Activity with the move, its number, the phase and the time left, and updates it');

  await app.ev("go('day')"); await wait();
  assert.ok((await sent()).includes('live:end'));
  ok('leaving the routine ends the Live Activity');

  await app.page.evaluate(() => { delete window.BSNative; window.__sent = []; });
  await app.ev("R=null;go('routine')"); await wait(); await app.ev("go('today')"); await wait();
  assert.deepStrictEqual(await app.page.evaluate(() => window.__sent), []);
  assert.deepStrictEqual(app.errors, []);
  ok('a browser sends nothing');
  console.log('live: all checks passed');
  await app.close();
})().catch(e => { console.error(e); process.exit(1); });
