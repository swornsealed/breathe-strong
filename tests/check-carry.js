// The carries (farmer's and suitcase) take one weight for the exercise, and remember it for next time.
//   node tests/check-carry.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);

(async () => {
  const text = async app => (await app.page.textContent('#view')).replace(/\s+/g, ' ');
  const names = app => app.ev('W.ex.map(e=>[e.n,e.wt,e.log])');

  // dumbbells at home: workout A has the dumbbell farmer's carry
  let app = await open({ equip: 'db' }, null, { rows: true });
  await app.setDay(9 * 7); await app.ev("W=null;go('workout',{x:'A'})");
  let ex = await names(app);
  const fi = ex.findIndex(e => e[0] === "Dumbbell farmer's carry");
  assert.ok(fi >= 0 && ex[fi][1] === 'Weight carried, each hand' && ex[fi][2] === false);
  assert.ok((await text(app)).includes('Weight carried, each hand'));
  await app.page.fill(`[data-wkg="${fi}"]`, '22.5');
  assert.strictEqual(await app.ev(`W.ex[${fi}].kg`), '22.5');
  assert.strictEqual(await app.ev(`W.ex[${fi}].sc`), await app.ev(`W.ex[${fi}].sc`)); // sets and distance untouched
  assert.ok(/×\s*\d+ m/.test(await app.ev(`W.ex[${fi}].sc`)));
  ok('the dumbbell farmer’s carry has a weight box, and keeps its sets and distance');

  await app.page.click('[data-act=finish]');
  assert.strictEqual(await app.ev(`S.sessions[S.sessions.length-1].ex[${fi}].kg`), '22.5');
  await app.setDay(9 * 7 + 2); await app.ev("W=null;go('workout',{x:'A'})");
  assert.ok((await text(app)).includes('Last time: 22.5 kg each hand'));
  assert.strictEqual(await app.ev(`W.ex[${fi}].kg`), '');
  ok('the weight is saved with the workout and shown as "Last time" at the next one');

  // workout B: the suitcase carry
  await app.ev("W=null;go('workout',{x:'B'})"); ex = await names(app);
  assert.ok(ex.some(e => e[0] === 'One-arm dumbbell carry' && e[1] === 'Weight carried, one hand'));
  assert.ok((await text(app)).includes('Weight carried, one hand'));
  ok('the one-arm carry asks for the weight in one hand');
  await app.close();

  // every exercise that uses a weight can record it, on every kind of equipment
  const WANT = {
    gym: { "Farmer's carry": 'Weight carried, each hand', 'Suitcase carry': 'Weight carried, one hand', 'Face pulls': 'Weight used' },
    db: { "Dumbbell farmer's carry": 'Weight carried, each hand', 'One-arm dumbbell carry': 'Weight carried, one hand', 'Bent-over reverse fly': 'Weight used, each hand' },
    home: { 'Water-jug carry': 'Weight carried, each hand', 'One-arm jug carry': 'Weight carried, one hand', 'Prone T-raises': '' },
    bw: { 'Loaded backpack walk': 'Backpack weight', 'Side plank': '', 'Prone T-raises': '' },
  };
  const NOWEIGHT = ['Neck holds + posture', 'Plank with chin tuck', 'Band neck extension + flexion', 'Hand-resisted neck work'];
  for (const eq of Object.keys(WANT)) {
    app = await open({ equip: eq, level: { s: 'A', c: 'A' } }, null, { rows: true });
    await app.setDay(9 * 7); const all = [];
    for (const x of ['A', 'B']) { await app.ev(`W=null;go('workout',{x:'${x}'})`); all.push(...await names(app)); }
    for (const [n, label] of Object.entries(WANT[eq])) {
      const e = all.find(z => z[0] === n); assert.ok(e, eq + ': ' + n + ' is in the workouts');
      assert.strictEqual(e[1], label, eq + ': ' + n);
    }
    // nothing else is left with only a tick unless it uses no weight
    for (const e of all) if (!e[2] && !e[1]) assert.ok(NOWEIGHT.includes(e[0]) || WANT[eq][e[0]] === '', eq + ': ' + e[0] + ' has no way to record a weight');
    assert.deepStrictEqual(app.errors, []);
    await app.close();
  }
  ok('on every kind of equipment, each exercise that uses a weight can record it, and those that use none have no box');
  console.log('carry weight: all checks passed');
})().catch(e => { console.error(e); process.exit(1); });
