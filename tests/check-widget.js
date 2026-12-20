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
  assert.deepStrictEqual(Object.keys(s).filter(k => k !== 'rank' && k !== 'tier').sort(), [
    'day', 'done', 'firstMinutes', 'firstSession', 'minutes', 'next', 'of', 'started', 'streak', 'tomorrow', 'week',
  ]);
  if (await app.ev('RWON()')) { assert.ok(/^(Iron|Bronze|Silver|Gold|Platinum|Diamond) [1-5]$/.test(s.rank), s.rank); assert.ok(s.tier >= 0 && s.tier <= 5); } else assert.ok(!('rank' in s));
  assert.strictEqual(s.minutes, await app.ev('sesList(TODAY())[0].m'));
  assert.strictEqual(s.tomorrow, await app.ev('addD(TODAY(),1)'));
  assert.strictEqual(s.firstSession, await app.ev('sesList(addD(TODAY(),1))[0].t'));
  assert.strictEqual(s.firstMinutes, await app.ev('sesList(addD(TODAY(),1))[0].m'));
  ok('the widget only receives the plan summary, duration and a dated preview for tomorrow');

  const first = s.next;
  await app.ev("S.done[TODAY()]={imt:true}");
  s = await state();
  assert.strictEqual(s.next, 'Airway routine');
  assert.strictEqual(s.minutes, await app.ev("Math.ceil(airDuration(timedMoves(myMoves(dayPlan(TODAY()).p)))/60)")); assert.ok(s.minutes >= 6 && s.minutes <= 30, 'the routine’s minutes come from its own timer');
  assert.strictEqual(await app.ev("window.bsWidget.open('next')"), 'ok');
  assert.strictEqual(await app.ev('V.s'), 'routine');
  await app.ev("startT(30,()=>{});window.bsWidget.open('session')");
  assert.strictEqual(await app.ev("V.s==='routine' && !!T"), true);
  await app.ev("T=null;go('today')");
  ok('the title opens the current exercise and another tap preserves a running timer');

  await app.ev("S.done[TODAY()]={};S.screen={state:'assess',date:TODAY(),scope:['b']}");
  s = await state();
  assert.strictEqual(s.next, '');
  assert.strictEqual(s.minutes, 0);
  assert.strictEqual(s.firstSession, '');
  assert.strictEqual(await app.ev("window.bsWidget.open('next');V.s"), 'day');
  await app.ev("S.screen=null");
  ok('a held exercise is hidden and a stale tap stays on the session list');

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
  assert.strictEqual(s.minutes, 0);
  assert.strictEqual(await app.ev("window.bsWidget.open('next');V.s"), 'day');
  ok('with all four done there is no next session');

  assert.strictEqual(await app.ev("window.bsWidget.open('session')"), 'ok');
  assert.strictEqual(await app.ev('V.s'), 'day');
  assert.strictEqual(await app.ev("window.bsWidget.open('home')"), 'ok');
  assert.strictEqual(await app.ev('V.s'), 'today');
  ok('View sessions opens today’s sessions and Home returns to the dashboard');
  await app.setDay(-1);
  s = await state();
  assert.strictEqual(s.started, false);
  assert.strictEqual(s.next, '');
  assert.strictEqual(s.minutes, 0);
  assert.strictEqual(await app.ev("S.profile=null;window.bsWidget.state()"), '');
  assert.strictEqual(await app.ev("window.bsWidget.open('next')"), 'no');
  ok('before setup or program start there is no exercise to promote');
  await app.close();
})().catch(e => { console.error(e); process.exit(1); });
