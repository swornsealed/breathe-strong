// The snore-score change: the baseline and "now" never share a night, and only a drop is given as a percentage.
//   node tests/check-trend.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);

(async () => {
  const app = await open({ equip: 'gym' }, null, { rows: true });
  // textContent, so the figure inside the ring (drawn text) and headings in their written case are both read
  const text = async () => (await app.page.textContent('#view')).replace(/\s+/g, ' ');
  // nights(list): scores for the nights ending yesterday, oldest first, all from the built-in recorder
  const nights = list => app.ev(`(()=>{S.nights={};S.profile.scoreSrc='app';const L=${JSON.stringify(list)};L.forEach((v,i)=>{S.nights[addD(TODAY(),i-L.length)]={snore:v,src:'app',tags:[]}});save()})()`);
  const show = async () => { await app.ev("V={s:'progress'};render()"); return text(); };
  await app.setDay(40);

  // six nights: still the baseline, so no percentage at all (it used to read "-0%")
  await nights([25, 13, 49, 17, 13, 20]);
  let t = await show();
  assert.strictEqual(await app.ev('rstats().change'), null);
  assert.ok(t.includes('6 of 10 baseline nights logged') && !/[−+-]0%/.test(t) && !t.includes('Snore score down'), t.slice(0, 200));
  ok('while the baseline is being built there is no percentage, only how many nights are in');

  // ten nights: baseline set, waiting for nights after it
  await nights([...Array(10).fill(30), 22, 22]);
  t = await show();
  assert.ok(t.includes('Baseline set') && t.includes('Trend in 3 more nights'), t.slice(0, 200));
  ok('with the baseline set, it says how many more nights until the trend shows');

  // five nights after the baseline: the change comes from those nights alone, and moves with each new night
  await nights([...Array(10).fill(30), 22, 22, 22, 22, 22]);
  t = await show();
  assert.deepStrictEqual(await app.ev('(r=>[r.base,r.v,Math.round(r.change*100)])(rstats())'), [30, 22, 27]);
  assert.ok(t.includes('−27%') && t.includes('Snore score down'));
  await nights([...Array(10).fill(30), 22, 22, 22, 22, 22, 15, 15, 15]);
  assert.strictEqual(await app.ev('Math.round(rstats().change*100)'), 27); // the middle of 22×5,15×3 is still 22
  await nights([...Array(10).fill(30), 22, 22, 22, 22, 22, 15, 15, 15, 15, 15, 15]);
  assert.strictEqual(await app.ev('Math.round(rstats().change*100)'), 50);
  ok('a drop is given as a percentage, worked out from the nights after the baseline');

  // going the wrong way: both scores are shown, with no rising percentage and no warning colour
  await nights([...Array(10).fill(20), 26, 26, 26, 26, 26, 26]);
  t = await show();
  assert.ok(await app.ev('rstats().change') < 0);
  assert.ok(t.includes('Not down yet') && t.includes('Now 26 · baseline 20') && t.includes('target 13'), t.slice(0, 200));
  assert.ok(!/Snoring up|Worse|above|\+\d+%/.test(t), 'no rising percentage');
  await app.ev("V={s:'today'};render()"); t = await text();
  assert.ok(!/Up \d+%|Worse/.test(t));
  await app.ev("V={s:'hprog'};render()"); t = await text();
  assert.ok(t.includes('Up 6 since you started') && t.includes('Now 26 · baseline 20') && !/Up \d+%/.test(t)); // the tab gives the rise in points (owner, Dec 2026), never as a percentage
  await app.ev("V={s:'overview'};render()"); assert.ok(!/above where you started|Worse/.test(await text()));
  ok('a higher score reads "Not down yet" with the two scores side by side, on Progress and its list; Home shows no rising figure');

  // level
  await nights([...Array(10).fill(20), 20, 20, 21, 20, 20]);
  t = await show(); assert.ok(t.includes('Holding steady') && t.includes('Now 20 · baseline 20'));
  ok('a level score reads "Holding steady"');

  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('trend: all checks passed');
})().catch(e => { console.error(e); process.exit(1); });
