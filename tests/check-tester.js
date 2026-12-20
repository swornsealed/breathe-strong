// Tester mode: try any workout type or daily routine from one copy of the app, saved apart from the user's own training.
//   node tests/check-tester.js            add --shots to save screenshots into tests/shots/
const assert = require('assert'), fs = require('fs'), path = require('path');
const { open } = require('./harness');
const SHOTS = process.argv.includes('--shots') ? path.join(__dirname, 'shots') : null;
if (SHOTS) fs.mkdirSync(SHOTS, { recursive: true });
const ok = m => console.log('  ok  ' + m);
const text = async app => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
const has = (t, s) => assert.ok(t.toLowerCase().includes(s.toLowerCase()), 'expected text: "' + s + '"');
const hasnt = (t, s) => assert.ok(!t.toLowerCase().includes(s.toLowerCase()), 'unexpected text: "' + s + '"');
const shot = async (app, name) => { if (SHOTS) await app.page.screenshot({ path: path.join(SHOTS, name + '.png'), fullPage: true }); };
const PROFILE = `JSON.stringify([S.profile.equip,S.profile.level,S.profile.start,S.profile.trans||null,S.sessions.length,S.checkins.length,Object.keys(S.done).length])`;

(async () => {
  let app = await open({ equip: 'gym', level: { s: 'A', c: 'A' } });
  await app.setDay(9 * 7); await app.ev("V={s:'today'};render()");            // the user's own plan: week 10, gym, Advanced
  let t = await text(app); hasnt(t, 'Tester mode');
  await app.ev("go('tester')"); t = await text(app); hasnt(t, 'Try any workout');
  ok('off by default: no tester entry, and the tester screen cannot be opened');

  const mine = await app.ev(PROFILE);
  await app.ev("TS={eq:'gym',lv:'F',wk:1,x:'A'};go('today')"); t = await text(app); has(t, 'Tester mode');
  await app.page.click('[data-act=go][data-v=tester]'); t = await text(app); has(t, 'Try any workout'); has(t, 'None yet');
  await app.page.click('[data-act=tset][data-v="eq:bw"]'); await app.page.click('[data-act=tset][data-v="lv:S"]');
  await app.page.click('[data-act=tset][data-v="x:B"]'); await app.page.click('[data-act=tset][data-v="wk:6"]');
  assert.deepStrictEqual(await app.ev('TS'), { eq: 'bw', lv: 'S', wk: 6, x: 'B' }); await shot(app, 'tester');
  await app.page.click('[data-act=topen]'); t = await text(app);
  has(t, 'Workout B'); has(t, 'Week 6'); has(t, 'Standard'); has(t, 'Tester mode: Bodyweight only · Standard · week 6 · Workout B'); has(t, 'Slow squat to a chair');
  assert.strictEqual(await app.ev(PROFILE), mine); await shot(app, 'tester-workout');
  ok('picks equipment, level, workout and week, and opens that workout without touching the real profile');

  await app.page.fill('[data-set="0:0:reps"]', '11'); await app.page.fill('[data-set="0:1:reps"]', '9');
  await app.page.click('[data-act=finish]'); t = await text(app); has(t, 'Saved test sessions'); has(t, '11, 9');
  assert.strictEqual(await app.ev(PROFILE), mine);
  assert.deepStrictEqual(await app.ev('S.tests.map(x=>[x.eq,x.lv,x.wk,x.type,x.ex[0].sets[0].reps])'), [['bw', 'S', 6, 'WB', '11']]);
  ok('a finished test session is saved with its type, reps and weights, apart from the training record');

  await app.page.click('[data-act=tset][data-v="eq:gym"]'); await app.page.click('[data-act=tset][data-v="lv:A"]');
  for (let k = 0; k < 4; k++) await app.page.click('[aria-label="Later week"]');                 // week 6 to week 10 on the stepper
  assert.strictEqual(await app.ev('TS.wk'), 10);
  await app.page.click('[data-act=topen]'); t = await text(app); has(t, 'Bench press or weighted push-up'); hasnt(t, 'Last time:');
  await app.page.fill('[data-set="0:0:kg"]', '60'); await app.page.fill('[data-set="0:0:reps"]', '5');
  await app.page.click('[data-act=finish]');
  await app.page.click('[data-act=topen]'); t = await text(app); has(t, 'Last time: 60 kg × 5');
  await app.ev("go('tester')"); await app.page.click('[data-act=tset][data-v="eq:bw"]'); await app.page.click('[data-act=tset][data-v="lv:S"]'); await app.page.click('[data-act=tset][data-v="wk:6"]');
  await app.page.click('[data-act=topen]'); t = await text(app); has(t, 'Last time: 9 reps'); hasnt(t, '60 kg');
  ok('each equipment type remembers its own last reps and weight');

  // the user's own workout is unaffected, and has none of the test history
  await app.ev("W=null;go('workout',{x:'B'})"); t = await text(app); has(t, 'Week 10'); has(t, 'Advanced'); hasnt(t, 'Tester mode:'); hasnt(t, 'Last time:');
  ok('the real workout is still the real one, with no test history in it');

  // Foundation in tester mode is asked to check in, and that check-in stays out of the real record
  await app.ev("go('tester')"); await app.page.click('[data-act=tset][data-v="lv:F"]'); await app.page.click('[data-act=topen]');
  t = await text(app); has(t, 'Before you start'); hasnt(t, 'Skip the check-in');
  await app.page.click('[data-act=cifeel][data-v=good]'); await app.page.click('[data-act=ciarea][data-v=knee]'); await app.page.click('[data-act=cisev][data-v="knee:2"]');
  await app.page.click('[data-act=cigo]'); t = await text(app); has(t, 'Tester mode: Bodyweight only · Foundation'); has(t, 'for your knee today');
  assert.deepStrictEqual(await app.ev("[S.checkins.length,S.checkins[0].test,ciRecent(28).length,ciRepeat().length]"), [1, true, 0, 0]);
  await app.ev("go('report')"); hasnt(await app.page.inputValue('#copytext'), 'Pre-session check-ins');
  ok('a Foundation test asks for the check-in, applies it, and keeps it out of the clinician summary');

  // every type opens cleanly
  const sweep = await app.ev(`(()=>{const bad=[];Object.keys(EQUIP).forEach(eq=>['F','S','A'].forEach(lv=>['A','B'].forEach(x=>[1,3,6,14,26,27,44,52].forEach(wk=>{
    TS={eq,lv,wk,x};W=null;V={s:'workout',x,test:1};try{const h=tWrap(workout);if(!W.ex.length||W.ex.some(e=>!e.n||!e.sc)||/undefined|NaN/.test(h.replace(/data:image[^"]+/g,'')))bad.push([eq,lv,x,wk].join())}catch(err){bad.push([eq,lv,x,wk,err.message].join())}}))));W=null;return bad})()`);
  assert.deepStrictEqual(sweep, []); assert.strictEqual(await app.ev(PROFILE.replace('S.checkins.length', '0')), mine);   // the one test check-in aside
  ok('all 192 combinations of equipment, level, workout and sample weeks open cleanly and leave the profile as it was');

  await app.ev("TS={eq:'gym',lv:'A',wk:10,x:'B'};go('tester')"); await app.page.click('[data-act=tdel][data-v="0"]');
  assert.strictEqual(await app.ev('S.tests.length'), 1); ok('a test session can be deleted');

  // ----- daily routines: opened at the tester's week, never saved to the user's own day
  const OWN = `JSON.stringify([S.done,S.imtLevel,S.imtEasy,S.pm||null,S.profile,S.sessions.length,S.rw?S.rw.wk:null])`;
  await app.ev("TS={eq:'gym',lv:'A',wk:1,x:'A'};go('tester')"); t = await text(app); has(t, 'Daily routines'); has(t, 'Airway routine'); has(t, 'Evening wind-down');
  const own = await app.ev(OWN), n0 = await app.ev('S.tests.length'), counted = await app.ev('cTotal()');
  await app.page.click('[data-act=topend][data-v=routine]'); t = await text(app); has(t, 'Tester mode: Airway routine · week 1'); has(t, 'Nothing here is saved to your own record');
  const wk1 = await app.ev('JSON.stringify(rMoves().map(m=>m.reps))');
  await app.ev("TS.wk=6;render()"); const wk6 = await app.ev('JSON.stringify(rMoves().map(m=>m.reps))'); t = await text(app); has(t, 'week 6');
  assert.notStrictEqual(wk1, wk6, 'the airway routine steps up at week 6');
  assert.strictEqual(wk6, await app.ev("JSON.stringify(timedMoves(myMoves('S')).map(m=>m.reps))")); assert.strictEqual(wk1, await app.ev("JSON.stringify(timedMoves(myMoves('F')).map(m=>m.reps))"));
  await app.ev("R.ph='done';render()"); await app.page.click('[data-act=rdone]'); t = await text(app); has(t, 'Saved test sessions'); has(t, 'Airway routine · week 6');
  assert.deepStrictEqual(await app.ev('(x=>[x.kind,x.wk,x.type,x.eq===undefined])(S.tests[S.tests.length-1])'), ['Airway routine', 6, 'D', true]);
  assert.strictEqual(await app.ev(OWN), own);
  ok('the airway routine opens at the chosen week (20 reps in week 1, 40 from week 6) and saves a test session, not the day');

  await app.ev("TS.wk=1;V.test=1;V.s='imt';1"); assert.strictEqual(await app.ev('emstSets()'), 3);
  await app.ev("TS.wk=3;1"); assert.strictEqual(await app.ev('emstSets()'), 5); await app.ev("go('tester')");
  await app.page.click('[data-act=topend][data-v=imt]'); t = await text(app); has(t, 'Tester mode: Breathing trainer · week 3');
  const il = await app.ev('S.imtLevel'); await app.page.click('[data-act=lvl][data-v="1"]'); assert.strictEqual(await app.ev('S.imtLevel'), il);
  await app.ev("I.ph='ask';render()"); await app.page.click('[data-act=imtans][data-v="1"]'); t = await text(app); has(t, 'Breathing trainer · week 3'); has(t, '25 out');
  assert.strictEqual(await app.ev(OWN), own);
  await app.page.click('[data-act=tset][data-v="imt:no"]'); await app.page.click('[data-act=topend][data-v=imt]'); t = await text(app); has(t, 'Breathing session, no trainer'); has(t, 'no trainer yet');
  await app.page.click('[aria-label=Close]'); t = await text(app); has(t, 'Try any workout'); assert.strictEqual(await app.ev(OWN), own);
  ok('the breathing session follows the week (3 sets out, then 5) and the trainer choice; the user’s trainer level and easy-count are untouched');

  await app.page.click('[data-act=topend][data-v=evening]'); t = await text(app); has(t, 'Tester mode: Evening wind-down');
  await app.page.click('[data-act=evtick]'); assert.strictEqual(await app.page.getAttribute('[data-act=evtick]', 'aria-pressed'), 'true');
  await app.page.fill('#neckpm', '41'); await app.page.click('[data-act=evdone]'); t = await text(app); has(t, 'Evening wind-down · week 3'); has(t, '1 ticked');
  await app.page.click('[data-act=topend][data-v=sing]'); t = await text(app); has(t, 'Tester mode: Singing session');
  await app.ev("G.ph='done';render()"); await app.page.click('[data-act=sdone]'); t = await text(app); has(t, 'Singing session · week 3');
  assert.strictEqual(await app.ev(OWN), own); assert.strictEqual(await app.ev('S.tests.length'), n0 + 4); assert.strictEqual(await app.ev('cTotal()'), counted);
  has(await app.ev('tText()'), 'Airway routine · week 6');
  ok('the evening wind-down and the singing session save test sessions only: no ticks, no neck measure, no counted day');

  await app.ev("go('routine')"); t = await text(app); hasnt(t, 'Tester mode'); await app.ev("R.ph='done';render()"); await app.page.check('#airmanual'); await app.page.click('[data-act=rdone]');
  assert.strictEqual(await app.ev('!!(S.done[TODAY()]||{}).routine'), true); assert.strictEqual(await app.ev('S.tests.length'), n0 + 4);
  ok('opened the normal way, the routine still saves to the user’s own day');
  assert.deepStrictEqual(app.errors, []); await app.close();
  console.log('PASS: tester mode');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
