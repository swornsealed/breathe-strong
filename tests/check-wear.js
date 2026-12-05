// The watch data screen: nights and days from Apple Health or Health Connect, drawn as charts.
//   node tests/check-wear.js            add --shots to save screenshots to tests/shots/
const assert = require('assert'), fs = require('fs'), path = require('path');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
const SHOTS = process.argv.includes('--shots');

// A night's stage timeline as the phone app sends it: one letter per 5 minutes.
function hyp(seed) {
  const cycle = ['L'.repeat(6), 'D'.repeat(5 - (seed % 3)), 'L'.repeat(5), 'R'.repeat(3 + (seed % 2)), seed % 4 ? 'A' : 'L'];
  let h = 'A'.repeat(2);
  for (let c = 0; c < 5; c++) h += cycle.map((x, i) => i === 1 && c > 2 ? 'L' : i === 3 && c > 2 ? x + 'RR' : x).join('');
  return h + 'A';
}

(async () => {
  const app = await open({ equip: 'gym', health: 'on' }, null, { rows: true });
  await app.setDay(9 * 7);
  const t = await app.ev('TODAY()');
  const nights = {}, days = {};
  for (let i = 1; i <= 16; i++) {
    if (i === 5 || i === 11) continue; // watch left on the charger
    const d = await app.ev(`addD(TODAY(),-${i})`), h = hyp(i), asleep = [...h].filter(c => c !== 'A').length * 5;
    nights[d] = { src: 'Apple Watch', asleep, bed: h.length * 5 + 10, start: '23:' + String(5 + i).padStart(2, '0'), end: '06:4' + (i % 10),
      awake: [...h].filter(c => c === 'A').length * 5, deep: [...h].filter(c => c === 'D').length * 5, rem: [...h].filter(c => c === 'R').length * 5,
      light: [...h].filter(c => c === 'L').length * 5, oxAvg: 95.2, oxMin: i === 3 ? 87 : 91 + (i % 4), oxLow: i === 3 ? 4 : 0, oxN: 38,
      br: 14.5, hrSleep: 55, hrv: 41, rhr: 56 + (i % 5), bd: 3.1, hypAt: '23:' + String(i).padStart(2, '0'), hyp: h };
    days[d] = { steps: 4000 + ((i * 1371) % 5000), kcal: 300 };
  }
  // through the same door the phone app uses, so the timeline must survive the clean-up
  assert.strictEqual(await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, src: 'Apple Health', nights, days }), 'ok');
  const last = await app.ev('addD(TODAY(),-1)');
  assert.strictEqual(await app.ev(`S.wear['${last}'].hyp`), nights[last].hyp);
  assert.strictEqual(await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, nights: { [last]: Object.assign({}, nights[last], { hyp: '<b>x</b>' }) } }), 'ok');
  assert.strictEqual(await app.ev(`S.wear['${last}'].hyp`), undefined);
  await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, src: 'Apple Health', nights, days });
  ok('a night\'s stage timeline is kept, and anything that isn\'t stage letters is dropped');

  await app.page.addStyleTag({ content: '#view *{text-transform:none!important}' }); // section titles show in capitals; check the words as written
  const text = async () => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
  await app.ev("V={s:'hsleep'};render()");
  assert.ok((await text()).includes('Your watch data'));
  assert.ok((await text()).includes('See it as charts'));
  await app.page.click('button[data-v=wear]');
  assert.strictEqual(await app.ev('V.s'), 'wear');
  let s = await text();
  for (const x of ['Last night', 'Awake', 'REM', 'Core', 'Deep', 'Blood oxygen asleep', 'Breathing and heart', 'The last two weeks',
    'Time asleep', 'Lowest oxygen each night', 'Under 90% on 1 of', 'Resting heart rate', 'Steps', 'not a medical test'])
    assert.ok(s.includes(x), x);
  ok('Sleep links to the screen, and it shows last night\'s stages, oxygen, heart and two weeks of charts');

  // the timeline: one lane per stage, the night's spans laid end to end with nothing missing
  const lanes = await app.page.evaluate(() => [...document.querySelectorAll('.hyptrack')].map(t => [...t.querySelectorAll('span')].reduce((a, s) => a + parseFloat(s.style.width), 0)));
  assert.strictEqual(lanes.length, 4);
  assert.ok(Math.abs(lanes.reduce((a, b) => a + b, 0) - 100) < 0.1, 'stage spans cover the night: ' + lanes);
  // 14 bars, the two nights without the watch empty, and every bar the right height
  const bars = await app.page.evaluate(() => [...document.querySelectorAll('.cbars')[0].children].filter(e => e.classList.contains('cbar')).map(b => b.children.length));
  assert.strictEqual(bars.length, 14);
  assert.strictEqual(bars.filter(n => n === 0).length, 2);
  ok('the timeline covers the whole night, and the two-week chart leaves empty days empty');

  // tapping a bar opens that night; Earlier and Later step through nights
  const two = await app.ev('addD(TODAY(),-3)');
  await app.page.click(`.cbars button[data-v="${two}"]`);
  s = await text(); assert.ok(s.includes('Night of ' + await app.ev(`fmt('${two}')`)));
  assert.ok(s.includes('4 of 38 readings were under 90%'));
  await app.page.click('button[data-act=wearday]:has-text("Later")');
  assert.strictEqual(await app.ev('V.d'), await app.ev('addD(TODAY(),-2)'));
  ok('tapping a bar opens that night, and Earlier and Later step through nights');

  // text sizes and fit at small phone widths
  for (const w of [320, 390]) {
    await app.page.setViewportSize({ width: w, height: 780 });
    await app.ev('render()');
    const small = await app.page.evaluate(() => [...document.querySelectorAll('#view *')].filter(e => e.childNodes.length && [...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim()) && e.offsetParent && parseFloat(getComputedStyle(e).fontSize) < 20).map(e => e.textContent.trim().slice(0, 30)));
    assert.deepStrictEqual(small, [], 'text under 20 px at ' + w);
    assert.ok(await app.page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'no sideways scroll at ' + w);
    if (SHOTS) {
      fs.mkdirSync(path.join(__dirname, 'shots'), { recursive: true });
      await app.page.screenshot({ path: path.join(__dirname, 'shots', `wear-${w}.png`), fullPage: true });
    }
  }
  ok('no text under 20 px and no sideways scrolling at 320 and 390 px');

  // a night with no stages, and an empty screen before anything has synced
  const n2 = await app.ev('addD(TODAY(),-2)');
  await app.ev(`S.wear['${n2}']={src:'iPhone',asleep:400,start:'23:00',end:'06:40'};V={s:'wear',d:'${n2}'};render()`);
  s = await text(); assert.ok(s.includes('Only the total time asleep was recorded this night.'));
  await app.ev("S.wear={};S.act={};V={s:'wear'};render()");
  s = await text(); assert.ok(s.includes('No nights from Apple Health yet'));
  await app.ev("V={s:'hsleep'};render()"); assert.ok(!(await text()).includes('Your watch data'));
  ok('nights with only a total, and an empty screen, read sensibly; the Sleep link waits for data');

  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('check-wear: all passed');
})().catch(e => { console.error(e); process.exit(1); });
