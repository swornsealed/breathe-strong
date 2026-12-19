// Missed sessions: a main session that was not done can be picked and done on a later day, including a rest day.
//   node tests/check-missed.js            add --shots to save screenshots into tests/shots/
const assert = require('assert'), fs = require('fs'), path = require('path');
const { open } = require('./harness');
const SHOTS = process.argv.includes('--shots') ? path.join(__dirname, 'shots') : null;
if (SHOTS) fs.mkdirSync(SHOTS, { recursive: true });
const ok = m => console.log('  ok  ' + m);
const text = async app => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
const has = (t, s) => assert.ok(t.toLowerCase().includes(s.toLowerCase()), 'expected text: "' + s + '"');
const hasnt = (t, s) => assert.ok(!t.toLowerCase().includes(s.toLowerCase()), 'unexpected text: "' + s + '"');
const shot = async (app, name) => { if (SHOTS) await app.page.screenshot({ path: path.join(SHOTS, name + '.png'), fullPage: true }); };
// The program starts on a Monday. Day 0 Mon workout A, 1 Tue cardio, 2 Wed workout B, 3 Thu cardio, 4 Fri workout A, 5 Sat long session, 6 Sun rest.
const D = n => `addD(S.profile.start,${n})`;
const missed = app => app.ev(`JSON.stringify(missed().map(c=>[dayIdx(c.k),c.m.k,c.m.x||'']))`);

(async () => {
  let app = await open({ level: { s: 'S', c: 'S' } });
  await app.ev(`for(let n=0;n<=3;n++)S.done[${D('n')}]={imt:true,routine:true,main:true};1`);          // Mon to Thu done; Fri and Sat missed
  await app.setDay(6); await app.ev("go('today')");
  assert.strictEqual(await app.ev('dayPlan(TODAY()).m.k'), 'rest'); assert.strictEqual(await app.ev('S.mu===undefined'), true);
  assert.strictEqual(await missed(app), JSON.stringify([[5, 'z2long', ''], [4, 'w', 'A']]));
  let t = await text(app); has(t, 'Missed a session?'); has(t, '2 from the last six days'); has(t, 'on your rest day');
  await app.ev("go('day')"); t = await text(app); has(t, 'Missed a session?'); has(t, 'Rest + mobility'); await shot(app, 'missed-rest-day');
  ok('on a rest day, Home and Today offer the main sessions missed in the last six days, newest first');

  await app.page.click('[data-act=go][data-v=missed]'); t = await text(app);
  for (const s of ['Pick one to do today, on your rest day', 'never do two to catch up', 'Workout A', 'Long easy session', 'Planned for Fri', 'Planned for Sat']) has(t, s);
  await shot(app, 'missed-pick');
  await app.page.click(`[data-act=mupick][data-v="${await app.ev(D(4))}"]`); t = await text(app);
  assert.strictEqual(await app.ev(`S.mu[TODAY()]===${D(4)}`), true);
  assert.deepStrictEqual(await app.ev('(d=>[d.m.k,d.m.x,dayIdx(d.mu)])(dayPlan(TODAY()))'), ['w', 'A', 4]);
  assert.deepStrictEqual(await app.ev('(d=>[d.m.k,d.mu===undefined])(dayPlan0(TODAY()))'), ['rest', true]);
  has(t, 'missed session from Fri'); has(t, 'Workout A'); hasnt(t, 'Rest + mobility'); await shot(app, 'missed-set-for-today');
  ok('picking Friday’s workout makes it today’s main session; the plan underneath is unchanged');

  await app.page.click('[data-act=main]'); t = await text(app); has(t, 'Workout A');
  await app.page.click('[data-act=finish]'); t = await text(app);
  assert.deepStrictEqual(await app.ev('(x=>[x.type,x.date===TODAY()])(S.sessions[S.sessions.length-1])'), ['WA', true]);
  assert.strictEqual(await app.ev('!!S.done[TODAY()].main'), true); assert.strictEqual(await app.ev(`!!(S.done[${D(4)}]||{}).main`), false);
  assert.strictEqual(await app.ev(`muDone(${D(4)})`), true); assert.strictEqual(await app.ev(`muDone(${D(5)})`), false);
  has(t, 'and it is done'); hasnt(t, 'Missed a session?');
  assert.deepStrictEqual(await app.ev(`wkM(${D(0)}).L[2].slice(1)`), [5, 6]);
  ok('the workout opens and saves under today; Friday counts as made up, and the weekly mission counts five of six');

  await app.ev("go('missed')"); t = await text(app); has(t, 'Today’s main session is done');
  assert.strictEqual(await app.page.$('[data-act=mupick]'), null);
  await app.ev(`document.body.insertAdjacentHTML('beforeend','<button id="x1" data-act="mupick" data-v="'+${D(5)}+'"></button>');1`); await app.page.click('#x1', { force: true });
  assert.strictEqual(await app.ev(`S.mu[TODAY()]===${D(4)}`), true);
  ok('one main session a day: once it is done, nothing more can be picked');

  // ----- next day: a planned workout day, with Saturday still missed
  await app.setDay(7); await app.ev("go('day')"); t = await text(app);
  assert.strictEqual(await missed(app), JSON.stringify([[5, 'z2long', '']])); has(t, 'in place of today’s'); has(t, 'Workout B');
  await app.ev("go('missed')"); t = await text(app); has(t, 'in place of Workout B'); has(t, 'Today’s own session then joins this list');
  await app.page.click('[data-act=mupick]'); t = await text(app); has(t, 'missed session from Sat'); has(t, 'Long easy session');
  assert.strictEqual(await app.ev('dayPlan(TODAY()).m.k'), 'z2long');
  await app.ev("go('missed')"); await app.page.click('[data-act=muundo]'); t = await text(app);
  assert.strictEqual(await app.ev('S.mu[TODAY()]===undefined'), true); assert.strictEqual(await app.ev('dayPlan(TODAY()).m.x'), 'B'); has(t, 'Missed a session?');
  ok('on a training day the missed session replaces today’s own, and the choice can be undone');

  await app.page.click('[data-act=go][data-v=missed]'); await app.page.click('[data-act=mupick]');
  await app.page.click('[data-act=main]'); await app.page.click('[data-act=cdone]');
  assert.deepStrictEqual(await app.ev('(x=>[x.type,x.date===TODAY()])(S.sessions[S.sessions.length-1])'), ['z2long', true]);
  await app.setDay(8); await app.ev("go('day')");
  assert.strictEqual(await missed(app), JSON.stringify([[7, 'w', 'B']]));
  ok('today’s own session, once replaced, shows as missed the next day');

  // ----- limits
  await app.setDay(20); await app.ev("go('day')");
  assert.deepStrictEqual(JSON.parse(await missed(app)).map(x => x[0]), [19, 18, 17, 16, 15, 14].filter(n => n % 7 !== 6));
  await app.ev(`S.screen={date:${D(0)},a:{joint:'yes'},yes:['joint'],state:'assess',scope:['s']};go('day')`);
  assert.ok(JSON.parse(await missed(app)).every(x => x[1] !== 'w'), 'strength on hold: no missed workouts offered');
  await app.ev("S.screen=null;1"); await app.setDay(-2); await app.ev("go('today')"); assert.strictEqual(await missed(app), '[]'); t = await text(app); hasnt(t, 'Missed a session?');
  ok('only the last six days are offered, never a rest day, never a session on hold, and nothing before the program starts');

  for (const s of ['today', 'day', 'missed', 'plan']) { await app.setDay(20); await app.ev(`go('${s}')`); const h = await app.page.innerHTML('#view'); assert.ok(!/undefined|NaN/.test(h.replace(/data:image[^"]+/g, '')), s + ' screen has a broken value'); }
  assert.deepStrictEqual(app.errors, []); await app.close();
  console.log('PASS: missed sessions');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
