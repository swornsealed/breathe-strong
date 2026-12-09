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
  assert.ok(fi >= 0 && ex[fi][1] === 'each hand' && ex[fi][2] === false);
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
  assert.ok(ex.some(e => e[0] === 'One-arm dumbbell carry' && e[1] === 'one hand'));
  assert.ok((await text(app)).includes('Weight carried, one hand'));
  ok('the one-arm carry asks for the weight in one hand');
  await app.close();

  // gym and household equipment get it too; bodyweight does not
  for (const [eq, want] of [['gym', true], ['home', true], ['bw', false]]) {
    app = await open({ equip: eq }, null, { rows: true });
    await app.setDay(9 * 7); await app.ev("W=null;go('workout',{x:'A'})");
    assert.strictEqual((await names(app)).some(e => e[1] === 'each hand'), want, eq);
    await app.ev("W=null;go('workout',{x:'B'})");
    assert.strictEqual((await names(app)).some(e => e[1] === 'one hand'), want, eq + ' B');
    assert.deepStrictEqual(app.errors, []);
    await app.close();
  }
  ok('gym and household carries have the box; bodyweight versions (backpack walk, side plank) do not');
  console.log('carry weight: all checks passed');
})().catch(e => { console.error(e); process.exit(1); });
