// The rest chime in a workout: one note when the rest ends, scheduled on the audio clock so it does not wait on a timer.
// What a phone does with the sound (mixing with other apps, earphones, the ring switch) cannot be tested here.
//   node tests/check-chime.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
const near = (a, b, tol, msg) => assert.ok(Math.abs(a - b) <= tol, msg + ': ' + a + ' vs ' + b);
// Count every chime and every plain beep, and keep the originals working.
const SPY = `window.__ch=[];window.__bp=0;const _c=chimeAt,_b=beep;chimeAt=function(w){__ch.push(w||0);return _c(w)};beep=function(){__bp++};1`;
const tick = (app, ms) => app.page.evaluate(n => { window.__bsNow += n; }, ms).then(() => app.page.waitForTimeout(450));   // the page clock stands still unless moved

(async () => {
  const app = await open({ level: { s: 'S', c: 'S' } }); await app.ev(SPY);
  await app.ev("W=null;go('workout',{x:'A'})");
  assert.ok((await app.page.innerText('#view')).includes('one chime when the rest ends'));
  await app.page.click('[data-act=rest][data-v="90"]');
  let r = await app.ev('({n:REST.nodes.length,at:REST.at-ac.currentTime,end:REST.end-Date.now(),state:ac.state,calls:__ch.length})');
  assert.strictEqual(r.n, 3); assert.strictEqual(r.state, 'running'); assert.strictEqual(r.calls, 1); near(r.at, 90, 1, 'audio-clock time'); assert.strictEqual(r.end, 90000);
  ok('tapping Rest 90 s schedules one chime 90 seconds ahead on the audio clock');

  await app.page.click('[data-act=rest][data-v="180"]');
  r = await app.ev('({at:REST.at-ac.currentTime,calls:__ch.length})'); near(r.at, 180, 1, 'restarted'); assert.strictEqual(r.calls, 2);
  await tick(app, 181000);
  assert.strictEqual(await app.page.innerText('[data-tmr]'), 'Go'); assert.strictEqual(await app.ev('REST'), null);
  assert.strictEqual(await app.ev('__ch.length'), 2); assert.strictEqual(await app.ev('__bp'), 0);
  ok('restarting replaces the earlier chime, and when the rest ends nothing else sounds: one chime, not two');

  // back on screen after the page was suspended: the audio clock fell behind the wall clock
  await app.page.click('[data-act=rest][data-v="90"]'); let n = await app.ev('__ch.length');
  await app.ev('REST.at=ac.currentTime+60;REST.end=Date.now()+30000;restResume();1');
  r = await app.ev('({at:REST.at-ac.currentTime,calls:__ch.length})'); near(r.at, 30, 1, 'moved to the true end'); assert.strictEqual(r.calls, n + 1);
  ok('if the page was suspended mid-rest, the chime is moved to the moment the rest really ends');
  await app.ev('REST.at=ac.currentTime+60;REST.end=Date.now()-5000;restResume();1');
  assert.strictEqual(await app.ev('__ch[__ch.length-1]'), 0); assert.strictEqual(await app.ev('__ch.length'), n + 2);
  await tick(app, 91000); assert.strictEqual(await app.ev('__ch.length'), n + 2); assert.strictEqual(await app.ev('REST'), null);
  ok('if the rest ended while he was away, it chimes once as soon as he is back');
  await app.page.click('[data-act=rest][data-v="90"]'); n = await app.ev('__ch.length');
  await app.ev('REST.at=ac.currentTime-3;REST.end=Date.now()-3000;restResume();1'); assert.strictEqual(await app.ev('__ch.length'), n);
  ok('a chime that has already sounded is not repeated');

  await app.page.click('[data-act=rest][data-v="90"]'); await app.ev("go('day')"); assert.strictEqual(await app.ev('REST'), null);
  ok('leaving the workout cancels a chime that is still waiting');

  await app.ev("W=null;go('workout',{x:'A'})"); await app.ev('const _u=unlock;window.__u=_u;unlock=function(){};ac=null;1');   // no audio available when the rest starts
  await app.page.click('[data-act=rest][data-v="90"]'); n = await app.ev('__ch.length'); assert.strictEqual(await app.ev('REST.nodes'), null);
  await app.ev('unlock=__u;1'); await tick(app, 91000); assert.strictEqual(await app.ev('__ch.length'), n + 1); assert.strictEqual(await app.ev('__bp'), 0);
  ok('if the chime could not be scheduled, it is played when the timer ends instead');

  assert.deepStrictEqual(app.errors, []); await app.close();
  console.log('PASS: rest chime');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
