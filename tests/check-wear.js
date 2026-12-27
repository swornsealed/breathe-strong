// Your data and Last night: what the user picked from Apple Health or Health Connect, drawn as recorded.
// Display only (owner, Dec 2026): no thresholds, no alerts, no advice, and breathing disturbances are never kept.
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
      br: 14.5, hrSleep: 55, hrv: 41, rhr: 56 + (i % 5), bd: 3.1, oxMax: 98, hrAt: '23:' + String(i).padStart(2, '0'), hrs: Array.from({ length: 44 }, (_, j) => j % 9 === 4 ? '-' : 52 + ((i + j) % 9)).join(','), hypAt: '23:' + String(i).padStart(2, '0'), hyp: h };
    days[d] = { steps: 4000 + ((i * 1371) % 5000), kcal: 300, exMin: (i * 7) % 50 };
  }
  // through the same door the phone app uses, so the timeline must survive the clean-up
  assert.strictEqual(await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, src: 'Apple Health', nights, days }), 'ok');
  const last = await app.ev('addD(TODAY(),-1)');
  assert.strictEqual(await app.ev(`S.wear['${last}'].hyp`), nights[last].hyp);
  assert.strictEqual(await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, nights: { [last]: Object.assign({}, nights[last], { hyp: '<b>x</b>' }) } }), 'ok');
  assert.strictEqual(await app.ev(`S.wear['${last}'].hyp`), undefined);
  await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, src: 'Apple Health', nights, days });
  ok('a night\'s stage timeline is kept, and anything that isn\'t stage letters is dropped');

  // what is never kept, however the phone app sends it
  assert.deepStrictEqual(await app.ev(`['bd','oxLow','hrv'].map(k=>S.wear['${last}'][k])`), [undefined, undefined, undefined]);
  assert.strictEqual(await app.ev(`S.wear['${last}'].hrs`), nights[last].hrs);
  assert.strictEqual(await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, nights: { [last]: Object.assign({}, nights[last], { hrs: '60,<i>,61' }) } }), 'ok');
  assert.strictEqual(await app.ev(`S.wear['${last}'].hrs`), undefined);
  await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, src: 'Apple Health', nights, days });
  // synced readings never fill in a logged night
  await app.ev(`S.nights['${last}']={snore:20,tags:[]}`);
  await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, src: 'Apple Health', nights, days });
  assert.deepStrictEqual(await app.ev(`(n=>[n.hr,n.br,n.ox])(S.nights['${last}'])`), [undefined, undefined, undefined]);
  ok('breathing disturbances, the under-90 count and HRV are dropped; the heart rate line is kept; logged nights are not filled in');

  await app.page.addStyleTag({ content: '#view *{text-transform:none!important}' });
  const text = async () => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
  const BANNED = [/under 90/i, /disturbance/i, /medical test/i, /show your doctor/i, /usual/i, /elevated/i, /\bnormal\b/i, /\blow\b/i];
  const clean = (s, where) => { for (const b of BANNED) assert.ok(!b.test(s), where + ' says ' + b); };

  // someone connected before the choice existed keeps everything; the phone is told the picks
  assert.strictEqual(await app.ev('window.bsHealth.picks()'), 'sleep,steps,heart,breath,oxygen,workouts');
  await app.ev("V={s:'hsleep'};render()");
  let s = await text();
  for (const x of ['Your data', 'Last night', 'asleep', 'avg bpm', 'avg oxygen']) assert.ok(s.includes(x), x);
  assert.ok(!s.includes('Your watch data') && !s.includes('See it as charts'));
  clean(s, 'Sleep');
  assert.ok(await app.page.evaluate(() => document.documentElement.scrollHeight <= innerHeight + 1), 'Sleep still fits one screen');
  await app.page.click('.dtiles');
  assert.strictEqual(await app.ev('V.s'), 'wear');
  s = await text();
  for (const x of ['Last night', 'Sleep', 'Awake', 'REM', 'Core', 'Deep', 'Heart rate', 'bpm average', 'Breathing rate', 'Blood oxygen', 'Lowest to highest reading · 38 readings',
    'Shown as recorded by Apple Health. Breathe Strong does not assess these readings.']) assert.ok(s.includes(x), x);
  clean(s, 'Last night');
  ok('Sleep shows last night\'s tiles and opens Last night: stages, heart rate by the hour, breathing rate and the oxygen range, with no comment');

  // the timeline: one lane per stage, the night's spans laid end to end with nothing missing
  const lanes = await app.page.evaluate(() => [...document.querySelectorAll('.hyptrack')].map(t => [...t.querySelectorAll('span')].reduce((a, s) => a + parseFloat(s.style.width), 0)));
  assert.strictEqual(lanes.length, 4);
  assert.ok(Math.abs(lanes.reduce((a, b) => a + b, 0) - 100) < 0.1, 'stage spans cover the night: ' + lanes);
  assert.strictEqual(await app.page.locator('.dcard[data-k=heart] svg.dch path').count(), 2); // the line and its fill
  await app.page.click('button[data-act=wearday]:has-text("Earlier")');
  assert.strictEqual(await app.ev('V.d'), await app.ev('addD(TODAY(),-2)'));
  await app.page.click('button[data-act=wearday]:has-text("Later")');
  assert.strictEqual(await app.ev('V.d'), last);
  ok('the timeline covers the whole night, and Earlier and Later step through nights');

  // Your data: one card per pick, three ranges, colour that never depends on a value
  await app.ev("V={s:'hdata'};render()");
  s = await text();
  for (const x of ['Your data', 'From Apple Health', 'Week', 'Month', '3 months', 'Sleep', 'Steps', 'Heart rate', 'Breathing rate', 'Blood oxygen', 'Workouts', 'does not assess']) assert.ok(s.includes(x), x);
  clean(s, 'Your data');
  assert.deepStrictEqual(await app.page.evaluate(() => [...document.querySelectorAll('.dcard')].map(c => c.dataset.k)), ['sleep', 'steps', 'heart', 'breath', 'oxygen', 'workouts']);
  const fills = async k => app.page.evaluate(k => [...new Set([...document.querySelectorAll(`.dcard[data-k=${k}] svg.dch rect`)].map(r => r.getAttribute('fill')))], k);
  assert.strictEqual((await fills('oxygen')).length, 1, 'every oxygen pill is one colour, whatever the reading (one night dipped to 87)');
  assert.strictEqual((await fills('steps')).length, 1);
  assert.strictEqual(await app.page.locator('.dcard[data-k=sleep] svg rect').count(), 6 * 3); // 7 nights, one without the watch, three stages each
  for (const [r, bars] of [[30, 28], [90, 13]]) {
    await app.page.click(`.dseg button[data-v="${r}"]`);
    assert.strictEqual(await app.ev('V.dr'), r);
    clean(await text(), 'Your data ' + r);
    if (r === 30) assert.strictEqual(await app.page.locator('.dcard[data-k=steps] svg rect').count(), 14); // 16 days back, two with nothing sent
    else assert.ok(await app.page.locator('.dcard[data-k=steps] svg rect').count() <= bars);
  }
  // a picked item with nothing recorded is named, with no card
  assert.strictEqual(await app.page.locator('.dmiss').count(), 0);
  await app.ev("const W0=JSON.stringify(S.wear);window.W0=W0;Object.values(S.wear).forEach(w=>{delete w.oxAvg;delete w.oxMin;delete w.oxMax;delete w.br});V={s:'hdata'};render()");
  s = await text(); assert.ok(s.includes('Nothing from Apple Health yet for: Breathing rate, Blood oxygen. Your watch or phone may not record them.'), s.slice(-300));
  assert.strictEqual(await app.page.locator('.dcard[data-k=oxygen]').count(), 0);
  await app.ev("S.wear=JSON.parse(window.W0);render()");
  ok('Your data draws each pick over a week, a month and three months, in one colour per data set');

  // picks: only what is ticked is drawn or asked for; the overnight readings come with Sleep
  await app.ev("V={s:'watch'};render()");
  s = await text(); assert.ok(s.includes('What would you like to see?') && s.includes('It does not assess them'));
  assert.ok(!/Your watch|What the numbers show|Resting heart rate:/.test(s));
  await app.page.click('.dpick [data-v=oxygen]'); await app.page.click('.dpick [data-v=workouts]');
  assert.strictEqual(await app.ev('window.bsHealth.picks()'), 'sleep,steps,heart,breath');
  await app.ev("V={s:'hdata',dr:7};render()");
  assert.deepStrictEqual(await app.page.evaluate(() => [...document.querySelectorAll('.dcard')].map(c => c.dataset.k)), ['sleep', 'steps', 'heart', 'breath']);
  await app.ev("V={s:'wear'};render()"); assert.ok(!(await text()).includes('Blood oxygen'));
  await app.ev("V={s:'watch'};render()");
  await app.page.click('.dpick [data-v=sleep]');
  assert.strictEqual(await app.ev('window.bsHealth.picks()'), 'steps'); // heart and breathing went with Sleep
  await app.page.click('.dpick [data-v=heart]');
  assert.strictEqual(await app.ev('window.bsHealth.picks()'), 'sleep,steps,heart'); // and Sleep comes back with one of them
  await app.page.click('.dpick [data-v=heart]'); await app.page.click('.dpick [data-v=sleep]'); await app.page.click('.dpick [data-v=steps]');
  assert.strictEqual(await app.ev('window.bsHealth.picks()'), '');
  assert.strictEqual(await app.ev('window.bsHealth.want()'), false);
  assert.strictEqual(await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, nights, days }), 'no');
  await app.ev("V={s:'hdata'};render()"); assert.ok((await text()).includes('Choose what to see'));
  await app.ev("V={s:'hsleep'};render()"); assert.strictEqual(await app.page.locator('.dtiles').count(), 0);
  await app.ev("V={s:'day'};render()"); assert.strictEqual(await app.page.locator('.trstb').count(), 0);
  await app.ev("S.profile.hsee=['sleep','steps','heart','breath','oxygen','workouts'];save()");
  ok('only ticked data is drawn or asked for, heart, breathing and oxygen come with Sleep, and nothing ticked means nothing read');

  // no alert or insight comes from a reading
  await app.ev(`Object.keys(S.wear).forEach(k=>{S.wear[k].oxMin=80;S.wear[k].oxLow=9});for(let i=1;i<15;i++)S.nights[addD(TODAY(),-i)]={snore:20,ox:85,bd:'yes',hr:99,br:30,tags:[]}`);
  assert.deepStrictEqual(await app.ev("alerts().filter(a=>/oxygen|disturb|heart|breathing rate/i.test(a.t+a.why))"), []);
  await app.ev("V={s:'log'};render()"); s = await text();
  assert.ok(!/Resting HR|Breaths\/min|Blood oxygen|Breathing disturbances/.test(s) && s.includes('Drinks and neck'));
  await app.page.click('[data-act=savenight]');
  assert.deepStrictEqual(await app.ev("(n=>[n.ox,n.bd,n.hr,n.br])(S.nights[addD(TODAY(),-1)])"), [85, 'yes', 99, 30]); // numbers typed in the past stay in his data
  ok('readings raise no alerts, the Log no longer asks for watch numbers, and numbers typed before are kept');

  // text sizes and fit at small phone widths
  for (const scr of ['wear', 'hdata', 'watch']) for (const w of [320, 390]) {
    await app.page.setViewportSize({ width: w, height: 780 });
    await app.ev(`V={s:'${scr}'};render()`);
    const small = await app.page.evaluate(() => [...document.querySelectorAll('#view *')].filter(e => e.childNodes.length && [...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim()) && e.offsetParent && parseFloat(getComputedStyle(e).fontSize) < 18).map(e => e.textContent.trim().slice(0, 30)));
    assert.deepStrictEqual(small, [], 'text under 18 px at ' + w + ' on ' + scr);
    assert.ok(await app.page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'no sideways scroll at ' + w + ' on ' + scr);
    if (SHOTS) {
      fs.mkdirSync(path.join(__dirname, 'shots'), { recursive: true });
      await app.page.screenshot({ path: path.join(__dirname, 'shots', `${scr}-${w}.png`), fullPage: true });
    }
  }
  ok('no text under 18 px and no sideways scrolling at 320 and 390 px');

  // a night with no stages, and an empty screen before anything has synced
  const n2 = await app.ev('addD(TODAY(),-2)');
  await app.ev(`S.wear['${n2}']={src:'iPhone',asleep:400,start:'23:00',end:'06:40'};V={s:'wear',d:'${n2}'};render()`);
  s = await text(); assert.ok(s.includes('Only the total time asleep was recorded this night.'));
  await app.ev("S.wear={};S.act={};V={s:'wear'};render()");
  s = await text(); assert.ok(s.includes('No nights from Apple Health yet'));
  await app.ev("V={s:'hdata'};render()"); assert.ok((await text()).includes('Nothing from Apple Health yet'));
  await app.ev("V={s:'hsleep'};render()"); assert.ok(!(await text()).includes('By the hour'));
  ok('nights with only a total, and empty screens, read sensibly');

  // set-up: the choice is made there, nothing is ticked to start, and nothing picked means nothing connected
  await app.ev("S.profile=null;OBON=true;OB={i:6,a:{}};render()");
  s = await text(); assert.ok(s.includes('What would you like to see?') && s.includes('Pick any, or none'));
  assert.strictEqual(await app.page.locator('.dpick [aria-pressed=true]').count(), 0);
  await app.page.click('.dpick [data-v=steps]'); await app.page.click('.dpick [data-v=oxygen]');
  assert.deepStrictEqual(await app.ev('OB.a.see'), ['sleep', 'steps', 'oxygen']);
  await app.ev("OB.i=OBSTEPS.length-1;render()"); await app.page.click('[data-act=obdone]');
  assert.deepStrictEqual(await app.ev('[S.profile.hsee,S.profile.health,S.profile.watchWant]'), [['sleep', 'steps', 'oxygen'], null, null].map((x, i) => i ? undefined : x));

  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('check-wear: all passed');
})().catch(e => { console.error(e); process.exit(1); });
