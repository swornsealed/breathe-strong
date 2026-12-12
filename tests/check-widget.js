// What the program hands the phone app for its lock screen and home screen widgets.
//   node tests/check-widget.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);

(async () => {
  const app = await open({}, null, { rows: true });
  await app.setDay(13 * 7 + 2);
  const state = async () => JSON.parse(await app.ev('window.bsWidget.state()'));

  let s = await state();
  assert.strictEqual(s.day, await app.ev('TODAY()'));
  assert.strictEqual(s.week, 14);
  assert.strictEqual(s.started, true);
  assert.strictEqual(s.done, 0);
  assert.strictEqual(s.of, 4);
  assert.ok(s.next.length > 0);
  assert.deepStrictEqual(Object.keys(s).sort(), ['day', 'done', 'next', 'of', 'started', 'streak', 'week']);
  ok('it gives the day, week, sessions done out of four, the next session and the streak, and nothing else');

  const first = s.next;
  await app.ev("S.done[TODAY()]={imt:true,routine:true};S.done[addD(TODAY(),-1)]={main:true};S.done[addD(TODAY(),-2)]={evening:true}");
  s = await state();
  assert.strictEqual(s.done, 2);
  assert.notStrictEqual(s.next, first);
  assert.strictEqual(s.streak, 3);
  ok('sessions ticked today count, the next one moves on, and the streak counts back over days with a session');

  await app.ev("S.done[TODAY()]={imt:true,routine:true,main:true,evening:true}");
  s = await state();
  assert.strictEqual(s.done, 4);
  assert.strictEqual(s.next, '');
  ok('with all four done there is no next session');

  assert.strictEqual(await app.ev("window.bsWidget.open('session')"), 'ok');
  assert.strictEqual(await app.ev('V.s'), 'day');
  assert.strictEqual(await app.ev("window.bsWidget.open('home')"), 'ok');
  assert.strictEqual(await app.ev('V.s'), 'today');
  ok('the widget’s Start session button opens today’s sessions');
  await app.close();
})().catch(e => { console.error(e); process.exit(1); });
