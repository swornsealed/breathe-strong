// After week 52: the Year One shield, the year-complete screen and the maintenance week (rows layout).
//   node tests/check-yearone.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);

(async () => {
  const app = await open({ equip: 'gym', level: { s: 'F', c: 'F' } }, null, { rows: true });
  const text = async () => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
  const fill = n => app.ev(`(()=>{S.done={};for(let i=1;i<=${n};i++)S.done[addD(TODAY(),-i)]={imt:1,routine:1,main:1,evening:1};save()})()`);

  // during the year nothing of this shows
  await app.setDay(40 * 7); await fill(250); await app.ev("V={s:'today'};render()");
  assert.strictEqual(await app.ev('y1().over'), false);
  assert.ok(!(await text()).includes('Year one'));
  await app.ev("V={s:'hprog'};render()"); assert.ok(!(await text()).includes('Year one'));
  ok('before week 53 there is no shield, card or row, however many days are counted');

  // after week 52 with 200 counted days: earned
  await app.setDay(53 * 7 + 1); await fill(212); await app.ev("V={s:'today'};render()");
  assert.deepStrictEqual(await app.ev('(y=>[y.over,y.earned,y.n])(y1())'), [true, true, 212]);
  let t = await text(); assert.ok(t.includes('Year one complete'));
  assert.strictEqual(await app.page.locator('#view [aria-label="Year One shield"]').count(), 1);
  assert.strictEqual(await app.page.locator('#view .hrb[aria-label^="Your rank"]').count(), 1);
  ok('Home shows both shields and a Year one complete card');

  await app.page.click('[data-act=y1open]'); t = await text();
  assert.ok(/‹ Progress YEAR ONE COMPLETE 52 weeks · 212 days counted/i.test(t) && t.includes('Yours to keep') && t.includes('Days counted 212'));
  assert.ok(t.includes('does not show that sleep apnoea has improved'));
  await app.ev("V={s:'today'};render()"); assert.strictEqual(await app.page.$('[data-act=y1open]'), null);
  ok('the card opens the year-complete screen, and is shown once');

  // the maintenance week is the plan's own Maintain week, full or minimum
  await app.ev("go('yeardone')"); await app.page.click('button:text-is("Maintenance week")'); t = await text();
  assert.ok(/‹ Train MAINTENANCE WEEK Week 54 · Maintain/i.test(t) && t.includes('3 × 5–8, hold your loads'));
  const mains = async () => app.ev("[...Array(7)].map((_,j)=>dayPlan(addD(monOf(TODAY()),j)).m.k).filter(k=>k!=='rest').length");
  assert.strictEqual(await mains(), 6);
  await app.page.click('[data-act=weekplan][data-v=min]');
  assert.strictEqual(await app.ev('S.profile.weekPlan'), 'min'); assert.strictEqual(await mains(), 4);
  assert.ok((await text()).includes('2 strength and 2 cardio sessions'));
  await app.page.click('[data-act=weekplan][data-v=full]'); assert.strictEqual(await mains(), 6);
  await app.page.click('.hback'); assert.strictEqual(await app.ev('V.s'), 'day');
  assert.ok((await text()).includes('Maintenance week'));
  ok('Maintenance week lists the seven days and switches between the full and the minimum week');

  // short of the bar: the year is still complete, the shield is still to earn
  await fill(152); await app.ev("go('yeardone')"); t = await text();
  assert.ok(t.includes('48 more counted days earn your Year One shield') && t.includes('152 of 200'));
  await app.ev("V={s:'today'};render()");
  assert.strictEqual(await app.page.locator('#view [aria-label="Year One shield"]').count(), 0);
  await app.ev("V={s:'hprog'};render()"); assert.ok((await text()).includes('48 counted days to your shield'));
  ok('under 200 counted days the screen says how many more earn the shield');

  // someone with a treatment keeps the notice here too
  await app.ev("S.profile.path='retest';go('yeardone')");
  assert.ok((await text()).includes('Keep using your treatment every night'));
  ok('the treatment notice shows on the year-complete screen');

  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('year one: all checks passed');
})().catch(e => { console.error(e); process.exit(1); });
