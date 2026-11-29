// Pre-session check-in and exercise alternatives.
//   node tests/check-checkin.js            add --shots to save screenshots into tests/shots/
// 1. The alternatives library is complete and every automatic swap points at a real entry.
// 2. Foundation is asked to check in before a session; Standard and Advanced are offered it.
// 3. Niggle keeps the exercise, sore swaps it, painful leaves it out; tired drops a set.
// 4. Manual alternatives on any exercise, and back again.
// 5. Cardio advice, the airway-routine neck note, repeat reports, the step-up note, the clinician summary.
// 6. With no check-in the workout is exactly what it was, and older saved data gains an empty list.
const assert = require('assert'), fs = require('fs'), path = require('path');
const { open } = require('./harness');
const SHOTS = process.argv.includes('--shots') ? path.join(__dirname, 'shots') : null;
if (SHOTS) fs.mkdirSync(SHOTS, { recursive: true });
const ok = m => console.log('  ok  ' + m);
const text = async app => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
const has = (t, s) => assert.ok(t.toLowerCase().includes(s.toLowerCase()), 'expected text: "' + s + '"');
const hasnt = (t, s) => assert.ok(!t.toLowerCase().includes(s.toLowerCase()), 'unexpected text: "' + s + '"');
const shot = async (app, name) => { if (SHOTS) await app.page.screenshot({ path: path.join(SHOTS, name + '.png'), fullPage: true }); };
const at = async (app, n) => { await app.setDay(n); await app.ev("V={s:'today'};W=null;N=null;render()"); };
const names = app => app.ev('W.ex.map(e=>e.n)');
// record a check-in through the screen
const checkin = async (app, kind, feel, sore) => {
  await app.ev(`V={s:'checkin',kind:'${kind}',ci:{feel:null,sore:{}}};render()`);   // start blank, not pre-filled from an earlier answer
  await app.page.click(`[data-act=cifeel][data-v=${feel}]`);
  for (const a of Object.keys(sore || {})) {
    await app.page.click(`[data-act=ciarea][data-v=${a}]`);
    await app.page.click(`[data-act=cisev][data-v="${a}:${sore[a]}"]`);
  }
  await app.page.click('[data-act=cigo]');
};
// the alternatives sit in a collapsed list on each exercise card
const alt = async (app, sel) => { await app.page.evaluate(() => document.querySelectorAll('#view details').forEach(d => { d.open = true; })); await app.page.click(sel); };
const plain = async (app, x) => { await app.ev(`W=null;go('workout',{x:'${x}'})`); return app.ev('JSON.stringify(W.ex)'); };

(async () => {
  // ================= 1. the library =================
  let app = await open({ equip: 'gym', level: { s: 'A', c: 'A' } });
  await at(app, 9 * 7);                                                     // week 10, Monday: workout B at Advanced
  const lib = await app.ev(`(()=>{const bad=[];const slots=Object.values(SLOT);
    [...WK.A.ex,...WK.B.ex].forEach(e=>{if(!SLOT[e.n])bad.push('no slot: '+e.n)});
    slots.forEach(s=>{if(!ALTS[s]||ALTS[s].length<2)bad.push('thin alternatives: '+s);(ALTS[s]||[]).forEach(a=>{if(!a[0]||!a[1])bad.push('incomplete: '+s)})});
    Object.keys(SORE).forEach(a=>{if(!AREAN[a])bad.push('unknown area '+a);Object.keys(SORE[a]).forEach(s=>{if(!ALTS[s])bad.push('unknown slot '+a+'/'+s);
      const r=SORE[a][s];(r&&typeof r==='object'?Object.values(r):[r]).forEach(n=>{if(n&&!altOf(s,n))bad.push('missing alternative '+a+'/'+s+': '+n)})})});
    AREAS.forEach(a=>{if(!SORE[a[0]])bad.push('no rules for '+a[0])});
    return bad})()`);
  assert.deepStrictEqual(lib, []); ok('every slot has alternatives and every automatic swap names a real one');

  // ================= 6 (first). no check-in changes nothing =================
  const before = await plain(app, 'B');
  assert.strictEqual(await app.ev('S.checkins.length'), 0);
  let t = await text(app); has(t, 'How are you today?'); has(t, 'Sore or awkward? See alternatives');
  assert.ok(!/"orig"|"why"|"ease"/.test(before), 'no check-in: no swap fields');
  ok('no check-in: the workout is the planned one, and the check-in is offered');

  // ================= 2. who is asked =================
  await app.ev("go('day')"); await app.page.click('[data-act=main]'); t = await text(app);
  has(t, 'Workout B'); ok('Advanced: opening the session goes straight to the workout');
  await app.page.click('[data-act=ciopen]'); t = await text(app); has(t, 'Before you start'); has(t, 'Skip the check-in');
  await app.page.click('[data-act=ciskip]'); t = await text(app); has(t, 'Workout B');
  assert.strictEqual(await app.ev('S.checkins.length'), 0); ok('Advanced: the check-in is optional and can be skipped');
  await app.close();

  app = await open({ equip: 'gym', level: { s: 'F', c: 'F' } });
  await at(app, 9 * 7);                                                     // Foundation, week 10 Monday: workout A
  await app.ev("go('day')"); await app.page.click('[data-act=main]'); t = await text(app);
  has(t, 'Before you start'); hasnt(t, 'Skip the check-in'); await shot(app, 'checkin');
  await app.page.click('[data-act=cigo]'); t = await text(app); has(t, 'Before you start');   // needs an answer
  await app.page.click('[data-act=cifeel][data-v=good]'); await app.page.click('[data-act=cigo]'); t = await text(app);
  has(t, 'Workout A'); has(t, 'Feeling good · nothing sore');
  assert.deepStrictEqual(await app.ev('S.checkins.map(c=>[c.kind,c.feel,Object.keys(c.sore).length])'), [['s', 'good', 0]]);
  await app.ev("go('day')"); await app.page.click('[data-act=main]'); t = await text(app); has(t, 'Workout A');
  ok('Foundation: asked once before the session, an answer is required, then straight in');
  await app.close();

  // ================= 3. what the answers do =================
  app = await open({ equip: 'gym', level: { s: 'A', c: 'A' } });
  await at(app, 9 * 7);
  const base = JSON.parse(await plain(app, 'B'));
  const sets = n => app.ev(`(W.ex.find(e=>e.n===${JSON.stringify(n)})||{sets:[]}).sets.length`);
  const squatSets = base.find(e => e.n === 'Goblet squat').sets.length;

  await checkin(app, 's', 'good', { knee: 1 }); t = await text(app);
  assert.deepStrictEqual(await names(app), base.map(e => e.n)); has(t, 'Go easier on: Goblet squat'); has(t, 'Knee check-in: go lighter');
  ok('niggle: same exercises, with an easier-today note on the affected one');

  await checkin(app, 's', 'good', { knee: 2 }); t = await text(app);
  let n = await names(app); assert.ok(n.includes('Sit-to-stand from a high seat') && !n.includes('Goblet squat'));
  has(t, 'Sit-to-stand from a high seat in place of Goblet squat'); has(t, 'for your knee today');
  assert.strictEqual(await sets('Sit-to-stand from a high seat'), squatSets);
  assert.strictEqual(n.length, base.length); await shot(app, 'checkin-workout-swapped');
  ok('sore: the affected exercise is swapped, same number of sets, everything else untouched');

  await checkin(app, 's', 'good', { knee: 3 }); t = await text(app);
  n = await names(app); assert.ok(!n.includes('Goblet squat') && !n.includes('Sit-to-stand from a high seat'));
  assert.strictEqual(n.length, base.length - 1); has(t, 'Left out today: Goblet squat');
  ok('painful: the affected exercise is left out');

  await checkin(app, 's', 'tired', {}); t = await text(app);
  assert.strictEqual(await sets('Goblet squat'), squatSets - 1); has(t, 'one set fewer on each lift');
  ok('tired: one set fewer on each lift');

  await checkin(app, 's', 'good', { shoulder: 2, back: 2 }); n = await names(app);
  assert.ok(n.includes('Wall push-up') && n.includes('Seated row, palms facing in') && n.includes('Dead bug') && n.includes('Side plank from the knees'));
  assert.strictEqual(await app.ev("W.ex.find(e=>e.n==='Dead bug').log"), false);
  ok('two sore areas: each affected slot gets its own swap; holds are ticked off, not logged as reps');

  await app.ev("W=null;go('workout',{x:'A'})"); await checkin(app, 's', 'good', { neck: 2 });
  await app.ev("W=null;go('workout',{x:'A'})"); n = await names(app); t = await text(app);
  ['Standing overhead press', 'Dumbbell shrugs', 'Band neck extension + flexion'].forEach(x => assert.ok(!n.includes(x), x + ' should be left out'));
  assert.ok(n.includes('Gentle neck range') && n.includes('Trap-bar deadlift')); has(t, 'Left out today');
  await app.ev("R=null;go('routine')"); t = await text(app); has(t, 'Neck sore today'); has(t, 'head lift');
  ok('sore neck: neck-loading lifts left out, holds made gentle, and the airway routine says which two moves to pass');

  // equipment-specific rules
  await app.ev("S.profile.equip='bw';S.checkins=[];W=null;go('workout',{x:'B'})"); await checkin(app, 's', 'good', { wrist: 2 });
  n = await names(app); assert.ok(n.includes('Push-ups on fists or handles'));
  await app.ev("S.profile.equip='gym';W=null;go('workout',{x:'B'})"); n = await names(app); assert.ok(n.includes('Bench press or weighted push-up'));
  ok('swaps depend on equipment where they need to');

  // every area, severity and equipment builds a session without errors or empty names
  const sweep = await app.ev(`(()=>{const bad=[];['gym','db','home','bw'].forEach(eq=>['F','S','A'].forEach(lv=>AREAS.forEach(a=>[1,2,3].forEach(v=>['A','B'].forEach(x=>{
    S.profile.equip=eq;S.profile.level={s:lv,c:lv};S.checkins=[{date:TODAY(),kind:'s',feel:'good',sore:{[a[0]]:v}}];W=null;V={s:'workout',x};
    try{const h=workout();if(!W.ex.length||W.ex.some(e=>!e.n||!e.sc)||W.ex.length!==W.slots.length||/undefined|NaN/.test(h.replace(/data:image[^"]+/g,'')))bad.push([eq,lv,a[0],v,x].join())}catch(err){bad.push([eq,lv,a[0],v,x,err.message].join())}})))));
    S.profile.equip='gym';S.profile.level={s:'A',c:'A'};S.checkins=[];W=null;return bad})()`);
  assert.deepStrictEqual(sweep, []); ok('all 576 combinations of equipment, level, area, severity and workout build a clean session');

  // ================= 4. manual alternatives =================
  await app.ev("W=null;go('workout',{x:'B'})");
  const i = await app.ev("W.ex.findIndex(e=>e.n==='Goblet squat')");
  await alt(app, `[data-act=alt][data-v="${i}:3"]`); t = await text(app);
  assert.strictEqual(await app.ev(`W.ex[${i}].n`), 'Wall sit'); has(t, 'In place of Goblet squat');
  await alt(app, `[data-act=altback][data-v="${i}"]`);
  assert.strictEqual(await app.ev(`W.ex[${i}].n`), 'Goblet squat'); assert.strictEqual(await sets('Goblet squat'), squatSets);
  await alt(app, `[data-act=altout][data-v="${i}"]`); n = await names(app); assert.ok(!n.includes('Goblet squat'));
  await app.page.click('[data-act=finish]');
  assert.deepStrictEqual(await app.ev('(s=>[s.type,s.out.map(o=>o.n)])(S.sessions[S.sessions.length-1])'), ['WB', ['Goblet squat']]);
  ok('any exercise can be swapped by hand, put back, or left out, and the saved session records it');

  // ================= 5. cardio, repeats, step-up, summary =================
  await at(app, 9 * 7 + 1);                                                 // Tuesday: steady cardio
  await app.ev("go('cardio')"); t = await text(app); has(t, 'How are you today?');
  await checkin(app, 'c', 'tired', { knee: 2 }); t = await text(app);
  has(t, 'Tired today: aim for about 30 minutes'); has(t, 'Sore knee: swap to the bike, the pool or the seated option');
  await at(app, 9 * 7 + 3); await app.ev("go('cardio')");                   // Thursday: intervals
  await checkin(app, 'c', 'good', { ankle: 3 }); t = await text(app); has(t, 'No hard rounds on a painful ankle');
  ok('cardio: tired shortens the session, a sore leg changes the activity, no hard rounds on a sore joint');

  await at(app, 9 * 7 + 4);                                                 // Friday: a strength day
  await app.ev("S.checkins=[1,2,3].map(d=>({date:addD(TODAY(),-d),kind:'s',feel:'good',sore:{hip:2}}));W=null;go('workout',{x:'B'})");
  await checkin(app, 's', 'good', { hip: 2 }); t = await text(app); has(t, 'Third check-in running with a sore hip'); has(t, 'physio');
  await app.page.click('[data-act=ck][data-v=screen]'); t = await text(app); hasnt(t, 'Workout B');
  ok('the same joint three check-ins running prompts a physio or GP visit and the health check');

  await app.ev("S.profile.level={s:'S',c:'S'};V={s:'level',up:{k:'s',to:'A'}};render()"); t = await text(app);
  has(t, 'sore or painful joint at'); has(t, 'Only tick “No pain” if that has settled');
  await app.ev("go('report')"); const rep = await app.page.inputValue('#copytext');
  has(rep, 'Pre-session check-ins (last 12 weeks)'); has(rep, 'hip ×4'); hasnt(rep, 'undefined');
  ok('the step-up check and the clinician summary both show what was reported');

  await checkin(app, 's', 'unwell', {}); t = await text(app); has(t, 'Go gently today'); has(t, 'Skip the main session today');
  ok('unwell: the app suggests skipping or shortening before anything else');
  assert.deepStrictEqual(app.errors, []);
  await app.close();

  // ================= 6. older saved data =================
  app = await open({ equip: 'gym' });
  assert.deepStrictEqual(await app.ev('[Array.isArray(S.checkins),S.checkins.length]'), [true, 0]);
  await at(app, 9 * 7); const again = await plain(app, 'B'); assert.strictEqual(again, before);
  assert.deepStrictEqual(app.errors, []); await app.close();
  ok('saved data from before this change gains an empty check-in list and the same workout');

  console.log('PASS: check-in and alternatives');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
